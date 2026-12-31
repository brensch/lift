//! One build reading what another wrote. A phone and the server are seldom
//! the same build, and a server may go back to the one before: whatever is
//! recorded by a build that counts by small muscles, or by one that doesn't
//! yet, must be read by both, and by the app released before either.
//!
//! These tests are built twice: `api` is this build, and `api_switched` one
//! whose `SMALL_MUSCLES` is on, with accounts nothing marked. Every test's
//! log goes through [`each_reads`] when it ends, so each write path is here
//! by having a test at all.

use std::cell::RefCell;

use super::*;
use schlift_core::events::{wire, ChangeOp, ChangeProposed, ProgramSet};
use schlift_core::gym_stats::{Known, Training};
use schlift_core::program::{edit, small_muscles, MuscleDef, Program, ProgramRef, SMALL_MUSCLES};
use schlift_core::program::{BuiltWith, Measure};
use schlift_core::sync::{pack, unpack_raw};

/// Whether the build these tests are of counts by small muscles.
pub fn this() -> bool {
    SMALL_MUSCLES || env!("CARGO_CRATE_NAME") == "api_switched"
}

thread_local! {
    static BEING: RefCell<Option<BuiltWith>> = const { RefCell::new(None) };
}

/// This test's thread is the build with small muscles `on` until told
/// otherwise: whichever of its phones is in hand.
pub fn be(on: bool) {
    BEING.with(|being| {
        // One at a time: each puts back what was before it.
        drop(being.borrow_mut().take());
        *being.borrow_mut() = Some(BuiltWith::small_muscles(on));
    });
}

/// `log`'s bytes, folded by a build with small muscles `on`: the account,
/// and the events it had no place for.
fn read_by(on: bool, packed: &[u8]) -> (Account, Vec<String>) {
    let _build = BuiltWith::small_muscles(on);
    let events = unpack_raw(packed).expect("the batch is read whole");
    let mut account = Account::default();
    let mut dropped = Vec::new();
    for (_, event) in &events {
        if let Some(why) = account.replay(event) {
            dropped.push(format!("{} {}: {why}", event.fact.name(), event.id));
        }
    }
    (account, dropped)
}

/// Two builds' folds of an account that says it counts by small muscles are
/// the same account. (The last programme from before is kept as each had it:
/// only its muscles are read.)
fn assert_same(one: &Account, other: &Account) {
    let lines = |account: &Account| {
        let account = Account {
            program_before: None,
            ..account.clone()
        };
        format!("{account:#?}")
    };
    let (one, other) = (lines(one), lines(other));
    let apart = one.lines().zip(other.lines()).enumerate();
    let apart: Vec<_> = apart.filter(|(_, (a, b))| a != b).take(8).collect();
    assert!(one == other, "the two builds read it otherwise: {apart:#?}");
}

/// `account` once the event that says it counts by small muscles is in.
fn told(on: bool, mut account: Account) -> Account {
    let _build = BuiltWith::small_muscles(on);
    let says = Event {
        seq: i64::MAX,
        id: "says".into(),
        at_ms: 0,
        fact: Fact::MuscleGroupsOrdered(MuscleGroupsOrdered::default()),
    };
    account.apply(&says).expect("it is taken");
    account
}

/// The log of an account, read by every build there is: `log[from..]` is what
/// this test's build wrote.
pub fn each_reads(log: &[Event], from: usize) {
    let packed = pack(log);
    let (before, dropped_before) = read_by(false, &packed);
    let (after, dropped_after) = read_by(true, &packed);
    assert_eq!(
        dropped_before, dropped_after,
        "one build drops what another takes"
    );
    // An app from before either reads no programme of small muscles: one is
    // written only where every app reads it.
    if let Some(event) = log.iter().find(|e| e.fact.holds_small()) {
        let marked = log
            .iter()
            .position(|e| e.fact.marks_small())
            .is_some_and(|at| log[..at].iter().all(|e| !e.fact.holds_small()));
        assert!(marked, "{} before anything says so", event.fact.name());
    }
    if before.edited_small {
        assert_same(&before, &after);
        return;
    }
    assert!(
        !small_muscles() || log.len() == from,
        "written by a build that counts by small muscles, and nothing says so"
    );
    assert_same(&told(false, before), &told(true, after));
    if let Ok(dir) = std::env::var("KEPT_LOGS") {
        // For the app released before either: scripts/released_reads.sh.
        let test = std::thread::current();
        let name = test.name().unwrap_or("log").replace("::", ".");
        let path = std::path::Path::new(&dir).join(format!("{name}.{}", log.len()));
        std::fs::write(path, packed).expect("the log is kept");
    }
}

