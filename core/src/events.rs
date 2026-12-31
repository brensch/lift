//! What happened to an account: the facts the core decided when it recorded
//! them, in the order the server gave them. This is what is stored, on the
//! phone and the server, and what sync carries — never the requests that led
//! to it, which are free to change with the app.
//!
//! An event is protobuf, `Event` in `proto/workout/v1/events.proto`
//! (`wire`): its seq, id and time, and its `Fact`, one of a oneof. Every
//! time is unix ms, an exercise the program's key for it (`squat`). A
//! program, or a part of one, is held as its JSON document. Most facts are
//! their messages themselves; the few holding a program are types of their
//! own here, moved to and from their messages by [`wire::AsMessage`]. A
//! field may be added or renamed freely; dropping one or changing what it
//! means is a step in `crate::rewrite` and a `MIN_APP_VERSION` bump.
//! `tests/stored_events.rs` holds the events as they are stored now.
//!
//! Until 26.52.3 events were stored as JSON; only `crate::legacy` reads
//! that.
//!
//! A kind of fact this version doesn't know (one a newer app recorded)
//! reads as `Fact::Unknown`, holding nothing, and folds as nothing: an
//! older phone carries on syncing, and keeps the event as the server sent
//! it, so it reads as what it is once the app is updated. The server, the
//! newest reader, refuses one. A kind no version writes any more is
//! `Fact::Retired`, kept so no seq moves, folded as nothing.

use crate::pb;
use crate::pb::ExerciseDecision;
use crate::program::fields::exercise_is_newer;

mod change;
mod heart_rate;
mod program;
pub mod wire;
mod workout;

pub use crate::pb::{
    BodyMeasureAdded, BodyMeasureEdited, BodyMeasureRemoved, BodyMeasured, BodyMeasuredValue,
    BodyWeightMeasured, ChangeReverted, EffortAnswered, ExerciseAdjusted, ExerciseEdited,
    ExerciseRemoved, ExercisesGrouped, ExercisesReordered, ExercisesUngrouped, HeartRateRecorded,
    HistoryImported, LiftAnswered, MuscleGroupEdited, MuscleGroupRemoved, MuscleGroupsOrdered,
    OverrideSet, OwnExerciseRemoved, PhaseResume, PhaseStarted, Retired, RungAnswered, SessionSet,
    SetCompleted, SetEdited, SetPlanned, SetStarted, SetUndone, SetsPlanned, SettingUpdated,
    WarmupsSkipped, WorkoutDiscarded, WorkoutEndMoved, WorkoutEnded, WorkoutNoted,
};
pub use change::{
    ChangeAnswered, ChangeOp, ChangeProposed, MAX_ANSWER_FACTS, MAX_CHANGE_MUTATIONS,
    MAX_CHANGE_OPS, MAX_CHANGE_PROGRAM_BYTES, MAX_SAID,
};
pub use program::{Onboarded, ProgramEdited, ProgramSet, WorkoutsEdit};
pub use workout::{ExercisesAdded, WorkoutStarted};

use wire::AsMessage;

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

impl Event {
    /// The workout the event is about: one it starts (the event's own id)
    /// or one its fact names.
    pub fn workout_id(&self) -> Option<&str> {
        match self.fact {
            Fact::WorkoutStarted(_) => Some(&self.id),
            _ => self.fact.workout_id(),
        }
    }

