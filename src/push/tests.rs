//! Who is told of a friend's start, on which phones; a token its service
//! says is gone is dropped; what each platform is sent.

use std::sync::Mutex;

use schlift::workout::v1::multiplayer_service_server::MultiplayerService;
use schlift::workout::v1::user_service_server::UserService;
use schlift::workout::v1::*;
use tonic::Request;

use super::*;
use crate::server::{ServerMultiplayerService, ServerUserService};

/// A push service that keeps what it was given, and says the tokens in
/// `gone` are.
#[derive(Default)]
struct Recorder {
    sent: Mutex<Vec<(String, Message)>>,
    gone: Vec<String>,
}

impl Channel for Recorder {
    fn send<'a>(&'a self, token: &'a str, message: &'a Message) -> Sending<'a> {
        Box::pin(async move {
            if self.gone.iter().any(|g| g == token) {
                return Err(SendError::Gone);
            }
            self.sent
                .lock()
                .unwrap()
                .push((token.to_string(), message.clone()));
            Ok(())
        })
    }
}

fn authed<T>(token: &str, msg: T) -> Request<T> {
    let mut req = Request::new(msg);
    req.metadata_mut()
        .insert("x-session-token", token.parse().unwrap());
    req
}

struct World {
    db: ServerDb,
    multiplayer: ServerMultiplayerService,
    users: ServerUserService,
}

async fn world() -> World {
    let dir = std::env::temp_dir().join(format!("lift-push-test-{}", uuid::Uuid::new_v4()));
    let db = ServerDb::new_in_dir(&dir).await.unwrap();
    World {
        multiplayer: ServerMultiplayerService { db: db.clone() },
        users: ServerUserService { db: db.clone() },
        db,
    }
}

impl World {
    async fn user(&self, name: &str) -> (String, String) {
        let (user, token) = self
            .db
            .get_or_create_user_with_auth_session(name)
            .await
            .unwrap();
        (user.id, token)
    }

    /// `b` trains with `a` once, then leaves.
    async fn train_together(&self, a: &str, b_token: &str) {
        let invite = self.db.get_invite_token(a).await.unwrap().unwrap();
        self.multiplayer
            .join_via_invite(authed(
                b_token,
                JoinViaInviteRequest {
                    invite_token: invite,
                },
            ))
            .await
            .unwrap();
        self.leave(b_token).await;
    }

    async fn leave(&self, token: &str) {
        self.multiplayer
            .leave_current_session(authed(token, LeaveCurrentSessionRequest {}))
            .await
            .unwrap();
    }

    async fn register(&self, token: &str, platform: PushPlatform, device: &str) {
        self.users
            .register_push_token(authed(
                token,
                RegisterPushTokenRequest {
                    platform: platform as i32,
                    token: device.into(),
                },
            ))
            .await
            .unwrap();
    }

    async fn alert(&self, token: &str, friend: &str, on: bool) -> Result<(), tonic::Status> {
        self.multiplayer
            .set_friend_alert(authed(
                token,
                SetFriendAlertRequest {
                    user_id: friend.into(),
                    alert: FriendAlert::Started as i32,
                    on,
                },
            ))
            .await
            .map(|_| ())
    }

    async fn partner(&self, token: &str, partner: &str) -> TrainingPartner {
        self.multiplayer
            .get_training_partners(authed(token, GetTrainingPartnersRequest {}))
            .await
            .unwrap()
            .into_inner()
            .partners
            .into_iter()
            .find(|p| p.user.as_ref().is_some_and(|u| u.id == partner))
            .unwrap()
    }
}

