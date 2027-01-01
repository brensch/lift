//! The switch to small muscles is in each account's own log: an event that
//! says so. Every phone and server reads it there, so all fold the same log
//! to the same account, whenever each heard.
//!
//! These tests are built twice: in `api` an account counts as it did before,
//! and in `api_switched` by small muscles from its first event. Every test's
//! log goes through [`each_reads`] when it ends, so each write path is here
//! by having a test at all.

use super::*;
use schlift_core::events::{ChangeOp, ChangeProposed, ProgramSet};
use schlift_core::gym_stats::{Known, Training};
use schlift_core::program::Measure;
use schlift_core::program::{edit, MuscleDef, Program, ProgramRef, Reps};
use schlift_core::sync::{pack, unpack_raw};

/// Whether the accounts of these tests begin counting by small muscles.
pub fn this() -> bool {
    env!("CARGO_CRATE_NAME") == "api_switched"
}

/// The built-in programme, as these tests' accounts have it.
pub fn builtin() -> ProgramRef {
    if this() {
        Program::builtin_small()
    } else {
        Program::builtin_before()
    }
}

/// The event that says an account counts by small muscles.
pub fn says(at_ms: i64) -> Event {
    Event {
        seq: 0,
        id: Uuid::new_v4().to_string(),
        at_ms,
        fact: Fact::MuscleGroupsOrdered(MuscleGroupsOrdered::default()),
    }
}

