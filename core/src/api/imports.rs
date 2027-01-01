//! History brought in from a file, and its exercises sorted into lifts.

use super::changes::all_edited;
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
                program.change_exercise(key, |lift| {
                    import::remember(lift, std::slice::from_ref(name));
                });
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
                if program.small() {
                    let given = std::mem::take(&mut lift.weights).into_iter();
                    let given = given.map(|(m, sets)| (m, sets.into())).collect();
                    lift.trains = program::edit::trained(&given, &self.account.muscle_groups)
                        .map_err(CoreError::InvalidArgument)?;
                }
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
        let (workouts, already_here) = import::workouts(
            &export,
            &self.account.program,
            &req.exercises,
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
            // One of their own can still turn out to be another.
            Some(lift) if lift.unsorted || !lift.builtin && !into.trim().is_empty() => lift.clone(),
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
        let (program, _) = all_edited(&self.account.program, &self.account.muscle_groups, &edits)?;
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
            .position(&req.exercise)
            .ok_or_else(|| CoreError::NotFound(format!("no lift {:?}", req.exercise)))?;
        let lift = &program.exercises[index];
        let into = req.into.trim();
        let mut next = (*program).clone();
        if into.is_empty() {
            if !lift.unsorted {
                return Ok(SortExerciseResponse { workouts: 0 });
            }
            next.exercises.update(&lift.key, |e| e.unsorted = false);
            let note = format!("{} is a lift of its own", lift.name);
            self.program_or_refused(next, author, &note)?;
            return Ok(SortExerciseResponse { workouts: 0 });
        }
        // Theirs may have the key the app has since given its own.
        let same_key = into == lift.key && program.small() && !lift.builtin;
        let target = if same_key {
            program::catalogue::exercise(into)
        } else {
            program.exercise(into).filter(|e| e.key != lift.key)
        };
        let target =
            target.ok_or_else(|| CoreError::InvalidArgument(format!("no other lift {into:?}")))?;
        if target.measure != lift.measure {
            return Err(CoreError::InvalidArgument(format!(
                "{} and {} count different things",
                lift.name, target.name
            )));
        }
        if same_key {
            // What was done and planned names it already: with theirs gone,
            // all of it is the app's.
            let note = format!("{} is the app's", lift.name);
            let done = self.account.workouts.iter();
            let done = done.filter(|r| r.proposed_sets.iter().any(|s| s.exercise == into));
            let workouts = done.count() as i32;
            next.exercises.remove(index);
            self.program_or_refused(next, author, &note)?;
            return Ok(SortExerciseResponse { workouts });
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
        if program.small() {
            // Their workouts do the other in its place, once.
            for w in &mut next.workouts {
                if w.exercises.contains(&target.key) {
                    w.exercises.retain(|e| *e != key);
                    w.lifts.remove(&key);
                    for g in &mut w.groups {
                        g.exercises.retain(|e| *e != key);
                    }
                    w.groups.retain(|g| g.exercises.len() > 1);
                }
            }
            program::adopt::rename_lift(&mut next, &key, &target.key);
        }
        // The lift it goes into remembers what the import called it: the
        // next import of that name is that lift.
        let names: Vec<String> = std::iter::once(lift.name.clone())
            .chain(lift.also_called.iter().cloned())
            .collect();
        next.change_exercise(&target.key, |into| {
            import::remember(into, &names);
        });
        // The program without it, checked against the workouts as they will
        // be, before anything is recorded.
        let mut used = self.account.exercises_to_keep();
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

/// Another account's programme with its exercises' muscles said as `ours`
/// says them.
fn in_kind<'p>(theirs: &'p Program, ours: &Program) -> std::borrow::Cow<'p, Program> {
    use std::borrow::Cow;
    match (theirs.small(), ours.small()) {
        (false, true) => Cow::Owned(program::before::converted(theirs, theirs).program),
        (true, false) => {
            let mut out = theirs.clone();
            let mut all: Vec<_> = theirs.all_exercises().into_iter().cloned().collect();
            for e in &mut all {
                let credits = crate::muscles::standard_groups().credits(&e.trains);
                e.weights = credits.iter().map(|(g, n)| (g.id.clone(), *n)).collect();
                e.trains.clear();
            }
            out.exercises = all.into();
            Cow::Owned(out)
        }
        _ => Cow::Borrowed(theirs),
    }
}