#[tokio::test]
async fn a_friend_who_wants_it_is_told_on_each_phone_and_no_one_else() {
    let w = world().await;
    let (alice, _) = w.user("alice").await;
    let (bob, bob_token) = w.user("bob").await;
    let (carol, carol_token) = w.user("carol").await;
    w.train_together(&alice, &bob_token).await;
    w.train_together(&alice, &carol_token).await;
    w.register(&bob_token, PushPlatform::Apns, "b1").await;
    w.register(&bob_token, PushPlatform::Fcm, "b2").await;
    w.register(&carol_token, PushPlatform::Fcm, "c1").await;
    // New friends hear when the other starts; Carol would rather not, and
    // training together again doesn't turn it back on.
    w.alert(&carol_token, &alice, false).await.unwrap();
    w.train_together(&alice, &carol_token).await;
    assert_eq!(
        w.partner(&bob_token, &alice).await.alerts,
        [FriendAlert::Started as i32]
    );
    assert!(w.partner(&carol_token, &alice).await.alerts.is_empty());

    let apple = Arc::new(Recorder::default());
    let google = Arc::new(Recorder::default());
    let notifier = Notifier::default()
        .with(Platform::Apns, apple.clone())
        .with(Platform::Fcm, google.clone());
    friend_started(&w.db, &notifier, &alice, "w1", "Push").await;

    let apple = apple.sent.lock().unwrap().clone();
    let google = google.sent.lock().unwrap().clone();
    assert_eq!(apple.len(), 1);
    assert_eq!(apple[0].0, "b1");
    assert_eq!(apple[0].1.title, "alice is training");
    assert_eq!(apple[0].1.body, "alice just started Push.");
    // Bob's Android phone; nothing for Carol's.
    assert_eq!(
        google.iter().map(|(t, _)| t.as_str()).collect::<Vec<_>>(),
        ["b2"]
    );
    let _ = (bob, carol);
}

#[tokio::test]
async fn only_someone_trained_with_and_not_while_training_together() {
    let w = world().await;
    let (alice, alice_token) = w.user("alice").await;
    let (_, bob_token) = w.user("bob").await;
    // Never trained together: refused.
    assert!(w.alert(&bob_token, &alice, true).await.is_err());

    w.train_together(&alice, &bob_token).await;
    w.alert(&bob_token, &alice, true).await.unwrap();
    w.register(&bob_token, PushPlatform::Fcm, "b1").await;
    // In a session together again: Bob knows, so isn't told.
    let invite = w.db.get_invite_token(&alice).await.unwrap().unwrap();
    w.multiplayer
        .join_via_invite(authed(
            &bob_token,
            JoinViaInviteRequest {
                invite_token: invite,
            },
        ))
        .await
        .unwrap();
    let google = Arc::new(Recorder::default());
    let notifier = Notifier::default().with(Platform::Fcm, google.clone());
    friend_started(&w.db, &notifier, &alice, "w1", "Push").await;
    assert!(google.sent.lock().unwrap().is_empty());

    // Out of it, and the alert turned off: still nothing.
    w.leave(&bob_token).await;
    w.alert(&bob_token, &alice, false).await.unwrap();
    friend_started(&w.db, &notifier, &alice, "w2", "Pull").await;
    assert!(google.sent.lock().unwrap().is_empty());
    let _ = alice_token;
}

#[tokio::test]
async fn a_token_its_service_says_is_gone_is_dropped() {
    let w = world().await;
    let (alice, _) = w.user("alice").await;
    let (bob, bob_token) = w.user("bob").await;
    w.train_together(&alice, &bob_token).await;
    w.alert(&bob_token, &alice, true).await.unwrap();
    w.register(&bob_token, PushPlatform::Fcm, "old").await;
    w.register(&bob_token, PushPlatform::Fcm, "new").await;
    let google = Arc::new(Recorder {
        gone: vec!["old".into()],
        ..Default::default()
    });
    let notifier = Notifier::default().with(Platform::Fcm, google.clone());
    friend_started(&w.db, &notifier, &alice, "w1", "").await;
    let tokens: Vec<String> =
        w.db.push_tokens(&bob)
            .await
            .unwrap()
            .into_iter()
            .map(|t| t.token)
            .collect();
    assert_eq!(tokens, ["new"]);
    let sent = google.sent.lock().unwrap().clone();
    assert_eq!(sent.len(), 1);
    assert_eq!(sent[0].1.body, "alice just started a workout.");
}

