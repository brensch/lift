//! Heart rate, from gathered to kept.

use super::*;

#[test]
fn heart_rate_is_recorded_once_when_the_workout_ends() {
    let path = temp("hr");
    let mut store = Store::open(&path, U1, "").unwrap();
    let home = onboard(&mut store);
    let started = start(&mut store, &home.templates[0].id);
    let before = store.pending().unwrap().len();
    heart_rate(&mut store, &started.id, &[1_000, 3_000], 2_001_000);
    heart_rate(&mut store, &started.id, &[3_000, 5_000], 2_002_000);
    assert_eq!(
        store.pending().unwrap().len(),
        before,
        "gathered, not recorded"
    );
    // Kept through a restart, and shown while the workout runs.
    let mut store = Store::open(&path, U1, "").unwrap();
    assert_eq!(
        shown_heart_rate(&mut store, &started.id),
        vec![1_000, 3_000, 5_000]
    );

    end(&mut store, &started.id, 2_010_000);
    let recorded: Vec<Event> = store
        .pending()
        .unwrap()
        .into_iter()
        .filter(|e| matches!(e.fact, schlift_core::events::Fact::HeartRateRecorded(_)))
        .collect();
    assert_eq!(recorded.len(), 1, "one event, the whole workout");
    assert_eq!(
        shown_heart_rate(&mut store, &started.id),
        vec![1_000, 3_000, 5_000]
    );
    let gathered: i64 = store
        .conn
        .query_row("SELECT COUNT(*) FROM heart_rate", [], |r| r.get(0))
        .unwrap();
    assert_eq!(gathered, 0, "nothing left gathered");
    // A late reading after the end is recorded too, with the rest.
    heart_rate(&mut store, &started.id, &[7_000], 2_020_000);
    any_call(&mut store);
    assert_eq!(
        shown_heart_rate(&mut store, &started.id),
        vec![1_000, 3_000, 5_000, 7_000]
    );
    assert_eq!(Store::open(&path, U1, "").unwrap().account, store.account);
}

#[test]
fn heart_rate_goes_with_a_discarded_workout() {
    let mut store = Store::open(&temp("discard"), U1, "").unwrap();
    let home = onboard(&mut store);
    let started = start(&mut store, &home.templates[0].id);
    heart_rate(&mut store, &started.id, &[1_000, 2_000], 2_001_000);
    store
        .call(
            "DiscardWorkout",
            &schlift_core::pb::DiscardWorkoutRequest {
                workout_id: started.id.clone(),
            }
            .encode_to_vec(),
            2_002_000,
        )
        .unwrap();
    let gathered: i64 = store
        .conn
        .query_row("SELECT COUNT(*) FROM heart_rate", [], |r| r.get(0))
        .unwrap();
    assert_eq!(gathered, 0);
    assert!(store.account.workout(&started.id).is_none());
}

/// A workout's heart rate the server placed while the app was closed
/// (the end pushed, the app gone before it came back) isn't lost with
/// the account whole, which leaves heart rate out: it is kept apart.
#[test]
fn heart_rate_the_server_holds_survives_the_account_whole() {
    let mut server = Vec::new();
    let path = temp("hr-whole");
    let mut phone = Store::open(&path, U1, "").unwrap();
    let home = onboard(&mut phone);
    let started = start(&mut phone, &home.templates[0].id);
    heart_rate(&mut phone, &started.id, &[1_000, 3_000], 2_001_000);
    end(&mut phone, &started.id, 2_010_000);
    // Pushed and written; the app closed before they came back.
    let waiting = phone.pending().unwrap();
    push(&mut server, waiting.clone());
    let mut phone = Store::open(&path, U1, "").unwrap();
    let snapshot = schlift_core::snapshot::snapshot(
        &Account::fold_without_heart_rate(&server),
        server.len() as i64,
    );
    let held: Vec<String> = waiting.iter().map(|e| e.id.clone()).collect();
    phone
        .receive_account(
            &snapshot,
            server.len() as i64,
            &server.last().unwrap().id,
            &held,
        )
        .unwrap();
    assert_eq!(
        shown_heart_rate(&mut phone, &started.id),
        vec![1_000, 3_000]
    );
    // Kept apart: nothing to record again.
    any_call(&mut phone);
    assert!(phone.pending().unwrap().is_empty());
    let mut phone = Store::open(&path, U1, "").unwrap();
    assert_eq!(
        shown_heart_rate(&mut phone, &started.id),
        vec![1_000, 3_000]
    );
}

/// The server's whole account, as it sends one: no heart rate.
fn whole(phone: &mut Store, server: &[Event]) {
    let snapshot = schlift_core::snapshot::snapshot(
        &Account::fold_without_heart_rate(server),
        server.len() as i64,
    );
    phone
        .receive_account(
            &snapshot,
            server.len() as i64,
            &server.last().unwrap().id,
            &[],
        )
        .unwrap();
}

/// The account whole long after a workout was placed (an app update,
/// a phone behind) leaves its heart rate as it was: it is kept apart,
/// and the account in memory holds none.
#[test]
fn heart_rate_outlives_any_account_whole() {
    let path = temp("hr-outlives");
    let mut server = Vec::new();
    let (mut phone, workout) = settled_workout(&path, &mut server);
    whole(&mut phone, &server);
    assert_eq!(shown_heart_rate(&mut phone, &workout), vec![1_000, 3_000]);
    assert!(phone
        .account
        .workouts
        .iter()
        .all(|w| w.heart_rate.is_empty()));
    drop(phone);
    let mut phone = Store::open(&path, U1, "").unwrap();
    assert_eq!(shown_heart_rate(&mut phone, &workout), vec![1_000, 3_000]);
}

