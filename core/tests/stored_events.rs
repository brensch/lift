//! Events already stored, on phones and the server, must keep reading the
//! same.
//!
//! - `testdata/stored_events.json` holds one of every fact as JSON stored
//!   it, before 26.52.3: what the rewrite to protobuf reads
//!   (`schlift_core::legacy`). It is never changed.
//! - `testdata/stored_events.pb` holds the same events as 26.52.3 stores
//!   them, an `EventBatch`, then those of [since]: the kinds added since,
//!   written as protobuf. A field renumbered or retyped, in a fact or in a
//!   message one holds, changes these bytes and fails here; a field added is
//!   fine (its default isn't written). Changing a fact's shape on purpose is
//!   a step in `schlift_core::rewrite`, with `MIN_APP_VERSION` raised to the
//!   app that knows it, and new bytes here.
//! - Every field of every message a fact can hold is set somewhere in these
//!   events or the every-fact history the views are checked on (testkit's
//!   golden), so no field's number or type goes unchecked.

use std::collections::BTreeSet;

use prost::Message;
use prost_types::field_descriptor_proto::Type;
use prost_types::{DescriptorProto, FileDescriptorSet};
use schlift_core::account::Account;
use schlift_core::events::{wire, Event, Fact};
use schlift_core::pb::{
    user_setting, BarbellConfig, ExerciseEdited, MuscleGroupEdited, MuscleGroupRemoved,
    MuscleGroupsOrdered, OwnExerciseRemoved, SetBand, SettingUpdated, UserSetting,
};
use serde_json::Value;

const STORED: &str = include_str!("testdata/stored_events.json");
const STORED_PB: &[u8] = include_bytes!("testdata/stored_events.pb");
const EVERY_FACT: &[u8] =
    include_bytes!("../../testkit/tests/testdata/golden_every_fact_events.json.zst");

/// The JSON events, as they are now.
fn moved(json: &str) -> Vec<Event> {
    let stored: Vec<Value> = serde_json::from_str(json).unwrap();
    stored
        .into_iter()
        .map(|v| {
            let id = v["id"].clone();
            schlift_core::legacy::read(v).unwrap_or_else(|e| panic!("{id} no longer reads: {e}"))
        })
        .collect()
}

/// The events of kinds added since 26.52.3, after the JSON's: a new kind
/// gets one here (numbered on from the last), and the bytes written again.
fn since() -> Vec<Event> {
    let mut events = vec![barbell()];
    events.extend(set_options());
    events.push(reverted());
    events.extend(grouped());
    events.push(started_in_order());
    events.push(said());
    events.push(body());
    events
}

/// A change answered with what it did said.
fn said() -> Event {
    use schlift_core::events::ChangeAnswered;
    Event {
        seq: 90,
        id: "every-field-said".into(),
        at_ms: 1,
        fact: Fact::ChangeAnswered(ChangeAnswered {
            change_id: "every-field-said-of".into(),
            said: vec!["Pull: Added".into()],
            ..Default::default()
        }),
    }
}

/// A body between M and F.
fn body() -> Event {
    use schlift_core::pb::BodyFigureConfig;
    Event {
        seq: 91,
        id: "every-field-body".into(),
        at_ms: 1,
        fact: Fact::SettingUpdated(SettingUpdated {
            setting: Some(UserSetting {
                setting: Some(user_setting::Setting::BodyFigure(BodyFigureConfig {
                    mix: 0.35,
                    cake: -0.5,
                    ..Default::default()
                })),
            }),
        }),
    }
}

fn barbell() -> Event {
    Event {
        seq: 60,
        id: "every-field-barbell".into(),
        at_ms: 1_800_000_600_000,
        fact: Fact::SettingUpdated(SettingUpdated {
            setting: Some(UserSetting {
                setting: Some(user_setting::Setting::Barbell(BarbellConfig {
                    lb: 35.0,
                    kg: 15.0,
                })),
            }),
        }),
    }
}