/// Every kind there is, and the history every view is checked on: folded the
/// same way by both.
#[test]
fn every_kind_is_read_by_both() {
    let stored = include_bytes!("../testdata/stored_events.pb");
    let events = wire::split(stored).map(|bytes| wire::decode(bytes.unwrap()).unwrap());
    let events: Vec<Event> = events.collect();
    let packed = pack(&events);
    let (before, dropped_before) = read_by(false, &packed);
    let (after, dropped_after) = read_by(true, &packed);
    assert_eq!(dropped_before, dropped_after);
    assert!(before.edited_small);
    assert_same(&before, &after);
}

/// Another device of the account's, of a build with small muscles `on`.
fn device(of: &App, on: bool) -> App {
    let mut app = App::of(on);
    app.account = Account::fold(&of.log);
    app.now_ms = of.now_ms;
    app.log = of.log.clone();
    app.written_before = app.log.len();
    app
}

/// An account of the build before, with a session done.
fn from_before() -> App {
    let mut app = App::of(false);
    onboard(&mut app, WeightUnit::Lb);
    let first = start(&mut app, &STRONGLIFTS_A);
    app.now_ms = finish(&mut app, &first, |s| s.target_reps, NOW + 60_000);
    app
}

fn sets_rest(app: &mut App, seconds: i32) {
    let mut program = (*app.account.program).clone();
    program.defaults.rest_seconds = seconds;
    let out = app
        .call()
        .set_program(SetProgramRequest {
            program_json: program.to_json(),
            ..Default::default()
        })
        .unwrap();
    assert!(out.problems.iter().all(|p| !p.error), "{:?}", out.problems);
}

/// After the switch, a phone of the build before (or a server gone back to
/// it) goes on with what the new one wrote, and the new one with what it
/// writes: no workout, no weight and no programme is lost on the way.
#[test]
fn a_switch_can_be_gone_back_on() {
    let old = from_before();
    let mut new = device(&old, true);
    assert!(new.account.program.small() && !new.account.edited_small);
    let saved = new
        .call()
        .save_template(SaveTemplateRequest {
            template: Some(WorkoutTemplate {
                name: "Carries".into(),
                exercises: vec!["goblet_carry".into(), "squat".into()],
                in_rotation: true,
                ..Default::default()
            }),
        })
        .unwrap();
    let carries = saved.template.unwrap().id;
    new.call()
        .set_override(SetOverrideRequest {
            exercise: "goblet_carry".into(),
            weight: 40.0,
            reps: 20,
            sets: None,
        })
        .unwrap();
    assert!(
        new.log[old.log.len()].fact.marks_small(),
        "it says so first"
    );
    new.now_ms += DAY;
    let done = start(&mut new, &["goblet_carry", "squat"]);
    let from = new.now_ms + 60_000;
    new.now_ms = finish(&mut new, &done, |s| s.target_reps, from);

    let mut back = device(&new, false);
    assert_same(&back.account, &new.account);
    assert!(back.account.program.workout(&carries).is_some());
    assert_eq!(back.account.workouts.len(), 2);
    sets_rest(&mut back, 200);

    let again = device(&back, true);
    assert_eq!(again.account.program.defaults.rest_seconds, 200);
    assert!(again.account.program.workout(&carries).is_some());
    assert_eq!(again.account.workouts.len(), 2);
    assert_eq!(again.account.overrides.len(), back.account.overrides.len());
}

