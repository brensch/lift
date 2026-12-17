//! The ledger against what it promises: a workout's events are held until
//! it ends and then written, with the snapshot, once; every read is the
//! fold of every event, written or held; nothing in normal running reads
//! the event files; after a restart the phones' resends are placed once;
//! memory past its budget is written early; heart rate is stored typed and
//! fetched by workout; compaction changes the files and nothing else, and
//! a read during it sees each event once and no file gone.

use super::*;
use crate::db::ServerDb;
use schlift_core::api::Call;
use schlift_core::pb::{
    workout_mutation, AppendWorkoutMutationsRequest, CompleteSetRequest, EndWorkoutRequest,
    StartWorkoutRequest, WorkoutHeartRatePoint, WorkoutMutation,
};
use uuid::Uuid;

fn dir() -> PathBuf {
    std::env::temp_dir().join(format!("lift-ledger-test-{}", Uuid::new_v4()))
}

/// Holding a workout until it ends (a long abandon time), writing as soon
/// as it does.
fn holding() -> Timing {
    Timing {
        batch_every: Duration::from_millis(10),
        abandoned: Duration::from_secs(3600),
        quiet: Duration::from_millis(30),
        memory_budget: 1 << 30,
    }
}

async fn open(dir: &Path, timing: Timing) -> ServerDb {
    let db = ServerDb::new_with_timing(dir, timing).await.unwrap();
    if db.get_user("u").await.unwrap().is_none() {
        db.create_user_with_id("u", "u").await.unwrap();
    }
    db
}

/// A phone: its account, and what it recorded.
struct Phone {
    account: Account,
}

impl Phone {
    fn new() -> Self {
        Self {
            account: Account::default(),
        }
    }

    fn write(&mut self, now: i64, f: impl FnOnce(&mut Call)) -> Vec<Event> {
        let mut call = Call::new(&mut self.account, now, Uuid::new_v4().to_string());
        f(&mut call);
        std::mem::take(&mut call.events)
    }

    /// A workout: its start, `sets` sets done, then (with `end`) its heart
    /// rate and its end. The events, in order.
    fn workout(&mut self, now: i64, sets: usize, end: bool) -> Vec<Event> {
        let mut workout_id = String::new();
        let mut events = self.write(now, |call| {
            let started = call
                .start_workout(StartWorkoutRequest {
                    exercises: vec!["pull_up".to_string()],
                    ..Default::default()
                })
                .unwrap();
            workout_id = started.id;
        });
        for n in 0..sets {
            let set = self
                .account
                .workout(&workout_id)
                .unwrap()
                .proposed_sets
                .get(n)
                .cloned();
            let Some(set) = set else { break };
            let at = now + 60_000 * (n as i64 + 1);
            events.extend(self.write(at, |call| {
                call.append_workout_mutations(AppendWorkoutMutationsRequest {
                    mutations: vec![WorkoutMutation {
                        mutation: Some(workout_mutation::Mutation::CompleteSet(
                            CompleteSetRequest {
                                workout_id: workout_id.clone(),
                                proposed_set_id: set.id.clone(),
                                actual_reps: 8,
                                actual_weight: 0.0,
                                completed_at_ms: at,
                            },
                        )),
                    }],
                })
                .unwrap();
            }));
        }
        if end {
            let samples: Vec<WorkoutHeartRatePoint> = (0..300)
                .map(|n| WorkoutHeartRatePoint {
                    sampled_at_ms: now + n * 2000,
                    bpm: 110.0 + (n % 30) as f32,
                })
                .collect();
            let id = workout_id.clone();
            events.extend(self.write(now + 900_000, |call| {
                call.record_heart_rate(&id, &samples).unwrap();
            }));
            events.extend(self.write(now + 900_000, |call| {
                call.end_workout(EndWorkoutRequest {
                    workout_id: workout_id.clone(),
                    ended_at_ms: now + 900_000,
                    rating: None,
                })
                .unwrap();
            }));
        }
        events
    }
}

fn without_heart_rate(account: &Account) -> Account {
    let mut account = account.clone();
    account.without_heart_rate = true;
    for w in &mut account.workouts {
        std::sync::Arc::make_mut(w).heart_rate.clear();
    }
    account
}

/// Until written to `head`, within a second.
async fn written(db: &ServerDb, head: i64) {
    for _ in 0..200 {
        if db.head("u").await.unwrap() >= head {
            return;
        }
        tokio::time::sleep(Duration::from_millis(5)).await;
    }
    panic!("not written to {head}: {}", db.head("u").await.unwrap());
}

#[tokio::test]
async fn a_workout_is_held_until_it_ends_then_written_once_with_its_snapshot() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let now = now_ms() - 3_600_000;
    let events = phone.workout(now, 3, true);
    let (during, end) = events.split_at(events.len() - 2);
    db.buffer_events("u", during.to_vec(), true).await.unwrap();
    tokio::time::sleep(Duration::from_millis(100)).await;
    assert_eq!(
        db.head("u").await.unwrap(),
        0,
        "held while the workout runs"
    );
    // A read mid-set has every set done so far.
    let read = db.read_account("u", Clone::clone).await.unwrap();
    assert_eq!(read, Account::fold_without_heart_rate(during));
    // The end: written, each event once, in order, with its snapshot.
    db.buffer_events("u", end.to_vec(), false).await.unwrap();
    written(&db, events.len() as i64).await;
    let stored = db.events_after("u", 0, i64::MAX).await.unwrap();
    assert_eq!(
        stored.iter().map(|e| e.id.clone()).collect::<Vec<_>>(),
        events.iter().map(|e| e.id.clone()).collect::<Vec<_>>()
    );
    assert_eq!(stored.last().unwrap().seq, events.len() as i64);
    let (snapshot, seq, last_id) = db.snapshot_now("u").await.unwrap();
    assert_eq!(seq, events.len() as i64);
    assert_eq!(last_id, events.last().unwrap().id);
    let (account, _) = schlift_core::snapshot::restore(&snapshot).unwrap();
    assert_eq!(account, Account::fold_without_heart_rate(&events));
    assert_eq!(without_heart_rate(&phone.account), account);
}

