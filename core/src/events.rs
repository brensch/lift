//! What happened to an account: the facts the core decided when it recorded
//! them, in the order the server gave them. This is what is stored, on the
//! phone and the server, and what sync carries — never the requests that led
//! to it, which are free to change with the app.
//!
//! An event is JSON: `{"seq":12,"id":"…","at_ms":1793680431250,"SetCompleted":{…}}`.
//! A field at its default is left out (and read back as it). Every time is
//! unix ms. A change to a fact's shape or meaning is a step in
//! `crate::rewrite`, which every stored account goes through once, and a
//! `MIN_APP_VERSION` bump; `tests/stored_events.rs` holds the events as
//! they are stored now.
//!
//! A kind of fact this version doesn't know (one a newer app recorded) is
//! kept as it came, `Fact::Unknown`, and folds as nothing: an older phone
//! carries on syncing, and folds it once it is updated.

use crate::pb::{
    ExerciseDecision, ExerciseWeight, ImportedWorkout, UserSetting, WorkoutHeartRatePoint,
    WorkoutMutation,
};
use crate::program::{ExerciseDef, ProgramRef, Rules, WorkoutDef};
use serde::de::Error as _;
use serde::{Deserialize, Deserializer, Serialize, Serializer};
use serde_json::{Map, Value};

#[derive(Clone, Debug, PartialEq)]
pub struct Event {
    /// Its place in the account's history, given by the server; 0 while it
    /// is still only on the device that recorded it.
    pub seq: i64,
    /// Unique. Ids of what the event creates derive from it.
    pub id: String,
    /// Unix ms, on the recording device's clock.
    pub at_ms: i64,
    pub fact: Fact,
}

impl Serialize for Event {
    fn serialize<S: Serializer>(&self, serializer: S) -> Result<S::Ok, S::Error> {
        // Written straight from the fact (through a value, an f32 would
        // widen); an unknown one as it came.
        #[derive(Serialize)]
        struct Written<'a, F: Serialize> {
            seq: i64,
            id: &'a str,
            at_ms: i64,
            #[serde(flatten)]
            fact: F,
        }
        match &self.fact {
            Fact::Unknown(unknown) => {
                let mut fact = Map::new();
                fact.insert(unknown.name.clone(), unknown.body.clone());
                Written {
                    seq: self.seq,
                    id: &self.id,
                    at_ms: self.at_ms,
                    fact,
                }
                .serialize(serializer)
            }
            fact => Written {
                seq: self.seq,
                id: &self.id,
                at_ms: self.at_ms,
                fact,
            }
            .serialize(serializer),
        }
    }
}

impl<'de> Deserialize<'de> for Event {
    fn deserialize<D: Deserializer<'de>>(deserializer: D) -> Result<Self, D::Error> {
        #[derive(Deserialize)]
        struct Raw {
            seq: i64,
            id: String,
            at_ms: i64,
            #[serde(flatten)]
            fact: Map<String, Value>,
        }
        let raw = Raw::deserialize(deserializer)?;
        let mut entries = raw.fact.into_iter();
        let (Some((name, body)), None) = (entries.next(), entries.next()) else {
            return Err(D::Error::custom("an event holds one fact"));
        };
        let fact = if Fact::KINDS.contains(&name.as_str()) {
            let mut one = Map::new();
            one.insert(name, body);
            serde_json::from_value(Value::Object(one)).map_err(D::Error::custom)?
        } else {
            Fact::Unknown(UnknownFact { name, body })
        };
        Ok(Event {
            seq: raw.seq,
            id: raw.id,
            at_ms: raw.at_ms,
            fact,
        })
    }
}

impl Event {
    /// The workout the event is about: one it starts (the event's own id)
    /// or one its fact names.
    pub fn workout_id(&self) -> Option<&str> {
        match self.fact {
            Fact::WorkoutStarted(_) => Some(&self.id),
            _ => self.fact.workout_id(),
        }
    }

    /// Whether the event, stored, reads back. One holding a non-finite
    /// number (NaN, infinity, or a JSON number past f32's range, which
    /// reads as infinity) is written as `null` and never reads again, so
    /// every read of the account would fail: it must not be recorded or
    /// stored.
    pub fn reads_back(&self) -> bool {
        serde_json::to_string(self).is_ok_and(|json| serde_json::from_str::<Event>(&json).is_ok())
    }

    /// Whether the plans and programs it holds are ones an app could have
    /// made (a program with no error in it), and for plans by a wide
    /// margin (a workout has each lift once; an override asks for at most 20
    /// sets; no history leads past a few thousand pounds). Folding costs grow
    /// with what a plan holds, and a pushed event is folded on the server and
    /// on every partner's phone, so the server takes no more than this.
    pub fn plans_are_sane(&self) -> bool {
        fact_is_sane(&self.fact)
    }
}

