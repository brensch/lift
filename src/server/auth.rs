use super::*;
use crate::auth::{AuthState, Refusal, SignIn};
use crate::db::shown_code;
use std::sync::Arc;
use tonic::Code;
use webauthn_rs::prelude::{PublicKeyCredential, RegisterPublicKeyCredential};

#[cfg(test)]
mod auth_attempt_tests;
#[cfg(test)]
mod ceremony_tests;
#[cfg(test)]
mod test_login_gate_tests;

// ── Auth Service ──

#[derive(Clone)]
pub struct ServerAuthService {
    pub db: ServerDb,
    pub auth_state: Arc<AuthState>,
}

impl ServerAuthService {
    // Attempt tracking is telemetry. A failure to write it is logged and
    // swallowed: it must never be the reason somebody cannot sign in.

    async fn track_attempt_start(
        &self,
        attempt_id: &str,
        kind: &str,
        platform: &str,
        app_version: &str,
    ) {
        if let Err(e) = self
            .db
            .start_auth_attempt(attempt_id, kind, platform, app_version)
            .await
        {
            tracing::warn!(error = %e, "failed to record auth attempt start");
        }
    }

    async fn track_attempt_finish(&self, attempt_id: &str, outcome: &str, reason: &str) {
        let reason: String = reason.chars().take(80).collect();
        if let Err(e) = self
            .db
            .finish_auth_attempt(attempt_id, outcome, &reason)
            .await
        {
            tracing::warn!(error = %e, "failed to record auth attempt finish");
        }
    }
}

/// On a sign-in refused because its passkey is waiting for an admin: the
/// recovery request it belongs to.
const RECOVERY_REQUEST_HEADER: &str = "x-recovery-request";

/// Longest username a new account may take.
const MAX_USERNAME_CHARS: usize = 64;

/// The ids a ceremony hands out are uuids: anything longer is refused before
/// it is logged or looked up.
fn id_too_long(id: &str) -> bool {
    id.len() > 64
}

/// The one rule for a username: what registration and dev login both
/// accept, as the error to refuse with (`invalid_argument`). The app and the
/// website show it as it comes; they keep no copy of the rule, so the two
/// sign-ins can't disagree about a name.
fn username_problem(username: &str) -> Option<&'static str> {
    if username.is_empty() {
        Some("username is required")
    } else if username.chars().any(char::is_whitespace) {
        Some("username cannot contain spaces")
    } else if username.chars().count() > MAX_USERNAME_CHARS
        || username.chars().any(|c| c.is_control() || invisible(c))
    {
        Some("username is not valid")
    } else {
        None
    }
}

/// Characters that show as nothing (zero-width spaces and joiners, marks
/// that flip text direction, soft hyphens): a name holding one reads as
/// another person's.
fn invisible(c: char) -> bool {
    matches!(
        c,
        '\u{00AD}' | '\u{061C}' | '\u{180E}' | '\u{200B}'..='\u{200F}'
            | '\u{202A}'..='\u{202E}' | '\u{2060}'..='\u{2069}' | '\u{FEFF}'
    )
}

/// Passkey names past this are cut short.
const MAX_PASSKEY_NAME_CHARS: usize = 64;

fn passkey_name(name: Option<String>) -> Option<String> {
    name.map(|n| n.chars().take(MAX_PASSKEY_NAME_CHARS).collect())
}

/// A refused ceremony as its caller hears it: the refusal's own words,
/// under a code a client can tell apart. `otherwise` is the code for a
/// credential that didn't verify or came too late, which differs between
/// signing in and registering.
fn refusal_status(refusal: Refusal, otherwise: Code) -> Status {
    let code = match refusal {
        Refusal::UnknownPasskey | Refusal::UnknownUser => Code::NotFound,
        Refusal::NotVerified => Code::FailedPrecondition,
        Refusal::AlreadyRegistered | Refusal::NameTaken => Code::AlreadyExists,
        Refusal::Busy | Refusal::TooManyRecoveries => Code::ResourceExhausted,
        Refusal::Internal => Code::Internal,
        Refusal::Expired | Refusal::Rejected => otherwise,
    };
    refused(code, refusal.slug(), refusal.message())
}

