//! Starting, changing and ending a workout: the writes.

use super::*;
use crate::pb::{LiftPlan, SetRole};
use crate::workout::planning::{in_range, MAX_WORKING_SETS};

/// The longest motivational quote a workout keeps.
const MAX_MOTIVATION_CHARS: usize = 500;

/// The longest name of who a quote is by that a workout keeps.
const MAX_USERNAME_CHARS: usize = 100;

/// The longest workout note, in characters.
const MAX_WORKOUT_NOTE_CHARS: usize = 2000;

impl<'a> Call<'a> {
    /// A start: the template's exercises and name, and each lift's
    /// decision, planned by the program at the start's time —
    /// all recorded on the event, with the program's id.
    pub fn start_workout(
        &mut self,
        mut req: StartWorkoutRequest,
    ) -> Result<StartWorkoutResponse, CoreError> {
        if let Some(template) = self.account.program.workout(&req.template_id) {
            if req.exercises.is_empty() {
                req.exercises = template.exercises.clone();
            }
            if req.name.is_empty() {
                req.name = template.name.clone();
            }
        }
        let started_at_ms = if req.started_at_ms > 0 {
            req.started_at_ms
        } else {
            self.now_ms
        };
        let exercises = known_exercises(&self.account.program, &req.exercises);
        let template = Some(req.template_id.as_str()).filter(|id| !id.is_empty());
        let decisions = Planner::new(self.account, started_at_ms).starting(template, &exercises);
        check_decisions(&decisions)?;
        if req.name.is_empty() {
            req.name = "Workout".to_string();
        }
        let mut rules = self.account.program.rules_for(&exercises);
        if self.set_options {
            rules.calibration = rules.calibration.stronger();
        }
        let id = self.record(Fact::WorkoutStarted(WorkoutStarted {
            name: req.name,
            unit: self.account.unit().to_proto(),
            started_at_ms,
            template_id: req.template_id,
            decisions,
            motivation: req.motivation.chars().take(MAX_MOTIVATION_CHARS).collect(),
            motivation_by: req.motivation_by.chars().take(MAX_USERNAME_CHARS).collect(),
            rules: Some(Box::new(rules)),
            // True once MIN_APP_VERSION is the release that first reads it:
            // an older app would fold the workout to other sets.
            done_in_order: false,
        }))?;
        Ok(start_workout_response_from_active(
            self.view().workout(&id)?,
            self.now_ms,
        ))
    }

    /// Throw a workout away: it is gone from the account.
    pub fn discard_workout(
        &mut self,
        req: DiscardWorkoutRequest,
    ) -> Result<DiscardWorkoutResponse, CoreError> {
        self.discard_workout_by(req.workout_id, String::new())?;
        Ok(DiscardWorkoutResponse {})
    }

    /// A workout thrown away by `author` (empty: the person).
    pub(super) fn discard_workout_by(
        &mut self,
        workout_id: String,
        author: String,
    ) -> Result<(), CoreError> {
        self.record(Fact::WorkoutDiscarded(WorkoutDiscarded {
            workout_id,
            author,
        }))?;
        Ok(())
    }

    pub fn end_workout(&mut self, req: EndWorkoutRequest) -> Result<EndWorkoutResponse, CoreError> {
        let id = req.workout_id.clone();
        self.mutate(workout_mutation::Mutation::EndWorkout(req))?;
        let view = self.view();
        let record = view.workout(&id)?;
        Ok(EndWorkoutResponse {
            workout: Some(record.workout.clone()),
        })
    }