/// Lifts grouped and ungrouped, with the sets a test has yet to add.
fn grouped() -> [Event; 2] {
    use schlift_core::events::{ExercisesGrouped, ExercisesUngrouped};
    let exercises = vec!["squat".to_string(), "bench_press".to_string()];
    let event = |seq: i64, id: &str, fact: Fact| Event {
        seq,
        id: id.into(),
        at_ms: 1_800_000_800_000,
        fact,
    };
    [
        event(
            71,
            "every-field-grouped",
            Fact::ExercisesGrouped(ExercisesGrouped {
                workout_id: "every-field-workout".into(),
                exercises: exercises.clone(),
                rest_seconds: 90,
                sets_to_come: true,
            }),
        ),
        event(
            72,
            "every-field-ungrouped",
            Fact::ExercisesUngrouped(ExercisesUngrouped {
                workout_id: "every-field-workout".into(),
                exercises,
                sets_to_come: true,
            }),
        ),
    ]
}

/// A workout whose last set done is the one recorded last.
fn started_in_order() -> Event {
    use schlift_core::events::WorkoutStarted;
    Event {
        seq: 73,
        id: "every-field-in-order".into(),
        at_ms: 1_800_000_900_000,
        fact: Fact::WorkoutStarted(WorkoutStarted {
            name: "Workout".into(),
            unit: 1,
            started_at_ms: 1_800_000_900_000,
            done_in_order: true,
            ..Default::default()
        }),
    }
}

/// A change to the workout under way taken back.
fn reverted() -> Event {
    Event {
        seq: 70,
        id: "every-field-reverted".into(),
        at_ms: 1_800_000_700_000,
        fact: Fact::ChangeReverted(schlift_core::pb::ChangeReverted {
            workout_id: "every-field-workout".into(),
            event_ids: vec!["one".into(), "two".into()],
        }),
    }
}

