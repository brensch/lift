//! One account's own devices: caught up, kept in step, and cut off once
//! signed out, expired or deleted.

use super::*;

/// A heartbeat is answered with the head, so the phone knows the link
/// is alive.
#[tokio::test]
async fn a_heartbeat_is_answered() {
    let db = db().await;
    let channel = serve(db.clone()).await;
    let (_, token) = db
        .get_or_create_user_with_auth_session("carol")
        .await
        .unwrap();
    let mut link = Link::open(channel, &token).await;
    assert_eq!(link.head().await, 0, "caught up: there's nothing");
    link.up
        .send(SyncRequest {
            kind: Some(sync_request::Kind::Heartbeat(Heartbeat {})),
        })
        .await
        .unwrap();
    assert_eq!(link.head().await, 0, "the heartbeat's answer");
}

/// Deleting the account ends its open streams: a push after it is
/// refused, so the deleted log is not stored again.
#[tokio::test]
async fn a_deleted_account_cannot_push_again() {
    let db = db().await;
    let channel = serve(db.clone()).await;
    let (dave, token) = db
        .get_or_create_user_with_auth_session("dave")
        .await
        .unwrap();
    let mut link = Link::open(channel, &token).await;
    let mut phone = Phone::new();
    let (_, events) = phone.start_squats(now_ms());
    link.push(events).await;
    link.events_through(1).await;

    db.delete_user_account_and_data(&dave.id).await.unwrap();
    link.push(phone.log.clone()).await;
    let status = tokio::time::timeout(Duration::from_secs(5), async {
        loop {
            match link.down.message().await {
                Ok(Some(_)) => continue,
                Ok(None) => panic!("closed without a status"),
                Err(status) => return status,
            }
        }
    })
    .await
    .expect("the stream ends");
    assert_eq!(status.code(), tonic::Code::Unauthenticated);
    assert!(db
        .events_after(&dave.id, 0, i64::MAX)
        .await
        .unwrap()
        .is_empty());
}

/// The status a stream ends with, failing if anything comes down first.
async fn ends_unsent(link: &mut Link) -> Status {
    let next = tokio::time::timeout(Duration::from_secs(5), link.down.message())
        .await
        .expect("the stream ends");
    match next {
        Ok(Some(message)) => panic!("sent to a signed-out stream: {:?}", message.kind),
        Ok(None) => panic!("closed without a status"),
        Err(status) => status,
    }
}

/// Signing out ends the stream even when the phone sends nothing more:
/// whatever it would be sent next (a request to join, the account's
/// new events from another device, a partner's workout) is refused
/// instead.
#[tokio::test]
async fn a_signed_out_stream_is_sent_nothing_more() {
    let db = db().await;
    let channel = serve(db.clone()).await;
    let (erin, _) = db
        .get_or_create_user_with_auth_session("erin")
        .await
        .unwrap();
    let (frank, _) = db
        .get_or_create_user_with_auth_session("frank")
        .await
        .unwrap();
    db.join_session("s", &erin.id).await.unwrap();
    db.join_session("s", &frank.id).await.unwrap();

    for wake in ["join request", "own events", "partner events"] {
        let token = db.create_auth_session(&erin.id).await.unwrap();
        let mut link = Link::open(channel.clone(), &token).await;
        // Everything sent on connect has gone once the requests have.
        link.next(|kind| matches!(kind, sync_response::Kind::JoinRequests(_)).then_some(()))
            .await;

        db.delete_auth_session(&token).await.unwrap();
        let (_, events) = Phone::new().start_squats(now_ms());
        match wake {
            "join request" => {
                db.create_join_request("r1", &frank.id, &erin.id)
                    .await
                    .unwrap()
                    .unwrap();
            }
            "own events" => {
                db.push_events(&erin.id, events).await.unwrap();
            }
            _ => {
                db.push_events(&frank.id, events).await.unwrap();
            }
        }
        let status = ends_unsent(&mut link).await;
        assert_eq!(status.code(), tonic::Code::Unauthenticated, "{wake}");
    }
}

/// A device signed out while another of the account's devices trains
/// is sent none of what that one records: the stream ends instead.
#[tokio::test]
async fn a_signed_out_stream_hears_nothing_of_another_device() {
    let db = db().await;
    let channel = serve(db.clone()).await;
    let (hal, lost) = db
        .get_or_create_user_with_auth_session("hal")
        .await
        .unwrap();
    let kept = db.create_auth_session(&hal.id).await.unwrap();
    let mut stolen = Link::open(channel.clone(), &lost).await;
    stolen
        .next(|kind| matches!(kind, sync_response::Kind::JoinRequests(_)).then_some(()))
        .await;
    let mut phone = Link::open(channel, &kept).await;
    phone
        .next(|kind| matches!(kind, sync_response::Kind::JoinRequests(_)).then_some(()))
        .await;

    db.delete_auth_session(&lost).await.unwrap();
    let (_, events) = Phone::new().start_squats(1_000);
    phone.push(events).await;
    phone.events_through(1).await;
    let status = tokio::time::timeout(Duration::from_secs(5), async {
        loop {
            match stolen.down.message().await {
                Ok(Some(message)) => assert!(
                    !matches!(message.kind, Some(sync_response::Kind::Events(_))),
                    "another device's events reached a signed-out stream"
                ),
                Ok(None) => panic!("closed without a status"),
                Err(status) => return status,
            }
        }
    })
    .await
    .expect("the stream ends");
    assert_eq!(status.code(), tonic::Code::Unauthenticated);
}

