//! Tests for the multiplayer service's session roster + training-together history,
//! run against a real `ServerDb` on a temp directory through the real RPC handlers.

use super::*;

#[cfg(test)]
mod session_history_tests {
    use super::*;

    fn authed<T>(token: &str, msg: T) -> Request<T> {
        let mut req = Request::new(msg);
        req.metadata_mut()
            .insert("x-session-token", token.parse().unwrap());
        req
    }

    async fn setup() -> ServerMultiplayerService {
        let dir = std::env::temp_dir().join(format!("lift-mp-test-{}", Uuid::new_v4()));
        let db = ServerDb::new_in_dir(&dir).await.unwrap();
        ServerMultiplayerService { db }
    }

    async fn user(svc: &ServerMultiplayerService, name: &str) -> (String, String) {
        let (u, token) = svc
            .db
            .get_or_create_user_with_auth_session(name)
            .await
            .unwrap();
        (u.id, token)
    }

    fn has_member(session: &Session, user_id: &str) -> bool {
        session
            .members
            .iter()
            .any(|m| m.user.as_ref().map(|u| u.id.as_str()) == Some(user_id))
    }

    /// Leaving prunes the departed member from the LIVE view (the stale-peer bug),
    /// but the durable roster still records that they trained together.
    #[tokio::test]
    async fn leave_prunes_live_view_but_keeps_history() {
        let svc = setup().await;
        let (alice_id, alice_tok) = user(&svc, "alice").await;
        let (bob_id, bob_tok) = user(&svc, "bob").await;
        let alice_invite = svc.db.get_invite_token(&alice_id).await.unwrap().unwrap();

        svc.join_via_invite(authed(
            &bob_tok,
            JoinViaInviteRequest {
                invite_token: alice_invite,
            },
        ))
        .await
        .unwrap();

        // Alice sees Bob live.
        let sess = current_session(&svc.db, &alice_id).await.unwrap();
        assert!(
            has_member(&sess, &bob_id),
            "alice should see bob in the live session"
        );

        // Bob leaves.
        svc.leave_current_session(authed(&bob_tok, LeaveCurrentSessionRequest {}))
            .await
            .unwrap();

        // Live view no longer shows Bob.
        let sess2 = current_session(&svc.db, &alice_id).await.unwrap();
        assert!(
            !has_member(&sess2, &bob_id),
            "bob must be pruned from the live view after leaving"
        );

        // Historical roster survives leaving: GetSessionRosters (which backs a
        // past workout's "friends worked out with") still lists bob, even though
        // the live cache was pruned.
        let shared_session = sess.session_id.clone();
        let (_, carol_tok) = user(&svc, "carol").await;
        let outsider = svc
            .get_session_rosters(authed(
                &carol_tok,
                GetSessionRostersRequest {
                    session_ids: vec![shared_session.clone()],
                },
            ))
            .await
            .unwrap()
            .into_inner()
            .rosters;
        assert!(
            outsider.is_empty(),
            "someone who was not in the session must not see its roster"
        );
        let rosters = svc
            .get_session_rosters(authed(
                &alice_tok,
                GetSessionRostersRequest {
                    session_ids: vec![shared_session.clone(), "no-such-session".into()],
                },
            ))
            .await
            .unwrap()
            .into_inner()
            .rosters;
        assert_eq!(rosters.len(), 1, "only the session alice was in");
        assert_eq!(rosters[0].session_id, shared_session);
        let partner_ids: Vec<_> = rosters[0].partners.iter().map(|u| u.id.clone()).collect();
        assert_eq!(partner_ids, vec![bob_id.clone()], "everyone but alice");

        // History still records the pairing.
        let partners = svc
            .get_training_partners(authed(&alice_tok, GetTrainingPartnersRequest {}))
            .await
            .unwrap()
            .into_inner()
            .partners;
        assert_eq!(partners.len(), 1, "alice should have one training partner");
        assert_eq!(partners[0].user.as_ref().unwrap().id, bob_id);
        assert_eq!(partners[0].sessions_together, 1);
        assert!(partners[0].last_trained_at_ms > 0);

        // And it's symmetric.
        let bob_partners = svc
            .get_training_partners(authed(&bob_tok, GetTrainingPartnersRequest {}))
            .await
            .unwrap()
            .into_inner()
            .partners;
        assert_eq!(bob_partners.len(), 1);
        assert_eq!(bob_partners[0].user.as_ref().unwrap().id, alice_id);
    }

    /// A member who does nothing for SHOWN_FOR_MS is out on their own:
    /// they're no longer in a group. (The others' phones stop showing them,
    /// from what they last recorded: schlift_core::session.)
    #[tokio::test]
    async fn an_idle_member_drops_out() {
        let svc = setup().await;
        let (alice_id, _) = user(&svc, "alice").await;
        let (bob_id, bob_tok) = user(&svc, "bob").await;
        let alice_invite = svc.db.get_invite_token(&alice_id).await.unwrap().unwrap();
        svc.join_via_invite(authed(
            &bob_tok,
            JoinViaInviteRequest {
                invite_token: alice_invite,
            },
        ))
        .await
        .unwrap();

        svc.db
            .age_session_member(&bob_id, schlift_core::session::SHOWN_FOR_MS + 1)
            .await
            .unwrap();

        let alice_view = current_session(&svc.db, &alice_id).await.unwrap();
        assert!(
            has_member(&alice_view, &bob_id),
            "alice's roster still lists bob: her phone stops showing him"
        );
        let bob_view = current_session(&svc.db, &bob_id).await.unwrap();
        assert!(bob_view.session_id.is_empty(), "bob is in no group");
        // Noticed is written: he has left, and the others see him gone.
        assert!(svc
            .db
            .get_user_session_pointer(&bob_id)
            .await
            .unwrap()
            .is_none());
        let alice_view = current_session(&svc.db, &alice_id).await.unwrap();
        assert!(!has_member(&alice_view, &bob_id));
    }

