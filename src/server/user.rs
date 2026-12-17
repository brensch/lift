use super::*;
use tonic::Code;

// ── User Service ──

/// A bug report's line, and what may follow it, in characters.
pub const BUG_TITLE_CHARS: usize = 50;
pub const BUG_BODY_CHARS: usize = 250;
/// The most log a report keeps: its newest end, past this.
const BUG_LOG_BYTES: usize = 2 << 20;

/// Reports one person may send: a few at once, then one every ten minutes.
static BUG_REPORTS: std::sync::LazyLock<crate::rate::Limiter> =
    std::sync::LazyLock::new(|| crate::rate::Limiter::new(5, std::time::Duration::from_secs(600)));

/// The last `max` bytes of `text`, cut where a character starts.
fn tail(text: &str, max: usize) -> &str {
    if text.len() <= max {
        return text;
    }
    let mut start = text.len() - max;
    while !text.is_char_boundary(start) {
        start += 1;
    }
    &text[start..]
}

#[derive(Clone)]
pub struct ServerUserService {
    pub db: ServerDb,
    /// Whether the app may record the food its totals are counted in
    /// (`FoodUnitConfig`): env `FOOD_UNITS`, off by default. An app from
    /// before that setting can't read the event that holds it (its sync
    /// stops there), so it is turned on once `MIN_APP_VERSION` requires
    /// the app that knows it.
    pub food_units: bool,
}

impl ServerUserService {
    pub fn new(db: ServerDb) -> Self {
        Self {
            db,
            food_units: env_switch("FOOD_UNITS"),
        }
    }
}

#[tonic::async_trait]
impl UserService for ServerUserService {
    async fn register_push_token(
        &self,
        request: Request<RegisterPushTokenRequest>,
    ) -> Result<Response<RegisterPushTokenResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        let req = request.into_inner();
        let platform = match PushPlatform::try_from(req.platform) {
            Ok(PushPlatform::Apns) => crate::push::Platform::Apns,
            Ok(PushPlatform::ApnsSandbox) => crate::push::Platform::ApnsSandbox,
            Ok(PushPlatform::Fcm) => crate::push::Platform::Fcm,
            _ => return Err(Status::invalid_argument("which push service?")),
        };
        let token = req.token.trim();
        if token.is_empty() || token.len() > 4096 {
            return Err(Status::invalid_argument("not a push token"));
        }
        info!(rpc = "RegisterPushToken", %user_id, platform = platform.as_str(), "request");
        self.db
            .save_push_token(&user_id, platform.as_str(), token)
            .await
            .map_err(internal_error)?;
        Ok(Response::new(RegisterPushTokenResponse {}))
    }

    async fn unregister_push_token(
        &self,
        request: Request<UnregisterPushTokenRequest>,
    ) -> Result<Response<UnregisterPushTokenResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        let req = request.into_inner();
        info!(rpc = "UnregisterPushToken", %user_id, "request");
        self.db
            .delete_push_token(&user_id, req.token.trim())
            .await
            .map_err(internal_error)?;
        Ok(Response::new(UnregisterPushTokenResponse {}))
    }

    async fn get_user(
        &self,
        request: Request<GetUserRequest>,
    ) -> Result<Response<GetUserResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        info!(rpc = "GetUser", %user_id, "request");
        let user = self
            .db
            .get_user(&user_id)
            .await
            .map_err(internal_error)?
            .ok_or_else(|| Status::not_found("User not found"))?;
        // Stuck passkeys: remove once none is left (docs/architecture/auth.md).
        let needs_new_passkey = self
            .db
            .needs_new_passkey(&user_id)
            .await
            .map_err(internal_error)?;
        Ok(Response::new(GetUserResponse {
            user: Some(user),
            food_units: self.food_units,
            needs_new_passkey,
        }))
    }

    async fn update_my_profile(
        &self,
        request: Request<UpdateMyProfileRequest>,
    ) -> Result<Response<UpdateMyProfileResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        let req = request.into_inner();
        info!(rpc = "UpdateMyProfile", %user_id, "request");

        let user = self
            .db
            .update_user_profile(
                &user_id,
                &req.profile_emoji,
                &req.profile_color_hex,
                req.body_weight_kg,
                req.body_weight_measured_at_ms,
            )
            .await
            .map_err(internal_error)?
            .ok_or_else(|| Status::not_found("User not found"))?;

        if let Some(session_id) = self
            .db
            .get_user_current_session(&user_id)
            .await
            .map_err(internal_error)?
        {
            // Their partners see the new profile.
            self.db.session_changed(&session_id);
        }

        Ok(Response::new(UpdateMyProfileResponse { user: Some(user) }))
    }

    async fn report_bug(
        &self,
        request: Request<ReportBugRequest>,
    ) -> Result<Response<ReportBugResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        let (platform, app_version) = client_labels(&request);
        let req = request.into_inner();
        info!(rpc = "ReportBug", %user_id, "request");
        let title = req.title.trim();
        let body = req.body.trim();
        if title.is_empty() {
            return Err(Status::invalid_argument(
                "a report needs a line saying what went wrong",
            ));
        }
        if title.chars().count() > BUG_TITLE_CHARS || body.chars().count() > BUG_BODY_CHARS {
            return Err(Status::invalid_argument(format!(
                "a report is at most {BUG_TITLE_CHARS} characters, then {BUG_BODY_CHARS}"
            )));
        }
        if !BUG_REPORTS.allow(&user_id) {
            return Err(refused(
                Code::ResourceExhausted,
                "too_many_reports",
                "too many reports",
            ));
        }
        let logs = tail(&req.logs, BUG_LOG_BYTES);
        let id = self
            .db
            .record_bug_report(&crate::db::bug_reports::BugReport {
                user_id: &user_id,
                title,
                body,
                logs,
                app_version: &app_version,
                platform: &platform,
            })
            .await
            .map_err(internal_error)?;
        let username = self
            .db
            .get_user(&user_id)
            .await
            .map_err(internal_error)?
            .map(|u| u.name)
            .unwrap_or_default();
        crate::discord::bug_report(crate::discord::Report {
            id,
            username,
            title: title.to_string(),
            body: body.to_string(),
            app_version,
            platform,
            logs: logs.to_string(),
        });
        Ok(Response::new(ReportBugResponse {}))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_long_log_keeps_its_newest_end() {
        assert_eq!(tail("abcdef", 3), "def");
        assert_eq!(tail("ab", 3), "ab");
        // Never cut inside a character.
        assert_eq!(tail("aé", 1), "");
        assert_eq!(tail("aéb", 3), "éb");
    }

    /// The app hears whether it may record a food (`FOOD_UNITS`).
    #[tokio::test]
    async fn the_user_says_whether_the_app_may_record_a_food() {
        let dir = std::env::temp_dir().join(format!("lift-user-test-{}", uuid::Uuid::new_v4()));
        let db = ServerDb::new_in_dir(&dir).await.unwrap();
        let (_, token) = db
            .get_or_create_user_with_auth_session("kim")
            .await
            .unwrap();
        for food_units in [false, true] {
            let mut request = Request::new(GetUserRequest {});
            request
                .metadata_mut()
                .insert("x-session-token", token.parse().unwrap());
            let service = ServerUserService {
                db: db.clone(),
                food_units,
            };
            let answer = service.get_user(request).await.unwrap().into_inner();
            assert_eq!(answer.food_units, food_units);
            assert!(answer.user.is_some());
        }
    }
}
