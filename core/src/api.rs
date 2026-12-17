//! The account's API: the app's RPCs, answered from an `Account`. A write
//! records an event (or a few) and answers from the account after it; a read
//! only looks. The phone calls these through [`call`] with the request's
//! proto bytes, so the app keeps its generated request and response types.
//!
//! The program is the account's every training rule
//! (`crate::program`). The template editor, the rotation and onboarding
//! edit it: each is one `ProgramSet`, the whole document with the change
//! made. An assistant sets it whole (`set_program`).

use std::collections::{BTreeMap, BTreeSet, HashMap, HashSet};

use prost::Message;

use crate::account::{Account, CoreError, ProgramVersion};
use crate::events::*;
use crate::history::WorkoutRecord;
use crate::ids::derived_id;
use crate::import;
use crate::pb::*;
use crate::plan::Planner;
use crate::program::{self, GroupDef, Problem, Program, ProgramRef, WorkoutDef, GUIDE};
use crate::progress::{compute_exercise_progress, compute_workout_summary, name_lifts};
use crate::recovery::per_muscle_recovery;
use crate::rotation::rotation_check;
use crate::volume::{muscle_volume, suggest_template};
use crate::weight_units::unit_from_proto;
use crate::workout::{
    get_workout_response_from_active, rung_append_lifted, start_workout_response_from_active,
};

/// One call into the account: the time it's made, and the id the first
/// event it records takes (later ones derive from it).
pub struct Call<'a> {
    pub account: &'a mut Account,
    pub now_ms: i64,
    /// The phone's offset east of UTC, when a request gave it: what phases
    /// started by this call count their weeks in. Else the last phases'.
    pub utc_offset_seconds: i32,
    pub event_id: String,
    /// What this call recorded, for the host to store and sync.
    pub events: Vec<Event>,
}

/// The longest motivational quote a workout keeps.
/// How far ahead Home projects the workouts to come, in days, and at
/// most how many: Schedule's calendar shows them.
const UPCOMING_DAYS: i64 = 42;
const UPCOMING_MAX: usize = 60;

const MAX_MOTIVATION_CHARS: usize = 500;
/// The longest workout note, in characters.
const MAX_WORKOUT_NOTE_CHARS: usize = 2000;
/// The longest note a program is set with.
const MAX_NOTE_CHARS: usize = 300;
/// How many changes one person (with their assistants) may have waiting
/// on an account, so nobody can grow its durable log without bound: room
/// for an assistant through a workout, or sorting an import. Each has a
/// count of their own, so a friend's never keep out the person's own.
pub const MAX_WAITING_PER_SENDER: usize = 20;

/// The heaviest body weight recorded, in kg: past anyone's.
const MAX_BODY_WEIGHT_KG: f32 = 650.0;

/// Who set a program from the app.
pub const AUTHOR_APP: &str = "app";

