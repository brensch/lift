use super::*;
use schlift_core::events::{ChangeOp, ChangeProposed};
use schlift_core::program::ProgramRef;
use std::collections::HashMap;
use tonic::Code;

// ── Multiplayer Service ──
//
// Who is in which session is session_members (db/session.rs): one row per
// (session, user), the user's current session being the row with left_at 0.
// Where a member is up to is never stored or computed here: each partner's
// phone folds their workout's events, which the Sync stream forwards
// (sync.rs, schlift_core::session).
//
// A member's part in a session is one workout (session_members.workout_id):
// the first they train in after joining. Only its events reach the others.
//
// Transitions, each one write:
//   - JoinViaInvite / RespondJoinRequest: both users join the anchor's session
//     (or a new one); any other session they were in is left.
//   - Their first workout in it, ended, thrown away, or another started:
//     followed from what they push (ServerDb::follow_session). Ending it is
//     leaving with it on show a while; the others are out at once.
//   - Idle: a member whose workout in the session (or, before one, whose
//     joining) is SHOWN_FOR_MS old is out, written when first noticed
//     (get_user_current_session), so nothing they do later lands in it.
//   - LeaveCurrentSession: out and off show at once.
//
// The rows are never deleted (except with the account): they record who
// trained together, for GetTrainingPartners, rosters and the prior-pairing
// check in RequestJoinPartner.

/// Serialises the JoinViaInvite read-decide-write so two people joining the same
/// inviter at once can't each read "no session yet", mint separate sessions, and
/// leave the inviter in only one of them (orphaning the other joiner). Joins are
/// rare, so a single global lock is simpler than per-target locking and just as
/// correct for a single backend instance.
static JOIN_LOCK: tokio::sync::Mutex<()> = tokio::sync::Mutex::const_new(());

/// The message of the FAILED_PRECONDITION a join is refused with when both
/// people are already in groups of their own: the app says so in its own
/// words.
pub const TWO_GROUPS: &str = "two_groups";

#[derive(Clone)]
pub struct ServerMultiplayerService {
    pub db: ServerDb,
}

impl ServerMultiplayerService {
    /// The single session-placement path for both invite-accept and
    /// request-accept (`anchor` is the invite owner / requester). Someone on
    /// their own always goes to the one with company, whichever way round:
    /// the joiner's session when only the joiner has company (you scanning
    /// one friend's code after another gathers them all into your group),
    /// else the anchor's, made if they have none (one host pulling in
    /// several people forms one group). Two groups are never joined: when
    /// both have company in different sessions it refuses with
    /// [TWO_GROUPS] and nobody moves. Serialised behind a global lock so
    /// two people joining the same anchor at once can't each mint a
    /// separate session and orphan one of them.
    async fn gather_into_session(&self, anchor: &str, joiner: &str) -> ServerResult<String> {
        let _guard = JOIN_LOCK.lock().await;
        // Reading each one's session also drops them out of it if they have
        // gone idle there: an idle anchor starts afresh, and an idle joiner
        // joins afresh even in the session they were idle in.
        let anchor_session = self
            .db
            .get_user_current_session(anchor)
            .await
            .map_err(internal_error)?;
        let joiner_session = self
            .db
            .get_user_current_session(joiner)
            .await
            .map_err(internal_error)?;
        // Whoever is on their own comes to the one with company, whichever
        // way round the scan or the ask went. Two groups are never joined:
        // the one joining has to leave theirs first.
        let anchor_company = self.has_company(anchor_session.as_deref(), anchor).await?;
        let joiner_company = self.has_company(joiner_session.as_deref(), joiner).await?;
        let session_id = match (anchor_company, joiner_company) {
            (true, true) if anchor_session != joiner_session => {
                return Err(Status::failed_precondition(TWO_GROUPS).into());
            }
            (false, true) => joiner_session,
            _ => anchor_session,
        }
        .unwrap_or_else(|| Uuid::new_v4().to_string());
        for user in [anchor, joiner] {
            self.db
                .join_session(&session_id, user)
                .await
                .map_err(internal_error)?;
        }
        Ok(session_id)
    }

