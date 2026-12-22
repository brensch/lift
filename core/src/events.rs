//! What happened to an account: the facts the core decided when it recorded
//! them, in the order the server gave them. This is what is stored, on the
//! phone and the server, and what sync carries — never the requests that led
//! to it, which are free to change with the app.
//!
//! An event is protobuf, `Event` in `proto/workout/v1/events.proto`
//! (`wire`): its seq, id and time, and its fact, one of the oneof's. Every
//! time is unix ms, an exercise the program's key for it (`squat`). A
//! program, or a part of one, is held as its JSON document. Most facts are
//! the messages themselves; those holding a program are their own types
//! here, moved to and from their message by `wire`. A field may be added or
//! renamed freely; dropping one or changing what it means is a step in
//! `crate::rewrite` and a `MIN_APP_VERSION` bump. `tests/stored_events.rs`
//! holds the events as they are stored now.
//!
//! Until 26.52.2 events were stored as JSON (`{"seq":12,"id":"…","at_ms":…,
//! "SetCompleted":{…}}`); `Event` still reads that (`crate::rewrite`), for
//! the rewrite of what was stored then and for exports from before.
//!
//! A kind of fact this version doesn't know (one a newer app recorded) is
//! kept as it came, its bytes unchanged (`Fact::Unknown`), and folds as
//! nothing: an older phone carries on syncing, and folds it once it is
//! updated. So does a kind no version writes any more: `ProgramSuggested`
//! and `SuggestionAnswered`, what `ChangeProposed` and `ChangeAnswered` were
//! first, kept as their JSON.

use crate::pb::{ExerciseDecision, ExerciseWeight, WorkoutHeartRatePoint, WorkoutMutation};
use crate::program::{ExerciseDef, ProgramRef, Rules, WorkoutDef};
use serde::de::Error as _;
use serde::{Deserialize, Deserializer, Serialize, Serializer};
use serde_json::{Map, Value};

mod change;
mod heart_rate;
mod program;
pub mod wire;
mod workout;

pub use crate::pb::{
    BodyMeasureAdded, BodyMeasureEdited, BodyMeasureRemoved, BodyMeasured, BodyMeasuredValue,
    BodyWeightMeasured, EffortAnswered, ExerciseAdjusted, ExerciseRemoved, ExercisesGrouped,
    ExercisesReordered, ExercisesUngrouped, HeartRateRecorded, HistoryImported, LiftAnswered,
    OverrideSet, PhaseResume, PhaseStarted, RungAnswered, SessionSet, SetCompleted, SetEdited,
    SetPlanned, SetStarted, SetUndone, SetsPlanned, SettingUpdated, WarmupsSkipped,
    WorkoutDiscarded, WorkoutEndMoved, WorkoutEnded, WorkoutNoted,
};
pub use change::{
    ChangeAnswered, ChangeOp, ChangeProposed, MAX_ANSWER_FACTS, MAX_CHANGE_MUTATIONS,
    MAX_CHANGE_OPS, MAX_CHANGE_PROGRAM_BYTES,
};
pub use program::{Onboarded, ProgramEdited, ProgramSet, WorkoutsEdit};
pub use workout::{ExercisesAdded, WorkoutStarted};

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