impl<'a> Call<'a> {
    pub fn view(&self) -> View<'_> {
        View::new(self.account, self.now_ms)
    }

    pub fn new(account: &'a mut Account, now_ms: i64, event_id: impl Into<String>) -> Self {
        let utc_offset_seconds = account
            .phase_start
            .as_ref()
            .map_or(0, |p| p.started.utc_offset_seconds);
        Self {
            account,
            now_ms,
            utc_offset_seconds,
            event_id: event_id.into(),
            events: Vec::new(),
        }
    }

    /// The id the next event this call records takes.
    fn next_event_id(&self) -> String {
        match self.events.len() {
            0 => self.event_id.clone(),
            n => derived_id(&self.event_id, n),
        }
    }

    /// Record one fact: applied to the account and kept, or (on an error)
    /// neither. Returns the event's id. It has no place in the account's
    /// history until the server gives it one. One that would not read back
    /// once stored (a NaN or infinite number in it) is refused.
    fn record(&mut self, fact: Fact) -> Result<String, CoreError> {
        let id = self.next_event_id();
        let event = Event {
            seq: 0,
            id: id.clone(),
            at_ms: self.now_ms,
            fact,
        };
        if !event.reads_back() {
            return Err(CoreError::InvalidArgument(
                "A number in it can't be stored".into(),
            ));
        }
        self.account.apply(&event)?;
        self.events.push(event);
        Ok(id)
    }

    fn mutate(&mut self, mutation: workout_mutation::Mutation) -> Result<String, CoreError> {
        let mut fact = workout_fact(mutation, self.now_ms);
        self.check(&fact)?;
        if let Fact::WorkoutEnded(ended) = &mut fact {
            if let Some(record) = self.account.workout(&ended.workout_id) {
                ended.ended_at_ms = trimmed_end(record, ended.ended_at_ms);
            }
        }
        self.record(fact)
    }

    /// Refuse a change to a workout the fold would take but that must not
    /// be written: a done set with negative reps or a negative or
    /// non-finite weight, or the undo of a rung whose append was lifted
    /// (done again, it would append twice). Stored facts fold as they
    /// always have.
    fn check(&self, fact: &Fact) -> Result<(), CoreError> {
        match fact {
            Fact::ExercisesAdded(r) if r.decisions.is_empty() => {
                Err(CoreError::InvalidArgument("Lifts are added planned".into()))
            }
            Fact::SetCompleted(r) if r.actual_reps < 0 => {
                Err(CoreError::InvalidArgument("Reps must be at least 0".into()))
            }
            Fact::SetCompleted(r) if !(r.actual_weight.is_finite() && r.actual_weight >= 0.0) => {
                Err(CoreError::InvalidArgument("Weight out of range".into()))
            }
            Fact::SetUndone(r)
                if self
                    .account
                    .workout(&r.workout_id)
                    .is_some_and(|w| rung_append_lifted(w, &r.completed_set_id)) =>
            {
                Err(CoreError::FailedPrecondition(
                    "Undo the sets this rung added first".into(),
                ))
            }
            // Two workouts may not come to share a name. A rule of new
            // writes, not of the fold: an account from before it may hold
            // such a pair.
            Fact::ProgramEdited(e) => {
                let before = &self.account.program;
                let after = crate::account::edited_program(before, &e.edit)?;
                match program::names_doubled(before, &after).into_iter().next() {
                    Some(p) => Err(CoreError::InvalidArgument(p.message)),
                    None => Ok(()),
                }
            }
            _ => Ok(()),
        }
    }

    // ── Workouts ──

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
        let mut decisions =
            Planner::new(self.account, started_at_ms).workout(template, &exercises, &[]);
        // A saved workout's supersets and circuits, among the lifts it starts
        // with.
        if let Some(template) = self.account.program.workout(&req.template_id) {
            crate::plan::group_lifts(&self.account.program, &mut decisions, &template.groups);
        }
        check_decisions(&decisions)?;
        if req.name.is_empty() {
            req.name = "Workout".to_string();
        }
        let rules = Some(Box::new(self.account.program.rules_for(&exercises)));
        let id = self.record(Fact::WorkoutStarted(WorkoutStarted {
            name: req.name,
            unit: self.account.unit().to_proto(),
            started_at_ms,
            template_id: req.template_id,
            decisions,
            motivation: req.motivation.chars().take(MAX_MOTIVATION_CHARS).collect(),
            rules,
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
    fn discard_workout_by(&mut self, workout_id: String, author: String) -> Result<(), CoreError> {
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
            template_offer: view.template_offer(record),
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
        let decisions = Planner::new(self.account, self.now_ms).workout(template, &added, &planned);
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
                    let _ = self.add_exercises(add);
                }
                workout_mutation::Mutation::WriteNote(note) => {
                    workout_id.get_or_insert_with(|| note.workout_id.clone());
                    let _ = self.write_workout_note(note);
                }
                other => {
                    let fact = workout_fact(other, self.now_ms);
                    workout_id
                        .get_or_insert_with(|| fact.workout_id().unwrap_or_default().to_string());
                    self.check(&fact)?;
                    let _ = self.record(fact);
                }
            }
        }
        Ok(AppendWorkoutMutationsResponse {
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

    // ── The program ──

    /// Record `program` as the account's, by `author`, when it checks out:
    /// no errors in it, and every exercise the account has used still in
    /// it. Returns the problems either way; nothing is recorded with an
    /// error among them.
    pub fn record_program(
        &mut self,
        program: Program,
        author: &str,
        note: &str,
    ) -> Result<Vec<Problem>, CoreError> {
        let mut problems = program::check(&program);
        problems.extend(as_set(self.account, &program, self.now_ms));
        if problems.iter().any(|p| p.error) {
            return Ok(problems);
        }
        let gains_phases = self.account.program.phases.is_empty() && !program.phases.is_empty();
        let first_phase = program.phases.first().map(|p| p.id.clone());
        // The phase they're counted from taken away: on from where they
        // are, not back to the first (a deload running runs on).
        let restart = match crate::phase::restart_after(self.account, &program, self.now_ms) {
            Some(crate::phase::Restart::From(phase_id)) => Some(PhaseStarted {
                phase_id,
                utc_offset_seconds: self.utc_offset_seconds,
                resume: None,
            }),
            _ => None,
        };
        self.record(Fact::ProgramSet(ProgramSet {
            program: ProgramRef::new(program),
            author: author.to_string(),
            note: note.chars().take(MAX_NOTE_CHARS).collect(),
        }))?;
        // Phases added: they run from now, the first first.
        if let (true, Some(phase_id)) = (gains_phases, first_phase) {
            self.record(Fact::PhaseStarted(PhaseStarted {
                phase_id,
                utc_offset_seconds: self.utc_offset_seconds,
                resume: None,
            }))?;
        }
        if let Some(started) = restart {
            self.record(Fact::PhaseStarted(started))?;
        }
        Ok(problems)
    }

    /// Run the phases from one now, or a deload now ("deload now": back to
    /// where they were after it).
    pub fn start_phase(&mut self, req: StartPhaseRequest) -> Result<StartPhaseResponse, CoreError> {
        let program = self.account.program.clone();
        let offset = req.utc_offset_seconds.unwrap_or(self.utc_offset_seconds);
        if program.phases.is_empty() && !req.deload {
            return Err(CoreError::FailedPrecondition(
                "The programme has no phases".into(),
            ));
        }
        let started = if req.deload {
            let deload = crate::phase::deload_phase(&program);
            // Back to the phase running, with the weeks it's done; with no
            // phases, the deload alone.
            let at = crate::phase::at(self.account, &program, self.now_ms);
            if at.as_ref().is_some_and(|a| a.detour) {
                return Err(CoreError::FailedPrecondition("A deload is running".into()));
            }
            PhaseStarted {
                phase_id: deload.id,
                utc_offset_seconds: offset,
                resume: Some(PhaseResume {
                    phase_id: at.as_ref().map(|a| a.phase.id.clone()).unwrap_or_default(),
                    weeks_done: at.map_or(0, |a| a.week - 1),
                }),
            }
        } else {
            if program.phase(&req.phase_id).is_none() {
                return Err(CoreError::InvalidArgument("No such phase".into()));
            }
            PhaseStarted {
                phase_id: req.phase_id,
                utc_offset_seconds: offset,
                resume: None,
            }
        };
        self.record(Fact::PhaseStarted(started))?;
        Ok(StartPhaseResponse {
            phase: self.view().phase_status(),
        })
    }

    /// One edit to the program's workouts, recorded: refused, recording
    /// nothing, when it would leave the program with an error.
    fn edit(&mut self, edit: WorkoutsEdit) -> Result<(), CoreError> {
        self.record(Fact::ProgramEdited(ProgramEdited { edit }))?;
        Ok(())
    }

    // ── Changes sent to the account (`ChangeProposed`) ──

    /// Run `f` on a copy of the account: what it records is kept only if
    /// it succeeds; on an error the account and the call are as they were.
    fn all_or_none<R>(
        &mut self,
        f: impl FnOnce(&mut Call<'_>) -> Result<R, CoreError>,
    ) -> Result<R, CoreError> {
        let mut account = self.account.clone();
        let mut trial = Call {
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
            dry.utc_offset_seconds = self.utc_offset_seconds;
            let change = crate::account::Change {
                id: String::new(),
                at_ms: self.now_ms,
                proposed: proposed.clone(),
                answer: None,
                base: 0,
            };
            dry.run_ops(&change, false)?;
            dry.run_ops(&change, true)?;
        }
        self.all_or_none(|call| {
            if sets_program(&proposed) {
                let waiting = call
                    .view()
                    .waiting_program(&proposed.from, &proposed.via)
                    .map(|c| c.id.clone());
                if waiting.as_deref().unwrap_or_default() != replacing {
                    return Err(CoreError::FailedPrecondition(match waiting {
                        Some(id) => format!(
                            "another programme change of theirs, {id}, is waiting, and this one \
                             was made without it"
                        ),
                        None => "the change it goes on from was answered since".into(),
                    }));
                }
                if let Some(change_id) = waiting {
                    call.record(Fact::ChangeAnswered(ChangeAnswered {
                        change_id,
                        withdrawn: true,
                        ..Default::default()
                    }))?;
                }
            }
            // What they sent for a workout that's over goes: it can't be
            // made any more, and a new one says where they're up to.
            let over: Vec<String> = call
                .account
                .changes
                .iter()
                .filter(|c| c.answer.is_none() && c.proposed.from == proposed.from)
                .filter(|c| workout_over(call.account, c))
                .map(|c| c.id.clone())
                .collect();
            for change_id in over {
                call.record(Fact::ChangeAnswered(ChangeAnswered {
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
                .count();
            if theirs >= MAX_WAITING_PER_SENDER {
                return Err(CoreError::FailedPrecondition(format!(
                    "{MAX_WAITING_PER_SENDER} changes from them are already waiting to be answered"
                )));
            }
            call.record(Fact::ChangeProposed(proposed))
        })
    }

    /// An op as it is stored: times and the phases' offset filled in. A set
    /// to start keeps none: it starts as the person says yes.
    fn decided(&self, op: ChangeOp) -> Result<ChangeOp, CoreError> {
        use workout_mutation::Mutation as M;
        let or_now = |at_ms: i64| if at_ms > 0 { at_ms } else { self.now_ms };
        Ok(match op {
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
                    let program = program_sent(&self.account.program, program, edits)?;
                    let problems = self.record_program(program, &author, note)?;
                    if problems.iter().any(|p| p.error) {
                        return Err(CoreError::InvalidArgument(first_error(&problems)));
                    }
                }
                ChangeOp::SetByHand(set) => {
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
    pub fn run_workout_ops(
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
    fn accept_change(&mut self, change: &crate::account::Change) -> Result<(), CoreError> {
        let mut copy = self.account.clone();
        let mut trial = Call {
            account: &mut copy,
            now_ms: self.now_ms,
            utc_offset_seconds: self.utc_offset_seconds,
            event_id: self.event_id.clone(),
            events: Vec::new(),
        };
        trial.run_ops(change, false)?;
        let facts: Vec<Fact> = trial.events.into_iter().map(|e| e.fact).collect();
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
        }))?;
        self.run_ops(change, true)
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
                withdrawn: true,
                ..Default::default()
            }))?;
        }
        Ok(waiting.len())
    }

    pub fn set_program(&mut self, req: SetProgramRequest) -> Result<SetProgramResponse, CoreError> {
        let (program, mut problems) = program::validate(&req.program_json);
        if let Some(offset) = req.utc_offset_seconds {
            self.utc_offset_seconds = offset;
        }
        let author = if req.author.is_empty() {
            AUTHOR_APP
        } else {
            req.author.as_str()
        };
        if let Some(program) = program.filter(|_| !problems.iter().any(|p| p.error)) {
            problems = self.record_program(program, author, &req.note)?;
        }
        let set = !problems.iter().any(|p| p.error);
        Ok(SetProgramResponse {
            problems: problems.iter().map(problem_proto).collect(),
            summary: set.then(|| self.view().program_summary()),
        })
    }

    /// Back to the built-in rules, or to an earlier program's (`to`), the
    /// workouts as they are now kept — and any exercise of the program's own
    /// they or the history name, so nothing is lost.
    pub fn reset_program(
        &mut self,
        req: ResetProgramRequest,
    ) -> Result<ResetProgramResponse, CoreError> {
        let current = self.account.program.clone();
        let (rules, note) = if req.to.is_empty() {
            (Program::builtin(), String::new())
        } else {
            let version = self
                .account
                .programs
                .iter()
                .find(|v| v.id == req.to)
                .ok_or_else(|| CoreError::NotFound("No such program".into()))?;
            let name = if version.program.name.is_empty() {
                "an earlier program".to_string()
            } else {
                version.program.name.clone()
            };
            (version.program.clone(), format!("Back to {name}"))
        };
        let mut program = rules.with_workouts(current.workouts.clone());
        let mut keep: BTreeSet<String> = self.account.exercises_used();
        keep.extend(current.workouts.iter().flat_map(|w| w.exercises.clone()));
        // Done by the rules it goes back to; a workout's own way naming a
        // scheme the rules don't have, laid out straight.
        program::keep_lifts(&mut program, &current, keep);
        let problems = self.record_program(program, AUTHOR_APP, &note)?;
        if let Some(p) = problems.into_iter().find(|p| p.error) {
            return Err(CoreError::FailedPrecondition(problem_text(&p)));
        }
        Ok(ResetProgramResponse {
            summary: Some(self.view().program_summary()),
        })
    }

    // ── Templates: the program's workouts ──

    /// Make (empty id) or change one of the program's workouts. Its
    /// exercises are the ones the program knows, each once.
    pub fn save_template(
        &mut self,
        req: SaveTemplateRequest,
    ) -> Result<SaveTemplateResponse, CoreError> {
        let template = req
            .template
            .ok_or_else(|| CoreError::InvalidArgument("template is required".into()))?;
        if template.name.trim().is_empty() {
            return Err(CoreError::InvalidArgument("A template needs a name".into()));
        }
        if self
            .account
            .program
            .workouts
            .iter()
            .any(|w| w.id != template.id && program::same_name(&w.name, &template.name))
        {
            return Err(CoreError::InvalidArgument(format!(
                "A workout is called {:?} already",
                template.name.trim()
            )));
        }
        let exercises = known_exercises(&self.account.program, &template.exercises);
        if exercises.is_empty() {
            return Err(CoreError::InvalidArgument(
                "A template needs at least one exercise".into(),
            ));
        }
        let existing = self.account.program.workout(&template.id);
        // The app's editor doesn't edit groups: it keeps them, without
        // lifts it took out (a group of one is no group).
        let groups = existing
            .map(|w| {
                w.groups
                    .iter()
                    .map(|g| GroupDef {
                        exercises: g
                            .exercises
                            .iter()
                            .filter(|k| exercises.contains(k))
                            .cloned()
                            .collect(),
                        rest_seconds: g.rest_seconds,
                    })
                    .filter(|g| g.exercises.len() >= 2)
                    .collect()
            })
            .unwrap_or_default();
        // The lifts it does its own way, still in it.
        let lifts = existing
            .map(|w| {
                w.lifts
                    .iter()
                    .filter(|(k, _)| exercises.contains(k))
                    .map(|(k, s)| (k.clone(), s.clone()))
                    .collect()
            })
            .unwrap_or_default();
        let workout = WorkoutDef {
            id: if template.id.is_empty() {
                derived_id(&self.next_event_id(), 0)
            } else {
                template.id.clone()
            },
            name: template.name.trim().to_string(),
            exercises,
            rotation: template.in_rotation,
            notes: template.notes.clone(),
            groups,
            lifts,
        };
        let id = workout.id.clone();
        if existing != Some(&workout) {
            self.edit(WorkoutsEdit::Save { workout })?;
        }
        Ok(SaveTemplateResponse {
            template: self.account.program.workout(&id).map(template_of),
        })
    }

    pub fn delete_template(
        &mut self,
        req: DeleteTemplateRequest,
    ) -> Result<DeleteTemplateResponse, CoreError> {
        if self.account.program.workout(&req.template_id).is_some() {
            self.edit(WorkoutsEdit::Delete {
                workout_id: req.template_id,
            })?;
        }
        Ok(DeleteTemplateResponse {})
    }

    /// The workouts in this order (any not named keep theirs, after); with
    /// `rotation_count`, the first that many are the rotation, the rest
    /// reserves.
    pub fn reorder_templates(
        &mut self,
        req: ReorderTemplatesRequest,
    ) -> Result<ReorderTemplatesResponse, CoreError> {
        if req.rotation_count.is_some_and(|n| n < 0) {
            return Err(CoreError::InvalidArgument(
                "rotation_count is negative".into(),
            ));
        }
        self.edit(WorkoutsEdit::Reorder {
            workout_ids: req.template_ids,
            rotation_count: req.rotation_count,
        })?;
        Ok(ReorderTemplatesResponse {})
    }

    pub fn set_override(
        &mut self,
        req: SetOverrideRequest,
    ) -> Result<SetOverrideResponse, CoreError> {
        let exercise = req.exercise.clone();
        self.record(Fact::OverrideSet(OverrideSet {
            exercise: req.exercise,
            weight: req.weight,
            reps: req.reps,
            sets: req.sets,
        }))?;
        Ok(SetOverrideResponse {
            plan: Some(self.view().exercise_plan(&exercise)),
        })
    }

    /// Sign-up: the unit and the starting weights `strength` picks, then —
    /// the first time, while the program has no workouts — the library
    /// entries chosen (the defaults when none are) as the rotation.
    pub fn complete_onboarding(
        &mut self,
        req: CompleteOnboardingRequest,
    ) -> Result<CompleteOnboardingResponse, CoreError> {
        let first = self.account.program.workouts.is_empty();
        let entries: Vec<LibraryTemplate> = if req.library_ids.is_empty() {
            crate::template_library::library()
                .iter()
                .filter(|e| e.is_default)
                .cloned()
                .collect()
        } else {
            library_entries(&req.library_ids)?
        };
        let unit = crate::weight_units::unit_from_proto(req.unit);
        // The slider's weights are the first onboarding's, whether or not
        // the program already has workouts: an assistant may have set it
        // (over MCP) while the person was still in setup.
        let starting_weights = match (!self.account.onboarded, req.strength) {
            (true, Some(strength)) => exercise_weights(&self.account.program, strength, unit),
            _ => Vec::new(),
        };
        let event_id = self.next_event_id();
        let workouts = if first {
            entries
                .iter()
                .enumerate()
                .map(|(n, entry)| library_copy(entry, true, &event_id, n))
                .collect()
        } else {
            Vec::new()
        };
        self.record(Fact::Onboarded(Onboarded {
            unit: req.unit,
            starting_weights,
            workouts,
        }))?;
        // The workouts picked are a plan with rules of its own (StrongLifts'
        // 5×5): those are how its lifts go.
        if first {
            let ids: Vec<String> = entries.iter().map(|e| e.id.clone()).collect();
            if let Some(plan) = crate::template_library::plan_of(&ids) {
                self.take_plan_rules(&plan.id, &plan.name)?;
            }
        }
        Ok(CompleteOnboardingResponse {})
    }

    /// Copy library entries into the program's workouts, skipping any the
    /// user already has (a workout copied from it).
    pub fn add_library_templates(
        &mut self,
        req: AddLibraryTemplatesRequest,
    ) -> Result<AddLibraryTemplatesResponse, CoreError> {
        // Each entry once, however often asked for.
        let mut asked = std::collections::BTreeSet::new();
        let wanted: Vec<String> = req
            .library_ids
            .into_iter()
            .filter(|id| asked.insert(id.clone()))
            .filter(|id| !has_library_entry(&self.account.program, id))
            .collect();
        let entries = library_entries(&wanted)?;
        if !entries.is_empty() {
            let event_id = self.next_event_id();
            let workouts = entries
                .iter()
                .enumerate()
                .map(|(n, entry)| library_copy(entry, req.in_rotation, &event_id, n))
                .collect();
            self.edit(WorkoutsEdit::Add { workouts })?;
        }
        Ok(AddLibraryTemplatesResponse {})
    }

    /// A ready-made plan as the rotation: its entries the user lacks are
    /// copied in, then the user's workout for each entry goes first, in the
    /// plan's order, as the rotation, and every other workout after it (the
    /// old rotation first) as a reserve. One program edit; nothing is
    /// deleted.
    /// A plan's own rules into the program, when it has them and the
    /// program hasn't.
    fn take_plan_rules(&mut self, plan_id: &str, name: &str) -> Result<(), CoreError> {
        let Some(rules) = crate::template_library::plan_rules(plan_id) else {
            return Ok(());
        };
        let Some(program) = rules.applied(&self.account.program) else {
            return Ok(());
        };
        let problems =
            self.record_program(program, AUTHOR_APP, &format!("{name}'s own progression"))?;
        match problems.iter().find(|p| p.error) {
            Some(p) => Err(CoreError::FailedPrecondition(format!(
                "{}: {}",
                p.path, p.message
            ))),
            None => Ok(()),
        }
    }

    pub fn apply_library_plan(
        &mut self,
        req: ApplyLibraryPlanRequest,
    ) -> Result<ApplyLibraryPlanResponse, CoreError> {
        let plan = crate::template_library::plans()
            .iter()
            .find(|p| p.id == req.plan_id)
            .ok_or_else(|| CoreError::NotFound(format!("unknown plan {:?}", req.plan_id)))?;
        let missing: Vec<String> = plan
            .library_ids
            .iter()
            .filter(|id| !has_library_entry(&self.account.program, id))
            .cloned()
            .collect();
        let entries = library_entries(&missing)?;
        if !entries.is_empty() {
            let event_id = self.next_event_id();
            let workouts = entries
                .iter()
                .enumerate()
                .map(|(n, entry)| library_copy(entry, false, &event_id, n))
                .collect();
            self.edit(WorkoutsEdit::Add { workouts })?;
        }
        let workouts = &self.account.program.workouts;
        let mut rotation: Vec<String> = Vec::with_capacity(plan.library_ids.len());
        for entry in library_entries(&plan.library_ids)? {
            let mine = workouts
                .iter()
                .find(|w| program::same_name(&w.name, &entry.name))
                .ok_or_else(|| CoreError::NotFound(format!("no workout for {:?}", entry.id)))?;
            rotation.push(mine.id.clone());
        }
        let rest = workouts
            .iter()
            .filter(|w| w.rotation)
            .chain(workouts.iter().filter(|w| !w.rotation))
            .filter(|w| !rotation.contains(&w.id))
            .map(|w| w.id.clone());
        let workout_ids: Vec<String> = rotation.iter().cloned().chain(rest).collect();
        self.edit(WorkoutsEdit::Reorder {
            workout_ids,
            rotation_count: Some(rotation.len() as i32),
        })?;
        let (id, name) = (plan.id.clone(), plan.name.clone());
        self.take_plan_rules(&id, &name)?;
        Ok(ApplyLibraryPlanResponse {})
    }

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
    pub fn sort_lift(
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

    /// `program` recorded as `author`'s, or the first error it has.
    fn program_or_refused(
        &mut self,
        program: Program,
        author: &str,
        note: &str,
    ) -> Result<(), CoreError> {
        let problems = self.record_program(program, author, note)?;
        match problems.iter().find(|p| p.error) {
            Some(p) => Err(CoreError::InvalidArgument(format!(
                "{}: {}",
                p.path, p.message
            ))),
            None => Ok(()),
        }
    }

    // ── Body weight ──

    /// A body weight, as the request says (`RecordBodyWeightRequest`):
    /// recorded unless it is one already held, or (`if_newer`) one measured
    /// no later than the account's latest. Health's weight is read on
    /// opening the app and at each workout's start, so this is what keeps
    /// a reading that hasn't changed from being recorded again.
    pub fn record_body_weight(
        &mut self,
        req: RecordBodyWeightRequest,
    ) -> Result<RecordBodyWeightResponse, CoreError> {
        let weight_kg = req.weight_kg;
        if !weight_kg.is_finite() || weight_kg <= 0.0 || weight_kg > MAX_BODY_WEIGHT_KG {
            return Err(CoreError::InvalidArgument(
                "A body weight is more than 0 and at most 650 kg".into(),
            ));
        }
        let measured_at_ms = if req.measured_at_ms > 0 {
            req.measured_at_ms
        } else {
            self.now_ms
        };
        let readings = &self.account.body_weights;
        let stale = req.if_newer
            && readings
                .last()
                .is_some_and(|latest| measured_at_ms <= latest.measured_at_ms);
        let held = readings
            .iter()
            .any(|r| r.measured_at_ms == measured_at_ms && r.weight_kg == weight_kg);
        if stale || held {
            return Ok(RecordBodyWeightResponse { recorded: false });
        }
        self.record(Fact::BodyWeightMeasured(BodyWeightMeasured {
            weight_kg,
            measured_at_ms,
            from_health: req.from_health,
        }))?;
        Ok(RecordBodyWeightResponse { recorded: true })
    }

    // ── Body measurements ──

    /// Start measuring something, by the name and unit asked (trimmed).
    pub fn add_body_measure(
        &mut self,
        req: AddBodyMeasureRequest,
    ) -> Result<AddBodyMeasureResponse, CoreError> {
        let (name, unit) = (req.name.trim(), req.unit.trim());
        crate::account::check_measure(&self.account.measures, None, name, unit)?;
        let id = self.record(Fact::BodyMeasureAdded(BodyMeasureAdded {
            name: name.into(),
            unit: unit.into(),
        }))?;
        Ok(AddBodyMeasureResponse { id })
    }

    /// A body measure's name and unit, as asked (trimmed).
    pub fn edit_body_measure(
        &mut self,
        req: EditBodyMeasureRequest,
    ) -> Result<EditBodyMeasureResponse, CoreError> {
        let (name, unit) = (req.name.trim(), req.unit.trim());
        self.record(Fact::BodyMeasureEdited(BodyMeasureEdited {
            measure_id: req.id,
            name: name.into(),
            unit: unit.into(),
        }))?;
        Ok(EditBodyMeasureResponse {})
    }

    pub fn remove_body_measure(
        &mut self,
        req: RemoveBodyMeasureRequest,
    ) -> Result<RemoveBodyMeasureResponse, CoreError> {
        self.record(Fact::BodyMeasureRemoved(BodyMeasureRemoved {
            measure_id: req.id,
        }))?;
        Ok(RemoveBodyMeasureResponse {})
    }

    /// What was measured at one time: the body weight (as one entered) and
    /// the measures' values, all or none of them recorded.
    pub fn record_measurements(
        &mut self,
        req: RecordMeasurementsRequest,
    ) -> Result<RecordMeasurementsResponse, CoreError> {
        let measured_at_ms = if req.measured_at_ms > 0 {
            req.measured_at_ms
        } else {
            self.now_ms
        };
        let weighed = req.weight_kg != 0.0;
        if weighed
            && !(req.weight_kg.is_finite()
                && req.weight_kg > 0.0
                && req.weight_kg <= MAX_BODY_WEIGHT_KG)
        {
            return Err(CoreError::InvalidArgument(
                "A body weight is more than 0 and at most 650 kg".into(),
            ));
        }
        if !weighed && req.values.is_empty() {
            return Err(CoreError::InvalidArgument("Nothing was measured".into()));
        }
        // Every value checked before anything is recorded.
        let mut seen = BTreeSet::new();
        for v in &req.values {
            if !v.value.is_finite() {
                return Err(CoreError::InvalidArgument(
                    "A measurement is a number".into(),
                ));
            }
            if !self.account.measures.iter().any(|m| m.id == v.id) {
                return Err(CoreError::NotFound("No such measurement".into()));
            }
            if !seen.insert(v.id.as_str()) {
                return Err(CoreError::InvalidArgument(
                    "A measurement is taken once at a time".into(),
                ));
            }
        }
        if weighed {
            self.record(Fact::BodyWeightMeasured(BodyWeightMeasured {
                weight_kg: req.weight_kg,
                measured_at_ms,
                from_health: false,
            }))?;
        }
        if !req.values.is_empty() {
            self.record(Fact::BodyMeasured(BodyMeasured {
                measured_at_ms,
                values: req
                    .values
                    .into_iter()
                    .map(|v| BodyMeasuredValue {
                        measure_id: v.id,
                        value: v.value,
                    })
                    .collect(),
            }))?;
        }
        Ok(RecordMeasurementsResponse {})
    }

    // ── Settings ──

    pub fn update_setting(
        &mut self,
        req: UpdateSettingRequest,
    ) -> Result<UpdateSettingResponse, CoreError> {
        let setting = req
            .setting
            .ok_or_else(|| CoreError::InvalidArgument("setting is required".into()))?;
        if let Some(user_setting::Setting::FoodUnit(food)) = &setting.setting {
            if !crate::foods::knows(&food.key) {
                return Err(CoreError::InvalidArgument(format!(
                    "no food {:?} to count in",
                    food.key
                )));
            }
        }
        self.record(Fact::SettingUpdated(SettingUpdated { setting }))?;
        Ok(UpdateSettingResponse {})
    }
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
fn workout_fact(mutation: workout_mutation::Mutation, now_ms: i64) -> Fact {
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
            sets: r
                .sets
                .into_iter()
                .map(|p| SetPlanned {
                    proposed_set_id: p.proposed_set_id,
                    target_weight: p.target_weight,
                    target_reps: p.target_reps,
                    rest_seconds: p.rest_seconds,
                    amrap: p.amrap,
                    target_rir: p.target_rir,
                    tempo: p.tempo,
                    skipped: p.skipped,
                    cancelled: p.cancelled,
                })
                .collect(),
        }),
        M::GroupExercises(r) => Fact::ExercisesGrouped(ExercisesGrouped {
            workout_id: r.workout_id,
            exercises: r.exercises,
            rest_seconds: r.rest_seconds,
        }),
        M::UngroupExercises(r) => Fact::ExercisesUngrouped(ExercisesUngrouped {
            workout_id: r.workout_id,
            exercises: r.exercises,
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

/// The account, read: every query the app makes. Nothing here changes it.
#[derive(Clone, Copy)]
pub struct View<'a> {
    pub account: &'a Account,
    pub now_ms: i64,
}

impl<'a> View<'a> {
    pub fn new(account: &'a Account, now_ms: i64) -> Self {
        Self { account, now_ms }
    }

    fn program(&self) -> &'a Program {
        &self.account.program
    }

    /// "Save these lifts as a template?" for a workout started from no
    /// template: the lifts with a done working set, in workout order. None
    /// when nothing was done, or it started from a template (a session
    /// that went its own way is not asked to change its template).
    fn template_offer(&self, record: &WorkoutRecord) -> Option<TemplateOffer> {
        let mut exercises: Vec<String> = Vec::new();
        for set in &record.proposed_sets {
            let done = record
                .completed_sets
                .iter()
                .any(|c| c.proposed_set_id == set.id);
            if done && !set.warmup && !set.cancelled && !exercises.contains(&set.exercise) {
                exercises.push(set.exercise.clone());
            }
        }
        if exercises.is_empty() || !record.workout.template_id.is_empty() {
            return None;
        }
        Some(TemplateOffer {
            exercises,
            ..Default::default()
        })
    }

    fn workout(&self, id: &str) -> Result<&'a WorkoutRecord, CoreError> {
        self.account
            .workout(id)
            .ok_or_else(|| CoreError::NotFound("Workout not found".into()))
    }

    /// A workout as the app shows it: visible sets, each lift's log and,
    /// once it is finished, the estimated max after it.
    pub fn workout_response(&self, id: &str) -> Result<GetWorkoutResponse, CoreError> {
        let record = self.workout(id)?;
        let mut response = get_workout_response_from_active(record, self.now_ms);
        response.past_notes = self.past_notes(record);

        // Cancelled rows mark a lift stopped early for the plan; the app
        // never shows them.
        response.proposed_sets.retain(|s| !s.cancelled);
        if record.workout.ended_at_ms == 0 {
            response.left = Some(self.workout_left(record));
        }
        if let Some(summary) = response.summary.as_mut() {
            summary.kcal = crate::progress::workout_kcal(
                record.workout.ended_at_ms,
                summary.duration_ms,
                &self.account.body_weights,
            );
        }
        // A lift's max moves only once its workout is finished, and only a
        // finished workout has set records.
        let mut maxes: HashMap<String, Vec<(String, f32)>> = HashMap::new();
        if let Some(summary) = response
            .summary
            .as_mut()
            .filter(|_| record.workout.ended_at_ms > 0)
        {
            let planner = Planner::new(self.account, self.now_ms);
            for lift in &mut summary.exercises {
                let walk = planner.walk(&lift.exercise).points;
                lift.estimated_max_after = walk
                    .iter()
                    .find(|(workout_id, _)| *workout_id == record.workout.id)
                    .map_or(0.0, |(_, max)| *max);
                maxes.insert(lift.exercise.clone(), walk);
            }
            response.records = self.records(record, &maxes);
        }
        Ok(response)
    }

    /// What is left of a workout under way, under the costs its lifts were
    /// estimated with when it started (the program then, learned from the
    /// workouts before it), so a fresh one's is what it was planned to take.
    fn workout_left(&self, record: &WorkoutRecord) -> WorkoutLeft {
        let id = record.workout.id.as_str();
        let before: Vec<&WorkoutRecord> = self
            .account
            .workouts
            .iter()
            .map(|r| &**r)
            .filter(|r| r.workout.id != id)
            .collect();
        // The program as it was at the start: a later one may cost a set
        // or a rest differently.
        let began = record.workout.started_at_ms;
        let program = self
            .account
            .programs
            .iter()
            .rev()
            .find(|v| v.at_ms <= began)
            .map_or(&self.account.program, |v| &v.program);
        let costs = crate::plan::Costs::learned(program, &before, began);
        let left = crate::plan::workout_left(&costs, record);
        WorkoutLeft {
            seconds: left.seconds.round() as i32,
            gap_seconds: left.gap_seconds.round() as i32,
            last_ended_at_ms: left.last_ended_at_ms,
            set_seconds: costs.set_seconds.round() as i32,
        }
    }

    /// The records [record] set, each against every finished workout that
    /// began before it: each lift's heaviest top set, estimated max (from
    /// [maxes], each lift's max after each session), reps at the top set's
    /// weight and volume, and the workout's own volume. A lift done for the
    /// first time, or a bodyweight lift, sets none. The biggest news first:
    /// by kind, then the heaviest lift.
    fn records(
        &self,
        record: &WorkoutRecord,
        maxes: &HashMap<String, Vec<(String, f32)>>,
    ) -> Vec<PersonalRecord> {
        const EPS: f64 = 0.01;
        let id = record.workout.id.as_str();
        let began = record.workout.started_at_ms;
        let upto: Vec<&WorkoutRecord> = self
            .finished()
            .into_iter()
            .filter(|r| r.workout.id == id || r.workout.started_at_ms < began)
            .collect();
        let most = |xs: &mut dyn Iterator<Item = f64>| xs.fold(0.0_f64, f64::max);
        let mut out: Vec<(PersonalRecord, f64)> = Vec::new();
        let mut volumes: HashMap<&str, f64> = HashMap::new();
        let series = compute_exercise_progress(&upto, self.program());
        for s in &series {
            for p in &s.points {
                *volumes.entry(p.workout_id.as_str()).or_default() += f64::from(p.volume);
            }
            if s.bodyweight {
                continue;
            }
            let Some(at) = s.points.iter().position(|p| p.workout_id == id) else {
                continue;
            };
            let (before, now) = (&s.points[..at], &s.points[at]);
            if before.is_empty() {
                continue;
            }
            let top = f64::from(now.top_weight);
            let mut beat = |kind: RecordKind, value: f64, previous: f64| {
                if previous > 0.0 && value > previous + EPS {
                    out.push((
                        PersonalRecord {
                            kind: kind as i32,
                            exercise: s.exercise.clone(),
                            value,
                            previous,
                        },
                        top,
                    ));
                }
            };
            beat(
                RecordKind::Heaviest,
                top,
                most(&mut before.iter().map(|p| f64::from(p.top_weight))),
            );
            let walk = maxes.get(&s.exercise);
            let max_after = |workout: &str| {
                walk.and_then(|w| w.iter().find(|(w, _)| w == workout))
                    .map_or(0.0, |(_, m)| f64::from(*m))
            };
            beat(
                RecordKind::EstimatedMax,
                max_after(id),
                most(&mut before.iter().map(|p| max_after(&p.workout_id))),
            );
            // Reps: against every session whose top set was as heavy or
            // heavier.
            let mut as_heavy = before
                .iter()
                .filter(|p| f64::from(p.top_weight) >= top - EPS)
                .map(|p| f64::from(p.top_reps))
                .peekable();
            if as_heavy.peek().is_some() {
                beat(
                    RecordKind::Reps,
                    f64::from(now.top_reps),
                    most(&mut as_heavy),
                );
            }
            beat(
                RecordKind::LiftVolume,
                f64::from(now.volume),
                most(&mut before.iter().map(|p| f64::from(p.volume))),
            );
        }
        if let Some(&volume) = volumes.get(id) {
            let previous = most(&mut volumes.iter().filter(|(w, _)| **w != id).map(|(_, v)| *v));
            if volumes.len() > 1 && previous > 0.0 && volume > previous + EPS {
                out.push((
                    PersonalRecord {
                        kind: RecordKind::WorkoutVolume as i32,
                        exercise: String::new(),
                        value: volume,
                        previous,
                    },
                    0.0,
                ));
            }
        }
        out.sort_by(|(a, at), (b, bt)| {
            a.kind
                .cmp(&b.kind)
                .then(bt.partial_cmp(at).unwrap_or(std::cmp::Ordering::Equal))
        });
        out.into_iter().map(|(r, _)| r).collect()
    }

    /// Notes a lift shows from earlier workouts.
    const PAST_NOTES_PER_LIFT: usize = 3;

    /// The last few notes about a set of each of [record]'s lifts, from the
    /// workouts before it, newest first.
    fn past_notes(&self, record: &WorkoutRecord) -> Vec<PastNote> {
        let mut lifts: Vec<&str> = Vec::new();
        for set in &record.proposed_sets {
            if !lifts.contains(&set.exercise.as_str()) {
                lifts.push(&set.exercise);
            }
        }
        let mut out: Vec<PastNote> = Vec::new();
        for note in self.set_notes(&lifts, Some(record)) {
            if out.iter().filter(|n| n.exercise == note.exercise).count()
                < Self::PAST_NOTES_PER_LIFT
            {
                out.push(note);
            }
        }
        out
    }

    /// Every note about a set of one of `lifts`, newest first: from the
    /// workouts that began before `before` (not it) when there is one, else
    /// from every workout, the one under way included.
    fn set_notes(&self, lifts: &[&str], before: Option<&WorkoutRecord>) -> Vec<PastNote> {
        let mut found: Vec<PastNote> = Vec::new();
        for earlier in self.account.workouts.iter().map(|w| w.as_ref()) {
            if before.is_some_and(|record| {
                earlier.workout.id == record.workout.id
                    || earlier.workout.started_at_ms > record.workout.started_at_ms
            }) {
                continue;
            }
            for note in earlier
                .workout
                .notes
                .iter()
                .filter(|n| !n.set_id.is_empty() && !n.draft)
            {
                let Some(set) = earlier.proposed_sets.iter().find(|s| s.id == note.set_id) else {
                    continue;
                };
                if !lifts.contains(&set.exercise.as_str()) {
                    continue;
                }
                let done = earlier
                    .completed_sets
                    .iter()
                    .find(|c| c.proposed_set_id == set.id);
                found.push(PastNote {
                    exercise: set.exercise.clone(),
                    text: note.text.clone(),
                    at_ms: note.at_ms,
                    workout_id: earlier.workout.id.clone(),
                    weight: done.map_or(set.target_weight, |c| c.actual_weight),
                    reps: done.map_or(set.target_reps, |c| c.actual_reps),
                });
            }
        }
        found.sort_by_key(|n| std::cmp::Reverse(n.at_ms));
        found
    }

    /// Every note written about a set of one lift, newest first: its page
    /// of notes.
    pub fn list_exercise_notes(
        &self,
        req: ListExerciseNotesRequest,
    ) -> Result<ListExerciseNotesResponse, CoreError> {
        Ok(ListExerciseNotesResponse {
            notes: self.set_notes(&[req.exercise.as_str()], None),
        })
    }

    pub fn get_workout(&self, req: GetWorkoutRequest) -> Result<GetWorkoutResponse, CoreError> {
        self.workout_response(&req.workout_id)
    }

    /// The workout as an adjust would leave it, without making it: nothing
    /// is recorded. For the edit sheet to show what its numbers lead to
    /// (the warmups a working weight gives) before Save.
    pub fn preview_adjust_exercise(
        &self,
        req: AdjustExerciseWeightRequest,
    ) -> Result<GetWorkoutResponse, CoreError> {
        let mut record = self.workout(&req.workout_id)?.without_heart_rate();
        let unit = record.unit;
        crate::workout::apply_adjust_exercise_weight(
            &mut record,
            &ExerciseAdjusted {
                workout_id: req.workout_id,
                exercise: req.exercise,
                working_weight: req.working_weight,
                target_reps: req.target_reps,
                sets: req.sets,
            },
            unit,
            &mut crate::ids::Ids::new("preview"),
            self.now_ms,
        )
        .map_err(CoreError::from)?;
        let mut response = get_workout_response_from_active(&record, self.now_ms);
        response.proposed_sets.retain(|s| !s.cancelled);
        Ok(response)
    }

    pub fn get_active_workout(&self) -> GetActiveWorkoutResponse {
        GetActiveWorkoutResponse {
            workout: self.account.active_workout().map(|r| r.workout.clone()),
        }
    }

    /// Finished workouts, newest first.
    pub fn finished(&self) -> Vec<&'a WorkoutRecord> {
        let mut out: Vec<&WorkoutRecord> = self
            .account
            .workouts
            .iter()
            .map(|r| &**r)
            .filter(|r| r.workout.ended_at_ms > 0)
            .collect();
        out.sort_by_key(|r| std::cmp::Reverse(r.workout.started_at_ms));
        out
    }

    pub fn list_workout_summaries(&self) -> ListWorkoutSummariesResponse {
        ListWorkoutSummariesResponse {
            workouts: self
                .finished()
                .into_iter()
                .map(|r| {
                    let mut summary =
                        compute_workout_summary(&r.workout, &r.proposed_sets, &r.completed_sets);
                    name_lifts(&mut summary, &r.program);
                    summary.kcal = crate::progress::workout_kcal(
                        r.workout.ended_at_ms,
                        summary.duration_ms,
                        &self.account.body_weights,
                    );
                    WorkoutWithSummary {
                        summary: Some(summary),
                        workout: Some(r.workout.clone()),
                    }
                })
                .collect(),
        }
    }

    pub fn get_exercise_progress(&self) -> GetExerciseProgressResponse {
        let finished = self.finished();
        GetExerciseProgressResponse {
            workout_count: finished.len() as i32,
            since_ms: finished
                .iter()
                .map(|r| r.workout.started_at_ms)
                .min()
                .unwrap_or(0),
            total_volume: finished
                .iter()
                .map(|r| {
                    compute_workout_summary(&r.workout, &r.proposed_sets, &r.completed_sets)
                        .total_volume
                })
                .sum(),
            exercises: self
                .with_estimated_max(compute_exercise_progress(&finished, self.program())),
        }
    }

    /// Each progress point gets the max the walk had after its session.
    fn with_estimated_max(&self, mut series: Vec<ExerciseProgress>) -> Vec<ExerciseProgress> {
        let planner = Planner::new(self.account, self.now_ms);
        for progress in &mut series {
            let maxes: HashMap<String, f32> = planner
                .walk(&progress.exercise)
                .points
                .into_iter()
                .collect();
            for point in &mut progress.points {
                point.estimated_max = maxes.get(&point.workout_id).copied().unwrap_or(0.0);
            }
        }
        series
    }

    /// Everything else measured of the body, in the order it was added.
    pub fn get_body_measures(&self) -> GetBodyMeasuresResponse {
        GetBodyMeasuresResponse {
            measures: self.account.measures.clone(),
        }
    }

    /// Every body weight recorded, oldest first.
    pub fn get_body_weight(&self) -> GetBodyWeightResponse {
        GetBodyWeightResponse {
            readings: self.account.body_weights.clone(),
        }
    }

    /// A finished workout as an activity for another training app, in the
    /// person's unit, with its heart rate.
    pub fn activity(&self, workout_id: &str) -> Result<crate::activity::Activity, CoreError> {
        let record = self.workout(workout_id)?;
        let mut response = self.workout_response(workout_id)?;
        if let Some(summary) = response.summary.as_mut() {
            crate::progress::name_lifts(summary, &record.program);
        }
        crate::activity::Activity::from_response(&response, &record.heart_rate, self.account.unit())
            .ok_or_else(|| CoreError::InvalidArgument("the workout isn't finished".into()))
    }

    pub fn get_workout_file(
        &self,
        req: GetWorkoutFileRequest,
    ) -> Result<GetWorkoutFileResponse, CoreError> {
        let activity = self.activity(&req.workout_id)?;
        Ok(GetWorkoutFileResponse {
            file_name: activity.file_name(),
            tcx: activity.tcx(),
            name: activity.name.clone(),
            description: activity.description.clone(),
        })
    }

    pub fn get_workout_heart_rate(
        &self,
        req: GetWorkoutHeartRateRequest,
    ) -> Result<GetWorkoutHeartRateResponse, CoreError> {
        let mut samples = self.workout(&req.workout_id)?.heart_rate.clone();
        samples.sort_by_key(|s| s.sampled_at_ms);
        Ok(GetWorkoutHeartRateResponse { samples })
    }

    /// One lift's plan at now, on its own.
    pub fn exercise_plan(&self, exercise: &str) -> ExercisePlan {
        let planner = Planner::new(self.account, self.now_ms);
        let decision = planner
            .workout(None, &[exercise.to_string()], &[])
            .pop()
            .unwrap_or_default();
        planner.view(decision)
    }

    /// `exercises` planned at now as one workout (the template `template`,
    /// if it is one): what starting it would record.
    pub fn template_plan(&self, template: Option<&str>, exercises: &[String]) -> TemplatePlan {
        self.plan_template(
            &Planner::new(self.account, self.now_ms),
            template,
            exercises,
        )
    }

    fn plan_template(
        &self,
        planner: &Planner,
        template: Option<&str>,
        exercises: &[String],
    ) -> TemplatePlan {
        let lifts = known_exercises(planner.program(), exercises);
        let decisions = planner.workout(template, &lifts, &[]);
        TemplatePlan {
            template_id: String::new(),
            estimated_seconds: decisions.iter().map(|d| d.estimated_seconds).sum(),
            plans: decisions.into_iter().map(|d| planner.view(d)).collect(),
        }
    }

    pub fn get_template_plan(
        &self,
        req: GetTemplatePlanRequest,
    ) -> Result<GetTemplatePlanResponse, CoreError> {
        Ok(GetTemplatePlanResponse {
            plan: Some(self.template_plan(
                Some(req.template_id.as_str()).filter(|id| !id.is_empty()),
                &req.exercises,
            )),
        })
    }

    pub fn get_home(&self, req: GetHomeRequest) -> Result<GetHomeResponse, CoreError> {
        Ok(self.home_at(req.utc_offset_seconds))
    }

    /// Everything the home screen needs, in one response, with every lift
    /// planned at now.
    pub fn home(&self) -> GetHomeResponse {
        self.home_at(0)
    }

    /// [Self::home] for a phone `utc_offset` seconds east of UTC: the day of
    /// the week a schedule reads.
    pub fn home_at(&self, utc_offset: i32) -> GetHomeResponse {
        let program = self.program();
        let planner = Planner::new(self.account, self.now_ms);
        let plans = program
            .exercises
            .iter()
            .filter_map(|e| {
                planner
                    .workout(None, std::slice::from_ref(&e.key), &[])
                    .pop()
            })
            .map(|decision| planner.view(decision))
            .collect();
        let volume = muscle_volume(program, &self.account.workouts, self.now_ms);
        let muscle_recovery = per_muscle_recovery(program, &self.account.workouts);
        let recovery = muscle_recovery
            .iter()
            .map(|entry| MuscleRecoveryStatus {
                hours_remaining: entry.hours_remaining(self.now_ms),
                recovered: entry.is_recovered(self.now_ms),
                key: entry.muscle.clone(),
            })
            .collect();

        // Each workout's last start; a freestyle or imported one under ""
        // (no template has that id), so it counts as rest's last start.
        let mut last_started: HashMap<String, i64> = HashMap::new();
        for r in &self.account.workouts {
            let at = last_started
                .entry(r.workout.template_id.clone())
                .or_default();
            *at = (*at).max(r.workout.started_at_ms);
        }
        let suggestion = suggest_template(
            program,
            &volume,
            &muscle_recovery,
            self.now_ms,
            &last_started,
            utc_offset.into(),
        );
        // The next six weeks' workouts, as many as rest lets in: Home's
        // week and Schedule's calendar.
        let upcoming = crate::volume::upcoming(
            program,
            &self.account.workouts,
            &muscle_recovery,
            self.now_ms..self.now_ms + UPCOMING_DAYS * crate::plan::DAY_MS,
            &last_started,
            utc_offset.into(),
            UPCOMING_MAX,
        )
        .into_iter()
        .map(|(template_id, due_at_ms)| UpcomingWorkout {
            template_id,
            due_at_ms,
        })
        .collect();
        // The library entries the user does not have, for the check's
        // additions.
        let addable: Vec<LibraryTemplate> = crate::template_library::library()
            .iter()
            .filter(|e| !has_library_entry(program, &e.id))
            .cloned()
            .collect();
        let template_plans = program
            .workouts
            .iter()
            .map(|t| TemplatePlan {
                template_id: t.id.clone(),
                ..self.plan_template(&planner, Some(&t.id), &t.exercises)
            })
            .collect();

        GetHomeResponse {
            onboarded: self.account.onboarded
                || !program.workouts.is_empty()
                || !self.account.workouts.is_empty(),
            setup_done: self.account.onboarded || !self.account.workouts.is_empty(),
            plans,
            template_plans,
            active_workout_id: self.account.active_workout_id.clone(),
            volume,
            recovery,
            rotation_check: Some(rotation_check(program, &addable)),
            addable_library_ids: addable.iter().map(|e| e.id.clone()).collect(),
            current_plan_id: current_plan(program)
                .map(|p| p.id.clone())
                .unwrap_or_default(),
            suggested_template_id: suggestion
                .as_ref()
                .map(|s| s.template_id.clone())
                .unwrap_or_default(),
            suggestion_reason: suggestion.map(|s| s.reason),
            templates: program.workouts.iter().map(template_of).collect(),
            program: Some(self.program_summary()),
            upcoming,
            phase: self.phase_status(),
            recent_started_at_ms: {
                let since = self.now_ms - 14 * crate::plan::DAY_MS;
                let mut at: Vec<i64> = self
                    .account
                    .workouts
                    .iter()
                    .map(|r| r.workout.started_at_ms)
                    .filter(|&t| t >= since && t <= self.now_ms)
                    .collect();
                at.sort_unstable();
                at
            },
        }
    }

    pub fn get_starting_weights(
        &self,
        req: GetStartingWeightsRequest,
    ) -> Result<GetStartingWeightsResponse, CoreError> {
        let unit = crate::weight_units::unit_from_proto(req.unit);
        let steps = (0..=100)
            .map(|step| StartingWeightsStep {
                weights: exercise_weights(self.program(), step as f32 / 100.0, unit),
            })
            .collect();
        Ok(GetStartingWeightsResponse { steps })
    }

    pub fn list_template_library(&self) -> ListTemplateLibraryResponse {
        ListTemplateLibraryResponse {
            templates: crate::template_library::library().to_vec(),
            plans: crate::template_library::plans().to_vec(),
        }
    }

    pub fn get_settings(&self) -> GetSettingsResponse {
        GetSettingsResponse {
            settings: self.account.settings.clone(),
        }
    }

    /// The foods a total can be counted in, the default first, and the one
    /// this account's are counted in.
    pub fn list_foods(&self) -> ListFoodsResponse {
        ListFoodsResponse {
            foods: crate::foods::foods(),
            current: Some(self.account.food()),
        }
    }

    // ── The program ──

    /// The program that plans, in brief.
    /// Where the programme's phases are now, as Home shows it.
    pub fn phase_status(&self) -> Option<PhaseStatus> {
        let at = crate::phase::at(self.account, self.program(), self.now_ms)?;
        Some(PhaseStatus {
            phase_id: at.phase.id.clone(),
            name: at.phase.name.clone(),
            week: at.week,
            weeks: at.phase.weeks,
            scale: at.phase.scale,
            detour: at.detour,
            next_name: at.next.map(|p| p.name).unwrap_or_default(),
        })
    }

    pub fn program_summary(&self) -> ProgramSummary {
        match self.account.programs.last() {
            Some(version) => version_summary(version),
            None => ProgramSummary {
                name: Program::builtin().name.clone(),
                author: "builtin".into(),
                builtin_rules: true,
                ..Default::default()
            },
        }
    }

    pub fn get_program(&self) -> GetProgramResponse {
        let versions = &self.account.programs;
        GetProgramResponse {
            summary: Some(self.program_summary()),
            program_json: self.program().to_json(),
            history: versions.iter().rev().skip(1).map(version_summary).collect(),
            guide: GUIDE.to_string(),
        }
    }

    pub fn get_program_version(
        &self,
        req: GetProgramVersionRequest,
    ) -> Result<GetProgramVersionResponse, CoreError> {
        let version = self
            .account
            .programs
            .iter()
            .find(|v| v.id == req.id)
            .ok_or_else(|| CoreError::NotFound("No such program".into()))?;
        Ok(GetProgramVersionResponse {
            summary: Some(version_summary(version)),
            program_json: version.program.to_json(),
        })
    }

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

    pub fn validate_program(
        &self,
        req: ValidateProgramRequest,
    ) -> Result<ValidateProgramResponse, CoreError> {
        let (program, mut problems) = program::validate(&req.program_json);
        if let Some(program) = &program {
            problems.extend(as_set(self.account, program, self.now_ms));
        }
        Ok(ValidateProgramResponse {
            problems: problems.iter().map(problem_proto).collect(),
        })
    }

    pub fn simulate_program(
        &self,
        req: SimulateProgramRequest,
    ) -> Result<SimulateProgramResponse, CoreError> {
        Ok(crate::simulate::simulate(self.account, self.now_ms, &req))
    }

    /// The programme change `from` (by the assistant `via`; empty: in the
    /// app) has waiting, if any: they have one at most, and the next goes on
    /// from it.
    pub fn waiting_program(&self, from: &str, via: &str) -> Option<&'a crate::account::Change> {
        let via: String = via.chars().take(60).collect();
        self.account.changes.iter().find(|c| {
            c.answer.is_none()
                && c.proposed.from == from
                && c.proposed.via == via
                && sets_program(&c.proposed)
        })
    }

    /// Every change sent to the account: waiting first, oldest first, then
    /// the answered, newest first.
    pub fn get_changes(&self) -> GetChangesResponse {
        let changes = self.changes();
        GetChangesResponse {
            pending: changes
                .iter()
                .filter(|c| c.state == ChangeState::Unspecified as i32)
                .count() as i32,
            changes,
        }
    }

    /// What the app and an assistant show of each change sent to the
    /// account (`get_changes`' order): who, what it does in words and, for
    /// a programme, against the programme now; and, while it waits,
    /// whether it still applies.
    pub fn changes(&self) -> Vec<Change> {
        let changes = &self.account.changes;
        let waiting = changes.iter().filter(|c| c.answer.is_none());
        let answered = changes.iter().rev().filter(|c| c.answer.is_some());
        waiting.chain(answered).map(|c| self.change(c)).collect()
    }

    fn change(&self, c: &crate::account::Change) -> Change {
        use crate::account::ChangeAnswer;
        let p = &c.proposed;
        let (state, answered_at_ms) = match c.answer {
            None => (ChangeState::Unspecified, 0),
            Some((ChangeAnswer::Accepted, at)) => (ChangeState::Accepted, at),
            Some((ChangeAnswer::Declined, at)) => (ChangeState::Declined, at),
            Some((ChangeAnswer::Withdrawn, at)) => (ChangeState::Withdrawn, at),
        };
        // Done on a copy: what accepting it would say now.
        let mut problem = String::new();
        let mut nothing_new = None;
        if c.answer.is_none() {
            let mut copy = self.account.clone();
            let accepted = Call::new(&mut copy, self.now_ms, c.id.clone()).accept_change(c);
            match accepted {
                Err(e) => problem = why_not(c, e),
                Ok(_) if sets_program(p) => {
                    nothing_new = crate::plan::nothing_new(self.account, &copy, self.now_ms);
                }
                Ok(_) => {}
            }
        }
        Change {
            id: c.id.clone(),
            at_ms: c.at_ms,
            from: p.from.clone(),
            from_name: p.from_name.clone(),
            via: p.via.clone(),
            note: p.note.clone(),
            title: p.title.clone(),
            state: state as i32,
            answered_at_ms,
            // A workout goes on, or ends: what can't be made to it now
            // never can.
            lapsed: !problem.is_empty()
                && p.ops
                    .iter()
                    .any(|op| matches!(op, ChangeOp::Workout { .. } | ChangeOp::Discard { .. })),
            problem,
            nothing_new: nothing_new.is_some(),
            held_by_phase: nothing_new.map(|n| n.phase).unwrap_or_default(),
            // Only while it waits, and only for a whole programme: one made
            // as edits goes on the programme as it is.
            program_moved: c.answer.is_none()
                && p.ops
                    .iter()
                    .any(|op| matches!(op, ChangeOp::SetProgram { edits, .. } if edits.is_empty()))
                && c.base != crate::account::program_digest(&self.account.program),
            steps: p.ops.iter().map(|op| self.change_step(op)).collect(),
        }
    }

    /// One op as the app shows it: its facts, and a few lines in words.
    fn change_step(&self, op: &ChangeOp) -> ChangeStep {
        let unit = self.account.unit();
        let weight = |lb: f32| weight_text(lb, unit);
        let lift = |key: &str| {
            self.program()
                .exercise(key)
                .map_or_else(|| key.to_string(), |e| e.name.clone())
        };
        let workout = |id: &str| self.account.workout(id);
        match op {
            ChangeOp::SetProgram {
                program,
                edits,
                note,
            } => {
                let after = program_sent(self.program(), program, edits);
                let after = after.as_ref().unwrap_or(program);
                let diff = program_diff(self.program(), after);
                // Its name, when that moves; and that something moves, when
                // it's none of what the diff says (a note, a form cue).
                let named = after.name.trim();
                let mut lines = phase_lines(self.program(), after);
                if !named.is_empty() && named != self.program().name {
                    lines.insert(0, format!("Programme: {named}"));
                }
                if lines.is_empty()
                    && diff.rotation_before == diff.rotation_after
                    && diff.workouts.is_empty()
                    && diff.lifts.is_empty()
                    && diff.numbers.is_empty()
                {
                    lines.push("Programme: Other details changed".into());
                }
                ChangeStep {
                    kind: "set_program".into(),
                    lines,
                    diff: Some(diff),
                    note: note.clone(),
                    ..Default::default()
                }
            }
            ChangeOp::SetByHand(set) => {
                let line = if set.reps <= 0 {
                    format!("{}: Back to the programme's weights", lift(&set.exercise))
                } else {
                    let sets = set.sets.map(|s| format!(", {s} sets")).unwrap_or_default();
                    format!(
                        "{}: {} × {}{sets} next",
                        lift(&set.exercise),
                        weight(set.weight),
                        set.reps
                    )
                };
                ChangeStep {
                    kind: "set_by_hand".into(),
                    lines: vec![line],
                    exercise: set.exercise.clone(),
                    weight_lb: set.weight,
                    reps: set.reps,
                    sets: set.sets.unwrap_or_default(),
                    ..Default::default()
                }
            }
            ChangeOp::BodyWeight {
                weight_kg,
                measured_at_ms,
            } => ChangeStep {
                kind: "body_weight".into(),
                lines: vec![format!(
                    "Body weight: {}",
                    weight(crate::weight_units::kg_to_pounds(*weight_kg))
                )],
                weight_kg: *weight_kg,
                measured_at_ms: *measured_at_ms,
                ..Default::default()
            },
            ChangeOp::StartPhase {
                phase_id, deload, ..
            } => {
                let line = if *deload {
                    "Deload: Starts now".to_string()
                } else {
                    let name = self
                        .program()
                        .phase(phase_id)
                        .map_or_else(|| phase_id.clone(), |p| p.name.clone());
                    format!("{name}: Starts now")
                };
                ChangeStep {
                    kind: "start_phase".into(),
                    lines: vec![line],
                    phase_id: phase_id.clone(),
                    deload: *deload,
                    ..Default::default()
                }
            }
            ChangeOp::Discard { workout_id } => {
                let record = workout(workout_id);
                let name = record.map(|r| r.workout.name.clone()).unwrap_or_default();
                let started = record.map_or(0, |r| r.workout.started_at_ms);
                ChangeStep {
                    kind: "discard".into(),
                    lines: vec![if self.account.active_workout_id == *workout_id {
                        "This workout: Deleted".into()
                    } else {
                        format!("{name}, {}: Deleted", date_text(started, self.utc_offset()))
                    }],
                    workout_id: workout_id.clone(),
                    workout_name: name,
                    workout_started_at_ms: started,
                    ..Default::default()
                }
            }
            ChangeOp::SortLift { exercise, into, .. } => ChangeStep {
                kind: "sort_lift".into(),
                lines: vec![if into.is_empty() {
                    format!("{}: A lift of its own", lift(exercise))
                } else {
                    format!("{}: The same lift as {}", lift(exercise), lift(into))
                }],
                exercise: exercise.clone(),
                ..Default::default()
            },
            ChangeOp::Workout {
                workout_id,
                mutations,
            } => {
                let record = workout(workout_id);
                // Each said of the workout as the ones before it leave it.
                let mut copy = self.account.clone();
                let mut call = Call::new(&mut copy, self.now_ms, "shown");
                let mut new = NewSets::of(call.account, workout_id);
                let mut lines = Vec::new();
                for mutation in mutations {
                    let mut mutation = mutation.clone();
                    if let Some(m) = &mut mutation.mutation {
                        new.to_ids(m);
                        let now = call.account.workout(workout_id);
                        lines.extend(mutation_lines(m, now, &lift, &weight));
                    }
                    let _ = call.apply_workout_changes(vec![mutation]);
                    new.applied(call.account, workout_id);
                }
                ChangeStep {
                    kind: "workout".into(),
                    lines,
                    workout_id: workout_id.clone(),
                    workout_name: record.map(|r| r.workout.name.clone()).unwrap_or_default(),
                    workout_started_at_ms: record.map_or(0, |r| r.workout.started_at_ms),
                    ..Default::default()
                }
            }
        }
    }

    /// The offset days are counted in: the phases', else UTC.
    fn utc_offset(&self) -> i32 {
        self.account
            .phase_start
            .as_ref()
            .map_or(0, |p| p.started.utc_offset_seconds)
    }

    /// The program's exercises as every screen shows them, and the plates.
    pub fn list_exercises(&self) -> ListExercisesResponse {
        let program = self.program();
        let plates = &program.equipment.plates;
        ListExercisesResponse {
            exercises: program
                .exercises
                .iter()
                .map(|e| exercise_info(program, e))
                .collect(),
            lb: Some(PlateProfile {
                bar: plates.bar.lb,
                plates: plates.lb.clone(),
            }),
            kg: Some(PlateProfile {
                bar: plates.bar.kg,
                plates: plates.kg.clone(),
            }),
            muscles: muscle_infos(program),
        }
    }
}

/// The program's muscles as the screens show them, in Home's order.
pub fn muscle_infos(program: &Program) -> Vec<MuscleInfo> {
    program
        .muscles
        .iter()
        .map(|m| {
            let (low, high) = program.band(&m.key);
            MuscleInfo {
                key: m.key.clone(),
                name: m.name.clone(),
                short_name: m.short_name.clone(),
                region: m.region.key().to_string(),
                tracked: m.tracked,
                target_low: low,
                target_high: high,
                own_target: m.target.is_some(),
                recovery_hours: m.recovery_hours.unwrap_or(program.recovery.default_hours),
                own_recovery: m.recovery_hours.is_some(),
            }
        })
        .collect()
}

/// An exercise as every screen shows it.
pub fn exercise_info(program: &Program, e: &crate::program::ExerciseDef) -> ExerciseInfo {
    ExerciseInfo {
        key: e.key.clone(),
        name: e.name.clone(),
        short_name: e.short_name.clone(),
        equipment: e.equipment.to_proto() as i32,
        description: e.description.clone(),
        form: crate::program::form(e).to_string(),
        weights: program
            .weights(&e.key)
            .into_iter()
            .map(|(muscle, sets)| MuscleWeight { muscle, sets })
            .collect(),
        measure: e.measure.to_proto() as i32,
        per_side: e.per_side,
        builtin: Program::builtin().knows(&e.key),
        one_dumbbell: program.one_dumbbell(&e.key),
        unsorted: e.unsorted,
    }
}

fn version_summary(version: &ProgramVersion) -> ProgramSummary {
    ProgramSummary {
        id: version.id.clone(),
        name: version.program.name.clone(),
        author: version.author.clone(),
        note: version.note.clone(),
        set_at_ms: version.at_ms,
        builtin_rules: version.program.uses_builtin_rules(),
    }
}

pub fn problem_proto(p: &Problem) -> ProgramProblem {
    ProgramProblem {
        path: p.path.clone(),
        message: p.message.clone(),
        error: p.error,
    }
}

fn problem_text(p: &Problem) -> String {
    if p.path.is_empty() {
        p.message.clone()
    } else {
        format!("{}: {}", p.path, p.message)
    }
}

/// One of the program's workouts as the API shows it.
pub fn template_of(w: &WorkoutDef) -> WorkoutTemplate {
    WorkoutTemplate {
        id: w.id.clone(),
        name: w.name.clone(),
        exercises: w.exercises.clone(),
        in_rotation: w.rotation,
        notes: w.notes.clone(),
    }
}

/// A library entry as one of the program's workouts, its id the `n`th
/// derived from the event that copies it. Only one the program has no
/// workout of its name is copied: names are the workouts' own.
fn library_copy(entry: &LibraryTemplate, rotation: bool, event_id: &str, n: usize) -> WorkoutDef {
    WorkoutDef {
        id: derived_id(event_id, n),
        name: entry.name.clone(),
        exercises: entry.exercises.clone(),
        rotation,
        notes: String::new(),
        groups: Vec::new(),
        lifts: Default::default(),
    }
}

/// The user has a workout of library entry `id`'s name (copied from it,
/// or one of their own they called that).
fn has_library_entry(program: &Program, id: &str) -> bool {
    crate::template_library::library()
        .iter()
        .find(|e| e.id == id)
        .is_some_and(|e| {
            program
                .workouts
                .iter()
                .any(|w| program::same_name(&w.name, &e.name))
        })
}

/// The library entries for `ids`.
fn library_entries(ids: &[String]) -> Result<Vec<LibraryTemplate>, CoreError> {
    let library = crate::template_library::library();
    ids.iter()
        .map(|id| {
            library
                .iter()
                .find(|e| &e.id == id)
                .cloned()
                .ok_or_else(|| {
                    CoreError::InvalidArgument(format!("unknown library template {id:?}"))
                })
        })
        .collect()
}

/// The ready-made plan the rotation already is: as many workouts, each
/// with the name of one of the plan's entries. The order is not compared
/// (the suggestion does not go through the rotation in order).
fn current_plan(program: &Program) -> Option<&'static LibraryPlan> {
    let rotation: Vec<&WorkoutDef> = program.workouts.iter().filter(|t| t.rotation).collect();
    crate::template_library::plans().iter().find(|plan| {
        rotation.len() == plan.library_ids.len()
            && library_entries(&plan.library_ids).is_ok_and(|entries| {
                entries.iter().all(|e| {
                    rotation
                        .iter()
                        .any(|w| program::same_name(&w.name, &e.name))
                })
            })
    })
}

/// A plan nothing in the app arrives at (a weight past what any history or
/// override leads to, more sets than an override may ask) is refused rather
/// than recorded: every device and partner folds what is recorded.
fn check_decisions(decisions: &[ExerciseDecision]) -> Result<(), CoreError> {
    for d in decisions {
        if !(0.0..=10_000.0).contains(&d.weight) || !(1..=20).contains(&d.sets) {
            return Err(CoreError::InvalidArgument(
                "The plan is out of range".to_string(),
            ));
        }
    }
    Ok(())
}

/// The exercises of a list the program knows, in order, each once: a
/// workout has a lift at most once.
fn known_exercises(program: &Program, keys: &[String]) -> Vec<String> {
    let mut out: Vec<String> = Vec::new();
    for key in keys {
        if program.knows(key) && !out.contains(key) {
            out.push(key.clone());
        }
    }
    out
}

/// The main lifts' starting weights at `strength` on the setup slider.
fn exercise_weights(
    program: &Program,
    strength: f32,
    unit: crate::weight_units::AppWeightUnit,
) -> Vec<ExerciseWeight> {
    crate::onboarding::starting_weights_for_strength(program, strength, unit)
        .into_iter()
        .map(|(exercise, weight_lb)| ExerciseWeight {
            exercise,
            weight_lb,
        })
        .collect()
}

/// Answer one RPC by name, request and response as proto bytes. Methods are
/// the gRPC method names (`"StartWorkout"`, `"GetHome"`, …).
pub fn call(call: &mut Call, method: &str, request: &[u8]) -> Result<Vec<u8>, CoreError> {
    fn decode<T: Message + Default>(bytes: &[u8]) -> Result<T, CoreError> {
        T::decode(bytes).map_err(|e| CoreError::InvalidArgument(format!("bad request: {e}")))
    }
    macro_rules! routes {
        (
            writes { $($w:literal => $wf:ident,)* }
            reads { $($r:literal => $rf:ident,)* }
            plain { $($p:literal => $pf:ident,)* }
        ) => {
            match method {
                $($w => call.$wf(decode(request)?)?.encode_to_vec(),)*
                $($r => call.view().$rf(decode(request)?)?.encode_to_vec(),)*
                $($p => call.view().$pf().encode_to_vec(),)*
                _ => return Err(CoreError::InvalidArgument(format!("unknown method {method:?}"))),
            }
        };
    }
    Ok(routes! {
        writes {
            "StartWorkout" => start_workout,
            "EndWorkout" => end_workout,
            "DiscardWorkout" => discard_workout,
            "AppendWorkoutMutations" => append_workout_mutations,
            "SaveTemplate" => save_template,
            "DeleteTemplate" => delete_template,
            "ReorderTemplates" => reorder_templates,
            "SetOverride" => set_override,
            "CompleteOnboarding" => complete_onboarding,
            "AddLibraryTemplates" => add_library_templates,
            "ApplyLibraryPlan" => apply_library_plan,
            "UpdateSetting" => update_setting,
            "ImportHistory" => import_history,
            "ImportFile" => import_file,
            "SetProgram" => set_program,
            "ResetProgram" => reset_program,
            "AnswerChange" => answer_change,
            "RecordBodyWeight" => record_body_weight,
            "AddBodyMeasure" => add_body_measure,
            "EditBodyMeasure" => edit_body_measure,
            "RemoveBodyMeasure" => remove_body_measure,
            "RecordMeasurements" => record_measurements,
            "SortExercise" => sort_exercise,
            "StartPhase" => start_phase,
        }
        reads {
            "GetWorkout" => get_workout,
            "PreviewAdjustExercise" => preview_adjust_exercise,
            "GetWorkoutHeartRate" => get_workout_heart_rate,
            "GetWorkoutFile" => get_workout_file,
            "GetStartingWeights" => get_starting_weights,
            "GetHome" => get_home,
            "GetTemplatePlan" => get_template_plan,
            "GetProgramVersion" => get_program_version,
            "ValidateProgram" => validate_program,
            "PreviewImport" => preview_import,
            "ListExerciseNotes" => list_exercise_notes,
        }
        plain {
            "GetActiveWorkout" => get_active_workout,
            "ListWorkoutSummaries" => list_workout_summaries,
            "GetExerciseProgress" => get_exercise_progress,
            "ListTemplateLibrary" => list_template_library,
            "GetSettings" => get_settings,
            "ListFoods" => list_foods,
            "GetProgram" => get_program,
            "ListExercises" => list_exercises,
            "GetChanges" => get_changes,
            "GetBodyWeight" => get_body_weight,
            "GetBodyMeasures" => get_body_measures,
        }
    })
}

/// Whether a change sets the programme.
fn sets_program(change: &ChangeProposed) -> bool {
    change
        .ops
        .iter()
        .any(|op| matches!(op, ChangeOp::SetProgram { .. }))
}

/// `program` with `edits` made to it.
fn program_edited(program: &Program, edits: &[serde_json::Value]) -> Result<Program, CoreError> {
    let doc = program::edit::apply(program, edits)
        .map_err(|e| CoreError::InvalidArgument(format!("{}: {}", e.path, e.message)))?;
    let (edited, problems) = program::validate(&doc.to_string());
    edited
        .filter(|_| !problems.iter().any(|p| p.error))
        .ok_or_else(|| CoreError::InvalidArgument(first_error(&problems)))
}

/// The programme a `SetProgram` sets over `now`: its edits made to it, or
/// (a whole one) itself.
fn program_sent(
    now: &Program,
    program: &program::ProgramRef,
    edits: &[serde_json::Value],
) -> Result<Program, CoreError> {
    if edits.is_empty() {
        Ok((*program.0).clone())
    } else {
        program_edited(now, edits)
    }
}

impl crate::account::Change {
    /// The programme it makes of `now`, and the edits it makes it with
    /// (none: a whole one); None when it sets none.
    pub fn program_over(
        &self,
        now: &Program,
    ) -> Option<(Result<Program, CoreError>, &[serde_json::Value])> {
        self.proposed.ops.iter().find_map(|op| match op {
            ChangeOp::SetProgram { program, edits, .. } => {
                Some((program_sent(now, program, edits), edits.as_slice()))
            }
            _ => None,
        })
    }
}

/// Why accepting `change` failed, for the person: the rules' own words when
/// its moment has passed, never a path or a number's range.
fn why_not(change: &crate::account::Change, error: CoreError) -> String {
    if let CoreError::FailedPrecondition(why) = error {
        return why;
    }
    let ops = &change.proposed.ops;
    if sets_program(&change.proposed) {
        "It doesn't fit your programme as it is now"
    } else if ops.iter().any(|op| matches!(op, ChangeOp::Workout { .. })) {
        "It can't be made to the workout as it is now"
    } else {
        "It can't be done any more"
    }
    .into()
}

fn first_error(problems: &[Problem]) -> String {
    problems
        .iter()
        .find(|p| p.error)
        .map(|p| format!("{}: {}", p.path, p.message))
        .unwrap_or_default()
}

/// The sets a run of changes to one workout makes (a lift added, a set
/// logged), by what the later ones call them: a set's own id comes from the
/// event that makes it, and that's only written once the person accepts.
/// "new.2.0" is the first set the third change made.
pub struct NewSets {
    known: HashSet<String>,
    /// Each made set's name and id.
    made: Vec<(String, String)>,
    changes: usize,
}

impl NewSets {
    /// Before the first change to `workout_id`.
    pub fn of(account: &Account, workout_id: &str) -> Self {
        Self {
            known: Self::ids(account, workout_id).collect(),
            made: Vec::new(),
            changes: 0,
        }
    }

    fn ids<'a>(account: &'a Account, workout_id: &str) -> impl Iterator<Item = String> + 'a {
        account.workout(workout_id).into_iter().flat_map(|w| {
            let planned = w.proposed_sets.iter().map(|s| s.id.clone());
            planned.chain(w.completed_sets.iter().map(|s| s.id.clone()))
        })
    }

    /// The next change was made: what it made is named.
    pub fn applied(&mut self, account: &Account, workout_id: &str) {
        let change = self.changes;
        let new: Vec<String> = Self::ids(account, workout_id)
            .filter(|id| !self.known.contains(id))
            .collect();
        for (n, id) in new.into_iter().enumerate() {
            self.known.insert(id.clone());
            self.made.push((format!("new.{change}.{n}"), id));
        }
        self.changes += 1;
    }

    /// Sets called by their ids in `m`, by name instead. Whether any was.
    pub fn to_names(&self, m: &mut workout_mutation::Mutation) -> bool {
        self.swap(m, |(name, id)| (id, name))
    }

    /// Sets called by name in `m`, by their ids.
    fn to_ids(&self, m: &mut workout_mutation::Mutation) {
        self.swap(m, |(name, id)| (name, id));
    }

    fn swap<'a>(
        &'a self,
        m: &mut workout_mutation::Mutation,
        way: impl Fn(&'a (String, String)) -> (&'a String, &'a String),
    ) -> bool {
        let mut any = false;
        for id in named_sets(m) {
            if let Some((_, to)) = self.made.iter().map(&way).find(|(from, _)| *from == id) {
                id.clone_from(to);
                any = true;
            }
        }
        any
    }
}

