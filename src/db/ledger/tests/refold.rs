//! Accounts folded from the files: after a release changes the rules or
//! the shapes events are stored in, and when a snapshot is missing.

use super::*;

/// A release that changes the rules: the snapshot is by other ones, and
/// the account is folded again from the files, once.
#[tokio::test]
async fn a_snapshot_by_other_rules_is_folded_again_from_the_files() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let events = phone.workout(now_ms() - 3_600_000, 2, true);
    db.buffer_events("u", events.clone(), true).await.unwrap();
    written(&db, events.len() as i64).await;
    drop(db);
    let pool = sqlx::SqlitePool::connect(&format!("sqlite://{}/server.sqlite", dir.display()))
        .await
        .unwrap();
    sqlx::query("UPDATE account_snapshots SET fold = 'an older core'")
        .execute(&pool)
        .await
        .unwrap();
    pool.close().await;
    let db = open(&dir, holding()).await;
    let read = db.read_account("u", Clone::clone).await.unwrap();
    assert_eq!(read, Account::fold_without_heart_rate(&events));
    // The next write folds onto it and stamps it by these rules.
    let more = phone.workout(now_ms() - 600_000, 1, true);
    db.buffer_events("u", more.clone(), true).await.unwrap();
    written(&db, (events.len() + more.len()) as i64).await;
    let (snapshot, _, _) = db.snapshot_now("u").await.unwrap();
    assert!(schlift_core::snapshot::restore(&snapshot).is_ok());
}

/// A phone opening while its account is folded again and written: what it
/// is sent holds every event up to the seq it says, and names the event
/// there. (Sent a later seq than was folded, the phone would never be sent
/// the events between.)
#[tokio::test(flavor = "multi_thread", worker_threads = 4)]
async fn an_open_during_a_write_after_a_rule_change_holds_what_it_says() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let pool = sqlx::SqlitePool::connect(&format!("sqlite://{}/server.sqlite", dir.display()))
        .await
        .unwrap();
    let mut phone = Phone::new();
    let mut given: Vec<Event> = Vec::new();
    let from = now_ms() - 60 * 86_400_000;
    for day in 0..40 {
        let events = phone.workout(from + day * 86_400_000, 2, true);
        given.extend(events.iter().cloned());
        // Its snapshot by other rules, as a release leaves every account's.
        sqlx::query("UPDATE account_snapshots SET fold = 'an older core'")
            .execute(&pool)
            .await
            .unwrap();
        db.ledger.forget("u");
        db.buffer_events("u", events, false).await.unwrap();
        let writing = tokio::spawn({
            let db = db.clone();
            async move { db.flush().await.unwrap() }
        });
        let mut opens = 0;
        while !writing.is_finished() || opens == 0 {
            let (snapshot, seq, last_id) = db.snapshot_now("u").await.unwrap();
            let (account, _) = schlift_core::snapshot::restore(&snapshot).unwrap();
            let held = &given[..seq as usize];
            assert!(
                account == Account::fold_without_heart_rate(held),
                "day {day}: the account isn't what its {seq} events fold to"
            );
            assert_eq!(
                last_id,
                held.last().map_or("", |e| &e.id),
                "day {day}: the event at {seq}"
            );
            opens += 1;
        }
        writing.await.unwrap();
    }
    pool.close().await;
}