/// A file from before heart rate was kept apart: its base held it.
/// Opened, the readings move out, and the base is written without them.
#[test]
fn a_base_holding_heart_rate_moves_it_out() {
    let path = temp("hr-move");
    let mut server = Vec::new();
    let (phone, workout) = settled_workout(&path, &mut server);
    drop(phone);
    let conn = Connection::open(&path).unwrap();
    let seq: i64 = conn
        .query_row("SELECT seq FROM base", [], |r| r.get(0))
        .unwrap();
    let old = schlift_core::snapshot::snapshot(&Account::fold(&server[..seq as usize]), seq);
    conn.execute("UPDATE base SET state = ?", [old]).unwrap();
    conn.execute_batch(
        "DELETE FROM workout_heart_rate; DELETE FROM meta WHERE key = 'heart_rate_kept';",
    )
    .unwrap();
    drop(conn);
    let mut phone = Store::open(&path, U1, "").unwrap();
    assert_eq!(shown_heart_rate(&mut phone, &workout), vec![1_000, 3_000]);
    let state: Vec<u8> = phone
        .conn
        .query_row("SELECT state FROM base", [], |r| r.get(0))
        .unwrap();
    let (base, _) = schlift_core::snapshot::restore(&state).unwrap();
    assert!(base.workouts.iter().all(|w| w.heart_rate.is_empty()));
}

/// Readings heard after the end (a watch catching up) are recorded
/// with those before, not in their place; a thrown-away workout's go.
#[test]
fn late_readings_join_and_a_discard_takes_them() {
    let path = temp("hr-late");
    let mut server = Vec::new();
    let (mut phone, workout) = settled_workout(&path, &mut server);
    whole(&mut phone, &server);
    heart_rate(&mut phone, &workout, &[5_000], 2_100_000);
    any_call(&mut phone);
    assert_eq!(
        shown_heart_rate(&mut phone, &workout),
        vec![1_000, 3_000, 5_000]
    );
    phone
        .call(
            "DiscardWorkout",
            &schlift_core::pb::DiscardWorkoutRequest {
                workout_id: workout.clone(),
            }
            .encode_to_vec(),
            2_200_000,
        )
        .unwrap();
    let kept: i64 = phone
        .conn
        .query_row("SELECT COUNT(*) FROM workout_heart_rate", [], |r| r.get(0))
        .unwrap();
    assert_eq!(kept, 0);
}

/// The server fills in what a phone lacks: heart rate where none is
/// kept, and "none" only for a workout ended an hour ago (its events
/// are on the server's disk by then).
#[test]
fn heart_rate_from_the_server_fills_in() {
    let path = temp("hr-fill");
    let mut server = Vec::new();
    let (mut phone, workout) = settled_workout(&path, &mut server);
    phone
        .conn
        .execute("DELETE FROM workout_heart_rate", [])
        .unwrap();
    let ask = |phone: &mut Store| -> Vec<String> {
        let answer = phone.call("ListHeartRates", &[], 2_020_000).unwrap();
        ListHeartRatesResponse::decode(answer.as_slice())
            .unwrap()
            .workout_ids
    };
    assert_eq!(ask(&mut phone), vec![workout.clone()]);
    let keep = |phone: &mut Store, req: KeepHeartRatesRequest, now: i64| {
        phone
            .call("KeepHeartRates", &req.encode_to_vec(), now)
            .unwrap();
    };
    // Too soon to say it has none: asked again.
    let none = KeepHeartRatesRequest {
        heart_rates: Vec::new(),
        none: vec![workout.clone()],
    };
    keep(&mut phone, none.clone(), 2_020_000);
    assert_eq!(ask(&mut phone), vec![workout.clone()]);
    // A server that keeps them in a shape this app can't read answers with
    // the workout and no readings: asked again, once it can.
    let unread = KeepHeartRatesRequest {
        heart_rates: vec![schlift_core::pb::RecordedHeartRate {
            workout_id: workout.clone(),
            ..Default::default()
        }],
        none: Vec::new(),
    };
    keep(&mut phone, unread, 2_010_000 + 3_600_001);
    assert_eq!(ask(&mut phone), vec![workout.clone()]);
    // An hour on: none, and not asked again.
    keep(&mut phone, none, 2_010_000 + 3_600_001);
    assert!(ask(&mut phone).is_empty());
    assert!(shown_heart_rate(&mut phone, &workout).is_empty());
    // What the server sends is kept over "none".
    let base = start_ms(&phone, &workout);
    let recorded = HeartRateRecorded::new(
        &workout,
        &[WorkoutHeartRatePoint {
            sampled_at_ms: base + 2_000,
            bpm: 130.0,
        }],
    );
    let sent = schlift_core::pb::RecordedHeartRate {
        workout_id: workout.clone(),
        start_ms: recorded.start_ms,
        gaps_ms: recorded.gaps_ms,
        bpm_changes: recorded.bpm_changes,
    };
    keep(
        &mut phone,
        KeepHeartRatesRequest {
            heart_rates: vec![sent],
            none: Vec::new(),
        },
        2_020_000,
    );
    assert_eq!(shown_heart_rate(&mut phone, &workout), vec![2_000]);
}
