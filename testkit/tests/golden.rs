//! A realistic account as stored — twelve weeks of a seeded lifter's
//! training, every event — must keep folding to the same account. The
//! history (`testdata/golden_events.json.zst`) was recorded once, by an
//! earlier core, and is never rewritten to suit a change; what it folds to,
//! read as the app reads it (`testdata/golden_views.json`), is compared in
//! full. A change that moves those views changes every stored account: if
//! that is intended, `GOLDEN=views` rewrites the views to review in the diff.
//! `GOLDEN=history` records a new history, for a new kind of fact.
//!
//! For 1.0, both histories were moved by `schlift_core::rewrite` rather
//! than recorded again, and their views checked to be the earlier core's
//! with every time in ms. Since 26.52.3 the histories, as recorded, are
//! JSON read as the rewrite reads it (`schlift_core::legacy`); recorded
//! again they are written as protobuf beside them (`*.pb.zst`), which is
//! read first. The views are the messages' JSON (`pb::ToJson`), defaults
//! left out: moved from the serde JSON before by leaving out its defaults,
//! nothing else.
//!
//! A second history, `golden_every_fact_*`, holds every kind of fact and is
//! read in full (see the end of this file).

use std::path::{Path, PathBuf};

use schlift_core::account::Account;
use schlift_core::api::{Call, View};
use schlift_core::events::{Event, Fact};
use schlift_core::pb::{GetHomeRequest, GetWorkoutHeartRateRequest, GetWorkoutRequest, ToJson};
use schlift_native::store::Store;
use schlift_testkit::{edits, history, onboard, read_history, write_history, Lifter};
use serde_json::{json, Value};

/// When the views are read: the day after the last workout.
const NOW: i64 = 1_790_000_000_000;
const DAY: i64 = 86_400_000;
const SEED: u64 = 7;
const WEEKS: u32 = 12;
const PER_WEEK: u32 = 3;
const USER: &str = "6f1c1d6e-6a39-4c55-9a7e-1b8a8f3f2a01";

fn testdata(name: &str) -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("tests/testdata")
        .join(name)
}

/// The history a phone would record, placed by a server in its order.
fn record() -> Vec<Event> {
    let mut store = Store::open(Path::new(":memory:"), USER, "").unwrap();
    let begin = NOW - i64::from(WEEKS) * 7 * DAY - DAY;
    onboard(&mut store, begin).unwrap();
    let mut lifter = Lifter::new(SEED);
    history(&mut store, &mut lifter, WEEKS, PER_WEEK, NOW - DAY).unwrap();
    let mut events = store.pending().unwrap();
    for (n, event) in events.iter_mut().enumerate() {
        event.seq = n as i64 + 1;
    }
    events
}

/// The account as the app shows it: home, every workout, every lift's
/// progress, the settings.
fn views(account: &Account) -> Value {
    let view = View::new(account, NOW);
    json!({
        "home": view.get_home(GetHomeRequest::default()).unwrap().to_json(),
        "workouts": view.list_workout_summaries().to_json(),
        "progress": view.get_exercise_progress().to_json(),
        "settings": view.get_settings().to_json(),
    })
}

#[test]
fn the_golden_history_folds_to_the_same_account() {
    let mode = std::env::var("GOLDEN").unwrap_or_default();
    if mode == "history" {
        write_history(&testdata(""), "golden_events", &record());
    }
    let events = read_history(&testdata(""), "golden_events");
    let account = Account::fold(&events);
    assert!(
        account.workouts.len() as u32 >= WEEKS * PER_WEEK - 1,
        "the history is training: {} workouts",
        account.workouts.len()
    );
    views_are(&account, "golden_views.json");
}

/// The same history in an account the server has since said counts by small
/// muscles.
#[test]
fn the_golden_history_is_read_by_small_muscles_once_it_says_so() {
    let mut events = read_history(&testdata(""), "golden_events");
    let at_ms = events.last().unwrap().at_ms;
    events.push(Event {
        seq: 0,
        id: "golden-says".into(),
        at_ms,
        fact: Fact::MuscleGroupsOrdered(Default::default()),
    });
    views_are(&Account::fold(&events), "golden_views_small.json");
}