    /// Whether [user]'s [session] has anyone else in it now.
    async fn has_company(&self, session: Option<&str>, user: &str) -> ServerResult<bool> {
        let Some(session) = session else {
            return Ok(false);
        };
        let roster = self
            .db
            .session_roster(session)
            .await
            .map_err(internal_error)?;
        Ok(roster
            .iter()
            .any(|(id, _, ended_at_ms)| id != user && *ended_at_ms == 0))
    }
}

#[tonic::async_trait]
impl MultiplayerService for ServerMultiplayerService {
    async fn join_via_invite(
        &self,
        request: Request<JoinViaInviteRequest>,
    ) -> Result<Response<JoinViaInviteResponse>, Status> {
        let caller_id = authed_user_id(&request, &self.db).await?;
        let req = request.into_inner();
        let invite_token = req.invite_token;
        if invite_token.is_empty() {
            return Err(Status::invalid_argument("invite_token is required"));
        }
        let target_id = self
            .db
            .lookup_user_by_invite_token(&invite_token)
            .await
            .map_err(internal_error)?
            .ok_or_else(|| {
                refused(
                    Code::NotFound,
                    "unknown_invite",
                    "Invite token not recognised",
                )
            })?;
        info!(rpc = "JoinViaInvite", %caller_id, %target_id, "request");
        if target_id == caller_id {
            return Err(refused(
                Code::InvalidArgument,
                "own_invite",
                "cannot join via your own invite token",
            ));
        }

        // The invite owner is the host; the scanner joins their session. Same path
        // the request-accept flow uses, so several people scanning one code gather
        // into that one group.
        let session_id = self.gather_into_session(&target_id, &caller_id).await?;
        Ok(Response::new(JoinViaInviteResponse { session_id }))
    }

    async fn get_my_invite_token(
        &self,
        request: Request<GetMyInviteTokenRequest>,
    ) -> Result<Response<GetMyInviteTokenResponse>, Status> {
        let caller_id = authed_user_id(&request, &self.db).await?;
        let invite_token = self
            .db
            .get_invite_token(&caller_id)
            .await
            .map_err(internal_error)?
            .ok_or_else(|| Status::not_found("User not found"))?;
        Ok(Response::new(GetMyInviteTokenResponse { invite_token }))
    }

    async fn get_session_rosters(
        &self,
        request: Request<GetSessionRostersRequest>,
    ) -> Result<Response<GetSessionRostersResponse>, Status> {
        let caller_id = authed_user_id(&request, &self.db).await?;
        let req = request.into_inner();
        info!(rpc = "GetSessionRosters", %caller_id, sessions = req.session_ids.len(), "request");
        // Historical rosters: every member a session ever had, so they survive
        // everyone leaving. Identity only, and only for sessions the caller
        // was in.
        let mut sessions = self
            .db
            .list_session_partner_ids(&caller_id)
            .await
            .map_err(internal_error)?;
        let mut users: HashMap<String, Option<User>> = HashMap::new();
        let mut rosters = Vec::new();
        for session_id in req.session_ids {
            let Some(partner_ids) = sessions.remove(&session_id) else {
                continue;
            };
            let mut partners = Vec::with_capacity(partner_ids.len());
            for user_id in partner_ids {
                if !users.contains_key(&user_id) {
                    let user = self.db.get_user(&user_id).await.map_err(internal_error)?;
                    users.insert(user_id.clone(), user.map(as_seen_by_others));
                }
                if let Some(Some(user)) = users.get(&user_id) {
                    partners.push(user.clone());
                }
            }
            rosters.push(SessionRoster {
                session_id,
                partners,
            });
        }
        Ok(Response::new(GetSessionRostersResponse { rosters }))
    }