/// The account's lift that `theirs`, a lift of another account's, is: the
/// one of its key, else the one of its name, counting the same thing.
fn same_lift(program: &Program, theirs: &program::ExerciseDef) -> Option<String> {
    let counts = |e: &&program::ExerciseDef| e.measure == theirs.measure;
    let name = theirs.name.trim().to_lowercase();
    // A key of their own may be one the app has since used for another.
    let is_it = |e: &&program::ExerciseDef| !program.small() || e.builtin == theirs.builtin;
    let by_key = program.exercise(&theirs.key).filter(counts).filter(is_it);
    by_key
        .or_else(|| {
            program
                .all_exercises()
                .into_iter()
                .filter(counts)
                .find(|e| e.name.trim().to_lowercase() == name)
        })
        .map(|e| e.key.clone())
}

/// `theirs` as a lift of `program`'s own, under a key and a name nothing in
/// it has. Its settings stay behind (they name things of the programme it
/// came from), and so do muscles this account doesn't count.
fn brought_lift(program: &Program, theirs: &program::ExerciseDef) -> program::ExerciseDef {
    let mut lift = theirs.clone();
    lift.settings = Default::default();
    lift.weights
        .retain(|muscle, _| program.muscles.iter().any(|m| &m.key == muscle));
    lift.builtin = false;
    let all = program.all_exercises();
    let name_taken = |name: &str| {
        let name = name.to_lowercase();
        all.iter().any(|e| e.name.to_lowercase() == name)
    };
    let mut n = 2;
    while program.knows(&lift.key) {
        let key: String = theirs.key.chars().take(44).collect();
        lift.key = format!("{key}_{n}");
        n += 1;
    }
    let mut n = 2;
    while name_taken(&lift.name) {
        lift.name = format!("{} {n}", theirs.name);
        n += 1;
    }
    lift
}

/// A finished workout of another account's as it comes into this one: its
/// lifts by this account's keys, out of the session it was done in, and from
/// a workout of this programme's or none.
fn brought_workout(
    record: &WorkoutRecord,
    lifts: &FastMap<String, String>,
    program: &Program,
) -> ImportedWorkout {
    let ours = |key: &mut String| {
        if let Some(lift) = lifts.get(key.as_str()) {
            key.clone_from(lift);
        }
    };
    let mut workout = record.workout.clone();
    workout.session_id.clear();
    if !program.workouts.iter().any(|w| w.id == workout.template_id) {
        workout.template_id.clear();
    }
    let mut proposed_sets = record.proposed_sets.clone();
    for set in &mut proposed_sets {
        ours(&mut set.exercise);
    }
    let mut exercise_logs = record.exercise_logs.clone();
    for decision in exercise_logs.iter_mut().filter_map(|l| l.decision.as_mut()) {
        ours(&mut decision.exercise);
    }
    ImportedWorkout {
        workout: Some(workout),
        proposed_sets,
        completed_sets: record.completed_sets.clone(),
        // Recorded apart, packed: an event of fifty workouts' would be huge.
        heart_rate: Vec::new(),
        exercise_logs,
    }
}