/// What the app reads of the account is `file`.
fn views_are(account: &Account, file: &str) {
    let mode = std::env::var("GOLDEN").unwrap_or_default();
    let seen = views(account);
    let views_path = testdata(file);
    if mode == "views" || mode == "history" {
        std::fs::write(
            &views_path,
            serde_json::to_string_pretty(&seen).unwrap() + "\n",
        )
        .unwrap();
    }
    let expected: Value =
        serde_json::from_str(&std::fs::read_to_string(&views_path).unwrap()).unwrap();
    // Compared through text, as stored: a value would widen each f32.
    let seen: Value = serde_json::from_str(&serde_json::to_string(&seen).unwrap()).unwrap();
    assert!(
        seen == expected,
        "the golden history folds differently: GOLDEN=views rewrites \
         testdata/{file} to see how in the diff"
    );
}

#[test]
fn a_seed_trains_the_same_way() {
    let shape = |events: &[Event]| -> Vec<String> {
        events
            .iter()
            .map(|e| format!("{} {}", e.at_ms, e.fact.name()))
            .collect()
    };
    assert_eq!(shape(&record()), shape(&record()));
}

/// The second golden history: every kind of fact, so a change to how any
/// of them folds shows. Recorded once like the first (`GOLDEN=every_fact`
/// records it again), and read in full: every workout's sets, logs and
/// heart rate, and the templates as stored, as well as what the first
/// golden reads.
const EVERY_FACT_SEED: u64 = 11;

fn record_every_fact() -> Vec<Event> {
    let mut store = Store::open(Path::new(":memory:"), USER, "").unwrap();
    let begin = NOW - 30 * DAY;
    onboard(&mut store, begin).unwrap();
    let mut lifter = Lifter::new(EVERY_FACT_SEED);
    let ended = edits(&mut store, &mut lifter, begin + DAY).unwrap();
    let mut events = store.pending().unwrap();
    // A workout left running after its last set: its end moved earlier
    // (not an RPC, so made here as the core makes it).
    let mut account = Account::fold(&events);
    let last = account.workouts.last().unwrap().workout.clone();
    let mut call = Call::new(&mut account, ended + 3_600_000, "golden-end-moved");
    call.move_workout_end(&last.id, last.ended_at_ms - 60_000)
        .unwrap();
    events.append(&mut call.events);
    // A note written on it afterwards.
    let mut call = Call::new(&mut account, ended + 3_700_000, "golden-note");
    call.write_workout_note(schlift_core::pb::WriteWorkoutNoteRequest {
        workout_id: last.id.clone(),
        text: "Grip gave out before the back did".into(),
        ..Default::default()
    })
    .unwrap();
    events.append(&mut call.events);
    // A friend's workout, sent and accepted the way it first was: two
    // facts no version writes any more (`core/tests/stored_events.rs`),
    // and the programme accepting it made.
    let suggested = serde_json::json!({
        "id": "golden-suggested", "at_ms": ended + 7_200_000, "ProgramSuggested": {
            "edits": [{ "set": "workouts[sam_arms]", "value": {
                "name": "Sam's arms", "exercises": ["barbell_curl", "skull_crusher"] } }],
            "note": "Try this", "kind": "workout", "title": "Sam's arms",
            "from": "person:golden-friend", "from_name": "Sam" } });
    let answered = serde_json::json!({
        "id": "golden-answered", "at_ms": ended + 7_300_000, "SuggestionAnswered": {
            "suggestion_id": "golden-suggested", "accepted": true } });
    for event in [&suggested, &answered] {
        events.push(schlift_core::legacy::read(event.clone()).unwrap());
    }
    let doc = schlift_core::program::edit::apply(
        &account.program,
        suggested["ProgramSuggested"]["edits"].as_array().unwrap(),
    )
    .unwrap();
    let program = schlift_core::program::Program::parse(&doc.to_string()).unwrap();
    let mut call = Call::new(&mut account, ended + 7_300_000, "golden-answered-set");
    call.record_program(program, "person:Sam", "Try this")
        .unwrap();
    events.append(&mut call.events);
    // A body weight read from Health, measured a little before.
    let mut call = Call::new(&mut account, ended + 7_400_000, "golden-body-weight");
    call.record_body_weight(schlift_core::pb::RecordBodyWeightRequest {
        weight_kg: 84.5,
        measured_at_ms: ended + 7_000_000,
        from_health: true,
        if_newer: true,
    })
    .unwrap();
    events.append(&mut call.events);
    events.append(&mut record_measures(&mut account, ended + 7_500_000));
    events.append(&mut record_regrouped(&mut account, ended + DAY));
    let after = events.last().unwrap().at_ms + DAY;
    events.append(&mut record_changes(&mut account, after));
    events.append(&mut record_own_change(&mut account, after + DAY));
    // The deload's week, where nothing is asked, then the week after it.
    events.append(&mut record_squats(&mut account, after + 8 * DAY, false));
    events.append(&mut record_squats(&mut account, after + 15 * DAY, true));
    for (n, event) in events.iter_mut().enumerate() {
        event.seq = n as i64 + 1;
    }
    events
}

