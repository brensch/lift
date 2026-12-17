//! History brought in from a file, and its exercises sorted into lifts.

use super::*;

impl<'a> Call<'a> {
    /// Bring in history from elsewhere as it was (an account moving here).
    pub fn import_history(
        &mut self,
        req: ImportHistory,
    ) -> Result<ImportHistoryResponse, CoreError> {
        self.record(Fact::HistoryImported(HistoryImported {
            workouts: req.workouts,
            starting_weights: req.starting_weights,
        }))?;
        Ok(ImportHistoryResponse {})
    }

    /// Another app's export brought in: the lifts of the account's own it
    /// needs added to the program first (one `ProgramSet`), then its
    /// workouts, a few dozen to an event. Refused, recording nothing, when
    /// a new lift has an error.
    pub fn import_file(&mut self, req: ImportFileRequest) -> Result<ImportFileResponse, CoreError> {
        let export = import::read(
            &req.csv,
            import_weights(req.unit, req.unit_chosen),
            req.utc_offset_seconds.into(),
        )
        .map_err(|e| CoreError::InvalidArgument(e.0))?;
        // A lift picked for a name the import would have given another (or
        // none) remembers the name, in the same program as the new lifts.
        let learned = import::learned(&export, &self.account.program, &req.exercises);
        if !req.new_exercises.is_empty() || !learned.is_empty() {
            let mut program = (*self.account.program).clone();
            for (key, name) in &learned {
                if let Some(lift) = program.exercises.iter_mut().find(|e| &e.key == key) {
                    import::remember(lift, std::slice::from_ref(name));
                }
            }
            for draft in &req.new_exercises {
                if program.knows(&draft.key) {
                    return Err(CoreError::InvalidArgument(format!(
                        "{} is already a lift",
                        draft.key
                    )));
                }
                // Held for the person (or an assistant) to sort out: one of
                // their lifts after all, or a lift of its own.
                let mut lift = import::exercise_from_draft(&program, draft);
                lift.unsorted = true;
                program.exercises.push(lift);
            }
            let note = format!("Lifts from {}", export.source.name);
            let problems = self.record_program(program, AUTHOR_APP, &note)?;
            if let Some(p) = problems.iter().find(|p| p.error) {
                return Err(CoreError::InvalidArgument(format!(
                    "{}: {}",
                    p.path, p.message
                )));
            }
        }
        let chosen: HashMap<String, String> = req.exercises.into_iter().collect();
        let (workouts, already_here) = import::workouts(
            &export,
            &self.account.program,
            &chosen,
            &self.account.workouts,
        );
        let sets = workouts.iter().map(|w| w.completed_sets.len() as i32).sum();
        let count = workouts.len() as i32;
        for chunk in workouts.chunks(import::WORKOUTS_PER_EVENT) {
            self.record(Fact::HistoryImported(HistoryImported {
                workouts: chunk.to_vec(),
                starting_weights: Vec::new(),
            }))?;
        }
        Ok(ImportFileResponse {
            workouts: count,
            sets,
            already_here,
        })
    }

    /// A lift an import made of its own, sorted out. With no `into` it
    /// stays a lift of its own and is no longer held. With `into`, it was
    /// that lift all along: each finished workout with it is recorded again
    /// (thrown away, then brought back whole as `HistoryImported`, so every
    /// app folds it) with its sets as `into`'s, and it leaves the program.
    /// Refused, recording nothing, for a lift that counts something else,
    /// is in the workout under way, or that the program can't do without.
    pub fn sort_exercise(
        &mut self,
        req: SortExerciseRequest,
    ) -> Result<SortExerciseResponse, CoreError> {
        self.sort_exercise_by(req, AUTHOR_APP)
    }

    /// A lift waiting to be sorted, sorted for the person by `author`:
    /// [`Call::sort_exercise`], with what the import guessed of a lift of
    /// its own put right (`weights`, `equipment`; empty: as guessed).
    pub(super) fn sort_lift(
        &mut self,
        exercise: &str,
        into: &str,
        weights: &BTreeMap<String, f32>,
        equipment: &str,
        author: &str,
    ) -> Result<SortExerciseResponse, CoreError> {
        let lift = match self.account.program.exercise(exercise) {
            Some(lift) if lift.unsorted => lift.clone(),
            Some(lift) => {
                return Err(CoreError::FailedPrecondition(format!(
                    "{} is sorted already",
                    lift.name
                )))
            }
            None => {
                return Err(CoreError::FailedPrecondition(
                    "The lift it sorts is sorted already".into(),
                ))
            }
        };
        if !into.trim().is_empty() || (weights.is_empty() && equipment.is_empty()) {
            return self.sort_exercise_by(
                SortExerciseRequest {
                    exercise: exercise.into(),
                    into: into.into(),
                },
                author,
            );
        }
        let set = |field: &str, value: serde_json::Value| serde_json::json!({ "set": format!("exercises[{exercise}].{field}"), "value": value });
        let mut edits = vec![set("unsorted", false.into())];
        if !weights.is_empty() {
            edits.push(set("weights", serde_json::json!(weights)));
        }
        if !equipment.is_empty() {
            edits.push(set("equipment", equipment.into()));
        }
        let program = program_edited(&self.account.program, &edits)?;
        self.program_or_refused(
            program,
            author,
            &format!("{} is a lift of its own", lift.name),
        )?;
        Ok(SortExerciseResponse { workouts: 0 })
    }