/// Until every app reads small muscles, no programme of them is recorded
/// for an account that doesn't count by them: not set whole, not by an edit,
/// not sent to it. What it should be is said in the account's own words.
#[test]
fn a_programme_too_new_is_refused() {
    let mut app = App::of(false);
    onboard(&mut app, WeightUnit::Lb);
    let logged = app.log.len();
    let new = Program::builtin_small();
    let out = app
        .call()
        .set_program(SetProgramRequest {
            program_json: new.to_json(),
            ..Default::default()
        })
        .unwrap();
    let said = |problems: &[ProgramProblem]| {
        let wrong = problems.iter().find(|p| p.error).expect("refused");
        assert_eq!(wrong.path, "schema");
        assert!(
            wrong.message.contains("schlift.program/v2"),
            "{}",
            wrong.message
        );
    };
    said(&out.problems);
    let checked = app.view().validate_program(ValidateProgramRequest {
        program_json: new.to_json(),
    });
    said(&checked.unwrap().problems);
    let garbled = new.to_json().replace("program/v3", "program/v9");
    let checked = app.view().validate_program(ValidateProgramRequest {
        program_json: garbled,
    });
    said(&checked.unwrap().problems);

    let schema = serde_json::json!({ "set": "schema", "value": "schlift.program/v3" });
    let whole = |edits: Vec<serde_json::Value>| ChangeProposed {
        ops: vec![ChangeOp::SetProgram {
            program: new.clone(),
            edits,
            note: String::new(),
        }],
        from: "person:me".into(),
        ..Default::default()
    };
    for edits in [vec![], vec![schema]] {
        let sent = app.call().propose_change(whole(edits.clone()), "");
        assert!(sent.is_err(), "{edits:?}");
        assert!(app.account.too_new_for(&Fact::ChangeProposed(whole(edits))));
    }
    assert_eq!(app.log.len(), logged, "nothing recorded");
}

