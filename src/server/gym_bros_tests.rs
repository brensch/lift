//! GetGymBroStats and Motivate through the real handlers, on a real
//! `ServerDb` in a temp directory.

use super::*;
use crate::db::{Change, Topic};

fn authed<T>(token: &str, msg: T) -> Request<T> {
    let mut req = Request::new(msg);
    req.metadata_mut()
        .insert("x-session-token", token.parse().unwrap());
    req
}

async fn setup() -> ServerMultiplayerService {
    let dir = std::env::temp_dir().join(format!("lift-gym-bros-test-{}", Uuid::new_v4()));
    ServerMultiplayerService {
        db: ServerDb::new_in_dir(&dir).await.unwrap(),
    }
}

async fn user(svc: &ServerMultiplayerService, name: &str) -> (String, String) {
    let (u, token) = svc
        .db
        .get_or_create_user_with_auth_session(name)
        .await
        .unwrap();
    (u.id, token)
}

/// `user_id` starts a workout called Push, now.
async fn start_training(svc: &ServerMultiplayerService, user_id: &str) {
    let mut account = svc.db.read_account(user_id, Clone::clone).await.unwrap();
    let mut call = schlift_core::api::Call::new(&mut account, now_ms(), Uuid::new_v4().to_string());
    call.start_workout(StartWorkoutRequest {
        exercises: vec!["pull_up".to_string()],
        name: "Push".to_string(),
        ..Default::default()
    })
    .unwrap();
    let events = std::mem::take(&mut call.events);
    svc.db.push_events(user_id, events).await.unwrap();
}

fn motivate(token: &str, to: &str, text: &str) -> Request<MotivateRequest> {
    authed(
        token,
        MotivateRequest {
            user_id: to.to_string(),
            text: text.to_string(),
        },
    )
}

fn reason(status: &Status) -> &str {
    status
        .metadata()
        .get("x-reason")
        .and_then(|v| v.to_str().ok())
        .unwrap_or("")
}

/// Only a gym bro, only while they train, in 140 characters, once every
/// five minutes; it reaches their stream as one line, and nobody else's.
#[tokio::test]
async fn motivating_is_for_a_gym_bro_training_now_once_in_five_minutes() {
    let svc = setup().await;
    let (alice_id, alice_tok) = user(&svc, "alice").await;
    let (bob_id, bob_tok) = user(&svc, "bob").await;
    let (carol_id, _) = user(&svc, "carol").await;
    let mut bobs = svc.db.watch(Topic::User(bob_id.clone()));
    let mut carols = svc.db.watch(Topic::User(carol_id));

    let stranger = svc
        .motivate(motivate(&alice_tok, &bob_id, "Lift!"))
        .await
        .unwrap_err();
    assert_eq!(stranger.code(), tonic::Code::PermissionDenied);
    assert_eq!(reason(&stranger), "not_friends");

    svc.db.befriend(&alice_id, &bob_id).await.unwrap();
    let resting = svc
        .motivate(motivate(&alice_tok, &bob_id, "Lift!"))
        .await
        .unwrap_err();
    assert_eq!(resting.code(), tonic::Code::FailedPrecondition);
    assert_eq!(reason(&resting), "not_training");

    start_training(&svc, &bob_id).await;
    let long = "a".repeat(141);
    assert_eq!(
        svc.motivate(motivate(&alice_tok, &bob_id, &long))
            .await
            .unwrap_err()
            .code(),
        tonic::Code::InvalidArgument
    );
    assert_eq!(
        svc.motivate(motivate(&alice_tok, &bob_id, "   "))
            .await
            .unwrap_err()
            .code(),
        tonic::Code::InvalidArgument
    );
    assert_eq!(
        svc.motivate(motivate(&bob_tok, &bob_id, "Me!"))
            .await
            .unwrap_err()
            .code(),
        tonic::Code::InvalidArgument,
        "not yourself"
    );

    let typed = format!("One\n\n\n\nmore  {}", "b".repeat(131));
    svc.motivate(motivate(&alice_tok, &bob_id, &typed))
        .await
        .unwrap();
    let heard = loop {
        match bobs.recv().await.unwrap() {
            Change::Motivated(m) => break m,
            _ => continue,
        }
    };
    assert_eq!(heard.text, format!("One more {}", "b".repeat(131)));
    while let Ok(change) = carols.try_recv() {
        assert!(
            !matches!(change, Change::Motivated(_)),
            "Carol hears nothing"
        );
    }
    assert_eq!(heard.from.as_ref().unwrap().id, alice_id);
    assert_eq!(heard.from.as_ref().unwrap().body_weight_kg, 0.0);

    let again = svc
        .motivate(motivate(&alice_tok, &bob_id, "More!"))
        .await
        .unwrap_err();
    assert_eq!(again.code(), tonic::Code::ResourceExhausted);
    assert_eq!(reason(&again), "motivated_recently");

    // Her page of Bob says how long that lasts; his of her, nothing.
    let wait = async |token: &str, of: &str| {
        svc.get_gym_bro_stats(authed(
            token,
            GetGymBroStatsRequest {
                user_ids: vec![of.to_string()],
                ..Default::default()
            },
        ))
        .await
        .unwrap()
        .into_inner()
        .bros[0]
            .motivate_in_seconds
    };
    assert!((290..=300).contains(&wait(&alice_tok, &bob_id).await));
    assert_eq!(wait(&bob_tok, &alice_id).await, 0);
}