/// An event as JSON, as stored before 26.52.2: written only for tests that
/// hold events stored then, and to check its numbers are finite
/// ([Event::reads_back]). A retired fact is written as it was stored; one
/// of a kind this version doesn't know has no JSON.
impl Serialize for Event {
    fn serialize<S: Serializer>(&self, serializer: S) -> Result<S::Ok, S::Error> {
        // Written straight from the fact (through a value, an f32 would
        // widen).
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
                let Some((name, body)) = unknown.retired() else {
                    return Err(serde::ser::Error::custom(
                        "a fact of a kind this version doesn't know has no JSON",
                    ));
                };
                let mut fact = Map::new();
                fact.insert(name.to_string(), body);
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

/// An event as JSON, as stored before 26.52.2 (`crate::rewrite` moves its
/// shapes to today's first). A retired fact reads as the `Fact::Unknown`
/// it is now; any other kind this version doesn't know doesn't read.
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
        let fact = if let Some(retired) = UnknownFact::retired_from(&name, &body) {
            Fact::Unknown(retired)
        } else {
            let mut one = Map::new();
            one.insert(name, body);
            serde_json::from_value(Value::Object(one)).map_err(D::Error::custom)?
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

    /// Whether the event, stored, reads back as itself, and every number in
    /// it is finite. One holding a NaN, an infinity or a number past f32's
    /// range (read as infinity) would fold into every later read of the
    /// account and each partner's stream: it must not be recorded or
    /// stored. A fact of a kind this version doesn't know is taken as it
    /// came.
    pub fn reads_back(&self) -> bool {
        let finite = match &self.fact {
            Fact::Unknown(_) => true,
            // JSON has no non-finite numbers: such a one is written `null`,
            // which reads as no number.
            fact => serde_json::to_string(fact)
                .is_ok_and(|json| serde_json::from_str::<Fact>(&json).is_ok()),
        };
        finite && wire::decode(&wire::encode(self)).is_ok_and(|read| read == *self)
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

/// A fact of a kind this version doesn't know, as it came: every field of
/// its event past the seq, id and time, their bytes unchanged, written
/// again as they are (`wire`). Or a retired one, as stored.
#[derive(Clone, Debug, PartialEq)]
pub struct UnknownFact {
    pub fields: Vec<u8>,
}

/// The kinds no version writes any more, by their number in the event's
/// oneof: each held as its JSON, as it was stored.
const RETIRED: [(u32, &str); 2] = [(40, "ProgramSuggested"), (41, "SuggestionAnswered")];

impl UnknownFact {
    /// Its kind's number in the event's oneof (its last one, should it hold
    /// more than one field), if it reads.
    pub fn number(&self) -> Option<u32> {
        wire::fields(&self.fields)
            .filter_map(Result::ok)
            .filter(|(_, field)| matches!(field, wire::Field::Bytes(_)))
            .map(|(number, _)| number)
            .last()
    }

    /// A retired fact's name and JSON, as it was stored.
    pub fn retired(&self) -> Option<(&'static str, Value)> {
        let number = self.number()?;
        let (_, name) = RETIRED.iter().find(|(n, _)| *n == number)?;
        let body = wire::fields(&self.fields)
            .filter_map(Result::ok)
            .find_map(|(n, field)| match field {
                wire::Field::Bytes(body) if n == number => Some(body),
                _ => None,
            })?;
        let json = <crate::pb::ProgramSuggested as prost::Message>::decode(body).ok()?;
        Some((name, serde_json::from_str(&json.json).ok()?))
    }

    /// A retired fact as stored in JSON, as it is held now.
    fn retired_from(name: &str, body: &Value) -> Option<UnknownFact> {
        let (number, _) = RETIRED.iter().find(|(_, n)| *n == name)?;
        let json = crate::pb::ProgramSuggested {
            json: body.to_string(),
        };
        let mut fields = Vec::new();
        wire::put_bytes(*number, &prost::Message::encode_to_vec(&json), &mut fields);
        Some(UnknownFact { fields })
    }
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
    LiftAnswered(LiftAnswered),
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
    /// The fact's name: its message in `events.proto`.
    pub fn name(&self) -> &'static str {
        match self {
            Fact::WorkoutStarted(_) => "WorkoutStarted",
            Fact::SetStarted(_) => "SetStarted",
            Fact::SetCompleted(_) => "SetCompleted",
            Fact::SetEdited(_) => "SetEdited",
            Fact::SetUndone(_) => "SetUndone",
            Fact::RungAnswered(_) => "RungAnswered",
            Fact::EffortAnswered(_) => "EffortAnswered",
            Fact::LiftAnswered(_) => "LiftAnswered",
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
            Fact::Unknown(unknown) => unknown
                .number()
                .and_then(|n| RETIRED.iter().find(|(number, _)| *number == n))
                .map_or("Unknown", |(_, name)| name),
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
            Fact::LiftAnswered(f) => &f.workout_id,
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
    /// setting is written only once the app that knows it is required.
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
}