/// [`Event::plans_are_sane`] for one fact, and for each an accepted
/// change carries.
fn fact_is_sane(fact: &Fact) -> bool {
    let sane = |decisions: &[ExerciseDecision]| {
        decisions.len() <= 100
            && decisions
                .iter()
                .all(|d| d.sets <= 100 && d.weight.abs() <= 100_000.0)
    };
    match fact {
        Fact::WorkoutStarted(started) => sane(&started.decisions),
        Fact::ExercisesAdded(added) => sane(&added.decisions),
        // Each set asked for past those there is made one at a time.
        Fact::ExerciseAdjusted(adjusted) => adjusted.sets <= 100,
        Fact::SetsPlanned(planned) => planned.sets.len() <= 1000,
        Fact::ExercisesGrouped(grouped) => grouped.exercises.len() <= 100,
        Fact::ExercisesUngrouped(ungrouped) => ungrouped.exercises.len() <= 100,
        // A program is folded on every device: it must be one the core
        // would set.
        Fact::ProgramSet(set) => crate::program::check(&set.program).iter().all(|p| !p.error),
        Fact::ChangeProposed(proposed) => proposed.is_sane(),
        Fact::ChangeAnswered(answered) => {
            answered.facts.len() <= MAX_ANSWER_FACTS
                && answered
                    .facts
                    .iter()
                    .all(|f| ChangeAnswered::carries(f) && fact_is_sane(f))
        }
        Fact::ProgramEdited(edited) => match &edited.edit {
            WorkoutsEdit::Add { workouts } => workouts.len() <= 100,
            WorkoutsEdit::Reorder { workout_ids, .. } => workout_ids.len() <= 1000,
            _ => true,
        },
        _ => true,
    }
}

/// A fact of a kind this version doesn't know, as it came.
#[derive(Clone, Debug, PartialEq)]
pub struct UnknownFact {
    pub name: String,
    pub body: Value,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub enum Fact {
    WorkoutStarted(WorkoutStarted),
    SetStarted(SetStarted),
    SetCompleted(SetCompleted),
    SetEdited(SetEdited),
    SetUndone(SetUndone),
    RungAnswered(RungAnswered),
    EffortAnswered(EffortAnswered),
    WarmupsSkipped(WarmupsSkipped),
    ExercisesAdded(ExercisesAdded),
    ExerciseAdjusted(ExerciseAdjusted),
    ExerciseRemoved(ExerciseRemoved),
    ExercisesReordered(ExercisesReordered),
    SessionSet(SessionSet),
    WorkoutEnded(WorkoutEnded),
    HeartRateRecorded(HeartRateRecorded),
    ProgramSet(ProgramSet),
    ProgramEdited(ProgramEdited),
    ProgramSuggested(ProgramSuggested),
    SuggestionAnswered(SuggestionAnswered),
    Onboarded(Onboarded),
    SettingUpdated(SettingUpdated),
    HistoryImported(HistoryImported),
    OverrideSet(OverrideSet),
    WorkoutDiscarded(WorkoutDiscarded),
    WorkoutEndMoved(WorkoutEndMoved),
    WorkoutNoted(WorkoutNoted),
    BodyWeightMeasured(BodyWeightMeasured),
    BodyMeasureAdded(BodyMeasureAdded),
    BodyMeasureEdited(BodyMeasureEdited),
    BodyMeasureRemoved(BodyMeasureRemoved),
    BodyMeasured(BodyMeasured),
    SetsPlanned(SetsPlanned),
    ExercisesGrouped(ExercisesGrouped),
    ExercisesUngrouped(ExercisesUngrouped),
    PhaseStarted(PhaseStarted),
    ChangeProposed(ChangeProposed),
    ChangeAnswered(ChangeAnswered),
    /// Of a kind this version doesn't know: kept, folded as nothing.
    #[serde(skip)]
    Unknown(UnknownFact),
}

impl Fact {
    /// Every kind this version knows, by name.
    pub const KINDS: &'static [&'static str] = &[
        "WorkoutStarted",
        "SetStarted",
        "SetCompleted",
        "SetEdited",
        "SetUndone",
        "RungAnswered",
        "EffortAnswered",
        "WarmupsSkipped",
        "ExercisesAdded",
        "ExerciseAdjusted",
        "ExerciseRemoved",
        "ExercisesReordered",
        "SessionSet",
        "WorkoutEnded",
        "HeartRateRecorded",
        "ProgramSet",
        "ProgramEdited",
        "ProgramSuggested",
        "SuggestionAnswered",
        "Onboarded",
        "SettingUpdated",
        "HistoryImported",
        "OverrideSet",
        "WorkoutDiscarded",
        "WorkoutEndMoved",
        "WorkoutNoted",
        "BodyWeightMeasured",
        "BodyMeasureAdded",
        "BodyMeasureEdited",
        "BodyMeasureRemoved",
        "BodyMeasured",
        "SetsPlanned",
        "ExercisesGrouped",
        "ExercisesUngrouped",
        "PhaseStarted",
        "ChangeProposed",
        "ChangeAnswered",
    ];

