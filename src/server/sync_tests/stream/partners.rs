//! What session partners hear of each other.

use super::*;

/// Alice and Bob train together: Alice's sets reach Bob as events as she
/// does them, and his own core folds them; her ending the workout leaves
/// her finished workout on show and takes her out of the session. The
/// server holds none of it.
#[tokio::test]
async fn a_partners_progress_arrives_as_it_happens() {
    let db = db().await;
    let channel = serve(db.clone()).await;
    let (alice, alice_token) = db
        .get_or_create_user_with_auth_session("alice")
        .await
        .unwrap();
    let (_, bob_token) = db
        .get_or_create_user_with_auth_session("bob")
        .await
        .unwrap();
    let invite = db.get_invite_token(&alice.id).await.unwrap().unwrap();
    MultiplayerServiceClient::new(channel.clone())
        .join_via_invite(authed(
            &bob_token,
            JoinViaInviteRequest {
                invite_token: invite,
            },
        ))
        .await
        .unwrap();

    let mut alice_link = Link::open(channel.clone(), &alice_token).await;
    let mut bob_link = Link::open(channel.clone(), &bob_token).await;
    assert_eq!(alice_link.head().await, 0, "nothing synced yet");
    // On connect: the session, Alice in it, not training.
    bob_link.session(|s| s.members.len() == 1).await;
    let mut alices = Vec::new();
    let idle = bob_link.partner(&alice.id, &mut alices, |_| true).await;
    assert!(idle.active_workout.is_none());

    let mut phone = Phone::new();
    let (started, events) = phone.start_squats(now_ms());
    alice_link.push(events).await;
    assert_eq!(
        alice_link.events_through(SAID as i64 + 1).await.len(),
        SAID + 1,
        "her own, placed"
    );
    let seen = bob_link
        .partner(&alice.id, &mut alices, |p| p.active_workout.is_some())
        .await;
    assert_eq!(
        seen.active_workout_id, started.id,
        "Bob sees Alice's workout"
    );

    let set = started.proposed_sets[0].clone();
    let (_, events) = phone.write(now_ms(), |call| {
        call.append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![WorkoutMutation {
                mutation: Some(workout_mutation::Mutation::CompleteSet(
                    CompleteSetRequest {
                        workout_id: started.id.clone(),
                        proposed_set_id: set.id.clone(),
                        actual_reps: 8,
                        actual_weight: 0.0,
                        completed_at_ms: now_ms(),
                    },
                )),
            }],
        })
        .unwrap()
    });
    alice_link.push(events).await;
    let seen = bob_link
        .partner(&alice.id, &mut alices, |p| p.completed_sets.len() == 1)
        .await;
    assert_eq!(
        seen,
        schlift_core::session::partner_status(&alices, 0, 0, now_ms()).unwrap()
    );

    let (_, events) = phone.write(now_ms(), |call| {
        call.end_workout(EndWorkoutRequest {
            workout_id: started.id.clone(),
            ended_at_ms: 0,
            rating: None,
        })
        .unwrap()
    });
    alice_link.push(events).await;
    alice_link.events_through(3).await;
    // Alice is out of the session.
    alice_link.session(|s| s.session_id.is_empty()).await;
    assert!(db
        .get_user_current_session(&alice.id)
        .await
        .unwrap()
        .is_none());
    // Bob still has her finished workout, and her, ended.
    bob_link
        .partner(&alice.id, &mut alices, |p| {
            p.active_workout
                .as_ref()
                .is_some_and(|w| w.ended_at_ms != 0)
        })
        .await;
    let roster = bob_link
        .session(|s| s.members.first().is_some_and(|m| m.ended_at_ms > 0))
        .await;
    assert_eq!(roster.members.len(), 1);
}