/// After a release changes the rules, accounts to be folded again are
/// written a few a round, and those that needn't be are not kept waiting.
#[tokio::test]
async fn accounts_to_fold_again_do_not_hold_up_the_rest() {
    let dir = dir();
    let slow = Timing {
        batch_every: Duration::from_secs(3600),
        ..holding()
    };
    let db = open(&dir, slow).await;
    let pool = sqlx::SqlitePool::connect(&format!("sqlite://{}/server.sqlite", dir.display()))
        .await
        .unwrap();
    let stale: Vec<String> = (0..REFOLDS_A_ROUND * 2 + 1)
        .map(|n| format!("a{n}"))
        .collect();
    let mut phones = HashMap::new();
    let users = stale.iter().cloned().chain(["z".to_string()]);
    let from = now_ms() - 7_200_000;
    for user in users {
        db.create_user_with_id(&user, &user).await.unwrap();
        let mut phone = Phone::new();
        let events = phone.workout(from, 2, true);
        db.buffer_events(&user, events, false).await.unwrap();
        phones.insert(user, phone);
    }
    db.flush().await.unwrap();
    sqlx::query("UPDATE account_snapshots SET fold = 'an older core' WHERE user_id != 'z'")
        .execute(&pool)
        .await
        .unwrap();
    let mut heads = HashMap::new();
    for (user, phone) in &mut phones {
        db.ledger.forget(user);
        heads.insert(user.clone(), db.head(user).await.unwrap());
        let events = phone.workout(from + 3_600_000, 2, true);
        db.buffer_events(user, events, false).await.unwrap();
    }
    for round in 1..=3 {
        db.ledger.write_due(false, REFOLDS_A_ROUND).await.unwrap();
        assert!(db.head("z").await.unwrap() > heads["z"], "in the first");
        let mut written = 0;
        for user in &stale {
            written += usize::from(db.head(user).await.unwrap() > heads[user]);
        }
        assert_eq!(written, (round * REFOLDS_A_ROUND).min(stale.len()));
    }
    for (user, phone) in &phones {
        let read = db.read_account(user, Clone::clone).await.unwrap();
        assert_eq!(read, without_heart_rate(&phone.account), "{user}");
    }
    pool.close().await;
}

#[tokio::test]
async fn a_refold_on_open_saves_the_snapshot_under_the_new_fold() {
    // A fold change (any deploy bumps schlift_core::FOLD) leaves every snapshot
    // stale. The first open re-folds from the files; it must then save that so
    // the next open reads the snapshot, not the files, again.
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let events = phone.workout(now_unix() - 3600, 2, true);
    db.buffer_events("u", events.clone(), true).await.unwrap();
    written(&db, events.len() as i64).await;
    let pool = sqlx::SqlitePool::connect(&format!("sqlite://{}/server.sqlite", dir.display()))
        .await
        .unwrap();
    sqlx::query("UPDATE account_snapshots SET fold = 'an older core'")
        .execute(&pool)
        .await
        .unwrap();
    // The open re-folds the stale snapshot and writes it back with this fold.
    let (state, _, _) = db.snapshot_now("u").await.unwrap();
    assert_eq!(
        schlift_core::snapshot::restore(&state).unwrap().0,
        Account::fold_without_heart_rate(&events),
    );
    let (saved, stored): (String, Vec<u8>) =
        sqlx::query_as("SELECT fold, state FROM account_snapshots WHERE user_id = 'u'")
            .fetch_one(&pool)
            .await
            .unwrap();
    assert_eq!(
        saved,
        schlift_core::FOLD,
        "the re-fold was saved under the current fold, so the next open won't read the files"
    );
    assert_eq!(stored, state, "what was saved is what the open sent");
    pool.close().await;
}

/// Events as stored before 2.0, one of every fact then.
const STORED_BEFORE_2_0: &str =
    include_str!("../../../../core/tests/testdata/stored_events_before_2_0.json");

/// A data folder whose one account's events are `stored` as JSON, in a
/// file from before 26.52.3 the index names, with `rewrites` waiting.
async fn stored_as_json(dir: &Path, stored: &[serde_json::Value], rewrites: &[&str]) -> String {
    drop(open(dir, holding()).await);
    let rows: Vec<files::Row> = stored
        .iter()
        .map(|value| files::Row {
            user_id: "u".into(),
            seq: value["seq"].as_i64().unwrap(),
            id: value["id"].as_str().unwrap().to_string(),
            at_ms: value["at_ms"].as_i64().unwrap(),
            kind: String::new(),
            workout_id: String::new(),
            heart_rate: value.get("HeartRateRecorded").is_some(),
            event: Vec::new(),
        })
        .collect();
    let json: Vec<String> = stored.iter().map(|v| v.to_string()).collect();
    // Where the last move left the events: a move after it must not clear
    // them before reading them.
    let old = "rewrite/lift-answers/r-000000.parquet";
    files::write_json_events(&dir.join("events").join(old), &rows, &json).unwrap();
    let pool = sqlx::SqlitePool::connect(&format!("sqlite://{}/server.sqlite", dir.display()))
        .await
        .unwrap();
    for span in files::spans(&rows) {
        sqlx::query("INSERT INTO event_files (file, user_id, min_seq, max_seq, events) VALUES (?, ?, ?, ?, ?)")
            .bind(old)
            .bind(&span.user_id)
            .bind(span.min_seq)
            .bind(span.max_seq)
            .bind(span.events)
            .execute(&pool)
            .await
            .unwrap();
    }
    sqlx::query(
        "INSERT INTO account_snapshots (user_id, seq, fold, state, updated_at)
         VALUES ('u', ?, 'before 26.52.3', x'', 0)",
    )
    .bind(rows.len() as i64)
    .execute(&pool)
    .await
    .unwrap();
    for name in rewrites {
        sqlx::query("INSERT INTO ledger_rewrites (name) VALUES (?)")
            .bind(name)
            .execute(&pool)
            .await
            .unwrap();
    }
    pool.close().await;
    old.to_string()
}

