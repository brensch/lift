//! Exports, and bringing one back in.

use super::*;
use schlift_core::pb::{
    workout_mutation::Mutation, AppendWorkoutMutationsRequest, CompleteSetRequest, WorkoutMutation,
};
use schlift_core::projection::{ACCOUNT_SCHEMA, READABLE_TABLES, WORKOUT_SCHEMA};

#[test]
fn an_export_opens_as_the_same_account() {
    let mut store = Store::open(&temp("x"), U1, "una").unwrap();
    let home = onboard(&mut store);
    let started = start(&mut store, &home.templates[0].id);
    heart_rate(&mut store, &started.id, &[1_000, 2_000, 3_000], 2_005_000);
    end(&mut store, &started.id, 2_006_000);
    let dest = temp("export");
    store.export(&dest).unwrap();
    assert_eq!(file_owner(&dest).unwrap(), (U1.into(), "una".into()));
    let readable = |path: &Path| {
        let exported = Connection::open(path).unwrap();
        let samples: i64 = exported
            .query_row(
                "SELECT COUNT(*) FROM workout_heart_rate_samples WHERE workout_id = ?",
                [&started.id],
                |r| r.get(0),
            )
            .unwrap();
        assert_eq!(samples, 3, "the export has the readable tables");
        let in_rotation: i64 = exported
            .query_row(
                "SELECT in_rotation FROM workout_templates WHERE id = ?",
                [&home.templates[0].id],
                |r| r.get(0),
            )
            .unwrap();
        assert_eq!(in_rotation, i64::from(home.templates[0].in_rotation));
    };
    readable(&dest);
    let reopened = Store::open(&dest, U1, "").unwrap();
    assert_eq!(reopened.account, store.account);

    // An account opened from an export exports again.
    let again = temp("export-again");
    reopened.export(&again).unwrap();
    readable(&again);
}

/// A step of finding a lift's weight, done at a later time than the step
/// after it (a clock put back between them), is settled twice: two sets of
/// the workout have one id. Both are in the export.
#[test]
fn a_workout_with_two_sets_of_one_id_exports() {
    let mut store = Store::open(&temp("twins"), U1, "una").unwrap();
    let home = onboard(&mut store);
    let id = start(&mut store, &home.templates[0].id).id;
    let sets = |store: &Store| store.account.workout(&id).unwrap().proposed_sets.clone();
    let undone = |store: &Store, lift: &str| {
        let w = store.account.workout(&id).unwrap();
        let done = |s: &str| w.completed_sets.iter().any(|c| c.proposed_set_id == s);
        let mut sets = w.proposed_sets.iter();
        sets.find(|s| (s.exercise == lift) && !s.warmup && !done(&s.id))
            .unwrap()
            .clone()
    };
    let mut lifts: Vec<String> = sets(&store).into_iter().map(|s| s.exercise).collect();
    lifts.dedup();
    let done_at = |store: &mut Store, lift: &str, at: i64| {
        let set = undone(store, lift);
        let request = CompleteSetRequest {
            workout_id: id.clone(),
            proposed_set_id: set.id,
            actual_reps: set.target_reps,
            actual_weight: set.target_weight,
            completed_at_ms: at,
        };
        let request = AppendWorkoutMutationsRequest {
            mutations: vec![WorkoutMutation {
                mutation: Some(Mutation::CompleteSet(request)),
            }],
        };
        store
            .call("AppendWorkoutMutations", &request.encode_to_vec(), at)
            .unwrap();
    };
    done_at(&mut store, &lifts[0], 2_900_000);
    done_at(&mut store, &lifts[1], 2_100_000);
    done_at(&mut store, &lifts[0], 2_200_000);
    done_at(&mut store, &lifts[2], 2_300_000);
    let ids: Vec<String> = sets(&store).into_iter().map(|s| s.id).collect();
    let distinct: std::collections::BTreeSet<&String> = ids.iter().collect();
    assert_eq!(ids.len(), distinct.len() + 1, "the workout has twins");

    let dest = temp("twins-export");
    store.export(&dest).unwrap();
    let rows: i64 = Connection::open(&dest)
        .unwrap()
        .query_row("SELECT COUNT(*) FROM proposed_sets", [], |r| r.get(0))
        .unwrap();
    assert_eq!(rows, ids.len() as i64);
    assert_eq!(Store::open(&dest, U1, "").unwrap().account, store.account);
}

