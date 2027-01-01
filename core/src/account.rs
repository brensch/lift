//! The account: everything one person has recorded, as the fold of their
//! events. `apply` is the only way it changes, and it runs the same on the
//! phone (to show a write now) and on the server (to keep its copy).

mod mend;

use crate::collections::FastSet;
use std::collections::{BTreeMap, BTreeSet};
use std::sync::Arc;

use crate::events::{
    BodyMeasureAdded, BodyMeasureEdited, BodyMeasured, BodyWeightMeasured, ChangeAnswered,
    ChangeProposed, ChangeReverted, Event, Fact, HistoryImported, OverrideSet, PhaseStarted,
    ProgramEdited, ProgramSet, WorkoutStarted, WorkoutsEdit,
};
use crate::history::WorkoutRecord;
use crate::ids::Ids;
use crate::muscles::{GroupChange, MuscleGroups};
use crate::pb::{
    user_setting, BodyMeasure, BodyMeasureReading, BodyWeightReading, UserSetting, Workout,
    WorkoutNote,
};
use crate::plan::Override;
use crate::program::{
    before, catalogue, ExerciseChange, ExerciseDef, PerUnit, Program, ProgramRef,
};
use crate::weight_units::{unit_from_proto, AppWeightUnit};
use crate::workout::{self as reducer, WorkoutError};

/// Why a write can't be made. Nothing changes when one is returned.
#[derive(Clone, Debug, PartialEq)]
pub enum CoreError {
    InvalidArgument(String),
    NotFound(String),
    FailedPrecondition(String),
}

impl std::fmt::Display for CoreError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::InvalidArgument(m) | Self::NotFound(m) | Self::FailedPrecondition(m) => {
                f.write_str(m)
            }
        }
    }
}

impl From<WorkoutError> for CoreError {
    fn from(error: WorkoutError) -> Self {
        match error {
            WorkoutError::FailedPrecondition(m) => Self::FailedPrecondition(m.to_string()),
        }
    }
}

/// The longest a body measure's name and unit may be, in characters.
pub const MEASURE_NAME_MAX: usize = 40;
pub const MEASURE_UNIT_MAX: usize = 12;

/// Whether [name] and [unit] are a body measure's, beside [measures] (but
/// [except], the one being renamed): a name, trimmed, no other measure's
/// (in any case), neither too long.
pub fn check_measure(
    measures: &[BodyMeasure],
    except: Option<&str>,
    name: &str,
    unit: &str,
) -> Result<(), CoreError> {
    if name.trim().is_empty() || name.trim() != name || unit.trim() != unit {
        return Err(invalid("a measurement has a name, trimmed"));
    }
    if name.chars().count() > MEASURE_NAME_MAX || unit.chars().count() > MEASURE_UNIT_MAX {
        return Err(invalid("a measurement's name or unit is too long"));
    }
    let lower = name.to_lowercase();
    if measures
        .iter()
        .any(|m| Some(m.id.as_str()) != except && m.name.to_lowercase() == lower)
    {
        return Err(invalid("there is a measurement by that name already"));
    }
    Ok(())
}

fn invalid(message: impl Into<String>) -> CoreError {
    CoreError::InvalidArgument(message.into())
}

/// A change sent to the account (`ChangeProposed`), waiting or answered.
#[derive(Clone, Debug, PartialEq)]
pub struct Change {
    /// The `ChangeProposed` event's id.
    pub id: String,
    pub at_ms: i64,
    pub proposed: ChangeProposed,
    /// How it was answered, and when; None while it waits.
    pub answer: Option<(ChangeAnswer, i64)>,
    /// Of one that sets a whole programme, the one it was sent against
    /// ([`Account::digest`]): another now means theirs changed since, in any
    /// way. It is said of it, and stops nothing. 0 of any other change.
    pub base: u64,
    /// What `base` is once the account counts by small muscles, so a build
    /// that counted so when it was sent and one told later say the same of
    /// it; 0 once it does.
    pub base_small: u64,
    /// The change that took its place, when it was withdrawn for one.
    pub replaced_by: String,
    /// What it did, said when it was answered.
    pub said: Vec<String>,
}

/// What an empty barbell can weigh: from a light training bar to a heavy
/// speciality one.
const BARBELL_LB: std::ops::RangeInclusive<f32> = 10.0..=100.0;
const BARBELL_KG: std::ops::RangeInclusive<f32> = 5.0..=45.0;

/// The answered changes an account keeps, the newest: the log has the rest.
pub const MAX_ANSWERED_CHANGES: usize = 20;

/// A programme as a number (FNV-1a of its JSON), the same on every device:
/// two that differ in anything differ here but by chance.
pub fn program_digest(program: &Program) -> u64 {
    let json = serde_json::to_vec(program).expect("a program serialises");
    fnv(0xcbf2_9ce4_8422_2325, &json)
}

/// A programme's digest with the muscle groups that go with it.
fn with_groups(program: u64, groups: &MuscleGroups) -> u64 {
    fnv(
        program,
        &serde_json::to_vec(groups).expect("groups serialise"),
    )
}