/// The move to protobuf, with a JSON move still waiting: the files'
/// events, as stored before 2.0, are written again as protobuf, in their
/// places, with a snapshot by these rules; every move is marked done, the
/// old file is kept aside (not in the events folder), and it runs once.
#[tokio::test]
async fn events_stored_as_json_move_to_protobuf_once() {
    let dir = dir();
    let stored: Vec<serde_json::Value> = serde_json::from_str(STORED_BEFORE_2_0).unwrap();
    let old = stored_as_json(&dir, &stored, &["2.0", "proto-events"]).await;
    let moved: Vec<Event> = stored
        .iter()
        .map(|v| schlift_core::legacy::read(v.clone()).unwrap())
        .collect();

    let db = open(&dir, holding()).await;
    assert_eq!(
        db.events_after("u", 0, i64::MAX).await.unwrap(),
        moved,
        "every event, in its place"
    );
    let read = db.read_account("u", Clone::clone).await.unwrap();
    assert_eq!(read, Account::fold_without_heart_rate(&moved));
    let (snapshot, seq, _) = db.snapshot_now("u").await.unwrap();
    assert_eq!(seq, stored.len() as i64);
    assert_eq!(schlift_core::snapshot::restore(&snapshot).unwrap().0, read);
    let fold: String = sqlx::query_scalar("SELECT fold FROM account_snapshots WHERE user_id = 'u'")
        .fetch_one(&db.read_pool)
        .await
        .unwrap();
    assert_eq!(fold, schlift_core::FOLD);
    let waiting: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM ledger_rewrites WHERE done_at = 0")
        .fetch_one(&db.read_pool)
        .await
        .unwrap();
    assert_eq!(waiting, 0);
    let events_dir = dir.join("events");
    assert!(
        !events_dir.join(&old).exists(),
        "the old file is out of the folder"
    );
    let retired = files::list(&dir.join("retired")).unwrap();
    assert!(
        retired.iter().any(|f| f.ends_with(&old)),
        "and kept aside: {retired:?}"
    );
    let written = files::list(&events_dir).unwrap();
    drop(db);

    // Opened again, nothing moves.
    let db = open(&dir, holding()).await;
    assert_eq!(files::list(&events_dir).unwrap(), written);
    assert_eq!(db.read_account("u", Clone::clone).await.unwrap(), read);
}

/// An event that doesn't move whole stops the start, and leaves everything
/// as it was: the index, the files, the move still waiting.
#[tokio::test]
async fn a_rewrite_that_cant_move_an_event_changes_nothing() {
    let dir = dir();
    let mut stored: Vec<serde_json::Value> = serde_json::from_str(STORED_BEFORE_2_0).unwrap();
    stored[3] = serde_json::json!({
        "seq": 4, "id": stored[3]["id"], "at_ms": 1, "NoSuchKind": {}
    });
    let old = stored_as_json(&dir, &stored, &["proto-events"]).await;
    let before = files::list(&dir.join("events")).unwrap();
    let opened = ServerDb::new_with_timing(&dir, holding()).await;
    let Err(error) = opened else {
        panic!("the start went on");
    };
    assert!(
        error.to_string().contains("stopped at account u"),
        "{error}"
    );
    let events_dir = dir.join("events");
    assert!(events_dir.join(&old).exists());
    let pool = sqlx::SqlitePool::connect(&format!("sqlite://{}/server.sqlite", dir.display()))
        .await
        .unwrap();
    let waiting: Vec<String> =
        sqlx::query_scalar("SELECT name FROM ledger_rewrites WHERE done_at = 0")
            .fetch_all(&pool)
            .await
            .unwrap();
    assert_eq!(waiting, ["proto-events"]);
    let named: Vec<String> = sqlx::query_scalar("SELECT DISTINCT file FROM event_files")
        .fetch_all(&pool)
        .await
        .unwrap();
    assert_eq!(named, [old]);
    pool.close().await;
    // The files it began are beside the old, unnamed, for the next start.
    let after = files::list(&events_dir).unwrap();
    assert!(before.iter().all(|f| after.contains(f)));
}

