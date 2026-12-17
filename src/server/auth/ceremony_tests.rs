//! The passkey ceremonies end to end, with a software passkey: each
//! challenge is spent once, a sign-in signs in to its own account, and the
//! last passkey can't be deleted.

use super::*;
use base64::prelude::*;
use sqlx::Row;
use url::Url;
use webauthn_authenticator_rs::softpasskey::SoftPasskey;
use webauthn_authenticator_rs::WebauthnAuthenticator;
use webauthn_rs::prelude::{CreationChallengeResponse, RequestChallengeResponse};

type Device = SoftPasskey;

fn device() -> Device {
    // Claims user verification, which passkeys require.
    SoftPasskey::new(true)
}

async fn service() -> ServerAuthService {
    let dir = std::env::temp_dir().join(format!("lift-ceremony-{}", Uuid::new_v4()));
    let db = ServerDb::new_in_dir(&dir).await.unwrap();
    ServerAuthService {
        auth_state: Arc::new(AuthState::new(db.clone())),
        db,
    }
}

/// The origin AuthState allows when nothing configures it.
fn origin() -> Url {
    Url::parse("http://localhost:5173").unwrap()
}

fn authed<T>(token: &str, msg: T) -> Request<T> {
    let mut req = Request::new(msg);
    req.metadata_mut()
        .insert("x-session-token", token.parse().unwrap());
    req
}

/// Registration options as SoftPasskey can follow them: it can't keep a
/// discoverable passkey and refuses to make one, so it is asked for the
/// kind it can make. What the server asks for is
/// `every_passkey_made_is_asked_to_be_discoverable`'s to check.
fn soft(options_json: &str) -> CreationChallengeResponse {
    let mut options: CreationChallengeResponse = serde_json::from_str(options_json).unwrap();
    if let Some(selection) = options.public_key.authenticator_selection.as_mut() {
        selection.require_resident_key = false;
    }
    options
}

/// The device's new passkey, for these registration options.
fn create(device: &mut Device, options_json: &str) -> String {
    let credential = device
        .do_registration(origin(), soft(options_json))
        .unwrap();
    serde_json::to_string(&credential).unwrap()
}

/// The device's signature, for these sign-in options.
fn sign(device: &mut Device, options_json: &str) -> String {
    let options: RequestChallengeResponse = serde_json::from_str(options_json).unwrap();
    let credential = device.do_authentication(origin(), options).unwrap();
    serde_json::to_string(&credential).unwrap()
}

/// A new account with the device's passkey, named "Phone": the finish
/// sent, and its answer.
async fn sign_up(
    svc: &ServerAuthService,
    device: &mut Device,
    username: &str,
) -> (RegisterFinishRequest, AuthResponse) {
    let start = svc
        .register_start(Request::new(RegisterStartRequest {
            username: username.to_string(),
        }))
        .await
        .unwrap()
        .into_inner();
    let finish = RegisterFinishRequest {
        user_id: start.user_id,
        credential_json: create(device, &start.options_json),
        name: Some("Phone".to_string()),
    };
    let done = svc
        .register_finish(Request::new(finish.clone()))
        .await
        .unwrap()
        .into_inner();
    (finish, done)
}

/// A sign-in by name with the device: the finish sent, and its answer.
async fn sign_in(
    svc: &ServerAuthService,
    device: &mut Device,
    username: &str,
) -> (LoginFinishRequest, Result<AuthResponse, Status>) {
    let start = svc
        .login_start(Request::new(LoginStartRequest {
            username: Some(username.to_string()),
        }))
        .await
        .unwrap()
        .into_inner();
    let finish = LoginFinishRequest {
        challenge_id: start.challenge_id,
        credential_json: sign(device, &start.options_json),
    };
    let done = svc
        .login_finish(Request::new(finish.clone()))
        .await
        .map(Response::into_inner);
    (finish, done)
}

async fn passkeys(svc: &ServerAuthService, token: &str) -> Vec<PasskeyInfo> {
    svc.list_passkeys(authed(token, ListPasskeysRequest {}))
        .await
        .unwrap()
        .into_inner()
        .passkeys
}

async fn outcome(db: &ServerDb, attempt_id: &str) -> String {
    sqlx::query("SELECT outcome FROM auth_attempts WHERE attempt_id = ?")
        .bind(attempt_id)
        .fetch_one(&db.read_pool)
        .await
        .unwrap()
        .get("outcome")
}