    async fn leave_current_session(
        &self,
        request: Request<LeaveCurrentSessionRequest>,
    ) -> Result<Response<LeaveCurrentSessionResponse>, Status> {
        let caller_id = authed_user_id(&request, &self.db).await?;
        info!(rpc = "LeaveCurrentSession", %caller_id, "request");
        if let Some(session_id) = self
            .db
            .get_user_session_pointer(&caller_id)
            .await
            .map_err(internal_error)?
        {
            self.db
                .leave_session(&session_id, &caller_id)
                .await
                .map_err(internal_error)?;
        }
        Ok(Response::new(LeaveCurrentSessionResponse {}))
    }

    async fn get_training_partners(
        &self,
        request: Request<GetTrainingPartnersRequest>,
    ) -> Result<Response<GetTrainingPartnersResponse>, Status> {
        let caller_id = authed_user_id(&request, &self.db).await?;
        info!(rpc = "GetTrainingPartners", %caller_id, "request");
        let rows = self
            .db
            .list_training_partners(&caller_id)
            .await
            .map_err(internal_error)?;
        let started: std::collections::HashSet<String> = self
            .db
            .alerted_about(&caller_id, crate::push::Alert::Started.as_str())
            .await
            .map_err(internal_error)?
            .into_iter()
            .collect();
        let mut shared = self
            .db
            .shared_workouts(&caller_id)
            .await
            .map_err(internal_error)?;
        let mut partners = Vec::with_capacity(rows.len());
        for (partner_id, sessions_together, last_trained_at_ms) in rows {
            if let Some(user) = self
                .db
                .get_user(&partner_id)
                .await
                .map_err(internal_error)?
            {
                partners.push(TrainingPartner {
                    user: Some(as_seen_by_others(user)),
                    sessions_together: sessions_together as i32,
                    last_trained_at_ms,
                    alerts: if started.contains(&partner_id) {
                        vec![FriendAlert::Started as i32]
                    } else {
                        vec![]
                    },
                    shared_template_ids: shared.remove(&partner_id).unwrap_or_default(),
                });
            }
        }
        Ok(Response::new(GetTrainingPartnersResponse { partners }))
    }

    async fn set_friend_alert(
        &self,
        request: Request<SetFriendAlertRequest>,
    ) -> Result<Response<SetFriendAlertResponse>, Status> {
        let caller_id = authed_user_id(&request, &self.db).await?;
        let req = request.into_inner();
        let alert = match FriendAlert::try_from(req.alert) {
            Ok(FriendAlert::Started) => crate::push::Alert::Started,
            _ => return Err(Status::invalid_argument("which alert?")),
        };
        info!(rpc = "SetFriendAlert", %caller_id, friend = %req.user_id, alert = alert.as_str(), on = req.on, "request");
        // Only of a friend; anyone may be let go.
        if req.on
            && !self
                .db
                .are_friends(&caller_id, &req.user_id)
                .await
                .map_err(internal_error)?
        {
            return Err(refused(
                Code::FailedPrecondition,
                "not_trained_together",
                "only someone you've trained with",
            ));
        }
        self.db
            .set_friend_alert(&caller_id, &req.user_id, alert.as_str(), req.on)
            .await
            .map_err(internal_error)?;
        Ok(Response::new(SetFriendAlertResponse {}))
    }

    async fn remove_friend(
        &self,
        request: Request<RemoveFriendRequest>,
    ) -> Result<Response<RemoveFriendResponse>, Status> {
        let caller_id = authed_user_id(&request, &self.db).await?;
        let req = request.into_inner();
        info!(rpc = "RemoveFriend", %caller_id, friend = %req.user_id, "request");
        if req.user_id.is_empty() || req.user_id == caller_id {
            return Err(Status::invalid_argument("which friend?"));
        }
        self.db
            .remove_friend(&caller_id, &req.user_id)
            .await
            .map_err(internal_error)?;
        Ok(Response::new(RemoveFriendResponse {}))
    }