/// A write under way takes nothing away: a read at any moment of it has
/// every event the server was given, once, and one sent again then is
/// still known.
#[tokio::test(flavor = "multi_thread", worker_threads = 4)]
async fn a_read_during_a_write_has_every_event_once() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let mut given: Vec<Event> = Vec::new();
    let from = now_ms() - 30 * 86_400_000;
    for day in 0..20 {
        let events = phone.workout(from + day * 86_400_000, 2, true);
        given.extend(events.iter().cloned());
        db.buffer_events("u", events.clone(), true).await.unwrap();
        let expected = without_heart_rate(&phone.account);
        let writing = tokio::spawn({
            let db = db.clone();
            async move { db.flush().await.unwrap() }
        });
        while !writing.is_finished() {
            let read = db.read_account("u", Clone::clone).await.unwrap();
            assert!(
                read == expected,
                "day {day}: a read missed or doubled events"
            );
            db.buffer_events("u", events.clone(), true).await.unwrap();
        }
        writing.await.unwrap();
    }
    db.flush().await.unwrap();
    let stored = db.events_after("u", 0, i64::MAX).await.unwrap();
    assert_eq!(
        stored.iter().map(|e| &e.id).collect::<Vec<_>>(),
        given.iter().map(|e| &e.id).collect::<Vec<_>>(),
        "each once, in order"
    );
}

/// After a restart the server holds the snapshots only; the phone sends
/// what it holds unacked again, and it is placed once.
#[tokio::test]
async fn after_a_restart_the_phones_resend_and_each_event_is_placed_once() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let now = now_ms() - 7_200_000;
    let first = phone.workout(now, 2, true);
    db.buffer_events("u", first.clone(), true).await.unwrap();
    written(&db, first.len() as i64).await;
    let second = phone.workout(now + 3_600_000, 2, false);
    db.buffer_events("u", second.clone(), false).await.unwrap();
    db.ledger.stop_writing();
    drop(db);
    let db = open(&dir, holding()).await;
    assert_eq!(
        db.head("u").await.unwrap(),
        first.len() as i64,
        "the held workout is gone"
    );
    // The phone resends everything it holds unacked: the second workout, and
    // (it lost the first's ack) the first again.
    let resend: Vec<Event> = first.iter().chain(&second).cloned().collect();
    let ids: Vec<String> = resend.iter().map(|e| e.id.clone()).collect();
    let written_before = db.written_among("u", &ids, false).await.unwrap();
    assert_eq!(
        written_before.len(),
        first.len(),
        "the first is known written"
    );
    let fresh: Vec<Event> = resend
        .into_iter()
        .filter(|e| !written_before.contains(&e.id))
        .collect();
    db.buffer_events("u", fresh, true).await.unwrap();
    db.flush().await.unwrap();
    let stored = db.events_after("u", 0, i64::MAX).await.unwrap();
    let unique: HashSet<&str> = stored.iter().map(|e| e.id.as_str()).collect();
    assert_eq!(unique.len(), stored.len(), "each once");
    assert_eq!(stored.len(), first.len() + second.len());
    let read = db.read_account("u", Clone::clone).await.unwrap();
    assert_eq!(read, without_heart_rate(&phone.account));
}

/// Nothing a phone or an assistant does reads the event files: they are
/// moved away, and every read, open and write still works.
#[tokio::test]
async fn normal_running_never_reads_the_event_files() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let now = now_ms() - 7_200_000;
    let first = phone.workout(now, 2, true);
    db.buffer_events("u", first.clone(), true).await.unwrap();
    written(&db, first.len() as i64).await;
    drop(db);
    std::fs::rename(dir.join("events"), dir.join("events-away")).unwrap();
    std::fs::create_dir_all(dir.join("events")).unwrap();
    let db = open(&dir, holding()).await;
    let second = phone.workout(now + 3_600_000, 2, true);
    db.buffer_events("u", second.clone(), true).await.unwrap();
    let all = first.len() + second.len();
    written(&db, all as i64).await;
    let read = db.read_account("u", Clone::clone).await.unwrap();
    assert_eq!(read, without_heart_rate(&phone.account));
    let (snapshot, seq, _) = db.snapshot_now("u").await.unwrap();
    assert_eq!(seq, all as i64);
    assert_eq!(schlift_core::snapshot::restore(&snapshot).unwrap().0, read);
}

#[tokio::test]
async fn past_the_memory_budget_workouts_are_written_early() {
    let dir = dir();
    let db = open(
        &dir,
        Timing {
            memory_budget: 4_096,
            ..holding()
        },
    )
    .await;
    let mut phone = Phone::new();
    let events = phone.workout(now_ms() - 600_000, 4, false);
    db.buffer_events("u", events.clone(), true).await.unwrap();
    // The workout runs on, but memory is short: written (and acked) now.
    written(&db, events.len() as i64).await;
    assert!(db.ledger.held.load(Ordering::Relaxed) < 4_096);
}

