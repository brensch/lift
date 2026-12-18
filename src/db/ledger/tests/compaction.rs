//! Compaction, and the files a read holds while it replaces them.

use super::*;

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
    // Merged (an hour's, or a day's when "now" is the day's last hour),
    // not a batch.
    assert!(
        !now.files()[0].name().contains("/b-"),
        "{}",
        now.files()[0].name()
    );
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
/// deleted them, and the index doesn't name them, so at start they are
/// deleted and each event is read once, from the merged file.
#[tokio::test]
async fn files_replaced_but_held_at_a_crash_are_deleted_at_start() {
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
        assert!(!events_dir.join(file).exists());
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

/// Nothing is written until a flush.
fn by_hand() -> Timing {
    Timing {
        batch_every: Duration::from_secs(3600),
        quiet: Duration::from_secs(3600),
        ..holding()
    }
}

/// Runs `write`, and deletes "u" once it has written `files` events files
/// in all but not yet committed: both wait for the one write connection,
/// the deletion first.
async fn delete_before_its_commit(
    db: &ServerDb,
    files: usize,
    write: impl std::future::Future<Output = DbResult<()>> + Send + 'static,
) {
    let held = db.write_pool.acquire().await.unwrap();
    let deleting = {
        let db = db.clone();
        tokio::spawn(async move { db.delete_user_account_and_data("u").await.unwrap() })
    };
    tokio::time::sleep(Duration::from_millis(100)).await;
    let writing = tokio::spawn(write);
    let dir = db.ledger.events_dir();
    while files::list(&dir).unwrap().len() < files {
        tokio::time::sleep(Duration::from_millis(5)).await;
    }
    drop(held);
    deleting.await.unwrap();
    writing.await.unwrap().unwrap();
}

/// How many files hold rows of "u", of either kind.
async fn files_holding_u(db: &ServerDb) -> usize {
    let mut holding = 0;
    for file in db.ledger.leases.every(Kind::Events).await.files() {
        holding += usize::from(!files::read_rows(file, Some("u")).unwrap().is_empty());
    }
    for file in db.ledger.leases.every(Kind::Beats).await.files() {
        holding += usize::from(!files::read_all_beats(file, Some("u")).unwrap().is_empty());
    }
    holding
}

/// Compaction erases every row of "u", keeps "v"'s events, and leaves
/// nothing marked.
async fn erased(db: &ServerDb, kept: usize) {
    assert_eq!(files_holding_u(db).await, 2, "the deletion came mid-write");
    compact::compact(&db.ledger, now_ms() + 3 * 86_400_000)
        .await
        .unwrap();
    assert_eq!(files_holding_u(db).await, 0);
    let v = db.events_after("v", 0, i64::MAX).await.unwrap();
    assert_eq!(v.len(), kept);
    let marked: i64 = sqlx::query_scalar(
        "SELECT (SELECT count(*) FROM purge_files WHERE kind != 'telemetry')
              + (SELECT count(*) FROM purged_accounts)",
    )
    .fetch_one(&db.read_pool)
    .await
    .unwrap();
    assert_eq!(marked, 0);
}

/// An account deleted after a batch's files are written, before the index
/// names them: its rows are erased as any deleted account's.
#[tokio::test]
async fn an_account_deleted_while_its_batch_is_written_leaves_the_files() {
    let db = open(&dir(), by_hand()).await;
    db.create_user_with_id("v", "v").await.unwrap();
    let mut kept = 0;
    for user in ["u", "v"] {
        let events = Phone::new().workout(now_ms() - 4 * 3_600_000, 1, true);
        kept = events.len();
        db.buffer_events(user, events, true).await.unwrap();
    }
    let ledger = db.ledger.clone();
    delete_before_its_commit(&db, 1, async move { ledger.flush().await }).await;
    erased(&db, kept).await;
}

/// The same, deleted while its files are merged into another.
#[tokio::test]
async fn an_account_deleted_while_its_files_are_merged_leaves_them() {
    let db = open(&dir(), by_hand()).await;
    db.create_user_with_id("v", "v").await.unwrap();
    let mut kept = 0;
    for user in ["u", "v"] {
        let events = Phone::new().workout(now_ms() - 4 * 3_600_000, 1, true);
        kept = events.len();
        db.buffer_events(user, events, true).await.unwrap();
        db.flush().await.unwrap();
    }
    let ledger = db.ledger.clone();
    let merge = async move {
        let inputs = files::list(&ledger.events_dir())?;
        let inputs = ledger.leases.lease_current(Kind::Events, &inputs).await?;
        compact::merge_events(&ledger, Path::new("date=2026-01-01/d-1.parquet"), inputs).await
    };
    delete_before_its_commit(&db, 3, merge).await;
    erased(&db, kept).await;
}
