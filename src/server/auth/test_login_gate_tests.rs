//! `TestLogin` answers only a build with the `test-auth` feature.

use super::*;
use crate::auth::AuthState;
use std::sync::Arc;

async fn service() -> ServerAuthService {
    let dir = std::env::temp_dir().join(format!("lift-auth-gate-{}", uuid::Uuid::new_v4()));
    let db = ServerDb::new_in_dir(&dir).await.unwrap();
    ServerAuthService {
        auth_state: Arc::new(AuthState::new(db.clone())),
        db,
    }
}

/// TestLogin bypasses WebAuthn and mints a 30-day session for any username,
/// taking over the account if it already exists. It must not exist in a build
/// without the `test-auth` feature — production release builds do not enable it.
#[cfg(not(feature = "test-auth"))]
#[tokio::test]
async fn test_login_is_denied_without_the_test_auth_feature() {
    let svc = service().await;

    // Pre-create the account TestLogin would otherwise hand out a token for.
    svc.db
        .get_or_create_user_with_auth_session("victim")
        .await
        .unwrap();

    let status = svc
        .test_login(Request::new(TestLoginRequest {
            username: "victim".to_string(),
        }))
        .await
        .expect_err("TestLogin must be refused when test-auth is not enabled");

    assert_eq!(status.code(), tonic::Code::PermissionDenied);
}

#[cfg(feature = "test-auth")]
#[tokio::test]
async fn test_login_issues_a_session_when_the_feature_is_enabled() {
    let svc = service().await;

    let response = svc
        .test_login(Request::new(TestLoginRequest {
            username: "dev-user".to_string(),
        }))
        .await
        .expect("TestLogin should work when test-auth is enabled")
        .into_inner();

    assert!(!response.session_token.is_empty());
    assert_eq!(response.username, "dev-user");
}

/// Dev login and registration share one username rule: a name one refuses,
/// the other refuses with the same error (dev login once made "mcp lad",
/// a name no real account could have).
#[cfg(feature = "test-auth")]
#[tokio::test]
async fn dev_login_and_registration_refuse_the_same_names() {
    let svc = service().await;
    for name in [
        "",
        "   ",
        "mcp lad",
        "tab\there",
        &"x".repeat(MAX_USERNAME_CHARS + 1),
    ] {
        let dev = svc
            .test_login(Request::new(TestLoginRequest {
                username: name.to_string(),
            }))
            .await
            .expect_err("dev login must refuse it");
        let register = svc
            .register_start(Request::new(RegisterStartRequest {
                username: name.to_string(),
            }))
            .await
            .expect_err("registration must refuse it");
        assert_eq!(dev.code(), tonic::Code::InvalidArgument, "{name:?}");
        assert_eq!(dev.message(), register.message(), "{name:?}");
    }
}
