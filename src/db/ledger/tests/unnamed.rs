//! Files the index doesn't name: deleted at start once everything in them
//! is in those it does, and otherwise left as they are.

use super::*;

/// The database as it is now, as the start of another data folder.
async fn copy_database(db: &ServerDb) -> PathBuf {
    let older = dir();
    std::fs::create_dir_all(&older).unwrap();
    sqlx::query("VACUUM INTO ?")
        .bind(older.join("server.sqlite").to_string_lossy().into_owned())
        .execute(&db.write_pool)
        .await
        .unwrap();
    older
}

/// The files as they are now, beside the older database, as restoring only
/// the database would leave them.
fn bring_files(from: &Path, older: &Path) {
    for kind in ["events", "heart_rate"] {
        let _ = std::fs::remove_dir_all(older.join(kind));
        std::fs::rename(from.join(kind), older.join(kind)).unwrap();
    }
}

/// Every event in every file there, named or not.
fn on_disk(events_dir: &Path) -> HashSet<String> {
    let leases = Leases::new(events_dir.parent().unwrap());
    let listed = files::list(events_dir).unwrap();
    let held = futures_util::future::FutureExt::now_or_never(leases.lease(
        Kind::Events,
        async { Ok(listed) },
        Clone::clone,
    ))
    .unwrap()
    .unwrap()
    .0;
    held.files()
        .iter()
        .flat_map(|file| files::event_ids(file, None).unwrap())
        .map(|(_, id)| id)
        .collect()
}

/// A data folder with two written workouts in its files and the database
/// from before the second; the workouts.
async fn a_database_older_than_its_files() -> (PathBuf, Vec<Event>, Vec<Event>) {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let first = phone.workout(now_ms() - 8_000_000, 2, true);
    db.buffer_events("u", first.clone(), true).await.unwrap();
    written(&db, first.len() as i64).await;
    let older = copy_database(&db).await;
    let second = phone.workout(now_ms() - 4_000_000, 2, true);
    db.buffer_events("u", second.clone(), true).await.unwrap();
    written(&db, (first.len() + second.len()) as i64).await;
    db.ledger.stop_writing();
    drop(db);
    bring_files(&dir, &older);
    (older, first, second)
}

/// A database put back over newer files: the file with events it doesn't
/// know stays, unread, through compaction and starts; once the phone has
/// sent them again and they are written, it goes.
#[tokio::test]
async fn a_file_with_events_the_index_lacks_stays_until_they_are_written() {
    let (dir, first, second) = a_database_older_than_its_files().await;
    let (events_dir, beats_dir) = (dir.join("events"), dir.join("heart_rate"));
    let before = files::list(&events_dir).unwrap();
    let beats_before = files::list(&beats_dir).unwrap();
    assert_eq!((before.len(), beats_before.len()), (2, 2));

    let db = open(&dir, holding()).await;
    assert_eq!(files::list(&events_dir).unwrap(), before);
    assert_eq!(files::list(&beats_dir).unwrap(), beats_before);
    let read = db.events_after("u", 0, i64::MAX).await.unwrap();
    assert_eq!(read.len(), first.len(), "unread");
    let lacking = db
        .ledger
        .leases
        .lease_current(Kind::Events, &before)
        .await
        .unwrap();
    let lacking = db.ledger.events_lacking(lacking).await.unwrap();
    let lacking: Vec<usize> = lacking.into_iter().map(Result::unwrap).collect();
    assert_eq!(lacking, [0, second.len()], "what the log says it holds");

    // Its hour and day closed, it is still no merge's input.
    compact::compact(&db.ledger, now_ms() + 2 * 86_400_000)
        .await
        .unwrap();
    assert_eq!(files::list(&events_dir).unwrap(), before);
    let read = db.events_after("u", 0, i64::MAX).await.unwrap();
    assert_eq!(read.len(), first.len());

    // The phone sends them again.
    db.buffer_events("u", second.clone(), true).await.unwrap();
    written(&db, (first.len() + second.len()) as i64).await;
    assert_eq!(files::list(&events_dir).unwrap().len(), 3);
    drop(db);
    let db = open(&dir, holding()).await;
    let left = files::list(&events_dir).unwrap();
    assert_eq!(left.len(), 2);
    assert!(!left.contains(&before[1]), "written again, it goes");
    assert_eq!(files::list(&beats_dir).unwrap().len(), 2);
    let read = db.events_after("u", 0, i64::MAX).await.unwrap();
    assert_eq!(read.len(), first.len() + second.len());
}

/// The database from before a compaction names files that are gone, and
/// not the one their events went to: that one stays.
#[tokio::test]
async fn a_database_older_than_a_compaction_loses_nothing() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let mut all = Vec::new();
    for n in 0..3 {
        let events = phone.workout(now_ms() - 4 * 3_600_000 + n * 1_000_000, 1, true);
        all.extend(events.clone());
        db.buffer_events("u", events, true).await.unwrap();
        written(&db, all.len() as i64).await;
    }
    let older = copy_database(&db).await;
    compact::compact(&db.ledger, now_ms() + 2 * 86_400_000)
        .await
        .unwrap();
    db.ledger.leases.settled(0).await;
    db.ledger.stop_writing();
    drop(db);
    bring_files(&dir, &older);
    let dir = older;
    let events_dir = dir.join("events");
    let merged = files::list(&events_dir).unwrap();
    assert_eq!(merged.len(), 1);
    let beats = files::list(&dir.join("heart_rate")).unwrap();

    let db = open(&dir, holding()).await;
    assert_eq!(files::list(&events_dir).unwrap(), merged);
    assert_eq!(files::list(&dir.join("heart_rate")).unwrap(), beats);
    let ids: HashSet<String> = all.iter().map(|e| e.id.clone()).collect();
    assert_eq!(on_disk(&events_dir), ids);
    drop(db);
}