    async fn suggest_workout(
        &self,
        request: Request<SuggestWorkoutRequest>,
    ) -> Result<Response<SuggestWorkoutResponse>, Status> {
        let caller_id = authed_user_id(&request, &self.db).await?;
        let req = request.into_inner();
        info!(rpc = "SuggestWorkout", %caller_id, owner = %req.user_id, "request");
        if !self
            .db
            .are_friends(&req.user_id, &caller_id)
            .await
            .map_err(internal_error)?
        {
            return Err(refused(
                Code::PermissionDenied,
                "not_let_in",
                "you're not gym bros",
            ));
        }
        let from = self
            .db
            .read_account(&caller_id, |a| a.program.clone())
            .await
            .map_err(internal_error)?;
        let name = self
            .db
            .get_user(&caller_id)
            .await
            .map_err(internal_error)?
            .map(|u| u.name)
            .unwrap_or_default();
        let _held = self.db.lock_owner(&req.user_id).await;
        // Still their friend, now that nothing else is being sent or withdrawn.
        if !self
            .db
            .are_friends(&req.user_id, &caller_id)
            .await
            .map_err(internal_error)?
        {
            return Err(refused(
                Code::PermissionDenied,
                "not_let_in",
                "you're not gym bros",
            ));
        }
        // Each workout goes to a friend once: asked again (another phone, a
        // lost answer), it is there already.
        if self
            .db
            .has_shared(&caller_id, &req.user_id, &req.template_id)
            .await
            .map_err(internal_error)?
        {
            return Ok(Response::new(SuggestWorkoutResponse {}));
        }
        let mut account = self
            .db
            .read_account(&req.user_id, Clone::clone)
            .await
            .map_err(internal_error)?;
        let now = crate::time::now_ms();
        let sender = format!("person:{caller_id}");
        let title = from
            .workout(&req.template_id)
            .map(|w| w.name.clone())
            .ok_or_else(|| Status::not_found("No such workout of yours"))?;
        // Workouts sent before and not answered yet go with this one, as
        // one change to answer (left out when they no longer fit).
        let mut base = (*account.program).clone();
        let (mut edits, mut titles, mut notes) = (Vec::new(), vec![title], vec![req.note]);
        let mut replacing = String::new();
        if let Some(waiting) =
            schlift_core::api::View::new(&account, now).waiting_program(&sender, "")
        {
            replacing.clone_from(&waiting.id);
            let over = waiting.program_over(&account.program, &account.muscle_groups);
            if let Some((Ok((program, _)), made)) = over {
                base = program;
                edits.extend_from_slice(made);
                titles.insert(0, waiting.proposed.title.clone());
                notes.insert(0, waiting.proposed.note.clone());
            }
        }
        let event_id = uuid::Uuid::new_v4().to_string();
        let new_id = format!("from_{}", &event_id[..8]);
        let added = schlift_core::program::edit::workout_suggestion(
            &from,
            &base,
            &req.template_id,
            &new_id,
        )
        .ok_or_else(|| Status::not_found("No such workout of yours"))?;
        let doc = schlift_core::program::edit::apply(&base, &added)
            .map_err(|e| Status::invalid_argument(format!("{}: {}", e.path, e.message)))?;
        let program = schlift_core::program::Program::parse(&doc.to_string())
            .map_err(|e| Status::invalid_argument(e.to_string()))?;
        edits.extend(added);
        let joined = |words: Vec<String>, with: &str| {
            let words: Vec<String> = words.into_iter().filter(|w| !w.is_empty()).collect();
            words.join(with)
        };
        let mut call = schlift_core::api::Call::new(&mut account, now, event_id);
        call.set_options = set_options();
        call.propose_change(
            ChangeProposed {
                ops: vec![ChangeOp::SetProgram {
                    program: ProgramRef::new(program),
                    edits,
                    note: String::new(),
                }],
                note: joined(notes, "\n"),
                title: joined(titles, ", "),
                from: sender,
                from_name: name,
                ..Default::default()
            },
            &replacing,
        )
        .map_err(|e| Status::invalid_argument(e.to_string()))?;
        let events = std::mem::take(&mut call.events);
        let placed = self
            .db
            .push_events(&req.user_id, events)
            .await
            .map_err(internal_error)?;
        self.db
            .record_shared(&caller_id, &req.user_id, &req.template_id)
            .await
            .map_err(internal_error)?;
        crate::push::changes_sent(&self.db, &req.user_id, &placed);
        Ok(Response::new(SuggestWorkoutResponse {}))
    }