#[tokio::test]
async fn a_token_moves_to_whoever_signs_in_on_the_phone_and_goes_on_sign_out() {
    let w = world().await;
    let (alice, alice_token) = w.user("alice").await;
    let (bob, bob_token) = w.user("bob").await;
    w.register(&alice_token, PushPlatform::Apns, "phone").await;
    w.register(&bob_token, PushPlatform::Apns, "phone").await;
    assert!(w.db.push_tokens(&alice).await.unwrap().is_empty());
    assert_eq!(w.db.push_tokens(&bob).await.unwrap().len(), 1);
    // Alice can't take Bob's phone off by its token.
    w.users
        .unregister_push_token(authed(
            &alice_token,
            UnregisterPushTokenRequest {
                token: "phone".into(),
            },
        ))
        .await
        .unwrap();
    assert_eq!(w.db.push_tokens(&bob).await.unwrap().len(), 1);
    w.users
        .unregister_push_token(authed(
            &bob_token,
            UnregisterPushTokenRequest {
                token: "phone".into(),
            },
        ))
        .await
        .unwrap();
    assert!(w.db.push_tokens(&bob).await.unwrap().is_empty());
}

#[test]
fn apple_is_sent_the_alert_in_its_group_with_the_data_beside_it() {
    let message = Notification::FriendStarted {
        friend_id: "f".into(),
        friend: "alice".into(),
        workout_id: "w".into(),
        workout: "Push".into(),
    }
    .message();
    let body = apns::payload(&message);
    assert_eq!(body["aps"]["alert"]["title"], "alice is training");
    assert_eq!(body["aps"]["thread-id"], "started-f");
    let payload: serde_json::Value =
        serde_json::from_str(body["payload"].as_str().unwrap()).unwrap();
    assert_eq!(payload["v"], 1);
    assert_eq!(payload["kind"], "friend_started");
    assert_eq!(payload["workout_id"], "w");
}

#[test]
fn google_is_sent_the_notification_in_its_channel_with_the_data() {
    let message = Notification::FriendStarted {
        friend_id: "f".into(),
        friend: "alice".into(),
        workout_id: "w".into(),
        workout: "Push".into(),
    }
    .message();
    let body = fcm::payload("tok", &message);
    assert_eq!(body["message"]["token"], "tok");
    assert_eq!(
        body["message"]["notification"]["body"],
        "alice just started Push."
    );
    assert_eq!(
        body["message"]["android"]["notification"]["channel_id"],
        "friends"
    );
    assert_eq!(
        body["message"]["android"]["notification"]["tag"],
        "started-f"
    );
    let payload: serde_json::Value =
        serde_json::from_str(body["message"]["data"]["payload"].as_str().unwrap()).unwrap();
    assert_eq!(payload["friend_id"], "f");
    assert_eq!(payload["group"], "started-f");
}

#[test]
fn apples_signing_token_verifies_with_the_keys_public_half() {
    use aws_lc_rs::signature::{
        EcdsaKeyPair, KeyPair, UnparsedPublicKey, ECDSA_P256_SHA256_FIXED,
        ECDSA_P256_SHA256_FIXED_SIGNING,
    };
    use base64::engine::general_purpose::{STANDARD, URL_SAFE_NO_PAD};
    use base64::Engine;

    let pkcs8 = EcdsaKeyPair::generate_pkcs8(
        &ECDSA_P256_SHA256_FIXED_SIGNING,
        &aws_lc_rs::rand::SystemRandom::new(),
    )
    .unwrap();
    let public = EcdsaKeyPair::from_pkcs8(&ECDSA_P256_SHA256_FIXED_SIGNING, pkcs8.as_ref())
        .unwrap()
        .public_key()
        .as_ref()
        .to_vec();
    let pem = format!(
        "-----BEGIN PRIVATE KEY-----\n{}\n-----END PRIVATE KEY-----\n",
        STANDARD.encode(pkcs8.as_ref())
    );
    let key = apns::Key::new(&pem, "KEY123", "TEAM456", "com.brensch.schlift").unwrap();
    let token = key.token().unwrap();
    // The same one until it's old.
    assert_eq!(key.token().unwrap(), token);
    let parts: Vec<&str> = token.split('.').collect();
    assert_eq!(parts.len(), 3);
    let header: serde_json::Value =
        serde_json::from_slice(&URL_SAFE_NO_PAD.decode(parts[0]).unwrap()).unwrap();
    assert_eq!(header["alg"], "ES256");
    assert_eq!(header["kid"], "KEY123");
    let claims: serde_json::Value =
        serde_json::from_slice(&URL_SAFE_NO_PAD.decode(parts[1]).unwrap()).unwrap();
    assert_eq!(claims["iss"], "TEAM456");
    let signature = URL_SAFE_NO_PAD.decode(parts[2]).unwrap();
    UnparsedPublicKey::new(&ECDSA_P256_SHA256_FIXED, public)
        .verify(format!("{}.{}", parts[0], parts[1]).as_bytes(), &signature)
        .unwrap();
}