    /// Whether the event, stored, reads back as itself: every float in it
    /// a number (a NaN or an infinity would fold differently, or not at
    /// all, on every later read of the account and each partner's stream),
    /// and the programme documents it holds documents that read. One that
    /// doesn't must not be recorded or stored.
    pub fn reads_back(&self) -> bool {
        let message = self.fact.to_message();
        pb::Finite::is_finite(&message)
            && Fact::from_message(message).is_ok_and(|read| read == self.fact)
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
            && decisions.iter().all(|d| {
                d.sets <= 100 && d.scheme_sets.len() <= 1000 && d.weight.abs() <= 100_000.0
            })
    };
    match fact {
        Fact::WorkoutStarted(started) => sane(&started.decisions),
        Fact::ExercisesAdded(added) => sane(&added.decisions),
        // Each set asked for past those there is made one at a time.
        Fact::ExerciseAdjusted(adjusted) => adjusted.sets <= 100,
        Fact::SetsPlanned(planned) => planned.sets.len() <= 1000 && planned.lifts.len() <= 100,
        Fact::ExercisesGrouped(grouped) => grouped.exercises.len() <= 100,
        Fact::ExercisesUngrouped(ungrouped) => ungrouped.exercises.len() <= 100,
        Fact::ChangeReverted(reverted) => reverted.event_ids.len() <= 1000,
        // A program is folded on every device: it must be one the core
        // would set.
        Fact::ProgramSet(set) => crate::program::check(&set.program).iter().all(|p| !p.error),
        Fact::ChangeProposed(proposed) => proposed.is_sane(),
        Fact::ChangeAnswered(answered) => {
            answered.facts.len() <= MAX_ANSWER_FACTS
                && answered.said.len() <= MAX_SAID.0
                && answered
                    .said
                    .iter()
                    .all(|line| line.len() <= 4 * MAX_SAID.1)
                && answered
                    .facts
                    .iter()
                    .all(|f| ChangeAnswered::carries(f) && fact_is_sane(f))
        }
        Fact::ExerciseEdited(edited) => {
            crate::program::valid_key(&edited.exercise)
                && edited.changes_json.len() <= crate::program::MAX_EXERCISE_JSON_BYTES
        }
        Fact::MuscleGroupEdited(edited) => crate::muscles::edit_is_sane(edited),
        Fact::MuscleGroupsOrdered(ordered) => ordered.ids.len() <= crate::muscles::MAX_GROUPS * 2,
        Fact::ProgramEdited(edited) => match &edited.edit {
            WorkoutsEdit::Add { workouts } => workouts.len() <= 100,
            WorkoutsEdit::Reorder { workout_ids, .. } => workout_ids.len() <= 1000,
            _ => true,
        },
        _ => true,
    }
}