    async fn request_join_partner(
        &self,
        request: Request<RequestJoinPartnerRequest>,
    ) -> Result<Response<RequestJoinPartnerResponse>, Status> {
        let caller_id = authed_user_id(&request, &self.db).await?;
        let req = request.into_inner();
        let partner_id = req.partner_user_id;
        if partner_id.is_empty() {
            return Err(Status::invalid_argument("partner_user_id is required"));
        }
        if partner_id == caller_id {
            return Err(Status::invalid_argument("cannot request yourself"));
        }
        info!(rpc = "RequestJoinPartner", %caller_id, %partner_id, "request");
        // Only a friend can be asked: someone never trained with, or removed,
        // is met by code first.
        if !self
            .db
            .are_friends(&caller_id, &partner_id)
            .await
            .map_err(internal_error)?
        {
            return Err(refused(
                Code::FailedPrecondition,
                "not_trained_together",
                "only someone you've trained with",
            ));
        }
        let request_id = Uuid::new_v4().to_string();
        let asked_at_ms = match self
            .db
            .create_join_request(&request_id, &caller_id, &partner_id)
            .await
            .map_err(internal_error)?
        {
            Ok(at) => at,
            Err(crate::db::AskRefused::Waiting) => {
                return Err(refused(
                    Code::ResourceExhausted,
                    "already_asked",
                    "asked already, and not answered yet",
                ));
            }
            Err(crate::db::AskRefused::TooSoon { .. }) => {
                return Err(refused(
                    Code::ResourceExhausted,
                    "asked_recently",
                    "asked again too soon",
                ));
            }
        };
        crate::push::join_requested(
            &self.db,
            &request_id,
            &caller_id,
            &partner_id,
            asked_at_ms + crate::db::JOIN_REQUEST_TTL_MS,
        );
        Ok(Response::new(RequestJoinPartnerResponse { request_id }))
    }

    async fn get_join_requests(
        &self,
        request: Request<GetJoinRequestsRequest>,
    ) -> Result<Response<GetJoinRequestsResponse>, Status> {
        let caller_id = authed_user_id(&request, &self.db).await?;
        Ok(Response::new(join_requests(&self.db, &caller_id).await?))
    }

    async fn get_gym_bro_stats(
        &self,
        request: Request<GetGymBroStatsRequest>,
    ) -> Result<Response<GetGymBroStatsResponse>, Status> {
        let caller_id = authed_user_id(&request, &self.db).await?;
        info!(rpc = "GetGymBroStats", %caller_id, "request");
        let stats =
            super::gym_bros::gym_bro_stats(&self.db, &caller_id, request.into_inner()).await?;
        Ok(Response::new(stats))
    }

    async fn motivate(
        &self,
        request: Request<MotivateRequest>,
    ) -> Result<Response<MotivateResponse>, Status> {
        let caller_id = authed_user_id(&request, &self.db).await?;
        let req = request.into_inner();
        info!(rpc = "Motivate", %caller_id, friend = %req.user_id, "request");
        super::gym_bros::motivate(&self.db, &caller_id, req).await?;
        Ok(Response::new(MotivateResponse {}))
    }

    async fn get_achievements_won(
        &self,
        request: Request<GetAchievementsWonRequest>,
    ) -> Result<Response<GetAchievementsWonResponse>, Status> {
        let caller_id = authed_user_id(&request, &self.db).await?;
        let (_, release) = client_labels(&request);
        let req = request.into_inner();
        info!(rpc = "GetAchievementsWon", %caller_id, moment = ?req.moment(), "request");
        let won = super::gym_bros::achievements_won(&self.db, &caller_id, &release, req).await?;
        Ok(Response::new(won))
    }

