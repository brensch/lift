//! Opening with `open`: a device that folds by the server's rules and is
//! new or far behind gets its account whole; one on other rules, or just
//! behind, gets the events.

use super::*;

/// A history of `workouts` short workouts, as one phone records them.
fn history(workouts: usize) -> (Phone, Vec<Event>) {
    let mut phone = Phone::new();
    let mut all = Vec::new();
    for n in 0..workouts {
        let at = 1_700_000_000_000 + n as i64 * 86_400_000;
        let (started, events) = phone.start_squats(at);
        all.extend(events);
        let (_, ended) = phone.write(at + 600_000, |call| {
            call.end_workout(EndWorkoutRequest {
                workout_id: started.id.clone(),
                ended_at_ms: at + 600_000,
                rating: None,
            })
            .unwrap()
        });
        all.extend(ended);
    }
    (phone, all)
}

#[tokio::test]
async fn a_new_device_on_the_same_rules_gets_its_account_whole() {
    let db = db().await;
    let token = db.create_auth_session("u1").await.unwrap();
    let (phone, events) = history(300);
    let (placed, waiting) = events.split_at(events.len() - 4);
    db.push_events("u1", placed.to_vec()).await.unwrap();
    let channel = serve(db.clone()).await;
    // It recorded the last four (two placed already, unheard; two not).
    let mut pending_ids: Vec<String> = placed[placed.len() - 2..]
        .iter()
        .map(|e| e.id.clone())
        .collect();
    pending_ids.extend(waiting.iter().map(|e| e.id.clone()));
    let mut link = Link::open_with(
        channel,
        &token,
        SyncOpen {
            after_seq: 0,
            fold: schlift_core::FOLD.to_string(),
            pending_ids: pending_ids.clone(),
            last_id: String::new(),
        },
    )
    .await;
    let state = link
        .next(|kind| match kind {
            sync_response::Kind::Account(a) => Some(a),
            _ => None,
        })
        .await;
    assert_eq!(state.seq, placed.len() as i64);
    assert_eq!(
        state.placed_ids,
        pending_ids[..2].to_vec(),
        "the two it holds"
    );
    let (account, seq) = schlift_core::snapshot::restore(&state.snapshot).unwrap();
    assert_eq!(seq, state.seq);
    assert!(account == Account::fold_without_heart_rate(placed));
    // Where it is now: nothing before it is sent again.
    // Its waiting ones go up and come back placed after the snapshot.
    link.push(events[events.len() - 4..].to_vec()).await;
    let back = link.events_through(events.len() as i64 - 2).await;
    assert_eq!(
        back.iter().map(|e| e.id.clone()).collect::<Vec<_>>(),
        waiting.iter().map(|e| e.id.clone()).collect::<Vec<_>>(),
        "only the two not placed, once"
    );
    drop(phone);
}

/// A server restored from an older backup that has placed others'
/// events since: the device's last event isn't its at that seq, so
/// it gets this server's account whole rather than events onto a
/// history that parted.
#[tokio::test]
async fn a_device_whose_history_parted_gets_the_account_whole() {
    let db = db().await;
    let token = db.create_auth_session("u1").await.unwrap();
    let (_, events) = history(20);
    db.push_events("u1", events.clone()).await.unwrap();
    let channel = serve(db.clone()).await;
    let mut link = Link::open_with(
        channel,
        &token,
        SyncOpen {
            after_seq: 10,
            fold: schlift_core::FOLD.to_string(),
            pending_ids: Vec::new(),
            last_id: "an event this server never placed there".to_string(),
        },
    )
    .await;
    let state = link
        .next(|kind| match kind {
            sync_response::Kind::Account(a) => Some(a),
            _ => None,
        })
        .await;
    assert_eq!(state.seq, events.len() as i64);
    assert_eq!(state.last_id, events.last().unwrap().id);
}