#[test]
fn an_export_from_an_older_build_exports_again() {
    let path = temp("older");
    let mut store = Store::open(&path, U1, "una").unwrap();
    let home = onboard(&mut store);
    let started = start(&mut store, &home.templates[0].id);
    end(&mut store, &started.id, 2_006_000);
    drop(store);
    // An older build's export: the readable tables without the columns
    // added since.
    Connection::open(&path)
        .unwrap()
        .execute_batch(
            "CREATE TABLE completed_sets (user_id TEXT, id TEXT, PRIMARY KEY (user_id, id));
                 CREATE TABLE workout_templates (id TEXT PRIMARY KEY, user_id TEXT);",
        )
        .unwrap();
    let reopened = Store::open(&path, U1, "").unwrap();
    let dest = temp("older-export");
    reopened.export(&dest).unwrap();
    let templates: i64 = Connection::open(&dest)
        .unwrap()
        .query_row("SELECT COUNT(*) FROM workout_templates", [], |r| r.get(0))
        .unwrap();
    assert_eq!(templates, home.templates.len() as i64);
}

#[test]
fn readable_tables_names_every_exported_table() {
    let conn = Connection::open_in_memory().unwrap();
    conn.execute_batch(&format!("{WORKOUT_SCHEMA}{ACCOUNT_SCHEMA}"))
        .unwrap();
    let mut created: Vec<String> = conn
        .prepare("SELECT name FROM sqlite_master WHERE type = 'table'")
        .unwrap()
        .query_map([], |r| r.get(0))
        .unwrap()
        .collect::<Result<_, _>>()
        .unwrap();
    created.sort();
    let mut listed: Vec<String> = READABLE_TABLES.iter().map(|t| t.to_string()).collect();
    listed.sort();
    assert_eq!(created, listed);
}

/// An import only ever adds: an export brought in again adds nothing,
/// an older one after newer events removes nothing, and the server,
/// skipping what it holds, ends with each event once.
#[test]
fn an_import_only_adds_and_never_twice() {
    let mut server = Vec::new();
    let mut phone = Store::open(&temp("import-phone"), U1, "una").unwrap();
    let home = onboard(&mut phone);
    settings(&mut phone, 2);
    sync(&mut phone, &mut server);
    let older = temp("import-older");
    phone.export(&older).unwrap();
    let started = start(&mut phone, &home.templates[0].id);
    end(&mut phone, &started.id, 2_100);
    sync(&mut phone, &mut server);
    // One more, not yet sent.
    settings(&mut phone, 1);
    let newer = temp("import-newer");
    phone.export(&newer).unwrap();
    let state = |store: &Store| (store.placed().unwrap(), store.pending().unwrap());
    let before = (state(&phone), phone.account.clone());
    let recorded = before.0 .0.len() + before.0 .1.len();

    for file in [&newer, &newer, &older] {
        assert_eq!(phone.import(file, 9_000_000).unwrap(), 0, "it has them all");
    }
    assert_eq!((state(&phone), phone.account.clone()), before);

    // A phone that lost its copy: the older export, then the newer, then
    // the newer again.
    let mut fresh = Store::open(&temp("import-fresh"), U1, "").unwrap();
    assert_eq!(fresh.import(&older, 9_000_000).unwrap(), SAID + 3);
    assert_eq!(
        fresh.import(&newer, 9_000_000).unwrap(),
        recorded - SAID - 3
    );
    assert_eq!(fresh.import(&newer, 9_000_000).unwrap(), 0);
    assert_eq!(fresh.import(&older, 9_000_000).unwrap(), 0);
    assert_eq!(fresh.account, phone.account);

    sync(&mut fresh, &mut server);
    sync(&mut phone, &mut server);
    assert_eq!(server.len(), recorded, "each event once");
    for store in [&phone, &fresh] {
        assert_eq!(
            store.confirmed_account(),
            &Account::fold_without_heart_rate(&server)
        );
        assert!(store.pending().unwrap().is_empty());
        assert_eq!(store.account, Account::fold_without_heart_rate(&server));
    }
}