    async fn respond_join_request(
        &self,
        request: Request<RespondJoinRequestRequest>,
    ) -> Result<Response<RespondJoinRequestResponse>, Status> {
        let caller_id = authed_user_id(&request, &self.db).await?;
        let req = request.into_inner();
        if req.request_id.is_empty() {
            return Err(Status::invalid_argument("request_id is required"));
        }
        let (from_id, to_id) = self
            .db
            .get_join_request(
                &req.request_id,
                crate::time::now_ms() - crate::db::JOIN_REQUEST_TTL_MS,
            )
            .await
            .map_err(internal_error)?
            .ok_or_else(|| Status::not_found("request not found or already handled"))?;
        // Only the recipient may answer their own request.
        if to_id != caller_id {
            return Err(Status::permission_denied("not your request to answer"));
        }
        info!(rpc = "RespondJoinRequest", %caller_id, %from_id, accept = req.accept, "request");
        self.db
            .delete_join_request(&req.request_id)
            .await
            .map_err(internal_error)?;
        // Answered: off their other phones too.
        crate::push::join_request_closed(&self.db, &caller_id, &req.request_id);
        if !req.accept {
            return Ok(Response::new(RespondJoinRequestResponse {
                session_id: String::new(),
            }));
        }
        // Approved: everyone gathers into the *requester's* session — the person
        // who sent the asks is the host, so asking several people forms one group
        // instead of pulling the requester into a fresh 1:1 per accept. Same helper
        // the invite flow uses.
        let session_id = self.gather_into_session(&from_id, &caller_id).await?;
        Ok(Response::new(RespondJoinRequestResponse { session_id }))
    }
}

/// The caller's current session as they see it: who else is in it. Where
/// each is up to the stream sends as their workout's events. Empty when not
/// in one.
#[cfg(test)]
pub(super) async fn current_session(db: &ServerDb, user_id: &str) -> ServerResult<Session> {
    let current = db
        .get_user_current_session(user_id)
        .await
        .map_err(internal_error)?;
    session_view(db, user_id, current).await
}

/// That view of a session the caller is known to be in (or of none).
pub(super) async fn session_view(
    db: &ServerDb,
    user_id: &str,
    current: Option<String>,
) -> ServerResult<Session> {
    let Some(session_id) = current else {
        return Ok(Session::default());
    };
    let mut members = Vec::new();
    for (member, joined_at_ms, ended_at_ms) in db
        .session_roster(&session_id)
        .await
        .map_err(internal_error)?
    {
        if member == user_id {
            continue;
        }
        if let Some(user) = db.get_user(&member).await.map_err(internal_error)? {
            members.push(SessionMember {
                user: Some(as_seen_by_others(user)),
                joined_at_ms,
                ended_at_ms,
            });
        }
    }
    Ok(Session {
        session_id,
        members,
    })
}

/// Fresh requests to join the user (the last two minutes, so a stale ask
/// doesn't linger).
pub(super) async fn join_requests(
    db: &ServerDb,
    user_id: &str,
) -> ServerResult<GetJoinRequestsResponse> {
    let since = crate::time::now_ms() - crate::db::JOIN_REQUEST_TTL_MS;
    let rows = db
        .list_incoming_join_requests(user_id, since)
        .await
        .map_err(internal_error)?;
    let mut requests = Vec::with_capacity(rows.len());
    for (request_id, from_id, created_at_ms) in rows {
        if let Some(user) = db.get_user(&from_id).await.map_err(internal_error)? {
            requests.push(JoinRequest {
                request_id,
                from_user: Some(as_seen_by_others(user)),
                created_at_ms,
            });
        }
    }
    Ok(GetJoinRequestsResponse { requests })
}