/// A login that expires while its stream is open is told of by no
/// change: once the stream last found it good longer ago than it
/// trusts (a second in tests, a minute in production), the next thing
/// it would send ends it instead.
#[tokio::test]
async fn an_expired_stream_hears_nothing_of_another_device() {
    let db = db().await;
    let channel = serve(db.clone()).await;
    let (hal, token) = db
        .get_or_create_user_with_auth_session("hal")
        .await
        .unwrap();
    let mut link = Link::open(channel, &token).await;
    link.next(|kind| matches!(kind, sync_response::Kind::JoinRequests(_)).then_some(()))
        .await;

    sqlx::query("UPDATE logins SET expires_at = 0 WHERE user_id = ?")
        .bind(&hal.id)
        .execute(&db.read_pool)
        .await
        .unwrap();
    tokio::time::sleep(Duration::from_millis(1_200)).await;
    // Another device's workout, placed as its push would be.
    let (_, events) = Phone::new().start_squats(1_000);
    db.push_events(&hal.id, events).await.unwrap();
    let status = ends_unsent(&mut link).await;
    assert_eq!(status.code(), tonic::Code::Unauthenticated);
}

/// A device that connects gets everything after what it holds, in
/// pieces, and another of the same account's devices hears new events
/// as they are placed.
#[tokio::test]
async fn a_device_catches_up_and_hears_the_others() {
    let said = SAID as i64;
    let db = db().await;
    let channel = serve(db.clone()).await;
    let (gil, token) = db
        .get_or_create_user_with_auth_session("gil")
        .await
        .unwrap();
    let mut phone = Phone::new();
    let (started, first) = phone.start_squats(now_ms());
    let (_, beats) = phone.write(now_ms(), |call| {
        for n in 0..1_200 {
            call.record_heart_rate(
                &started.id,
                &[WorkoutHeartRatePoint {
                    sampled_at_ms: n,
                    bpm: 100.0,
                }],
            )
            .unwrap();
        }
    });
    db.push_events(&gil.id, [first, beats].concat())
        .await
        .unwrap();

    // A fresh install: everything, in pieces, in order.
    let mut tablet = Link::open(channel.clone(), &token).await;
    let all = tablet.events_through(1_201 + said).await;
    assert_eq!(
        all.iter().map(|e| e.seq).collect::<Vec<_>>(),
        (1..=1_201 + said).collect::<Vec<_>>()
    );
    assert_eq!(Account::fold(&all), phone.account);
    // A device that holds most of it: only the rest.
    let mut laptop = Link::open_after(channel, &token, 1_199 + said).await;
    assert_eq!(laptop.events_through(1_201 + said).await.len(), 2);

    // The phone writes; both other devices hear it.
    let (_, end) = phone.write(now_ms(), |call| {
        call.end_workout(EndWorkoutRequest {
            workout_id: started.id.clone(),
            ended_at_ms: 0,
            rating: None,
        })
        .unwrap()
    });
    db.push_events(&gil.id, end).await.unwrap();
    assert_eq!(tablet.events_through(1_202 + said).await.len(), 1);
    assert_eq!(laptop.events_through(1_202 + said).await.len(), 1);
}

/// A server restored from an older backup holds less than the phone.
/// Every app pushes what waits as it opens, before it hears the head;
/// placed then, those events would go ahead of the older ones the server
/// lost, which the phone sends again once it hears. So the stream tells
/// the head and ends unread, and the phone's next stream, opened at the
/// head, has its events placed in the order it recorded them, and sent
/// back.
#[tokio::test]
async fn a_server_behind_the_phone_gets_its_events_back_in_order() {
    let db = db().await;
    let channel = serve(db.clone()).await;
    let (gil, token) = db
        .get_or_create_user_with_auth_session("gil")
        .await
        .unwrap();
    let mut phone = Phone::new();
    let (started, held) = phone.start_squats(now_ms());
    let (_, lost) = phone.write(now_ms(), |call| {
        for n in 0..2 {
            call.record_heart_rate(
                &started.id,
                &[WorkoutHeartRatePoint {
                    sampled_at_ms: n,
                    bpm: 100.0,
                }],
            )
            .unwrap();
        }
    });
    let (_, waiting) = phone.write(now_ms(), |call| {
        call.end_workout(EndWorkoutRequest {
            workout_id: started.id.clone(),
            ended_at_ms: 0,
            rating: None,
        })
        .unwrap()
    });
    db.push_events(&gil.id, held.clone()).await.unwrap();
    let head = held.len() as i64;

    let confirmed = head + lost.len() as i64;
    let mut link = Link::open_after(channel.clone(), &token, confirmed).await;
    link.push(waiting.clone()).await;
    assert_eq!(link.head().await, head);
    let end = tokio::time::timeout(Duration::from_secs(5), link.down.message())
        .await
        .expect("the stream ends");
    assert!(matches!(end, Ok(None)), "ended, not {end:?}");
    assert_eq!(db.head(&gil.id).await.unwrap(), head, "nothing placed");

    // What the server lacks, then what waited, as the phone queues them.
    let mut link = Link::open_after(channel, &token, head).await;
    link.push([lost, waiting].concat()).await;
    let back = link.events_through(phone.log.len() as i64).await;
    let ids = |events: &[Event]| events.iter().map(|e| e.id.clone()).collect::<Vec<_>>();
    assert_eq!(ids(&back), ids(&phone.log[held.len()..]));
    let server = db.events_after(&gil.id, 0, i64::MAX).await.unwrap();
    assert_eq!(ids(&server), ids(&phone.log));
}

/// The stream needs a signed-in caller.
#[tokio::test]
async fn a_stranger_is_turned_away() {
    let channel = serve(db().await).await;
    let (_up, rx) = mpsc::channel::<SyncRequest>(1);
    let status = SyncServiceClient::new(channel)
        .sync(authed("nope", ReceiverStream::new(rx)))
        .await
        .unwrap_err();
    assert_eq!(status.code(), tonic::Code::Unauthenticated);
}