/// A change a friend sent (placed by the server, so made here as the core
/// makes it), declined.
fn record_changes(account: &mut Account, at_ms: i64) -> Vec<Event> {
    use schlift_core::events::{ChangeOp, ChangeProposed, OverrideSet};
    let mut call = Call::new(account, at_ms, "golden-change");
    let change = call
        .propose_change(
            ChangeProposed {
                ops: vec![ChangeOp::SetWeight(OverrideSet {
                    exercise: "squat".into(),
                    weight: 225.0,
                    reps: 5,
                    sets: None,
                    clear_sets: false,
                })],
                note: "Heavier".into(),
                title: "Squat".into(),
                from: "person:golden-friend".into(),
                from_name: "Sam".into(),
                via: "Claude".into(),
                ..Default::default()
            },
            "",
        )
        .unwrap();
    let mut events = std::mem::take(&mut call.events);
    let mut call = Call::new(account, at_ms + 60_000, "golden-change-answered");
    call.answer_change(schlift_core::pb::AnswerChangeRequest {
        change_id: change,
        accept: false,
        ..Default::default()
    })
    .unwrap();
    events.append(&mut call.events);
    events
}

/// A change by the person's own assistant, as edits, accepted after they
/// changed the programme themselves.
fn record_own_change(account: &mut Account, at_ms: i64) -> Vec<Event> {
    use schlift_core::events::{ChangeOp, ChangeProposed};
    use schlift_core::program::{edit, Program, ProgramRef};
    let edited = |account: &Account, edits: &[Value]| {
        let doc = edit::apply(&account.program, edits).unwrap();
        Program::parse(&doc.to_string()).unwrap()
    };
    let edits = vec![json!({ "set": "notes", "value": "Slower on the way down" })];
    let program = ProgramRef::new(edited(account, &edits));
    let mut call = Call::new(account, at_ms, "golden-own-change");
    let change_id = call
        .propose_change(
            ChangeProposed {
                ops: vec![ChangeOp::SetProgram {
                    program,
                    edits,
                    note: String::new(),
                }],
                note: "Tempo".into(),
                from: format!("person:{USER}"),
                from_name: "Golden".into(),
                via: "Claude".into(),
                ..Default::default()
            },
            "",
        )
        .unwrap();
    let mut events = std::mem::take(&mut call.events);
    let renamed = edited(
        account,
        &[json!({ "set": "workouts[sam_arms].name", "value": "Arms" })],
    );
    let mut call = Call::new(account, at_ms + 60_000, "golden-renamed");
    call.record_program(renamed, "app", "").unwrap();
    events.append(&mut call.events);
    let mut call = Call::new(account, at_ms + 120_000, "golden-own-change-answered");
    let answered = call
        .answer_change(schlift_core::pb::AnswerChangeRequest {
            change_id,
            accept: true,
            ..Default::default()
        })
        .unwrap();
    assert_eq!(answered.problem, "");
    events.append(&mut call.events);
    events
}

