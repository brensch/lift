//! Changes sent to the account (`ChangeProposed`): proposed, answered and withdrawn.

use super::*;
use crate::account::ChangeAnswer;

/// How many changes one person (with their assistants) may have waiting
/// on an account, so nobody can grow its durable log without bound: room
/// for an assistant through a workout, or sorting an import. Each has a
/// count of their own, so a friend's never keep out the person's own.
pub const MAX_WAITING_PER_SENDER: usize = 20;

/// Why a change that does nothing isn't kept for the person to answer.
pub const NOTHING_CHANGES: &str = "It changes nothing: all of it is so already";

/// Whether two accounts stand the same: all but what was sent to them and
/// the history of their programmes.
fn same_standing(a: &Account, b: &Account) -> bool {
    a.program == b.program
        && a.muscle_groups == b.muscle_groups
        && a.settings == b.settings
        && a.starting_weights == b.starting_weights
        && a.overrides == b.overrides
        && a.workouts == b.workouts
        && a.active_workout_id == b.active_workout_id
        && a.body_weights == b.body_weights
        && a.measures == b.measures
        && a.phase_start == b.phase_start
}

impl<'a> Call<'a> {
    /// Run `f` on a copy of the account: what it records is kept only if
    /// it succeeds; on an error the account and the call are as they were.
    pub(super) fn all_or_none<R>(
        &mut self,
        f: impl FnOnce(&mut Call<'_>) -> Result<R, CoreError>,
    ) -> Result<R, CoreError> {
        let mut account = self.account.clone();
        let mut trial = Call {
            set_options: self.set_options,
            revert_changes: self.revert_changes,
            account: &mut account,
            now_ms: self.now_ms,
            utc_offset_seconds: self.utc_offset_seconds,
            event_id: self.event_id.clone(),
            events: self.events.clone(),
        };
        let result = f(&mut trial)?;
        let Call {
            events,
            utc_offset_seconds,
            ..
        } = trial;
        *self.account = account;
        self.events = events;
        self.utc_offset_seconds = utc_offset_seconds;
        Ok(result)
    }

    /// Changes to a workout, each of which must record something: one
    /// that can't apply to the workout as the ones before it left it (a
    /// set already done, a lift not in it) is an error, and then nothing
    /// is recorded. What an assistant's changes and an accepted change go
    /// through; the app's own batches skip such a change instead
    /// (`append_workout_mutations`).
    pub fn apply_workout_changes(
        &mut self,
        mutations: Vec<WorkoutMutation>,
    ) -> Result<AppendWorkoutMutationsResponse, CoreError> {
        if mutations.is_empty() {
            return Err(CoreError::InvalidArgument("No changes to make".into()));
        }
        self.all_or_none(|call| {
            let mut response = AppendWorkoutMutationsResponse::default();
            for (i, mutation) in mutations.into_iter().enumerate() {
                let before = call.events.len();
                let refused = call
                    .append_workout_mutations(AppendWorkoutMutationsRequest {
                        mutations: vec![mutation],
                    })
                    .map(|r| response = r)
                    .err();
                if refused.is_some() || call.events.len() == before {
                    return Err(CoreError::FailedPrecondition(format!(
                        "changes[{i}] can't apply to the workout as it stands{}; nothing changed",
                        refused.map(|r| format!(" ({r})")).unwrap_or_default()
                    )));
                }
            }
            Ok(response)
        })
    }

    /// A change sent to the account (`from` its own person's assistant, a
    /// friend, or theirs), recorded for the person to answer. Refused,
    /// recording nothing, when any of it doesn't apply to the account as it
    /// is (nobody is asked about a change that can't be made), or past
    /// `MAX_WAITING_PER_SENDER`. Times left out are filled in now; the
    /// programme it was made against is the account's now. Returns the
    /// change's id.
    ///
    /// A sender has one programme change waiting at most: one more takes
    /// the place of the first, which is withdrawn. `replacing` is that one,
    /// as the sender knew of it (empty: none). Refused when another waits:
    /// it was made without it, and would silently undo it. Theirs to a
    /// workout that's over are withdrawn as well.
    ///
    /// With `set_options`, that is so of a change to the workout under way
    /// too: the one waiting is what [`View::waiting_change`] says, and its
    /// withdrawal names this one, so an accept of it made before the phone
    /// heard still counts.
    pub fn propose_change(
        &mut self,
        proposed: ChangeProposed,
        replacing: &str,
    ) -> Result<String, CoreError> {
        let ChangeProposed {
            ops,
            note,
            title,
            from,
            from_name,
            via,
            ..
        } = proposed;
        if from.trim().is_empty() {
            return Err(CoreError::InvalidArgument(
                "A change is from someone".into(),
            ));
        }
        if ops.is_empty() || ops.len() > MAX_CHANGE_OPS {
            return Err(CoreError::InvalidArgument(format!(
                "A change does 1 to {MAX_CHANGE_OPS} things"
            )));
        }
        let ops = ops
            .into_iter()
            .map(|op| self.decided(op))
            .collect::<Result<Vec<_>, _>>()?;
        let proposed = ChangeProposed {
            ops,
            note: note.chars().take(MAX_NOTE_CHARS).collect(),
            title: title.chars().take(60).collect(),
            from,
            from_name: from_name.chars().take(60).collect(),
            via: via.chars().take(60).collect(),
            program_id: self.account.program_id().to_string(),
        };
        if !proposed.is_sane() {
            return Err(CoreError::InvalidArgument(format!(
                "A programme in a change is at most {} KB, with no error in it, and a workout's \
                 changes 1 to {MAX_CHANGE_MUTATIONS}",
                MAX_CHANGE_PROGRAM_BYTES / 1000
            )));
        }
        // Each op as it would be made now, on a copy: nothing is kept.
        {
            let mut copy = self.account.clone();
            let mut dry = Call::new(&mut copy, self.now_ms, self.event_id.clone());
            dry.set_options = self.set_options;
            dry.utc_offset_seconds = self.utc_offset_seconds;
            let change = crate::account::Change {
                id: String::new(),
                at_ms: self.now_ms,
                proposed: proposed.clone(),
                answer: None,
                base: 0,
                base_small: 0,
                replaced_by: String::new(),
                said: Vec::new(),
            };
            dry.run_ops(&change, false)?;
            dry.run_ops(&change, true)?;
            if same_standing(self.account, &copy) {
                return Err(CoreError::FailedPrecondition(NOTHING_CHANGES.into()));
            }
        }
        self.all_or_none(|call| {
            let one_waits = call.set_options && goes_on(call.account, &proposed);
            let mut replaced = None;
            if one_waits || sets_program(&proposed) {
                let view = call.view();
                let waiting = if one_waits {
                    view.waiting_change(&proposed.from, &proposed.via)
                } else {
                    view.waiting_program(&proposed.from, &proposed.via)
                }
                .map(|c| c.id.clone());
                if waiting.as_deref().unwrap_or_default() != replacing {
                    return Err(CoreError::FailedPrecondition(match waiting {
                        Some(id) => format!(
                            "another change of theirs, {id}, is waiting, and this one was made \
                             without it"
                        ),
                        None => "the change it goes on from was answered since".into(),
                    }));
                }
                if let Some(change_id) = waiting.filter(|_| !one_waits) {
                    call.record(Fact::ChangeAnswered(ChangeAnswered {
                        said: call.said(&change_id),
                        change_id,
                        withdrawn: true,
                        ..Default::default()
                    }))?;
                } else if one_waits && !replacing.is_empty() {
                    replaced = Some(replacing.to_string());
                }
            }
            // What they sent for a workout that's over goes: it can't be
            // made any more, and a new one says where they're up to.
            let over: Vec<String> = call
                .account
                .changes
                .iter()
                .filter(|c| c.answer.is_none() && c.proposed.from == proposed.from)
                .filter(|c| workout_over(call.account, c) && replaced.as_ref() != Some(&c.id))
                .map(|c| c.id.clone())
                .collect();
            for change_id in over {
                call.record(Fact::ChangeAnswered(ChangeAnswered {
                    said: call.said(&change_id),
                    change_id,
                    withdrawn: true,
                    ..Default::default()
                }))?;
            }
            let theirs = call
                .account
                .changes
                .iter()
                .filter(|c| c.answer.is_none() && c.proposed.from == proposed.from)
                .filter(|c| replaced.as_ref() != Some(&c.id))
                .count();
            if theirs >= MAX_WAITING_PER_SENDER {
                return Err(CoreError::FailedPrecondition(format!(
                    "{MAX_WAITING_PER_SENDER} changes from them are already waiting to be answered"
                )));
            }
            let id = call.record(Fact::ChangeProposed(proposed))?;
            if let Some(change_id) = replaced {
                call.record(Fact::ChangeAnswered(ChangeAnswered {
                    said: call.said(&change_id),
                    change_id,
                    withdrawn: true,
                    replaced_by: id.clone(),
                    ..Default::default()
                }))?;
            }
            Ok(id)
        })
    }

    /// An op as it is stored: times and the phases' offset filled in. A set
    /// to start keeps none: it starts as the person says yes.
    fn decided(&self, op: ChangeOp) -> Result<ChangeOp, CoreError> {
        use workout_mutation::Mutation as M;
        let or_now = |at_ms: i64| if at_ms > 0 { at_ms } else { self.now_ms };
        Ok(match op {
            ChangeOp::SetProgram {
                program,
                edits,
                note,
            } => ChangeOp::SetProgram {
                program,
                edits: program::edit::as_kept(
                    &self.account.program,
                    &self.account.muscle_groups,
                    &edits,
                )
                .map_err(CoreError::InvalidArgument)?,
                note,
            },
            ChangeOp::BodyWeight {
                weight_kg,
                measured_at_ms,
            } => ChangeOp::BodyWeight {
                weight_kg,
                measured_at_ms: or_now(measured_at_ms),
            },
            ChangeOp::StartPhase {
                phase_id,
                deload,
                utc_offset_seconds,
            } => ChangeOp::StartPhase {
                phase_id,
                deload,
                utc_offset_seconds: Some(utc_offset_seconds.unwrap_or(self.utc_offset_seconds)),
            },
            ChangeOp::Workout {
                workout_id,
                mut mutations,
            } => {
                for mutation in &mut mutations {
                    let Some(m) = &mut mutation.mutation else {
                        return Err(CoreError::InvalidArgument("An empty workout change".into()));
                    };
                    match m {
                        M::CompleteSet(r) => r.completed_at_ms = or_now(r.completed_at_ms),
                        M::EndWorkout(r) => r.ended_at_ms = or_now(r.ended_at_ms),
                        // Who they train with is asked and answered between
                        // the two of them, never by a change.
                        M::SetSession(_) => {
                            return Err(CoreError::InvalidArgument(
                                "A change can't say who they train with".into(),
                            ))
                        }
                        _ => {}
                    }
                    if mutation_workout(m) != workout_id {
                        return Err(CoreError::InvalidArgument(
                            "Each change is to the workout the op names".into(),
                        ));
                    }
                }
                ChangeOp::Workout {
                    workout_id,
                    mutations,
                }
            }
            op => op,
        })
    }

    /// A change's ops, in order, through the calls the person's own writes
    /// make: those to the workout under way (`live`), or the rest. The
    /// first that can't be made is the error (anything before it already
    /// recorded on this call: run it in `all_or_none`). One whose moment
    /// has passed is a `FailedPrecondition`, in words for the person.
    fn run_ops(&mut self, change: &crate::account::Change, live: bool) -> Result<(), CoreError> {
        let proposed = &change.proposed;
        let author = author_from(&proposed.from, &proposed.from_name);
        for op in &proposed.ops {
            let is_live = match op {
                ChangeOp::Workout { .. } => true,
                // Thrown away under way, it is that workout's own event,
                // which who they train with hears.
                ChangeOp::Discard { workout_id } => self.account.active_workout_id == *workout_id,
                _ => false,
            };
            if live != is_live {
                continue;
            }
            match op {
                ChangeOp::SetProgram {
                    program,
                    edits,
                    note,
                } => {
                    let note = if note.is_empty() {
                        &proposed.note
                    } else {
                        note
                    };
                    let groups = &self.account.muscle_groups;
                    let (program, groups) =
                        program_sent(&self.account.program, groups, program, edits)?;
                    let problems = self.record_edited(program, Some(groups), &author, note)?;
                    if problems.iter().any(|p| p.error) {
                        return Err(CoreError::InvalidArgument(first_error(&problems)));
                    }
                }
                ChangeOp::SetWeight(set) if set.clear_sets => {
                    self.record(Fact::OverrideSet(set.clone()))?;
                }
                ChangeOp::SetWeight(set) => {
                    self.set_override(SetOverrideRequest {
                        exercise: set.exercise.clone(),
                        weight: set.weight,
                        reps: set.reps,
                        sets: set.sets,
                    })?;
                }
                ChangeOp::BodyWeight {
                    weight_kg,
                    measured_at_ms,
                } => {
                    // One already held is as good as recorded.
                    self.record_body_weight(RecordBodyWeightRequest {
                        weight_kg: *weight_kg,
                        measured_at_ms: *measured_at_ms,
                        ..Default::default()
                    })?;
                }
                ChangeOp::StartPhase {
                    phase_id,
                    deload,
                    utc_offset_seconds,
                } => {
                    self.start_phase(StartPhaseRequest {
                        phase_id: phase_id.clone(),
                        deload: *deload,
                        utc_offset_seconds: *utc_offset_seconds,
                    })?;
                }
                ChangeOp::Discard { workout_id } => {
                    if let Some(why) = discard_lapsed(self.account, workout_id, change.at_ms) {
                        return Err(CoreError::FailedPrecondition(why));
                    }
                    self.discard_workout_by(workout_id.clone(), author.clone())?;
                }
                ChangeOp::SortLift {
                    exercise,
                    into,
                    weights,
                    equipment,
                } => {
                    self.sort_lift(exercise, into, weights, equipment, &author)?;
                }
                ChangeOp::Workout {
                    workout_id,
                    mutations,
                } => self.run_workout_ops(workout_id, mutations)?,
            }
        }
        Ok(())
    }

    /// A change's changes to one workout, each against it as the ones
    /// before left it; a set one of them makes is called by its name in the
    /// later ones (`NewSets`).
    pub(super) fn run_workout_ops(
        &mut self,
        workout_id: &str,
        mutations: &[WorkoutMutation],
    ) -> Result<(), CoreError> {
        if let Some(why) = lapsed(self.account, workout_id, mutations) {
            return Err(CoreError::FailedPrecondition(why));
        }
        let mut new = NewSets::of(self.account, workout_id);
        for mutation in mutations {
            let mut mutation = mutation.clone();
            if let (Some(record), Some(m)) =
                (self.account.workout(workout_id), &mut mutation.mutation)
            {
                new.to_ids(m);
                if let Some(why) = moment_passed(record, m) {
                    return Err(CoreError::FailedPrecondition(why));
                }
                not_before_the_last_set(record, m);
            }
            self.apply_workout_changes(vec![mutation])?;
            new.applied(self.account, workout_id);
        }
        Ok(())
    }

    /// Accept a waiting change (everything it does recorded, as the person
    /// would, or none of it) or decline it. An accept that no longer
    /// applies (a workout it changes is over, a set it changes is done, a
    /// lift it sets by hand is gone) records nothing and says why. Several
    /// are answered in order, each on its own: one the ones before it left
    /// with nothing to do goes on waiting, and says why.
    pub fn answer_change(
        &mut self,
        req: AnswerChangeRequest,
    ) -> Result<AnswerChangeResponse, CoreError> {
        let ids: Vec<String> = if req.change_ids.is_empty() {
            vec![req.change_id.clone()]
        } else {
            req.change_ids.clone()
        };
        let mut changes = Vec::with_capacity(ids.len());
        for id in &ids {
            let change = self
                .account
                .changes
                .iter()
                .find(|c| &c.id == id && c.answer.is_none())
                .cloned()
                .ok_or_else(|| CoreError::NotFound("No waiting change with that id".into()))?;
            changes.push(change);
        }
        let mut problem = String::new();
        for change in &changes {
            if !req.accept {
                self.record(Fact::ChangeAnswered(ChangeAnswered {
                    change_id: change.id.clone(),
                    said: self.said(&change.id),
                    ..Default::default()
                }))?;
            } else if let Err(error) = self.all_or_none(|call| call.accept_change(change)) {
                if problem.is_empty() {
                    problem = why_not(change, error);
                }
            }
        }
        Ok(AnswerChangeResponse { problem })
    }

    /// One waiting change accepted: what it does to the account decided
    /// (on a copy, as the person would do it) and recorded inside the
    /// answer, so it lands with the answer or not at all; then its changes
    /// to the workout under way, that workout's own events.
    pub(super) fn accept_change(
        &mut self,
        change: &crate::account::Change,
    ) -> Result<(), CoreError> {
        let mut copy = self.account.clone();
        let mut trial = Call {
            // Decided when it was sent: accepting it asks nothing more.
            set_options: true,
            revert_changes: true,
            account: &mut copy,
            now_ms: self.now_ms,
            utc_offset_seconds: self.utc_offset_seconds,
            event_id: self.event_id.clone(),
            events: Vec::new(),
        };
        trial.run_ops(change, false)?;
        let said = self.said(&change.id);
        // The marker, where one is needed, goes before the answer by itself.
        let marker = marker_id(&self.event_id);
        let made = trial.events.into_iter().filter(|e| e.id != marker);
        let facts: Vec<Fact> = made.map(|e| e.fact).collect();
        if let Some(fact) = facts.iter().find(|f| !ChangeAnswered::carries(f)) {
            return Err(CoreError::FailedPrecondition(format!(
                "an accepted change recorded {}",
                fact.name()
            )));
        }
        self.record(Fact::ChangeAnswered(ChangeAnswered {
            change_id: change.id.clone(),
            accepted: true,
            withdrawn: false,
            facts,
            replaced_by: String::new(),
            said,
        }))?;
        self.run_ops(change, true)
    }

    /// What the waiting change `id` does, as its card says it now: kept with
    /// its answer, since afterwards nothing can tell what was there before.
    /// Only where small muscles are counted, by apps that all read it.
    fn said(&self, id: &str) -> Vec<String> {
        let changes = self.account.changes.iter();
        let change = changes.filter(|_| self.account.program.small());
        let Some(change) = change.clone().find(|c| c.id == id) else {
            return Vec::new();
        };
        let steps = self.view().steps_of(change);
        let (most, longest) = crate::events::MAX_SAID;
        let lines = steps.iter().flat_map(does).take(most);
        lines
            .map(|line| line.chars().take(longest).collect())
            .collect()
    }

    /// One change of `from`'s taken back. An answered one is an error that
    /// says how it was answered.
    pub fn withdraw_change(&mut self, from: &str, id: &str) -> Result<(), CoreError> {
        let change = self
            .account
            .changes
            .iter()
            .find(|c| c.id == id && c.proposed.from == from)
            .ok_or_else(|| CoreError::NotFound(format!("no change {id:?} of yours")))?;
        if let Some((answer, _)) = change.answer {
            return Err(CoreError::FailedPrecondition(format!(
                "change {id} was answered already: {}",
                match answer {
                    ChangeAnswer::Accepted => "accepted",
                    ChangeAnswer::Declined => "declined",
                    ChangeAnswer::Withdrawn => "withdrawn",
                }
            )));
        }
        self.record(Fact::ChangeAnswered(ChangeAnswered {
            change_id: id.to_string(),
            said: self.said(id),
            withdrawn: true,
            ..Default::default()
        }))?;
        Ok(())
    }

    /// Every change from `from` still waiting, withdrawn: their access to
    /// the account is gone. Returns how many.
    pub fn withdraw_changes(&mut self, from: &str) -> Result<usize, CoreError> {
        let waiting: Vec<String> = self
            .account
            .changes
            .iter()
            .filter(|c| c.answer.is_none() && c.proposed.from == from)
            .map(|c| c.id.clone())
            .collect();
        for change_id in &waiting {
            self.record(Fact::ChangeAnswered(ChangeAnswered {
                change_id: change_id.clone(),
                said: self.said(change_id),
                withdrawn: true,
                ..Default::default()
            }))?;
        }
        Ok(waiting.len())
    }
}

/// Whether the sender's next change goes on from this one: it is to the
/// programme or the workout under way, and not one thing on its own (a
/// weight, a body weight, a lift sorted).
pub(super) fn goes_on(account: &Account, change: &ChangeProposed) -> bool {
    change.ops.iter().any(|op| match op {
        ChangeOp::SetProgram { .. } => true,
        ChangeOp::Workout { workout_id, .. } => *workout_id == account.active_workout_id,
        _ => false,
    })
}

/// Whether a change sets the programme.
pub(super) fn sets_program(change: &ChangeProposed) -> bool {
    change
        .ops
        .iter()
        .any(|op| matches!(op, ChangeOp::SetProgram { .. }))
}

/// `program` with `edits` made to it.
pub(super) fn program_edited(
    program: &Program,
    edits: &[serde_json::Value],
) -> Result<Program, CoreError> {
    all_edited(program, &MuscleGroups::default(), edits).map(|(program, _)| program)
}

/// `program` and the account's `groups` with `edits` made to them.
pub(super) fn all_edited(
    program: &Program,
    groups: &MuscleGroups,
    edits: &[serde_json::Value],
) -> Result<(Program, MuscleGroups), CoreError> {
    let (doc, groups) = program::edit::apply_all(program, groups, edits)
        .map_err(|e| CoreError::InvalidArgument(format!("{}: {}", e.path, e.message)))?;
    let (edited, problems) = program::validate_for(&doc.to_string(), program.small());
    edited
        .filter(|_| !problems.iter().any(|p| p.error))
        .map(|program| (program, groups))
        .ok_or_else(|| CoreError::InvalidArgument(first_error(&problems)))
}

/// The programme and groups a `SetProgram` sets over `now` and `groups`:
/// its edits made to them, or (a whole programme) itself, the groups as they
/// are.
pub(super) fn program_sent(
    now: &Program,
    groups: &MuscleGroups,
    program: &program::ProgramRef,
    edits: &[serde_json::Value],
) -> Result<(Program, MuscleGroups), CoreError> {
    if !edits.is_empty() {
        return all_edited(now, groups, edits);
    }
    let mut program = (*program.0).clone();
    if now.small() && !program.small() {
        // Sent before the account counted by small muscles.
        program = program::before::converted(&program, &program).program;
    }
    Ok((program, groups.clone()))
}

/// What a change makes of a programme and groups, and its edits.
type MadeOver<'a> = (
    Result<(Program, MuscleGroups), CoreError>,
    &'a [serde_json::Value],
);