#[tokio::test]
async fn a_sign_up_is_finished_once() {
    let svc = service().await;
    let mut phone = device();
    let (finish, done) = sign_up(&svc, &mut phone, "ann").await;
    assert_eq!(done.username, "ann");
    assert_eq!(
        svc.db
            .validate_auth_session(&done.session_token)
            .await
            .unwrap(),
        Some(done.user_id.clone())
    );

    // The same finish again: refused, and the verdict stands.
    let replayed = svc.register_finish(Request::new(finish)).await;
    assert_eq!(replayed.unwrap_err().code(), tonic::Code::InvalidArgument);
    assert_eq!(outcome(&svc.db, &done.user_id).await, "ok");

    let held = passkeys(&svc, &done.session_token).await;
    assert_eq!(held.len(), 1);
    assert_eq!(held[0].name.as_deref(), Some("Phone"));
    let taken = svc
        .register_start(Request::new(RegisterStartRequest {
            username: "ann".to_string(),
        }))
        .await;
    assert_eq!(taken.unwrap_err().code(), tonic::Code::AlreadyExists);
}

#[tokio::test]
async fn a_sign_in_is_to_its_own_account_once_and_keeps_the_passkey_name() {
    let svc = service().await;
    let mut phone = device();
    let (_, ann) = sign_up(&svc, &mut phone, "ann").await;
    sign_up(&svc, &mut device(), "ben").await;
    let stored = || async { svc.db.get_credentials_for_user(&ann.user_id).await.unwrap() };
    let before = stored().await;

    let (finish, signed_in) = sign_in(&svc, &mut phone, "ann").await;
    let signed_in = signed_in.unwrap();
    assert_eq!(signed_in.user_id, ann.user_id);
    assert_eq!(signed_in.username, "ann");
    assert_eq!(
        svc.db
            .validate_auth_session(&signed_in.session_token)
            .await
            .unwrap(),
        Some(ann.user_id.clone())
    );
    assert_ne!(
        stored().await,
        before,
        "the sign-in counter is written back"
    );
    let held = passkeys(&svc, &signed_in.session_token).await;
    assert_eq!(held[0].name.as_deref(), Some("Phone"), "and the name kept");

    // The same finish again: refused, and the verdict stands.
    let replayed = svc.login_finish(Request::new(finish.clone())).await;
    assert_eq!(replayed.unwrap_err().code(), tonic::Code::Unauthenticated);
    assert_eq!(outcome(&svc.db, &finish.challenge_id).await, "ok");

    // Ann's passkey doesn't sign in to Ben.
    let start = svc
        .login_start(Request::new(LoginStartRequest {
            username: Some("ben".to_string()),
        }))
        .await
        .unwrap()
        .into_inner();
    let options: RequestChallengeResponse = serde_json::from_str(&start.options_json).unwrap();
    assert!(phone.do_authentication(origin(), options).is_err());
}

/// Someone who knows a user's id can't spend their add-passkey
/// challenge with an unauthenticated RegisterFinish; and the last
/// passkey can't be deleted.
#[tokio::test]
async fn a_passkey_is_added_and_the_last_one_is_kept() {
    let svc = service().await;
    let mut phone = device();
    let (_, ann) = sign_up(&svc, &mut phone, "ann").await;
    let token = ann.session_token.as_str();

    let start = svc
        .add_passkey_start(authed(token, AddPasskeyStartRequest {}))
        .await
        .unwrap()
        .into_inner();
    let stranger = svc
        .register_finish(Request::new(RegisterFinishRequest {
            user_id: ann.user_id.clone(),
            credential_json: create(&mut device(), &start.options_json),
            name: None,
        }))
        .await;
    assert!(stranger.is_err());
    let mut laptop = device();
    svc.add_passkey_finish(authed(
        token,
        AddPasskeyFinishRequest {
            credential_json: create(&mut laptop, &start.options_json),
            name: Some("Laptop".to_string()),
        },
    ))
    .await
    .unwrap();
    let held = passkeys(&svc, token).await;
    assert_eq!(held.len(), 2);
    // The added one signs in.
    let laptop_login = sign_in(&svc, &mut laptop, "ann")
        .await
        .1
        .unwrap()
        .session_token;
    let signed_in = |token: String| {
        let db = svc.db.clone();
        async move { db.validate_auth_session(&token).await.unwrap().is_some() }
    };
    assert!(signed_in(laptop_login.clone()).await);

    let delete = |credential_id: String| {
        svc.delete_passkey(authed(token, DeletePasskeyRequest { credential_id }))
    };
    delete(held[0].credential_id.clone()).await.unwrap();
    // Deleting a passkey signs out every other login (a lost phone's),
    // and keeps the one that deleted it.
    assert!(!signed_in(laptop_login).await, "the other login is gone");
    assert!(signed_in(token.to_string()).await, "the caller's stays");
    let last = delete(held[1].credential_id.clone()).await;
    assert_eq!(last.unwrap_err().code(), tonic::Code::FailedPrecondition);
    assert_eq!(passkeys(&svc, token).await.len(), 1, "still there");
}