    /// A workout started at `at`: its id and its events.
    fn workout_started(at: i64) -> (String, Vec<schlift_core::events::Event>) {
        let mut account = schlift_core::account::Account::default();
        let mut call = schlift_core::api::Call::new(&mut account, at, Uuid::new_v4().to_string());
        let started = call
            .start_workout(StartWorkoutRequest {
                exercises: vec!["pull_up".to_string()],
                ..Default::default()
            })
            .unwrap();
        (started.id, call.events)
    }

    /// Bob scans Alice's code and never trains then. Days later he starts a
    /// workout on his own: it is not put in that session, and he is gone
    /// from it, the moment it reaches the server.
    #[tokio::test]
    async fn a_member_who_never_trained_is_not_pulled_in_days_later() {
        let svc = setup().await;
        let (alice_id, _) = user(&svc, "alice").await;
        let (bob_id, bob_tok) = user(&svc, "bob").await;
        let alice_invite = svc.db.get_invite_token(&alice_id).await.unwrap().unwrap();
        let session_id = svc
            .join_via_invite(authed(
                &bob_tok,
                JoinViaInviteRequest {
                    invite_token: alice_invite,
                },
            ))
            .await
            .unwrap()
            .into_inner()
            .session_id;
        svc.db
            .age_session_member(&bob_id, 3 * schlift_core::session::SHOWN_FOR_MS)
            .await
            .unwrap();

        let (_, events) = workout_started(now_ms());
        svc.db.push_events(&bob_id, events).await.unwrap();
        assert!(
            svc.db
                .session_member_left_at(&session_id, &bob_id)
                .await
                .unwrap()
                > 0,
            "he left, before anything read it"
        );
        assert_eq!(
            svc.db.session_workouts(&session_id).await.unwrap()[&bob_id],
            ""
        );
        let bob_view = current_session(&svc.db, &bob_id).await.unwrap();
        assert!(
            bob_view.session_id.is_empty(),
            "so his phone puts it in none"
        );
    }

    /// Bob trained with Alice and walked off without pressing End. Days
    /// later his old workout is long quiet: he is out of the session, and
    /// the next workout he starts is his own.
    #[tokio::test]
    async fn a_member_who_never_ended_is_not_pulled_in_days_later() {
        let svc = setup().await;
        let (alice_id, _) = user(&svc, "alice").await;
        let (bob_id, bob_tok) = user(&svc, "bob").await;
        let alice_invite = svc.db.get_invite_token(&alice_id).await.unwrap().unwrap();
        let session_id = svc
            .join_via_invite(authed(
                &bob_tok,
                JoinViaInviteRequest {
                    invite_token: alice_invite,
                },
            ))
            .await
            .unwrap()
            .into_inner()
            .session_id;
        let days = 3 * schlift_core::session::SHOWN_FOR_MS;
        let (first, events) = workout_started(now_ms() - days);
        svc.db.push_events(&bob_id, events).await.unwrap();
        assert_eq!(
            svc.db.session_workouts(&session_id).await.unwrap()[&bob_id],
            first,
            "his workout in the session"
        );
        svc.db.age_session_member(&bob_id, days).await.unwrap();

        // Read before he trains again: out, and written so.
        let bob_view = current_session(&svc.db, &bob_id).await.unwrap();
        assert!(bob_view.session_id.is_empty());
        assert!(
            svc.db
                .session_member_left_at(&session_id, &bob_id)
                .await
                .unwrap()
                > 0
        );
        let alice_view = current_session(&svc.db, &alice_id).await.unwrap();
        assert!(!has_member(&alice_view, &bob_id));

        // The next one he starts stays his: the session keeps the old.
        let (_, events) = workout_started(now_ms());
        svc.db.push_events(&bob_id, events).await.unwrap();
        assert_eq!(
            svc.db.session_workouts(&session_id).await.unwrap()[&bob_id],
            first
        );
        assert!(current_session(&svc.db, &bob_id)
            .await
            .unwrap()
            .session_id
            .is_empty());
    }

    /// Starting another workout while the one in the session was never
    /// ended takes the member out at once, before anything reads it.
    #[tokio::test]
    async fn starting_another_workout_leaves_the_session() {
        let svc = setup().await;
        let (alice_id, _) = user(&svc, "alice").await;
        let (bob_id, bob_tok) = user(&svc, "bob").await;
        let alice_invite = svc.db.get_invite_token(&alice_id).await.unwrap().unwrap();
        let session_id = svc
            .join_via_invite(authed(
                &bob_tok,
                JoinViaInviteRequest {
                    invite_token: alice_invite,
                },
            ))
            .await
            .unwrap()
            .into_inner()
            .session_id;
        let (first, events) = workout_started(now_ms());
        svc.db.push_events(&bob_id, events).await.unwrap();
        let (_, events) = workout_started(now_ms());
        svc.db.push_events(&bob_id, events).await.unwrap();
        assert!(
            svc.db
                .session_member_left_at(&session_id, &bob_id)
                .await
                .unwrap()
                > 0
        );
        assert_eq!(
            svc.db.session_workouts(&session_id).await.unwrap()[&bob_id],
            first
        );
    }