/// Sends a real notification through Google's push service, to the phone
/// whose token is `FCM_TEST_TOKEN`, with the key in `FCM_SERVICE_ACCOUNT`:
/// `cargo test -p schlift --bin schlift push::tests::a_real_phone -- --ignored`.
#[tokio::test]
#[ignore = "sends to a real phone"]
async fn a_real_phone_is_sent_a_friends_start() {
    let fcm = fcm::Fcm::from_env().unwrap().expect("FCM_SERVICE_ACCOUNT");
    let token = std::env::var("FCM_TEST_TOKEN").expect("FCM_TEST_TOKEN");
    let message = Notification::FriendStarted {
        friend_id: "test".into(),
        friend: "Schlift".into(),
        workout_id: "w".into(),
        workout: "a test push".into(),
    }
    .message();
    fcm.send(&token, &message).await.unwrap();
}

/// Alice and Bob have trained together; Bob's phones are an iPhone and an
/// Android one.
async fn alice_and_bob(w: &World) -> (String, String, String, String) {
    let (alice, alice_token) = w.user("alice").await;
    let (bob, bob_token) = w.user("bob").await;
    w.train_together(&alice, &bob_token).await;
    w.register(&bob_token, PushPlatform::Apns, "b1").await;
    w.register(&bob_token, PushPlatform::Fcm, "b2").await;
    (alice, alice_token, bob, bob_token)
}

fn payload_of(message: &Message) -> serde_json::Value {
    message.payload.clone()
}

#[tokio::test]
async fn an_ask_is_a_prompt_to_join_that_goes_once_answered() {
    let w = world().await;
    let (alice, alice_token, bob, bob_token) = alice_and_bob(&w).await;
    let request_id = w
        .multiplayer
        .request_join_partner(authed(
            &alice_token,
            RequestJoinPartnerRequest {
                partner_user_id: bob.clone(),
            },
        ))
        .await
        .unwrap()
        .into_inner()
        .request_id;

    let apple = Arc::new(Recorder::default());
    let google = Arc::new(Recorder::default());
    let notifier = Notifier::default()
        .with(Platform::Apns, apple.clone())
        .with(Platform::Fcm, google.clone());
    tell_join_request(&w.db, &notifier, &request_id, &alice, &bob, 99).await;
    let sent = google.sent.lock().unwrap().clone();
    assert_eq!(sent.len(), 1);
    let (_, message) = &sent[0];
    assert_eq!(message.title, "alice wants to train");
    assert!(!message.silent);
    let payload = payload_of(message);
    assert_eq!(payload["kind"], "join_request");
    assert_eq!(payload["group"], join_group(&request_id));
    assert_eq!(payload["expires_at_ms"], 99);
    assert_eq!(payload["show_in_app"], false);
    let actions = payload["prompt"]["actions"].as_array().unwrap();
    assert_eq!(actions.len(), 2);
    assert_eq!(actions[1]["do"], "respond_join_request");
    assert_eq!(actions[1]["args"]["request_id"], request_id.as_str());
    assert_eq!(actions[1]["args"]["accept"], true);
    assert_eq!(actions[0]["args"]["accept"], false);
    assert_eq!(apple.sent.lock().unwrap().len(), 1);

    // Answered: a silent message takes it off both phones.
    w.multiplayer
        .respond_join_request(authed(
            &bob_token,
            RespondJoinRequestRequest {
                request_id: request_id.clone(),
                accept: false,
            },
        ))
        .await
        .unwrap();
    dismiss_join_request(&w.db, &notifier, &bob, &request_id).await;
    let sent = google.sent.lock().unwrap().clone();
    let (_, dismiss) = sent.last().unwrap();
    assert!(dismiss.silent);
    assert_eq!(
        payload_of(dismiss)["dismiss"],
        serde_json::json!([join_group(&request_id)])
    );
    // Its time running out afterwards sends nothing more: it's gone.
    let before = google.sent.lock().unwrap().len();
    expire_join_request(&w.db, &notifier, &request_id, &bob).await;
    assert_eq!(google.sent.lock().unwrap().len(), before);
}