/// Bob opens the app once Alice is mid-workout: he gets her workout so
/// far, then each event as she records it — only what happens in it,
/// never her heart rate or anything else of her account.
#[tokio::test]
async fn a_late_partner_gets_the_workout_so_far_and_only_the_workout() {
    let db = db().await;
    let channel = serve(db.clone()).await;
    let (alice, _) = db
        .get_or_create_user_with_auth_session("alice")
        .await
        .unwrap();
    let (_, bob_token) = db
        .get_or_create_user_with_auth_session("bob")
        .await
        .unwrap();
    let invite = db.get_invite_token(&alice.id).await.unwrap().unwrap();
    MultiplayerServiceClient::new(channel.clone())
        .join_via_invite(authed(
            &bob_token,
            JoinViaInviteRequest {
                invite_token: invite,
            },
        ))
        .await
        .unwrap();

    let mut phone = Phone::new();
    let (started, mut events) = phone.start_squats(now_ms());
    let set = started.proposed_sets[0].clone();
    let (_, done) = phone.write(now_ms(), |call| {
        call.append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![WorkoutMutation {
                mutation: Some(workout_mutation::Mutation::CompleteSet(
                    CompleteSetRequest {
                        workout_id: started.id.clone(),
                        proposed_set_id: set.id.clone(),
                        actual_reps: 8,
                        actual_weight: 0.0,
                        completed_at_ms: now_ms(),
                    },
                )),
            }],
        })
        .unwrap()
    });
    events.extend(done);
    db.push_events(&alice.id, events).await.unwrap();

    let mut bob_link = Link::open(channel.clone(), &bob_token).await;
    let mut alices = Vec::new();
    let seen = bob_link
        .partner(&alice.id, &mut alices, |p| p.completed_sets.len() == 1)
        .await;
    assert_eq!(seen.active_workout_id, started.id);

    // Her heart rate is hers: it never reaches Bob.
    let (_, beats) = phone.write(now_ms(), |call| {
        call.record_heart_rate(
            &started.id,
            &[WorkoutHeartRatePoint {
                sampled_at_ms: now_ms(),
                bpm: 120.0,
            }],
        )
        .unwrap()
    });
    let (_, ended) = phone.write(now_ms(), |call| {
        call.end_workout(EndWorkoutRequest {
            workout_id: started.id.clone(),
            ended_at_ms: 0,
            rating: None,
        })
        .unwrap()
    });
    db.push_events(&alice.id, [beats, ended].concat())
        .await
        .unwrap();
    bob_link
        .partner(&alice.id, &mut alices, |p| {
            p.active_workout
                .as_ref()
                .is_some_and(|w| w.ended_at_ms != 0)
        })
        .await;
    assert!(
        alices
            .iter()
            .all(|e| schlift_core::session::shared_with_partners(&e.fact)),
        "only her workout reached Bob"
    );
    assert_eq!(alices.len(), 3, "the start, the set, the end");
}

/// Throwing the workout under way away takes its owner out of the
/// session at once, with nothing left on show.
#[tokio::test]
async fn discarding_the_workout_leaves_the_session() {
    let db = db().await;
    let (alice, _) = db
        .get_or_create_user_with_auth_session("alice")
        .await
        .unwrap();
    let (bob, _) = db
        .get_or_create_user_with_auth_session("bob")
        .await
        .unwrap();
    db.join_session("s", &alice.id).await.unwrap();
    db.join_session("s", &bob.id).await.unwrap();
    let channel = serve(db.clone()).await;
    let token = db.create_auth_session(&alice.id).await.unwrap();
    let mut link = Link::open(channel, &token).await;
    let mut phone = Phone::new();
    let (started, events) = phone.start_squats(now_ms());
    link.push(events).await;
    link.events_through(1).await;
    let (_, gone) = phone.write(now_ms(), |call| {
        call.discard_workout(DiscardWorkoutRequest {
            workout_id: started.id.clone(),
        })
        .unwrap()
    });
    link.push(gone).await;
    link.events_through(2).await;
    link.session(|s| s.session_id.is_empty()).await;
    let roster = db.session_roster("s").await.unwrap();
    assert!(
        roster.iter().all(|(user, _, _)| *user != alice.id),
        "she is off show: {roster:?}"
    );
}