/// Weeks trained before the switch are met after it, and so is all they
/// earned: whatever groups the person had, on any mix of workouts done here
/// and brought in.
#[test]
fn weeks_in_a_row_outlast_the_switch() {
    let mut own = (*Program::builtin_before()).clone();
    let grip = MuscleDef {
        key: "grip".into(),
        name: "Grip".into(),
        short_name: "Grip".into(),
        tracked: true,
        ..own.muscles[0].clone()
    };
    own.muscles.push(grip);
    let lifts: Vec<String> = own
        .muscles
        .iter()
        .filter(|m| m.tracked && m.key != "grip")
        .map(|m| {
            let best = own
                .exercises
                .iter()
                .find(|e| e.weights.get(&m.key) == Some(&1.0) && e.measure == Measure::Reps);
            best.expect("a lift for each group").key.clone()
        })
        .collect();
    // Brought in before they made it, and it was never trained: only what a
    // week was trained under says it was met.
    let made = Event {
        seq: 1,
        id: "own".into(),
        at_ms: 1,
        fact: Fact::ProgramSet(ProgramSet {
            program: ProgramRef::new(own.clone()),
            author: "app".into(),
            note: String::new(),
        }),
    };
    let mut log = Vec::new();
    const WEEK: i64 = 7 * DAY;
    for week in 0..5 {
        let at_ms = NOW + week * WEEK;
        let id = format!("w{week}");
        let set = |n: usize| (format!("{id}-{n}"), &lifts[n / 10]);
        let sets = (0..lifts.len() * 10).map(set);
        let decision = |exercise: &String| ExerciseDecision {
            exercise: exercise.clone(),
            sets: 10,
            reps: 8,
            weight: 50.0,
            rep_low: 8,
            rep_high: 8,
            ..Default::default()
        };
        let proposed: Vec<ProposedSet> = sets
            .clone()
            .map(|(id_of, exercise)| ProposedSet {
                id: id_of,
                workout_id: id.clone(),
                exercise: exercise.clone(),
                target_reps: 8,
                target_weight: 50.0,
                ..Default::default()
            })
            .collect();
        let completed: Vec<CompletedSet> = proposed
            .iter()
            .enumerate()
            .map(|(n, set)| CompletedSet {
                id: format!("{}-done", set.id),
                workout_id: id.clone(),
                proposed_set_id: set.id.clone(),
                actual_reps: 8,
                actual_weight: 50.0,
                ended_at_ms: at_ms + n as i64 * 60_000,
                ..Default::default()
            })
            .collect();
        if week == 0 {
            log.push(Event {
                seq: 0,
                id: format!("in-{id}"),
                at_ms,
                fact: Fact::HistoryImported(HistoryImported {
                    workouts: vec![ImportedWorkout {
                        workout: Some(Workout {
                            id: id.clone(),
                            started_at_ms: at_ms,
                            ended_at_ms: at_ms + DAY / 2,
                            ..Default::default()
                        }),
                        proposed_sets: proposed,
                        completed_sets: completed,
                        ..Default::default()
                    }],
                    ..Default::default()
                }),
            });
            log.push(made.clone());
            continue;
        }
        let program = ProgramRef::new(own.clone());
        let mut account = Account::fold(&log);
        account.program = program;
        let mut call = Call::new(&mut account, at_ms, id.clone());
        call.start_workout(StartWorkoutRequest {
            exercises: lifts.clone(),
            ..Default::default()
        })
        .unwrap();
        let mut started = call.events.remove(0);
        if let Fact::WorkoutStarted(fact) = &mut started.fact {
            fact.decisions = lifts.iter().map(decision).collect();
        }
        log.push(started);
        let now = Account::fold(&log);
        let sets = now.workout(&id).expect("started").proposed_sets.clone();
        for (n, set) in sets.iter().enumerate() {
            let done = CompletedSet {
                id: format!("{}-done", set.id),
                ..completed[n].clone()
            };
            log.push(Event {
                seq: 0,
                id: done.id.clone(),
                at_ms: done.ended_at_ms,
                fact: Fact::SetCompleted(SetCompleted {
                    workout_id: id.clone(),
                    proposed_set_id: set.id.clone(),
                    actual_reps: 8,
                    actual_weight: 50.0,
                    completed_at_ms: done.ended_at_ms,
                }),
            });
        }
        log.push(Event {
            seq: 0,
            id: format!("end-{id}"),
            at_ms: at_ms + DAY / 2,
            fact: Fact::WorkoutEnded(WorkoutEnded {
                workout_id: id.clone(),
                ended_at_ms: at_ms + DAY / 2,
                ..Default::default()
            }),
        });
    }
    let packed = pack(&log);
    let page = |on: bool| {
        let (account, dropped) = read_by(on, &packed);
        assert!(dropped.is_empty(), "{dropped:?}");
        let _build = BuiltWith::small_muscles(on);
        let training = Training::new(&account, NOW + 4 * WEEK + DAY, 0);
        let page = training.page(&Known::default());
        let earned = page.achievements.iter().filter(|a| a.earned_at_ms > 0);
        let earned: Vec<(String, i64)> = earned.map(|a| (a.key.clone(), a.earned_at_ms)).collect();
        (page.muscle_streak_weeks, earned, page.recent_muscle_weeks)
    };
    let before = page(false);
    assert_eq!(before.0, 5);
    assert!(before.1.iter().any(|(key, _)| key == "streaker"));
    let after = page(true);
    assert_eq!(after.0, 5, "the weeks in a row");
    assert_eq!(before.2, after.2);
    for won in &before.1 {
        assert!(after.1.contains(won), "{won:?}: {:?}", after.1);
    }
}

/// A change with `ops`, sent by the person's assistant.
fn send(app: &mut App, ops: Vec<ChangeOp>) -> String {
    let proposed = ChangeProposed {
        ops,
        // Each by another: one of the same sender's waits for the last.
        from: format!("person:{}", app.log.len()),
        ..Default::default()
    };
    app.now_ms += 1_000;
    app.call().propose_change(proposed, "").unwrap()
}

/// The programme as it is with `edits` made: whole, or as those edits.
fn programme(app: &App, edits: serde_json::Value, whole: bool) -> ChangeOp {
    let edits = vec![edits];
    let program = &app.account.program;
    let made = serde_json::from_value(edit::apply(program, &edits).unwrap()).unwrap();
    ChangeOp::SetProgram {
        program: ProgramRef::new(made),
        edits: if whole { Vec::new() } else { edits },
        note: String::new(),
    }
}

fn answer(app: &mut App, id: &str) {
    app.now_ms += 1_000;
    app.call()
        .answer_change(AnswerChangeRequest {
            change_id: id.into(),
            accept: true,
            ..Default::default()
        })
        .unwrap();
}

fn waiting(app: &App, id: &str) -> Change {
    let changes = app.view().get_changes().changes;
    changes.into_iter().find(|c| c.id == id).unwrap()
}