/// A set's pace, interval, style and measure of its own, and what came
/// with changing a workout while it runs (26.52.4).
fn set_options() -> Vec<Event> {
    use schlift_core::events::{
        ChangeAnswered, ChangeOp, ChangeProposed, ExercisesAdded, HistoryImported, SetsPlanned,
    };
    use schlift_core::pb::{
        workout_mutation::Mutation, AddExercisesRequest, ExerciseDecision, ExerciseLog,
        ImportedWorkout, LiftPlan, LiftWeight, Measure, OverrideSet, PlanSetsRequest, PlannedSet,
        ProposedSet, SetPlan, SetPlanned, SetRole, SetStyle, Workout, WorkoutMutation,
    };
    let seconds = Measure::Seconds as i32;
    let quarter = SetStyle::OneAndQuarter as i32;
    let planned = PlannedSet {
        role: SetRole::Amrap as i32,
        reps: 12,
        fraction: 1.0,
        rest_seconds: 60,
        every_seconds: 90,
        on_miss: None,
        measure: Some(seconds),
        rep_ms: Some(3_500),
        style: quarter,
        weight: 47.5,
    };
    let of = "new-ways".to_string();
    let workout = Workout {
        id: of.clone(),
        name: "New ways".into(),
        started_at_ms: 1_800_000_610_000,
        ended_at_ms: 1_800_000_620_000,
        ..Default::default()
    };
    let lift = LiftWeight {
        exercise: "squat".into(),
        weight: 185.0,
    };
    let facts = vec![
        Fact::HistoryImported(HistoryImported {
            workouts: vec![ImportedWorkout {
                workout: Some(workout),
                proposed_sets: vec![ProposedSet {
                    id: "new-ways-1".into(),
                    workout_id: of.clone(),
                    exercise: "squat".into(),
                    target_reps: 30,
                    target_weight: 100.0,
                    every_seconds: 90,
                    rep_ms: 4_000,
                    style: SetStyle::Pulse as i32,
                    off_measure: true,
                    ..Default::default()
                }],
                ..Default::default()
            }],
            ..Default::default()
        }),
        Fact::ExercisesAdded(ExercisesAdded {
            workout_id: of.clone(),
            decisions: vec![ExerciseDecision {
                exercise: "squat".into(),
                sets: 1,
                reps: 12,
                rep_ms: 4_000,
                scheme_sets: vec![planned],
                ..Default::default()
            }],
            definitions: Vec::new(),
        }),
        Fact::SetsPlanned(SetsPlanned {
            lifts: Vec::new(),
            workout_id: of.clone(),
            sets: vec![SetPlanned {
                proposed_set_id: "new-ways-1".into(),
                measure: Some(seconds),
                every_seconds: Some(120),
                rep_ms: Some(2_500),
                style: Some(quarter),
                ..Default::default()
            }],
        }),
        Fact::OverrideSet(OverrideSet {
            exercise: "squat".into(),
            clear_sets: true,
            ..Default::default()
        }),
        Fact::ChangeProposed(ChangeProposed {
            ops: vec![ChangeOp::Workout {
                workout_id: of.clone(),
                mutations: vec![
                    WorkoutMutation {
                        mutation: Some(Mutation::AddExercises(AddExercisesRequest {
                            workout_id: of.clone(),
                            exercises: vec!["squat".into()],
                            lifts: vec![LiftPlan {
                                exercise: "squat".into(),
                                weight: Some(135.0),
                                sets: Some(3),
                                reps: Some(8),
                                rest_seconds: Some(75),
                                rep_ms: Some(3_000),
                                each: vec![planned],
                                warmups: Some(false),
                            }],
                        })),
                    },
                    WorkoutMutation {
                        mutation: Some(Mutation::PlanSets(PlanSetsRequest {
                            lifts: Vec::new(),
                            workout_id: of.clone(),
                            sets: vec![SetPlan {
                                proposed_set_id: "new.0.w1".into(),
                                measure: Some(seconds),
                                every_seconds: Some(60),
                                rep_ms: Some(2_000),
                                style: Some(quarter),
                                ..Default::default()
                            }],
                        })),
                    },
                ],
            }],
            title: "New ways".into(),
            from: "person:someone".into(),
            ..Default::default()
        }),
        Fact::ChangeAnswered(ChangeAnswered {
            change_id: "every-field-new-5".into(),
            withdrawn: true,
            replaced_by: "another".into(),
            ..Default::default()
        }),
        // A set's own weight, and what a kept one leaves the lift at.
        Fact::HistoryImported(HistoryImported {
            workouts: vec![ImportedWorkout {
                workout: Some(Workout {
                    id: "own-weights".into(),
                    started_at_ms: 1_800_000_500_000,
                    ended_at_ms: 1_800_000_560_000,
                    ..Default::default()
                }),
                proposed_sets: vec![ProposedSet {
                    id: "own-weights-1".into(),
                    workout_id: "own-weights".into(),
                    exercise: "squat".into(),
                    target_reps: 5,
                    target_weight: 205.0,
                    own_weight: true,
                    ..Default::default()
                }],
                exercise_logs: vec![ExerciseLog {
                    decision: Some(ExerciseDecision {
                        exercise: "squat".into(),
                        weight: 185.0,
                        ..Default::default()
                    }),
                    lift_weight: Some(185.0),
                    ..Default::default()
                }],
                ..Default::default()
            }],
            ..Default::default()
        }),
        Fact::SetsPlanned(SetsPlanned {
            workout_id: of.clone(),
            sets: Vec::new(),
            lifts: vec![lift.clone()],
        }),
        Fact::ChangeProposed(ChangeProposed {
            ops: vec![ChangeOp::Workout {
                workout_id: of.clone(),
                mutations: vec![WorkoutMutation {
                    mutation: Some(Mutation::PlanSets(PlanSetsRequest {
                        workout_id: of,
                        sets: Vec::new(),
                        lifts: vec![lift],
                    })),
                }],
            }],
            title: "Its own weight".into(),
            from: "person:someone".into(),
            ..Default::default()
        }),
        // Small muscles: exercises and muscle groups changed on their own.
        Fact::ExerciseEdited(ExerciseEdited {
            exercise: "squat".into(),
            builtin: true,
            create: false,
            changes_json: r#"{"name":"Back Squat","trains":{"gluteus_maximus":1.0,"vastus_lateralis":1.0}}"#.into(),
        }),
        Fact::ExerciseEdited(ExerciseEdited {
            exercise: "zercher_squat".into(),
            builtin: false,
            create: true,
            changes_json: r#"{"equipment":"barbell","name":"Zercher Squat","short_name":"Zercher","trains":{"vastus_lateralis":1.0}}"#
                .into(),
        }),
        Fact::OwnExerciseRemoved(OwnExerciseRemoved {
            exercise: "zercher_squat".into(),
        }),
        Fact::MuscleGroupEdited(MuscleGroupEdited {
            id: "my_grip".into(),
            create: true,
            reset: false,
            name: Some("Grip".into()),
            short_name: Some("Grip".into()),
            on_home: Some(true),
            target: Some(SetBand { low: 6, high: 12 }),
            clear_target: false,
            add_muscles: vec!["flexor_digitorum_superficialis".into()],
            remove_muscles: Vec::new(),
        }),
        Fact::MuscleGroupEdited(MuscleGroupEdited {
            id: "back".into(),
            reset: true,
            clear_target: true,
            remove_muscles: vec!["teres_major".into()],
            ..Default::default()
        }),
        Fact::MuscleGroupsOrdered(MuscleGroupsOrdered {
            ids: vec!["my_grip".into(), "back".into()],
        }),
        Fact::MuscleGroupRemoved(MuscleGroupRemoved {
            id: "my_grip".into(),
        }),
    ];
    (61..)
        .zip(facts)
        .map(|(seq, fact)| Event {
            seq,
            id: format!("every-field-new-{}", seq - 60),
            at_ms: 1_800_000_600_000 + (seq - 60) * 1000,
            fact,
        })
        .collect()
}