    /// The fact's name: its key in the event's JSON.
    pub fn name(&self) -> &str {
        match self {
            Fact::WorkoutStarted(_) => "WorkoutStarted",
            Fact::SetStarted(_) => "SetStarted",
            Fact::SetCompleted(_) => "SetCompleted",
            Fact::SetEdited(_) => "SetEdited",
            Fact::SetUndone(_) => "SetUndone",
            Fact::RungAnswered(_) => "RungAnswered",
            Fact::EffortAnswered(_) => "EffortAnswered",
            Fact::WarmupsSkipped(_) => "WarmupsSkipped",
            Fact::ExercisesAdded(_) => "ExercisesAdded",
            Fact::ExerciseAdjusted(_) => "ExerciseAdjusted",
            Fact::ExerciseRemoved(_) => "ExerciseRemoved",
            Fact::ExercisesReordered(_) => "ExercisesReordered",
            Fact::SessionSet(_) => "SessionSet",
            Fact::WorkoutEnded(_) => "WorkoutEnded",
            Fact::HeartRateRecorded(_) => "HeartRateRecorded",
            Fact::ProgramSet(_) => "ProgramSet",
            Fact::ProgramEdited(_) => "ProgramEdited",
            Fact::ProgramSuggested(_) => "ProgramSuggested",
            Fact::SuggestionAnswered(_) => "SuggestionAnswered",
            Fact::Onboarded(_) => "Onboarded",
            Fact::SettingUpdated(_) => "SettingUpdated",
            Fact::HistoryImported(_) => "HistoryImported",
            Fact::OverrideSet(_) => "OverrideSet",
            Fact::WorkoutDiscarded(_) => "WorkoutDiscarded",
            Fact::WorkoutEndMoved(_) => "WorkoutEndMoved",
            Fact::WorkoutNoted(_) => "WorkoutNoted",
            Fact::BodyWeightMeasured(_) => "BodyWeightMeasured",
            Fact::BodyMeasureAdded(_) => "BodyMeasureAdded",
            Fact::BodyMeasureEdited(_) => "BodyMeasureEdited",
            Fact::BodyMeasureRemoved(_) => "BodyMeasureRemoved",
            Fact::BodyMeasured(_) => "BodyMeasured",
            Fact::SetsPlanned(_) => "SetsPlanned",
            Fact::ExercisesGrouped(_) => "ExercisesGrouped",
            Fact::ExercisesUngrouped(_) => "ExercisesUngrouped",
            Fact::PhaseStarted(_) => "PhaseStarted",
            Fact::ChangeProposed(_) => "ChangeProposed",
            Fact::ChangeAnswered(_) => "ChangeAnswered",
            Fact::Unknown(unknown) => &unknown.name,
        }
    }

    /// The workout a fact about one names.
    pub fn workout_id(&self) -> Option<&str> {
        Some(match self {
            Fact::SetStarted(f) => &f.workout_id,
            Fact::SetCompleted(f) => &f.workout_id,
            Fact::SetEdited(f) => &f.workout_id,
            Fact::SetUndone(f) => &f.workout_id,
            Fact::RungAnswered(f) => &f.workout_id,
            Fact::EffortAnswered(f) => &f.workout_id,
            Fact::WarmupsSkipped(f) => &f.workout_id,
            Fact::ExercisesAdded(f) => &f.workout_id,
            Fact::ExerciseAdjusted(f) => &f.workout_id,
            Fact::ExerciseRemoved(f) => &f.workout_id,
            Fact::ExercisesReordered(f) => &f.workout_id,
            Fact::SessionSet(f) => &f.workout_id,
            Fact::WorkoutEnded(f) => &f.workout_id,
            Fact::HeartRateRecorded(f) => &f.workout_id,
            Fact::WorkoutDiscarded(f) => &f.workout_id,
            Fact::WorkoutEndMoved(f) => &f.workout_id,
            Fact::WorkoutNoted(f) => &f.workout_id,
            Fact::SetsPlanned(f) => &f.workout_id,
            Fact::ExercisesGrouped(f) => &f.workout_id,
            Fact::ExercisesUngrouped(f) => &f.workout_id,
            _ => return None,
        })
    }
}

// Exercises are the program's keys (`squat`), units `crate::pb::WeightUnit`
// values as numbers, times unix ms. A field at its default is not written.