/// Every kind of fact, once: its variant of [`Fact`] (named as its message
/// and its member of `Fact.kind` in `events.proto`) and the type it holds,
/// the message itself or a type of the core's that is moved to and from it
/// ([`wire::AsMessage`]). This is the one list of kinds: the enum, the
/// names and the moves to and from the message are made from it.
macro_rules! facts {
    ($($(#[$doc:meta])* $kind:ident($holds:ty),)*) => {
        #[derive(Clone, Debug, PartialEq)]
        pub enum Fact {
            $($(#[$doc])* $kind($holds),)*
            /// Of a kind this version doesn't know (a newer app's), or none:
            /// what it held isn't read; folded as nothing.
            Unknown,
        }

        impl Fact {
            /// Every kind's name, in the order of the list.
            pub const NAMES: &'static [&'static str] = &[$(stringify!($kind),)*];

            /// The fact's name: its message in `events.proto`.
            pub fn name(&self) -> &'static str {
                match self {
                    $(Fact::$kind(_) => stringify!($kind),)*
                    Fact::Unknown => "Unknown",
                }
            }

            /// The fact as its message.
            pub fn to_message(&self) -> pb::Fact {
                pb::Fact {
                    kind: match self {
                        $(Fact::$kind(fact) => Some(pb::fact::Kind::$kind(fact.to_message().into())),)*
                        Fact::Unknown => None,
                    },
                }
            }

            /// The fact a message holds: `Unknown` for none of the kinds
            /// this version knows; an error for one that doesn't read as
            /// its kind (a programme document that isn't one).
            pub fn from_message(message: pb::Fact) -> Result<Fact, String> {
                Ok(match message.kind {
                    $(Some(pb::fact::Kind::$kind(fact)) => {
                        Fact::$kind(<$holds>::from_message(wire::unboxed(fact))?)
                    })*
                    None => Fact::Unknown,
                })
            }
        }
    };
}

facts! {
    SetCompleted(SetCompleted),
    SetStarted(SetStarted),
    WorkoutStarted(WorkoutStarted),
    WorkoutEnded(WorkoutEnded),
    HeartRateRecorded(HeartRateRecorded),
    RungAnswered(RungAnswered),
    LiftAnswered(LiftAnswered),
    SetsPlanned(SetsPlanned),
    ExerciseAdjusted(ExerciseAdjusted),
    WarmupsSkipped(WarmupsSkipped),
    SetEdited(SetEdited),
    SetUndone(SetUndone),
    BodyWeightMeasured(BodyWeightMeasured),
    WorkoutNoted(WorkoutNoted),
    ExercisesAdded(ExercisesAdded),
    ExerciseRemoved(ExerciseRemoved),
    ExercisesReordered(ExercisesReordered),
    ExercisesGrouped(ExercisesGrouped),
    ExercisesUngrouped(ExercisesUngrouped),
    SessionSet(SessionSet),
    WorkoutDiscarded(WorkoutDiscarded),
    WorkoutEndMoved(WorkoutEndMoved),
    EffortAnswered(EffortAnswered),
    ProgramSet(ProgramSet),
    ProgramEdited(ProgramEdited),
    OverrideSet(OverrideSet),
    SettingUpdated(SettingUpdated),
    BodyMeasured(BodyMeasured),
    BodyMeasureAdded(BodyMeasureAdded),
    BodyMeasureEdited(BodyMeasureEdited),
    BodyMeasureRemoved(BodyMeasureRemoved),
    PhaseStarted(PhaseStarted),
    ChangeProposed(ChangeProposed),
    ChangeAnswered(ChangeAnswered),
    Onboarded(Onboarded),
    HistoryImported(HistoryImported),
    /// A kind no version writes or folds any more (what changes were
    /// first), kept so no seq moves.
    Retired(Retired),
    ChangeReverted(ChangeReverted),
    ExerciseEdited(ExerciseEdited),
    OwnExerciseRemoved(OwnExerciseRemoved),
    MuscleGroupEdited(MuscleGroupEdited),
    MuscleGroupRemoved(MuscleGroupRemoved),
    MuscleGroupsOrdered(MuscleGroupsOrdered),
}

impl Fact {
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
            Fact::ChangeReverted(f) => &f.workout_id,
            _ => return None,
        })
    }

    /// Whether it, or a fact it carries, is of a kind this version doesn't
    /// know: what the server, the newest reader, never takes.
    pub fn is_unknown(&self) -> bool {
        match self {
            Fact::Unknown => true,
            Fact::ChangeAnswered(answered) => answered.facts.iter().any(Fact::is_unknown),
            _ => false,
        }
    }

    /// Whether it holds a programme of small muscles, or a workout's rules
    /// or an exercise added to one, or anything else in them added since:
    /// what an app from before them can't read at all, or reads as something
    /// else. (A kind it doesn't know, it keeps and leaves alone; an edit it
    /// refuses when it is accepted, by its own checks.)
    pub fn holds_small(&self) -> bool {
        match self {
            Fact::ProgramSet(set) => set.program.is_newer(),
            Fact::ChangeProposed(proposed) => proposed
                .ops
                .iter()
                .any(|op| matches!(op, ChangeOp::SetProgram { program, .. } if program.is_newer())),
            Fact::ChangeAnswered(answered) => answered.facts.iter().any(Fact::holds_small),
            Fact::WorkoutStarted(started) => started
                .rules
                .iter()
                .any(|rules| rules.small || rules.exercises.iter().any(exercise_is_newer)),
            Fact::ExercisesAdded(added) => added.definitions.iter().any(exercise_is_newer),
            _ => false,
        }
    }

    /// Whether it says by its kind alone that the account counts by small
    /// muscles.
    pub fn marks_small(&self) -> bool {
        matches!(
            self,
            Fact::ExerciseEdited(_)
                | Fact::OwnExerciseRemoved(_)
                | Fact::MuscleGroupEdited(_)
                | Fact::MuscleGroupRemoved(_)
                | Fact::MuscleGroupsOrdered(_)
        )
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

    /// The names are what the server's files say an event is (`kind`), and
    /// what assistants read in the live feed: renaming a kind's variant or
    /// message changes them, so they are written down here, in the oneof's
    /// order.
    #[test]
    fn the_kinds_names_are_as_they_were() {
        assert_eq!(
            Fact::NAMES,
            [
                "SetCompleted",
                "SetStarted",
                "WorkoutStarted",
                "WorkoutEnded",
                "HeartRateRecorded",
                "RungAnswered",
                "LiftAnswered",
                "SetsPlanned",
                "ExerciseAdjusted",
                "WarmupsSkipped",
                "SetEdited",
                "SetUndone",
                "BodyWeightMeasured",
                "WorkoutNoted",
                "ExercisesAdded",
                "ExerciseRemoved",
                "ExercisesReordered",
                "ExercisesGrouped",
                "ExercisesUngrouped",
                "SessionSet",
                "WorkoutDiscarded",
                "WorkoutEndMoved",
                "EffortAnswered",
                "ProgramSet",
                "ProgramEdited",
                "OverrideSet",
                "SettingUpdated",
                "BodyMeasured",
                "BodyMeasureAdded",
                "BodyMeasureEdited",
                "BodyMeasureRemoved",
                "PhaseStarted",
                "ChangeProposed",
                "ChangeAnswered",
                "Onboarded",
                "HistoryImported",
                "Retired",
                "ChangeReverted",
                "ExerciseEdited",
                "OwnExerciseRemoved",
                "MuscleGroupEdited",
                "MuscleGroupRemoved",
                "MuscleGroupsOrdered",
            ]
        );
        // Each is its member of the oneof, numbered 1, 2, 3… in this order.
        let set =
            <prost_types::FileDescriptorSet as prost::Message>::decode(pb::DESCRIPTORS).unwrap();
        let fact = set
            .file
            .iter()
            .flat_map(|f| &f.message_type)
            .find(|m| m.name() == "Fact")
            .unwrap();
        assert_eq!(fact.field.len(), Fact::NAMES.len());
        for (place, name) in Fact::NAMES.iter().enumerate() {
            let member = fact.field.iter().find(|f| f.number() as usize == place + 1);
            assert_eq!(
                member.map(|f| f.type_name()),
                Some(format!(".workout.v1.{name}").as_str())
            );
        }
    }

    #[test]
    fn a_fact_from_a_newer_app_reads_as_unknown_and_folds_as_nothing() {
        use prost::Message;
        // Event { seq: 3, id: "e3", at_ms: 5, fact: { 99: "…" } }: a kind
        // numbered past any this version knows.
        let mut fact = Vec::new();
        prost::encoding::string::encode(99, &"what it says".to_string(), &mut fact);
        let mut bytes = pb::Event {
            seq: 3,
            id: "e3".into(),
            at_ms: 5,
            fact: None,
        }
        .encode_to_vec();
        prost::encoding::bytes::encode(4, &fact, &mut bytes);
        let event = wire::decode(&bytes).unwrap();
        assert_eq!(event.fact, Fact::Unknown);
        assert_eq!((event.seq, event.id.as_str(), event.at_ms), (3, "e3", 5));
        assert!(event.fact.is_unknown());
        let mut account = crate::account::Account::default();
        assert!(account.replay(&event).is_some());
        assert_eq!(account, crate::account::Account::default());
        assert!(!crate::session::shared_with_partners(&event.fact));
        // An event holding no fact at all reads the same.
        let none = pb::Event {
            seq: 1,
            id: "e1".into(),
            at_ms: 1,
            fact: None,
        };
        assert_eq!(
            wire::decode(&none.encode_to_vec()).unwrap().fact,
            Fact::Unknown
        );
    }
}