/// Every set a change to a workout names.
fn named_sets(m: &mut workout_mutation::Mutation) -> Vec<&mut String> {
    use workout_mutation::Mutation as M;
    match m {
        M::CompleteSet(r) => vec![&mut r.proposed_set_id],
        M::StartSet(r) => vec![&mut r.proposed_set_id],
        M::SkipWarmups(r) => vec![&mut r.proposed_set_id],
        M::AnswerRung(r) => vec![&mut r.proposed_set_id],
        M::AnswerEffort(r) => vec![&mut r.proposed_set_id],
        M::EditCompletedSet(r) => vec![&mut r.completed_set_id],
        M::DeleteCompletedSet(r) => vec![&mut r.completed_set_id],
        M::WriteNote(r) => vec![&mut r.set_id],
        M::PlanSets(r) => r.sets.iter_mut().map(|s| &mut s.proposed_set_id).collect(),
        M::AddExercises(_)
        | M::AdjustExerciseWeight(_)
        | M::RemoveExercise(_)
        | M::ReorderExercises(_)
        | M::GroupExercises(_)
        | M::UngroupExercises(_)
        | M::SetSession(_)
        | M::EndWorkout(_) => Vec::new(),
    }
}

/// The workout a change to one names.
fn mutation_workout(m: &workout_mutation::Mutation) -> &str {
    use workout_mutation::Mutation as M;
    match m {
        M::CompleteSet(r) => &r.workout_id,
        M::DeleteCompletedSet(r) => &r.workout_id,
        M::EndWorkout(r) => &r.workout_id,
        M::AddExercises(r) => &r.workout_id,
        M::AdjustExerciseWeight(r) => &r.workout_id,
        M::RemoveExercise(r) => &r.workout_id,
        M::ReorderExercises(r) => &r.workout_id,
        M::EditCompletedSet(r) => &r.workout_id,
        M::StartSet(r) => &r.workout_id,
        M::SkipWarmups(r) => &r.workout_id,
        M::SetSession(r) => &r.workout_id,
        M::AnswerRung(r) => &r.workout_id,
        M::AnswerEffort(r) => &r.workout_id,
        M::WriteNote(r) => &r.workout_id,
        M::PlanSets(r) => &r.workout_id,
        M::GroupExercises(r) => &r.workout_id,
        M::UngroupExercises(r) => &r.workout_id,
    }
}