/// A workout began, its id the event's: each lift's decision, in order,
/// planned when it started. Everything it needs to fold is in its own
/// events — its name and unit too — so a session partner's phone folds it
/// from those alone.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct WorkoutStarted {
    /// The template's name then, or "Workout" without one.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub name: String,
    /// The unit it was planned in (`crate::pb::WeightUnit`).
    #[serde(skip_serializing_if = "crate::is_default")]
    pub unit: i32,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub started_at_ms: i64,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub template_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub decisions: Vec<ExerciseDecision>,
    /// The workout's motivational quote, as picked at the start.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub motivation: String,
    /// What laying its sets out reads, as that program had it; None for the
    /// built-in rules.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub rules: Option<Box<Rules>>,
}

/// A set was begun: the lift is under way.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct SetStarted {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub proposed_set_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub started_at_ms: i64,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct SetCompleted {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub proposed_set_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub actual_reps: i32,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub actual_weight: f32,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub completed_at_ms: i64,
}

/// A done set's reps or weight corrected.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct SetEdited {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub completed_set_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub actual_reps: i32,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub actual_weight: f32,
}

/// A done set taken back.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct SetUndone {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub completed_set_id: String,
}

/// The ramp's question after a full rung: how many more reps were left
/// (`crate::pb::RepsLeft`), or a jump in pounds to take instead.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct RungAnswered {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub proposed_set_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub reps_left: i32,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub jump_lb: f32,
}

/// The answer to a set's effort target: reps left in the tank
/// (`crate::pb::RepsLeft`), recorded on the done set.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct EffortAnswered {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub proposed_set_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub reps_left: i32,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct WarmupsSkipped {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub exercise: String,
    /// The one warmup skipped; empty for every undone warmup of the exercise.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub proposed_set_id: String,
}

/// Lifts added to a workout under way, each planned when added, in order.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct ExercisesAdded {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub decisions: Vec<ExerciseDecision>,
    /// The added lifts as the program defined them, for laying them out.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub definitions: Vec<ExerciseDef>,
}

/// A lift's weight (pounds) and reps changed by hand mid-workout.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct ExerciseAdjusted {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub exercise: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub working_weight: f32,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub target_reps: i32,
    /// How many working sets the exercise has from here on; 0 leaves them.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub sets: i32,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct ExerciseRemoved {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub exercise: String,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct ExercisesReordered {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub exercises: Vec<String>,
}

/// Undone sets of a workout under way changed one by one: what a change
/// leaves out stays. A rest given for a done set is the rest after it.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct SetsPlanned {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub sets: Vec<SetPlanned>,
}

/// One set's changes, by the proposed set's id.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct SetPlanned {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub proposed_set_id: String,
    /// Pounds.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub target_weight: Option<f32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub target_reps: Option<i32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub rest_seconds: Option<i32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub amrap: Option<bool>,
    /// A negative one clears the effort target.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub target_rir: Option<i32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub tempo: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub skipped: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub cancelled: Option<bool>,
}

/// Lifts of a workout under way made one group (superset, circuit): their
/// undone sets alternate. `rest_seconds` ends the last lift's round (0:
/// its own rest); the others' end on the program's transition rest.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct ExercisesGrouped {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub exercises: Vec<String>,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub rest_seconds: i32,
}

/// Lifts of a workout under way taken out of their groups.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct ExercisesUngrouped {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub exercises: Vec<String>,
}

/// The multiplayer session a workout was trained in.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct SessionSet {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub session_id: String,
}

/// A note written during a workout, or one changed: `note_id` is the
/// event's own for a new note, another's to replace its text (empty text
/// removes it). A new one was written at the event's time; `set_id` is the
/// proposed set it is about ("" for the whole workout). `draft`: written
/// but not submitted, kept to go back to; a change without it submits it.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct WorkoutNoted {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub note_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub text: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub set_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub draft: bool,
}

/// A body weight: one the person entered, at the tap's time, or one read
/// from Health, at when Health measured it. The account keeps every one;
/// the latest measured is the person's weight. Not a workout's, so it
/// stays off what session partners get.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct BodyWeightMeasured {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub weight_kg: f32,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub measured_at_ms: i64,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub from_health: bool,
}

/// Something the person starts measuring of their body besides their
/// weight (a waist, an arm, body fat): named by them, in a unit they say
/// (cm, in, %; or none). Its id is the event's. Like a body weight it is
/// the person's own, never a session partner's.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct BodyMeasureAdded {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub name: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub unit: String,
}

/// A body measure's name and unit, changed; its readings stay as they were.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct BodyMeasureEdited {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub measure_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub name: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub unit: String,
}

/// A body measure no longer kept: it goes from the account, readings and
/// all.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct BodyMeasureRemoved {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub measure_id: String,
}