/// A rewrite in a database from before it was done, over the files it
/// wrote when it was: they are left, and it writes beside them.
#[tokio::test]
async fn a_rewrite_never_writes_over_a_file() {
    let (dir, first, second) = a_database_older_than_its_files().await;
    let events_dir = dir.join("events");
    let newer = files::list(&events_dir).unwrap().pop().unwrap();
    let there = "rewrite/proto-events/r-000000.parquet";
    std::fs::create_dir_all(events_dir.join("rewrite/proto-events")).unwrap();
    std::fs::rename(events_dir.join(newer), events_dir.join(there)).unwrap();
    let pool = sqlx::SqlitePool::connect(&format!("sqlite://{}/server.sqlite", dir.display()))
        .await
        .unwrap();
    sqlx::query("INSERT INTO ledger_rewrites (name) VALUES ('proto-events')")
        .execute(&pool)
        .await
        .unwrap();
    pool.close().await;

    let db = open(&dir, holding()).await;
    assert_eq!(
        files::list(&events_dir).unwrap(),
        ["rewrite/proto-events/r-000000-1.parquet", there],
        "the old file moved aside, the one there left"
    );
    let ids: HashSet<String> = first.iter().chain(&second).map(|e| e.id.clone()).collect();
    assert_eq!(on_disk(&events_dir), ids);
    let read = db.events_after("u", 0, i64::MAX).await.unwrap();
    assert_eq!(read.len(), first.len());
}

/// A new file is never written over one there.
#[test]
fn a_new_file_takes_a_name_no_file_has() {
    let dir = dir();
    let wanted = Path::new("date=2026-12-17/hour=01/b-1-000000.parquet");
    assert_eq!(files::unused(&dir, wanted), wanted);
    std::fs::create_dir_all(dir.join(wanted).parent().unwrap()).unwrap();
    std::fs::write(dir.join(wanted), b"kept").unwrap();
    assert_eq!(
        files::unused(&dir, wanted),
        Path::new("date=2026-12-17/hour=01/b-1-000000-1.parquet")
    );
}

/// Files set aside by a release that did so go through the same check, and
/// the folder goes with the last of them.
#[tokio::test]
async fn files_already_set_aside_are_checked_too() {
    let (dir, first, second) = a_database_older_than_its_files().await;
    let events_dir = dir.join("events");
    let newer = files::list(&events_dir).unwrap().pop().unwrap();
    let aside = events_dir.join("orphaned").join(&newer);
    std::fs::create_dir_all(aside.parent().unwrap()).unwrap();
    std::fs::rename(events_dir.join(&newer), &aside).unwrap();

    let db = open(&dir, holding()).await;
    assert!(aside.exists());
    db.buffer_events("u", second.clone(), true).await.unwrap();
    written(&db, (first.len() + second.len()) as i64).await;
    drop(db);
    let _db = open(&dir, holding()).await;
    assert!(!events_dir.join("orphaned").exists());
}

/// An account deleted while a file the index doesn't name may hold its
/// events: they are no reason to keep the file, however many times the
/// files are compacted first.
#[tokio::test]
async fn a_deleted_accounts_events_dont_keep_a_file() {
    let (dir, _, _) = a_database_older_than_its_files().await;
    let db = open(&dir, holding()).await;
    db.delete_user_account_and_data("u").await.unwrap();
    for _ in 0..2 {
        compact::compact(&db.ledger, now_ms() + 2 * 86_400_000)
            .await
            .unwrap();
    }
    drop(db);
    let _db = open(&dir, holding()).await;
    assert!(files::list(&dir.join("events")).unwrap().is_empty());
    assert!(files::list(&dir.join("heart_rate")).unwrap().is_empty());
}

/// A workout's heart rate recorded again replaces what was recorded
/// before, so a file with the earlier readings goes: the event that
/// recorded them is in the files the index names.
#[tokio::test]
async fn heart_rate_since_recorded_again_doesnt_keep_a_file() {
    let dir = dir();
    let db = open(&dir, holding()).await;
    let mut phone = Phone::new();
    let at = now_ms() - 8_000_000;
    let events = phone.workout(at, 1, true);
    db.buffer_events("u", events.clone(), true).await.unwrap();
    written(&db, events.len() as i64).await;
    let again = phone.write(at + 1_000_000, |call| {
        let samples = [WorkoutHeartRatePoint {
            sampled_at_ms: at + 700_000,
            bpm: 99.0,
        }];
        call.record_heart_rate(&started(&events), &samples).unwrap();
    });
    assert!(!again.is_empty());
    db.buffer_events("u", again.clone(), true).await.unwrap();
    written(&db, (events.len() + again.len()) as i64).await;
    let beats_dir = dir.join("heart_rate");
    assert_eq!(files::list(&beats_dir).unwrap().len(), 2);
    drop(db);
    let _db = open(&dir, holding()).await;
    assert_eq!(files::list(&beats_dir).unwrap().len(), 1);
}