#[tokio::test]
async fn heart_rate_is_stored_typed_and_fetched_by_workout() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let events = phone.workout(now_ms() - 3_600_000, 1, true);
    let workout = events[0].id.clone();
    db.buffer_events("u", events.clone(), true).await.unwrap();
    written(&db, events.len() as i64).await;
    let beats = db.workout_heart_rate("u", &workout).await.unwrap().unwrap();
    let recorded = phone.account.workout(&workout).unwrap().heart_rate.clone();
    assert!(!recorded.is_empty());
    assert_eq!(
        beats.t_ms,
        recorded.iter().map(|s| s.sampled_at_ms).collect::<Vec<_>>()
    );
    assert_eq!(
        beats.bpm,
        recorded.iter().map(|s| s.bpm as u16).collect::<Vec<_>>()
    );
    assert!(db
        .workout_heart_rate("u", "no such workout")
        .await
        .unwrap()
        .is_none());
}

/// A phone filling in heart rate: which workouts have it, from the index,
/// then theirs for those asked, across files, the others' and an unknown
/// left out.
#[tokio::test]
async fn heart_rate_is_listed_and_fetched_in_batches() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let first = phone.workout(now_ms() - 7_200_000, 1, true);
    db.buffer_events("u", first.clone(), true).await.unwrap();
    written(&db, first.len() as i64).await;
    let second = phone.workout(now_ms() - 3_600_000, 1, true);
    let head = (first.len() + second.len()) as i64;
    db.buffer_events("u", second.clone(), true).await.unwrap();
    written(&db, head).await;
    let (a, b) = (first[0].id.clone(), second[0].id.clone());
    let mut listed = db.heart_rate_workouts("u").await.unwrap();
    listed.sort();
    let mut both = vec![a.clone(), b.clone()];
    both.sort();
    assert_eq!(listed, both);
    assert!(db
        .heart_rate_workouts("someone else")
        .await
        .unwrap()
        .is_empty());
    let got = db
        .heart_rates("u", &[b.clone(), "no such workout".to_string()])
        .await
        .unwrap();
    assert_eq!(got.len(), 1);
    assert_eq!(got[0].workout_id, b);
    let recorded = phone.account.workout(&b).unwrap().heart_rate.clone();
    assert_eq!(got[0].t_ms.len(), recorded.len());
    let mut got: Vec<String> = db
        .heart_rates("u", &both)
        .await
        .unwrap()
        .into_iter()
        .map(|b| b.workout_id)
        .collect();
    got.sort();
    assert_eq!(got, both);
}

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

/// A snapshot folded again by an earlier server kept no heart-rate ids, so its
/// latest ids have gaps: a check of everything the account holds doesn't
/// take them for an unbroken run.
#[tokio::test]
async fn every_id_is_found_though_the_latest_kept_have_gaps() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let mut ids = Vec::new();
    let mut beats = Vec::new();
    for n in 0..12 {
        let events = phone.workout(1_000_000 + n * 3_600_000, 2, true);
        for event in &events {
            ids.push(event.id.clone());
            if matches!(event.fact, schlift_core::events::Fact::HeartRateRecorded(_)) {
                beats.push(event.id.clone());
            }
        }
        db.buffer_events("u", events, false).await.unwrap();
        db.flush().await.unwrap();
    }
    assert_eq!(beats.len(), 12);
    let pool = sqlx::SqlitePool::connect(&format!("sqlite://{}/server.sqlite", dir.display()))
        .await
        .unwrap();
    sqlx::query(
        "UPDATE account_snapshots SET recent_ids =
         (SELECT json_group_array(value) FROM json_each(recent_ids)
          WHERE value NOT IN (SELECT value FROM json_each(?)))",
    )
    .bind(serde_json::to_string(&beats).unwrap())
    .execute(&pool)
    .await
    .unwrap();
    pool.close().await;
    db.ledger.forget("u");
    assert_eq!(db.written_among("u", &ids, true).await.unwrap(), ids);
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

#[tokio::test]
async fn a_push_to_an_account_that_isnt_there_fails() {
    let db = open(&dir(), holding()).await;
    let mut phone = Phone::new();
    let events = phone.workout(now_ms() - 600_000, 1, true);
    assert!(db.push_events("nobody", events.clone()).await.is_err());
    db.push_events("u", events[..2].to_vec()).await.unwrap();
    db.delete_user_account_and_data("u").await.unwrap();
    assert!(db
        .buffer_events("u", events[2..].to_vec(), true)
        .await
        .is_err());
}

/// The built-in program as 1.x stored it.
const PROGRAM_BEFORE_2_0: &str =
    include_str!("../../../core/tests/testdata/program_before_2_0.json");