/// A database waiting on a move this build doesn't know (a newer build's)
/// isn't opened.
#[tokio::test]
async fn a_rewrite_this_build_doesnt_know_stops_the_start() {
    let dir = dir();
    let stored: Vec<serde_json::Value> = serde_json::from_str(STORED_BEFORE_2_0).unwrap();
    stored_as_json(&dir, &stored, &["from-the-future"]).await;
    let Err(error) = ServerDb::new_with_timing(&dir, holding()).await else {
        panic!("the start went on");
    };
    assert!(error.to_string().contains("from-the-future"), "{error}");
}

/// An account whose snapshot row is gone (lost, or from a build that
/// deleted them) still has its head and its account, from the files: a
/// phone that opens is never sent it empty.
#[tokio::test]
async fn an_account_without_its_snapshot_is_folded_from_the_files() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let events = phone.workout(now_ms() - 3_600_000, 2, true);
    db.buffer_events("u", events.clone(), true).await.unwrap();
    written(&db, events.len() as i64).await;
    drop(db);
    let pool = sqlx::SqlitePool::connect(&format!("sqlite://{}/server.sqlite", dir.display()))
        .await
        .unwrap();
    sqlx::query("DELETE FROM account_snapshots")
        .execute(&pool)
        .await
        .unwrap();
    pool.close().await;
    let db = open(&dir, holding()).await;
    assert_eq!(db.head("u").await.unwrap(), events.len() as i64);
    let (snapshot, seq, _) = db.snapshot_now("u").await.unwrap();
    assert_eq!(seq, events.len() as i64);
    let (account, _) = schlift_core::snapshot::restore(&snapshot).unwrap();
    assert_eq!(account, Account::fold_without_heart_rate(&events));
}

/// A move still waiting counts: going back to a build that doesn't know it
/// would have it marked done with nothing moved.
#[tokio::test]
async fn a_rewrite_waiting_is_one_asked_for() {
    let dir = dir();
    let stored: Vec<serde_json::Value> = serde_json::from_str(STORED_BEFORE_2_0).unwrap();
    stored_as_json(&dir, &stored, &["2.0", "proto-events"]).await;
    let asked = crate::db::ledger::cli::rewrites_asked(&dir).await.unwrap();
    assert!(asked.lines().any(|name| name == "proto-events"), "{asked}");
}

/// Files kept aside go after their days; nothing else there does.
#[test]
fn files_kept_aside_go_after_their_days() {
    let retired = dir().join("retired");
    for name in ["day-10", "day-11", "notes"] {
        std::fs::create_dir_all(retired.join(name).join("events")).unwrap();
    }
    assert_eq!(
        super::super::startup::drop_days_before(&retired, 11).unwrap(),
        1
    );
    assert!(!retired.join("day-10").exists());
    assert!(retired.join("day-11").exists() && retired.join("notes").exists());
}

/// `verify-rewrite` checks the move against the build before's own fold:
/// the same account passes, another is a problem.
#[tokio::test]
async fn a_move_is_checked_against_what_the_build_before_folded() {
    let stored: Vec<serde_json::Value> = serde_json::from_str(STORED_BEFORE_2_0).unwrap();
    let events: Vec<Event> = stored
        .iter()
        .map(|v| schlift_core::legacy::read(v.clone()).unwrap())
        .collect();
    for (upto, passes) in [(events.len(), true), (events.len() / 2, false)] {
        let dir = dir();
        stored_as_json(&dir, &stored, &["2.0", "proto-events"]).await;
        let before = Account::fold_without_heart_rate(&events[..upto]);
        let pool = sqlx::SqlitePool::connect(&format!("sqlite://{}/server.sqlite", dir.display()))
            .await
            .unwrap();
        sqlx::query("UPDATE account_snapshots SET state = ? WHERE user_id = 'u'")
            .bind(schlift_core::snapshot::snapshot(
                &before,
                events.len() as i64,
            ))
            .execute(&pool)
            .await
            .unwrap();
        pool.close().await;
        let checked = crate::db::ledger::cli::verify_rewrite(&dir).await;
        assert_eq!(checked.is_ok(), passes, "{checked:?}");
    }
}