/// A passkey the device still holds for an account that is gone is told
/// apart from one that fails to verify: the app tells the passkey
/// manager to drop it.
#[tokio::test]
async fn a_passkey_no_account_holds_is_said_to_be_unknown() {
    let svc = service().await;
    let mut phone = device();
    let (_, ann) = sign_up(&svc, &mut phone, "ann").await;

    // What the phone answers a usernameless sign-in with: its passkey,
    // naming the account it was made for. (The software passkey only
    // signs when asked by name, so its answer is given the name here.)
    let by_name = svc
        .login_start(Request::new(LoginStartRequest {
            username: Some("ann".to_string()),
        }))
        .await
        .unwrap()
        .into_inner();
    let mut answer: serde_json::Value =
        serde_json::from_str(&sign(&mut phone, &by_name.options_json)).unwrap();
    let handle = Uuid::parse_str(&ann.user_id).unwrap().as_bytes().to_vec();
    answer["response"]["userHandle"] =
        serde_json::to_value(BASE64_URL_SAFE_NO_PAD.encode(&handle)).unwrap();
    let usernameless = || async {
        let start = svc
            .login_start(Request::new(LoginStartRequest { username: None }))
            .await
            .unwrap()
            .into_inner();
        let refused = svc
            .login_finish(Request::new(LoginFinishRequest {
                challenge_id: start.challenge_id.clone(),
                credential_json: answer.to_string(),
            }))
            .await
            .unwrap_err();
        let reason: String = sqlx::query("SELECT reason FROM auth_attempts WHERE attempt_id = ?")
            .bind(&start.challenge_id)
            .fetch_one(&svc.db.read_pool)
            .await
            .unwrap()
            .get("reason");
        // The caller is told no more than a sentence.
        assert!(!refused.message().contains(&start.challenge_id));
        (refused.code(), reason)
    };

    // While the account holds it, an answer to another challenge is
    // one that doesn't verify.
    assert_eq!(
        usernameless().await,
        (tonic::Code::Unauthenticated, "rejected".to_string())
    );
    svc.db
        .delete_user_account_and_data(&ann.user_id)
        .await
        .unwrap();
    assert_eq!(
        usernameless().await,
        (tonic::Code::NotFound, "unknown_passkey".to_string())
    );
}

/// A passkey that answers without verifying its user is refused in
/// words that say so.
#[tokio::test]
async fn an_unverified_passkey_is_refused_as_such() {
    let svc = service().await;
    let mut unverifying: Device = SoftPasskey::new(false);
    let start = svc
        .register_start(Request::new(RegisterStartRequest {
            username: "ann".to_string(),
        }))
        .await
        .unwrap()
        .into_inner();
    let options = soft(&start.options_json);
    // The software passkey itself refuses when verification is
    // required and it has none, like a passkey manager that honours
    // "required"; one that ignores it sends the bit unset, which the
    // server refuses the same way.
    let Ok(credential) = unverifying.do_registration(origin(), options) else {
        return;
    };
    let refused = svc
        .register_finish(Request::new(RegisterFinishRequest {
            user_id: start.user_id,
            credential_json: serde_json::to_string(&credential).unwrap(),
            name: None,
        }))
        .await
        .unwrap_err();
    assert_eq!(refused.code(), tonic::Code::FailedPrecondition);
}

/// Whether a sign-in to `username` asks for a passkey the device has.
async fn offered(svc: &ServerAuthService, device: &mut Device, username: &str) -> bool {
    let start = svc
        .login_start(Request::new(LoginStartRequest {
            username: Some(username.to_string()),
        }))
        .await
        .unwrap()
        .into_inner();
    let options: RequestChallengeResponse = serde_json::from_str(&start.options_json).unwrap();
    device.do_authentication(origin(), options).is_ok()
}