/// Once Alice has ended the workout she trained with Bob, her next one
/// is hers alone: her phone hears she's in no session (so the new one
/// is never put in the old), and Bob gets nothing of it, though what
/// comes late of the one they trained together still reaches him.
#[tokio::test]
async fn an_ended_members_next_workout_is_their_own() {
    let db = db().await;
    let (alice, alice_token) = db
        .get_or_create_user_with_auth_session("alice")
        .await
        .unwrap();
    let (bob, bob_token) = db
        .get_or_create_user_with_auth_session("bob")
        .await
        .unwrap();
    db.join_session("s", &alice.id).await.unwrap();
    db.join_session("s", &bob.id).await.unwrap();
    let channel = serve(db.clone()).await;
    let mut alice_link = Link::open(channel.clone(), &alice_token).await;
    let mut bob_link = Link::open(channel, &bob_token).await;
    let mut phone = Phone::new();
    let (first, events) = phone.start_squats(now_ms());
    alice_link.push(events).await;
    alice_link.events_through(1).await;
    let mut alices = Vec::new();
    bob_link
        .partner(&alice.id, &mut alices, |p| p.active_workout_id == first.id)
        .await;
    let (_, ended) = phone.write(now_ms(), |call| {
        call.end_workout(EndWorkoutRequest {
            workout_id: first.id.clone(),
            ended_at_ms: 0,
            rating: None,
        })
        .unwrap()
    });
    alice_link.push(ended).await;
    alice_link.session(|s| s.session_id.is_empty()).await;

    // She trains again, on her own.
    let (_, events) = phone.start_squats(now_ms());
    alice_link.push(events).await;
    alice_link.events_through(3).await;
    // And corrects the first one's end: Alice's events reach Bob in
    // order, so anything of the second would have come before it.
    let (_, moved) = phone.write(now_ms(), |call| {
        call.move_workout_end(&first.id, now_ms()).unwrap()
    });
    alice_link.push(moved).await;
    loop {
        let events = bob_link
            .next(|kind| match kind {
                sync_response::Kind::PartnerEvents(p) if p.user_id == alice.id => {
                    Some(unpack(&p.packed).unwrap())
                }
                _ => None,
            })
            .await;
        assert!(
            events
                .iter()
                .all(|e| e.workout_id() == Some(first.id.as_str())),
            "only the workout they trained together: {events:?}"
        );
        if events
            .iter()
            .any(|e| matches!(e.fact, Fact::WorkoutEndMoved(_)))
        {
            break;
        }
    }
    assert!(db
        .get_user_session_pointer(&alice.id)
        .await
        .unwrap()
        .is_none());
    let workouts = db.session_workouts("s").await.unwrap();
    assert_eq!(workouts[&alice.id], first.id, "the old session keeps hers");
}

/// Bob connects only after Alice has ended her workout with him and
/// started another: he gets the finished one, whole, and not the new.
#[tokio::test]
async fn a_partner_who_connects_late_gets_the_finished_workout() {
    let db = db().await;
    let (alice, _) = db
        .get_or_create_user_with_auth_session("alice")
        .await
        .unwrap();
    let (bob, bob_token) = db
        .get_or_create_user_with_auth_session("bob")
        .await
        .unwrap();
    db.join_session("s", &alice.id).await.unwrap();
    db.join_session("s", &bob.id).await.unwrap();
    let mut phone = Phone::new();
    let (first, mut events) = phone.start_squats(now_ms());
    let (_, ended) = phone.write(now_ms(), |call| {
        call.end_workout(EndWorkoutRequest {
            workout_id: first.id.clone(),
            ended_at_ms: 0,
            rating: None,
        })
        .unwrap()
    });
    events.extend(ended);
    db.push_events(&alice.id, events).await.unwrap();
    let (_, next) = phone.start_squats(now_ms());
    db.push_events(&alice.id, next).await.unwrap();

    let channel = serve(db.clone()).await;
    let mut bob_link = Link::open(channel, &bob_token).await;
    let roster = bob_link.session(|s| !s.members.is_empty()).await;
    assert!(roster.members[0].ended_at_ms > 0, "alice, ended");
    let whole = bob_link
        .next(|kind| match kind {
            sync_response::Kind::PartnerEvents(p) if p.user_id == alice.id => Some(p),
            _ => None,
        })
        .await;
    assert!(whole.whole);
    let events = unpack(&whole.packed).unwrap();
    assert_eq!(events.len(), 2, "the start and the end: {events:?}");
    assert!(events
        .iter()
        .all(|e| e.workout_id() == Some(first.id.as_str())));
    let seen = schlift_core::session::partner_status(
        &events,
        roster.members[0].joined_at_ms,
        roster.members[0].ended_at_ms,
        now_ms(),
    )
    .unwrap();
    assert_eq!(seen.active_workout_id, first.id);
    assert_ne!(seen.active_workout.unwrap().ended_at_ms, 0);
}