/// Five weeks of every group trained enough, brought in.
fn five_good_weeks() -> Event {
    use schlift_core::pb::{CompletedSet, ImportedWorkout, ProposedSet, Workout};
    use schlift_core::program::{Measure, Program};
    let app = Program::builtin_before();
    let lifts: Vec<&str> = app
        .muscles
        .iter()
        .filter(|m| m.tracked)
        .map(|m| {
            let all = app.exercises.iter().filter(|e| e.measure == Measure::Reps);
            let mut whole = all.filter(|e| e.weights.get(&m.key) == Some(&1.0));
            whole.next().expect("a lift for each").key.as_str()
        })
        .collect();
    let week = |n: i64| {
        let (id, at_ms) = (format!("w{n}"), 1_790_000_000_000 + n * 7 * 86_400_000);
        let sets = (0..lifts.len() * 12).map(|set| (set, format!("{id}-{set}")));
        let proposed_sets = sets.clone().map(|(set, set_id)| ProposedSet {
            id: set_id,
            workout_id: id.clone(),
            exercise: lifts[set / 12].into(),
            target_reps: 8,
            target_weight: 50.0,
            ..Default::default()
        });
        let completed_sets = sets.map(|(set, set_id)| CompletedSet {
            id: format!("{set_id}-done"),
            workout_id: id.clone(),
            proposed_set_id: set_id,
            actual_reps: 8,
            actual_weight: 50.0,
            ended_at_ms: at_ms + set as i64 * 60_000,
            ..Default::default()
        });
        ImportedWorkout {
            proposed_sets: proposed_sets.collect(),
            completed_sets: completed_sets.collect(),
            workout: Some(Workout {
                id: id.clone(),
                started_at_ms: at_ms,
                ended_at_ms: at_ms + 86_400_000 / 2,
                ..Default::default()
            }),
            ..Default::default()
        }
    };
    Event {
        seq: 0,
        id: "good-weeks".into(),
        at_ms: 1,
        fact: Fact::HistoryImported(schlift_core::events::HistoryImported {
            workouts: (0..5).map(week).collect(),
            ..Default::default()
        }),
    }
}

/// The dry run of counting by small muscles folds each account's events as
/// the build before and as the one switched: what of an account someone
/// should look at is said, and the data folder is left as it was.
#[tokio::test]
async fn the_small_muscles_dry_run_reads_and_changes_nothing() {
    use schlift_core::events::{ChangeOp, ChangeProposed, ProgramSet};
    use schlift_core::program::{MuscleDef, Program, ProgramRef};
    let mut own = (*Program::builtin_before()).clone();
    own.change_exercise("bench_press", |bench| {
        bench.weights.insert("shoulders".into(), 0.25);
    });
    let grip = MuscleDef {
        key: "grip".into(),
        name: "Grip".into(),
        tracked: true,
        ..own.muscles[0].clone()
    };
    own.muscles.push(grip);
    let dir = dir();
    let db = open(&dir, holding()).await;
    for (user, program) in [
        ("own", own),
        ("plain", (*Program::builtin_before()).clone()),
    ] {
        db.create_user_with_id(user, user).await.unwrap();
        let set = Event {
            seq: 0,
            id: format!("set-{user}"),
            at_ms: 2,
            fact: Fact::ProgramSet(ProgramSet {
                program: ProgramRef::new(program),
                author: "app".into(),
                note: String::new(),
            }),
        };
        // Two changes sent, one before the programme they have and one after.
        let sent = |id: &str| Event {
            seq: 0,
            id: format!("{id}-{user}"),
            at_ms: 3,
            fact: Fact::ChangeProposed(ChangeProposed {
                ops: vec![ChangeOp::SetProgram {
                    program: Program::builtin_before(),
                    edits: Vec::new(),
                    note: String::new(),
                }],
                from: format!("person:{id}"),
                ..Default::default()
            }),
        };
        let events = vec![five_good_weeks(), sent("first"), set, sent("last")];
        db.push_events(user, events).await.unwrap();
    }
    db.flush().await.unwrap();
    // The checkpoint made in the background would write to the file later.
    sqlx::query("PRAGMA wal_checkpoint(TRUNCATE)")
        .execute(&db.write_pool)
        .await
        .unwrap();
    db.read_pool.close().await;
    db.write_pool.close().await;
    drop(db);
    let held = || {
        let mut files = crate::db::ledger::files::list(&dir.join("events")).unwrap();
        files.sort();
        (std::fs::read(dir.join("server.sqlite")).unwrap(), files)
    };
    let before = held();
    let said = crate::db::ledger::small_muscles::dry_run(&dir)
        .await
        .unwrap();
    assert!(
        said.contains("LOOK AT exercises[bench_press]: they changed its muscles"),
        "{said}"
    );
    assert!(
        said.contains("their group \"Grip\" is my_grip by its name"),
        "{said}"
    );
    for total in [
        "accounts read: 2",
        "accounts that don't read or convert: 0",
        "accounts with no sets done: 0",
        "accounts whose weeks in a row change: 0",
        "achievements lost: 0",
        "built-in exercises whose muscles they changed: 1",
        "groups of their own: 1",
        "things to LOOK AT: 1",
    ] {
        assert!(said.contains(&format!("  {total}\n")), "{total}: {said}");
    }
    assert!(held() == before, "nothing written");
}