/// A device opening current (it holds the head), by these rules.
async fn open_current(db: &ServerDb, channel: Channel, token: &str, pending: &[Event]) -> Link {
    let (head, last_id) = db.last_written("u1").await.unwrap();
    let open = SyncOpen {
        after_seq: head,
        fold: schlift_core::FOLD.to_string(),
        pending_ids: pending.iter().map(|e| e.id.clone()).collect(),
        last_id,
    };
    let mut link = Link::open_with(channel, token, open).await;
    assert_eq!(link.head().await, head);
    link
}

/// The server told to take `events` again by a device that is
/// current: none is placed twice, and the device hears which it may
/// let go.
async fn resent_once(db: &ServerDb, link: &mut Link, events: &[Event], all: &[Event]) {
    link.push(events.to_vec()).await;
    let state = link
        .next(|kind| match kind {
            sync_response::Kind::Account(a) => Some(a),
            _ => None,
        })
        .await;
    let mut told = state.placed_ids.clone();
    let mut sent: Vec<String> = events.iter().map(|e| e.id.clone()).collect();
    told.sort();
    sent.sort();
    assert_eq!(told, sent, "every one is known");
    db.flush().await.unwrap();
    let stored = db.events_after("u1", 0, i64::MAX).await.unwrap();
    assert_eq!(
        stored.iter().map(|e| &e.id).collect::<Vec<_>>(),
        all.iter().map(|e| &e.id).collect::<Vec<_>>(),
        "each event once"
    );
}

/// An old export imported on a phone that is current: its events,
/// long written, go up again on an open stream, and after one.
#[tokio::test]
async fn an_old_export_sent_up_by_a_current_device_is_placed_once() {
    let db = db().await;
    let token = db.create_auth_session("u1").await.unwrap();
    let (_, events) = history(30);
    db.push_events("u1", events.clone()).await.unwrap();
    let channel = serve(db.clone()).await;
    let export = &events[..20];
    let mut link = open_current(&db, channel.clone(), &token, export).await;
    resent_once(&db, &mut link, export, &events).await;
    // Again on the same stream: not its first push.
    resent_once(&db, &mut link, export, &events).await;
}

/// An export from further back than the ids kept with the snapshot,
/// sent up in pieces smaller than them.
#[tokio::test]
async fn an_export_from_long_ago_is_placed_once() {
    let db = db().await;
    let token = db.create_auth_session("u1").await.unwrap();
    let (_, events) = history(1_100);
    db.push_events("u1", events.clone()).await.unwrap();
    let channel = serve(db.clone()).await;
    let mut link = open_current(&db, channel.clone(), &token, &[]).await;
    resent_once(&db, &mut link, &events[..20], &events).await;
    // A phone that imported opens from nothing, naming what waits.
    let open = SyncOpen {
        after_seq: 0,
        fold: schlift_core::FOLD.to_string(),
        pending_ids: events[..20].iter().map(|e| e.id.clone()).collect(),
        last_id: events.last().unwrap().id.clone(),
    };
    let mut link = Link::open_with(channel, &token, open).await;
    let state = link
        .next(|kind| match kind {
            sync_response::Kind::Account(a) => Some(a),
            _ => None,
        })
        .await;
    assert_eq!(state.placed_ids.len(), 20);
}

/// A phone whose link drops as its events are written: the new
/// stream opens before the write, and its push lands after.
#[tokio::test]
async fn events_written_between_an_open_and_its_push_are_placed_once() {
    let db = db().await;
    let token = db.create_auth_session("u1").await.unwrap();
    let (_, mut events) = history(3);
    db.push_events("u1", events[..4].to_vec()).await.unwrap();
    let now = now_ms();
    for event in &mut events {
        event.at_ms = now;
    }
    let channel = serve(db.clone()).await;
    let waiting = &events[4..];
    let link = open_current(&db, channel, &token, waiting).await;
    db.buffer_events("u1", waiting.to_vec(), false)
        .await
        .unwrap();
    db.flush().await.unwrap();
    link.push(waiting.to_vec()).await;
    tokio::time::sleep(Duration::from_millis(300)).await;
    db.flush().await.unwrap();
    let stored = db.events_after("u1", 0, i64::MAX).await.unwrap();
    assert_eq!(
        stored.iter().map(|e| &e.id).collect::<Vec<_>>(),
        events.iter().map(|e| &e.id).collect::<Vec<_>>(),
        "each event once"
    );
}