/// Alice and Bob are mid-workout together when the server restarts,
/// each workout written in pieces before it (a write mid-workout, an
/// assistant's or memory running short, writes what is held at once)
/// and its last set held only by the phone. On the new server each
/// gets the other's workout whole, from its start, read back from the
/// files, then the set the phone sends again.
#[tokio::test]
async fn partners_mid_workout_get_each_other_from_the_start_after_a_restart() {
    let dir = std::env::temp_dir().join(format!("lift-sync-test-{}", Uuid::new_v4()));
    // Workouts held until they end, as in production.
    let holding = crate::db::ledger::Timing {
        batch_every: Duration::from_millis(10),
        abandoned: Duration::from_secs(3600),
        quiet: Duration::from_millis(30),
        memory_budget: 1 << 30,
    };
    let db = ServerDb::new_with_timing(&dir, holding).await.unwrap();
    let (alice, alice_token) = db
        .get_or_create_user_with_auth_session("alice")
        .await
        .unwrap();
    let (bob, bob_token) = db
        .get_or_create_user_with_auth_session("bob")
        .await
        .unwrap();
    db.join_session("s", &alice.id).await.unwrap();
    db.join_session("s", &bob.id).await.unwrap();
    // Each: started and a set, written; a set, written; a set, held.
    let mut workouts = Vec::new();
    for user in [&alice.id, &bob.id] {
        let mut phone = Phone::new();
        let (started, mut written) = phone.start_squats(now_ms());
        let mut sets = Vec::new();
        for set in started.proposed_sets.iter().take(3) {
            let (_, done) = phone.write(now_ms(), |call| {
                call.append_workout_mutations(AppendWorkoutMutationsRequest {
                    mutations: vec![WorkoutMutation {
                        mutation: Some(workout_mutation::Mutation::CompleteSet(
                            CompleteSetRequest {
                                workout_id: started.id.clone(),
                                proposed_set_id: set.id.clone(),
                                actual_reps: 8,
                                actual_weight: 0.0,
                                completed_at_ms: now_ms(),
                            },
                        )),
                    }],
                })
                .unwrap()
            });
            sets.push(done);
        }
        assert_eq!(sets.len(), 3);
        written.extend(sets.remove(0));
        db.buffer_events(user, written.clone(), true).await.unwrap();
        db.flush().await.unwrap();
        let second = sets.remove(0);
        db.buffer_events(user, second.clone(), true).await.unwrap();
        db.flush().await.unwrap();
        written.extend(second);
        workouts.push((started.id, written, sets.remove(0)));
    }
    // The last sets reach the server, not the files, before it stops.
    for ((_, _, held), user) in workouts.iter().zip([&alice.id, &bob.id]) {
        db.buffer_events(user, held.clone(), true).await.unwrap();
    }
    db.stop_writing();
    drop(db);

    let db = ServerDb::new_with_timing(&dir, holding).await.unwrap();
    let channel = serve(db.clone()).await;
    let ids = |events: &[Event]| events.iter().map(|e| e.id.clone()).collect::<Vec<_>>();
    let shared = |events: &[Event]| -> Vec<String> {
        ids(&events
            .iter()
            .filter(|e| schlift_core::session::shared_with_partners(&e.fact))
            .cloned()
            .collect::<Vec<_>>())
    };
    let users = [
        (&alice.id, &alice_token, &bob.id),
        (&bob.id, &bob_token, &alice.id),
    ];
    let mut links = Vec::new();
    for (n, (user, token, partner)) in users.iter().enumerate() {
        let (workout, written, _) = &workouts[1 - n];
        let mut link = Link::open(channel.clone(), token).await;
        let whole = link
            .next(|kind| match kind {
                sync_response::Kind::PartnerEvents(p) if &p.user_id == *partner && p.whole => {
                    Some(unpack(&p.packed).unwrap())
                }
                _ => None,
            })
            .await;
        assert!(
            matches!(whole[0].fact, Fact::WorkoutStarted(_)),
            "{user} gets {partner}'s workout from its start"
        );
        assert_eq!(ids(&whole), shared(written), "each event once, in order");
        assert_eq!(
            ids(&db.workout_events(partner, workout).await.unwrap()),
            shared(written)
        );
        links.push(link);
    }
    // Each phone sends its held set again: the other sees it, on top of
    // the rest.
    for (n, (user, _, _)) in users.iter().enumerate() {
        let (_, written, held) = &workouts[n];
        links[n].push(held.clone()).await;
        let mut seen = written.clone();
        let status = links[1 - n]
            .partner(user, &mut seen, |p| p.completed_sets.len() == 3)
            .await;
        assert_eq!(status.active_workout_id, workouts[n].0);
        assert!(seen.iter().any(|e| e.id == held[0].id));
    }
    drop((links, channel, db));
    let _ = std::fs::remove_dir_all(&dir);
}