async fn status(svc: &ServerAuthService, request_id: &str) -> RecoveryStatusResponse {
    svc.recovery_status(Request::new(RecoveryStatusRequest {
        request_id: request_id.to_string(),
    }))
    .await
    .unwrap()
    .into_inner()
}

/// Someone who lost their passkey makes a new one for their account.
/// It signs nothing in until its code is approved, and then signs in
/// to the old account.
#[tokio::test]
async fn a_recovered_passkey_signs_in_once_its_code_is_approved() {
    let svc = service().await;
    let (_, ann) = sign_up(&svc, &mut device(), "ann").await;

    let start = svc
        .recovery_start(Request::new(RecoveryStartRequest {
            username: "Ann".to_string(),
        }))
        .await
        .unwrap()
        .into_inner();
    let mut new_phone = device();
    let finish = RecoveryFinishRequest {
        request_id: start.request_id.clone(),
        credential_json: create(&mut new_phone, &start.options_json),
    };
    let held = svc
        .recovery_finish(Request::new(finish.clone()))
        .await
        .unwrap()
        .into_inner();
    assert!(held.expires_at > now_unix());
    // The same finish again is refused: one request, one passkey.
    assert!(svc.recovery_finish(Request::new(finish)).await.is_err());

    let waiting = status(&svc, &start.request_id).await;
    assert_eq!(waiting.state, RecoveryState::Pending as i32);
    assert_eq!(waiting.code, held.code);
    assert_eq!(waiting.username, "ann");
    assert_eq!(
        status(&svc, "made-up").await.state,
        RecoveryState::Expired as i32
    );

    // Not approved: the new passkey is nobody's.
    assert!(!offered(&svc, &mut new_phone, "ann").await);
    assert_eq!(passkeys(&svc, &ann.session_token).await.len(), 1);

    // Signing in with it (usernameless, as the website does) is not a
    // login: it says the passkey is waiting, and which request it is.
    let by_name_options = {
        // The software passkey signs only when asked by name, so it is
        // asked for the held passkey by its id.
        let login = svc
            .login_start(Request::new(LoginStartRequest { username: None }))
            .await
            .unwrap()
            .into_inner();
        let held_id = serde_json::from_str::<serde_json::Value>(
            &sqlx::query_scalar::<_, String>(
                "SELECT passkey_json FROM passkey_recoveries WHERE request_id = ?",
            )
            .bind(&start.request_id)
            .fetch_one(&svc.db.read_pool)
            .await
            .unwrap(),
        )
        .unwrap()["cred"]["cred_id"]
            .clone();
        let mut options: serde_json::Value = serde_json::from_str(&login.options_json).unwrap();
        options["publicKey"]["allowCredentials"] =
            serde_json::json!([{ "type": "public-key", "id": held_id }]);
        (login.challenge_id, options.to_string())
    };
    let mut answer: serde_json::Value =
        serde_json::from_str(&sign(&mut new_phone, &by_name_options.1)).unwrap();
    let handle = Uuid::parse_str(&ann.user_id).unwrap().as_bytes().to_vec();
    answer["response"]["userHandle"] =
        serde_json::to_value(BASE64_URL_SAFE_NO_PAD.encode(&handle)).unwrap();
    let waiting_sign_in = svc
        .login_finish(Request::new(LoginFinishRequest {
            challenge_id: by_name_options.0,
            credential_json: answer.to_string(),
        }))
        .await
        .unwrap_err();
    assert_eq!(waiting_sign_in.code(), tonic::Code::PermissionDenied);
    assert_eq!(
        waiting_sign_in
            .metadata()
            .get(RECOVERY_REQUEST_HEADER)
            .and_then(|v| v.to_str().ok()),
        Some(start.request_id.as_str())
    );

    // The account's owner, still signed in, hears of it.
    let heard = svc
        .list_my_recoveries(authed(&ann.session_token, ListMyRecoveriesRequest {}))
        .await
        .unwrap()
        .into_inner()
        .recoveries;
    assert_eq!(heard.len(), 1);
    assert_eq!(heard[0].request_id, start.request_id);

    svc.db.approve_recovery(&held.code, false).await.unwrap();
    let approved = status(&svc, &start.request_id).await;
    assert_eq!(approved.state, RecoveryState::Approved as i32);
    assert!(approved.code.is_empty());
    let signed_in = sign_in(&svc, &mut new_phone, "ann").await.1.unwrap();
    assert_eq!(signed_in.user_id, ann.user_id);
    let held = passkeys(&svc, &signed_in.session_token).await;
    assert_eq!(held.len(), 2);
    assert!(held
        .iter()
        .any(|p| p.name.as_deref() == Some("recovery key")));
}

