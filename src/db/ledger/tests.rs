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

mod compaction;
mod refold;
mod unnamed;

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

/// The id of the workout `events` start.
fn started(events: &[Event]) -> String {
    let start = |e: &&Event| matches!(e.fact, Fact::WorkoutStarted(_));
    events.iter().find(start).expect("a start").id.clone()
}

fn without_heart_rate(account: &Account) -> Account {
    let mut account = account.clone();
    account.without_heart_rate = true;
    for w in &mut account.workouts {
        std::sync::Arc::make_mut(w).heart_rate.clear();
    }
    account
}

/// Until written to `head`: at once, or within ten seconds on a machine busy
/// with every other test.
async fn written(db: &ServerDb, head: i64) {
    for _ in 0..2000 {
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

/// Catching up in pieces is the whole account, whatever the size of a
/// piece, and a piece reads no file past the one that completes it.
#[tokio::test]
async fn events_are_read_in_pieces_and_no_file_further_than_a_piece() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let mut ids = Vec::new();
    for n in 0..4 {
        let events = phone.workout(1_750_000_000_000 + n * 86_400_000, 3, true);
        ids.extend(events.iter().map(|e| e.id.clone()));
        db.buffer_events("u", events, false).await.unwrap();
        db.flush().await.unwrap();
    }
    let head = db.head("u").await.unwrap();
    assert_eq!(head, ids.len() as i64);
    for limit in [1, 3, 7, head, 500] {
        let (mut read, mut after) = (Vec::new(), 0);
        loop {
            let piece = db.events_after("u", after, limit).await.unwrap();
            assert!(piece.len() as i64 <= limit);
            let Some(last) = piece.last() else { break };
            after = last.seq;
            read.extend(piece);
        }
        let seqs: Vec<i64> = read.iter().map(|e| e.seq).collect();
        assert_eq!(seqs, (1..=head).collect::<Vec<_>>());
        let read: Vec<String> = read.into_iter().map(|e| e.id).collect();
        assert_eq!(read, ids);
    }
    // The last file gone: only a piece that needs it fails.
    let files = files::list(&dir.join("events")).unwrap();
    assert_eq!(files.len(), 4);
    std::fs::remove_file(dir.join("events").join(&files[3])).unwrap();
    assert_eq!(db.events_after("u", 0, 5).await.unwrap().len(), 5);
    assert!(db.events_after("u", 0, 500).await.is_err());
    assert!(db.events_after("u", head, 500).await.unwrap().is_empty());
    let _ = std::fs::remove_dir_all(dir);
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
    let workout = started(&events);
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
    let (a, b) = (started(&first), started(&second));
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

/// A file no index names whose events are all in one it does (a merge's
/// input already merged) is deleted at start.
#[tokio::test]
async fn a_file_whose_events_the_index_names_elsewhere_goes_at_start() {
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
    assert!(!events_dir.join(&copy).exists());
    assert!(!events_dir.join("half.parquet.tmp").exists());
    assert_eq!(
        db.events_after("u", 0, i64::MAX).await.unwrap().len(),
        events.len()
    );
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
    let workout_id = started(&events);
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
    let workout_id = started(&events);
    let shared: Vec<Event> = events
        .iter()
        .filter(|e| e.workout_id() == Some(workout_id.as_str()) && shared_with_partners(&e.fact))
        .cloned()
        .collect();
    let first = events.iter().position(|e| e.id == workout_id).unwrap();
    let (start, rest) = events.split_at(first + 2);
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