fn registering(refusal: Refusal) -> Status {
    refusal_status(refusal, Code::InvalidArgument)
}

fn signing_in(refusal: Refusal) -> Status {
    refusal_status(refusal, Code::Unauthenticated)
}

/// Where the request came from: the client Caddy names in X-Forwarded-For
/// (the last entry, the one it saw itself), else the connection's peer.
fn client_ip<T>(request: &Request<T>) -> Option<String> {
    request
        .metadata()
        .get("x-forwarded-for")
        .and_then(|v| v.to_str().ok())
        .and_then(|v| v.rsplit(',').next())
        .map(str::trim)
        .filter(|ip| !ip.is_empty())
        .map(str::to_string)
        .or_else(|| request.remote_addr().map(|a| a.ip().to_string()))
}

/// Who is counted as one client for the limit on ceremonies in flight: the
/// address, or for IPv6 its /64, which one host can move freely within.
pub(super) fn client_key<T>(request: &Request<T>) -> String {
    crate::rate::client_key(&client_ip(request).unwrap_or_default())
}

#[tonic::async_trait]
impl AuthService for ServerAuthService {
    /// Development-only login that bypasses WebAuthn entirely.
    ///
    /// Gated behind the `test-auth` Cargo feature. Without it this returns
    /// `permission_denied` unconditionally — production release builds
    /// (`cargo build --release --bin schlift`) do NOT enable the feature, so the
    /// bypass is not compiled in. Dev targets in the Makefile pass
    /// `--features test-auth` explicitly.
    ///
    /// This must never be enabled in a build that faces the internet: it issues a
    /// 30-day session token for any username, taking over the account if it
    /// already exists.
    #[cfg(not(feature = "test-auth"))]
    async fn test_login(
        &self,
        _request: Request<TestLoginRequest>,
    ) -> Result<Response<AuthResponse>, Status> {
        Err(Status::permission_denied("test login is not enabled"))
    }

    #[cfg(feature = "test-auth")]
    async fn test_login(
        &self,
        request: Request<TestLoginRequest>,
    ) -> Result<Response<AuthResponse>, Status> {
        let req = request.into_inner();
        let username = req.username.trim();
        info!(rpc = "TestLogin", %username, "request");
        if let Some(problem) = username_problem(username) {
            return Err(refused(Code::InvalidArgument, "bad_username", problem));
        }
        let (user, token) = self
            .db
            .get_or_create_user_with_auth_session(username)
            .await
            .map_err(internal_error)?;
        self.db.begin_account(&user.id).await;
        Ok(Response::new(AuthResponse {
            session_token: token,
            user_id: user.id,
            username: user.name,
        }))
    }

    async fn logout(
        &self,
        request: Request<LogoutRequest>,
    ) -> Result<Response<LogoutResponse>, Status> {
        let token = session_token(&request)
            .ok_or_else(|| Status::unauthenticated("Missing session token"))?;
        info!(rpc = "Logout", "request");
        self.db
            .delete_auth_session(token)
            .await
            .map_err(internal_error)?;
        Ok(Response::new(LogoutResponse {}))
    }

