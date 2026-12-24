use super::*;
use tonic::Code;

// ── User Service ──

/// A bug report's line, and what may follow it, in characters.
pub const BUG_TITLE_CHARS: usize = 50;
pub const BUG_BODY_CHARS: usize = 250;
/// The longest motivational quote, in characters.
const QUOTE_CHARS: usize = 200;
/// The most log a report keeps: its newest end, past this.
const BUG_LOG_BYTES: usize = 2 << 20;

/// The biggest photo a report keeps: the app makes them smaller first.
const BUG_PHOTO_BYTES: usize = 1 << 20;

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
}

impl ServerUserService {
    pub fn new(db: ServerDb) -> Self {
        Self { db }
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
            // Always on. An app up to 26.51.2 offers the choice of food only
            // when told so: send it until `MIN_APP_VERSION` is past that,
            // then reserve the field.
            food_units: true,
            needs_new_passkey,
            // Every app MIN_APP_VERSION lets in reads the setting.
            body_figure: true,
            set_options: set_options(),
            revert_changes: super::revert_changes(),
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
        if req.photo.len() > BUG_PHOTO_BYTES
            || !(req.photo.is_empty() || req.photo.starts_with(b"\xff\xd8\xff"))
        {
            return Err(Status::invalid_argument(format!(
                "a report's photo is a JPEG of at most {BUG_PHOTO_BYTES} bytes"
            )));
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
                photo: &req.photo,
            })
            .await
            .map_err(internal_error)?
            .ok_or_else(|| {
                refused(
                    Code::ResourceExhausted,
                    "too_many_reports",
                    "too many reports",
                )
            })?;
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
            photo: !req.photo.is_empty(),
        });
        Ok(Response::new(ReportBugResponse { ticket_id: id }))
    }

    async fn list_my_tickets(
        &self,
        request: Request<ListMyTicketsRequest>,
    ) -> Result<Response<ListMyTicketsResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        info!(rpc = "ListMyTickets", %user_id, "request");
        let tickets = self.db.tickets_of(&user_id).await.map_err(internal_error)?;
        Ok(Response::new(ListMyTicketsResponse { tickets }))
    }

    async fn suggest_quote(
        &self,
        request: Request<SuggestQuoteRequest>,
    ) -> Result<Response<SuggestQuoteResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        info!(rpc = "SuggestQuote", %user_id, "request");
        // One line, however it was typed.
        let text = request.into_inner().text;
        let text = text.split_whitespace().collect::<Vec<_>>().join(" ");
        if text.is_empty() || text.chars().count() > QUOTE_CHARS {
            return Err(Status::invalid_argument(format!(
                "a quote is 1 to {QUOTE_CHARS} characters"
            )));
        }
        let quote = self
            .db
            .suggest_quote(&user_id, &text)
            .await
            .map_err(internal_error)?
            .ok_or_else(|| {
                refused(
                    Code::ResourceExhausted,
                    "too_many_quotes",
                    "too many quotes",
                )
            })?;
        crate::discord::quote_suggested(&quote.username, &quote.text);
        Ok(Response::new(SuggestQuoteResponse { quote: Some(quote) }))
    }

    async fn list_my_quotes(
        &self,
        request: Request<ListMyQuotesRequest>,
    ) -> Result<Response<ListMyQuotesResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        info!(rpc = "ListMyQuotes", %user_id, "request");
        let quotes = self.db.quotes_of(&user_id).await.map_err(internal_error)?;
        Ok(Response::new(ListMyQuotesResponse { quotes }))
    }

    async fn list_quotes(
        &self,
        request: Request<ListQuotesRequest>,
    ) -> Result<Response<ListQuotesResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        info!(rpc = "ListQuotes", %user_id, "request");
        let mut quotes = self.db.accepted_quotes().await.map_err(internal_error)?;
        // When someone wrote theirs is between them and the owner.
        for quote in &mut quotes {
            quote.created_at_ms = 0;
        }
        Ok(Response::new(ListQuotesResponse { quotes }))
    }

    async fn get_my_ticket_photo(
        &self,
        request: Request<GetMyTicketPhotoRequest>,
    ) -> Result<Response<GetMyTicketPhotoResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        let id = request.into_inner().ticket_id;
        info!(rpc = "GetMyTicketPhoto", %user_id, id, "request");
        let photo = self
            .db
            .ticket_photo_of(&user_id, id)
            .await
            .map_err(internal_error)?
            .unwrap_or_default();
        Ok(Response::new(GetMyTicketPhotoResponse { photo }))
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

    /// Apps up to 26.51.2 offer the choice of food only when told they may.
    #[tokio::test]
    async fn the_user_says_the_app_may_record_a_food() {
        let dir = std::env::temp_dir().join(format!("lift-user-test-{}", uuid::Uuid::new_v4()));
        let db = ServerDb::new_in_dir(&dir).await.unwrap();
        let (_, token) = db
            .get_or_create_user_with_auth_session("kim")
            .await
            .unwrap();
        let mut request = Request::new(GetUserRequest {});
        request
            .metadata_mut()
            .insert("x-session-token", token.parse().unwrap());
        let answer = ServerUserService::new(db)
            .get_user(request)
            .await
            .unwrap()
            .into_inner();
        assert!(answer.food_units);
        assert!(answer.user.is_some());
    }
}