/// Every stored event, as this core reads it.
fn stored() -> Vec<Event> {
    let mut events = moved(STORED);
    events.extend(since());
    events
}

/// `STORED_EVENTS=write cargo test -p schlift-core --test stored_events`
/// writes `stored_events.pb` again: only for events added in [since], or a
/// change of shape made on purpose (a rewrite step), never to make this
/// pass.
#[test]
fn stored_events_are_these_bytes() {
    let events = stored();
    let batch = wire::batch(&events);
    if std::env::var("STORED_EVENTS").as_deref() == Ok("write") {
        std::fs::write(
            concat!(
                env!("CARGO_MANIFEST_DIR"),
                "/tests/testdata/stored_events.pb"
            ),
            &batch,
        )
        .unwrap();
        return;
    }
    let stored: Vec<&[u8]> = wire::split(STORED_PB).collect::<Result<_, _>>().unwrap();
    assert_eq!(stored.len(), events.len());
    for (event, bytes) in events.iter().zip(stored) {
        assert_eq!(
            wire::encode(event),
            bytes,
            "{} ({}) is no longer stored as it was",
            event.id,
            event.fact.name()
        );
        assert_eq!(&wire::decode(bytes).unwrap(), event);
    }
    assert_eq!(
        Account::fold(&events),
        Account::fold(&schlift_core::sync::unpack(&schlift_core::sync::pack(&events)).unwrap())
    );
}

#[test]
fn every_kind_is_stored() {
    let events = stored();
    for name in Fact::NAMES {
        assert!(
            events.iter().any(|e| e.fact.name() == *name),
            "no {name} stored: add one to since()"
        );
    }
    // And each reads back as itself, as recorded.
    for event in &events {
        assert!(event.reads_back(), "{} doesn't read back", event.id);
    }
}