/// What was measured at one time (the tap's): a value for each of some of
/// the body measures, in its unit.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct BodyMeasured {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub measured_at_ms: i64,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub values: Vec<BodyMeasuredValue>,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct BodyMeasuredValue {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub measure_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub value: f32,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct WorkoutEnded {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub ended_at_ms: i64,
    /// How it went, 0 to 4, as said when it was saved; none when not said.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub rating: Option<i32>,
}

/// A finished workout's heart rate, whole: every reading, in time order,
/// replacing any recorded before. Compact, as it is most of what an account
/// holds: the first reading's time, then the gap to each one after it (ms)
/// and every reading's bpm, packed.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct HeartRateRecorded {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub start_ms: i64,
    /// The gaps and each bpm's change from the one before as varints
    /// (zigzag for the changes), zstd compressed, base64: about a byte a
    /// reading. A workout's heart rate is most of what a phone sends, and
    /// the server stores this as it comes.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub packed: String,
}

fn varint(out: &mut Vec<u8>, mut value: u64) {
    while value >= 0x80 {
        out.push((value as u8) | 0x80);
        value >>= 7;
    }
    out.push(value as u8);
}

fn read_varint(bytes: &[u8], at: &mut usize) -> Option<u64> {
    let mut value = 0u64;
    for shift in (0..64).step_by(7) {
        let byte = *bytes.get(*at)?;
        *at += 1;
        value |= u64::from(byte & 0x7f) << shift;
        if byte & 0x80 == 0 {
            return Some(value);
        }
    }
    None
}

/// The most readings a packed series may unpack to: a reading a second for
/// over a day, as a push allows.
const MAX_PACKED_READINGS: usize = 100_000;

impl HeartRateRecorded {
    /// The readings as recorded: sorted, one per time, bpm rounded, packed.
    pub fn new(workout_id: &str, samples: &[WorkoutHeartRatePoint]) -> Self {
        let mut samples = samples.to_vec();
        samples.sort_by_key(|s| s.sampled_at_ms);
        samples.dedup_by_key(|s| s.sampled_at_ms);
        let start_ms = samples.first().map_or(0, |s| s.sampled_at_ms);
        let gaps: Vec<u32> = samples
            .windows(2)
            .map(|w| u32::try_from(w[1].sampled_at_ms - w[0].sampled_at_ms).unwrap_or(u32::MAX))
            .collect();
        let bpm: Vec<u16> = samples
            .iter()
            .map(|s| s.bpm.round().clamp(0.0, f32::from(u16::MAX)) as u16)
            .collect();
        Self {
            workout_id: workout_id.to_string(),
            start_ms,
            packed: pack_readings(&gaps, &bpm),
        }
    }

    /// The gaps and bpm, unpacked; None if they don't make a series.
    pub fn readings(&self) -> Option<(Vec<u32>, Vec<u16>)> {
        if self.packed.is_empty() {
            return Some((Vec::new(), Vec::new()));
        }
        unpack_readings(&self.packed)
    }

    pub fn len(&self) -> usize {
        self.readings().map_or(0, |(_, bpm)| bpm.len())
    }

    pub fn is_empty(&self) -> bool {
        self.len() == 0
    }

    /// The readings, at their times; None if they don't read.
    pub fn samples(&self) -> Option<Vec<WorkoutHeartRatePoint>> {
        let (gaps_ms, bpm) = self.readings()?;
        if gaps_ms.len() + 1 != bpm.len() && !bpm.is_empty() {
            return None;
        }
        let mut at = self.start_ms;
        let gaps = std::iter::once(0).chain(gaps_ms.iter().copied());
        Some(
            gaps.zip(&bpm)
                .map(|(gap, &bpm)| {
                    at = at.saturating_add(i64::from(gap));
                    WorkoutHeartRatePoint {
                        sampled_at_ms: at,
                        bpm: f32::from(bpm),
                    }
                })
                .collect(),
        )
    }
}

/// A series packed: its length, the gaps, then each bpm's change (zigzag),
/// all varints; zstd; base64.
fn pack_readings(gaps: &[u32], bpm: &[u16]) -> String {
    use base64::Engine;
    let mut raw = Vec::with_capacity(bpm.len() * 2 + 8);
    varint(&mut raw, bpm.len() as u64);
    for gap in gaps {
        varint(&mut raw, u64::from(*gap));
    }
    let mut last = 0i32;
    for b in bpm {
        let change = i32::from(*b) - last;
        last = i32::from(*b);
        varint(&mut raw, ((change << 1) ^ (change >> 31)) as u32 as u64);
    }
    let compressed = zstd::encode_all(raw.as_slice(), 3).expect("compressing to memory");
    base64::engine::general_purpose::STANDARD.encode(compressed)
}