/// Why throwing away a workout, sent at `sent_ms`, no longer applies: it
/// is gone, under way, or was finished since (a workout sent to be thrown
/// away while under way that they went on to finish is theirs to keep).
fn discard_lapsed(account: &Account, workout_id: &str, sent_ms: i64) -> Option<String> {
    let Some(workout) = account.workout(workout_id) else {
        return Some("The workout it throws away is gone already".into());
    };
    let ended = workout.workout.ended_at_ms;
    if ended > sent_ms {
        Some("The workout it throws away was finished since".into())
    } else {
        None
    }
}

/// Why changes to a workout have lapsed, or None: the workout is gone, or
/// it isn't the one under way any more (a correction to done sets alone
/// still applies to a finished workout).
fn lapsed(account: &Account, workout_id: &str, mutations: &[WorkoutMutation]) -> Option<String> {
    if account.workout(workout_id).is_none() {
        return Some("The workout it changes is gone".into());
    }
    let only_corrections = mutations.iter().all(|m| {
        matches!(
            m.mutation,
            Some(workout_mutation::Mutation::EditCompletedSet(_))
        )
    });
    (account.active_workout_id != workout_id && !only_corrections)
        .then(|| "The workout it changes is over".into())
}

/// Whether [change] is to a workout it can't be made to any more.
fn workout_over(account: &Account, change: &crate::account::Change) -> bool {
    change.proposed.ops.iter().any(|op| match op {
        ChangeOp::Workout {
            workout_id,
            mutations,
        } => lapsed(account, workout_id, mutations).is_some(),
        ChangeOp::Discard { workout_id } => {
            discard_lapsed(account, workout_id, change.at_ms).is_some()
        }
        _ => false,
    })
}