#[tokio::test]
async fn an_ask_no_one_answers_goes_when_its_time_is_up() {
    let w = world().await;
    let (_, alice_token, bob, bob_token) = alice_and_bob(&w).await;
    let request_id = w
        .multiplayer
        .request_join_partner(authed(
            &alice_token,
            RequestJoinPartnerRequest {
                partner_user_id: bob.clone(),
            },
        ))
        .await
        .unwrap()
        .into_inner()
        .request_id;
    let google = Arc::new(Recorder::default());
    let notifier = Notifier::default().with(Platform::Fcm, google.clone());
    expire_join_request(&w.db, &notifier, &request_id, &bob).await;
    let sent = google.sent.lock().unwrap().clone();
    assert_eq!(sent.len(), 1);
    assert!(sent[0].1.silent);
    // And it can no longer be answered.
    assert!(w
        .multiplayer
        .respond_join_request(authed(
            &bob_token,
            RespondJoinRequestRequest {
                request_id,
                accept: true
            },
        ))
        .await
        .is_err());
}

/// The reason a refusal names: what the app picks its words by.
fn reason(status: &tonic::Status) -> &str {
    status.metadata().get("x-reason").unwrap().to_str().unwrap()
}

#[tokio::test]
async fn one_ask_at_a_time_and_one_each_half_hour() {
    let w = world().await;
    let (alice, alice_token, bob, bob_token) = alice_and_bob(&w).await;
    let ask = || {
        w.multiplayer.request_join_partner(authed(
            &alice_token,
            RequestJoinPartnerRequest {
                partner_user_id: bob.clone(),
            },
        ))
    };
    let request_id = ask().await.unwrap().into_inner().request_id;
    // Still waiting: no second ask.
    let waiting = ask().await.unwrap_err();
    assert_eq!(waiting.code(), tonic::Code::ResourceExhausted);
    assert_eq!(reason(&waiting), "already_asked");
    // Answered, but asked a minute ago: not yet.
    w.multiplayer
        .respond_join_request(authed(
            &bob_token,
            RespondJoinRequestRequest {
                request_id,
                accept: false,
            },
        ))
        .await
        .unwrap();
    w.db.age_ask(&alice, &bob, 60_000);
    let soon = ask().await.unwrap_err();
    assert_eq!(soon.code(), tonic::Code::ResourceExhausted);
    assert_eq!(reason(&soon), "asked_recently");
    // Bob asking Alice is his own half hour.
    w.multiplayer
        .request_join_partner(authed(
            &bob_token,
            RequestJoinPartnerRequest {
                partner_user_id: alice.clone(),
            },
        ))
        .await
        .unwrap();
    // Half an hour on: Alice may ask again.
    w.db.age_ask(&alice, &bob, crate::db::ASK_INTERVAL_MS);
    ask().await.unwrap();
}