fn unpack_readings(packed: &str) -> Option<(Vec<u32>, Vec<u16>)> {
    use base64::Engine;
    use std::io::Read;
    let compressed = base64::engine::general_purpose::STANDARD
        .decode(packed)
        .ok()?;
    let mut raw = Vec::new();
    zstd::Decoder::new(compressed.as_slice())
        .ok()?
        .take((MAX_PACKED_READINGS * 12) as u64)
        .read_to_end(&mut raw)
        .ok()?;
    let mut at = 0;
    let count = usize::try_from(read_varint(&raw, &mut at)?).ok()?;
    if count > MAX_PACKED_READINGS {
        return None;
    }
    let mut gaps = Vec::with_capacity(count.saturating_sub(1));
    for _ in 1..count.max(1) {
        gaps.push(u32::try_from(read_varint(&raw, &mut at)?).ok()?);
    }
    let mut bpm = Vec::with_capacity(count);
    let mut last = 0i32;
    for _ in 0..count {
        let z = u32::try_from(read_varint(&raw, &mut at)?).ok()?;
        let change = ((z >> 1) as i32) ^ -((z & 1) as i32);
        last += change;
        bpm.push(u16::try_from(last).ok()?);
    }
    Some((gaps, bpm))
}

/// The account's program, whole, as validated when it was set: every
/// exercise, workout, progression and number the planner reads. The
/// latest one plans; workouts started under an earlier one keep it.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct ProgramSet {
    pub program: ProgramRef,
    /// Who set it: `app`, `builtin` or `mcp:<client>`.
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub author: String,
    /// Their one line on why.
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub note: String,
}

/// Changes someone the account lets in sent it (a friend, or their
/// assistant), waiting for the person: nothing of it happens until they
/// say yes (`ChangeAnswered`), and then all of it, through the same calls
/// the person's own writes make, or none. Recorded by the server in the
/// account it's for. Its id is the event's.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct ChangeProposed {
    /// What it does, in order, as decided when it was sent.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub ops: Vec<ChangeOp>,
    /// Their one line on why, to the person.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub note: String,
    /// What it's called where it's listed.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub title: String,
    /// Who: `person:<user id>`.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub from: String,
    /// What to call them, as they were then.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub from_name: String,
    /// The assistant that made it, as it calls itself (a claim, not
    /// checked); empty when the person made it themselves.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub via: String,
    /// The programme it was made against (the `ProgramSet` event's id;
    /// empty for the built-in one): when the account's has moved since,
    /// the app says so first.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub program_id: String,
}

/// The most ops one change holds.
pub const MAX_CHANGE_OPS: usize = 20;
/// The most workout changes one op holds.
pub const MAX_CHANGE_MUTATIONS: usize = 100;
/// The largest programme one op holds, as compact JSON: several times any
/// real one.
pub const MAX_CHANGE_PROGRAM_BYTES: usize = 200_000;

impl ChangeProposed {
    /// Within the caps, and every programme in it one the core would set.
    pub fn is_sane(&self) -> bool {
        (1..=MAX_CHANGE_OPS).contains(&self.ops.len())
            && self.ops.iter().all(|op| match op {
                ChangeOp::SetProgram { program, .. } => {
                    serde_json::to_vec(program).is_ok_and(|b| b.len() <= MAX_CHANGE_PROGRAM_BYTES)
                        && crate::program::check(program).iter().all(|p| !p.error)
                }
                ChangeOp::Workout { mutations, .. } => {
                    (1..=MAX_CHANGE_MUTATIONS).contains(&mutations.len())
                }
                _ => true,
            })
    }
}

/// One thing a sent change does: a call the person could have made
/// themselves, decided when it was sent (a library plan already its
/// programme, every time filled in).
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub enum ChangeOp {
    /// The whole programme, set by the sender with their note.
    SetProgram {
        program: ProgramRef,
        #[serde(default, skip_serializing_if = "crate::is_default")]
        note: String,
    },
    /// A lift's weight and reps by hand (as `OverrideSet`).
    SetByHand(OverrideSet),
    BodyWeight {
        #[serde(default, skip_serializing_if = "crate::is_default")]
        weight_kg: f32,
        #[serde(default, skip_serializing_if = "crate::is_default")]
        measured_at_ms: i64,
    },
    /// As `StartPhaseRequest`: a phase from now, or a deload now.
    StartPhase {
        #[serde(default, skip_serializing_if = "crate::is_default")]
        phase_id: String,
        #[serde(default, skip_serializing_if = "crate::is_default")]
        deload: bool,
        #[serde(default, skip_serializing_if = "crate::is_default")]
        utc_offset_seconds: Option<i32>,
    },
    Discard {
        #[serde(default, skip_serializing_if = "crate::is_default")]
        workout_id: String,
    },
    /// Changes to one workout (the one under way, or a finished one's
    /// done sets corrected), each of a kind another person may make.
    Workout {
        #[serde(default, skip_serializing_if = "crate::is_default")]
        workout_id: String,
        #[serde(default, skip_serializing_if = "crate::is_default")]
        mutations: Vec<WorkoutMutation>,
    },
}