/// The move to 2.0: the files' events, as stored before it (a program of
/// classes, decisions naming their rule), are written again in 2.0's
/// shapes, in their places, with a snapshot by these rules; the old files
/// are set aside, and it runs once.
#[tokio::test]
async fn events_move_to_2_0_once() {
    let dir = dir();
    drop(open(&dir, holding()).await);
    let mut phone = Phone::new();
    let now = now_ms() - 3_600_000;
    let program: serde_json::Value = serde_json::from_str(PROGRAM_BEFORE_2_0).unwrap();
    let mut stored = vec![serde_json::json!({
        "seq": 1, "id": Uuid::new_v4().to_string(), "at_ms": now - 60_000,
        "ProgramSet": { "program": program, "author": "app", "note": "before 2.0" }
    })];
    for event in phone.workout(now, 2, true) {
        let mut value = serde_json::to_value(&event).unwrap();
        // A decision named its rule.
        if let Some(decisions) = value
            .get_mut("WorkoutStarted")
            .and_then(|f| f.get_mut("decisions"))
            .and_then(serde_json::Value::as_array_mut)
        {
            for d in decisions {
                d["progression"] = "estimated_max".into();
            }
        }
        value["seq"] = (stored.len() as i64 + 1).into();
        stored.push(value);
    }
    let rows: Vec<files::Row> = stored
        .iter()
        .map(|value| {
            let event: Event = serde_json::from_value(value.clone())
                .unwrap_or_else(|_| schlift_core::rewrite::event(value).unwrap());
            files::Row {
                user_id: "u".into(),
                seq: event.seq,
                id: event.id.clone(),
                at_ms: event.at_ms,
                kind: event.fact.name().to_string(),
                workout_id: event.workout_id().unwrap_or_default().to_string(),
                heart_rate: is_heart_rate(&event),
                event: value.to_string(),
            }
        })
        .collect();
    // Where the 1.0 move left the events: a move after it must not clear
    // them before reading them.
    let old = "rewrite/r-000000.parquet";
    files::write_events(&dir.join("events").join(old), &rows, 3).unwrap();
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
         VALUES ('u', ?, 'before 2.0', x'', 0)",
    )
    .bind(rows.len() as i64)
    .execute(&pool)
    .await
    .unwrap();
    sqlx::query("INSERT INTO ledger_rewrites (name) VALUES ('2.0')")
        .execute(&pool)
        .await
        .unwrap();
    pool.close().await;

    let db = open(&dir, holding()).await;
    let moved = schlift_core::rewrite::account(&stored);
    let place = |seq: i64, id: &str| (seq, id.to_string());
    assert_eq!(
        db.events_after("u", 0, i64::MAX)
            .await
            .unwrap()
            .iter()
            .map(|e| place(e.seq, &e.id))
            .collect::<Vec<_>>(),
        stored
            .iter()
            .map(|v| place(v["seq"].as_i64().unwrap(), v["id"].as_str().unwrap()))
            .collect::<Vec<_>>(),
        "every event, in its place"
    );
    let read = db.read_account("u", Clone::clone).await.unwrap();
    assert_eq!(read, Account::fold_without_heart_rate(&moved));
    assert_eq!(
        read.program.defaults,
        schlift_core::program::Program::builtin().defaults
    );
    let (snapshot, seq, _) = db.snapshot_now("u").await.unwrap();
    assert_eq!(seq, stored.len() as i64);
    assert_eq!(schlift_core::snapshot::restore(&snapshot).unwrap().0, read);
    let fold: String = sqlx::query_scalar("SELECT fold FROM account_snapshots WHERE user_id = 'u'")
        .fetch_one(&db.read_pool)
        .await
        .unwrap();
    assert_eq!(fold, schlift_core::FOLD);
    let done: i64 = sqlx::query_scalar("SELECT done_at FROM ledger_rewrites WHERE name = '2.0'")
        .fetch_one(&db.read_pool)
        .await
        .unwrap();
    assert!(done > 0);
    let events_dir = dir.join("events");
    assert!(
        events_dir.join(files::ORPHANED).join(old).exists(),
        "the old file is set aside"
    );
    let written = files::list(&events_dir).unwrap();
    drop(db);

    // Opened again, nothing moves.
    let db = open(&dir, holding()).await;
    assert_eq!(files::list(&events_dir).unwrap(), written);
    assert_eq!(db.read_account("u", Clone::clone).await.unwrap(), read);
}

/// Compaction merges closed hours' and days' batch files into one: the
/// same events, the index on the new file, the old files gone, heart rate
/// still fetched by workout.
#[tokio::test]
async fn compaction_changes_the_files_and_nothing_else() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let mut all = Vec::new();
    let mut workouts = Vec::new();
    for n in 0..4 {
        let events = phone.workout(now_ms() - 4 * 3_600_000 + n * 1_000_000, 1, true);
        workouts.push(events[0].id.clone());
        all.extend(events.clone());
        db.buffer_events("u", events, true).await.unwrap();
        written(&db, all.len() as i64).await;
    }
    let before = files::list(&db.ledger.events_dir()).unwrap();
    assert!(before.len() >= 4, "a batch file each: {before:?}");
    // Two days on: every hour and the day are closed.
    compact::compact(&db.ledger, now_ms() + 2 * 86_400_000)
        .await
        .unwrap();
    tokio::time::sleep(Duration::from_millis(50)).await;
    let after = files::list(&db.ledger.events_dir()).unwrap();
    assert_eq!(after.len(), 1, "{after:?}");
    assert!(after[0].contains("/d-"), "{after:?}");
    let stored = db.events_after("u", 0, i64::MAX).await.unwrap();
    assert_eq!(
        stored.iter().map(|e| e.id.clone()).collect::<Vec<_>>(),
        all.iter().map(|e| e.id.clone()).collect::<Vec<_>>()
    );
    let indexed: Vec<String> = sqlx::query_scalar("SELECT DISTINCT file FROM event_files")
        .fetch_all(&db.read_pool)
        .await
        .unwrap();
    assert_eq!(indexed, after);
    for workout in &workouts {
        assert!(db.workout_heart_rate("u", workout).await.unwrap().is_some());
    }
    assert_eq!(files::list(&db.ledger.beats_dir()).unwrap().len(), 1);
    // Done again, nothing changes.
    compact::compact(&db.ledger, now_ms() + 2 * 86_400_000)
        .await
        .unwrap();
    assert_eq!(files::list(&db.ledger.events_dir()).unwrap(), after);
}