/// Why one change to a workout under way has nothing left to change, or
/// None: the set it names is done or gone, or its lift is. Without this it
/// could be refused in the reducer's words, or land where it wasn't meant.
fn moment_passed(record: &WorkoutRecord, m: &workout_mutation::Mutation) -> Option<String> {
    use workout_mutation::Mutation as M;
    let lift = |key: &str| {
        record
            .program
            .exercise(key)
            .map_or_else(|| key.to_string(), |e| e.name.clone())
    };
    let done_of = |set: &str| {
        record
            .completed_sets
            .iter()
            .find(|c| c.proposed_set_id == set && c.ended_at_ms > 0)
    };
    // A set still to do: not, why.
    let to_do = |id: &str| -> Option<String> {
        let set = record.proposed_sets.iter().find(|s| s.id == id);
        match set {
            Some(s) if done_of(id).is_some() => Some(format!(
                "{} is already done",
                set_name(record, &s.id, &lift)
            )),
            Some(s) if !s.cancelled => None,
            _ => Some("That set isn't in the workout any more".into()),
        }
    };
    let here = |key: &str| {
        record
            .proposed_sets
            .iter()
            .any(|s| s.exercise == key && !s.cancelled)
    };
    let gone =
        |key: &str| (!here(key)).then(|| format!("{} isn't in the workout any more", lift(key)));
    let finished = |key: &str| {
        record
            .proposed_sets
            .iter()
            .filter(|s| s.exercise == key && !s.cancelled && !s.warmup)
            .all(|s| done_of(&s.id).is_some())
            .then(|| format!("{} is already done", lift(key)))
    };
    let done_id = |id: &str| {
        (!record.completed_sets.iter().any(|c| c.id == id))
            .then(|| "That set isn't done any more".to_string())
    };
    match m {
        M::StartSet(r) => to_do(&r.proposed_set_id),
        M::CompleteSet(r) => to_do(&r.proposed_set_id),
        M::EditCompletedSet(r) => done_id(&r.completed_set_id),
        M::DeleteCompletedSet(r) => done_id(&r.completed_set_id),
        M::AnswerRung(AnswerRungRequest {
            proposed_set_id, ..
        })
        | M::AnswerEffort(AnswerEffortRequest {
            proposed_set_id, ..
        }) => match done_of(proposed_set_id) {
            Some(c) if c.reps_left != RepsLeft::Unspecified as i32 || c.jump_lb > 0.0 => {
                Some("That set is already answered".into())
            }
            Some(_) => None,
            None => Some("That set isn't done any more".into()),
        },
        M::AddExercises(r) => r
            .exercises
            .iter()
            .all(|key| here(key))
            .then(|| "It's already in the workout".into()),
        M::RemoveExercise(r) => gone(&r.exercise).or_else(|| finished(&r.exercise)),
        // More sets than are done gives it some to do again.
        M::AdjustExerciseWeight(r) => gone(&r.exercise).or_else(|| {
            let done = record
                .proposed_sets
                .iter()
                .filter(|s| s.exercise == r.exercise && s.is_working() && done_of(&s.id).is_some())
                .count();
            (r.sets as usize <= done)
                .then(|| finished(&r.exercise))
                .flatten()
        }),
        M::GroupExercises(r) => r.exercises.iter().find_map(|key| gone(key)),
        M::UngroupExercises(r) => r.exercises.iter().find_map(|key| gone(key)),
        M::SkipWarmups(r) if r.proposed_set_id.is_empty() => {
            gone(&r.exercise).or_else(|| finished(&r.exercise))
        }
        M::SkipWarmups(r) => to_do(&r.proposed_set_id),
        M::PlanSets(r) => {
            let last = last_done(record).map(|c| c.proposed_set_id.as_str());
            let over = r.sets.iter().all(|p| {
                // A done set's own rest can change while it runs.
                done_of(&p.proposed_set_id).is_some()
                    && (last != Some(p.proposed_set_id.as_str())
                        || !record.workout.lifting_set_id.is_empty())
            });
            let only_rest = |p: &SetPlan| {
                *p == SetPlan {
                    proposed_set_id: p.proposed_set_id.clone(),
                    rest_seconds: p.rest_seconds,
                    ..Default::default()
                }
            };
            match r.sets.iter().find(|p| !only_rest(p)) {
                // Taken out, it can be put back.
                Some(p) if p.cancelled == Some(false) => done_of(&p.proposed_set_id).map(|c| {
                    format!(
                        "{} is already done",
                        set_name(record, &c.proposed_set_id, &lift)
                    )
                }),
                Some(p) => to_do(&p.proposed_set_id),
                None => over.then(|| "That rest is over".into()),
            }
        }
        M::WriteNote(r) => (!r.note_id.is_empty()
            && !record.workout.notes.iter().any(|n| n.id == r.note_id))
        .then(|| "That note is gone".into()),
        M::ReorderExercises(_) | M::EndWorkout(_) | M::SetSession(_) => None,
    }
}

