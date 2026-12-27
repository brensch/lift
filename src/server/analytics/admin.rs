//! The admin page's service: page views and who makes them, everyone's
//! training, what fails in the app, what assistants said, and the recoveries
//! asked for.

use super::assistants::{assistant_stats, DAY_MS};
use super::failures::failure_stats;
use super::training::{training_stats, Training};
use super::*;
use crate::db::{moments, AccountRow, Approval, Recovery, MAX_STATS_WINDOW_DAYS};
use futures_util::StreamExt;
use schlift_core::gym_stats::training_now;

const TRAIL_LIMIT: i64 = 500;
/// The workouts shown of the account a recovery asks for.
const RECENT_WORKOUTS_SHOWN: usize = 8;
/// The longest thing said on a ticket, in characters.
const TICKET_REPLY_CHARS: usize = 1_000;
/// The log lines shown of one failure.
const FAILURE_LOGS_SHOWN: i64 = 20;
/// Accounts folded at once for a training answer.
const FOLDS_AT_ONCE: usize = 8;

/// The look-back window asked for, in days: 30 unless said, a year at most.
fn window_days(days: i32) -> i32 {
    match days {
        d if d <= 0 => 30,
        d => (d as i64).min(MAX_STATS_WINDOW_DAYS) as i32,
    }
}

/// A request to get into an account, as an admin is shown it: never its code.
fn recovery_request(recovery: Recovery) -> RecoveryRequest {
    RecoveryRequest {
        no_account: recovery.user_id.is_none(),
        request_id: recovery.request_id,
        username: recovery.username,
        created_at: recovery.created_at,
        platform: recovery.platform,
        created_ip: recovery.created_ip,
        passkeys: recovery.passkeys,
        logins: recovery.logins,
        last_seen_ms: recovery.last_seen_ms,
        status: recovery.status,
        decided_at: recovery.decided_at,
    }
}

// ── Admin Service ──

#[derive(Clone)]
pub struct ServerAdminService {
    pub db: ServerDb,
}