/// The answer to a sent change: accepted (what it does recorded just
/// before this), declined, or withdrawn (the sender's access taken away,
/// or a newer programme from them replacing it).
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct ChangeAnswered {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub change_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub accepted: bool,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub withdrawn: bool,
    /// Accepted: what it does to the account, as decided when it was
    /// accepted, folded with the answer or not at all. A change withdrawn
    /// or answered on another device before this reached the account
    /// folds as nothing, what it does included. Its changes to a workout
    /// under way are not here: they are that workout's own events, after
    /// this one.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub facts: Vec<Fact>,
}

/// The most facts an accepted change carries.
pub const MAX_ANSWER_FACTS: usize = 64;

impl ChangeAnswered {
    /// Whether `fact` is one an accepted change carries: what changes the
    /// account outside a workout under way.
    pub fn carries(fact: &Fact) -> bool {
        matches!(
            fact,
            Fact::ProgramSet(_)
                | Fact::OverrideSet(_)
                | Fact::BodyWeightMeasured(_)
                | Fact::PhaseStarted(_)
                | Fact::WorkoutDiscarded(_)
        )
    }
}

/// A change to the program someone else suggested (a person the account
/// lets suggest, or an assistant on "ask me first"): the MCP's edits
/// (`program::edit`), applied to whatever program is current when it is
/// accepted, so a suggestion made last week lands on today's program.
/// Recorded by the server in the account it's for; nothing changes until
/// the person answers. Its id is the event's.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct ProgramSuggested {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub edits: Vec<serde_json::Value>,
    /// Their one line on why, to the person.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub note: String,
    /// `workout` (it adds or changes one workout) or `program`.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub kind: String,
    /// What it's called where it's listed: the workout's name, or the
    /// program's.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub title: String,
    /// Who: `person:<user id>` or `mcp:<client>`.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub from: String,
    /// What to call them, as they were then.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub from_name: String,
}

/// The person's answer to a suggestion. Accepting it also records the
/// program it makes (a `ProgramSet` by the suggester), just before this.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct SuggestionAnswered {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub suggestion_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub accepted: bool,
}

/// One change to the program's workouts, made in the app (the template
/// editor, the rotation, the library). It applies to whatever program is
/// current when it folds, so an edit made offline lands on a program set
/// meanwhile instead of undoing it. One that would leave the program
/// invalid (a workout of lifts it no longer has) folds as nothing.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct ProgramEdited {
    pub edit: WorkoutsEdit,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(tag = "op", rename_all = "snake_case")]
pub enum WorkoutsEdit {
    /// The workout as given: in its place when the program has its id,
    /// at the end when not.
    Save {
        workout: WorkoutDef,
    },
    Delete {
        workout_id: String,
    },
    /// The workouts in this order (any not named after, as they were);
    /// with `rotation_count`, those named in the first that many places are
    /// the rotation and the others named are reserves.
    Reorder {
        workout_ids: Vec<String>,
        rotation_count: Option<i32>,
    },
    /// Copies (of library entries) at the end; one whose id the program
    /// has already is skipped.
    Add {
        workouts: Vec<WorkoutDef>,
    },
}

/// Sign-up's choices: the unit, a starting weight per lift, and the
/// workouts picked (library copies, the rotation), which join the program
/// when it has none yet.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct Onboarded {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub unit: i32,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub starting_weights: Vec<ExerciseWeight>,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workouts: Vec<WorkoutDef>,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct SettingUpdated {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub setting: UserSetting,
}

/// Finished workouts brought in from elsewhere, whole.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct HistoryImported {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workouts: Vec<ImportedWorkout>,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub starting_weights: Vec<ExerciseWeight>,
}

/// A workout thrown away, under way or finished: it is gone from the
/// account, as if it never happened. Its events stay in the history.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct WorkoutDiscarded {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    /// Who threw it away when it wasn't the person: `person:<name>` for a
    /// change someone sent them that they accepted. Empty: the person.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub author: String,
}

/// A finished workout's end moved: a correction, for one left running long
/// after its training. Its heart rate after the new end goes with it.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct WorkoutEndMoved {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub ended_at_ms: i64,
}

/// The programme's phases run from here (the event's time): `phase_id`
/// first, then the rest in order, round and round. A week counts when a
/// workout is started in it (a calendar week, Monday first, at
/// `utc_offset_seconds` east of UTC: the phone's when it was written, so
/// every reader counts the same weeks). With `resume`, a detour ("deload
/// now"): when it is over, back to that phase with its weeks done.
/// `phase_id` "" with `resume` is the programme's own deload (`deload`),
/// for a programme with no phase that deloads.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct PhaseStarted {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub phase_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub utc_offset_seconds: i32,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub resume: Option<PhaseResume>,
}