#[test]
fn a_silent_message_shows_nothing_and_replaces_nothing() {
    let message = Notification::Dismiss {
        groups: vec!["join-r".into()],
    }
    .message();
    let apple = apns::payload(&message);
    assert_eq!(apple["aps"], serde_json::json!({ "content-available": 1 }));
    let google = fcm::payload("tok", &message);
    assert!(google["message"].get("notification").is_none());
    let payload: serde_json::Value =
        serde_json::from_str(google["message"]["data"]["payload"].as_str().unwrap()).unwrap();
    assert_eq!(payload["dismiss"], serde_json::json!(["join-r"]));
}

/// Changes sent to someone are told once a sender in ten minutes, until
/// they answer, which takes the notification away; used, the sender is
/// told quietly (no sound), unless it was their own assistant.
#[tokio::test]
async fn changes_sent_are_told_once_a_while_and_used_ones_quietly() {
    let w = world().await;
    let (alice, alice_token, bob, _) = alice_and_bob(&w).await;
    w.register(&alice_token, PushPlatform::Apns, "a1").await;
    let google = Arc::new(Recorder::default());
    let apple = Arc::new(Recorder::default());
    let notifier = Notifier::default()
        .with(Platform::Fcm, google.clone())
        .with(Platform::Apns, apple.clone());
    let mut proposed = Vec::new();
    for weight_kg in [80.0, 81.0] {
        let mut account = w.db.read_account(&bob, Clone::clone).await.unwrap();
        let mut call = schlift_core::api::Call::new(
            &mut account,
            crate::time::now_ms(),
            uuid::Uuid::new_v4().to_string(),
        );
        call.propose_change(
            schlift_core::events::ChangeProposed {
                ops: vec![schlift_core::events::ChangeOp::BodyWeight {
                    weight_kg,
                    measured_at_ms: 0,
                }],
                from: format!("person:{alice}"),
                from_name: "alice".into(),
                via: "Claude".into(),
                ..Default::default()
            },
            "",
        )
        .unwrap();
        let events = std::mem::take(&mut call.events);
        let placed = w.db.push_events(&bob, events).await.unwrap();
        tell_changes_sent(&w.db, &notifier, &bob, &placed).await;
        proposed.extend(
            placed
                .into_iter()
                .filter(|e| matches!(e.fact, schlift_core::events::Fact::ChangeProposed(_))),
        );
    }
    let sent = google.sent.lock().unwrap().clone();
    assert_eq!(sent.len(), 1, "once in ten minutes");
    assert_eq!(sent[0].1.title, "alice's Claude sent you changes");
    let payload = payload_of(&sent[0].1);
    assert_eq!(payload["kind"], "change_sent");
    assert_eq!(payload["show_in_app"], false);
    assert_eq!(payload["from_id"], alice.as_str());
    assert_eq!(payload["change_id"], proposed[0].id.as_str());

    // Bob accepts the first: alice hears it, quietly.
    let mut account = w.db.read_account(&bob, Clone::clone).await.unwrap();
    let mut call = schlift_core::api::Call::new(&mut account, crate::time::now_ms(), "answer");
    call.answer_change(AnswerChangeRequest {
        change_id: proposed[0].id.clone(),
        accept: true,
        ..Default::default()
    })
    .unwrap();
    let events = std::mem::take(&mut call.events);
    w.db.buffer_events(&bob, events.clone(), true)
        .await
        .unwrap();
    tell_changes_answered(&w.db, &notifier, &bob, &events).await;
    let gone = google.sent.lock().unwrap().last().unwrap().1.clone();
    assert!(gone.silent);
    assert_eq!(
        payload_of(&gone)["dismiss"],
        serde_json::json!([format!("changes-{alice}")])
    );
    let told = apple.sent.lock().unwrap().clone();
    let to_alice: Vec<_> = told.iter().filter(|(token, _)| token == "a1").collect();
    assert_eq!(to_alice.len(), 1, "{told:?}");
    let message = &to_alice[0].1;
    assert!(message.quiet && !message.silent);
    assert_eq!(message.title, "bob used your changes");
    assert_eq!(payload_of(message)["kind"], "change_used");
    let aps = &apns::payload(message)["aps"];
    assert!(aps.get("sound").is_none());
    assert_eq!(aps["interruption-level"], "passive");
}