/// A retired kind stays in the account, holding nothing, and changes
/// nothing. The programme an accepted suggestion made is its own
/// `ProgramSet`, so no programme goes with it.
#[test]
fn a_retired_fact_folds_as_nothing() {
    let stored = moved(STORED);
    let retired = |e: &&Event| matches!(e.fact, Fact::Retired(_));
    let without: Vec<Event> = stored.iter().filter(|e| !retired(e)).cloned().collect();
    assert_eq!(stored.len() - without.len(), 2, "both are kept");
    assert_eq!(Account::fold(&stored), Account::fold(&without));
    let mut account = Account::default();
    for event in stored.iter().filter(retired) {
        assert!(account.replay(event).is_some(), "folded as nothing");
        assert_eq!(account, Account::default());
    }
}

/// The JSON stored before is the same account as protobuf: the move of
/// every event, encoded and decoded, folds as the JSON read.
#[test]
fn the_every_fact_history_folds_the_same_through_protobuf() {
    let json = zstd::decode_all(EVERY_FACT).unwrap();
    let events = moved(std::str::from_utf8(&json).unwrap());
    let through: Vec<Event> = events
        .iter()
        .map(|e| wire::decode(&wire::encode(e)).unwrap())
        .collect();
    assert_eq!(through, events);
    assert_eq!(Account::fold(&through), Account::fold(&events));
    for event in &events {
        let bytes = wire::encode(event);
        assert_eq!(
            wire::encode(&wire::decode(&bytes).unwrap()),
            bytes,
            "{} is not the same bytes written again",
            event.id
        );
    }
}

/// Every field of every message a fact can hold, set (not at its default)
/// in some event of the every-fact history or of `stored_events.json`: a
/// field nothing sets is a field no test reads back. A field this fails on
/// is covered by appending an event that sets it to either (never by
/// recording the history again).
#[test]
fn every_field_is_stored_somewhere() {
    let set = FileDescriptorSet::decode(schlift_core::pb::DESCRIPTORS).unwrap();
    let schema = Schema::new(&set);
    let json = zstd::decode_all(EVERY_FACT).unwrap();
    let mut seen = BTreeSet::new();
    for event in moved(std::str::from_utf8(&json).unwrap())
        .into_iter()
        .chain(stored())
    {
        let fact = event.fact.to_message().encode_to_vec();
        schema.walk(".workout.v1.Fact", &fact, &mut seen);
    }
    let mut missing = Vec::new();
    for (name, field) in schema.reachable(".workout.v1.Fact") {
        if !seen.contains(&(name.clone(), field.clone())) {
            missing.push(format!("{name}.{field}"));
        }
    }
    assert!(missing.is_empty(), "never set: {missing:#?}");
}

/// The messages, by full name, read from their descriptors.
struct Schema<'a> {
    messages: Vec<(String, &'a DescriptorProto)>,
}

impl<'a> Schema<'a> {
    fn new(set: &'a FileDescriptorSet) -> Self {
        fn add<'a>(
            prefix: &str,
            m: &'a DescriptorProto,
            out: &mut Vec<(String, &'a DescriptorProto)>,
        ) {
            let name = format!("{prefix}.{}", m.name());
            for nested in &m.nested_type {
                add(&name, nested, out);
            }
            out.push((name, m));
        }
        let mut messages = Vec::new();
        for file in &set.file {
            for m in &file.message_type {
                add(&format!(".{}", file.package()), m, &mut messages);
            }
        }
        Schema { messages }
    }