/// Deleting an account leaves it unreadable at once (its index and snapshot
/// cascade away); compaction then erases its rows from the shared files,
/// while another account in the same files is untouched.
#[tokio::test]
async fn a_deleted_accounts_rows_leave_the_files_on_compaction() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    db.create_user_with_id("v", "v").await.unwrap();
    let mut up = Phone::new();
    let mut vp = Phone::new();
    let mut u_all = Vec::new();
    let mut v_all = Vec::new();
    for n in 0..3 {
        let ue = up.workout(now_ms() - 4 * 3_600_000 + n * 1_000_000, 1, true);
        u_all.extend(ue.clone());
        db.buffer_events("u", ue, true).await.unwrap();
        let ve = vp.workout(now_ms() - 4 * 3_600_000 + n * 1_000_000, 1, true);
        v_all.extend(ve.clone());
        db.buffer_events("v", ve, true).await.unwrap();
    }
    db.flush().await.unwrap();
    // Both accounts' rows share the batch files.
    assert!(!db.events_after("u", 0, i64::MAX).await.unwrap().is_empty());

    db.delete_user_account_and_data("u").await.unwrap();
    // Unreadable at once: no index, nothing to read.
    assert!(db.events_after("u", 0, i64::MAX).await.unwrap().is_empty());
    let tombstoned: i64 =
        sqlx::query_scalar("SELECT count(*) FROM purged_accounts WHERE user_id = 'u'")
            .fetch_one(&db.read_pool)
            .await
            .unwrap();
    assert_eq!(tombstoned, 1);

    // Two days on so the hours and day close: the merge drops u's rows, and
    // the purge pass sweeps any file it missed.
    compact::compact(&db.ledger, now_ms() + 2 * 86_400_000)
        .await
        .unwrap();
    tokio::time::sleep(Duration::from_millis(50)).await;

    // u is gone from every events file; v is whole.
    for file in db.ledger.leases.every(Kind::Events).await.files() {
        let u_rows = files::read_rows(file, Some("u")).unwrap();
        assert!(
            u_rows.is_empty(),
            "u still in {}: {} rows",
            file.name(),
            u_rows.len()
        );
    }
    assert_eq!(
        db.events_after("v", 0, i64::MAX)
            .await
            .unwrap()
            .iter()
            .map(|e| e.id.clone())
            .collect::<Vec<_>>(),
        v_all.iter().map(|e| e.id.clone()).collect::<Vec<_>>()
    );
    // u's heart rate is gone from the files too.
    for file in db.ledger.leases.every(Kind::Beats).await.files() {
        assert!(files::read_all_beats(file, Some("u")).unwrap().is_empty());
    }
    // The worklist drained, and with it the tombstone (nothing left to scrub).
    let pending: i64 =
        sqlx::query_scalar("SELECT count(*) FROM purge_files WHERE kind != 'telemetry'")
            .fetch_one(&db.read_pool)
            .await
            .unwrap();
    assert_eq!(pending, 0, "every captured file was rewritten");
    let tombstones: i64 = sqlx::query_scalar("SELECT count(*) FROM purged_accounts")
        .fetch_one(&db.read_pool)
        .await
        .unwrap();
    assert_eq!(
        tombstones, 0,
        "the tombstone is dropped once scrubbing is done"
    );
}

/// A workout whose start was written before the rest (a server stopped
/// mid-workout writes what it holds): after the restart its sets are still
/// held for its end, not written one by one as other writes are.
#[tokio::test]
async fn a_workout_started_before_a_restart_is_still_held_until_it_ends() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let events = phone.workout(now_ms() - 3_600_000, 3, true);
    let (start, rest) = events.split_at(3);
    db.buffer_events("u", start.to_vec(), true).await.unwrap();
    db.flush().await.unwrap();
    drop(db);
    let db = open(&dir, holding()).await;
    let head = db.head("u").await.unwrap();
    assert_eq!(head, 3);
    let (during, end) = rest.split_at(rest.len() - 2);
    db.buffer_events("u", during.to_vec(), true).await.unwrap();
    // Well past the quiet time other writes wait.
    tokio::time::sleep(Duration::from_millis(200)).await;
    assert_eq!(db.head("u").await.unwrap(), head, "held for the end");
    db.buffer_events("u", end.to_vec(), false).await.unwrap();
    written(&db, events.len() as i64).await;
}

/// A file no index names (a write that died before it committed, or a
/// merge's input already merged) is set aside at start and never read: the
/// events in it are read once, from the file the index names.
#[tokio::test]
async fn a_file_no_index_names_is_set_aside_at_start() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let events = phone.workout(now_ms() - 3_600_000, 2, true);
    db.buffer_events("u", events.clone(), true).await.unwrap();
    written(&db, events.len() as i64).await;
    let written_files = files::list(&db.ledger.events_dir()).unwrap();
    drop(db);
    let events_dir = dir.join("events");
    let copy = written_files[0].replace("/b-", "/b-9");
    std::fs::copy(events_dir.join(&written_files[0]), events_dir.join(&copy)).unwrap();
    std::fs::write(events_dir.join("half.parquet.tmp"), b"half").unwrap();
    let db = open(&dir, holding()).await;
    assert_eq!(files::list(&events_dir).unwrap(), written_files);
    assert!(events_dir.join(files::ORPHANED).join(&copy).exists());
    assert!(!events_dir.join("half.parquet.tmp").exists());
    assert_eq!(
        db.events_after("u", 0, i64::MAX).await.unwrap().len(),
        events.len()
    );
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