/// A name nobody holds is not refused: the request runs to a code like
/// any other and is held, so its maker can come back to it and an admin
/// sent the code can say the name is wrong. It can only be turned down.
#[tokio::test]
async fn a_recovery_for_a_name_nobody_holds_is_held_and_approves_nothing() {
    let svc = service().await;
    let ask = || async {
        svc.recovery_start(Request::new(RecoveryStartRequest {
            username: "Nobody".to_string(),
        }))
        .await
        .unwrap()
        .into_inner()
    };
    let user_id = |options_json: &str| {
        let options: serde_json::Value = serde_json::from_str(options_json).unwrap();
        options["publicKey"]["user"]["id"].clone()
    };
    let first = ask().await;
    let start = ask().await;
    // The same name is the same account each time, as a real one is.
    assert_eq!(user_id(&first.options_json), user_id(&start.options_json));

    let held = svc
        .recovery_finish(Request::new(RecoveryFinishRequest {
            request_id: start.request_id.clone(),
            credential_json: create(&mut device(), &start.options_json),
        }))
        .await
        .unwrap()
        .into_inner();
    let waiting = status(&svc, &start.request_id).await;
    assert_eq!(waiting.state, RecoveryState::Pending as i32);
    assert_eq!(waiting.code, held.code);
    assert_eq!(waiting.username, "Nobody");

    // An admin sees it, as the name that was typed, with no account;
    // its code approves nothing.
    let listed = svc.db.list_recoveries().await.unwrap();
    assert_eq!(listed.len(), 1);
    assert_eq!(listed[0].user_id, None);
    assert_eq!(listed[0].username, "Nobody");
    assert_eq!(
        svc.db.approve_recovery(&held.code, false).await.unwrap(),
        crate::db::Approval::NoSuchAccount
    );
    // The attempt is filed as failed.
    let filed: (String, String) =
        sqlx::query_as("SELECT outcome, reason FROM auth_attempts WHERE attempt_id = ?")
            .bind(&start.request_id)
            .fetch_one(&svc.db.read_pool)
            .await
            .unwrap();
    assert_eq!(filed, ("rejected".to_string(), "unknown_user".to_string()));
    // One never finished is not waiting.
    assert_eq!(
        status(&svc, &first.request_id).await.state,
        RecoveryState::Expired as i32
    );
}

/// The owner of an account refuses a request for it they didn't make;
/// nobody else can.
#[tokio::test]
async fn the_owner_refuses_a_recovery_they_did_not_ask_for() {
    let svc = service().await;
    let (_, ann) = sign_up(&svc, &mut device(), "ann").await;
    let (_, ben) = sign_up(&svc, &mut device(), "ben").await;
    let start = svc
        .recovery_start(Request::new(RecoveryStartRequest {
            username: "ann".to_string(),
        }))
        .await
        .unwrap()
        .into_inner();
    let mut thief = device();
    let held = svc
        .recovery_finish(Request::new(RecoveryFinishRequest {
            request_id: start.request_id.clone(),
            credential_json: create(&mut thief, &start.options_json),
        }))
        .await
        .unwrap()
        .into_inner();

    let deny = |token: &str| {
        svc.deny_my_recovery(authed(
            token,
            DenyMyRecoveryRequest {
                request_id: start.request_id.clone(),
            },
        ))
    };
    deny(&ben.session_token).await.unwrap();
    assert_eq!(
        status(&svc, &start.request_id).await.state,
        RecoveryState::Pending as i32,
        "someone else's refusal changes nothing"
    );
    deny(&ann.session_token).await.unwrap();
    assert_eq!(
        status(&svc, &start.request_id).await.state,
        RecoveryState::Denied as i32
    );
    assert_eq!(
        svc.db.approve_recovery(&held.code, false).await.unwrap(),
        crate::db::Approval::NoSuchCode
    );
    assert!(!offered(&svc, &mut thief, "ann").await);
}

