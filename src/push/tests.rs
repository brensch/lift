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
async fn a_friend_who_asked_is_told_on_each_phone_and_no_one_else() {
    let w = world().await;
    let (alice, _) = w.user("alice").await;
    let (bob, bob_token) = w.user("bob").await;
    let (carol, carol_token) = w.user("carol").await;
    w.train_together(&alice, &bob_token).await;
    w.train_together(&alice, &carol_token).await;
    w.register(&bob_token, PushPlatform::Apns, "b1").await;
    w.register(&bob_token, PushPlatform::Fcm, "b2").await;
    w.register(&carol_token, PushPlatform::Fcm, "c1").await;
    // Bob asks to hear when Alice starts; Carol doesn't.
    w.alert(&bob_token, &alice, true).await.unwrap();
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
    assert_eq!(body["kind"], "friend_started");
    assert_eq!(body["workout_id"], "w");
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
    assert_eq!(body["message"]["data"]["friend_id"], "f");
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