#[tokio::test]
async fn an_account_that_cant_be_written_doesnt_stop_the_others() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    db.create_user_with_id("v", "v").await.unwrap();
    let (mut mine, mut theirs) = (Phone::new(), Phone::new());
    let first = mine.workout(now_ms() - 7_200_000, 1, true);
    db.buffer_events("u", first.clone(), true).await.unwrap();
    written(&db, first.len() as i64).await;
    drop(db);
    // u's snapshot no longer reads, by these rules.
    let pool = sqlx::SqlitePool::connect(&format!("sqlite://{}/server.sqlite", dir.display()))
        .await
        .unwrap();
    sqlx::query("UPDATE account_snapshots SET state = x'00' WHERE user_id = 'u'")
        .execute(&pool)
        .await
        .unwrap();
    pool.close().await;
    let db = open(&dir, holding()).await;
    // Both end a workout in the same batch: v's is written, u's is held.
    let more = mine.workout(now_ms() - 3_600_000, 1, true);
    let other = theirs.workout(now_ms() - 3_600_000, 1, true);
    db.buffer_events("u", more, true).await.unwrap();
    db.buffer_events("v", other.clone(), true).await.unwrap();
    for _ in 0..200 {
        if db.head("v").await.unwrap() >= other.len() as i64 {
            break;
        }
        tokio::time::sleep(Duration::from_millis(5)).await;
    }
    assert_eq!(db.head("v").await.unwrap(), other.len() as i64);
    assert_eq!(db.head("u").await.unwrap(), first.len() as i64);
}

#[tokio::test]
async fn a_push_planning_more_sets_than_any_workout_holds_is_refused() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let mut events = phone.workout(now_ms() - 600_000, 0, false);
    let workout_id = events[0].id.clone();
    // Fifty-one adjusts of a hundred sets: past what's held at once.
    for n in 0..51 {
        let mut adjust = events[0].clone();
        adjust.id = format!("adjust-{n}");
        adjust.fact = Fact::ExerciseAdjusted(schlift_core::events::ExerciseAdjusted {
            workout_id: workout_id.clone(),
            exercise: "pull_up".to_string(),
            sets: 100,
            ..Default::default()
        });
        events.push(adjust);
    }
    let refused = db.buffer_events("u", events, true).await.unwrap_err();
    assert!(refused.downcast_ref::<Refused>().is_some(), "{refused}");
}

/// What a session partner is sent of a workout under way: from its start,
/// though the server started since part of it was written, and though it
/// was written in pieces (an assistant's write to the account in the
/// middle of it writes what is held at once).
#[tokio::test]
async fn a_workout_under_way_reaches_partners_from_its_start_after_a_restart() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let events = phone.workout(now_ms() - 600_000, 3, false);
    let workout_id = events[0].id.clone();
    let shared: Vec<Event> = events
        .iter()
        .filter(|e| e.workout_id() == Some(workout_id.as_str()) && shared_with_partners(&e.fact))
        .cloned()
        .collect();
    let (start, rest) = events.split_at(2);
    let (middle, last) = rest.split_at(rest.len() - 1);
    db.buffer_events("u", start.to_vec(), true).await.unwrap();
    db.flush().await.unwrap();
    db.buffer_events("u", middle.to_vec(), true).await.unwrap();
    db.flush().await.unwrap();
    db.ledger.stop_writing();
    drop(db);
    let db = open(&dir, holding()).await;
    db.buffer_events("u", last.to_vec(), true).await.unwrap();
    let ids = |events: &[Event]| events.iter().map(|e| e.id.clone()).collect::<Vec<_>>();
    let sent = db.workout_events("u", &workout_id).await.unwrap();
    assert_eq!(ids(&sent), ids(&shared), "from its start, each once");
    // Read from the files once, then shown from memory.
    std::fs::rename(dir.join("events"), dir.join("events-away")).unwrap();
    std::fs::create_dir_all(dir.join("events")).unwrap();
    let again = db.workout_events("u", &workout_id).await.unwrap();
    assert_eq!(ids(&again), ids(&shared));
}

/// One workout ended and written in a batch file of its own; its id.
async fn one_written(db: &ServerDb, phone: &mut Phone, at: i64, all: &mut Vec<Event>) -> String {
    let events = phone.workout(at, 1, true);
    let workout = events[0].id.clone();
    all.extend(events.clone());
    db.buffer_events("u", events, true).await.unwrap();
    written(db, all.len() as i64).await;
    workout
}