/// Changes sent in one build and answered in the other, over the switch
/// (`forward`) and back over it, with the programme changed in between: each
/// can be accepted, does what it says, and both builds say the same of it.
fn answered_over_the_switch(forward: bool) {
    let mut from = from_before();
    if !forward {
        from = device(&from, true);
        sets_rest(&mut from, 150);
        assert!(from.account.edited_small);
    }
    let reps = serde_json::json!({ "set": "exercises[squat].settings.reps", "value": 7 });
    let whole = programme(&from, reps.clone(), true);
    let whole = send(&mut from, vec![whole]);
    let row = serde_json::json!({ "set": "exercises[barbell_row].settings.reps", "value": 9 });
    let edits = programme(&from, row, false);
    let edits = send(&mut from, vec![edits]);
    let weight = ChangeOp::BodyWeight {
        weight_kg: 80.0,
        measured_at_ms: 0,
    };
    let weight = send(&mut from, vec![weight]);
    let started = from.account.program.defaults.rest_seconds;

    let mut to = device(&from, !forward);
    to = device(&to, forward);
    for id in [&whole, &edits, &weight] {
        let (then, now) = (waiting(&from, id), waiting(&to, id));
        assert_eq!((then.problem, then.program_moved), (String::new(), false));
        assert_eq!((now.problem, now.program_moved), (String::new(), false));
    }
    // Theirs changes, and a build that hears of it only now says so too.
    sets_rest(&mut to, 200);
    let back = device(&to, !forward);
    for app in [&to, &back] {
        assert!(waiting(app, &whole).program_moved);
        assert!(!waiting(app, &edits).program_moved);
    }
    // Put back as it was, it's what the change was made against again.
    sets_rest(&mut to, started);
    let back = device(&to, !forward);
    for app in [&to, &back] {
        assert!(!waiting(app, &whole).program_moved);
    }
    sets_rest(&mut to, 210);
    let reps_of = |app: &App, key: &str| plan(app, key).rep_low;
    answer(&mut to, &edits);
    assert_eq!(reps_of(&to, "barbell_row"), 9);
    assert_eq!(to.account.program.defaults.rest_seconds, 210);
    answer(&mut to, &weight);
    assert_eq!(to.account.body_weights.len(), 1);
    // The whole programme is the one that was sent, answered by the other.
    let mut last = device(&to, !forward);
    answer(&mut last, &whole);
    assert_eq!(reps_of(&last, "squat"), 7);
    assert_eq!(last.account.program.defaults.rest_seconds, started);
    assert_same(&device(&last, true).account, &device(&last, false).account);
}

#[test]
fn a_change_sent_before_the_switch_is_answered_after() {
    answered_over_the_switch(true);
}

#[test]
fn a_change_sent_after_the_switch_is_answered_by_the_build_before() {
    answered_over_the_switch(false);
}

/// Edits to a muscle as they were, waiting over the switch, can't be made: the
/// person is told why in plain words, and the app may say it in its own.
#[test]
fn a_waiting_edit_to_a_muscle_says_why_it_cant_be_made() {
    let mut old = from_before();
    let edits = vec![serde_json::json!({ "set": "muscles[chest].tracked", "value": false })];
    let mut program = (*old.account.program).clone();
    program.muscles[0].tracked = false;
    let proposed = ChangeProposed {
        ops: vec![ChangeOp::SetProgram {
            program: ProgramRef::new(program),
            edits,
            note: String::new(),
        }],
        from: "person:me".into(),
        ..Default::default()
    };
    old.call().propose_change(proposed, "").unwrap();
    let of = |app: &App| app.view().get_changes().changes[0].clone();
    assert_eq!(of(&old).problem, "");
    let now = of(&device(&old, true));
    assert_eq!(now.problem_code, "old_muscles");
    assert_eq!(
        now.problem,
        "It was made before each muscle was counted on its own. Ask for it again"
    );
}

/// However much is sent to look for, only the first of it is.
#[test]
fn a_long_search_is_its_first_words() {
    let app = App::new();
    let found = |query: String| {
        app.view()
            .search_exercises(SearchExercisesRequest {
                query,
                ..Default::default()
            })
            .unwrap()
            .keys
    };
    let few = "incline ".repeat(12);
    let long = few.clone() + &"zzyzx ".repeat(5_000);
    assert!(!found(few.clone()).is_empty());
    assert_eq!(found(long.clone()), found(few));
    let meant =
        |said: &str| schlift_core::program::search::exercise_meant(&app.account.program, said);
    assert!(meant("squatt").is_some());
    assert_eq!(meant(&("zzyzx ".repeat(12) + "squat")), None);
}