/// Deleting an account takes it out of its partners' session at once,
/// and the requests to join it made go from their screens.
#[tokio::test]
async fn a_deleted_partner_leaves_the_others_session() {
    let db = db().await;
    let channel = serve(db.clone()).await;
    let (hal, _) = db
        .get_or_create_user_with_auth_session("hal")
        .await
        .unwrap();
    let (ida, ida_token) = db
        .get_or_create_user_with_auth_session("ida")
        .await
        .unwrap();
    db.join_session("s", &hal.id).await.unwrap();
    db.join_session("s", &ida.id).await.unwrap();
    db.create_join_request("r1", &hal.id, &ida.id)
        .await
        .unwrap()
        .unwrap();

    let mut link = Link::open(channel, &ida_token).await;
    link.session(|s| s.members.len() == 1).await;
    link.next(|kind| match kind {
        sync_response::Kind::JoinRequests(r) if r.requests.len() == 1 => Some(()),
        _ => None,
    })
    .await;

    db.delete_user_account_and_data(&hal.id).await.unwrap();
    // Her own changes come first, then her session's.
    let requests = link
        .next(|kind| match kind {
            sync_response::Kind::JoinRequests(r) => Some(r),
            _ => None,
        })
        .await;
    assert!(requests.requests.is_empty(), "hal's request is gone");
    let session = link.session(|_| true).await;
    assert_eq!(session.session_id, "s", "ida is still in it");
    assert!(session.members.is_empty(), "hal is gone: {session:?}");
}

/// A new profile reaches the partners at once, still without the body
/// weight, which is the owner's alone.
#[tokio::test]
async fn a_new_profile_reaches_partners_without_the_body_weight() {
    let db = db().await;
    let channel = serve(db.clone()).await;
    let (jo, jo_token) = db.get_or_create_user_with_auth_session("jo").await.unwrap();
    let (_, kim_token) = db
        .get_or_create_user_with_auth_session("kim")
        .await
        .unwrap();
    let invite = db.get_invite_token(&jo.id).await.unwrap().unwrap();
    MultiplayerServiceClient::new(channel.clone())
        .join_via_invite(authed(
            &kim_token,
            JoinViaInviteRequest {
                invite_token: invite,
            },
        ))
        .await
        .unwrap();
    let mut link = Link::open(channel, &kim_token).await;
    link.session(|s| s.members.len() == 1).await;

    ServerUserService { db: db.clone() }
        .update_my_profile(authed(
            &jo_token,
            UpdateMyProfileRequest {
                profile_emoji: "X".to_string(),
                profile_color_hex: String::new(),
                body_weight_kg: 82.5,
                body_weight_measured_at_ms: 0,
            },
        ))
        .await
        .unwrap();

    let session = link
        .session(|s| {
            s.members
                .first()
                .and_then(|m| m.user.as_ref())
                .is_some_and(|u| u.profile_emoji == "X")
        })
        .await;
    let seen = session.members[0].user.as_ref().unwrap();
    assert_eq!(seen.id, jo.id);
    assert_eq!(seen.body_weight_kg, 0.0, "the weight stays jo's");
}