/// Compaction swapping files while reads go on: every read of the events
/// (an account's, a workout's) and of heart rate sees each event, each
/// workout's readings, exactly once, and none fails on a file gone.
#[tokio::test(flavor = "multi_thread", worker_threads = 4)]
async fn reads_while_compacting_see_each_event_once() {
    use std::sync::atomic::AtomicBool;
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let base = now_ms() - 20 * 3_600_000;
    // What is pushed (before it is) and what is written (after).
    let pushed: Arc<Mutex<Vec<Event>>> = Arc::default();
    let workouts: Arc<Mutex<Vec<String>>> = Arc::default();
    let done = Arc::new(AtomicBool::new(false));
    let mut all = Vec::new();
    for n in 0..3 {
        let workout = one_written(&db, &mut phone, base + n * 1_000_000, &mut all).await;
        workouts.lock().unwrap().push(workout);
    }
    *pushed.lock().unwrap() = all.clone();
    let ids = |events: &[Event]| events.iter().map(|e| e.id.clone()).collect::<Vec<_>>();
    let mut readers = Vec::new();
    for _ in 0..4 {
        let (db, pushed, workouts, done) =
            (db.clone(), pushed.clone(), workouts.clone(), done.clone());
        readers.push(tokio::spawn(async move {
            let mut reads = 0;
            while !done.load(Ordering::Relaxed) || reads < 3 {
                let written = workouts.lock().unwrap().clone();
                // The account's events: 1.. in order, each once, what was
                // pushed.
                let read = db.events_after("u", 0, i64::MAX).await.unwrap();
                let pushed = pushed.lock().unwrap().clone();
                assert!(read.len() <= pushed.len());
                assert_eq!(ids(&read), ids(&pushed[..read.len()]));
                let seqs: Vec<i64> = read.iter().map(|e| e.seq).collect();
                assert_eq!(seqs, (1..=read.len() as i64).collect::<Vec<_>>());
                // The same, straight from a lease: each row in one file.
                let query = sqlx::query_scalar::<_, String>(
                    "SELECT file FROM event_files WHERE user_id = 'u'",
                )
                .fetch_all(&db.read_pool);
                let (lease, _) = db
                    .ledger
                    .leases
                    .lease(Kind::Events, async { Ok(query.await?) }, Clone::clone)
                    .await
                    .unwrap();
                let rows = tokio::task::spawn_blocking(move || {
                    let mut seqs = Vec::new();
                    for file in lease.files() {
                        seqs.extend(
                            files::read_rows(file, Some("u"))
                                .unwrap()
                                .iter()
                                .map(|r| r.seq),
                        );
                    }
                    seqs
                })
                .await
                .unwrap();
                let mut sorted = rows.clone();
                sorted.sort();
                sorted.dedup();
                assert_eq!(sorted.len(), rows.len(), "an event in two files");
                // A workout's, from the files.
                let last = written.last().unwrap();
                let shared: Vec<String> = pushed
                    .iter()
                    .filter(|e| {
                        e.workout_id() == Some(last.as_str()) && shared_with_partners(&e.fact)
                    })
                    .map(|e| e.id.clone())
                    .collect();
                let workout = db.ledger.read_workout("u", last).await.unwrap();
                assert_eq!(ids(&workout), shared);
                // Heart rate: each written workout's once.
                let beats = db.heart_rates("u", &written).await.unwrap();
                let mut got: Vec<String> = beats.into_iter().map(|b| b.workout_id).collect();
                got.sort();
                let mut want = written.clone();
                want.sort();
                assert_eq!(got, want);
                assert!(db.workout_heart_rate("u", last).await.unwrap().is_some());
                reads += 1;
            }
        }));
    }
    // Rounds of writes, each followed by its hour merged with what was
    // merged before.
    for round in 0..6 {
        for n in 0..2 {
            let at = base + (3 + round * 2 + n) * 1_000_000;
            let events = phone.workout(at, 1, true);
            let workout = events[0].id.clone();
            pushed.lock().unwrap().extend(events.clone());
            all.extend(events.clone());
            db.buffer_events("u", events, true).await.unwrap();
            written(&db, all.len() as i64).await;
            workouts.lock().unwrap().push(workout);
        }
        compact::compact(&db.ledger, now_ms() + 2 * 3_600_000)
            .await
            .unwrap();
    }
    compact::compact(&db.ledger, now_ms() + 2 * 86_400_000)
        .await
        .unwrap();
    done.store(true, Ordering::Relaxed);
    for reader in readers {
        reader.await.unwrap();
    }
    // Every replaced file is gone once the reads are done.
    db.ledger.leases.settled(0).await;
    let indexed: HashSet<String> = sqlx::query_scalar("SELECT DISTINCT file FROM event_files")
        .fetch_all(&db.read_pool)
        .await
        .unwrap()
        .into_iter()
        .collect();
    let listed: HashSet<String> = files::list(&db.ledger.events_dir())
        .unwrap()
        .into_iter()
        .collect();
    assert_eq!(listed, indexed);
}