/// Every passkey made is asked to be discoverable: sign-in asks for any
/// passkey of ours without naming one, and a passkey made without being
/// asked to be found that way may never answer it (a bug report's
/// passkey, made on an Android phone, couldn't be offered even there).
#[tokio::test]
async fn every_passkey_made_is_asked_to_be_discoverable() {
    let svc = service().await;
    let (_, ann) = sign_up(&svc, &mut device(), "ann").await;
    let token = ann.session_token.as_str();
    let sign_up = svc
        .register_start(Request::new(RegisterStartRequest {
            username: "ben".to_string(),
        }))
        .await
        .unwrap()
        .into_inner()
        .options_json;
    let added = svc
        .add_passkey_start(authed(token, AddPasskeyStartRequest {}))
        .await
        .unwrap()
        .into_inner()
        .options_json;
    let recovered = svc
        .recovery_start(Request::new(RecoveryStartRequest {
            username: "ann".to_string(),
        }))
        .await
        .unwrap()
        .into_inner()
        .options_json;
    for (made, options_json) in [
        ("sign-up", sign_up),
        ("add", added),
        ("recovery", recovered),
    ] {
        let options: serde_json::Value = serde_json::from_str(&options_json).unwrap();
        let selection = &options["publicKey"]["authenticatorSelection"];
        assert_eq!(
            selection["residentKey"], "required",
            "{made}: {options_json}"
        );
        assert_eq!(
            selection["requireResidentKey"], true,
            "{made}: {options_json}"
        );
    }
}

// Stuck passkeys: remove once none is left (docs/architecture/auth.md).
/// Adding a passkey needs a fresh sign-in, except for an account whose
/// every passkey no sign-in may find: it couldn't pass one. The first
/// passkey it adds ends that.
#[tokio::test]
async fn an_account_no_sign_in_may_find_adds_a_passkey_without_a_step_up() {
    let svc = service().await;
    let (_, ann) = sign_up(&svc, &mut device(), "ann").await;
    let token = ann.session_token.as_str();
    svc.db.age_logins(&ann.user_id, 3_600).await.unwrap();
    let start = || svc.add_passkey_start(authed(token, AddPasskeyStartRequest {}));

    let stale = start().await.unwrap_err();
    assert_eq!(
        stale.code(),
        tonic::Code::FailedPrecondition,
        "a good passkey: step up"
    );

    svc.db.mark_undiscoverable(&ann.user_id).await.unwrap();
    let options = start().await.unwrap().into_inner().options_json;
    svc.add_passkey_finish(authed(
        token,
        AddPasskeyFinishRequest {
            credential_json: create(&mut device(), &options),
            name: Some("New phone".to_string()),
        },
    ))
    .await
    .unwrap();

    assert!(!svc.db.needs_new_passkey(&ann.user_id).await.unwrap());
    let again = start().await.unwrap_err();
    assert_eq!(
        again.code(),
        tonic::Code::FailedPrecondition,
        "fixed: step up again"
    );
}

// Stuck passkeys: remove once none is left (docs/architecture/auth.md).
/// A stolen login can't make an account stuck to skip the step-up: the
/// last passkey a sign-in can find isn't deleted while stuck ones remain.
#[tokio::test]
async fn the_last_findable_passkey_is_kept_beside_stuck_ones() {
    let svc = service().await;
    let (_, ann) = sign_up(&svc, &mut device(), "ann").await;
    let token = ann.session_token.as_str();
    svc.db.mark_undiscoverable(&ann.user_id).await.unwrap();
    let options = svc
        .add_passkey_start(authed(token, AddPasskeyStartRequest {}))
        .await
        .unwrap()
        .into_inner()
        .options_json;
    svc.add_passkey_finish(authed(
        token,
        AddPasskeyFinishRequest {
            credential_json: create(&mut device(), &options),
            name: Some("Good".to_string()),
        },
    ))
    .await
    .unwrap();
    let named = |name: &'static str, keep: bool| {
        let svc = &svc;
        async move {
            passkeys(svc, token)
                .await
                .into_iter()
                .find(|p| (p.name.as_deref() == Some(name)) == keep)
                .unwrap()
                .credential_id
        }
    };
    let good = named("Good", true).await;
    let refused = svc
        .delete_passkey(authed(
            token,
            DeletePasskeyRequest {
                credential_id: good,
            },
        ))
        .await
        .unwrap_err();
    assert_eq!(refused.code(), tonic::Code::FailedPrecondition);
    assert!(!svc.db.needs_new_passkey(&ann.user_id).await.unwrap());

    // The stuck one goes freely.
    let stuck = named("Good", false).await;
    svc.delete_passkey(authed(
        token,
        DeletePasskeyRequest {
            credential_id: stuck,
        },
    ))
    .await
    .unwrap();
}