    fn message(&self, name: &str) -> &'a DescriptorProto {
        self.messages
            .iter()
            .find(|(n, _)| n == name)
            .unwrap_or_else(|| panic!("no message {name}"))
            .1
    }

    fn is_map(&self, m: &DescriptorProto) -> bool {
        m.options.as_ref().is_some_and(|o| o.map_entry())
    }

    /// Every field of every message reachable from `root`, as (message,
    /// field); a map is its field, not its entries'.
    fn reachable(&self, root: &str) -> BTreeSet<(String, String)> {
        let mut out = BTreeSet::new();
        let mut visited = BTreeSet::new();
        let mut stack = vec![root.to_string()];
        while let Some(name) = stack.pop() {
            if !visited.insert(name.clone()) {
                continue;
            }
            for f in &self.message(&name).field {
                out.insert((name.clone(), f.name().to_string()));
                if f.r#type() == Type::Message {
                    let inner = self.message(f.type_name());
                    if self.is_map(inner) {
                        let value = &inner.field[1];
                        if value.r#type() == Type::Message {
                            stack.push(value.type_name().to_string());
                        }
                    } else {
                        stack.push(f.type_name().to_string());
                    }
                }
            }
        }
        out
    }

    /// Each field `bytes` (a `name` message) sets, at any depth, into
    /// `seen`. proto3 writes no field at its default, so a field on the
    /// wire is a field set.
    fn walk(&self, name: &str, mut bytes: &[u8], seen: &mut BTreeSet<(String, String)>) {
        use prost::encoding::{decode_key, decode_varint, WireType};
        let message = self.message(name);
        while !bytes.is_empty() {
            let (number, wire_type) = decode_key(&mut bytes).unwrap();
            let field = message.field.iter().find(|f| f.number() == number as i32);
            let body: &[u8] = match wire_type {
                WireType::Varint => {
                    decode_varint(&mut bytes).unwrap();
                    &[]
                }
                WireType::SixtyFourBit => {
                    bytes = &bytes[8..];
                    &[]
                }
                WireType::ThirtyTwoBit => {
                    bytes = &bytes[4..];
                    &[]
                }
                WireType::LengthDelimited => {
                    let len = decode_varint(&mut bytes).unwrap() as usize;
                    let (body, rest) = bytes.split_at(len);
                    bytes = rest;
                    body
                }
                WireType::StartGroup | WireType::EndGroup => panic!("a group"),
            };
            let field = field.unwrap_or_else(|| panic!("{name} has no field {number}"));
            // An empty string, or an empty packed list, is no value.
            if wire_type == WireType::LengthDelimited
                && body.is_empty()
                && field.r#type() != Type::Message
            {
                continue;
            }
            seen.insert((name.to_string(), field.name().to_string()));
            if field.r#type() == Type::Message {
                let inner = self.message(field.type_name());
                if self.is_map(inner) {
                    let value = &inner.field[1];
                    if value.r#type() == Type::Message {
                        self.walk_map_value(field.type_name(), body, seen);
                    }
                } else {
                    self.walk(field.type_name(), body, seen);
                }
            }
        }
    }

    /// A map entry's value message, walked.
    fn walk_map_value(&self, entry: &str, body: &[u8], seen: &mut BTreeSet<(String, String)>) {
        let value = &self.message(entry).field[1];
        let mut inner = Vec::new();
        let mut rest = body;
        while !rest.is_empty() {
            use prost::encoding::{decode_key, decode_varint};
            let (number, _) = decode_key(&mut rest).unwrap();
            let len = decode_varint(&mut rest).unwrap() as usize;
            let (b, r) = rest.split_at(len);
            rest = r;
            if number == 2 {
                inner.push(b);
            }
        }
        for b in inner {
            self.walk(value.type_name(), b, seen);
        }
    }
}

/// A phone opened again mid-workout goes on from a snapshot: the workout
/// still goes by the order its sets were done.
#[test]
fn a_workout_in_order_is_still_so_from_a_snapshot() {
    use schlift_core::snapshot::{restore, snapshot};
    let account = Account::fold(&[started_in_order()]);
    let (restored, _) = restore(&snapshot(&account, 73)).unwrap();
    assert!(
        restored
            .workout("every-field-in-order")
            .unwrap()
            .done_in_order
    );
    assert_eq!(restored, account);
}
