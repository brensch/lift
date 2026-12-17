//! What is recorded of each sign-in attempt, and what a client may report.

use super::*;
use sqlx::Row;

async fn temp_db() -> ServerDb {
    let dir = std::env::temp_dir().join(format!("lift-attempt-test-{}", Uuid::new_v4()));
    ServerDb::new_in_dir(&dir).await.unwrap()
}

async fn service(db: &ServerDb) -> ServerAuthService {
    ServerAuthService {
        db: db.clone(),
        auth_state: Arc::new(AuthState::new(db.clone())),
    }
}

async fn attempts(db: &ServerDb) -> Vec<(String, String, String)> {
    sqlx::query("SELECT attempt_id, outcome, reason FROM auth_attempts ORDER BY attempt_id")
        .fetch_all(&db.read_pool)
        .await
        .unwrap()
        .into_iter()
        .map(|r| (r.get("attempt_id"), r.get("outcome"), r.get("reason")))
        .collect()
}

fn report(attempt_id: &str, reason: AuthFailureReason) -> Request<ReportAuthFailureRequest> {
    Request::new(ReportAuthFailureRequest {
        attempt_id: attempt_id.to_string(),
        reason: reason as i32,
    })
}

#[tokio::test]
async fn a_started_login_is_recorded_with_the_client_labels() {
    let db = temp_db().await;
    let mut request = Request::new(LoginStartRequest { username: None });
    request
        .metadata_mut()
        .insert("x-platform", "android".parse().unwrap());
    request
        .metadata_mut()
        .insert("x-app-version", "1.2.3".parse().unwrap());

    let started = service(&db).await.login_start(request).await.unwrap();
    let challenge_id = started.into_inner().challenge_id;

    let row = sqlx::query(
        "SELECT kind, outcome, platform, app_version FROM auth_attempts WHERE attempt_id = ?",
    )
    .bind(&challenge_id)
    .fetch_one(&db.read_pool)
    .await
    .unwrap();
    assert_eq!(row.get::<String, _>("kind"), "login");
    assert_eq!(row.get::<String, _>("outcome"), "started");
    assert_eq!(row.get::<String, _>("platform"), "android");
    assert_eq!(row.get::<String, _>("app_version"), "1.2.3");
}

fn login_from(ip: &str) -> Request<LoginStartRequest> {
    let mut request = Request::new(LoginStartRequest { username: None });
    request
        .metadata_mut()
        .insert("x-forwarded-for", ip.parse().unwrap());
    request
}

/// One client starting sign-ins without end is refused past its share;
/// everyone else can still sign in.
#[tokio::test]
async fn one_client_cannot_crowd_out_the_others_sign_ins() {
    let db = temp_db().await;
    let auth = service(&db).await;
    let mut refused = false;
    for _ in 0..50 {
        if auth.login_start(login_from("203.0.113.7")).await.is_err() {
            refused = true;
            break;
        }
    }
    assert!(refused, "the flood is cut off");
    // Another address in the same IPv6 /64 is the same client.
    for ip in ["2001:db8::1", "2001:db8::2"] {
        for _ in 0..25 {
            let _ = auth.login_start(login_from(ip)).await;
        }
    }
    assert!(auth.login_start(login_from("2001:db8::3")).await.is_err());
    assert!(auth.login_start(login_from("198.51.100.1")).await.is_ok());
    assert!(auth.login_start(login_from("2001:db8:1::1")).await.is_ok());
}

/// The unauthenticated report path must not be a way to write rows.
#[tokio::test]
async fn a_failure_report_cannot_create_an_attempt() {
    let db = temp_db().await;
    service(&db)
        .await
        .report_auth_failure(report("made-up-id", AuthFailureReason::Cancelled))
        .await
        .unwrap();
    assert!(attempts(&db).await.is_empty());
}

#[tokio::test]
async fn a_failure_report_lands_once_and_never_rewrites_a_verdict() {
    let db = temp_db().await;
    let auth = service(&db).await;
    db.start_auth_attempt("open", "login", "ios", "1.0.0")
        .await
        .unwrap();
    db.start_auth_attempt("settled", "login", "ios", "1.0.0")
        .await
        .unwrap();
    db.finish_auth_attempt("settled", "ok", "").await.unwrap();

    for id in ["open", "settled"] {
        auth.report_auth_failure(report(id, AuthFailureReason::Cancelled))
            .await
            .unwrap();
    }
    // A second report on the same attempt changes nothing.
    auth.report_auth_failure(report("open", AuthFailureReason::Unsupported))
        .await
        .unwrap();

    assert_eq!(
        attempts(&db).await,
        vec![
            (
                "open".to_string(),
                "client_error".to_string(),
                "cancelled".to_string()
            ),
            ("settled".to_string(), "ok".to_string(), String::new()),
        ]
    );
}

#[tokio::test]
async fn a_rejected_login_is_recorded_as_rejected() {
    let db = temp_db().await;
    let auth = service(&db).await;
    let challenge_id = auth
        .login_start(Request::new(LoginStartRequest { username: None }))
        .await
        .unwrap()
        .into_inner()
        .challenge_id;

    // A structurally valid credential that no passkey on file matches.
    let credential_json = r#"{"id":"AAAA","rawId":"AAAA","type":"public-key","response":{"authenticatorData":"AAAA","clientDataJSON":"AAAA","signature":"AAAA"},"extensions":{}}"#;
    let result = auth
        .login_finish(Request::new(LoginFinishRequest {
            challenge_id: challenge_id.clone(),
            credential_json: credential_json.to_string(),
        }))
        .await;
    assert!(result.is_err());

    let rows = attempts(&db).await;
    assert_eq!(rows.len(), 1);
    assert_eq!(rows[0].0, challenge_id);
    assert_eq!(rows[0].1, "rejected");
}