/// A file compaction replaced stays while a read holds it, readable, and
/// goes when the read lets go; the index names only the new one meanwhile,
/// and a new read never takes the old.
#[tokio::test]
async fn a_replaced_file_waits_for_the_read_that_holds_it() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let base = now_ms() - 10 * 3_600_000;
    let mut all = Vec::new();
    let mut workouts = Vec::new();
    for n in 0..2 {
        workouts.push(one_written(&db, &mut phone, base + n * 1_000_000, &mut all).await);
    }
    let lease_all = |kind: Kind, sql: &'static str| {
        let query = sqlx::query_scalar::<_, String>(sql).fetch_all(&db.read_pool);
        let leases = &db.ledger.leases;
        async move {
            leases
                .lease(kind, async { Ok(query.await?) }, Clone::clone)
                .await
                .unwrap()
                .0
        }
    };
    let events = lease_all(Kind::Events, "SELECT DISTINCT file FROM event_files").await;
    let beats = lease_all(Kind::Beats, "SELECT DISTINCT file FROM heart_rate_files").await;
    assert_eq!(events.files().len(), 2);
    assert_eq!(beats.files().len(), 2);
    compact::compact(&db.ledger, now_ms() + 2 * 3_600_000)
        .await
        .unwrap();
    // Replaced, held: still there, waiting, not listed for compaction.
    assert_eq!(db.ledger.leases.waiting(), 4);
    for file in events.files() {
        assert!(db.ledger.events_dir().join(file.name()).exists());
    }
    let read: Vec<i64> = events
        .files()
        .iter()
        .flat_map(|f| files::read_rows(f, Some("u")).unwrap())
        .map(|r| r.seq)
        .collect();
    assert_eq!(read, (1..=all.len() as i64).collect::<Vec<_>>());
    assert_eq!(
        files::read_all_beats(&beats.files()[0], Some("u"))
            .unwrap()
            .len(),
        1
    );
    let listed = db.ledger.leases.list(Kind::Events).await.unwrap();
    assert_eq!(listed.len(), 1, "{listed:?}");
    // A new read: the merged file only.
    let now = lease_all(Kind::Events, "SELECT DISTINCT file FROM event_files").await;
    assert_eq!(now.files().len(), 1);
    assert!(now.files()[0].name().contains("/h-"));
    // Another pass leaves the held files to their reads.
    compact::compact(&db.ledger, now_ms() + 2 * 3_600_000)
        .await
        .unwrap();
    assert_eq!(db.ledger.leases.waiting(), 4);
    let (event_paths, beat_paths): (Vec<PathBuf>, Vec<PathBuf>) = (
        events
            .files()
            .iter()
            .map(|f| db.ledger.events_dir().join(f.name()))
            .collect(),
        beats
            .files()
            .iter()
            .map(|f| db.ledger.beats_dir().join(f.name()))
            .collect(),
    );
    drop(events);
    db.ledger.leases.settled(2).await;
    assert!(event_paths.iter().all(|p| !p.exists()), "gone once let go");
    assert!(beat_paths.iter().all(|p| p.exists()), "still held");
    drop(beats);
    db.ledger.leases.settled(0).await;
    assert!(beat_paths.iter().all(|p| !p.exists()));
    assert_eq!(
        ids_of(&db.events_after("u", 0, i64::MAX).await.unwrap()),
        ids_of(&all)
    );
    for workout in &workouts {
        assert!(db.workout_heart_rate("u", workout).await.unwrap().is_some());
    }
}

fn ids_of(events: &[Event]) -> Vec<String> {
    events.iter().map(|e| e.id.clone()).collect()
}

/// The server dies while a read holds files compaction replaced: nothing
/// deleted them, and the index doesn't name them, so at start they are set
/// aside and each event is read once, from the merged file.
#[tokio::test]
async fn files_replaced_but_held_at_a_crash_are_set_aside_at_start() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let base = now_ms() - 10 * 3_600_000;
    let mut all = Vec::new();
    for n in 0..3 {
        one_written(&db, &mut phone, base + n * 1_000_000, &mut all).await;
    }
    let before = files::list(&db.ledger.events_dir()).unwrap();
    let query = sqlx::query_scalar::<_, String>("SELECT DISTINCT file FROM event_files")
        .fetch_all(&db.read_pool);
    let (held, _) = db
        .ledger
        .leases
        .lease(Kind::Events, async { Ok(query.await?) }, Clone::clone)
        .await
        .unwrap();
    compact::compact(&db.ledger, now_ms() + 2 * 3_600_000)
        .await
        .unwrap();
    // The heart-rate files the merge replaced, held by nothing, are deleted
    // in the background: once they are, only the held event files wait.
    db.ledger.leases.settled(before.len()).await;
    assert_eq!(db.ledger.leases.waiting(), before.len());
    // The process dies: the lease is never let go.
    std::mem::forget(held);
    db.ledger.stop_writing();
    drop(db);
    let db = open(&dir, holding()).await;
    let events_dir = dir.join("events");
    for file in &before {
        assert!(events_dir.join(files::ORPHANED).join(file).exists());
    }
    let listed = files::list(&events_dir).unwrap();
    assert_eq!(listed.len(), 1, "{listed:?}");
    assert_eq!(
        ids_of(&db.events_after("u", 0, i64::MAX).await.unwrap()),
        ids_of(&all)
    );
}

/// A read stopped between its index query and holding what it named
/// (the names are of files a merge is replacing): the merge's swap waits
/// for it, so the read holds its files before they are retired, and reads
/// each event once.
#[tokio::test(flavor = "multi_thread", worker_threads = 4)]
async fn a_read_between_its_query_and_its_hold_keeps_its_files() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let base = now_ms() - 10 * 3_600_000;
    let mut all = Vec::new();
    for n in 0..3 {
        one_written(&db, &mut phone, base + n * 1_000_000, &mut all).await;
    }
    let (reached, go) = db.ledger.leases.pause_next_lease();
    let reading = {
        let db = db.clone();
        tokio::spawn(async move { db.events_after("u", 0, i64::MAX).await })
    };
    reached.await.unwrap();
    // The read named the batch files; the merge commits, then its swap
    // waits for the read to hold them.
    let compacting = {
        let db = db.clone();
        tokio::spawn(async move { compact::compact(&db.ledger, now_ms() + 2 * 3_600_000).await })
    };
    tokio::time::sleep(Duration::from_millis(500)).await;
    assert!(!compacting.is_finished(), "the swap waits for the read");
    go.send(()).unwrap();
    let read = reading.await.unwrap().unwrap();
    assert_eq!(ids_of(&read), ids_of(&all));
    compacting.await.unwrap().unwrap();
    db.ledger.leases.settled(0).await;
    assert_eq!(files::list(&db.ledger.events_dir()).unwrap().len(), 1);
}