/// `log`'s bytes, folded: the account, and the events it had no place for.
fn read(packed: &[u8]) -> (Account, Vec<String>) {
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

/// What a person made of an account, whenever it was told that it counts by
/// small muscles: their programme, groups, weights, workouts and sets.
fn theirs(account: &Account) -> String {
    let mut exercises: Vec<_> = account.program.exercises.to_vec();
    exercises.sort_by(|a, b| a.key.cmp(&b.key));
    let mut program = (*account.program).clone();
    program.exercises = exercises.into();
    let workouts: Vec<_> = account
        .workouts
        .iter()
        .map(|w| (&w.workout, &w.proposed_sets, &w.completed_sets))
        .collect();
    format!(
        "{program:#?} {:#?} {:#?} {:#?} {workouts:#?} {:#?}",
        account.muscle_groups, account.overrides, account.starting_weights, account.settings,
    )
}

/// The log of an account, as every phone, server and older app has it.
pub fn each_reads(log: &[Event]) {
    let packed = pack(log);
    let (account, dropped) = read(&packed);
    // An app from before reads no programme of small muscles: one is written
    // only once the account says it counts so.
    if let Some(event) = log.iter().find(|e| e.fact.holds_small()) {
        let marked = log
            .iter()
            .position(|e| e.fact.marks_small())
            .is_some_and(|at| log[..at].iter().all(|e| !e.fact.holds_small()));
        assert!(marked, "{} before anything says so", event.fact.name());
    }
    assert_eq!(account.program.small(), account.edited_small);
    if account.edited_small {
        return;
    }
    // A phone sends what it did before it heard after the server has said:
    // wherever that lands among its events, it is the same account.
    let at_ms = log.last().map_or(NOW, |e| e.at_ms);
    let told = |at: usize| {
        let mut heard = log.to_vec();
        heard.insert(at, says(at_ms));
        let (account, kept_out) = read(&pack(&heard));
        assert_eq!(kept_out, dropped, "told at {at}");
        account
    };
    let last = theirs(&told(log.len()));
    for at in [0, 1, log.len() / 2, log.len().saturating_sub(1)] {
        let (at, last) = (at.min(log.len()), last.lines());
        let early = theirs(&told(at));
        let apart = early.lines().zip(last.clone()).filter(|(a, b)| a != b);
        let apart: Vec<_> = apart.take(8).collect();
        assert!(
            early.lines().eq(last),
            "told at {at} of {}, not at the end: {apart:#?}",
            log.len()
        );
    }
    if let Ok(dir) = std::env::var("KEPT_LOGS") {
        // For the app released before: scripts/released_reads.sh.
        let test = std::thread::current();
        let name = test.name().unwrap_or("log").replace("::", ".");
        let path = std::path::Path::new(&dir).join(format!("{name}.{}", log.len()));
        std::fs::write(path, packed).expect("the log is kept");
    }
}

/// Another device of the account's: one that has heard it counts by small
/// muscles (`told`), or not yet.
fn device(of: &App, told: bool) -> App {
    let mut app = App::of(false);
    app.now_ms = of.now_ms;
    app.log = of.log.clone();
    app.account = Account::fold(&of.log);
    if told && !app.account.edited_small {
        app.switch();
    }
    app
}

/// An account from before the switch, with a session done.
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

/// What a phone wrote before it heard of the switch, sent after it: every
/// change made there offline lands, and so does every one made meanwhile on
/// a phone that had heard.
#[test]
fn what_a_phone_did_before_it_heard_is_all_there() {
    let old = from_before();
    let mut away = device(&old, false);
    let mut here = device(&old, true);

    let id = start(&mut away, &["squat"]);
    away.now_ms = finish(&mut away, &id, |s| s.target_reps, old.now_ms + 60_000);
    let mut program = (*away.account.program).clone();
    program.defaults.rest_seconds = 200;
    program
        .exercises
        .update("squat", |e| e.settings.reps = Some(Reps::Range(7, 7)));
    program.exercises.update("bench_press", |e| {
        e.weights.insert("triceps".into(), 1.0);
    });
    let mut walrus = program.exercise("barbell_row").unwrap().clone();
    walrus.key = "walrus_row".into();
    walrus.name = "Walrus Row".into();
    walrus.short_name = "Walrus".into();
    walrus.builtin = false;
    program.exercises.push(walrus);
    let chest = program.muscles.iter().position(|m| m.key == "chest");
    program.muscles[chest.unwrap()].tracked = false;
    let out = away.call().set_program(SetProgramRequest {
        program_json: program.to_json(),
        ..Default::default()
    });
    let problems = out.unwrap().problems;
    assert!(problems.iter().all(|p| !p.error), "{problems:?}");

    let edit = |edit: serde_json::Value| edit.to_string();
    let saved = here.call().edit_program(EditProgramRequest {
        edits_json: vec![
            edit(serde_json::json!({ "set": "exercises[deadlift].settings.reps", "value": 3 })),
            edit(serde_json::json!({ "set": "exercises[squat].trains.gluteus_maximus", "value": 0.5 })),
            edit(serde_json::json!({ "set": "muscle_groups[my_grip]",
                "value": { "name": "Grip", "muscles": ["flexor_digitorum_profundus"] } })),
        ],
        check: false,
    });
    assert!(saved.unwrap().saved);

    // The server's order: what it had been told first.
    let mut server = device(&here, true);
    let late = away.log[old.log.len()..].to_vec();
    for event in &late {
        assert_eq!(server.account.replay(event), None, "{}", event.fact.name());
    }
    server.log.extend(late);
    let account = &server.account;
    let reps = |key: &str| account.program.exercise(key).unwrap().settings.reps;
    assert_eq!(account.program.defaults.rest_seconds, 200);
    assert_eq!(account.workouts.len(), 2);
    assert_eq!(reps("squat"), Some(Reps::Range(7, 7)));
    assert_eq!(reps("deadlift"), Some(Reps::One(3)));
    let trains = |key: &str| &account.program.exercise(key).unwrap().trains;
    assert!((trains("squat")["gluteus_maximus"] - 0.5).abs() < f32::EPSILON);
    assert!((trains("bench_press")["triceps_long"] - 1.0).abs() < f32::EPSILON);
    assert!(account.program.knows("walrus_row"));
    assert!(!account.muscle_groups.get("chest").unwrap().on_home);
    assert!(account.muscle_groups.get("my_grip").is_some());
}

/// No programme of small muscles is recorded for an account that doesn't
/// count by them: not set whole, not by an edit,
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
    let page = |on: bool| {
        let mut log = log.clone();
        if on {
            log.push(says(NOW + 4 * WEEK + DAY / 2));
        }
        let (account, dropped) = read(&pack(&log));
        assert!(dropped.is_empty(), "{dropped:?}");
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

/// Changes sent before the switch and answered after it, with the programme
/// changed in between: each can be accepted and does what it says.
#[test]
fn a_change_sent_before_the_switch_is_answered_after() {
    let mut from = from_before();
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

    let mut to = device(&from, true);
    for id in [&whole, &edits, &weight] {
        for app in [&from, &to] {
            let change = waiting(app, id);
            assert_eq!(
                (change.problem, change.program_moved),
                (String::new(), false)
            );
        }
    }
    sets_rest(&mut to, 200);
    assert!(waiting(&to, &whole).program_moved);
    assert!(!waiting(&to, &edits).program_moved);
    // Put back as it was, it's what the change was made against again.
    sets_rest(&mut to, started);
    assert!(!waiting(&to, &whole).program_moved);
    sets_rest(&mut to, 210);
    let reps_of = |app: &App, key: &str| plan(app, key).rep_low;
    answer(&mut to, &edits);
    assert_eq!(reps_of(&to, "barbell_row"), 9);
    assert_eq!(to.account.program.defaults.rest_seconds, 210);
    answer(&mut to, &weight);
    assert_eq!(to.account.body_weights.len(), 1);
    // The whole programme is the one that was sent.
    answer(&mut to, &whole);
    assert_eq!(reps_of(&to, "squat"), 7);
    assert_eq!(to.account.program.defaults.rest_seconds, started);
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
/// read by every phone ([`each_reads`]): a new one has to be as well.
#[test]
fn every_write_is_tried_over_the_switch() {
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