    fn sort_exercise_by(
        &mut self,
        req: SortExerciseRequest,
        author: &str,
    ) -> Result<SortExerciseResponse, CoreError> {
        let program = self.account.program.clone();
        let index = program
            .exercises
            .iter()
            .position(|e| e.key == req.exercise)
            .ok_or_else(|| CoreError::NotFound(format!("no lift {:?}", req.exercise)))?;
        let lift = &program.exercises[index];
        let into = req.into.trim();
        let mut next = (*program).clone();
        if into.is_empty() {
            if !lift.unsorted {
                return Ok(SortExerciseResponse { workouts: 0 });
            }
            next.exercises[index].unsorted = false;
            let note = format!("{} is a lift of its own", lift.name);
            self.program_or_refused(next, author, &note)?;
            return Ok(SortExerciseResponse { workouts: 0 });
        }
        let target = program
            .exercises
            .iter()
            .find(|e| e.key == into && e.key != lift.key)
            .ok_or_else(|| CoreError::InvalidArgument(format!("no other lift {into:?}")))?;
        if target.measure != lift.measure {
            return Err(CoreError::InvalidArgument(format!(
                "{} and {} count different things",
                lift.name, target.name
            )));
        }
        let key = lift.key.clone();
        let uses = |r: &WorkoutRecord| r.proposed_sets.iter().any(|s| s.exercise == key);
        if self
            .account
            .workouts
            .iter()
            .any(|r| r.workout.ended_at_ms == 0 && uses(r))
        {
            return Err(CoreError::InvalidArgument(format!(
                "{} is in the workout under way: sort it once it ends",
                lift.name
            )));
        }
        if self.account.overrides.contains_key(&key)
            || self.account.starting_weights.contains_key(&key)
        {
            return Err(CoreError::InvalidArgument(format!(
                "{} has a weight of its own set: sort it in its lift's page",
                lift.name
            )));
        }
        next.exercises.remove(index);
        // The lift it goes into remembers what the import called it: the
        // next import of that name is that lift.
        let names: Vec<String> = std::iter::once(lift.name.clone())
            .chain(lift.also_called.iter().cloned())
            .collect();
        if let Some(into) = next.exercises.iter_mut().find(|e| e.key == target.key) {
            import::remember(into, &names);
        }
        // The program without it, checked against the workouts as they will
        // be, before anything is recorded.
        let mut used = self.account.exercises_used();
        used.remove(&key);
        let mut problems = program::check(&next);
        problems.extend(program::validate_for_account(&next, &used));
        if let Some(p) = problems.iter().find(|p| p.error) {
            return Err(CoreError::InvalidArgument(format!(
                "{}: {}",
                p.path, p.message
            )));
        }
        let moved: Vec<ImportedWorkout> = self
            .account
            .workouts
            .iter()
            .filter(|r| uses(r))
            .map(|r| import::renamed(r, &key, &target.key))
            .collect();
        for workout in &moved {
            self.record(Fact::WorkoutDiscarded(WorkoutDiscarded {
                workout_id: workout
                    .workout
                    .as_ref()
                    .map(|w| w.id.clone())
                    .unwrap_or_default(),
                author: String::new(),
            }))?;
        }
        for chunk in moved.chunks(import::WORKOUTS_PER_EVENT) {
            self.record(Fact::HistoryImported(HistoryImported {
                workouts: chunk.to_vec(),
                starting_weights: Vec::new(),
            }))?;
        }
        let note = format!("{} is {}", lift.name, target.name);
        self.program_or_refused(next, author, &note)?;
        Ok(SortExerciseResponse {
            workouts: moved.len() as i32,
        })
    }
}

impl<'a> View<'a> {
    /// A draft's problems, the account's own included (an exercise it has
    /// history for, left out).
    /// What another app's export holds, and which of the account's lifts
    /// each of its exercises is.
    pub fn preview_import(
        &self,
        req: PreviewImportRequest,
    ) -> Result<PreviewImportResponse, CoreError> {
        let export = import::read(
            &req.csv,
            import_weights(req.unit, req.unit_chosen),
            req.utc_offset_seconds.into(),
        )
        .map_err(|e| CoreError::InvalidArgument(e.0))?;
        Ok(import::preview(
            &export,
            &self.account.program,
            &self.account.workouts,
        ))
    }
}

/// How an import request reads an export's weights: in `unit` whatever
/// the file says when the person picked it, else as the file says.
fn import_weights(unit: i32, chosen: bool) -> import::Weights {
    let unit = unit_from_proto(unit);
    if chosen {
        import::Weights::In(unit)
    } else {
        import::Weights::AsStated(unit)
    }
}