    /// New lifts mid-workout (one already in it is not added again),
    /// planned now around the lifts still in it,
    /// which keep their decisions.
    fn add_exercises(&mut self, req: AddExercisesRequest) -> Result<String, CoreError> {
        let record = self.view().workout(&req.workout_id)?;
        // Each lift still in it once, by its latest decision: one removed
        // and added again has an older log too.
        let planned: Vec<ExerciseDecision> = record
            .exercise_logs
            .iter()
            .filter_map(|log| log.decision.as_ref())
            .filter(|d| {
                record
                    .decision(&d.exercise)
                    .is_some_and(|latest| std::ptr::eq(latest, *d))
            })
            .filter(|d| {
                record
                    .proposed_sets
                    .iter()
                    .any(|s| s.exercise == d.exercise && !s.cancelled)
            })
            .cloned()
            .collect();
        let added: Vec<String> = known_exercises(&self.account.program, &req.exercises)
            .into_iter()
            .filter(|ex| planned.iter().all(|d| &d.exercise != ex))
            .collect();
        if added.is_empty() {
            return Err(CoreError::FailedPrecondition(
                "Every lift is in the workout already".into(),
            ));
        }
        let template = Some(record.workout.template_id.as_str()).filter(|id| !id.is_empty());
        let planner = Planner::new(self.account, self.now_ms);
        let mut decisions = planner.workout(template, &added, &planned);
        for plan in &req.lifts {
            if let Some(d) = decisions.iter_mut().find(|d| d.exercise == plan.exercise) {
                as_asked(&planner, d, plan)?;
            }
        }
        check_decisions(&decisions)?;
        self.record(Fact::ExercisesAdded(ExercisesAdded {
            workout_id: req.workout_id,
            definitions: self.account.program.definitions(&added),
            decisions,
        }))
    }

    /// Several changes in one go. One that can't apply — a set already
    /// gone, a workout already over — is skipped and the rest still apply.
    /// One the core refuses (`check`: a done set out of range, the undo of
    /// a rung whose append was lifted) ends the call with an error, so the
    /// app can say why; any before it are already recorded on the `Call`,
    /// and the store goes back to its file, so on the phone nothing of the
    /// call is kept. New lifts are planned here (`add_exercises`).
    pub fn append_workout_mutations(
        &mut self,
        req: AppendWorkoutMutationsRequest,
    ) -> Result<AppendWorkoutMutationsResponse, CoreError> {
        let mut workout_id = None;
        for mutation in req.mutations {
            // An empty one (or a kind this build doesn't know) is skipped
            // like any other that can't apply.
            let Some(payload) = mutation.mutation else {
                continue;
            };
            match payload {
                workout_mutation::Mutation::AddExercises(add) => {
                    workout_id.get_or_insert_with(|| add.workout_id.clone());
                    // One the core refuses for how it is asked for says so;
                    // one already in the workout is skipped.
                    if let Err(e @ CoreError::InvalidArgument(_)) = self.add_exercises(add) {
                        return Err(e);
                    }
                }
                workout_mutation::Mutation::WriteNote(note) => {
                    workout_id.get_or_insert_with(|| note.workout_id.clone());
                    let _ = self.write_workout_note(note);
                }
                other => {
                    let mut fact = workout_fact(other, self.now_ms);
                    // Written once every app reads it, as a change taken
                    // back is: both are of the same release.
                    match &mut fact {
                        Fact::ExercisesGrouped(f) => f.sets_to_come = self.revert_changes,
                        Fact::ExercisesUngrouped(f) => f.sets_to_come = self.revert_changes,
                        _ => {}
                    }
                    workout_id
                        .get_or_insert_with(|| fact.workout_id().unwrap_or_default().to_string());
                    self.check(&fact)?;
                    let _ = self.record(fact);
                }
            }
        }
        Ok(AppendWorkoutMutationsResponse {
            event_ids: self.workout_events(),
            workout_state: match workout_id {
                Some(id) => self.view().workout_response(&id).ok(),
                None => None,
            },
        })
    }