/// Where a detour returns to.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct PhaseResume {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub phase_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub weeks_done: i32,
}

/// The user's own weight (pounds) and reps for a lift, and maybe its sets,
/// replacing any before; reps of 0 removes it.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct OverrideSet {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub exercise: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub weight: f32,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub reps: i32,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub sets: Option<i32>,
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn an_adjust_asking_for_more_sets_than_any_app_does_is_not_sane() {
        let adjust = |sets| Event {
            seq: 0,
            id: "e".to_string(),
            at_ms: 0,
            fact: Fact::ExerciseAdjusted(ExerciseAdjusted {
                sets,
                ..Default::default()
            }),
        };
        assert!(adjust(20).plans_are_sane());
        assert!(!adjust(2_000_000_000).plans_are_sane());
    }

    #[test]
    fn a_fact_from_a_newer_app_is_kept_and_folds_as_nothing() {
        let json =
            r#"{"seq":3,"id":"e3","at_ms":5,"SomethingNew":{"workout_id":"w","more":[1,2]}}"#;
        let event: Event = serde_json::from_str(json).unwrap();
        assert!(matches!(&event.fact, Fact::Unknown(u) if u.name == "SomethingNew"));
        assert_eq!(
            serde_json::to_value(&event).unwrap(),
            serde_json::from_str::<Value>(json).unwrap(),
            "kept as it came"
        );
        let mut account = crate::account::Account::default();
        assert!(account.replay(&event).is_some());
        assert_eq!(account, crate::account::Account::default());
        assert!(!crate::session::shared_with_partners(&event.fact));
        // A batch holding one still unpacks.
        let packed = crate::sync::pack(std::slice::from_ref(&event));
        assert_eq!(crate::sync::unpack(&packed).unwrap(), vec![event]);
        // A known kind that doesn't read is still refused.
        assert!(
            serde_json::from_str::<Event>(r#"{"seq":0,"id":"e","at_ms":1,"SetCompleted":7}"#)
                .is_err()
        );
    }

    /// A new kind of setting is not a new kind of fact: a `SettingUpdated`
    /// holding a setting this version doesn't know doesn't read, and the
    /// batch it comes in doesn't unpack, so an app without it stops
    /// syncing there. (v26.51.1, before `FoodUnit`, refuses one so: "unknown
    /// variant `FoodUnit`, expected `PlateColors` or `WeightUnit`".) Such a
    /// setting is written only once the app that knows it is required
    /// (`FOOD_UNITS` on the server, for the food).
    #[test]
    fn a_setting_from_a_newer_app_does_not_read() {
        let newer = r#"{"seq":2,"id":"e2","at_ms":5,"SettingUpdated":{"setting":{"setting":{"SomethingNew":{"key":"x"}}}}}"#;
        let refused = serde_json::from_str::<Event>(newer).unwrap_err();
        assert!(refused.to_string().contains("unknown variant"), "{refused}");
        let known = r#"{"seq":1,"id":"e1","at_ms":4,"SettingUpdated":{"setting":{"setting":{"WeightUnit":{"unit":2}}}}}"#;
        let batch = zstd::encode_all(format!("[{known},{newer}]").as_bytes(), 3).unwrap();
        assert!(crate::sync::unpack(&batch).is_err());
        // The food reads here.
        let food = r#"{"seq":2,"id":"e2","at_ms":5,"SettingUpdated":{"setting":{"setting":{"FoodUnit":{"key":"pickle"}}}}}"#;
        let event: Event = serde_json::from_str(food).unwrap();
        assert_eq!(serde_json::to_string(&event).unwrap(), food);
    }

    #[test]
    fn heart_rate_keeps_every_reading_in_order() {
        let point = |sampled_at_ms, bpm| WorkoutHeartRatePoint { sampled_at_ms, bpm };
        let recorded = HeartRateRecorded::new(
            "w",
            &[
                point(3_000, 121.4),
                point(1_000, 98.0),
                point(3_000, 121.4),
                point(1_500, 175.6),
            ],
        );
        assert_eq!(recorded.start_ms, 1_000);
        assert_eq!(recorded.readings().unwrap().0, vec![500, 1_500]);
        assert_eq!(recorded.readings().unwrap().1, vec![98, 176, 121]);
        assert_eq!(
            recorded.samples().unwrap(),
            vec![point(1_000, 98.0), point(1_500, 176.0), point(3_000, 121.0)]
        );
        // Gaps and readings that don't match.
        let broken = HeartRateRecorded {
            packed: pack_readings(&[1], &[98, 176, 121]),
            ..recorded
        };
        assert_eq!(broken.samples(), None);
    }
}