impl crate::account::Change {
    /// The programme it makes of `now`, and the edits it makes it with
    /// (none: a whole one); None when it sets none.
    pub fn program_over(&self, now: &Program, groups: &MuscleGroups) -> Option<MadeOver<'_>> {
        self.proposed.ops.iter().find_map(|op| match op {
            ChangeOp::SetProgram { program, edits, .. } => {
                Some((program_sent(now, groups, program, edits), edits.as_slice()))
            }
            _ => None,
        })
    }
}

/// Why accepting `change` failed, for the person: the rules' own words when
/// its moment has passed, never a path or a number's range.
pub(super) fn why_not(change: &crate::account::Change, error: CoreError) -> String {
    if let CoreError::FailedPrecondition(why) = &error {
        return why.clone();
    }
    let ops = &change.proposed.ops;
    if super::change_lines::problem_code_of(&error) == "old_muscles" {
        "It was made before each muscle was counted on its own. Ask for it again"
    } else if sets_program(&change.proposed) {
        "It doesn't fit your programme as it is now"
    } else if ops.iter().any(|op| matches!(op, ChangeOp::Workout { .. })) {
        "It can't be made to the workout as it is now"
    } else {
        "It can't be done any more"
    }
    .into()
}

/// Who a program from a change is by, as the history says it: a person by
/// name.
fn author_from(from: &str, from_name: &str) -> String {
    if from.starts_with("person:") {
        format!("person:{from_name}")
    } else {
        from.to_string()
    }
}