    /// A note written during a workout, or one changed or removed. A new
    /// one takes the event's id, and its time is when it was written.
    pub fn write_workout_note(&mut self, req: WriteWorkoutNoteRequest) -> Result<(), CoreError> {
        let text = req.text.trim();
        if text.chars().count() > MAX_WORKOUT_NOTE_CHARS {
            return Err(CoreError::InvalidArgument("That note is too long".into()));
        }
        // A note already submitted stays submitted.
        let submitted = !req.note_id.is_empty()
            && self.account.workout(&req.workout_id).is_some_and(|w| {
                w.workout
                    .notes
                    .iter()
                    .any(|n| n.id == req.note_id && !n.draft)
            });
        let note_id = if req.note_id.is_empty() {
            if text.is_empty() {
                return Err(CoreError::InvalidArgument("An empty note".into()));
            }
            let about_a_set = !req.set_id.is_empty();
            if about_a_set
                && !self
                    .account
                    .workout(&req.workout_id)
                    .is_some_and(|w| w.proposed_sets.iter().any(|s| s.id == req.set_id))
            {
                return Err(CoreError::NotFound("No such set".into()));
            }
            self.next_event_id()
        } else {
            req.note_id
        };
        self.record(Fact::WorkoutNoted(WorkoutNoted {
            workout_id: req.workout_id,
            note_id,
            text: text.to_string(),
            set_id: req.set_id,
            draft: req.draft && !submitted,
        }))?;
        Ok(())
    }

    /// A finished workout's heart rate, whole, as one event. Not an RPC: the
    /// phone gathers readings while the workout runs and records them once
    /// it has ended (`app/native`'s store).
    /// Readings outside the workout (before its start, after its end) are
    /// left out.
    pub fn record_heart_rate(
        &mut self,
        workout_id: &str,
        samples: &[WorkoutHeartRatePoint],
    ) -> Result<(), CoreError> {
        let record = self
            .account
            .workout(workout_id)
            .ok_or_else(|| CoreError::NotFound("Workout not found".into()))?;
        let within: Vec<WorkoutHeartRatePoint> = samples
            .iter()
            .filter(|s| within_workout(&record.workout, s.sampled_at_ms))
            .cloned()
            .collect();
        self.record(Fact::HeartRateRecorded(HeartRateRecorded::new(
            workout_id, &within,
        )))?;
        Ok(())
    }

    /// Move a finished workout's end earlier (a correction: a workout left
    /// running after its last set). Not an RPC.
    pub fn move_workout_end(
        &mut self,
        workout_id: &str,
        ended_at_ms: i64,
    ) -> Result<(), CoreError> {
        self.record(Fact::WorkoutEndMoved(WorkoutEndMoved {
            workout_id: workout_id.to_string(),
            ended_at_ms,
        }))?;
        Ok(())
    }
}