/// `schlift ledger switch`: everyone in a copy told, and counted; told once;
/// and never done to the folder the server runs on.
#[tokio::test]
async fn the_switch_is_rehearsed_on_a_copy() {
    use crate::db::ledger::small_muscles::rehearse;
    let dir = dir();
    let db = open(&dir, holding()).await;
    for user in ["a", "b"] {
        db.create_user_with_id(user, user).await.unwrap();
        db.push_events(user, vec![five_good_weeks()]).await.unwrap();
    }
    db.ledger.shut_down().await.unwrap();
    drop(db);
    assert!(rehearse(&dir, &dir).await.is_err());
    let live = std::env::temp_dir();
    let said = rehearse(&live, &dir).await.unwrap();
    assert!(said.starts_with("told 3 accounts in "), "{said}");
    assert!(
        said.contains("3 of 3 accounts count by small muscles, 0 left"),
        "{said}"
    );
    assert!(
        !said.contains("not told") && !said.contains("wrong"),
        "{said}"
    );
    let again = rehearse(&live, &dir).await.unwrap();
    assert!(again.starts_with("told 0 accounts in "), "{again}");
    assert!(again.contains("(3 told before)"), "{again}");
}

/// An account whose programme lost a lift they have a weight for, as two
/// phones left it before the switch: counted by the dry run, and mended and
/// not listed by the switch.
#[tokio::test]
async fn a_stuck_programme_is_counted_before_and_mended_by_the_switch() {
    use crate::db::ledger::small_muscles::{dry_run, rehearse};
    use schlift_core::events::{OverrideSet, ProgramSet};
    use schlift_core::program::{Program, ProgramRef};
    let before = Program::builtin_before();
    let mut own = (*before).clone();
    let mut walrus = own.exercise("barbell_row").unwrap().clone();
    walrus.key = "walrus_row".into();
    walrus.name = "Walrus Row".into();
    walrus.builtin = false;
    own.exercises.push(walrus);
    let event = |id: &str, fact| Event {
        seq: 0,
        id: id.into(),
        at_ms: 2,
        fact,
    };
    let set = |program: &Program| {
        Fact::ProgramSet(ProgramSet {
            program: ProgramRef::new(program.clone()),
            author: "app".into(),
            note: String::new(),
        })
    };
    let weighed = Fact::OverrideSet(OverrideSet {
        exercise: "walrus_row".into(),
        weight: 95.0,
        reps: 5,
        ..Default::default()
    });
    let dir = dir();
    let db = open(&dir, holding()).await;
    db.create_user_with_id("stuck", "stuck").await.unwrap();
    let events = vec![
        event("with", set(&own)),
        event("weighed", weighed),
        event("without", set(&before)),
    ];
    db.push_events("stuck", events).await.unwrap();
    db.ledger.shut_down().await.unwrap();
    drop(db);
    let said = dry_run(&dir).await.unwrap();
    let total = "accounts whose programme can't be changed now, before the switch: 1";
    assert!(said.contains(total), "{said}");
    assert!(!said.contains("can't be changed after"), "{said}");
    let said = rehearse(&std::env::temp_dir(), &dir).await.unwrap();
    assert!(!said.contains("wrong"), "{said}");
}