#[tonic::async_trait]
impl AdminService for ServerAdminService {
    async fn get_admin_status(
        &self,
        request: Request<GetAdminStatusRequest>,
    ) -> Result<Response<GetAdminStatusResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        let is_admin = self.db.is_admin(&user_id).await.map_err(internal_error)?;
        Ok(Response::new(GetAdminStatusResponse { is_admin }))
    }

    async fn get_stats(
        &self,
        request: Request<GetStatsRequest>,
    ) -> Result<Response<GetStatsResponse>, Status> {
        let admin_id = authed_admin_id(&request, &self.db).await?;
        let req = request.into_inner();
        info!(rpc = "GetStats", %admin_id, days = req.days, "request");

        let days = window_days(req.days);
        let since = now_unix() - days as i64 * 86_400;
        let since_ms = since * 1000;

        // A trail link can outlive its user (a deleted account): an unknown
        // name is an empty trail, not a failed page.
        let trail_user = match req.trail_username.trim() {
            "" => None,
            username => self
                .db
                .get_user_by_name(username)
                .await
                .map_err(internal_error)?,
        };
        let trail = match trail_user {
            Some(user) => self
                .db
                .user_trail(&user.id, TRAIL_LIMIT)
                .await
                .map_err(internal_error)?,
            None => Vec::new(),
        };

        let auth_attempts = self
            .db
            .auth_attempt_stats(since)
            .await
            .map_err(internal_error)?;
        let new_users = auth_attempts
            .iter()
            .filter(|a| a.kind == "register" && a.outcome == "ok")
            .map(|a| a.count)
            .sum();

        Ok(Response::new(GetStatsResponse {
            days,
            pages: self.db.page_stats(since_ms).await.map_err(internal_error)?,
            daily: self
                .db
                .daily_stats(since_ms)
                .await
                .map_err(internal_error)?,
            auth_attempts,
            users: self
                .db
                .user_activity(since_ms)
                .await
                .map_err(internal_error)?,
            trail,
            active_users: self
                .db
                .active_users(since_ms)
                .await
                .map_err(internal_error)?,
            total_users: self.db.total_users().await.map_err(internal_error)?,
            new_users,
        }))
    }

    /// Everyone's accounts and finished workouts. The server keeps no
    /// folded account: each is folded from its events here, for this
    /// answer, and dropped.
    async fn get_training_stats(
        &self,
        request: Request<GetTrainingStatsRequest>,
    ) -> Result<Response<GetTrainingStatsResponse>, Status> {
        let admin_id = authed_admin_id(&request, &self.db).await?;
        let days = window_days(request.into_inner().days);
        info!(rpc = "GetTrainingStats", %admin_id, days, "request");
        let now = now_ms();

        let rows = self.db.account_rows().await.map_err(internal_error)?;
        let together = self
            .db
            .workouts_done_together()
            .await
            .map_err(internal_error)?;
        let accounts: Vec<(AccountRow, Training)> = futures_util::stream::iter(rows)
            .map(|row| async move {
                let folded = self
                    .db
                    .read_account(&row.user_id, move |account| Training {
                        workouts: View::new(account, now).list_workout_summaries().workouts,
                        lifting_now: training_now(account, now).is_some(),
                    })
                    .await;
                // One account that won't fold is shown without its
                // training, not the page without everyone's.
                let training = folded.unwrap_or_else(|error| {
                    tracing::warn!(user_id = %row.user_id, %error, "account did not fold for stats");
                    Training::default()
                });
                (row, training)
            })
            .buffered(FOLDS_AT_ONCE)
            .collect()
            .await;

        Ok(Response::new(training_stats(
            accounts,
            &together,
            days,
            now - i64::from(days) * 86_400_000,
        )))
    }

    async fn list_recoveries(
        &self,
        request: Request<ListRecoveriesRequest>,
    ) -> Result<Response<ListRecoveriesResponse>, Status> {
        let admin_id = authed_admin_id(&request, &self.db).await?;
        info!(rpc = "ListRecoveries", %admin_id, "request");
        let recoveries = self
            .db
            .list_recoveries()
            .await
            .map_err(internal_error)?
            .into_iter()
            .map(recovery_request)
            .collect();
        Ok(Response::new(ListRecoveriesResponse { recoveries }))
    }

    async fn list_assistant_feedback(
        &self,
        request: Request<ListAssistantFeedbackRequest>,
    ) -> Result<Response<ListAssistantFeedbackResponse>, Status> {
        let admin_id = authed_admin_id(&request, &self.db).await?;
        info!(rpc = "ListAssistantFeedback", %admin_id, "request");
        let feedback = self
            .db
            .assistant_feedback(200)
            .await
            .map_err(internal_error)?
            .into_iter()
            .map(|f| AssistantFeedback {
                username: f.username,
                client_name: f.client_name,
                tool: f.tool,
                text: f.text,
                trouble: f.trouble,
                created_at: f.created_at,
            })
            .collect();
        Ok(Response::new(ListAssistantFeedbackResponse { feedback }))
    }

    async fn get_assistant_stats(
        &self,
        request: Request<GetAssistantStatsRequest>,
    ) -> Result<Response<GetAssistantStatsResponse>, Status> {
        let admin_id = authed_admin_id(&request, &self.db).await?;
        let days = window_days(request.into_inner().days);
        info!(rpc = "GetAssistantStats", %admin_id, days, "request");
        let since_ms = now_ms() - i64::from(days) * DAY_MS;
        let calls = self
            .db
            .tool_calls_since(since_ms)
            .await
            .map_err(internal_error)?;
        let connected = self
            .db
            .connected_assistants()
            .await
            .map_err(internal_error)?;
        Ok(Response::new(assistant_stats(days, &calls, &connected)))
    }

    async fn get_failures(
        &self,
        request: Request<GetFailuresRequest>,
    ) -> Result<Response<GetFailuresResponse>, Status> {
        let admin_id = authed_admin_id(&request, &self.db).await?;
        let days = window_days(request.into_inner().days);
        info!(rpc = "GetFailures", %admin_id, days, "request");
        let since_day = now_ms().div_euclid(DAY_MS) - i64::from(days) + 1;
        let stats = self
            .db
            .failure_stats(since_day)
            .await
            .map_err(internal_error)?;
        let versions = self.db.failure_versions().await.map_err(internal_error)?;
        Ok(Response::new(GetFailuresResponse {
            days,
            failures: failure_stats(stats, &versions),
        }))
    }

    async fn get_failure_logs(
        &self,
        request: Request<GetFailureLogsRequest>,
    ) -> Result<Response<GetFailureLogsResponse>, Status> {
        let admin_id = authed_admin_id(&request, &self.db).await?;
        let of = request.into_inner();
        info!(rpc = "GetFailureLogs", %admin_id, "request");
        let logs = self
            .db
            .failure_logs(&of, FAILURE_LOGS_SHOWN)
            .await
            .map_err(internal_error)?;
        Ok(Response::new(GetFailureLogsResponse { logs }))
    }

    async fn list_suggested_quotes(
        &self,
        request: Request<ListSuggestedQuotesRequest>,
    ) -> Result<Response<ListSuggestedQuotesResponse>, Status> {
        let admin_id = authed_admin_id(&request, &self.db).await?;
        info!(rpc = "ListSuggestedQuotes", %admin_id, "request");
        let decided = request.into_inner().decided;
        let quotes = self
            .db
            .suggested_quotes(decided)
            .await
            .map_err(internal_error)?;
        Ok(Response::new(ListSuggestedQuotesResponse { quotes }))
    }

    async fn decide_quote(
        &self,
        request: Request<DecideQuoteRequest>,
    ) -> Result<Response<DecideQuoteResponse>, Status> {
        let admin_id = authed_admin_id(&request, &self.db).await?;
        let DecideQuoteRequest { quote_id, accept } = request.into_inner();
        info!(rpc = "DecideQuote", %admin_id, quote_id, accept, "request");
        let status = if accept {
            QuoteStatus::Accepted
        } else {
            QuoteStatus::Declined
        };
        let (quote, user_id, changed) = self
            .db
            .decide_quote(quote_id, status)
            .await
            .map_err(internal_error)?
            .ok_or_else(|| Status::not_found("no such quote"))?;
        if changed {
            if accept {
                self.db
                    .record_moment(&user_id, moments::QUOTE_ACCEPTED, "", now_ms())
                    .await
                    .map_err(internal_error)?;
            }
            crate::push::answered(
                &self.db,
                &user_id,
                crate::push::Notification::QuoteDecided {
                    quote_id,
                    text: quote.text.clone(),
                    accepted: accept,
                },
            );
        }
        Ok(Response::new(DecideQuoteResponse { quote: Some(quote) }))
    }

    async fn list_tickets(
        &self,
        request: Request<ListTicketsRequest>,
    ) -> Result<Response<ListTicketsResponse>, Status> {
        let admin_id = authed_admin_id(&request, &self.db).await?;
        info!(rpc = "ListTickets", %admin_id, "request");
        let closed = request.into_inner().closed;
        let tickets = self.db.tickets(closed).await.map_err(internal_error)?;
        Ok(Response::new(ListTicketsResponse { tickets }))
    }

    async fn get_ticket_files(
        &self,
        request: Request<GetTicketFilesRequest>,
    ) -> Result<Response<GetTicketFilesResponse>, Status> {
        let admin_id = authed_admin_id(&request, &self.db).await?;
        let id = request.into_inner().ticket_id;
        info!(rpc = "GetTicketFiles", %admin_id, id, "request");
        let (photo, logs) = self
            .db
            .ticket_files(id)
            .await
            .map_err(internal_error)?
            .ok_or_else(|| Status::not_found("no such ticket"))?;
        Ok(Response::new(GetTicketFilesResponse { photo, logs }))
    }

    async fn answer_ticket(
        &self,
        request: Request<AnswerTicketRequest>,
    ) -> Result<Response<AnswerTicketResponse>, Status> {
        let admin_id = authed_admin_id(&request, &self.db).await?;
        let req = request.into_inner();
        let body = req.body.trim();
        info!(rpc = "AnswerTicket", %admin_id, id = req.ticket_id, close = req.close, "request");
        if body.chars().count() > TICKET_REPLY_CHARS {
            return Err(Status::invalid_argument(format!(
                "a reply is at most {TICKET_REPLY_CHARS} characters"
            )));
        }
        let (ticket, user_id, closed) = self
            .db
            .answer_ticket(req.ticket_id, body, req.close)
            .await
            .map_err(internal_error)?
            .ok_or_else(|| Status::not_found("no such ticket"))?;
        if closed || !body.is_empty() {
            crate::push::answered(
                &self.db,
                &user_id,
                crate::push::Notification::TicketAnswered {
                    ticket_id: req.ticket_id,
                    title: ticket.ticket.clone().unwrap_or_default().title,
                    body: body.to_string(),
                    closed,
                },
            );
        }
        Ok(Response::new(AnswerTicketResponse {
            ticket: Some(ticket),
        }))
    }

    /// The waiting request a code belongs to, with the account it asks
    /// for laid out: what its owner would know and a stranger would not,
    /// for the admin to ask about before approving.
    async fn get_recovery(
        &self,
        request: Request<GetRecoveryRequest>,
    ) -> Result<Response<GetRecoveryResponse>, Status> {
        let admin_id = authed_admin_id(&request, &self.db).await?;
        let code = request.into_inner().code;
        let nothing = || Status::not_found("No waiting request has that code.");
        let recovery = self
            .db
            .recovery_by_code(&code)
            .await
            .map_err(internal_error)?
            .ok_or_else(nothing)?;
        info!(rpc = "GetRecovery", %admin_id, username = %recovery.username, "request");
        // For a username nobody holds there is no account to read: the
        // admin is shown the request, to say the name is wrong.
        let Some(user_id) = recovery.user_id.clone() else {
            return Ok(Response::new(GetRecoveryResponse {
                recovery: Some(recovery_request(recovery)),
                account: None,
            }));
        };
        let user = self
            .db
            .get_user(&user_id)
            .await
            .map_err(internal_error)?
            .ok_or_else(nothing)?;
        let row = self
            .db
            .account_row(&user_id)
            .await
            .map_err(internal_error)?
            .ok_or_else(nothing)?;

        let now = now_ms();
        let (training, templates) = self
            .db
            .read_account(&user_id, move |account| {
                let training = Training {
                    workouts: View::new(account, now).list_workout_summaries().workouts,
                    lifting_now: training_now(account, now).is_some(),
                };
                let templates = account
                    .program
                    .workouts
                    .iter()
                    .map(|t| t.name.clone())
                    .collect();
                (training, templates)
            })
            .await
            .map_err(internal_error)?;
        let together = self
            .db
            .workouts_done_together()
            .await
            .map_err(internal_error)?;
        // The one account's training, all of it: the window is all time.
        let mut stats = training_stats(vec![(row, training)], &together, 0, 0);
        stats.workouts.truncate(RECENT_WORKOUTS_SHOWN);

        let mut partners = Vec::new();
        for (partner_id, sessions_together, last_trained_at) in self
            .db
            .list_training_partners(&user_id)
            .await
            .map_err(internal_error)?
        {
            if let Some(partner) = self
                .db
                .get_user(&partner_id)
                .await
                .map_err(internal_error)?
            {
                partners.push(AdminPartner {
                    username: partner.name,
                    sessions_together: sessions_together as i32,
                    last_trained_at,
                });
            }
        }
        partners.sort_by_key(|a| std::cmp::Reverse(a.sessions_together));

        let passkeys = self
            .db
            .list_passkey_metadata(&user_id)
            .await
            .map_err(internal_error)?
            .into_iter()
            .map(|(_, created_at, json, created_ip)| {
                let value: serde_json::Value =
                    serde_json::from_str(&json).unwrap_or(serde_json::Value::Null);
                let strings = |key: &str| -> Vec<String> {
                    value
                        .get(key)
                        .and_then(|t| t.as_array())
                        .map(|items| {
                            items
                                .iter()
                                .filter_map(|item| item.as_str().map(str::to_string))
                                .collect()
                        })
                        .unwrap_or_default()
                };
                AdminPasskey {
                    name: value
                        .get("cred_name")
                        .and_then(|n| n.as_str())
                        .unwrap_or_default()
                        .to_string(),
                    created_at,
                    created_ip: created_ip.unwrap_or_default(),
                    transports: strings("transports"),
                }
            })
            .collect();

        Ok(Response::new(GetRecoveryResponse {
            account: Some(RecoveryAccount {
                user: stats.users.pop(),
                emoji: user.profile_emoji,
                color_hex: user.profile_color_hex,
                body_weight_kg: user.body_weight_kg as f64,
                last_active_at: self
                    .db
                    .last_login_use(&user_id)
                    .await
                    .map_err(internal_error)?,
                passkeys,
                partners,
                templates,
                recent_workouts: stats.workouts,
                lifts: stats.exercises,
            }),
            recovery: Some(recovery_request(recovery)),
        }))
    }

    /// Approve the request whose code the admin was sent, or refuse one.
    /// Approving is by code and nothing else: the list an admin reads never
    /// shows codes, so the request approved is the one whose maker got
    /// their code to the admin.
    async fn decide_recovery(
        &self,
        request: Request<DecideRecoveryRequest>,
    ) -> Result<Response<DecideRecoveryResponse>, Status> {
        use decide_recovery_request::Request as Decision;
        let admin_id = authed_admin_id(&request, &self.db).await?;
        let req = request.into_inner();
        let recovery = match req.request {
            Some(Decision::ApproveCode(code)) => {
                match self
                    .db
                    .approve_recovery(&code, req.remove_other_passkeys)
                    .await
                    .map_err(internal_error)?
                {
                    Approval::Approved(recovery) => recovery,
                    Approval::NoSuchCode => {
                        info!(rpc = "DecideRecovery", %admin_id, "no waiting request has the code");
                        return Err(Status::not_found("No waiting request has that code."));
                    }
                    Approval::NoSuchAccount => {
                        return Err(Status::failed_precondition(
                            "Nobody has that username: there is no account to let them into.",
                        ));
                    }
                    Approval::AlreadyRegistered => {
                        return Err(Status::already_exists(
                            "That passkey has been registered since.",
                        ));
                    }
                }
            }
            Some(Decision::DenyRequestId(request_id)) => self
                .db
                .deny_recovery(&request_id, None)
                .await
                .map_err(internal_error)?
                .ok_or_else(|| Status::not_found("That request is not waiting."))?,
            None => return Err(Status::invalid_argument("approve a code or deny a request")),
        };
        info!(
            rpc = "DecideRecovery",
            %admin_id,
            username = %recovery.username,
            request_id = %recovery.request_id,
            status = %recovery.status,
            removed_other_passkeys = req.remove_other_passkeys,
            "decided"
        );
        Ok(Response::new(DecideRecoveryResponse {
            recovery: Some(recovery_request(recovery)),
        }))
    }
}