/// A workout changed as an assistant changes one: a set planned by hand
/// (its rest the one after a done set too), two lifts made a superset and
/// one taken out again, then ended.
fn record_regrouped(account: &mut Account, at_ms: i64) -> Vec<Event> {
    use schlift_core::pb::{workout_mutation::Mutation, *};
    let mut call = Call::new(account, at_ms, "golden-regrouped");
    let started = call
        .start_workout(StartWorkoutRequest {
            exercises: vec!["squat".into(), "bench_press".into(), "barbell_row".into()],
            ..Default::default()
        })
        .unwrap();
    let id = started.id.clone();
    let first = started.next_up_set.clone().unwrap();
    let change = |call: &mut Call, mutation: Mutation| {
        let before = call.events.len();
        call.append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![WorkoutMutation {
                mutation: Some(mutation),
            }],
        })
        .unwrap();
        assert_eq!(call.events.len(), before + 1, "a change was refused");
    };
    change(
        &mut call,
        Mutation::CompleteSet(CompleteSetRequest {
            workout_id: id.clone(),
            proposed_set_id: first.id.clone(),
            actual_reps: first.target_reps,
            actual_weight: first.target_weight,
            completed_at_ms: at_ms + 60_000,
        }),
    );
    let next = call
        .account
        .active_workout()
        .unwrap()
        .proposed_sets
        .iter()
        .find(|s| s.exercise == "bench_press" && s.is_working())
        .unwrap()
        .id
        .clone();
    change(
        &mut call,
        Mutation::PlanSets(PlanSetsRequest {
            lifts: Vec::new(),
            workout_id: id.clone(),
            sets: vec![
                SetPlan {
                    proposed_set_id: first.id.clone(),
                    rest_seconds: Some(240),
                    ..Default::default()
                },
                SetPlan {
                    proposed_set_id: next,
                    target_weight: Some(150.0),
                    target_reps: Some(6),
                    rest_seconds: Some(120),
                    amrap: Some(true),
                    tempo: Some("3-1-1".into()),
                    ..Default::default()
                },
            ],
        }),
    );
    change(
        &mut call,
        Mutation::GroupExercises(GroupExercisesRequest {
            workout_id: id.clone(),
            exercises: vec!["bench_press".into(), "barbell_row".into(), "squat".into()],
            rest_seconds: 150,
        }),
    );
    change(
        &mut call,
        Mutation::UngroupExercises(UngroupExercisesRequest {
            workout_id: id.clone(),
            exercises: vec!["squat".into()],
        }),
    );
    change(
        &mut call,
        Mutation::EndWorkout(EndWorkoutRequest {
            workout_id: id,
            ended_at_ms: at_ms + 600_000,
            rating: Some(3),
        }),
    );
    call.events
}

/// Body measurements: two kept, one renamed, measured with the weight,
/// then one no longer kept.
fn record_measures(account: &mut Account, at_ms: i64) -> Vec<Event> {
    let mut call = Call::new(account, at_ms, "golden-measures");
    let waist = call
        .add_body_measure(schlift_core::pb::AddBodyMeasureRequest {
            name: "Waist".into(),
            unit: "cm".into(),
        })
        .unwrap()
        .id;
    let arm = call
        .add_body_measure(schlift_core::pb::AddBodyMeasureRequest {
            name: "Arm".into(),
            unit: "cm".into(),
        })
        .unwrap()
        .id;
    call.edit_body_measure(schlift_core::pb::EditBodyMeasureRequest {
        id: arm.clone(),
        name: "Left arm".into(),
        unit: "cm".into(),
    })
    .unwrap();
    call.record_measurements(schlift_core::pb::RecordMeasurementsRequest {
        measured_at_ms: 0,
        weight_kg: 84.0,
        values: vec![
            schlift_core::pb::BodyMeasureValue {
                id: waist,
                value: 86.5,
            },
            schlift_core::pb::BodyMeasureValue {
                id: arm.clone(),
                value: 38.0,
            },
        ],
    })
    .unwrap();
    call.remove_body_measure(schlift_core::pb::RemoveBodyMeasureRequest { id: arm })
        .unwrap();
    call.events
}