impl<'a> Call<'a> {
    /// Add another account's training to this one: its finished workouts
    /// with their heart rate, the lifts of its own they need, its body
    /// weights and measurements. What is here already (the same workout, the
    /// same reading) isn't added again, and nothing here is changed: its
    /// programme, settings and weights set by hand stay its own.
    pub fn import_account(&mut self, other: &Account) -> Result<(), CoreError> {
        let held: FastSet<&str> = self
            .account
            .workouts
            .iter()
            .map(|r| r.workout.id.as_str())
            .collect();
        let coming: Vec<&WorkoutRecord> = other
            .workouts
            .iter()
            .map(AsRef::as_ref)
            .filter(|r| r.workout.ended_at_ms != 0 && !held.contains(r.workout.id.as_str()))
            .collect();
        let theirs = in_kind(&other.program, &self.account.program);
        let used: BTreeSet<&str> = coming
            .iter()
            .flat_map(|r| &r.proposed_sets)
            .map(|s| s.exercise.as_str())
            .collect();
        let mut program = (*self.account.program).clone();
        let before = program.exercises.len();
        let mut lifts = FastMap::default();
        for theirs in used.iter().filter_map(|key| theirs.exercise(key)) {
            let key = same_lift(&program, theirs).unwrap_or_else(|| {
                let lift = brought_lift(&program, theirs);
                let key = lift.key.clone();
                program.exercises.push(lift);
                key
            });
            lifts.insert(theirs.key.clone(), key);
        }
        let workouts: Vec<ImportedWorkout> = coming
            .iter()
            .map(|r| brought_workout(r, &lifts, &program))
            .collect();
        if program.exercises.len() > before {
            self.program_or_refused(program, AUTHOR_APP, "Lifts from another account")?;
        }
        for chunk in workouts.chunks(import::WORKOUTS_PER_EVENT) {
            self.record(Fact::HistoryImported(HistoryImported {
                workouts: chunk.to_vec(),
                starting_weights: Vec::new(),
            }))?;
        }
        for record in coming.iter().filter(|r| !r.heart_rate.is_empty()) {
            self.record(Fact::HeartRateRecorded(HeartRateRecorded::new(
                &record.workout.id,
                &record.heart_rate,
            )))?;
        }
        for reading in &other.body_weights {
            self.record_body_weight(RecordBodyWeightRequest {
                weight_kg: reading.weight_kg,
                measured_at_ms: reading.measured_at_ms,
                from_health: reading.from_health,
                if_newer: false,
            })?;
        }
        for measure in &other.measures {
            self.import_measure(measure)?;
        }
        Ok(())
    }

    /// Another account's readings of one thing measured, onto this
    /// account's measure of that name and unit, added if there's none.
    fn import_measure(&mut self, theirs: &BodyMeasure) -> Result<(), CoreError> {
        let named = |name: &str, m: &BodyMeasure| m.name.to_lowercase() == name.to_lowercase();
        // The same name in another unit is another measure: it says so.
        let clash = self
            .account
            .measures
            .iter()
            .any(|m| named(&theirs.name, m) && m.unit != theirs.unit);
        let name = if clash {
            format!("{} ({})", theirs.name, theirs.unit)
        } else {
            theirs.name.clone()
        };
        let ours = self.account.measures.iter().find(|m| named(&name, m));
        let (id, held) = match ours {
            Some(m) => (
                m.id.clone(),
                m.readings.iter().map(|r| r.measured_at_ms).collect(),
            ),
            None => {
                let added = self.add_body_measure(AddBodyMeasureRequest {
                    name,
                    unit: theirs.unit.clone(),
                })?;
                (added.id, FastSet::default())
            }
        };
        for reading in &theirs.readings {
            if !held.contains(&reading.measured_at_ms) {
                self.record(Fact::BodyMeasured(BodyMeasured {
                    measured_at_ms: reading.measured_at_ms,
                    values: vec![BodyMeasuredValue {
                        measure_id: id.clone(),
                        value: reading.value,
                    }],
                }))?;
            }
        }
        Ok(())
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

#[cfg(test)]
mod tests {
    use super::*;

    /// A lift another account made comes as a new one, under a key nothing
    /// here has when this account's key means something else; one this
    /// account has by name is that one.
    #[test]
    fn another_accounts_lift_is_ours_by_key_or_name_else_new() {
        let ours = (*Program::builtin_before()).clone();
        let known = ours.exercises[0].clone();
        assert_eq!(same_lift(&ours, &known), Some(known.key.clone()));

        let mut renamed = known.clone();
        renamed.key = "their_own_key".into();
        assert_eq!(same_lift(&ours, &renamed), Some(known.key.clone()));

        let mut other = known.clone();
        other.measure = match known.measure {
            program::Measure::Reps => program::Measure::Seconds,
            _ => program::Measure::Reps,
        };
        other.weights.insert("no_such_muscle".into(), 1.0);
        assert_eq!(same_lift(&ours, &other), None);
        let lift = brought_lift(&ours, &other);
        assert_eq!(lift.key, format!("{}_2", known.key));
        assert_eq!(lift.name, format!("{} 2", known.name));
        let mut program = ours.clone();
        program.exercises.push(lift);
        assert!(!program::check(&program).iter().any(|p| p.error));
    }
}