/// The person's own assistant's change is told as anyone's, named as
/// theirs; once answered, nobody is told it was used.
#[tokio::test]
async fn your_own_assistants_change_is_told_as_yours() {
    let w = world().await;
    let (_, _, bob, _) = alice_and_bob(&w).await;
    let google = Arc::new(Recorder::default());
    let notifier = Notifier::default().with(Platform::Fcm, google.clone());
    for expected in [1, 3] {
        let mut account = w.db.read_account(&bob, Clone::clone).await.unwrap();
        let id = uuid::Uuid::new_v4().to_string();
        let mut call = schlift_core::api::Call::new(&mut account, crate::time::now_ms(), id);
        let change_id = call
            .propose_change(
                schlift_core::events::ChangeProposed {
                    ops: vec![schlift_core::events::ChangeOp::BodyWeight {
                        weight_kg: 80.0 + expected as f32,
                        measured_at_ms: 0,
                    }],
                    from: format!("person:{bob}"),
                    from_name: "bob".into(),
                    via: "Claude".into(),
                    ..Default::default()
                },
                "",
            )
            .unwrap();
        let events = std::mem::take(&mut call.events);
        let placed = w.db.push_events(&bob, events).await.unwrap();
        tell_changes_sent(&w.db, &notifier, &bob, &placed).await;
        let sent = google.sent.lock().unwrap().clone();
        assert_eq!(sent.len(), expected, "told at once after an answer");
        assert_eq!(sent.last().unwrap().1.title, "Your Claude sent you changes");
        let mut call = schlift_core::api::Call::new(
            &mut account,
            crate::time::now_ms(),
            uuid::Uuid::new_v4().to_string(),
        );
        call.answer_change(AnswerChangeRequest {
            change_id,
            accept: true,
            ..Default::default()
        })
        .unwrap();
        let events = std::mem::take(&mut call.events);
        w.db.buffer_events(&bob, events.clone(), true)
            .await
            .unwrap();
        tell_changes_answered(&w.db, &notifier, &bob, &events).await;
        let sent = google.sent.lock().unwrap().clone();
        assert_eq!(sent.len(), expected + 1, "only taken away");
        assert!(sent.last().unwrap().1.silent);
    }
}

#[test]
fn a_ticket_answered_says_what_was_said_and_opens_it() {
    let answered = |body: &str, closed| {
        Notification::TicketAnswered {
            ticket_id: 12,
            title: "Add a timer".into(),
            body: body.into(),
            closed,
        }
        .message()
    };
    let closed = answered("", true);
    assert_eq!(closed.title, "Ticket #12 is closed");
    assert_eq!(closed.body, "Add a timer");
    assert_eq!(closed.payload["open"], "/report-bug?ticket=12");
    let reply = answered(&"é".repeat(1_000), false);
    assert_eq!(reply.title, "A reply on ticket #12");
    assert_eq!(reply.body.chars().count(), 240);
}

#[test]
fn a_quote_decided_says_which_and_opens_the_quotes() {
    let decided = |accepted| {
        Notification::QuoteDecided {
            quote_id: 3,
            text: "lift it".into(),
            accepted,
        }
        .message()
    };
    assert_eq!(decided(true).title, "This is so motivational");
    let denied = decided(false);
    assert_eq!(denied.title, "This is not motivational enough, denied.");
    assert_eq!(denied.body, "lift it");
    assert_eq!(denied.payload["open"], "/quotes");
}

/// A gym bro's words: their emoji and name over what they said, one a gym
/// bro at a time, and not shown while the app is open (it has its banner).
#[test]
fn motivation_says_who_and_what() {
    let message = Notification::Motivated {
        from_id: "a".into(),
        from: "alice".into(),
        emoji: "🦍".into(),
        text: "One more rep".into(),
    }
    .message();
    assert_eq!(message.title, "🦍 From alice");
    assert_eq!(message.body, "One more rep");
    assert_eq!(message.group, "motivated-a");
    assert_eq!(message.payload["show_in_app"], false);
    assert_eq!(message.payload["kind"], "motivated");
}