/// An older export brought in once its events are folded into the base
/// (where no ids are kept): no workout comes twice, none is left under
/// way, and the stream opens from nothing so the server says which of
/// them it holds.
#[test]
fn an_import_after_the_base_folded_brings_no_workout_twice() {
    let mut server = Vec::new();
    let mut phone = Store::open(&temp("import-folded"), U1, "una").unwrap();
    let home = onboard(&mut phone);
    let started = start(&mut phone, &home.templates[0].id);
    end(&mut phone, &started.id, 2_100);
    // One export with the workout still waiting, one with it placed.
    let waiting = temp("import-folded-waiting");
    phone.export(&waiting).unwrap();
    sync(&mut phone, &mut server);
    let placed = temp("import-folded-placed");
    phone.export(&placed).unwrap();
    settings(&mut phone, FOLD_PLACED_AT as usize);
    sync(&mut phone, &mut server);
    assert!(phone.placed().unwrap().is_empty(), "all in the base");
    let before = phone.account.clone();
    let recorded = server.len();

    for export in [&waiting, &placed] {
        phone.import(export, 9_000_000).unwrap();
        assert_eq!(phone.account.workouts.len(), 1);
        assert!(phone.account.active_workout().is_none());
        assert_eq!(phone.opens_after().unwrap(), 0);
        // Said again after the app is closed.
        let path = temp("import-folded-reopened");
        phone.export(&path).unwrap();
        let reopened = Store::open(&path, U1, "").unwrap();
        assert_eq!(reopened.opens_after().unwrap(), 0);
    }

    // By the account whole.
    let mut by_account = Store::open(&temp("import-folded-whole"), U1, "").unwrap();
    by_account.import(&placed, 9_000_000).unwrap();
    let held: Vec<String> = phone.pending_ids().unwrap();
    let whole = schlift_core::snapshot::snapshot(
        &Account::fold_without_heart_rate(&server),
        recorded as i64,
    );
    let last = server.last().unwrap().id.clone();
    let file = temp("import-folded-copy");
    phone.export(&file).unwrap();
    let mut copy = Store::open(&file, U1, "").unwrap();
    copy.receive_account(&whole, recorded as i64, &last, &held)
        .unwrap();
    assert_eq!(copy.account, before);
    assert!(copy.pending().unwrap().is_empty());
    assert_eq!(copy.opens_after().unwrap(), recorded as i64);

    // By every event from the first (a server by other rules).
    sync(&mut phone, &mut server);
    assert_eq!(server.len(), recorded, "each event once");
    assert!(phone.pending().unwrap().is_empty());
    assert_eq!(phone.account, before);
    assert_eq!(phone.opens_after().unwrap(), recorded as i64);
}

/// Heart rate gathered for a workout under way comes along with an
/// export, and is recorded when the workout ends on the new phone.
#[test]
fn an_import_brings_the_heart_rate_of_a_workout_under_way() {
    let mut phone = Store::open(&temp("hr-phone"), U1, "").unwrap();
    let home = onboard(&mut phone);
    let started = start(&mut phone, &home.templates[0].id);
    heart_rate(&mut phone, &started.id, &[1_000, 3_000], 2_001_000);
    let export = temp("hr-export");
    phone.export(&export).unwrap();

    let mut fresh = Store::open(&temp("hr-fresh"), U1, "").unwrap();
    fresh.import(&export, 9_000_000).unwrap();
    // Brought in again, nothing is gathered twice.
    fresh.import(&export, 9_000_000).unwrap();
    heart_rate(&mut fresh, &started.id, &[5_000], 2_002_000);
    end(&mut fresh, &started.id, 2_010_000);
    assert_eq!(
        shown_heart_rate(&mut fresh, &started.id),
        vec![1_000, 3_000, 5_000]
    );
}

/// The workout file and the export carry the heart rate kept apart.
#[test]
fn the_file_and_the_export_carry_heart_rate() {
    let path = temp("hr-file");
    let mut server = Vec::new();
    let (mut phone, workout) = settled_workout(&path, &mut server);
    let answer = phone
        .call(
            "GetWorkoutFile",
            &GetWorkoutFileRequest {
                workout_id: workout.clone(),
            }
            .encode_to_vec(),
            2_020_000,
        )
        .unwrap();
    let file = schlift_core::pb::GetWorkoutFileResponse::decode(answer.as_slice()).unwrap();
    assert!(
        file.tcx.contains("HeartRateBpm"),
        "the file has the readings"
    );
    let export = temp("hr-export");
    phone.export(&export).unwrap();
    let conn = Connection::open(&export).unwrap();
    let rows: i64 = conn
        .query_row("SELECT COUNT(*) FROM workout_heart_rate_samples", [], |r| {
            r.get(0)
        })
        .unwrap();
    assert_eq!(rows, 2);
}