    /// An idle member who then leaves still has their leave stamped on the
    /// group's roster, and their stale pointer is cleared.
    #[tokio::test]
    async fn an_idle_members_leave_is_stamped() {
        let svc = setup().await;
        let (alice_id, _) = user(&svc, "alice").await;
        let (bob_id, bob_tok) = user(&svc, "bob").await;
        let alice_invite = svc.db.get_invite_token(&alice_id).await.unwrap().unwrap();
        svc.join_via_invite(authed(
            &bob_tok,
            JoinViaInviteRequest {
                invite_token: alice_invite,
            },
        ))
        .await
        .unwrap();
        let session_id = svc
            .db
            .get_user_session_pointer(&bob_id)
            .await
            .unwrap()
            .unwrap();
        svc.db
            .age_session_member(&bob_id, schlift_core::session::SHOWN_FOR_MS + 1)
            .await
            .unwrap();

        svc.leave_current_session(authed(&bob_tok, LeaveCurrentSessionRequest {}))
            .await
            .unwrap();
        assert!(svc
            .db
            .get_user_session_pointer(&bob_id)
            .await
            .unwrap()
            .is_none());
        assert!(
            svc.db
                .session_member_left_at(&session_id, &bob_id)
                .await
                .unwrap()
                > 0,
            "bob's leave is on the roster"
        );
    }

    /// Request → approve: gated on a prior pairing; the recipient sees the request
    /// and approving lands both in a session.
    #[tokio::test]
    async fn request_then_approve_pairs_both() {
        let svc = setup().await;
        let (alice_id, alice_tok) = user(&svc, "alice").await;
        let (bob_id, bob_tok) = user(&svc, "bob").await;

        // Stranger gate: Alice can't ping Bob before they've ever trained.
        let err = svc
            .request_join_partner(authed(
                &alice_tok,
                RequestJoinPartnerRequest {
                    partner_user_id: bob_id.clone(),
                },
            ))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::FailedPrecondition);

        // Alice + Bob train together (via QR), then both leave.
        let alice_invite = svc.db.get_invite_token(&alice_id).await.unwrap().unwrap();
        svc.join_via_invite(authed(
            &bob_tok,
            JoinViaInviteRequest {
                invite_token: alice_invite,
            },
        ))
        .await
        .unwrap();
        svc.leave_current_session(authed(&bob_tok, LeaveCurrentSessionRequest {}))
            .await
            .unwrap();
        svc.leave_current_session(authed(&alice_tok, LeaveCurrentSessionRequest {}))
            .await
            .unwrap();

        // Alice asks Bob to train. Bob sees the pending request.
        let request_id = svc
            .request_join_partner(authed(
                &alice_tok,
                RequestJoinPartnerRequest {
                    partner_user_id: bob_id.clone(),
                },
            ))
            .await
            .unwrap()
            .into_inner()
            .request_id;
        let incoming = svc
            .get_join_requests(authed(&bob_tok, GetJoinRequestsRequest {}))
            .await
            .unwrap()
            .into_inner()
            .requests;
        assert_eq!(incoming.len(), 1);
        assert_eq!(incoming[0].request_id, request_id);
        assert_eq!(incoming[0].from_user.as_ref().unwrap().id, alice_id);
        // Alice (the requester) should not see her own outgoing request as incoming.
        assert!(svc
            .get_join_requests(authed(&alice_tok, GetJoinRequestsRequest {}))
            .await
            .unwrap()
            .into_inner()
            .requests
            .is_empty());

        // Only Bob may answer it.
        assert_eq!(
            svc.respond_join_request(authed(
                &alice_tok,
                RespondJoinRequestRequest {
                    request_id: request_id.clone(),
                    accept: true,
                },
            ))
            .await
            .unwrap_err()
            .code(),
            tonic::Code::PermissionDenied
        );