/// `d` as the person asked for the lift: its weight, sets, reps and the rest
/// in place of what the program gives. Given a weight, a lift never done
/// skips the ramp that finds one; without, it ramps, and only straight
/// sets' numbers can be given. Reps without a weight get the one the max
/// gives for them.
fn as_asked(planner: &Planner, d: &mut ExerciseDecision, plan: &LiftPlan) -> Result<(), CoreError> {
    let invalid = |why: &str| Err(CoreError::InvalidArgument(why.into()));
    if let Some(weight) = plan.weight {
        if !(0.0..=2000.0).contains(&weight) {
            return invalid("Weight out of range");
        }
        d.weight = weight;
        d.calibration = false;
        d.reasons.clear();
    }
    if d.calibration && !plan.each.is_empty() {
        return invalid("It finds its weight first: give a weight for sets of its own");
    }
    let sets = plan.sets.unwrap_or(plan.each.len() as i32);
    let counted = plan.sets.is_some() || !plan.each.is_empty();
    if counted
        && (!(1..=MAX_WORKING_SETS).contains(&sets) || plan.each.len() as i32 > MAX_WORKING_SETS)
    {
        return invalid("Sets out of range");
    }
    let in_reach = |reps: i32| (0..=1000).contains(&reps);
    let rests = |rest: i32| (0..=3600).contains(&rest);
    if plan.reps.is_some_and(|r| r < 1 || !in_reach(r))
        || plan.rest_seconds.is_some_and(|r| !rests(r))
        || !in_range(None, None, plan.rep_ms, None)
        || plan.each.iter().any(|s| {
            !in_reach(s.reps)
                || !rests(s.rest_seconds)
                || !(0.0..=2000.0).contains(&s.weight)
                || !(0.0..=1.5).contains(&s.fraction)
                || !in_range(s.measure, Some(s.every_seconds), s.rep_ms, Some(s.style))
        })
    {
        return invalid("Out of range");
    }
    if let Some(warmups) = plan.warmups {
        d.warmups = warmups && !d.calibration;
    }
    if let Some(rep_ms) = plan.rep_ms {
        d.rep_ms = rep_ms;
    }
    if plan.sets.is_some() || !plan.each.is_empty() {
        d.sets = sets;
        d.scheme_sets.clear();
        d.scheme.clear();
    }
    match plan.reps {
        Some(reps) if plan.weight.is_some() => d.reps = reps,
        Some(reps) => planner.at_reps(d, reps),
        None => {}
    }
    if let Some(rest) = plan.rest_seconds {
        d.rest_seconds = rest;
        for set in &mut d.scheme_sets {
            set.rest_seconds = rest;
        }
    }
    if !plan.each.is_empty() {
        d.sets = plan
            .each
            .iter()
            .filter(|s| !matches!(s.role(), SetRole::Drop | SetRole::Mini))
            .count() as i32;
        d.scheme_sets = plan.each.clone();
    }
    Ok(())
}

/// The longest a workout runs on after its last set: that set's rest, or
/// this, whichever is shorter. Time after it is not training.
pub const END_AFTER_LAST_SET_MS: i64 = 5 * 60_000;

/// When a workout ends: when asked (`requested`), but no later than its last
/// set's end plus that set's rest (`END_AFTER_LAST_SET_MS` at most), so
/// a workout left running after it finished stops where the training did.
/// One with no set done ends when asked. The start always counts.
pub fn trimmed_end(record: &WorkoutRecord, requested: i64) -> i64 {
    let Some(last) = record.completed_sets.iter().max_by_key(|c| c.ended_at_ms) else {
        return requested;
    };
    let rest = last
        .rest_until_ms
        .saturating_sub(last.ended_at_ms)
        .clamp(0, END_AFTER_LAST_SET_MS);
    requested.min(last.ended_at_ms + rest).max(last.ended_at_ms)
}

/// Whether a heart-rate reading (unix ms) falls within the workout: from its
/// start to its end, or on while it runs.
fn within_workout(workout: &Workout, sampled_at_ms: i64) -> bool {
    sampled_at_ms >= workout.started_at_ms
        && (workout.ended_at_ms == 0 || sampled_at_ms <= workout.ended_at_ms)
}