/// The set done last.
fn last_done(record: &WorkoutRecord) -> Option<&CompletedSet> {
    record
        .completed_sets
        .iter()
        .filter(|c| c.ended_at_ms > 0)
        .max_by_key(|c| c.ended_at_ms)
}

/// A set done or a workout ended, sent a while before it is accepted, isn't
/// timed before a set done in between, nor before its own start.
fn not_before_the_last_set(record: &WorkoutRecord, m: &mut workout_mutation::Mutation) {
    use workout_mutation::Mutation as M;
    let last = last_done(record).map_or(0, |c| c.ended_at_ms);
    match m {
        M::CompleteSet(r) if r.completed_at_ms > 0 => {
            let started = if record.workout.lifting_set_id == r.proposed_set_id {
                record.workout.lifting_started_at_ms
            } else {
                0
            };
            r.completed_at_ms = r.completed_at_ms.max(last).max(started);
        }
        M::EndWorkout(r) if r.ended_at_ms > 0 => r.ended_at_ms = r.ended_at_ms.max(last),
        _ => {}
    }
}

/// A planned set by its lift and its place among that lift's sets: "Squat
/// set 3".
fn set_name(record: &WorkoutRecord, id: &str, lift: &dyn Fn(&str) -> String) -> String {
    let Some(set) = record.proposed_sets.iter().find(|s| s.id == id) else {
        return "a set".into();
    };
    let name = lift(&set.exercise);
    if set.warmup {
        return format!("{name} warm-up");
    }
    if set.calibration {
        return format!("{name} ramp set");
    }
    let n = record
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == set.exercise && !s.warmup && !s.calibration)
        .position(|s| s.id == id)
        .unwrap_or_default();
    format!("{name} set {}", n + 1)
}