/// The squat done with every rep hit and, `said`, said to be easy.
fn record_squats(account: &mut Account, at_ms: i64, said: bool) -> Vec<Event> {
    use schlift_core::pb::{workout_mutation::Mutation, *};
    let mut call = Call::new(account, at_ms, format!("golden-squats-{at_ms}"));
    let started = call
        .start_workout(StartWorkoutRequest {
            exercises: vec!["squat".into()],
            ..Default::default()
        })
        .unwrap();
    let id = started.id.clone();
    let sets: Vec<Mutation> = started
        .proposed_sets
        .iter()
        .enumerate()
        .map(|(n, set)| {
            Mutation::CompleteSet(CompleteSetRequest {
                workout_id: id.clone(),
                proposed_set_id: set.id.clone(),
                actual_reps: set.target_reps,
                actual_weight: set.target_weight,
                completed_at_ms: at_ms + (n as i64 + 1) * 400_000,
            })
        })
        .collect();
    let ended_at_ms = at_ms + (sets.len() as i64 + 1) * 400_000;
    let answer = Mutation::AnswerLift(AnswerLiftRequest {
        workout_id: id.clone(),
        exercise: "squat".into(),
        answer: LiftAnswer::Easy as i32,
    });
    for mutation in sets.into_iter().chain(said.then_some(answer)) {
        let before = call.events.len();
        call.append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![WorkoutMutation {
                mutation: Some(mutation),
            }],
        })
        .unwrap();
        assert_eq!(call.events.len(), before + 1, "a change was refused");
    }
    call.end_workout(EndWorkoutRequest {
        workout_id: id,
        ended_at_ms,
        rating: Some(3),
    })
    .unwrap();
    call.events
}

/// What `views` reads, and every workout whole (its sets, logs, heart rate)
/// and the templates as stored.
fn views_full(account: &Account) -> Value {
    let view = View::new(account, NOW);
    let workouts: Vec<Value> = account
        .workouts
        .iter()
        .map(|record| {
            let id = record.workout.id.clone();
            json!({
                "workout": view
                    .get_workout(GetWorkoutRequest { workout_id: id.clone() })
                    .unwrap()
                    .to_json(),
                "heart_rate": view
                    .get_workout_heart_rate(GetWorkoutHeartRateRequest { workout_id: id })
                    .unwrap()
                    .to_json(),
            })
        })
        .collect();
    json!({
        "views": views(account),
        "workouts": workouts,
        "templates": account.program.workouts,
        "starting_weights": account.starting_weights,
        "overrides": format!("{:?}", account.overrides),
        "body_weight": view.get_body_weight().to_json(),
        "body_measures": view.get_body_measures().to_json(),
    })
}

/// A workout changed, the change undone, then ended.
fn record_reverted(account: &mut Account, at_ms: i64) -> Vec<Event> {
    use schlift_core::pb::{workout_mutation::Mutation, *};
    let mut call = Call::new(account, at_ms, "golden-reverted");
    let id = call
        .start_workout(StartWorkoutRequest {
            exercises: vec!["squat".into(), "bench_press".into()],
            ..Default::default()
        })
        .unwrap()
        .id;
    let before = call.events.len();
    let change = |mutation| AppendWorkoutMutationsRequest {
        mutations: vec![WorkoutMutation {
            mutation: Some(mutation),
        }],
    };
    call.append_workout_mutations(change(Mutation::AddExercises(AddExercisesRequest {
        workout_id: id.clone(),
        exercises: vec!["barbell_row".into()],
        lifts: Vec::new(),
    })))
    .unwrap();
    let event_ids = call.events[before..].iter().map(|e| e.id.clone()).collect();
    call.revert_change(RevertChangeRequest {
        workout_id: id.clone(),
        event_ids,
        ..Default::default()
    })
    .unwrap();
    call.append_workout_mutations(change(Mutation::EndWorkout(EndWorkoutRequest {
        workout_id: id,
        ended_at_ms: at_ms + 600_000,
        rating: Some(3),
    })))
    .unwrap();
    call.events
}