/// A new phone signing in to an account it doesn't hold gets the
/// account whole, then the head as events, nothing in them: what
/// tells it it has caught up and may send what it records.
#[tokio::test]
async fn a_new_phone_hears_the_head_after_the_account() {
    let db = db().await;
    let token = db.create_auth_session("u1").await.unwrap();
    let (_, events) = history(20);
    db.push_events("u1", events.clone()).await.unwrap();
    let channel = serve(db.clone()).await;
    let mut link = Link::open_with(
        channel,
        &token,
        SyncOpen {
            after_seq: 0,
            fold: schlift_core::FOLD.to_string(),
            pending_ids: Vec::new(),
            last_id: String::new(),
        },
    )
    .await;
    let state = link
        .next(|kind| match kind {
            sync_response::Kind::Account(a) => Some(a),
            _ => None,
        })
        .await;
    assert_eq!(state.seq, events.len() as i64);
    let head = link
        .next(|kind| match kind {
            sync_response::Kind::Events(e) => Some(e),
            _ => None,
        })
        .await;
    assert!(head.packed.is_empty());
    assert_eq!(head.head, state.seq);
}

/// An app folding by other rules (a release on its way out, or in)
/// can't read this server's account whole: it gets the events it
/// lacks from the files and folds them itself. One whose history
/// parted from this server's can't be caught up so: it updates.
/// One on these rules just behind (another device wrote since)
/// gets the account whole: no events are read from the files.
#[tokio::test]
async fn other_rules_get_events_and_one_behind_gets_the_account_whole() {
    let db = db().await;
    let token = db.create_auth_session("u1").await.unwrap();
    let (_, events) = history(300);
    db.push_events("u1", events.clone()).await.unwrap();
    let channel = serve(db.clone()).await;
    let mut old = Link::open_with(
        channel.clone(),
        &token,
        SyncOpen {
            after_seq: 100,
            fold: "an older core".to_string(),
            pending_ids: Vec::new(),
            last_id: events[99].id.clone(),
        },
    )
    .await;
    let caught_up = old.events_through(events.len() as i64).await;
    assert_eq!(
        caught_up.iter().map(|e| e.id.clone()).collect::<Vec<_>>(),
        events[100..]
            .iter()
            .map(|e| e.id.clone())
            .collect::<Vec<_>>(),
        "the events after its own, from the files"
    );
    let mut parted = Link::open_with(
        channel.clone(),
        &token,
        SyncOpen {
            after_seq: 100,
            fold: "an older core".to_string(),
            pending_ids: Vec::new(),
            last_id: "an event this server never placed there".to_string(),
        },
    )
    .await;
    let status = tokio::time::timeout(Duration::from_secs(5), parted.down.message())
        .await
        .unwrap()
        .unwrap_err();
    assert_eq!(status.code(), tonic::Code::FailedPrecondition);
    assert_eq!(status.message(), "app_update_required");
    let behind = events.len() as i64 - 10;
    let mut link = Link::open_with(
        channel,
        &token,
        SyncOpen {
            after_seq: behind,
            fold: schlift_core::FOLD.to_string(),
            pending_ids: Vec::new(),
            last_id: events[behind as usize - 1].id.clone(),
        },
    )
    .await;
    let state = link
        .next(|kind| match kind {
            sync_response::Kind::Account(a) => Some(a),
            _ => None,
        })
        .await;
    assert_eq!(state.seq, events.len() as i64);
    assert_eq!(state.last_id, events.last().unwrap().id);
}