fn fnv(from: u64, bytes: &[u8]) -> u64 {
    bytes.iter().fold(from, |hash, byte| {
        (hash ^ u64::from(*byte)).wrapping_mul(0x0100_0000_01b3)
    })
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ChangeAnswer {
    Accepted,
    Declined,
    /// Taken back for the sender: their access gone, or replaced by a
    /// newer change of theirs.
    Withdrawn,
}

/// One program the account has had: who set it, when and why.
#[derive(Clone, Debug, PartialEq)]
pub struct ProgramVersion {
    /// The `ProgramSet` event's id.
    pub id: String,
    pub at_ms: i64,
    pub author: String,
    pub note: String,
    pub program: ProgramRef,
}

/// A `PhaseStarted`, and when.
#[derive(Clone, Debug, PartialEq)]
pub struct PhaseStart {
    pub at_ms: i64,
    pub started: PhaseStarted,
}

#[derive(Clone, Debug, Default, PartialEq)]
pub struct Account {
    /// At most one per kind.
    pub settings: Vec<UserSetting>,
    /// Every program set, oldest first. The last is the one that plans; with
    /// none, the built-in program does.
    pub programs: Vec<ProgramVersion>,
    /// The program that plans: the last set, or the built-in one.
    pub program: ProgramRef,
    /// The person's muscle groups, in their order.
    pub muscle_groups: MuscleGroups,
    /// Whether an event about small muscles is in the log. From then on the
    /// groups and the exercises are changed by those alone: a programme set
    /// by an app from before them changes neither.
    pub edited_small: bool,
    /// When the first of those was recorded (unix ms).
    pub small_since_ms: i64,
    /// The last programme of the schema before; none: the built-in one of
    /// it. What a past week was judged by then still counts (`gym_stats`).
    pub program_before: Option<ProgramRef>,
    /// The person's own exercises taken away since it counts by small
    /// muscles, each as it was: another phone may have gone on with one
    /// (`account/mend.rs`).
    pub gone_exercises: Vec<ExerciseDef>,
    /// Per exercise: the weight a lift never done calibrates from (lb),
    /// from onboarding or imported history.
    pub starting_weights: BTreeMap<String, f32>,
    /// Per exercise: the user's latest override.
    pub overrides: BTreeMap<String, Override>,
    /// In the order they were started.
    pub workouts: Vec<Arc<WorkoutRecord>>,
    /// Changes sent by the person's own assistant, a friend or a friend's,
    /// oldest first, answered or not.
    pub changes: Vec<Change>,
    /// The workout under way, or empty.
    pub active_workout_id: String,
    /// Sign-up is done.
    pub onboarded: bool,
    /// Every body weight recorded, by when it was measured, oldest first
    /// (in the order they came for the same time): the last is the
    /// person's weight.
    pub body_weights: Vec<BodyWeightReading>,
    /// What else the person measures of their body, in the order they were
    /// added, each with its readings oldest first.
    pub measures: Vec<BodyMeasure>,
    /// Where the programme's phases run from: the last `PhaseStarted`, and
    /// when. Which phase and week it is now is worked out when asked
    /// (`crate::phase`).
    pub phase_start: Option<PhaseStart>,
    /// Heart-rate readings are left out: the server never reads them (the
    /// phone shows them), and they are most of what an account holds.
    pub without_heart_rate: bool,
    /// How the workout under way came to be as it is; none with none.
    pub under_way: Option<UnderWay>,
}

/// The workout under way as it started, and each event that changed it
/// since, in order: what taking one back works it out again from
/// ([`Account::revert`]). Heart rate is in neither.
#[derive(Clone, Debug, PartialEq)]
pub struct UnderWay {
    pub start: Arc<WorkoutRecord>,
    /// Their `seq` left at 0: a phone's has none until the server gives one.
    pub since: Vec<Event>,
}

impl Account {
    /// The account after `events`, in order. An event that can't apply
    /// (made by a different version of these rules) changes nothing.
    pub fn fold<'a>(events: impl IntoIterator<Item = &'a Event>) -> Self {
        Self::default().folding(events)
    }

    /// The same, without heart-rate readings: the server's account.
    pub fn fold_without_heart_rate<'a>(events: impl IntoIterator<Item = &'a Event>) -> Self {
        Self {
            without_heart_rate: true,
            ..Self::default()
        }
        .folding(events)
    }

    fn folding<'a>(mut self, events: impl IntoIterator<Item = &'a Event>) -> Self {
        for event in events {
            self.replay(event);
        }
        self
    }

    /// Fold in one event already in the log: it takes its place whether or
    /// not it applies. Returns why it didn't, if it didn't.
    pub fn replay(&mut self, event: &Event) -> Option<CoreError> {
        self.apply(event).err()
    }

    /// Apply a new event: all of it, or (on an error) none of it.
    pub fn apply(&mut self, event: &Event) -> Result<(), CoreError> {
        let mut ids = Ids::new(&event.id);
        let at = event.at_ms;
        match &event.fact {
            Fact::WorkoutStarted(started) => self.start_workout(started, &event.id, &mut ids)?,
            Fact::HeartRateRecorded(recorded) => {
                let samples = recorded
                    .samples()
                    .ok_or_else(|| invalid("heart rate's gaps and bpms don't match"))?;
                let without = self.without_heart_rate;
                let workout = self.workout_mut(&recorded.workout_id)?;
                if !without {
                    workout.heart_rate = samples;
                }
            }
            Fact::ProgramSet(set) => self.set_program(set, &event.id, at),
            Fact::ProgramEdited(edited) => self.edit_program(edited)?,
            Fact::ExerciseEdited(edited) => {
                self.count_by_small_muscles(at);
                if !self.edit_gone(edited) {
                    Arc::make_mut(&mut self.program.0).edit_exercise(edited);
                }
            }
            Fact::OwnExerciseRemoved(removed) => {
                self.count_by_small_muscles(at);
                self.remove_exercise(&removed.exercise);
            }
            Fact::MuscleGroupEdited(edited) => {
                self.count_by_small_muscles(at);
                self.muscle_groups.edit(edited);
            }
            Fact::MuscleGroupRemoved(removed) => {
                self.count_by_small_muscles(at);
                self.muscle_groups.remove(&removed.id);
            }
            Fact::MuscleGroupsOrdered(ordered) => {
                self.count_by_small_muscles(at);
                self.muscle_groups.order(&ordered.ids);
            }
            Fact::ChangeProposed(proposed) => {
                if !(1..=crate::events::MAX_CHANGE_OPS).contains(&proposed.ops.len()) {
                    return Err(invalid("a change is 1 to 20 things to do"));
                }
                // Only a whole programme takes the place of one.
                let (base, base_small) = if proposed.sets_whole_program() {
                    (self.digest(), self.digest_small())
                } else {
                    (0, 0)
                };
                self.changes.push(Change {
                    id: event.id.clone(),
                    at_ms: at,
                    proposed: proposed.clone(),
                    answer: None,
                    base,
                    base_small,
                    replaced_by: String::new(),
                    said: Vec::new(),
                });
            }
            Fact::ChangeAnswered(answered) => {
                let answer = match (answered.accepted, answered.withdrawn) {
                    (true, true) => return Err(invalid("a change is accepted or withdrawn")),
                    (true, false) => ChangeAnswer::Accepted,
                    (false, true) => ChangeAnswer::Withdrawn,
                    (false, false) => ChangeAnswer::Declined,
                };
                let index = self
                    .changes
                    .iter()
                    .position(|c| c.id == answered.change_id)
                    .ok_or_else(|| CoreError::NotFound("No such change".into()))?;
                // Accepted by someone who hadn't heard another took its
                // place: it counts, while the other still waits.
                let other = self.took_its_place(index);
                let replaced = answer == ChangeAnswer::Accepted
                    && matches!(
                        self.changes[index].answer,
                        Some((ChangeAnswer::Withdrawn, _))
                    )
                    && other.is_some();
                if self.changes[index].answer.is_some() && !replaced {
                    return Err(invalid("that change is already answered"));
                }
                // What an accepted change does lands with the answer, or
                // none of it does.
                if !answered.facts.is_empty() {
                    if answer != ChangeAnswer::Accepted {
                        return Err(invalid("only an accepted change does anything"));
                    }
                    let mut after = self.clone();
                    for (i, fact) in answered.facts.iter().enumerate() {
                        if !ChangeAnswered::carries(fact) {
                            return Err(invalid("an accepted change can't do that"));
                        }
                        after.apply(&Event {
                            seq: event.seq,
                            id: format!("{}.{i}", event.id),
                            at_ms: at,
                            fact: fact.clone(),
                        })?;
                    }
                    *self = after;
                }
                let change = &mut self.changes[index];
                change.answer = Some((answer, at));
                change.replaced_by.clone_from(&answered.replaced_by);
                change.said.clone_from(&answered.said);
                // What it did is in the log: answered, it keeps who sent it
                // and what it was called, not the programmes it held.
                change.proposed.ops.clear();
                if let Some(other) = other.filter(|_| replaced) {
                    let other = &mut self.changes[other];
                    other.answer = Some((ChangeAnswer::Withdrawn, at));
                    other.proposed.ops.clear();
                }
                let answered_count = self.changes.iter().filter(|c| c.answer.is_some()).count();
                if answered_count > MAX_ANSWERED_CHANGES {
                    let oldest = self
                        .changes
                        .iter()
                        .position(|c| c.answer.is_some())
                        .expect("one is answered");
                    self.changes.remove(oldest);
                }
            }
            Fact::OverrideSet(set) => self.set_override(set, at)?,
            Fact::PhaseStarted(started) => {
                if started.phase_id.len() > 64
                    || started.utc_offset_seconds.abs() > 18 * 3600
                    || started
                        .resume
                        .as_ref()
                        .is_some_and(|r| r.phase_id.len() > 64 || !(0..=52).contains(&r.weeks_done))
                {
                    return Err(invalid("Phase out of range"));
                }
                self.phase_start = Some(PhaseStart {
                    at_ms: at,
                    started: started.clone(),
                });
            }
            Fact::Onboarded(onboarded) => {
                if onboarded.unit != crate::pb::WeightUnit::Unspecified as i32 {
                    self.set_setting(UserSetting {
                        setting: Some(user_setting::Setting::WeightUnit(
                            crate::pb::WeightUnitConfig {
                                unit: onboarded.unit,
                            },
                        )),
                    })?;
                }
                for w in &onboarded.starting_weights {
                    self.starting_weights
                        .insert(w.exercise.clone(), w.weight_lb);
                }
                if self.program.workouts.is_empty() && !onboarded.workouts.is_empty() {
                    self.edit_program(&ProgramEdited {
                        edit: WorkoutsEdit::Add {
                            workouts: onboarded.workouts.clone(),
                        },
                    })?;
                }
                self.onboarded = true;
            }
            Fact::SettingUpdated(updated) => {
                self.set_setting(updated.setting.clone().unwrap_or_default())?
            }
            Fact::HistoryImported(imported) => self.import(imported),
            Fact::WorkoutDiscarded(discarded) => {
                let index = self.workout_index(&discarded.workout_id)?;
                self.workouts.remove(index);
                if self.active_workout_id == discarded.workout_id {
                    self.active_workout_id.clear();
                    self.under_way = None;
                }
            }
            Fact::BodyWeightMeasured(measured) => self.measure_body_weight(measured)?,
            Fact::BodyMeasureAdded(added) => self.add_measure(added, &event.id)?,
            Fact::BodyMeasureEdited(edited) => self.edit_measure(edited)?,
            Fact::BodyMeasureRemoved(removed) => {
                let index = self.measure_index(&removed.measure_id)?;
                self.measures.remove(index);
            }
            Fact::BodyMeasured(measured) => self.measure_body(measured)?,
            // Recorded by a newer app: it folds once this one is updated.
            Fact::Unknown => return Err(invalid("a kind not known to this version")),
            // Kept so no seq moves; nothing reads it.
            Fact::Retired(_) => return Err(invalid("a kind no longer folded")),
            Fact::ChangeReverted(reverted) => self.revert(reverted)?,
            _ => {
                self.change_workout(event, &mut ids)?;
                if let Some(under) = &mut self.under_way {
                    if event.workout_id() == Some(&under.start.workout.id) {
                        under.since.push(Event {
                            seq: 0,
                            ..event.clone()
                        });
                    }
                }
            }
        }
        self.mend_lifts(event);
        Ok(())
    }

    // ── Reads the rules need ──

    /// Whether `fact` holds a programme of small muscles for an account that
    /// doesn't count by them: an app from before them refuses every event it
    /// comes with, and stops syncing. Never recorded, and refused from a
    /// phone.
    pub fn too_new_for(&self, fact: &Fact) -> bool {
        !self.program.small() && fact.holds_small()
    }

    /// What an assistant's change is made against, as a number: the
    /// programme, and the muscle groups once they are the account's own.
    pub fn digest(&self) -> u64 {
        let program = program_digest(&self.program);
        if !self.program.small() {
            return program;
        }
        with_groups(program, &self.muscle_groups)
    }

    /// What [`Self::digest`] is once the account counts by small muscles; 0
    /// when it does.
    fn digest_small(&self) -> u64 {
        if self.program.small() {
            return 0;
        }
        let converted = self.converted();
        with_groups(program_digest(&converted.program), &converted.groups)
    }

    /// The unit the user picked; every snap and step rounds in it.
    pub fn unit(&self) -> AppWeightUnit {
        self.settings
            .iter()
            .find_map(|s| match &s.setting {
                Some(user_setting::Setting::WeightUnit(c)) => Some(unit_from_proto(c.unit)),
                _ => None,
            })
            .unwrap_or(AppWeightUnit::Lb)
    }

    /// What the person said their empty barbell weighs; none: the
    /// programme's.
    fn barbell(&self) -> Option<PerUnit> {
        self.settings.iter().find_map(|s| match &s.setting {
            Some(user_setting::Setting::Barbell(c)) => Some(PerUnit { lb: c.lb, kg: c.kg }),
            _ => None,
        })
    }

    /// The food the person counts their calories in (`crate::foods`): the
    /// default until they pick one, or when they picked one this version
    /// doesn't have.
    pub fn food(&self) -> crate::pb::Food {
        let chosen = self.settings.iter().find_map(|s| match &s.setting {
            Some(user_setting::Setting::FoodUnit(c)) => Some(c.key.as_str()),
            _ => None,
        });
        crate::foods::food(chosen.unwrap_or_default())
    }

    /// How far from F (0) to M (1) the person's body is; 1 until they say.
    pub fn body_mix(&self) -> f32 {
        self.settings
            .iter()
            .find_map(|s| match &s.setting {
                Some(user_setting::Setting::BodyFigure(c)) => Some(c.mix),
                _ => None,
            })
            .unwrap_or(1.0)
    }

    /// The id of the program that plans; empty for the built-in one.
    pub fn program_id(&self) -> &str {
        self.programs.last().map_or("", |v| v.id.as_str())
    }

    pub fn workout(&self, id: &str) -> Option<&WorkoutRecord> {
        self.workout_index(id).ok().map(|i| &*self.workouts[i])
    }

    fn workout_mut(&mut self, id: &str) -> Result<&mut WorkoutRecord, CoreError> {
        // Shared with the accounts this one was cloned from (the phone's
        // placed and shown): copied only once it changes.
        let index = self.workout_index(id)?;
        Ok(Arc::make_mut(&mut self.workouts[index]))
    }

    /// The place of the workout `id`, looked for from the newest: nearly
    /// every event is about the workout under way. No two have one id: a
    /// workout's is its start's event's, and an import skips those held.
    fn workout_index(&self, id: &str) -> Result<usize, CoreError> {
        self.workouts
            .iter()
            .rposition(|r| r.workout.id == id)
            .ok_or_else(|| CoreError::NotFound("Workout not found".into()))
    }

    pub fn active_workout(&self) -> Option<&WorkoutRecord> {
        if self.active_workout_id.is_empty() {
            return None;
        }
        self.workout(&self.active_workout_id)
    }

    /// Every exercise the account names in its history, overrides and
    /// starting weights: what a program must keep.
    pub fn exercises_used(&self) -> BTreeSet<String> {
        let mut used: BTreeSet<String> = self
            .workouts
            .iter()
            .flat_map(|r| r.proposed_sets.iter().map(|s| s.exercise.clone()))
            .collect();
        used.extend(self.overrides.keys().cloned());
        used.extend(self.starting_weights.keys().cloned());
        used.remove("");
        used
    }

    /// Those of [`Self::exercises_used`] the programme has lost: taken out on
    /// one phone and done on another, or ones only a newer app knows.
    pub fn exercises_lost(&self) -> BTreeSet<String> {
        // A lift's sets come one after another, and this is asked at every
        // programme of a log: each run of them is looked up once.
        let mut last = "";
        let mut lost = BTreeSet::new();
        let sets = self.workouts.iter().flat_map(|r| r.proposed_sets.iter());
        let named = sets.map(|s| s.exercise.as_str());
        let named = named.chain(self.overrides.keys().map(String::as_str));
        for key in named.chain(self.starting_weights.keys().map(String::as_str)) {
            if key != last && !key.is_empty() && !self.program.knows(key) {
                lost.insert(key.to_string());
            }
            last = key;
        }
        lost
    }

    /// What a new programme must keep: what they have done and this one has.
    /// One already lost isn't asked for, or nothing could be changed until it
    /// was there again.
    pub fn exercises_to_keep(&self) -> BTreeSet<String> {
        let mut used = self.exercises_used();
        used.retain(|key| self.program.knows(key));
        used
    }

    // ── Writes ──

    /// A body weight, in its place by when it was measured. One the account
    /// holds already (the same weight at the same time, from two phones)
    /// is not kept twice.
    fn measure_body_weight(&mut self, measured: &BodyWeightMeasured) -> Result<(), CoreError> {
        let weight_kg = measured.weight_kg;
        if !weight_kg.is_finite() || weight_kg <= 0.0 {
            return Err(invalid("a body weight is a positive number"));
        }
        let at = measured.measured_at_ms;
        if self
            .body_weights
            .iter()
            .any(|r| r.measured_at_ms == at && r.weight_kg == weight_kg)
        {
            return Err(invalid("that body weight is recorded already"));
        }
        let place = self
            .body_weights
            .partition_point(|r| r.measured_at_ms <= at);
        self.body_weights.insert(
            place,
            BodyWeightReading {
                weight_kg,
                measured_at_ms: at,
                from_health: measured.from_health,
            },
        );
        Ok(())
    }

    /// The place of the body measure [id] in [Account::measures].
    fn measure_index(&self, id: &str) -> Result<usize, CoreError> {
        self.measures
            .iter()
            .position(|m| m.id == id)
            .ok_or_else(|| CoreError::NotFound("No such measurement".into()))
    }

    /// A new body measure, its id the event's.
    fn add_measure(&mut self, added: &BodyMeasureAdded, id: &str) -> Result<(), CoreError> {
        check_measure(&self.measures, None, &added.name, &added.unit)?;
        if self.measures.iter().any(|m| m.id == id) {
            return Err(invalid("that measurement is added already"));
        }
        self.measures.push(BodyMeasure {
            id: id.to_string(),
            name: added.name.clone(),
            unit: added.unit.clone(),
            readings: vec![],
        });
        Ok(())
    }

    fn edit_measure(&mut self, edited: &BodyMeasureEdited) -> Result<(), CoreError> {
        let index = self.measure_index(&edited.measure_id)?;
        check_measure(
            &self.measures,
            Some(&edited.measure_id),
            &edited.name,
            &edited.unit,
        )?;
        let measure = &mut self.measures[index];
        measure.name = edited.name.clone();
        measure.unit = edited.unit.clone();
        Ok(())
    }

    /// Each value into its measure's readings, in its place by when it was
    /// measured.
    fn measure_body(&mut self, measured: &BodyMeasured) -> Result<(), CoreError> {
        if measured.values.is_empty() {
            return Err(invalid("a measurement holds a value"));
        }
        let at = measured.measured_at_ms;
        let mut indexes = Vec::with_capacity(measured.values.len());
        for v in &measured.values {
            if !v.value.is_finite() {
                return Err(invalid("a measurement is a number"));
            }
            let index = self.measure_index(&v.measure_id)?;
            if indexes.contains(&index) {
                return Err(invalid("a measurement is taken once at a time"));
            }
            indexes.push(index);
        }
        for (v, index) in measured.values.iter().zip(indexes) {
            let readings = &mut self.measures[index].readings;
            let place = readings.partition_point(|r| r.measured_at_ms <= at);
            readings.insert(
                place,
                BodyMeasureReading {
                    measured_at_ms: at,
                    value: v.value,
                },
            );
        }
        Ok(())
    }

    /// A start: the workout, with the name and unit it started with, its
    /// sets laid out from the decisions recorded on the event by the
    /// program it was planned under. Nothing else of the account is read.
    fn start_workout(
        &mut self,
        req: &WorkoutStarted,
        workout_id: &str,
        ids: &mut Ids,
    ) -> Result<(), CoreError> {
        let workout = Workout {
            id: workout_id.to_string(),
            name: req.name.clone(),
            started_at_ms: req.started_at_ms,
            template_id: req.template_id.clone(),
            motivation: req.motivation.clone(),
            motivation_by: req.motivation_by.clone(),
            planned_seconds: req
                .decisions
                .iter()
                .map(|d| d.estimated_seconds.max(0))
                .fold(0, i32::saturating_add),
            ..Default::default()
        };
        let mut record = WorkoutRecord::new(workout, Vec::new(), Vec::new());
        let unit = unit_from_proto(req.unit);
        record.unit = unit;
        record.done_in_order = req.done_in_order;
        record.program = req
            .rules
            .as_ref()
            .map(|rules| ProgramRef::new(rules.program()))
            .unwrap_or_else(Program::builtin_before);
        reducer::apply_add_exercises(&mut record, &req.decisions, unit, ids)?;
        let record = Arc::new(record);
        self.under_way = Some(UnderWay {
            start: record.clone(),
            since: Vec::new(),
        });
        self.workouts.push(record);
        self.active_workout_id = workout_id.to_string();
        Ok(())
    }

    /// A change to the workout under way taken back ([`Account::without`]).
    fn revert(&mut self, reverted: &ChangeReverted) -> Result<(), CoreError> {
        let (mut record, since) = self.without(&reverted.workout_id, &reverted.event_ids)?;
        let now = self.workout_mut(&reverted.workout_id)?;
        record.heart_rate = std::mem::take(&mut now.heart_rate);
        *now = record;
        if let Some(under) = &mut self.under_way {
            under.since = since;
        }
        Ok(())
    }

    /// The workout under way as if the events `ids` never were, without its
    /// heart rate: worked out again from its start by every other, which
    /// come with it. An error when one of them isn't there, or a later one
    /// rests on them: a set they added was started, done or changed since,
    /// or a lift they added was.
    pub fn without(
        &self,
        workout_id: &str,
        ids: &[String],
    ) -> Result<(WorkoutRecord, Vec<Event>), CoreError> {
        let under = self
            .under_way
            .as_ref()
            .filter(|u| u.start.workout.id == workout_id)
            .ok_or_else(|| CoreError::FailedPrecondition("That workout is over".into()))?;
        let taken = |e: &Event| ids.contains(&e.id);
        if ids.is_empty() || under.since.iter().filter(|e| taken(e)).count() != ids.len() {
            return Err(CoreError::NotFound("No such change".into()));
        }
        let since: Vec<Event> = under.since.iter().filter(|e| !taken(e)).cloned().collect();
        let mut again = Account {
            workouts: vec![under.start.clone()],
            active_workout_id: workout_id.to_string(),
            ..Self::default()
        };
        let rests_on_it =
            || CoreError::FailedPrecondition("Something done since rests on that change".into());
        for event in &since {
            again
                .change_workout(event, &mut Ids::new(&event.id))
                .map_err(|_| rests_on_it())?;
        }
        let record = (*again.workouts.remove(0)).clone();
        let now = self
            .workout(workout_id)
            .ok_or_else(|| CoreError::NotFound("Workout not found".into()))?;
        let lift_gone = |lift: &str| {
            now.proposed_sets.iter().any(|s| s.exercise == lift)
                && !record.proposed_sets.iter().any(|s| s.exercise == lift)
        };
        let set_gone = |id: &str| {
            now.proposed_sets.iter().any(|s| s.id == id)
                && !record.proposed_sets.iter().any(|s| s.id == id)
        };
        // These change nothing, and say nothing, without what they are about.
        if since.iter().any(|e| match &e.fact {
            Fact::SetStarted(f) => set_gone(&f.proposed_set_id),
            Fact::WarmupsSkipped(f) => set_gone(&f.proposed_set_id) || lift_gone(&f.exercise),
            Fact::ExerciseAdjusted(f) => lift_gone(&f.exercise),
            Fact::ExerciseRemoved(f) => lift_gone(&f.exercise),
            Fact::ExercisesUngrouped(f) => f.exercises.iter().any(|e| lift_gone(e)),
            _ => false,
        }) {
            return Err(rests_on_it());
        }
        Ok((record, since))
    }

    /// The workout under way from its start, event by event: `each` is given
    /// every one with the workout before and after it.
    pub fn each_change(
        &self,
        workout_id: &str,
        mut each: impl FnMut(&Event, &WorkoutRecord, &WorkoutRecord),
    ) -> Result<(), CoreError> {
        let Some(under) = self
            .under_way
            .as_ref()
            .filter(|u| u.start.workout.id == workout_id)
        else {
            return Ok(());
        };
        let mut again = Account {
            workouts: vec![under.start.clone()],
            active_workout_id: workout_id.to_string(),
            ..Self::default()
        };
        for event in &under.since {
            let before = again.workouts[0].clone();
            again.change_workout(event, &mut Ids::new(&event.id))?;
            each(event, &before, &again.workouts[0]);
        }
        Ok(())
    }

    /// This account with `record` in place of its workout of that id.
    pub fn with_workout(&self, record: WorkoutRecord) -> Result<Account, CoreError> {
        let mut copy = self.clone();
        let id = record.workout.id.clone();
        *copy.workout_mut(&id)? = record;
        Ok(copy)
    }

    /// One change to a workout, through the reducer: all of it, or (on an
    /// error) none of it. It rounds in the workout's own unit.
    fn change_workout(&mut self, event: &Event, ids: &mut Ids) -> Result<(), CoreError> {
        let (fact, at) = (&event.fact, event.at_ms);
        let workout_id = fact
            .workout_id()
            .ok_or_else(|| invalid("not a fact about a workout"))?;
        let index = self.workout_index(workout_id)?;
        // A change to the plan while resting can change what the rest is
        // for (a set added after what was the lift's last, a superset split):
        // a rest the usual rule set is set by it again, in the new plan.
        let replans = matches!(
            fact,
            Fact::ExercisesAdded(_)
                | Fact::ExerciseAdjusted(_)
                | Fact::ExerciseRemoved(_)
                | Fact::ExercisesReordered(_)
                | Fact::SetsPlanned(_)
                | Fact::ExercisesGrouped(_)
                | Fact::ExercisesUngrouped(_)
        );
        // One can also be refused part-way, so it is made on a copy (without
        // the heart rate), put back once the whole of it applied. The others,
        // nearly every event of a workout, are refused before they change
        // anything or not at all: they are made where the workout is.
        let mut copy = replans.then(|| self.workouts[index].without_heart_rate());
        let record = match &mut copy {
            Some(copy) => copy,
            None => Arc::make_mut(&mut self.workouts[index]),
        };
        let unit = record.unit;
        let resting = reducer::rest_under_way(record, at)
            .filter(|(_, until, by_rule)| replans && until == by_rule)
            .map(|(i, _, _)| i);
        match fact {
            Fact::SetCompleted(completed) => {
                reducer::apply_complete_set_to_active(record, completed, unit, ids);
                // The target may be one the resolution just appended (a
                // rung's `{done_id}:0`), so it is checked after applying.
                if !record
                    .completed_sets
                    .iter()
                    .any(|c| c.proposed_set_id == completed.proposed_set_id)
                {
                    return Err(CoreError::FailedPrecondition(
                        "Proposed set not found".into(),
                    ));
                }
            }
            Fact::SetStarted(started) => reducer::apply_start_set_to_active(record, started, unit),
            Fact::WarmupsSkipped(skipped) => reducer::apply_skip_warmups_to_active(record, skipped),
            Fact::RungAnswered(answered) => {
                reducer::apply_answer_rung_to_active(record, answered, unit, at)
            }
            Fact::EffortAnswered(answered) => {
                reducer::apply_answer_effort_to_active(record, answered)
            }
            Fact::LiftAnswered(answered) => reducer::apply_answer_lift_to_active(record, answered)?,
            Fact::SetUndone(undone) => {
                reducer::apply_delete_completed_set_to_active(record, undone, unit, at)
            }
            Fact::WorkoutEnded(ended) => {
                // Ending twice changes nothing.
                if record.workout.ended_at_ms > 0 {
                    return Ok(());
                }
                record.workout.ended_at_ms = ended.ended_at_ms;
                record.workout.rating = ended.rating;
                if self.active_workout_id == record.workout.id {
                    self.active_workout_id.clear();
                    self.under_way = None;
                }
            }
            Fact::ExercisesAdded(added) => {
                if added
                    .definitions
                    .iter()
                    .any(|d| !record.program.knows(&d.key))
                {
                    record.program =
                        ProgramRef::new(record.program.with_exercises(&added.definitions));
                }
                reducer::apply_add_exercises(record, &added.decisions, unit, ids)?
            }
            Fact::ExerciseAdjusted(adjusted) => {
                reducer::apply_adjust_exercise_weight(record, adjusted, unit, ids, at)?
            }
            Fact::ExerciseRemoved(removed) => reducer::apply_remove_exercise(record, removed)?,
            Fact::ExercisesReordered(reordered) => {
                reducer::apply_reorder_exercises(record, reordered)?
            }
            Fact::SetsPlanned(planned) => reducer::apply_plan_sets(record, planned, unit)?,
            Fact::ExercisesGrouped(grouped) => reducer::apply_group_exercises(record, grouped)?,
            Fact::ExercisesUngrouped(ungrouped) => {
                reducer::apply_ungroup_exercises(record, ungrouped)?
            }
            Fact::SetEdited(edited) => {
                reducer::apply_edit_completed_set_to_active(record, edited, unit, at)?
            }
            Fact::SessionSet(set) => record.workout.session_id = set.session_id.clone(),
            Fact::WorkoutNoted(noted) => {
                let notes = &mut record.workout.notes;
                match notes.iter().position(|n| n.id == noted.note_id) {
                    Some(i) if noted.text.is_empty() => {
                        notes.remove(i);
                    }
                    Some(i) => {
                        notes[i].text = noted.text.clone();
                        notes[i].draft = noted.draft;
                    }
                    None if noted.text.is_empty() => return Err(invalid("an empty note")),
                    None => notes.push(WorkoutNote {
                        id: noted.note_id.clone(),
                        at_ms: at,
                        text: noted.text.clone(),
                        set_id: noted.set_id.clone(),
                        draft: noted.draft,
                    }),
                }
            }
            Fact::WorkoutEndMoved(moved) => {
                if record.workout.ended_at_ms == 0 {
                    return Err(invalid("the workout has not ended"));
                }
                record.workout.ended_at_ms = moved.ended_at_ms;
                let end_ms = moved.ended_at_ms;
                record.heart_rate.retain(|s| s.sampled_at_ms <= end_ms);
            }
            _ => return Err(invalid("not a fact about a workout")),
        }
        if let Some(i) = resting {
            if let Some((_, _, by_rule)) = reducer::rest_under_way(record, at) {
                record.completed_sets[i].rest_until_ms = by_rule;
            }
        }
        if let Some(mut changed) = copy {
            let now = Arc::make_mut(&mut self.workouts[index]);
            changed.heart_rate = std::mem::take(&mut now.heart_rate);
            *now = changed;
        }
        Ok(())
    }

    /// A program, whole, as the one that plans from now on. Programs are
    /// checked when recorded (`api::Call::set_program`, and the server for
    /// a pushed one); the fold takes what was recorded.
    fn set_program(&mut self, set: &ProgramSet, id: &str, at: i64) {
        let cleaned = set.program.as_before().map(|program| ProgramSet {
            program: ProgramRef::new(program),
            ..set.clone()
        });
        let set = cleaned.as_ref().unwrap_or(set);
        // The history keeps the document as set; what the account lifts by
        // has the built-in lifts added since, too, and is on their barbell.
        let mut program = (*set.program).clone();
        let mut document = None;
        let mut gone = Vec::new();
        if set.program.small() {
            self.count_by_small_muscles(at);
        } else {
            program = program.with_every_builtin();
            if self.edited_small {
                let converted;
                (program, converted, gone) = self.set_from_before(&set.program, program);
                document = Some(converted);
            }
        }
        if self.edited_small && set.program.small() {
            document = Some(program.clone());
            // Exercises are changed one by one (`ExerciseEdited`), so what a
            // programme set offline says of one changed since doesn't undo
            // it; one it brings that isn't here is new.
            let new: Vec<_> = program
                .exercises
                .iter()
                .filter(|e| self.program.exercises.get(&e.key).is_none() && !e.builtin)
                .cloned()
                .collect();
            program.exercises = self.program.exercises.clone();
            program.exercises.edit(|list| list.extend(new));
        }
        if let Some(bar) = self.barbell() {
            program.equipment.plates.bar = bar;
        }
        self.program = ProgramRef::new(program);
        for key in gone {
            self.remove_exercise(&key);
        }
        self.programs.push(ProgramVersion {
            id: id.to_string(),
            at_ms: at,
            author: set.author.clone(),
            note: set.note.clone(),
            program: set.program.clone(),
        });
        if let Some(document) = document {
            self.mend_program(&document);
        }
    }

    /// A programme of the schema before (`document`, and `whole` with every
    /// built-in lift) for an account that counts by small muscles: set by a
    /// phone that hadn't heard. Its exercises and groups are the account's
    /// with what it changed of the last such one: nothing changed there while
    /// offline is lost, nor anything changed here since. Also the document as
    /// one of small muscles, and the exercises it took out.
    fn set_from_before(
        &mut self,
        document: &ProgramRef,
        whole: Program,
    ) -> (Program, Program, Vec<String>) {
        let was = self.program_before.replace(ProgramRef::new(whole));
        let was = was.unwrap_or_else(Program::builtin_before);
        let (was, now) = (
            before::converted(&was, &was),
            before::converted(document, document),
        );
        let mut program = now.program.clone();
        program.exercises = self.program.exercises.clone();
        let mut gone = Vec::new();
        for change in was.program.exercise_changes_to(&now.program) {
            match change {
                ExerciseChange::Edited(edited) => {
                    if !self.edit_gone(&edited) {
                        program.edit_exercise(&edited);
                    }
                }
                ExerciseChange::Removed(key) => gone.push(key),
            }
        }
        for change in was.groups.changes_to(&now.groups) {
            match change {
                GroupChange::Edited(edited) => self.muscle_groups.edit(&edited),
                GroupChange::Removed(id) => self.muscle_groups.remove(&id),
                GroupChange::Ordered(ids) => self.muscle_groups.order(&ids),
            }
        }
        (program, now.program, gone)
    }

    /// From here on the account counts by small muscles, whatever it was set
    /// by: its programme is read as one that does, and its groups are its
    /// own.
    pub(crate) fn count_by_small_muscles(&mut self, at_ms: i64) {
        if self.edited_small {
            return;
        }
        self.edited_small = true;
        self.small_since_ms = at_ms;
        // Its body is the number alone from here on: no app that reads only
        // the letter reads this account.
        for setting in &mut self.settings {
            if let Some(user_setting::Setting::BodyFigure(body)) = &mut setting.setting {
                body.figure.clear();
            }
        }
        if self.program.small() {
            return;
        }
        let converted = self.converted();
        self.program_before = Some(self.program.clone());
        self.program = ProgramRef::new(converted.program);
        self.muscle_groups = converted.groups;
        // What each change was made against, read anew: as every build that
        // counted so when it was sent has it.
        for change in &mut self.changes {
            change.base = std::mem::take(&mut change.base_small);
        }
        // What two phones left named and missing before then.
        let document = self.program.clone();
        self.mend_program(&document);
    }

    /// The programme and groups once the account counts by small muscles.
    fn converted(&self) -> before::Converted {
        let builtin = Program::builtin_before();
        let document = self.programs.last().map_or(&builtin, |v| &v.program);
        before::converted(document, &self.program)
    }

    /// An exercise of the person's own taken away, unless their history or
    /// their workouts have it.
    fn remove_exercise(&mut self, key: &str) {
        let own = self.program.exercises.get(key).is_some_and(|e| !e.builtin);
        let in_workout = |w: &crate::program::WorkoutDef| w.exercises.iter().any(|e| e == key);
        let in_phase = |p: &crate::program::Phase| p.lifts.contains_key(key);
        // With the app's of the same key there, what was done and what is
        // planned are of that one from now on.
        let apps = catalogue::exercise(key);
        if !own
            || apps.is_none()
                && (self.exercises_used().contains(key)
                    || self.program.workouts.iter().any(in_workout)
                    || self.program.phases.iter().any(in_phase))
        {
            return;
        }
        if apps.is_none() {
            let was = self.program.exercises.get(key).cloned();
            self.gone_exercises.retain(|e| e.key != key);
            self.gone_exercises.extend(was);
        }
        let program = Arc::make_mut(&mut self.program.0);
        program.exercises.edit(|list| list.retain(|e| e.key != key));
        self.mend_hints();
    }

    /// The change still waiting that took the place of the one at `index`,
    /// itself or by way of others that did.
    fn took_its_place(&self, index: usize) -> Option<usize> {
        let mut at = index;
        for _ in 0..self.changes.len() {
            let next = &self.changes[at].replaced_by;
            if next.is_empty() {
                return None;
            }
            at = self.changes.iter().position(|c| c.id == *next)?;
            if self.changes[at].answer.is_none() {
                return Some(at);
            }
        }
        None
    }

    /// An edit to the current program's workouts, if the program it
    /// leaves checks out.
    fn edit_program(&mut self, edited: &ProgramEdited) -> Result<(), CoreError> {
        let program = edited_program(&self.program, &edited.edit)?;
        if self.edited_small {
            return self
                .mend_edited(program)
                .map_err(|problem| invalid(format!("{}: {}", problem.path, problem.message)));
        }
        if let Some(problem) = crate::program::check_folded(&program)
            .into_iter()
            .find(|p| p.error)
        {
            return Err(invalid(format!("{}: {}", problem.path, problem.message)));
        }
        self.program = ProgramRef::new(program);
        Ok(())
    }

    fn set_setting(&mut self, mut setting: UserSetting) -> Result<(), CoreError> {
        if let Some(user_setting::Setting::BodyFigure(body)) = &mut setting.setting {
            body.mix = body.from_f_to_m();
            if self.edited_small {
                body.figure.clear();
            }
        }
        let kind = setting_kind(&setting).ok_or_else(|| invalid("setting is empty"))?;
        if let Some(user_setting::Setting::Barbell(bar)) = &setting.setting {
            if !BARBELL_LB.contains(&bar.lb) || !BARBELL_KG.contains(&bar.kg) {
                return Err(invalid("no barbell weighs that"));
            }
        }
        self.settings.retain(|s| setting_kind(s) != Some(kind));
        self.settings.push(setting);
        if let Some(bar) = self.barbell() {
            if self.program.equipment.plates.bar != bar {
                let mut program = (*self.program).clone();
                program.equipment.plates.bar = bar;
                self.program = ProgramRef::new(program);
            }
        }
        Ok(())
    }

    /// The user's own weight and reps (and maybe sets) for a lift, replacing
    /// any before; reps of 0 removes it.
    fn set_override(&mut self, req: &OverrideSet, at: i64) -> Result<(), CoreError> {
        // One this version doesn't have yet (a newer app's) keeps what was
        // set for it.
        if !self.program.small() && !self.program.knows(&req.exercise) {
            return Err(invalid("Unknown exercise"));
        }
        if req.clear_sets {
            if req.sets.is_some_and(|sets| !(1..=20).contains(&sets)) {
                return Err(invalid("Sets out of range"));
            }
            if let Some(over) = self.overrides.get_mut(&req.exercise) {
                over.sets = req.sets;
            }
            return Ok(());
        }
        if req.reps <= 0 {
            self.overrides.remove(&req.exercise);
            return Ok(());
        }
        if !(0.0..=2000.0).contains(&req.weight) || req.reps > 100 {
            return Err(invalid("Weight or reps out of range"));
        }
        if req.sets.is_some_and(|sets| !(1..=20).contains(&sets)) {
            return Err(invalid("Sets out of range"));
        }
        self.overrides.insert(
            req.exercise.clone(),
            Override {
                at_ms: at,
                weight: req.weight,
                reps: req.reps,
                sets: req.sets,
            },
        );
        Ok(())
    }

    fn import(&mut self, req: &HistoryImported) {
        let mut held: FastSet<String> =
            self.workouts.iter().map(|r| r.workout.id.clone()).collect();
        for imported in &req.workouts {
            let Some(workout) = imported.workout.clone() else {
                continue;
            };
            if !held.insert(workout.id.clone()) {
                continue;
            }
            self.workouts.push(Arc::new(WorkoutRecord {
                workout,
                proposed_sets: imported.proposed_sets.clone(),
                completed_sets: imported.completed_sets.clone(),
                heart_rate: if self.without_heart_rate {
                    Vec::new()
                } else {
                    imported.heart_rate.clone()
                },
                exercise_logs: imported.exercise_logs.clone(),
                unit: self.unit(),
                program: self.program.clone(),
                done_in_order: false,
            }));
        }
        self.workouts.sort_by_key(|r| r.workout.started_at_ms);
        for w in &req.starting_weights {
            self.starting_weights
                .insert(w.exercise.clone(), w.weight_lb);
        }
    }
}