/// Every write an app can call is made by a test here, so what it records is
/// read by every build ([`each_reads`]): a new one has to be as well.
#[test]
fn every_write_is_read_by_both() {
    let api = include_str!("../../src/api.rs");
    let (_, writes) = api.split_once("        writes {\n").expect("the writes");
    let (writes, _) = writes.split_once('}').expect("their end");
    let calls: Vec<&str> = writes
        .lines()
        .filter_map(|line| line.split_once("=> ")?.1.strip_suffix(','))
        .collect();
    assert!(calls.len() > 20);
    let mut tests = String::new();
    let mut folders = vec![std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/api")];
    while let Some(folder) = folders.pop() {
        for entry in std::fs::read_dir(folder).expect("the tests are read") {
            let path = entry.expect("an entry").path();
            if path.is_dir() {
                folders.push(path);
            } else {
                tests += &std::fs::read_to_string(path).expect("a test is read");
            }
        }
    }
    let missing: Vec<&&str> = calls
        .iter()
        .filter(|call| !tests.contains(&format!(".{call}(")))
        .collect();
    assert!(missing.is_empty(), "no test in tests/api calls {missing:?}");
}

/// Another app's export with a lift no one has: the lift, and the workouts
/// done with it, are in the account whichever build reads it.
#[test]
fn an_export_brought_in_is_read_by_both() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let csv = "Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds\n\
               2026-11-02 10:00:00,\"Push\",45m,\"Bench Press (Barbell)\",1,185,5,0,0\n\
               2026-11-02 10:00:00,\"Push\",45m,\"Walrus Press\",1,50,8,0,0\n";
    let preview = app
        .view()
        .preview_import(PreviewImportRequest {
            csv: csv.into(),
            ..Default::default()
        })
        .unwrap();
    let new = |e: &&ImportedExercise| e.exercise.is_empty();
    let walrus = preview.exercises.iter().find(new).expect("one of its own");
    let walrus = walrus.draft.clone().unwrap();
    let named = |e: &ImportedExercise| {
        let key = Some(&e.exercise).filter(|key| !key.is_empty());
        (e.name.clone(), key.unwrap_or(&walrus.key).clone())
    };
    let done = app
        .call()
        .import_file(ImportFileRequest {
            csv: csv.into(),
            exercises: preview.exercises.iter().map(named).collect(),
            new_exercises: vec![walrus.clone()],
            ..Default::default()
        })
        .unwrap();
    assert_eq!(done.workouts, 1);
    assert!(app.account.program.knows(&walrus.key));
}

/// A carry added to a workout started with nothing in it is laid out as one
/// the workout started with: it is of the same programme.
#[test]
fn a_workout_started_empty_is_of_small_muscles_too() {
    let sets_of = |first: &[&str], added: &[&str]| {
        let mut app = App::of(true);
        onboard(&mut app, WeightUnit::Lb);
        let started = app.call().start_workout(StartWorkoutRequest {
            exercises: first.iter().map(|key| key.to_string()).collect(),
            ..Default::default()
        });
        let id = started.unwrap().workout.unwrap().id;
        let add = AddExercisesRequest {
            workout_id: id.clone(),
            exercises: added.iter().map(|key| key.to_string()).collect(),
            ..Default::default()
        };
        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![WorkoutMutation {
                    mutation: Some(workout_mutation::Mutation::AddExercises(add)),
                }],
            })
            .unwrap();
        let workout = app.account.workout(&id).unwrap();
        assert!(workout.program.small());
        let carries = workout.proposed_sets.iter();
        let carries = carries.filter(|s| s.exercise == "goblet_carry");
        carries
            .map(|s| (s.target_reps, s.target_weight.to_bits(), s.calibration))
            .collect::<Vec<_>>()
    };
    let with_others = sets_of(&["squat"], &["goblet_carry"]);
    assert!(!with_others.is_empty());
    assert_eq!(sets_of(&[], &["goblet_carry"]), with_others);
}