/// Each gym bro's card with what they're training, the caller's own, and
/// nobody who isn't a gym bro; asked for one, only that one.
#[tokio::test]
async fn gym_bro_stats_are_the_callers_gym_bros_and_their_own() {
    let svc = setup().await;
    let (alice_id, alice_tok) = user(&svc, "alice").await;
    let (bob_id, _) = user(&svc, "bob").await;
    let (carol_id, _) = user(&svc, "carol").await;
    let (dave_id, _) = user(&svc, "dave").await;
    svc.db.befriend(&alice_id, &bob_id).await.unwrap();
    svc.db.befriend(&alice_id, &carol_id).await.unwrap();
    start_training(&svc, &bob_id).await;
    start_training(&svc, &dave_id).await;

    let ask = |user_ids: Vec<String>| {
        let svc = svc.clone();
        let token = alice_tok.clone();
        async move {
            svc.get_gym_bro_stats(authed(
                &token,
                GetGymBroStatsRequest {
                    user_ids,
                    utc_offset_seconds: 3600,
                },
            ))
            .await
            .unwrap()
            .into_inner()
        }
    };
    let all = ask(vec![]).await;
    let ids: std::collections::BTreeSet<_> = all
        .bros
        .iter()
        .map(|b| b.user.as_ref().unwrap().id.clone())
        .collect();
    assert_eq!(ids, [bob_id.clone(), carol_id.clone()].into(), "not Dave");
    assert!(all.mine.as_ref().unwrap().warming_up);
    let bob = all
        .bros
        .iter()
        .find(|b| b.user.as_ref().unwrap().id == bob_id)
        .unwrap();
    assert!(bob.training);
    assert_eq!(bob.workout_name, "Push");
    let carol = all
        .bros
        .iter()
        .find(|b| b.user.as_ref().unwrap().id == carol_id)
        .unwrap();
    assert!(!carol.training);
    assert_eq!(carol.workout_name, "");

    let one = ask(vec![carol_id.clone(), dave_id.clone()]).await;
    assert_eq!(one.bros.len(), 1, "Dave isn't hers to ask about");
    assert_eq!(one.bros[0].user.as_ref().unwrap().id, carol_id);
}

/// A page has all it shows, asked for by id: the totals, the achievements
/// and both sides of training together. The leaderboard has none of it.
#[tokio::test]
async fn a_page_asked_for_by_id_has_more_than_the_leaderboard() {
    let svc = setup().await;
    let (alice_id, alice_tok) = user(&svc, "alice").await;
    let (bob_id, _) = user(&svc, "bob").await;
    svc.db.befriend(&alice_id, &bob_id).await.unwrap();
    start_training(&svc, &bob_id).await;
    let ask = |user_ids: Vec<String>| {
        svc.get_gym_bro_stats(authed(
            &alice_tok,
            GetGymBroStatsRequest {
                user_ids,
                utc_offset_seconds: 0,
            },
        ))
    };
    let ranked = ask(vec![]).await.unwrap().into_inner().bros.remove(0);
    let stats = ranked.stats.unwrap();
    assert!(stats.achievements.is_empty() && stats.food.is_none());
    assert!(stats.lifts.is_empty(), "nobody's maxes are ranked");
    assert!(ranked.together.is_none());

    let page = ask(vec![bob_id.clone()])
        .await
        .unwrap()
        .into_inner()
        .bros
        .remove(0);
    let (stats, together) = (page.stats.unwrap(), page.together.unwrap());
    assert!(stats.food.is_some());
    assert!(stats.achievements.iter().all(|a| a.key.is_empty()));
    assert!(together.mine.is_some() && together.theirs.is_some());
    // Asking for herself is her own page, and nobody else's.
    let own = ask(vec![alice_id.clone()]).await.unwrap().into_inner();
    assert!(own.bros.is_empty());
    assert!(own.mine.unwrap().food.is_some());
    let theirs = ask(vec![bob_id.clone()]).await.unwrap().into_inner();
    assert!(theirs.mine.unwrap().food.is_none());

    // Once removed, not even by name.
    svc.db.remove_friend(&alice_id, &bob_id).await.unwrap();
    let gone = ask(vec![bob_id.clone()]).await.unwrap().into_inner();
    assert!(gone.bros.is_empty());

    let many = ask(vec![bob_id; 51]).await.unwrap_err();
    assert_eq!(many.code(), tonic::Code::InvalidArgument);
}