/// A weight in pounds as the person reads it, in their unit.
fn weight_text(lb: f32, unit: crate::weight_units::AppWeightUnit) -> String {
    let (value, name) = match unit {
        crate::weight_units::AppWeightUnit::Kg => (unit.from_lb(lb), "kg"),
        crate::weight_units::AppWeightUnit::Lb => (lb, "lb"),
    };
    let text = format!("{:.1}", value);
    let text = text.strip_suffix(".0").unwrap_or(&text);
    format!("{text} {name}")
}

/// The day `at_ms` falls on, `utc_offset` seconds east of UTC, as
/// YYYY-MM-DD.
fn date_text(at_ms: i64, utc_offset: i32) -> String {
    // Days since 1970-01-01 to a civil date (Howard Hinnant's algorithm).
    let days = (at_ms + i64::from(utc_offset) * 1000).div_euclid(86_400_000);
    let z = days + 719_468;
    let era = z.div_euclid(146_097);
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let day = doy - (153 * mp + 2) / 5 + 1;
    let month = if mp < 10 { mp + 3 } else { mp - 9 };
    let year = yoe + era * 400 + i64::from(month <= 2);
    format!("{year:04}-{month:02}-{day:02}")
}

/// One change to a workout in words, a line for each thing it does: what it
/// is about, then what becomes of it ("Deadlift: 275 → 285 lb, 3 × 3").
fn mutation_lines(
    m: &workout_mutation::Mutation,
    record: Option<&WorkoutRecord>,
    lift: &dyn Fn(&str) -> String,
    weight: &dyn Fn(f32) -> String,
) -> Vec<String> {
    use workout_mutation::Mutation as M;
    let names = |keys: &[String]| keys.iter().map(|k| lift(k)).collect::<Vec<_>>().join(", ");
    let set_name = |id: &str| record.map_or_else(|| "a set".into(), |r| set_name(r, id, lift));
    let done_set = |id: &str| {
        record
            .and_then(|w| w.completed_sets.iter().find(|c| c.id == id))
            .map_or_else(
                || "a done set".to_string(),
                |c| set_name(&c.proposed_set_id),
            )
    };
    let left = |reps_left: i32| match RepsLeft::try_from(reps_left) {
        Ok(RepsLeft::ZeroToOne) => "0–1 more in the tank",
        Ok(RepsLeft::TwoToFour) => "2–4 more in the tank",
        Ok(RepsLeft::FivePlus) => "5 or more in the tank",
        _ => "done",
    };
    let line = match m {
        M::AddExercises(r) => {
            return r
                .exercises
                .iter()
                .map(|k| format!("{}: Added", lift(k)))
                .collect()
        }
        M::RemoveExercise(r) => format!("{}: Removed", lift(&r.exercise)),
        M::AdjustExerciseWeight(r) => {
            // From the lift's next working set still to do, against its
            // weight now: "Squat: 205 → 225 lb, 3 × 5 from set 3".
            let next = record.and_then(|w| next_working_set(w, &r.exercise));
            let mut parts = vec![match next {
                Some((_, now)) if now > 0.0 && now != r.working_weight => {
                    let now = weight(now);
                    let now = now.split(' ').next().unwrap_or(&now).to_string();
                    format!("{now} → {}", weight(r.working_weight))
                }
                _ => weight(r.working_weight),
            }];
            match (r.sets, r.target_reps) {
                (0, 0) => {}
                (0, reps) => parts.push(format!("{reps} reps")),
                (sets, 0) => parts.push(format!("{sets} sets")),
                (sets, reps) => parts.push(format!("{sets} × {reps}")),
            }
            // Some of its working sets are done already: those stay.
            let from = match next {
                Some((n, _)) if n > 0 => format!(" from set {}", n + 1),
                _ => String::new(),
            };
            format!("{}: {}{from}", lift(&r.exercise), parts.join(", "))
        }
        M::ReorderExercises(r) => format!("Order: {}", names(&r.exercises)),
        // One rest for many sets, said once a lift.
        M::PlanSets(r)
            if r.sets.len() > 1
                && r.sets.iter().all(|p| {
                    p.rest_seconds.is_some()
                        && *p
                            == SetPlan {
                                proposed_set_id: p.proposed_set_id.clone(),
                                rest_seconds: r.sets[0].rest_seconds,
                                ..Default::default()
                            }
                }) =>
        {
            let mut lifts: Vec<String> = Vec::new();
            for p in &r.sets {
                let name = record
                    .and_then(|w| w.proposed_sets.iter().find(|s| s.id == p.proposed_set_id))
                    .map(|s| lift(&s.exercise));
                if let Some(name) = name.filter(|name| !lifts.contains(name)) {
                    lifts.push(name);
                }
            }
            let rest = r.sets[0].rest_seconds.unwrap_or_default();
            return lifts
                .into_iter()
                .map(|name| format!("{name}: Rest {rest} s"))
                .collect();
        }
        M::PlanSets(r) => {
            return r
                .sets
                .iter()
                .map(|p| {
                    let mut parts = Vec::new();
                    match (p.target_weight, p.target_reps) {
                        (Some(w), Some(reps)) => parts.push(format!("{} × {reps}", weight(w))),
                        (Some(w), None) => parts.push(weight(w)),
                        (None, Some(reps)) => parts.push(format!("{reps} reps")),
                        (None, None) => {}
                    }
                    if let Some(rest) = p.rest_seconds {
                        parts.push(format!("rest {rest} s"));
                    }
                    if p.amrap == Some(true) {
                        parts.push("as many as you can".into());
                    }
                    if let Some(rir) = p.target_rir {
                        parts.push(if rir < 0 {
                            "no effort target".into()
                        } else {
                            format!("{rir} in the tank")
                        });
                    }
                    if let Some(tempo) = &p.tempo {
                        parts.push(format!("tempo {tempo}"));
                    }
                    match p.skipped {
                        Some(true) => parts.push("skipped".into()),
                        Some(false) => parts.push("put back".into()),
                        None => {}
                    }
                    if p.cancelled == Some(true) {
                        parts.push("taken out".into());
                    }
                    format!("{}: {}", set_name(&p.proposed_set_id), parts.join(", "))
                })
                .collect()
        }
        M::GroupExercises(r) => format!(
            "{}: {}",
            if r.exercises.len() > 2 {
                "Circuit"
            } else {
                "Superset"
            },
            r.exercises
                .iter()
                .map(|k| lift(k))
                .collect::<Vec<_>>()
                .join(" + ")
        ),
        M::UngroupExercises(r) => format!("Ungroup: {}", names(&r.exercises)),
        M::SkipWarmups(r) if r.proposed_set_id.is_empty() => {
            format!("{}: No warm-ups", lift(&r.exercise))
        }
        M::SkipWarmups(r) => format!("{}: Skip", set_name(&r.proposed_set_id)),
        M::EditCompletedSet(r) => {
            format!(
                "{}: Corrected to {} × {}",
                done_set(&r.completed_set_id),
                weight(r.actual_weight),
                r.actual_reps
            )
        }
        M::CompleteSet(r) => format!(
            "{}: Done, {} × {}",
            set_name(&r.proposed_set_id),
            weight(r.actual_weight),
            r.actual_reps
        ),
        M::DeleteCompletedSet(r) => format!("{}: Not done", done_set(&r.completed_set_id)),
        M::StartSet(r) => format!("{}: Start now", set_name(&r.proposed_set_id)),
        M::AnswerRung(r) if r.jump_lb > 0.0 => format!(
            "{}: {} more next",
            set_name(&r.proposed_set_id),
            weight(r.jump_lb)
        ),
        M::AnswerRung(r) => format!("{}: {}", set_name(&r.proposed_set_id), left(r.reps_left)),
        M::AnswerEffort(r) => format!("{}: {}", set_name(&r.proposed_set_id), left(r.reps_left)),
        M::WriteNote(r) if r.text.is_empty() => "Note: Removed".into(),
        M::WriteNote(r) if !r.set_id.is_empty() => {
            format!("Note on {}: {}", set_name(&r.set_id), r.text)
        }
        M::WriteNote(r) => format!("Note: {}", r.text),
        M::EndWorkout(_) => "Workout: Ended".into(),
        // Not sent (`Call::decided`).
        M::SetSession(_) => return Vec::new(),
    };
    vec![line]
}