/// The account counting by small muscles from here on: an exercise of their
/// own made, one of the app's changed, muscle groups made, changed and
/// reordered; and the exercise and a group gone again.
fn record_small_muscles(account: &mut Account, at_ms: i64) -> Vec<Event> {
    use schlift_core::pb::{EditProgramRequest, MuscleGroupsOrdered};
    let first = Event {
        seq: 0,
        id: "golden-small".into(),
        at_ms,
        fact: Fact::MuscleGroupsOrdered(MuscleGroupsOrdered::default()),
    };
    account.apply(&first).unwrap();
    let mut events = vec![first];
    let steps = [
        json!([
            { "set": "exercises[golden_squat]", "value": {
                "name": "Golden Squat", "equipment": "barbell", "trains": { "quads": 1, "glutes": 0.5 } } },
            { "set": "exercises[squat].trains.gluteus_maximus", "value": 1 },
            { "set": "muscle_groups[my_push]", "value": { "name": "Push", "muscles": ["chest", "triceps"] } },
            { "set": "muscle_groups[my_grip]", "value": { "name": "Grip", "muscles": ["flexor_digitorum_profundus"] } },
            { "set": "muscle_groups[back].target", "value": { "low": 12, "high": 18 } },
            { "move": "muscle_groups[my_push]", "before": "muscle_groups[chest]" },
        ]),
        json!([
            { "remove": "exercises[golden_squat]" },
            { "remove": "muscle_groups[my_grip]" },
        ]),
    ];
    for (n, edits) in steps.iter().enumerate() {
        let mut call = Call::new(account, at_ms + n as i64 + 1, format!("golden-small-{n}"));
        let edits_json = edits.as_array().unwrap().iter().map(Value::to_string);
        let request = EditProgramRequest {
            edits_json: edits_json.collect(),
            check: false,
        };
        let answer = call.edit_program(request).unwrap();
        assert!(answer.saved, "{:?}", answer.problems);
        events.append(&mut call.events);
    }
    events
}

/// The history as recorded, then the kinds new since, in a file of their
/// own: the first is JSON no version writes any more, and stays as it is.
/// `GOLDEN=every_fact_since` records the second again after the first.
fn every_fact_events(mode: &str) -> Vec<Event> {
    if mode == "every_fact" {
        write_history(
            &testdata(""),
            "golden_every_fact_events",
            &record_every_fact(),
        );
    }
    let mut events = read_history(&testdata(""), "golden_every_fact_events");
    if mode == "every_fact" || mode == "every_fact_since" {
        let mut account = Account::fold(&events);
        let last = events.last().unwrap();
        let (seq, at_ms) = (last.seq, last.at_ms + DAY);
        let mut since = record_reverted(&mut account, at_ms);
        since.extend(record_small_muscles(&mut account, at_ms + DAY));
        for (n, event) in since.iter_mut().enumerate() {
            event.seq = seq + n as i64 + 1;
        }
        write_history(&testdata(""), "golden_every_fact_since", &since);
    }
    events.append(&mut read_history(&testdata(""), "golden_every_fact_since"));
    events
}

#[test]
fn the_every_fact_history_holds_every_fact() {
    // Every kind (core's stored_events.rs proves the list is complete).
    let events = every_fact_events("");
    let kinds: Vec<String> = events.iter().map(|e| e.fact.name().to_string()).collect();
    for name in Fact::NAMES {
        assert!(
            kinds.iter().any(|k| k == name),
            "no {name} in testdata/golden_every_fact_events or _since"
        );
    }
    // Each folds: none is refused by the account it lands in, but the kinds
    // no version writes any more, which fold as nothing.
    let mut account = Account::default();
    for event in events
        .iter()
        .filter(|e| !matches!(e.fact, Fact::Retired(_)))
    {
        if let Some(refused) = account.replay(event) {
            panic!("{} ({}) is refused: {refused}", event.id, event.fact.name());
        }
    }
}

#[test]
fn the_every_fact_history_folds_to_the_same_account() {
    let mode = std::env::var("GOLDEN").unwrap_or_default();
    let account = Account::fold(&every_fact_events(&mode));
    let seen = views_full(&account);
    let views_path = testdata("golden_every_fact_views.json");
    if mode.starts_with("every_fact") {
        std::fs::write(
            &views_path,
            serde_json::to_string_pretty(&seen).unwrap() + "\n",
        )
        .unwrap();
    }
    let expected: Value =
        serde_json::from_str(&std::fs::read_to_string(&views_path).unwrap()).unwrap();
    let seen: Value = serde_json::from_str(&serde_json::to_string(&seen).unwrap()).unwrap();
    assert!(
        seen == expected,
        "the every-fact history folds differently: GOLDEN=every_fact_views \
         rewrites testdata/golden_every_fact_views.json to see how in the diff"
    );
}