    async fn register_start(
        &self,
        request: Request<RegisterStartRequest>,
    ) -> Result<Response<RegisterStartResponse>, Status> {
        let (platform, app_version) = client_labels(&request);
        let client = client_key(&request);
        let req = request.into_inner();
        let username = req.username.trim().to_string();
        // Checked before it is logged: the caller chose it.
        if let Some(problem) = username_problem(&username) {
            return Err(refused(Code::InvalidArgument, "bad_username", problem));
        }
        info!(rpc = "RegisterStart", %username, "request");
        if self
            .db
            .get_user_by_name(&username)
            .await
            .map_err(internal_error)?
            .is_some()
        {
            return Err(refused(
                Code::AlreadyExists,
                "name_taken",
                "User already exists",
            ));
        }

        let (user_id, options) = self
            .auth_state
            .start_registration(&username, &client)
            .await
            .map_err(registering)?;
        self.track_attempt_start(&user_id, "register", &platform, &app_version)
            .await;
        let options_json =
            serde_json::to_string(&options).map_err(|e| Status::internal(e.to_string()))?;
        Ok(Response::new(RegisterStartResponse {
            user_id,
            options_json,
        }))
    }
    async fn register_finish(
        &self,
        request: Request<RegisterFinishRequest>,
    ) -> Result<Response<AuthResponse>, Status> {
        let remote_addr = client_ip(&request);
        let req = request.into_inner();
        if id_too_long(&req.user_id) {
            return Err(Status::invalid_argument("id too long"));
        }
        info!(rpc = "RegisterFinish", user_id = %req.user_id, "request");
        let credential: RegisterPublicKeyCredential = serde_json::from_str(&req.credential_json)
            .map_err(|e| Status::invalid_argument(format!("Invalid credential JSON: {}", e)))?;
        let username = match self
            .auth_state
            .finish_registration(
                &req.user_id,
                &credential,
                remote_addr,
                passkey_name(req.name),
            )
            .await
        {
            Ok(username) => username,
            Err(refusal) => {
                self.track_attempt_finish(&req.user_id, "rejected", refusal.slug())
                    .await;
                return Err(registering(refusal));
            }
        };
        self.track_attempt_finish(&req.user_id, "ok", "").await;
        let token = self
            .db
            .create_auth_session(&req.user_id)
            .await
            .map_err(internal_error)?;
        Ok(Response::new(AuthResponse {
            session_token: token,
            user_id: req.user_id,
            username,
        }))
    }
    async fn login_start(
        &self,
        request: Request<LoginStartRequest>,
    ) -> Result<Response<LoginStartResponse>, Status> {
        let (platform, app_version) = client_labels(&request);
        let client = client_key(&request);
        let req = request.into_inner();
        info!(rpc = "LoginStart", "request");
        if req
            .username
            .as_deref()
            .is_some_and(|name| name.trim().chars().count() > MAX_USERNAME_CHARS)
        {
            return Err(Status::invalid_argument("username too long"));
        }
        let (challenge_id, options) = match req.username.as_deref() {
            Some(username) if !username.trim().is_empty() => self
                .auth_state
                .start_authentication_with_username(username.trim(), &client)
                .await
                .map_err(signing_in)?,
            _ => self
                .auth_state
                .start_authentication(&client)
                .await
                .map_err(signing_in)?,
        };
        self.track_attempt_start(&challenge_id, "login", &platform, &app_version)
            .await;
        let options_json =
            serde_json::to_string(&options).map_err(|e| Status::internal(e.to_string()))?;
        Ok(Response::new(LoginStartResponse {
            challenge_id,
            options_json,
        }))
    }
    async fn login_finish(
        &self,
        request: Request<LoginFinishRequest>,
    ) -> Result<Response<AuthResponse>, Status> {
        let req = request.into_inner();
        if id_too_long(&req.challenge_id) {
            return Err(Status::invalid_argument("id too long"));
        }
        info!(rpc = "LoginFinish", challenge_id = %req.challenge_id, "request");
        let credential: PublicKeyCredential = serde_json::from_str(&req.credential_json)
            .map_err(|e| Status::invalid_argument(format!("Invalid credential JSON: {}", e)))?;
        let (token, user_id, username) = match self
            .auth_state
            .finish_authentication(&req.challenge_id, &credential)
            .await
        {
            Ok(SignIn::In {
                token,
                user_id,
                username,
            }) => (token, user_id, username),
            // A passkey made at /recover that no admin has approved yet:
            // not a login. Its holder is told which request it is, so the
            // website can show them their code again.
            Ok(SignIn::AwaitingApproval { request_id }) => {
                self.track_attempt_finish(&req.challenge_id, "rejected", "awaiting_approval")
                    .await;
                let mut status = Status::permission_denied(
                    "That passkey is waiting to be approved. It will sign in once it is.",
                );
                if let Ok(value) = request_id.parse() {
                    status.metadata_mut().insert(RECOVERY_REQUEST_HEADER, value);
                }
                return Err(status);
            }
            Err(refusal) => {
                self.track_attempt_finish(&req.challenge_id, "rejected", refusal.slug())
                    .await;
                return Err(signing_in(refusal));
            }
        };
        self.track_attempt_finish(&req.challenge_id, "ok", "").await;
        Ok(Response::new(AuthResponse {
            session_token: token,
            user_id,
            username,
        }))
    }
    async fn add_passkey_start(
        &self,
        request: Request<AddPasskeyStartRequest>,
    ) -> Result<Response<AddPasskeyStartResponse>, Status> {
        let user_id = match authed_fresh_user_id(&request, &self.db).await {
            Ok(user_id) => user_id,
            // Stuck passkeys: remove once none is left (docs/architecture/auth.md).
            // No step-up for an account whose every passkey is one no
            // sign-in may find (migrate's V22): it couldn't pass one, and the
            // new passkey is how it gets one that can. The server's own
            // records decide, and the first passkey added ends it.
            Err(stale) => {
                let user_id = authed_user_id(&request, &self.db).await?;
                if !self
                    .db
                    .needs_new_passkey(&user_id)
                    .await
                    .map_err(internal_error)?
                {
                    return Err(stale.into());
                }
                tracing::warn!(%user_id, "adding a passkey with no step-up: every passkey it has is undiscoverable");
                user_id
            }
        };
        info!(rpc = "AddPasskeyStart", %user_id, "request");
        let user = self
            .db
            .get_user(&user_id)
            .await
            .map_err(internal_error)?
            .ok_or_else(|| Status::not_found("User not found"))?;
        let options = self
            .auth_state
            .start_add_passkey(&user_id, &user.name, &client_key(&request))
            .await
            .map_err(registering)?;
        let options_json =
            serde_json::to_string(&options).map_err(|e| Status::internal(e.to_string()))?;
        Ok(Response::new(AddPasskeyStartResponse { options_json }))
    }
    async fn add_passkey_finish(
        &self,
        request: Request<AddPasskeyFinishRequest>,
    ) -> Result<Response<AddPasskeyFinishResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        info!(rpc = "AddPasskeyFinish", %user_id, "request");
        let remote_addr = client_ip(&request);
        let req = request.into_inner();
        let credential: RegisterPublicKeyCredential = serde_json::from_str(&req.credential_json)
            .map_err(|e| Status::invalid_argument(format!("Invalid credential JSON: {}", e)))?;
        self.auth_state
            .finish_add_passkey(&user_id, &credential, remote_addr, passkey_name(req.name))
            .await
            .map_err(registering)?;
        Ok(Response::new(AddPasskeyFinishResponse {}))
    }
    async fn delete_passkey(
        &self,
        request: Request<DeletePasskeyRequest>,
    ) -> Result<Response<DeletePasskeyResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        info!(rpc = "DeletePasskey", %user_id, "request");
        let token = session_token(&request).unwrap_or_default().to_string();
        let req = request.into_inner();
        let deleted = self
            .db
            .delete_credential(&user_id, &req.credential_id, &token)
            .await
            .map_err(internal_error)?;
        if !deleted {
            return Err(refused(
                Code::FailedPrecondition,
                "last_passkey",
                "Cannot delete the last passkey",
            ));
        }
        Ok(Response::new(DeletePasskeyResponse {}))
    }
    async fn list_passkeys(
        &self,
        request: Request<ListPasskeysRequest>,
    ) -> Result<Response<ListPasskeysResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        info!(rpc = "ListPasskeys", %user_id, "request");
        let rows = self
            .db
            .list_passkey_metadata(&user_id)
            .await
            .map_err(internal_error)?;
        let passkeys = rows
            .into_iter()
            .map(
                |(credential_id, created_at, credential_json, created_at_ip)| {
                    let value: serde_json::Value =
                        serde_json::from_str(&credential_json).unwrap_or(serde_json::Value::Null);
                    let name = value
                        .get("cred_name")
                        .and_then(|n| n.as_str())
                        .map(str::to_string);
                    let transports = value
                        .get("transports")
                        .and_then(|t| t.as_array())
                        .map(|items| {
                            items
                                .iter()
                                .filter_map(|item| item.as_str().map(str::to_string))
                                .collect()
                        })
                        .unwrap_or_default();
                    PasskeyInfo {
                        credential_id,
                        name,
                        created_at,
                        created_at_ip,
                        transports,
                    }
                },
            )
            .collect();
        Ok(Response::new(ListPasskeysResponse { passkeys }))
    }
    async fn delete_account(
        &self,
        request: Request<DeleteAccountRequest>,
    ) -> Result<Response<DeleteAccountResponse>, Status> {
        let user_id = authed_fresh_user_id(&request, &self.db).await?;
        info!(rpc = "DeleteAccount", %user_id, "request");
        self.db
            .delete_user_account_and_data(&user_id)
            .await
            .map_err(internal_error)?;
        Ok(Response::new(DeleteAccountResponse {
            deleted_user_id: user_id,
        }))
    }

    /// Deliberately unauthenticated, like the Start/Finish RPCs it annotates:
    /// the caller is by definition someone who failed to sign in. Do not copy
    /// this as a pattern. What keeps it safe is that it cannot create rows —
    /// it only labels a recent, still-unfinished attempt the server issued,
    /// once, with an enum value.
    async fn report_auth_failure(
        &self,
        request: Request<ReportAuthFailureRequest>,
    ) -> Result<Response<ReportAuthFailureResponse>, Status> {
        let req = request.into_inner();
        let reason = AuthFailureReason::try_from(req.reason)
            .unwrap_or(AuthFailureReason::Unspecified)
            .as_str_name()
            .trim_start_matches("AUTH_FAILURE_REASON_")
            .to_lowercase();
        info!(rpc = "ReportAuthFailure", %reason, "request");
        if req.attempt_id.len() > 64 {
            return Err(Status::invalid_argument("attempt_id too long"));
        }
        // Whether it landed is not revealed: an unknown id and a settled one
        // look the same to the caller.
        self.db
            .report_auth_failure(&req.attempt_id, &reason)
            .await
            .map_err(internal_error)?;
        Ok(Response::new(ReportAuthFailureResponse {}))
    }

    /// Unauthenticated: the caller has lost their passkey. It starts making
    /// a new one for the account holding the name; `recovery_finish` holds
    /// it aside, and it signs nothing in until an admin approves its code
    /// (`AdminService.DecideRecovery`). A name nobody holds is not refused:
    /// the request is held like any other, under the name as typed, with
    /// the attempt filed as `unknown_user`; an admin sent its code is told
    /// there is no such account, and it can only be turned down. Requests
    /// are bounded as sign-ups are not: five waiting per name, a thousand
    /// in all, each gone in a week.
    async fn recovery_start(
        &self,
        request: Request<RecoveryStartRequest>,
    ) -> Result<Response<RecoveryStartResponse>, Status> {
        let (platform, app_version) = client_labels(&request);
        let client = client_key(&request);
        let req = request.into_inner();
        let username = req.username.trim();
        if username.is_empty() || username.chars().count() > MAX_USERNAME_CHARS {
            return Err(Status::invalid_argument("username is required"));
        }
        info!(rpc = "RecoveryStart", %username, "request");
        let (request_id, options) = self
            .auth_state
            .start_recovery(username, &client)
            .await
            .map_err(registering)?;
        self.track_attempt_start(&request_id, "recovery", &platform, &app_version)
            .await;
        let options_json =
            serde_json::to_string(&options).map_err(|e| Status::internal(e.to_string()))?;
        Ok(Response::new(RecoveryStartResponse {
            request_id,
            options_json,
        }))
    }

    async fn recovery_finish(
        &self,
        request: Request<RecoveryFinishRequest>,
    ) -> Result<Response<RecoveryFinishResponse>, Status> {
        let remote_addr = client_ip(&request);
        let (platform, _) = client_labels(&request);
        let req = request.into_inner();
        if id_too_long(&req.request_id) {
            return Err(Status::invalid_argument("id too long"));
        }
        info!(rpc = "RecoveryFinish", request_id = %req.request_id, "request");
        let credential: RegisterPublicKeyCredential = serde_json::from_str(&req.credential_json)
            .map_err(|e| Status::invalid_argument(format!("Invalid credential JSON: {}", e)))?;
        match self
            .auth_state
            .finish_recovery(&req.request_id, &credential, remote_addr, &platform)
            .await
        {
            Ok((code, expires_at, known)) => {
                if known {
                    self.track_attempt_finish(&req.request_id, "ok", "").await;
                } else {
                    self.track_attempt_finish(
                        &req.request_id,
                        "rejected",
                        Refusal::UnknownUser.slug(),
                    )
                    .await;
                }
                Ok(Response::new(RecoveryFinishResponse { code, expires_at }))
            }
            Err(refusal) => {
                self.track_attempt_finish(&req.request_id, "rejected", refusal.slug())
                    .await;
                Err(registering(refusal))
            }
        }
    }

    /// Unauthenticated: the request id, random and known only to whoever
    /// made the request, is what lets its state be read.
    async fn recovery_status(
        &self,
        request: Request<RecoveryStatusRequest>,
    ) -> Result<Response<RecoveryStatusResponse>, Status> {
        let req = request.into_inner();
        if req.request_id.len() > 64 {
            return Err(Status::invalid_argument("request_id too long"));
        }
        let recovery = self
            .db
            .recovery(&req.request_id)
            .await
            .map_err(internal_error)?;
        let expired = RecoveryStatusResponse {
            state: RecoveryState::Expired as i32,
            ..Default::default()
        };
        let Some(recovery) = recovery else {
            return Ok(Response::new(expired));
        };
        let state = match recovery.status.as_str() {
            "approved" => RecoveryState::Approved,
            "denied" => RecoveryState::Denied,
            _ if recovery.waiting(now_unix()) => RecoveryState::Pending,
            _ => return Ok(Response::new(expired)),
        };
        let pending = state == RecoveryState::Pending;
        Ok(Response::new(RecoveryStatusResponse {
            state: state as i32,
            code: if pending {
                shown_code(&recovery.code)
            } else {
                String::new()
            },
            expires_at: if pending {
                recovery.created_at + crate::db::RECOVERY_TTL_SECONDS
            } else {
                0
            },
            username: recovery.username,
        }))
    }

    async fn list_my_recoveries(
        &self,
        request: Request<ListMyRecoveriesRequest>,
    ) -> Result<Response<ListMyRecoveriesResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        let recoveries = self
            .db
            .recoveries_waiting_for(&user_id)
            .await
            .map_err(internal_error)?
            .into_iter()
            .map(|r| PendingRecovery {
                request_id: r.request_id,
                created_at: r.created_at,
                platform: r.platform,
            })
            .collect();
        Ok(Response::new(ListMyRecoveriesResponse { recoveries }))
    }

    async fn deny_my_recovery(
        &self,
        request: Request<DenyMyRecoveryRequest>,
    ) -> Result<Response<DenyMyRecoveryResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        let req = request.into_inner();
        if id_too_long(&req.request_id) {
            return Err(Status::invalid_argument("id too long"));
        }
        info!(rpc = "DenyMyRecovery", %user_id, request_id = %req.request_id, "request");
        // One that is not theirs, or already decided, is left as it is.
        self.db
            .deny_recovery(&req.request_id, Some(&user_id))
            .await
            .map_err(internal_error)?;
        Ok(Response::new(DenyMyRecoveryResponse {}))
    }
}