/// A change to a workout as the fact it records, its times decided: a time
/// of 0 is `now`. New lifts are planned by the caller first.
pub(super) fn workout_fact(mutation: workout_mutation::Mutation, now_ms: i64) -> Fact {
    use workout_mutation::Mutation as M;
    let or_now = |at: i64| if at > 0 { at } else { now_ms };
    match mutation {
        M::StartSet(r) => Fact::SetStarted(SetStarted {
            workout_id: r.workout_id,
            proposed_set_id: r.proposed_set_id,
            started_at_ms: or_now(r.started_at_ms),
        }),
        M::CompleteSet(r) => Fact::SetCompleted(SetCompleted {
            workout_id: r.workout_id,
            proposed_set_id: r.proposed_set_id,
            actual_reps: r.actual_reps,
            actual_weight: r.actual_weight,
            completed_at_ms: or_now(r.completed_at_ms),
        }),
        M::EditCompletedSet(r) => Fact::SetEdited(SetEdited {
            workout_id: r.workout_id,
            completed_set_id: r.completed_set_id,
            actual_reps: r.actual_reps,
            actual_weight: r.actual_weight,
        }),
        M::DeleteCompletedSet(r) => Fact::SetUndone(SetUndone {
            workout_id: r.workout_id,
            completed_set_id: r.completed_set_id,
        }),
        M::AnswerRung(r) => Fact::RungAnswered(RungAnswered {
            workout_id: r.workout_id,
            proposed_set_id: r.proposed_set_id,
            reps_left: r.reps_left,
            jump_lb: r.jump_lb,
        }),
        M::AnswerEffort(r) => Fact::EffortAnswered(EffortAnswered {
            workout_id: r.workout_id,
            proposed_set_id: r.proposed_set_id,
            reps_left: r.reps_left,
        }),
        M::AnswerLift(r) => Fact::LiftAnswered(LiftAnswered {
            workout_id: r.workout_id,
            exercise: r.exercise,
            answer: r.answer,
        }),
        M::SkipWarmups(r) => Fact::WarmupsSkipped(WarmupsSkipped {
            workout_id: r.workout_id,
            exercise: r.exercise,
            proposed_set_id: r.proposed_set_id,
        }),
        // Planned by `Call::add_exercises`; one reaching here has no
        // decisions, and `Call::check` refuses it.
        M::AddExercises(r) => Fact::ExercisesAdded(ExercisesAdded {
            workout_id: r.workout_id,
            ..Default::default()
        }),
        M::AdjustExerciseWeight(r) => Fact::ExerciseAdjusted(ExerciseAdjusted {
            workout_id: r.workout_id,
            exercise: r.exercise,
            working_weight: r.working_weight,
            target_reps: r.target_reps,
            sets: r.sets,
        }),
        M::RemoveExercise(r) => Fact::ExerciseRemoved(ExerciseRemoved {
            workout_id: r.workout_id,
            exercise: r.exercise,
        }),
        M::ReorderExercises(r) => Fact::ExercisesReordered(ExercisesReordered {
            workout_id: r.workout_id,
            exercises: r.exercises,
        }),
        M::PlanSets(r) => Fact::SetsPlanned(SetsPlanned {
            workout_id: r.workout_id,
            lifts: r.lifts,
            sets: r
                .sets
                .into_iter()
                .map(|p| SetPlanned {
                    proposed_set_id: p.proposed_set_id,
                    target_weight: p.target_weight,
                    target_reps: p.target_reps,
                    rest_seconds: p.rest_seconds,
                    amrap: p.amrap,
                    tempo: p.tempo,
                    skipped: p.skipped,
                    cancelled: p.cancelled,
                    measure: p.measure,
                    every_seconds: p.every_seconds,
                    rep_ms: p.rep_ms,
                    style: p.style,
                })
                .collect(),
        }),
        M::GroupExercises(r) => Fact::ExercisesGrouped(ExercisesGrouped {
            workout_id: r.workout_id,
            exercises: r.exercises,
            rest_seconds: r.rest_seconds,
            sets_to_come: false,
        }),
        M::UngroupExercises(r) => Fact::ExercisesUngrouped(ExercisesUngrouped {
            workout_id: r.workout_id,
            exercises: r.exercises,
            sets_to_come: false,
        }),
        M::SetSession(r) => Fact::SessionSet(SessionSet {
            workout_id: r.workout_id,
            session_id: r.session_id,
        }),
        // Given its id by `Call::write_workout_note`; one reaching here is
        // a change to a note that has one.
        M::WriteNote(r) => Fact::WorkoutNoted(WorkoutNoted {
            workout_id: r.workout_id,
            note_id: r.note_id,
            text: r.text,
            set_id: r.set_id,
            draft: r.draft,
        }),
        M::EndWorkout(r) => Fact::WorkoutEnded(WorkoutEnded {
            workout_id: r.workout_id,
            ended_at_ms: or_now(r.ended_at_ms),
            rating: r.rating.map(|r| r.clamp(0, 4)),
        }),
    }
}