/// An export from 2.0 (format 5), its program naming a built-in muscle as
/// the built-in program once did, comes in with its events moved: they go
/// up to be placed, and the muscle takes the name it has now.
#[test]
fn an_export_from_2_0_comes_in_moved() {
    use schlift_core::program::Program;
    let path = temp("import-2-0");
    let mut old = Store::open(&path, U1, "una").unwrap();
    onboard(&mut old);
    drop(old);
    let mut program = serde_json::to_value(&*Program::builtin_before()).unwrap();
    for muscle in program["muscles"].as_array_mut().unwrap() {
        if muscle["key"] == "glutes" {
            muscle["name"] = "Glutes".into();
            muscle["short_name"] = "Glutes".into();
        }
    }
    let set = serde_json::json!({"seq": 0, "id": "old-program", "at_ms": 3_000, "ProgramSet": {"program": program}});
    // As 2.0 stored it: events as JSON (this one alone waiting).
    let conn = Connection::open(&path).unwrap();
    conn.execute("DELETE FROM pending", []).unwrap();
    conn.execute(
        "INSERT INTO pending (id, event) VALUES ('old-program', ?)",
        [set.to_string()],
    )
    .unwrap();
    conn.execute_batch("PRAGMA user_version = 5;").unwrap();
    drop(conn);

    let mut fresh = Store::open(&temp("import-2-0-fresh"), U1, "").unwrap();
    assert_eq!(fresh.import(&path, 9_000_000).unwrap(), 1);
    let document = &fresh.account.programs.last().unwrap().program;
    let glutes = document.muscle("glutes").unwrap();
    let builtin = Program::builtin_before();
    let now = builtin.muscle("glutes").unwrap();
    assert_ne!(now.name, "Glutes");
    assert_eq!(glutes.name, now.name);
    let sent = fresh.pending().unwrap();
    let Fact::ProgramSet(set) = &sent.iter().find(|e| e.id == "old-program").unwrap().fact else {
        panic!("a program")
    };
    let written = schlift_core::events::wire::AsMessage::to_message(set).program_json;
    assert!(!written.contains("\"Glutes\""), "{written}");
}

/// Another account's export adds its training, and only that: its finished
/// workouts with their sets and heart rate, and its body weight. The
/// programme's workouts and settings stay as they were, the same file again
/// adds nothing, and the server folds it all the same. From an older app's
/// export too, most of it in a base by that app's rules.
#[test]
fn another_accounts_export_adds_its_training() {
    let mut other = Store::open(&temp("other-theirs"), U2, "sam").unwrap();
    let home = onboard(&mut other);
    let done = start(&mut other, &home.templates[0].id);
    heart_rate(&mut other, &done.id, &[1_000, 2_000, 3_000], 2_005_000);
    end(&mut other, &done.id, 2_006_000);
    let under_way = start(&mut other, &home.templates[0].id);
    let mut call = Call::new(&mut other.account, 3_000_000, "weighed".to_string());
    call.record_body_weight(schlift_core::pb::RecordBodyWeightRequest {
        weight_kg: 80.0,
        measured_at_ms: 2_500_000,
        from_health: false,
        if_newer: false,
    })
    .unwrap();
    let events = std::mem::take(&mut call.events);
    other.add_pending(&events).unwrap();
    let export = temp("other-export");
    other.export(&export).unwrap();
    let older = temp("other-older");
    std::fs::copy(&export, &older).unwrap();
    let mut conn = Connection::open(&older).unwrap();
    let tx = conn.transaction().unwrap();
    write_base(&tx, 9, &schlift_core::snapshot::snapshot(&other.account, 9)).unwrap();
    tx.execute_batch("DELETE FROM pending; PRAGMA user_version = 5;")
        .unwrap();
    tx.commit().unwrap();
    drop(conn);
    for file in [&export, &older] {
        brings_the_training(file, &mut other, &done.id, &under_way.id);
    }

    // A base that doesn't read is said, never taken for an empty account.
    let conn = Connection::open(&older).unwrap();
    conn.execute("UPDATE base SET state = x'00'", []).unwrap();
    drop(conn);
    let mut mine = Store::open(&temp("other-unread"), U1, "").unwrap();
    assert!(mine.import(&older, 9_000_000).is_err());
    assert!(mine.pending().unwrap().is_empty());
}

fn brings_the_training(export: &Path, other: &mut Store, done: &str, under_way: &str) {
    let mut mine = Store::open(&temp("other-mine"), U1, "una").unwrap();
    onboard(&mut mine);
    let before = mine.account.clone();
    assert!(mine.import(export, 9_000_000).unwrap() > 0);

    let theirs = other.account.workout(done).unwrap().clone();
    let brought = mine.account.workout(done).unwrap();
    assert_eq!(brought.completed_sets, theirs.completed_sets);
    assert_eq!(brought.proposed_sets, theirs.proposed_sets);
    assert!(mine.account.workout(under_way).is_none(), "not finished");
    assert_eq!(shown_heart_rate(&mut mine, done), [1_000, 2_000, 3_000]);
    assert_eq!(
        mine.account.body_weights.len(),
        before.body_weights.len() + 1
    );
    assert_eq!(mine.account.program.workouts, before.program.workouts);
    assert_eq!(mine.account.settings, before.settings);
    assert_eq!(mine.account.starting_weights, before.starting_weights);
    assert_eq!(mine.account.active_workout_id, before.active_workout_id);

    assert_eq!(
        mine.import(export, 9_000_000).unwrap(),
        0,
        "twice adds nothing"
    );
    let mut server = Vec::new();
    sync(&mut mine, &mut server);
    assert_eq!(mine.account, Account::fold_without_heart_rate(&server));
}
