//! Events pushed, placed and folded on the server.

use super::*;

/// What the server holds for `u1`, in order.
async fn held(db: &ServerDb) -> Vec<Event> {
    db.events_after("u1", 0, i64::MAX).await.unwrap()
}

#[tokio::test]
async fn pushed_events_fold_into_the_same_account() {
    let db = db().await;
    let mut phone = Phone::new();
    let (started, events) = phone.start_squats(1_000);
    let pushed = db.push_events("u1", events).await.unwrap();
    assert_eq!(
        pushed.iter().map(|e| e.seq).collect::<Vec<_>>(),
        (1..=SAID as i64 + 1).collect::<Vec<_>>()
    );

    let server = db.read_account("u1", Clone::clone).await.unwrap();
    let without_heart_rate = Account {
        without_heart_rate: true,
        ..phone.account.clone()
    };
    assert_eq!(
        server, without_heart_rate,
        "the server folds what the phone did"
    );
    assert_eq!(server.active_workout_id, started.id);
}

#[tokio::test]
async fn a_resent_batch_is_placed_once() {
    let db = db().await;
    let mut phone = Phone::new();
    let (_, first) = phone.start_squats(1_000);
    let (_, second) = phone.write(1_100, |call| {
        call.update_setting(UpdateSettingRequest {
            setting: Some(UserSetting {
                setting: Some(user_setting::Setting::WeightUnit(WeightUnitConfig {
                    unit: WeightUnit::Kg as i32,
                })),
            }),
        })
        .unwrap()
    });
    assert_eq!(
        db.push_events("u1", first.clone()).await.unwrap().len(),
        SAID + 1
    );
    // The whole outbox again, twice: what's held is skipped.
    let all: Vec<Event> = first.into_iter().chain(second).collect();
    let pushed = db.push_events("u1", all.clone()).await.unwrap();
    assert_eq!(
        pushed.iter().map(|e| e.seq).collect::<Vec<_>>(),
        [SAID as i64 + 2]
    );
    let again = db.push_events("u1", all).await.unwrap();
    assert!(again.is_empty());
    let ids: Vec<&str> = phone.log.iter().map(|e| e.id.as_str()).collect();
    let server = held(&db).await;
    assert_eq!(
        server.iter().map(|e| e.id.as_str()).collect::<Vec<_>>(),
        ids
    );
    assert_eq!(
        server.iter().map(|e| e.seq).collect::<Vec<_>>(),
        (1..=SAID as i64 + 2).collect::<Vec<_>>()
    );
}

#[tokio::test]
async fn two_devices_events_are_placed_in_the_order_they_arrive() {
    let db = db().await;
    let mut phone = Phone::new();
    let mut tablet = Phone::new();
    let (_, started) = phone.start_squats(1_000);
    let (_, setting) = tablet.write(1_050, |call| {
        call.update_setting(UpdateSettingRequest {
            setting: Some(UserSetting {
                setting: Some(user_setting::Setting::WeightUnit(WeightUnitConfig {
                    unit: WeightUnit::Kg as i32,
                })),
            }),
        })
        .unwrap()
    });
    db.push_events("u1", setting.clone()).await.unwrap();
    db.push_events("u1", started.clone()).await.unwrap();
    let server = held(&db).await;
    assert_eq!(
        server.iter().map(|e| e.id.as_str()).collect::<Vec<_>>(),
        setting
            .iter()
            .chain(&started)
            .map(|e| e.id.as_str())
            .collect::<Vec<_>>()
    );
    assert_eq!(
        db.read_account("u1", Clone::clone).await.unwrap(),
        Account::fold_without_heart_rate(&server),
        "the server's account is the fold of its order"
    );
}

#[tokio::test]
async fn a_push_after_the_account_is_deleted_stores_nothing() {
    let db = db().await;
    let mut phone = Phone::new();
    let (_, first) = phone.start_squats(1_000);
    db.push_events("u1", first).await.unwrap();
    db.delete_user_account_and_data("u1").await.unwrap();
    let (_, events) = Phone::new().start_squats(1_000);
    assert!(db.push_events("u1", events).await.is_err());
    assert!(held(&db).await.is_empty());
}

/// The largest push a phone may send, and the same again (an outbox
/// resent whole), each placed in seconds, not minutes: the write connection is
/// everyone's, so a push that holds it long stalls every other push.
#[tokio::test]
async fn the_largest_push_is_placed_quickly_and_once() {
    let db = db().await;
    let events: Vec<Event> = (0..schlift_core::sync::MAX_EVENTS_PER_PUSH)
        .map(|n| Event {
            seq: 0,
            id: format!("{:036}", n),
            at_ms: 1_000,
            fact: schlift_core::events::Fact::WorkoutDiscarded(
                schlift_core::events::WorkoutDiscarded {
                    workout_id: "w".into(),
                    ..Default::default()
                },
            ),
        })
        .collect();
    for expected in [events.len(), 0] {
        let started = std::time::Instant::now();
        let pushed = db.push_events("u1", events.clone()).await.unwrap();
        assert_eq!(pushed.len(), expected);
        let took = started.elapsed();
        assert!(took < Duration::from_secs(30), "a push took {took:?}");
    }
    assert_eq!(db.head("u1").await.unwrap(), events.len() as i64);
}

#[tokio::test]
async fn events_read_back_as_they_were_pushed() {
    let db = db().await;
    let mut phone = Phone::new();
    let (_, events) = phone.start_squats(1_000);
    db.push_events("u1", events).await.unwrap();
    let server = held(&db).await;
    assert_eq!(unpack(&pack(&server)).unwrap(), server);
    assert_eq!(Account::fold(&server), phone.account);
}