#[derive(Clone, Copy, PartialEq)]
enum SettingKind {
    PlateColors,
    WeightUnit,
    FoodUnit,
    BodyFigure,
    Barbell,
}

fn setting_kind(setting: &UserSetting) -> Option<SettingKind> {
    match setting.setting {
        Some(user_setting::Setting::PlateColors(_)) => Some(SettingKind::PlateColors),
        Some(user_setting::Setting::WeightUnit(_)) => Some(SettingKind::WeightUnit),
        Some(user_setting::Setting::FoodUnit(_)) => Some(SettingKind::FoodUnit),
        Some(user_setting::Setting::BodyFigure(_)) => Some(SettingKind::BodyFigure),
        Some(user_setting::Setting::Barbell(_)) => Some(SettingKind::Barbell),
        None => None,
    }
}

/// [program] with [edit] made to its workouts, unchecked: the fold checks
/// what it leaves, and a new edit is checked first by what decides it.
pub(crate) fn edited_program(program: &Program, edit: &WorkoutsEdit) -> Result<Program, CoreError> {
    let mut workouts = program.workouts.clone();
    match edit {
        WorkoutsEdit::Save { workout } => match workouts.iter_mut().find(|w| w.id == workout.id) {
            Some(existing) => existing.clone_from(workout),
            None => workouts.push((**workout).clone()),
        },
        WorkoutsEdit::Delete { workout_id } => workouts.retain(|w| &w.id != workout_id),
        WorkoutsEdit::Reorder {
            workout_ids,
            rotation_count,
        } => {
            if rotation_count.is_some_and(|n| n < 0) {
                return Err(invalid("rotation_count is negative"));
            }
            let rank = |id: &str| {
                workout_ids
                    .iter()
                    .position(|w| w == id)
                    .unwrap_or(usize::MAX)
            };
            workouts.sort_by_key(|w| rank(&w.id));
            // The split is by place in the list given, a workout named
            // there but gone since counted: what the edit meant.
            if let Some(n) = rotation_count {
                for w in workouts.iter_mut() {
                    if let Some(at) = workout_ids.iter().position(|id| *id == w.id) {
                        w.rotation = (at as i32) < *n;
                    }
                }
            }
        }
        WorkoutsEdit::Add { workouts: added } => {
            for workout in added {
                if !workouts.iter().any(|w| w.id == workout.id) {
                    workouts.push(workout.clone());
                }
            }
        }
    }
    Ok(program.with_workouts(workouts))
}
