//! Exports, and bringing one back in.

use super::*;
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
        assert_eq!(phone.import(file).unwrap(), 0, "it has them all");
    }
    assert_eq!((state(&phone), phone.account.clone()), before);

    // A phone that lost its copy: the older export, then the newer, then
    // the newer again.
    let mut fresh = Store::open(&temp("import-fresh"), U1, "").unwrap();
    assert_eq!(fresh.import(&older).unwrap(), 3);
    assert_eq!(fresh.import(&newer).unwrap(), recorded - 3);
    assert_eq!(fresh.import(&newer).unwrap(), 0);
    assert_eq!(fresh.import(&older).unwrap(), 0);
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

    // Another account's export brings in nothing.
    let mut theirs = Store::open(&temp("import-theirs"), U2, "").unwrap();
    assert!(theirs.import(&newer).is_err());
    assert!(theirs.pending().unwrap().is_empty());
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
        phone.import(export).unwrap();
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
    by_account.import(&placed).unwrap();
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
    fresh.import(&export).unwrap();
    // Brought in again, nothing is gathered twice.
    fresh.import(&export).unwrap();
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
    let recorded = old.pending().unwrap().len();
    drop(old);
    let mut program = serde_json::to_value(&*Program::builtin()).unwrap();
    for muscle in program["muscles"].as_array_mut().unwrap() {
        if muscle["key"] == "glutes" {
            muscle["name"] = "Glutes".into();
            muscle["short_name"] = "Glutes".into();
        }
    }
    let set = serde_json::json!({"seq": 0, "id": "old-program", "at_ms": 3_000, "ProgramSet": {"program": program}});
    let conn = Connection::open(&path).unwrap();
    conn.execute(
        "INSERT INTO pending (id, event) VALUES ('old-program', ?)",
        [set.to_string()],
    )
    .unwrap();
    conn.execute_batch("PRAGMA user_version = 5;").unwrap();
    drop(conn);

    let mut fresh = Store::open(&temp("import-2-0-fresh"), U1, "").unwrap();
    assert_eq!(fresh.import(&path).unwrap(), recorded + 1);
    let glutes = fresh.account.program.muscle("glutes").unwrap();
    let now = Program::builtin().muscle("glutes").unwrap();
    assert_ne!(now.name, "Glutes");
    assert_eq!(glutes.name, now.name);
    let sent = fresh.pending().unwrap();
    let written =
        serde_json::to_string(sent.iter().find(|e| e.id == "old-program").unwrap()).unwrap();
    assert!(!written.contains("\"Glutes\""), "{written}");
}