/// [exercise]'s next working set still to do in [record]: its place among
/// the lift's working sets (from 0) and its weight now.
fn next_working_set(record: &WorkoutRecord, exercise: &str) -> Option<(usize, f32)> {
    let done = |id: &str| {
        record
            .completed_sets
            .iter()
            .any(|c| c.proposed_set_id == id && c.ended_at_ms != 0)
    };
    record
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == exercise && !s.warmup && !s.calibration && !s.cancelled)
        .enumerate()
        .find(|(_, s)| !done(&s.id))
        .map(|(n, s)| (n, s.target_weight))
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

/// Each phase a programme change adds, changes or takes away: "Strength
/// phase: 3 weeks, its own settings", "Deload phase: 1 week, weights at 60%".
fn phase_lines(before: &Program, after: &Program) -> Vec<String> {
    let mut lines: Vec<String> = after
        .phases
        .iter()
        .filter(|p| before.phase(&p.id) != Some(p))
        .map(|p| {
            let mut what = match p.weeks {
                1 => "1 week".to_string(),
                weeks => format!("{weeks} weeks"),
            };
            if p.scale != 1.0 {
                what.push_str(&format!(", weights at {}%", (p.scale * 100.0).round()));
            }
            if !p.settings.is_empty() || !p.lifts.is_empty() {
                what.push_str(", its own settings");
            }
            format!("{} phase: {what}", p.name)
        })
        .collect();
    lines.extend(
        before
            .phases
            .iter()
            .filter(|p| after.phase(&p.id).is_none())
            .map(|p| format!("{} phase: Removed", p.name)),
    );
    lines
}

/// What a programme change does, `before` to `after`: what the week
/// becomes, each trained lift's rule where it changes, and the other
/// numbers it changes.
fn program_diff(before: &Program, after: &Program) -> ProgramDiff {
    let rotation = |p: &Program| -> Vec<String> {
        p.workouts
            .iter()
            .filter(|w| w.rotation)
            .map(|w| w.name.clone())
            .collect()
    };
    let lift_names = |p: &Program, keys: &[String]| -> Vec<String> {
        keys.iter()
            .map(|k| p.exercise(k).map_or_else(|| k.clone(), |e| e.name.clone()))
            .collect()
    };
    // Workouts added, changed (lifts, groups or rotation) or removed.
    let mut workouts = Vec::new();
    for w in &after.workouts {
        match before.workout(&w.id) {
            None => workouts.push(WorkoutChange {
                verb: ChangeVerb::Add as i32,
                name: w.name.clone(),
                exercises: lift_names(after, &w.exercises),
            }),
            Some(was) if was != w => workouts.push(WorkoutChange {
                verb: ChangeVerb::Change as i32,
                name: w.name.clone(),
                exercises: lift_names(after, &w.exercises),
            }),
            Some(_) => {}
        }
    }
    for w in &before.workouts {
        if after.workout(&w.id).is_none() {
            workouts.push(WorkoutChange {
                verb: ChangeVerb::Remove as i32,
                name: w.name.clone(),
                exercises: Vec::new(),
            });
        }
    }
    // The lifts trained, with the change and without: their rules.
    let mut keys: Vec<String> = Vec::new();
    for w in after.workouts.iter().chain(&before.workouts) {
        for k in &w.exercises {
            if !keys.contains(k) {
                keys.push(k.clone());
            }
        }
    }
    let lifts: Vec<LiftRuleChange> = keys
        .iter()
        .filter(|k| after.knows(k))
        .filter_map(|k| {
            let was = rule_summary(before, k);
            let now = rule_summary(after, k);
            // A rest that changed only because the programme's own did is
            // said once, among the numbers; a lift is listed for its rule,
            // or for a rest of its own.
            let own_rest = |p: &Program| p.exercise(k).and_then(|e| e.settings.rest_seconds);
            let rule_moved = RuleSummary {
                rest_seconds: now.rest_seconds,
                ..was.clone()
            } != now;
            (rule_moved || own_rest(before) != own_rest(after)).then(|| LiftRuleChange {
                exercise: k.clone(),
                name: after
                    .exercise(k)
                    .map(|e| e.name.clone())
                    .unwrap_or_default(),
                before: before.knows(k).then_some(was),
                after: Some(now),
            })
        })
        .collect();
    ProgramDiff {
        rotation_before: rotation(before),
        rotation_after: rotation(after),
        workouts,
        lifts,
        numbers: number_changes(before, after),
    }
}

/// A lift's usual settings as numbers: how it progresses, its sets, reps
/// and rest, and the scheme that lays out its sets.
fn rule_summary(p: &Program, key: &str) -> RuleSummary {
    use crate::program::Progression as P;
    let s = p.resolve(key, Default::default());
    let mut r = RuleSummary {
        kind: s.progression.kind().to_string(),
        scheme: s.scheme.clone(),
        sets: s.sets,
        reps: s.rep_low,
        rep_low: s.rep_low,
        rep_high: s.rep_high,
        rest_seconds: s.rest_seconds,
        ..Default::default()
    };
    match &s.progression {
        P::EstimatedMax => {}
        P::Fixed { weight_lb } => r.weight_lb = *weight_lb,
        P::Linear {
            increment_lb,
            deload_after_fails,
            deload_factor,
        } => {
            r.increment_lb = *increment_lb;
            r.deload_after_fails = *deload_after_fails;
            r.deload_factor = *deload_factor;
        }
        P::Double {
            increment_lb,
            rep_step,
        } => {
            r.increment_lb = *increment_lb;
            r.rep_step = *rep_step;
        }
        P::Cycle { steps } => r.cycle_steps = steps.len() as i32,
        P::Formula(f) => r.note = f.note.clone(),
        P::PercentOfMax { fraction } => r.fraction = *fraction,
    }
    r
}

/// The numbers two programs differ in, outside what is said elsewhere
/// (exercises, workouts, phases, schemes, the name and notes): each
/// by its path. At most 20.
fn number_changes(before: &Program, after: &Program) -> Vec<NumberChange> {
    fn walk(path: &str, a: &serde_json::Value, b: &serde_json::Value, out: &mut Vec<NumberChange>) {
        use serde_json::Value as V;
        match (a, b) {
            (V::Object(x), V::Object(y)) => {
                for (k, bv) in y {
                    let at = if path.is_empty() {
                        k.clone()
                    } else {
                        format!("{path}.{k}")
                    };
                    if let Some(av) = x.get(k) {
                        walk(&at, av, bv, out);
                    }
                }
            }
            (V::Array(x), V::Array(y)) if x.len() == y.len() => {
                for (i, (av, bv)) in x.iter().zip(y).enumerate() {
                    walk(&format!("{path}[{i}]"), av, bv, out);
                }
            }
            (V::Number(x), V::Number(y)) if x != y => out.push(NumberChange {
                path: path.to_string(),
                before: x.as_f64().unwrap_or(0.0),
                after: y.as_f64().unwrap_or(0.0),
            }),
            (V::Bool(x), V::Bool(y)) if x != y => out.push(NumberChange {
                path: path.to_string(),
                before: f64::from(u8::from(*x)),
                after: f64::from(u8::from(*y)),
            }),
            _ => {}
        }
    }
    let strip = |p: &Program| {
        let mut v = crate::with_defaults(|| serde_json::to_value(p)).expect("a program serialises");
        if let serde_json::Value::Object(map) = &mut v {
            for k in [
                "exercises",
                "workouts",
                "phases",
                "schemes",
                "name",
                "notes",
            ] {
                map.remove(k);
            }
        }
        v
    };
    let mut out = Vec::new();
    walk("", &strip(before), &strip(after), &mut out);
    out.truncate(20);
    out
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

/// What a program would meet as the account's: its lifts as the account
/// has them, no workout name doubled, and where the phases would run on
/// from. Validating, simulating and setting it check the same.
pub(crate) fn as_set(account: &Account, program: &Program, now_ms: i64) -> Vec<Problem> {
    let mut problems = program::validate_for_account(program, &account.exercises_used());
    problems.extend(program::names_doubled(&account.program, program));
    problems.extend(crate::phase::restart_problem(account, program, now_ms));
    problems
}