        // Bob approves → both land in the same session, and the request is consumed.
        let session_id = svc
            .respond_join_request(authed(
                &bob_tok,
                RespondJoinRequestRequest {
                    request_id: request_id.clone(),
                    accept: true,
                },
            ))
            .await
            .unwrap()
            .into_inner()
            .session_id;
        assert!(!session_id.is_empty());
        assert_eq!(
            svc.db.get_user_current_session(&alice_id).await.unwrap(),
            Some(session_id.clone())
        );
        assert_eq!(
            svc.db.get_user_current_session(&bob_id).await.unwrap(),
            Some(session_id)
        );
        assert!(svc
            .get_join_requests(authed(&bob_tok, GetJoinRequestsRequest {}))
            .await
            .unwrap()
            .into_inner()
            .requests
            .is_empty());
    }

    /// Declining a request consumes it without pairing anyone.
    #[tokio::test]
    async fn decline_request_does_not_pair() {
        let svc = setup().await;
        let (alice_id, alice_tok) = user(&svc, "alice").await;
        let (bob_id, bob_tok) = user(&svc, "bob").await;
        let alice_invite = svc.db.get_invite_token(&alice_id).await.unwrap().unwrap();
        svc.join_via_invite(authed(
            &bob_tok,
            JoinViaInviteRequest {
                invite_token: alice_invite,
            },
        ))
        .await
        .unwrap();
        svc.leave_current_session(authed(&bob_tok, LeaveCurrentSessionRequest {}))
            .await
            .unwrap();
        svc.leave_current_session(authed(&alice_tok, LeaveCurrentSessionRequest {}))
            .await
            .unwrap();

        let request_id = svc
            .request_join_partner(authed(
                &alice_tok,
                RequestJoinPartnerRequest {
                    partner_user_id: bob_id.clone(),
                },
            ))
            .await
            .unwrap()
            .into_inner()
            .request_id;
        let resp = svc
            .respond_join_request(authed(
                &bob_tok,
                RespondJoinRequestRequest {
                    request_id,
                    accept: false,
                },
            ))
            .await
            .unwrap()
            .into_inner();
        assert!(resp.session_id.is_empty());
        assert!(svc
            .db
            .get_user_current_session(&alice_id)
            .await
            .unwrap()
            .is_none());
        assert!(svc
            .db
            .get_user_current_session(&bob_id)
            .await
            .unwrap()
            .is_none());
    }

    /// A request past its TTL can no longer be accepted, so it pulls no one
    /// into a session.
    #[tokio::test]
    async fn expired_request_cannot_be_accepted() {
        let svc = setup().await;
        let (alice_id, alice_tok) = user(&svc, "alice").await;
        let (bob_id, bob_tok) = user(&svc, "bob").await;
        let alice_invite = svc.db.get_invite_token(&alice_id).await.unwrap().unwrap();
        svc.join_via_invite(authed(
            &bob_tok,
            JoinViaInviteRequest {
                invite_token: alice_invite,
            },
        ))
        .await
        .unwrap();
        svc.leave_current_session(authed(&bob_tok, LeaveCurrentSessionRequest {}))
            .await
            .unwrap();
        svc.leave_current_session(authed(&alice_tok, LeaveCurrentSessionRequest {}))
            .await
            .unwrap();

        let request_id = svc
            .request_join_partner(authed(
                &alice_tok,
                RequestJoinPartnerRequest {
                    partner_user_id: bob_id.clone(),
                },
            ))
            .await
            .unwrap()
            .into_inner()
            .request_id;
        svc.db
            .age_join_request(&request_id, crate::db::JOIN_REQUEST_TTL_MS + 1)
            .await
            .unwrap();
        assert_eq!(
            svc.respond_join_request(authed(
                &bob_tok,
                RespondJoinRequestRequest {
                    request_id,
                    accept: true,
                },
            ))
            .await
            .unwrap_err()
            .code(),
            tonic::Code::NotFound
        );
        assert!(svc
            .db
            .get_user_current_session(&alice_id)
            .await
            .unwrap()
            .is_none());
    }

    /// Two people joining the same inviter's link at the same time must both land
    /// in the one session — not race into separate sessions that leave the inviter
    /// with only one of them.
    #[tokio::test]
    async fn two_people_joining_one_inviter_land_in_the_same_session() {
        let svc = setup().await;
        let (alice_id, _) = user(&svc, "alice").await;
        let (bob_id, bob_tok) = user(&svc, "bob").await;
        let (carol_id, carol_tok) = user(&svc, "carol").await;
        let invite = svc.db.get_invite_token(&alice_id).await.unwrap().unwrap();

        // Bob and Carol both accept Alice's invite concurrently.
        let (r1, r2) = tokio::join!(
            svc.join_via_invite(authed(
                &bob_tok,
                JoinViaInviteRequest {
                    invite_token: invite.clone()
                },
            )),
            svc.join_via_invite(authed(
                &carol_tok,
                JoinViaInviteRequest {
                    invite_token: invite.clone()
                },
            )),
        );
        r1.unwrap();
        r2.unwrap();

        // Alice sees both of them in her single session.
        let sess = current_session(&svc.db, &alice_id).await.unwrap();
        assert!(has_member(&sess, &bob_id), "alice should see bob");
        assert!(has_member(&sess, &carol_id), "alice should see carol");

        // And all three share one session id.
        let a = svc.db.get_user_current_session(&alice_id).await.unwrap();
        let b = svc.db.get_user_current_session(&bob_id).await.unwrap();
        let c = svc.db.get_user_current_session(&carol_id).await.unwrap();
        assert!(
            a.is_some() && a == b && b == c,
            "all three in one session: {a:?} {b:?} {c:?}"
        );
    }

    /// Asking several people via the request/accept flow gathers them all into the
    /// asker's session — the bug was each accept pulling the asker into a fresh 1:1
    /// and abandoning the previous person.
    #[tokio::test]
    async fn asking_two_partners_gathers_them_into_the_askers_session() {
        let svc = setup().await;
        let (alice_id, alice_tok) = user(&svc, "alice").await;
        let (bob_id, bob_tok) = user(&svc, "bob").await;
        let (carol_id, carol_tok) = user(&svc, "carol").await;
        let alice_invite = svc.db.get_invite_token(&alice_id).await.unwrap().unwrap();

        // Alice trains with each once (clears the stranger gate), then all go solo.
        for tok in [&bob_tok, &carol_tok] {
            svc.join_via_invite(authed(
                tok,
                JoinViaInviteRequest {
                    invite_token: alice_invite.clone(),
                },
            ))
            .await
            .unwrap();
            svc.leave_current_session(authed(tok, LeaveCurrentSessionRequest {}))
                .await
                .unwrap();
        }
        svc.leave_current_session(authed(&alice_tok, LeaveCurrentSessionRequest {}))
            .await
            .unwrap();

        // Alice asks both; both accept.
        for (id, tok) in [(&bob_id, &bob_tok), (&carol_id, &carol_tok)] {
            let req = svc
                .request_join_partner(authed(
                    &alice_tok,
                    RequestJoinPartnerRequest {
                        partner_user_id: id.clone(),
                    },
                ))
                .await
                .unwrap()
                .into_inner()
                .request_id;
            svc.respond_join_request(authed(
                tok,
                RespondJoinRequestRequest {
                    request_id: req,
                    accept: true,
                },
            ))
            .await
            .unwrap();
        }

        // All three share Alice's one session, and Alice sees both.
        let a = svc.db.get_user_current_session(&alice_id).await.unwrap();
        let b = svc.db.get_user_current_session(&bob_id).await.unwrap();
        let c = svc.db.get_user_current_session(&carol_id).await.unwrap();
        assert!(
            a.is_some() && a == b && b == c,
            "all three in one session: {a:?} {b:?} {c:?}"
        );

        let sess = current_session(&svc.db, &alice_id).await.unwrap();
        assert!(has_member(&sess, &bob_id), "alice should see bob");
        assert!(has_member(&sess, &carol_id), "alice should see carol");
    }

    /// Someone's body weight is theirs alone: partners see them without it.
    #[tokio::test]
    async fn partners_do_not_see_body_weight() {
        let svc = setup().await;
        let (alice_id, _) = user(&svc, "alice").await;
        let (bob_id, bob_tok) = user(&svc, "bob").await;
        svc.db
            .update_user_profile(&alice_id, "", "", 82.5, 0)
            .await
            .unwrap();
        let alice_invite = svc.db.get_invite_token(&alice_id).await.unwrap().unwrap();
        svc.join_via_invite(authed(
            &bob_tok,
            JoinViaInviteRequest {
                invite_token: alice_invite,
            },
        ))
        .await
        .unwrap();

        let sess = current_session(&svc.db, &bob_id).await.unwrap();
        let alice = sess
            .members
            .iter()
            .filter_map(|m| m.user.as_ref())
            .find(|u| u.id == alice_id)
            .expect("bob sees alice");
        assert_eq!(alice.body_weight_kg, 0.0);

        let partners = svc
            .get_training_partners(authed(&bob_tok, GetTrainingPartnersRequest {}))
            .await
            .unwrap()
            .into_inner()
            .partners;
        assert_eq!(partners[0].user.as_ref().unwrap().body_weight_kg, 0.0);

        let rosters = svc
            .get_session_rosters(authed(
                &bob_tok,
                GetSessionRostersRequest {
                    session_ids: vec![sess.session_id],
                },
            ))
            .await
            .unwrap()
            .into_inner()
            .rosters;
        assert_eq!(rosters[0].partners[0].body_weight_kg, 0.0);

        let own = svc
            .db
            .get_user(&alice_id)
            .await
            .unwrap()
            .unwrap()
            .body_weight_kg;
        assert_eq!(own, 82.5, "alice's own record keeps it");
    }

    /// Coming back to a session left long ago counts as joining it now:
    /// the rejoiner is in it, not dropped as idle from their first join.
    #[tokio::test]
    async fn rejoining_a_session_left_long_ago_puts_you_back_in_it() {
        let svc = setup().await;
        let (alice_id, _) = user(&svc, "alice").await;
        let (bob_id, bob_tok) = user(&svc, "bob").await;
        let alice_invite = svc.db.get_invite_token(&alice_id).await.unwrap().unwrap();
        let join = || {
            svc.join_via_invite(authed(
                &bob_tok,
                JoinViaInviteRequest {
                    invite_token: alice_invite.clone(),
                },
            ))
        };
        let first = join().await.unwrap().into_inner().session_id;
        let session_id = svc
            .db
            .get_user_session_pointer(&bob_id)
            .await
            .unwrap()
            .unwrap();
        svc.db.end_session(&session_id, &bob_id).await.unwrap();
        svc.db
            .age_session_member(&bob_id, schlift_core::session::SHOWN_FOR_MS + 1)
            .await
            .unwrap();

        // Alice trained on in it: Bob scans her again and is back in it.
        let again = join().await.unwrap().into_inner().session_id;
        assert_eq!(again, first, "the same session");
        let bob_view = current_session(&svc.db, &bob_id).await.unwrap();
        assert_eq!(bob_view.session_id, first, "bob is in it");
        let alice_view = current_session(&svc.db, &alice_id).await.unwrap();
        let bob = alice_view
            .members
            .iter()
            .find(|m| m.user.as_ref().is_some_and(|u| u.id == bob_id))
            .expect("alice sees bob");
        assert_eq!(bob.ended_at_ms, 0, "his old workout is not his status");
        assert!(bob.joined_at_ms > now_ms() - 60_000, "joined now");
    }

    /// Bob left a workout open yesterday and scans Alice's code today. His
    /// phone puts that workout in the session, but it is not under way:
    /// Alice doesn't see it, and throwing it away leaves him in. The one he
    /// starts next is his workout in the session.
    #[tokio::test]
    async fn a_workout_left_open_from_yesterday_is_not_the_session_workout() {
        use schlift_core::events::{Event, Fact, SessionSet, WorkoutDiscarded};
        let svc = setup().await;
        let (alice_id, _) = user(&svc, "alice").await;
        let (bob_id, bob_tok) = user(&svc, "bob").await;
        let yesterday = now_ms() - 3 * schlift_core::session::SHOWN_FOR_MS;
        let (stale, events) = workout_started(yesterday);
        svc.db.push_events(&bob_id, events).await.unwrap();

        let alice_invite = svc.db.get_invite_token(&alice_id).await.unwrap().unwrap();
        let session_id = svc
            .join_via_invite(authed(
                &bob_tok,
                JoinViaInviteRequest {
                    invite_token: alice_invite,
                },
            ))
            .await
            .unwrap()
            .into_inner()
            .session_id;
        let event = |fact| Event {
            seq: 0,
            id: Uuid::new_v4().to_string(),
            at_ms: now_ms(),
            fact,
        };
        svc.db
            .push_events(
                &bob_id,
                vec![event(Fact::SessionSet(SessionSet {
                    workout_id: stale.clone(),
                    session_id: session_id.clone(),
                }))],
            )
            .await
            .unwrap();
        assert_eq!(
            svc.db.session_workouts(&session_id).await.unwrap()[&bob_id],
            "",
            "alice is not shown yesterday's sets"
        );

        svc.db
            .push_events(
                &bob_id,
                vec![event(Fact::WorkoutDiscarded(WorkoutDiscarded {
                    workout_id: stale,
                    ..Default::default()
                }))],
            )
            .await
            .unwrap();
        assert_eq!(
            svc.db
                .session_member_left_at(&session_id, &bob_id)
                .await
                .unwrap(),
            0,
            "throwing it away leaves him in"
        );

        let (fresh, events) = workout_started(now_ms());
        svc.db.push_events(&bob_id, events).await.unwrap();
        assert_eq!(
            svc.db.session_workouts(&session_id).await.unwrap()[&bob_id],
            fresh
        );
        assert_eq!(
            current_session(&svc.db, &bob_id).await.unwrap().session_id,
            session_id
        );
    }

    /// Bob joined Alice and went idle, his leave not yet written. Scanning
    /// her again is a fresh join: he is in, joined now, and stays in.
    #[tokio::test]
    async fn rejoining_a_session_gone_idle_in_joins_afresh() {
        let svc = setup().await;
        let (alice_id, _) = user(&svc, "alice").await;
        let (bob_id, bob_tok) = user(&svc, "bob").await;
        let alice_invite = svc.db.get_invite_token(&alice_id).await.unwrap().unwrap();
        let join = || {
            svc.join_via_invite(authed(
                &bob_tok,
                JoinViaInviteRequest {
                    invite_token: alice_invite.clone(),
                },
            ))
        };
        let first = join().await.unwrap().into_inner().session_id;
        svc.db
            .age_session_member(&bob_id, schlift_core::session::SHOWN_FOR_MS + 1)
            .await
            .unwrap();

        let again = join().await.unwrap().into_inner().session_id;
        assert_eq!(again, first, "alice is still in it");
        assert_eq!(
            svc.db.get_user_current_session(&bob_id).await.unwrap(),
            Some(first),
            "bob is in it, not dropped as idle"
        );
        let alice_view = current_session(&svc.db, &alice_id).await.unwrap();
        let bob = alice_view
            .members
            .iter()
            .find(|m| m.user.as_ref().is_some_and(|u| u.id == bob_id))
            .expect("alice sees bob");
        assert!(bob.joined_at_ms > now_ms() - 60_000, "joined now");
    }

    /// You scan one friend's code after another: each comes into your
    /// workout, so all of you end up in one group, not you hopping from
    /// each one's to the next's.
    #[tokio::test]
    async fn scanning_several_friends_gathers_them_all_into_your_group() {
        let svc = setup().await;
        let (me_id, me_tok) = user(&svc, "me").await;
        let mut friends = Vec::new();
        for name in ["bob", "carol", "dave"] {
            friends.push(user(&svc, name).await.0);
        }
        for friend in &friends {
            let invite = svc.db.get_invite_token(friend).await.unwrap().unwrap();
            svc.join_via_invite(authed(
                &me_tok,
                JoinViaInviteRequest {
                    invite_token: invite,
                },
            ))
            .await
            .unwrap();
        }
        let sess = current_session(&svc.db, &me_id).await.unwrap();
        for friend in &friends {
            assert!(has_member(&sess, friend), "{friend} is in my workout");
        }
        // Everyone but me: all three, in one group with me.
        assert_eq!(sess.members.len(), 3);
    }

    /// And the other way round: several people scanning your code all
    /// land with you.
    #[tokio::test]
    async fn several_friends_scanning_your_code_all_join_you() {
        let svc = setup().await;
        let (me_id, _) = user(&svc, "me").await;
        let invite = svc.db.get_invite_token(&me_id).await.unwrap().unwrap();
        let mut friends = Vec::new();
        for name in ["bob", "carol", "dave"] {
            let (id, tok) = user(&svc, name).await;
            svc.join_via_invite(authed(
                &tok,
                JoinViaInviteRequest {
                    invite_token: invite.clone(),
                },
            ))
            .await
            .unwrap();
            friends.push(id);
        }
        let sess = current_session(&svc.db, &me_id).await.unwrap();
        assert_eq!(sess.members.len(), 3);
        for friend in &friends {
            assert!(has_member(&sess, friend));
        }
    }

    /// Two groups are never joined: scanning someone in another group
    /// while you're in one is refused, and nobody moves.
    #[tokio::test]
    async fn two_groups_are_not_joined() {
        let svc = setup().await;
        let (alice_id, _) = user(&svc, "alice").await;
        let (bob_id, bob_tok) = user(&svc, "bob").await;
        let (carol_id, _) = user(&svc, "carol").await;
        let (dave_id, dave_tok) = user(&svc, "dave").await;
        let join = |token: &str, host: &str| {
            let svc = svc.clone();
            let token = token.to_string();
            let host = host.to_string();
            async move {
                let invite = svc.db.get_invite_token(&host).await.unwrap().unwrap();
                svc.join_via_invite(authed(
                    &token,
                    JoinViaInviteRequest {
                        invite_token: invite,
                    },
                ))
                .await
            }
        };
        // Bob with Alice, Dave with Carol.
        join(&bob_tok, &alice_id).await.unwrap();
        join(&dave_tok, &carol_id).await.unwrap();
        let group = |id: String| {
            let svc = svc.clone();
            async move { svc.db.get_user_current_session(&id).await.unwrap() }
        };
        let ab = group(alice_id.clone()).await;
        let cd = group(carol_id.clone()).await;
        assert_ne!(ab, cd);

        // Dave scans Alice's code.
        let refused = join(&dave_tok, &alice_id).await.unwrap_err();
        assert_eq!(refused.code(), tonic::Code::FailedPrecondition);
        assert_eq!(refused.message(), super::super::multiplayer::TWO_GROUPS);
        assert_eq!(group(alice_id).await, ab);
        assert_eq!(group(bob_id).await, ab);
        assert_eq!(group(carol_id).await, cd);
        assert_eq!(group(dave_id).await, cd, "Dave stays with Carol");
    }

    /// Someone on their own goes to the group whichever way round: the
    /// one in a group scanning a lone friend's code pulls them in.
    #[tokio::test]
    async fn the_one_on_their_own_comes_to_the_group_either_way() {
        let svc = setup().await;
        let (alice_id, _) = user(&svc, "alice").await;
        let (_, bob_tok) = user(&svc, "bob").await;
        let (carol_id, _) = user(&svc, "carol").await;
        let invite = |id: String| {
            let svc = svc.clone();
            async move { svc.db.get_invite_token(&id).await.unwrap().unwrap() }
        };
        // Bob joins Alice; then Bob, in that group, scans lone Carol.
        svc.join_via_invite(authed(
            &bob_tok,
            JoinViaInviteRequest {
                invite_token: invite(alice_id.clone()).await,
            },
        ))
        .await
        .unwrap();
        svc.join_via_invite(authed(
            &bob_tok,
            JoinViaInviteRequest {
                invite_token: invite(carol_id.clone()).await,
            },
        ))
        .await
        .unwrap();
        let sess = current_session(&svc.db, &alice_id).await.unwrap();
        assert!(has_member(&sess, &carol_id), "Carol came to Alice and Bob");
    }

    #[tokio::test]
    async fn a_removed_friend_leaves_both_lists_until_you_train_again() {
        let svc = setup().await;
        let (alice_id, alice_tok) = user(&svc, "alice").await;
        let (bob_id, bob_tok) = user(&svc, "bob").await;
        let alice_invite = svc.db.get_invite_token(&alice_id).await.unwrap().unwrap();
        svc.join_via_invite(authed(
            &bob_tok,
            JoinViaInviteRequest {
                invite_token: alice_invite.clone(),
            },
        ))
        .await
        .unwrap();
        let friends = |token: &str| {
            let svc = svc.clone();
            let token = token.to_string();
            async move {
                svc.get_training_partners(authed(&token, GetTrainingPartnersRequest {}))
                    .await
                    .unwrap()
                    .into_inner()
                    .partners
                    .into_iter()
                    .map(|p| p.user.unwrap().id)
                    .collect::<Vec<_>>()
            }
        };

        let yourself = svc
            .remove_friend(authed(
                &alice_tok,
                RemoveFriendRequest {
                    user_id: alice_id.clone(),
                },
            ))
            .await
            .unwrap_err();
        assert_eq!(yourself.code(), tonic::Code::InvalidArgument);

        // What Bob asked her goes with him.
        svc.db
            .create_join_request("asked", &bob_id, &alice_id)
            .await
            .unwrap()
            .unwrap();
        svc.remove_friend(authed(
            &alice_tok,
            RemoveFriendRequest {
                user_id: bob_id.clone(),
            },
        ))
        .await
        .unwrap();
        assert_eq!(svc.db.get_join_request("asked", 0).await.unwrap(), None);
        assert!(
            friends(&alice_tok).await.is_empty(),
            "gone from Alice's list"
        );
        assert!(friends(&bob_tok).await.is_empty(), "and from Bob's");
        assert!(!svc.db.can_act_for(&alice_id, &bob_id).await.unwrap());
        assert!(!svc.db.can_act_for(&bob_id, &alice_id).await.unwrap());

        // They were training together: Alice, who removed Bob, left, and
        // carries on alone; Bob is where he was.
        assert_eq!(
            svc.db.get_user_session_pointer(&alice_id).await.unwrap(),
            None
        );
        assert!(svc
            .db
            .get_user_session_pointer(&bob_id)
            .await
            .unwrap()
            .is_some());

        // The link Bob had of Alice's lets him back in no more.
        let back = svc
            .join_via_invite(authed(
                &bob_tok,
                JoinViaInviteRequest {
                    invite_token: alice_invite,
                },
            ))
            .await
            .unwrap_err();
        assert_eq!(back.code(), tonic::Code::NotFound);
        assert!(friends(&bob_tok).await.is_empty());

        // Nor is he told when she starts, nor can he ask her to train.
        let alert = svc
            .set_friend_alert(authed(
                &bob_tok,
                SetFriendAlertRequest {
                    user_id: alice_id.clone(),
                    alert: FriendAlert::Started as i32,
                    on: true,
                },
            ))
            .await
            .unwrap_err();
        assert_eq!(alert.code(), tonic::Code::FailedPrecondition);
        let ask = svc
            .request_join_partner(authed(
                &bob_tok,
                RequestJoinPartnerRequest {
                    partner_user_id: alice_id.clone(),
                },
            ))
            .await
            .unwrap_err();
        assert_eq!(ask.code(), tonic::Code::FailedPrecondition);

        // Training together again makes them friends again, both ways.
        svc.leave_current_session(authed(&bob_tok, LeaveCurrentSessionRequest {}))
            .await
            .unwrap();
        svc.join_via_invite(authed(
            &bob_tok,
            JoinViaInviteRequest {
                invite_token: svc.db.get_invite_token(&alice_id).await.unwrap().unwrap(),
            },
        ))
        .await
        .unwrap();
        assert_eq!(friends(&alice_tok).await, std::slice::from_ref(&bob_id));
        assert_eq!(friends(&bob_tok).await, std::slice::from_ref(&alice_id));
        assert!(svc.db.can_act_for(&alice_id, &bob_id).await.unwrap());
        assert!(svc.db.can_act_for(&bob_id, &alice_id).await.unwrap());
    }

    /// Joining a group makes friends of those in it, not of someone who had
    /// left before.
    #[tokio::test]
    async fn someone_who_left_before_is_no_friend_of_who_joins_after() {
        let svc = setup().await;
        let (alice_id, _) = user(&svc, "alice").await;
        let (bob_id, bob_tok) = user(&svc, "bob").await;
        let (carol_id, carol_tok) = user(&svc, "carol").await;
        let invite = svc.db.get_invite_token(&alice_id).await.unwrap().unwrap();
        let join = |token: &str| {
            authed(
                token,
                JoinViaInviteRequest {
                    invite_token: invite.clone(),
                },
            )
        };
        svc.join_via_invite(join(&bob_tok)).await.unwrap();
        svc.leave_current_session(authed(&bob_tok, LeaveCurrentSessionRequest {}))
            .await
            .unwrap();
        svc.join_via_invite(join(&carol_tok)).await.unwrap();
        assert!(svc.db.are_friends(&alice_id, &bob_id).await.unwrap());
        assert!(svc.db.are_friends(&alice_id, &carol_id).await.unwrap());
        assert!(!svc.db.are_friends(&bob_id, &carol_id).await.unwrap());
    }

    #[tokio::test]
    async fn a_friend_suggests_a_workout_with_no_switch() {
        let svc = setup().await;
        let (alice_id, alice_tok) = user(&svc, "alice").await;
        let (bob_id, bob_tok) = user(&svc, "bob").await;
        let (_, carol_tok) = user(&svc, "carol").await;
        let alice_invite = svc.db.get_invite_token(&alice_id).await.unwrap().unwrap();
        svc.join_via_invite(authed(
            &bob_tok,
            JoinViaInviteRequest {
                invite_token: alice_invite,
            },
        ))
        .await
        .unwrap();

        // Alice has workouts of her own to suggest.
        let mut account = svc.db.read_account(&alice_id, Clone::clone).await.unwrap();
        let mut call = schlift_core::api::Call::new(
            &mut account,
            crate::time::now_ms(),
            Uuid::new_v4().to_string(),
        );
        call.complete_onboarding(CompleteOnboardingRequest {
            unit: 2,
            ..Default::default()
        })
        .unwrap();
        let events = std::mem::take(&mut call.events);
        svc.db.push_events(&alice_id, events).await.unwrap();
        let workout = account.program.workouts[0].clone();
        let suggest = |token: &str| {
            authed(
                token,
                SuggestWorkoutRequest {
                    user_id: bob_id.clone(),
                    template_id: workout.id.clone(),
                    note: "Try mine".into(),
                },
            )
        };

        // Someone Bob never trained with may not.
        let stranger = svc
            .suggest_workout(authed(
                &carol_tok,
                SuggestWorkoutRequest {
                    user_id: bob_id.clone(),
                    template_id: workout.id.clone(),
                    note: String::new(),
                },
            ))
            .await
            .unwrap_err();
        assert_eq!(stranger.code(), tonic::Code::PermissionDenied);

        // Friends, Alice may: nothing to switch on.
        svc.suggest_workout(suggest(&alice_tok)).await.unwrap();
        let bob = svc.db.read_account(&bob_id, Clone::clone).await.unwrap();
        assert_eq!(bob.changes.len(), 1);
        let s = &bob.changes[0].proposed;
        assert_eq!(
            (
                s.from.as_str(),
                s.from_name.as_str(),
                s.title.as_str(),
                s.via.as_str(),
                s.note.as_str()
            ),
            (
                format!("person:{alice_id}").as_str(),
                "alice",
                workout.name.as_str(),
                "",
                "Try mine"
            )
        );
        assert!(
            bob.program.workouts.iter().all(|w| w.name != workout.name),
            "nothing changes until Bob answers"
        );
        // The same one again changes nothing: it is there already, and
        // Alice's list says so.
        svc.suggest_workout(suggest(&alice_tok)).await.unwrap();
        let again = svc.db.read_account(&bob_id, Clone::clone).await.unwrap();
        assert_eq!(again.changes.len(), 1);
        assert_eq!(again.changes[0].id, bob.changes[0].id);
        let partners = svc
            .get_training_partners(authed(&alice_tok, GetTrainingPartnersRequest {}))
            .await
            .unwrap()
            .into_inner()
            .partners;
        assert_eq!(
            partners[0].shared_template_ids,
            std::slice::from_ref(&workout.id)
        );
        // Another, before he answers: both wait, as one change to answer.
        let other = account.program.workouts[1].clone();
        svc.suggest_workout(authed(
            &alice_tok,
            SuggestWorkoutRequest {
                user_id: bob_id.clone(),
                template_id: other.id.clone(),
                note: String::new(),
            },
        ))
        .await
        .unwrap();
        let mut bob = svc.db.read_account(&bob_id, Clone::clone).await.unwrap();
        let waiting: Vec<_> = bob
            .changes
            .iter()
            .filter(|c| c.answer.is_none())
            .cloned()
            .collect();
        assert_eq!(waiting.len(), 1);
        assert_eq!(
            waiting[0].proposed.title,
            format!("{}, {}", workout.name, other.name)
        );
        let before = bob.program.workouts.len();
        let mut call = schlift_core::api::Call::new(&mut bob, crate::time::now_ms(), "bob-accepts");
        let answered = call
            .answer_change(AnswerChangeRequest {
                change_id: waiting[0].id.clone(),
                accept: true,
                ..Default::default()
            })
            .unwrap();
        assert_eq!(answered.problem, "");
        assert_eq!(bob.program.workouts.len(), before + 2);

        let partners = |token: &str| {
            let svc = svc.clone();
            let token = token.to_string();
            async move {
                svc.get_training_partners(authed(&token, GetTrainingPartnersRequest {}))
                    .await
                    .unwrap()
                    .into_inner()
                    .partners
            }
        };
        // One more waits when Bob removes Alice: it is withdrawn, and she
        // may send no more.
        svc.suggest_workout(suggest(&alice_tok)).await.unwrap();
        let waiting = |bob: &schlift_core::account::Account| {
            bob.changes.iter().filter(|c| c.answer.is_none()).count()
        };
        let bob = svc.db.read_account(&bob_id, Clone::clone).await.unwrap();
        assert_eq!(waiting(&bob), 1);
        svc.remove_friend(authed(
            &bob_tok,
            RemoveFriendRequest {
                user_id: alice_id.clone(),
            },
        ))
        .await
        .unwrap();
        let bob = svc.db.read_account(&bob_id, Clone::clone).await.unwrap();
        assert_eq!(waiting(&bob), 0, "what she sent is withdrawn");
        assert!(!svc.db.can_act_for(&alice_id, &bob_id).await.unwrap());
        assert!(
            partners(&alice_tok).await.is_empty(),
            "Bob is off Alice's list too"
        );
        assert_eq!(
            svc.suggest_workout(suggest(&alice_tok))
                .await
                .unwrap_err()
                .code(),
            tonic::Code::PermissionDenied
        );
    }
}
