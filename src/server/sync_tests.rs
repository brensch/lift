//! Sync end to end: events pushed, placed and folded on the server, and the
//! Sync stream carrying them to every device and one partner's progress to
//! the other — over a real server on a local port.

use super::*;
use schlift::workout::v1::multiplayer_service_client::MultiplayerServiceClient;
use schlift::workout::v1::multiplayer_service_server::MultiplayerServiceServer;
use schlift::workout::v1::sync_service_client::SyncServiceClient;
use schlift::workout::v1::sync_service_server::SyncServiceServer;
use schlift_core::account::Account;
use schlift_core::api::Call;
use schlift_core::events::{Event, Fact};
use schlift_core::sync::{pack, unpack};
use std::time::Duration;
use tokio::sync::mpsc;
use tokio_stream::wrappers::ReceiverStream;
use tonic::transport::Channel;

/// A fresh database holding the account `u1`.
async fn db() -> ServerDb {
    let dir = std::env::temp_dir().join(format!("lift-sync-test-{}", Uuid::new_v4()));
    let db = ServerDb::new_in_dir(&dir).await.unwrap();
    db.create_user_with_id("u1", "u1").await.unwrap();
    db
}

/// A phone: an account and the events it has recorded.
struct Phone {
    account: Account,
    log: Vec<Event>,
}

impl Phone {
    fn new() -> Self {
        Self {
            account: Account::default(),
            log: Vec::new(),
        }
    }

    /// Make some writes at `now`; returns what they recorded.
    fn write<R>(&mut self, now: i64, f: impl FnOnce(&mut Call) -> R) -> (R, Vec<Event>) {
        let mut call = Call::new(&mut self.account, now, Uuid::new_v4().to_string());
        let out = f(&mut call);
        let events = std::mem::take(&mut call.events);
        self.log.extend(events.iter().cloned());
        (out, events)
    }

    fn start_squats(&mut self, now: i64) -> (StartWorkoutResponse, Vec<Event>) {
        self.write(now, |call| {
            call.start_workout(StartWorkoutRequest {
                exercises: vec!["pull_up".to_string()],
                ..Default::default()
            })
            .unwrap()
        })
    }
}

mod store {
    use super::*;

    /// What the server holds for `u1`, in order.
    async fn held(db: &ServerDb) -> Vec<Event> {
        db.events_after("u1", 0, i64::MAX).await.unwrap()
    }

    #[tokio::test]
    async fn pushed_events_fold_into_the_same_account() {
        let db = db().await;
        let mut phone = Phone::new();
        let (started, events) = phone.start_squats(1_000);
        let pushed = db.push_events("u1", events).await.unwrap();
        assert_eq!(pushed.iter().map(|e| e.seq).collect::<Vec<_>>(), [1]);

        let server = db.read_account("u1", Clone::clone).await.unwrap();
        let without_heart_rate = Account {
            without_heart_rate: true,
            ..phone.account.clone()
        };
        assert_eq!(
            server, without_heart_rate,
            "the server folds what the phone did"
        );
        assert_eq!(server.active_workout_id, started.id);
    }

    #[tokio::test]
    async fn a_resent_batch_is_placed_once() {
        let db = db().await;
        let mut phone = Phone::new();
        let (_, first) = phone.start_squats(1_000);
        let (_, second) = phone.write(1_100, |call| {
            call.update_setting(UpdateSettingRequest {
                setting: Some(UserSetting {
                    setting: Some(user_setting::Setting::WeightUnit(WeightUnitConfig {
                        unit: WeightUnit::Kg as i32,
                    })),
                }),
            })
            .unwrap()
        });
        assert_eq!(db.push_events("u1", first.clone()).await.unwrap().len(), 1);
        // The whole outbox again, twice: what's held is skipped.
        let all: Vec<Event> = first.into_iter().chain(second).collect();
        let pushed = db.push_events("u1", all.clone()).await.unwrap();
        assert_eq!(pushed.iter().map(|e| e.seq).collect::<Vec<_>>(), [2]);
        let again = db.push_events("u1", all).await.unwrap();
        assert!(again.is_empty());
        let ids: Vec<&str> = phone.log.iter().map(|e| e.id.as_str()).collect();
        let server = held(&db).await;
        assert_eq!(
            server.iter().map(|e| e.id.as_str()).collect::<Vec<_>>(),
            ids
        );
        assert_eq!(server.iter().map(|e| e.seq).collect::<Vec<_>>(), [1, 2]);
    }

    #[tokio::test]
    async fn two_devices_events_are_placed_in_the_order_they_arrive() {
        let db = db().await;
        let mut phone = Phone::new();
        let mut tablet = Phone::new();
        let (_, started) = phone.start_squats(1_000);
        let (_, setting) = tablet.write(1_050, |call| {
            call.update_setting(UpdateSettingRequest {
                setting: Some(UserSetting {
                    setting: Some(user_setting::Setting::WeightUnit(WeightUnitConfig {
                        unit: WeightUnit::Kg as i32,
                    })),
                }),
            })
            .unwrap()
        });
        db.push_events("u1", setting.clone()).await.unwrap();
        db.push_events("u1", started.clone()).await.unwrap();
        let server = held(&db).await;
        assert_eq!(
            server
                .iter()
                .map(|e| (e.seq, e.id.as_str()))
                .collect::<Vec<_>>(),
            [(1, setting[0].id.as_str()), (2, started[0].id.as_str())]
        );
        assert_eq!(
            db.read_account("u1", Clone::clone).await.unwrap(),
            Account::fold_without_heart_rate(&server),
            "the server's account is the fold of its order"
        );
    }

    #[tokio::test]
    async fn a_push_after_the_account_is_deleted_stores_nothing() {
        let db = db().await;
        let mut phone = Phone::new();
        let (_, first) = phone.start_squats(1_000);
        db.push_events("u1", first).await.unwrap();
        db.delete_user_account_and_data("u1").await.unwrap();
        let (_, events) = Phone::new().start_squats(1_000);
        assert!(db.push_events("u1", events).await.is_err());
        assert!(held(&db).await.is_empty());
    }

    /// The largest push a phone may send, and the same again (an outbox
    /// resent whole), each placed in seconds, not minutes: the write connection is
    /// everyone's, so a push that holds it long stalls every other push.
    #[tokio::test]
    async fn the_largest_push_is_placed_quickly_and_once() {
        let db = db().await;
        let events: Vec<Event> = (0..schlift_core::sync::MAX_EVENTS_PER_PUSH)
            .map(|n| Event {
                seq: 0,
                id: format!("{:036}", n),
                at_ms: 1_000,
                fact: schlift_core::events::Fact::WorkoutDiscarded(
                    schlift_core::events::WorkoutDiscarded {
                        workout_id: "w".into(),
                        ..Default::default()
                    },
                ),
            })
            .collect();
        for expected in [events.len(), 0] {
            let started = std::time::Instant::now();
            let pushed = db.push_events("u1", events.clone()).await.unwrap();
            assert_eq!(pushed.len(), expected);
            let took = started.elapsed();
            assert!(took < Duration::from_secs(30), "a push took {took:?}");
        }
        assert_eq!(db.head("u1").await.unwrap(), events.len() as i64);
    }

    #[tokio::test]
    async fn events_read_back_as_they_were_pushed() {
        let db = db().await;
        let mut phone = Phone::new();
        let (_, events) = phone.start_squats(1_000);
        db.push_events("u1", events).await.unwrap();
        let server = held(&db).await;
        assert_eq!(unpack(&pack(&server)).unwrap(), server);
        assert_eq!(Account::fold(&server), phone.account);
    }
}

mod stream {
    use super::*;

    /// A real server on a free local port with sync and multiplayer.
    async fn serve(db: ServerDb) -> Channel {
        let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
        let addr = listener.local_addr().unwrap();
        tokio::spawn(
            tonic::transport::Server::builder()
                .add_service(SyncServiceServer::new(ServerSyncService { db: db.clone() }))
                .add_service(MultiplayerServiceServer::new(ServerMultiplayerService {
                    db,
                }))
                .serve_with_incoming(tokio_stream::wrappers::TcpListenerStream::new(listener)),
        );
        Channel::from_shared(format!("http://{addr}"))
            .unwrap()
            .connect()
            .await
            .unwrap()
    }

    fn authed<T>(token: &str, msg: T) -> Request<T> {
        let mut req = Request::new(msg);
        req.metadata_mut()
            .insert("x-session-token", token.parse().unwrap());
        req
    }

    /// An open Sync stream: send up, read down.
    struct Link {
        up: mpsc::Sender<SyncRequest>,
        down: tonic::Streaming<SyncResponse>,
        /// What came down that a wait passed over, in order: the next wait
        /// looks there first. Changes may come in any order (a session
        /// moves when a push arrives, its events are acked when stored),
        /// as a phone takes them.
        skipped: std::collections::VecDeque<sync_response::Kind>,
    }

    impl Link {
        /// A device holding the account up to `after_seq` that takes it as
        /// events (one folding by other rules than the server's).
        async fn open_after(channel: Channel, token: &str, after_seq: i64) -> Self {
            Self::open_with(
                channel,
                token,
                SyncOpen {
                    after_seq,
                    fold: "other rules".into(),
                    ..Default::default()
                },
            )
            .await
        }

        /// A device opening as the app does: where it is, its rules, and the
        /// ids of what it has waiting.
        async fn open_with(channel: Channel, token: &str, open: SyncOpen) -> Self {
            let (up, rx) = mpsc::channel(8);
            up.send(SyncRequest {
                kind: Some(sync_request::Kind::Open(open)),
            })
            .await
            .unwrap();
            let down = SyncServiceClient::new(channel)
                .sync(authed(token, ReceiverStream::new(rx)))
                .await
                .unwrap()
                .into_inner();
            Self {
                up,
                down,
                skipped: Default::default(),
            }
        }

        async fn open(channel: Channel, token: &str) -> Self {
            Self::open_after(channel, token, 0).await
        }

        async fn push(&self, events: Vec<Event>) {
            self.up
                .send(SyncRequest {
                    kind: Some(sync_request::Kind::Events(pack(&events))),
                })
                .await
                .unwrap();
        }

        /// The next message that matches, within a few seconds.
        async fn next<T>(&mut self, mut pick: impl FnMut(sync_response::Kind) -> Option<T>) -> T {
            for n in 0..self.skipped.len() {
                if let Some(found) = pick(self.skipped[n].clone()) {
                    self.skipped.remove(n);
                    return found;
                }
            }
            let (down, skipped) = (&mut self.down, &mut self.skipped);
            tokio::time::timeout(Duration::from_secs(5), async {
                loop {
                    let kind = down
                        .message()
                        .await
                        .unwrap()
                        .expect("stream open")
                        .kind
                        .unwrap();
                    if let Some(found) = pick(kind.clone()) {
                        return found;
                    }
                    skipped.push_back(kind);
                }
            })
            .await
            .expect("it arrives")
        }

        /// Events down until the device holds `seq`: everything it was sent.
        async fn events_through(&mut self, seq: i64) -> Vec<Event> {
            let mut events = Vec::new();
            while events.last().map_or(0, |e: &Event| e.seq) < seq {
                let packed = self
                    .next(|kind| match kind {
                        sync_response::Kind::Events(e) => Some(e.packed),
                        _ => None,
                    })
                    .await;
                if !packed.is_empty() {
                    events.extend(unpack(&packed).unwrap());
                }
            }
            events
        }

        /// The head the server says it holds, in the next message that says.
        async fn head(&mut self) -> i64 {
            self.next(|kind| match kind {
                sync_response::Kind::Events(e) => Some(e.head),
                sync_response::Kind::Head(head) => Some(head),
                _ => None,
            })
            .await
        }

        /// The next session view that satisfies `want`.
        async fn session(&mut self, mut want: impl FnMut(&Session) -> bool) -> Session {
            self.next(|kind| match kind {
                sync_response::Kind::Session(session) if want(&session) => Some(session),
                _ => None,
            })
            .await
        }

        /// A partner as this phone folds them, once it satisfies `want`:
        /// their workout's events, as they come (`held`, kept across calls).
        async fn partner(
            &mut self,
            partner: &str,
            held: &mut Vec<Event>,
            mut want: impl FnMut(&ParticipantStatus) -> bool,
        ) -> ParticipantStatus {
            loop {
                let status = schlift_core::session::partner_status(held, 0, 0, now_ms());
                if let Some(status) = status.filter(|s| want(s)) {
                    return status;
                }
                let (whole, events) = self
                    .next(|kind| match kind {
                        sync_response::Kind::PartnerEvents(p) if p.user_id == partner => {
                            Some((p.whole, unpack(&p.packed).unwrap()))
                        }
                        _ => None,
                    })
                    .await;
                if whole {
                    held.clear();
                }
                for event in events {
                    if !held.iter().any(|e| e.id == event.id) {
                        held.push(event);
                    }
                }
            }
        }
    }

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
            alice_link.events_through(1).await.len(),
            1,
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

    /// A heartbeat is answered with the head, so the phone knows the link
    /// is alive.
    #[tokio::test]
    async fn a_heartbeat_is_answered() {
        let db = db().await;
        let channel = serve(db.clone()).await;
        let (_, token) = db
            .get_or_create_user_with_auth_session("carol")
            .await
            .unwrap();
        let mut link = Link::open(channel, &token).await;
        assert_eq!(link.head().await, 0, "caught up: there's nothing");
        link.up
            .send(SyncRequest {
                kind: Some(sync_request::Kind::Heartbeat(Heartbeat {})),
            })
            .await
            .unwrap();
        assert_eq!(link.head().await, 0, "the heartbeat's answer");
    }

    /// Deleting the account ends its open streams: a push after it is
    /// refused, so the deleted log is not stored again.
    #[tokio::test]
    async fn a_deleted_account_cannot_push_again() {
        let db = db().await;
        let channel = serve(db.clone()).await;
        let (dave, token) = db
            .get_or_create_user_with_auth_session("dave")
            .await
            .unwrap();
        let mut link = Link::open(channel, &token).await;
        let mut phone = Phone::new();
        let (_, events) = phone.start_squats(now_ms());
        link.push(events).await;
        link.events_through(1).await;

        db.delete_user_account_and_data(&dave.id).await.unwrap();
        link.push(phone.log.clone()).await;
        let status = tokio::time::timeout(Duration::from_secs(5), async {
            loop {
                match link.down.message().await {
                    Ok(Some(_)) => continue,
                    Ok(None) => panic!("closed without a status"),
                    Err(status) => return status,
                }
            }
        })
        .await
        .expect("the stream ends");
        assert_eq!(status.code(), tonic::Code::Unauthenticated);
        assert!(db
            .events_after(&dave.id, 0, i64::MAX)
            .await
            .unwrap()
            .is_empty());
    }

    /// The status a stream ends with, failing if anything comes down first.
    async fn ends_unsent(link: &mut Link) -> Status {
        let next = tokio::time::timeout(Duration::from_secs(5), link.down.message())
            .await
            .expect("the stream ends");
        match next {
            Ok(Some(message)) => panic!("sent to a signed-out stream: {:?}", message.kind),
            Ok(None) => panic!("closed without a status"),
            Err(status) => status,
        }
    }

    /// Signing out ends the stream even when the phone sends nothing more:
    /// whatever it would be sent next (a request to join, the account's
    /// new events from another device, a partner's workout) is refused
    /// instead.
    #[tokio::test]
    async fn a_signed_out_stream_is_sent_nothing_more() {
        let db = db().await;
        let channel = serve(db.clone()).await;
        let (erin, _) = db
            .get_or_create_user_with_auth_session("erin")
            .await
            .unwrap();
        let (frank, _) = db
            .get_or_create_user_with_auth_session("frank")
            .await
            .unwrap();
        db.join_session("s", &erin.id).await.unwrap();
        db.join_session("s", &frank.id).await.unwrap();

        for wake in ["join request", "own events", "partner events"] {
            let token = db.create_auth_session(&erin.id).await.unwrap();
            let mut link = Link::open(channel.clone(), &token).await;
            // Everything sent on connect has gone once the requests have.
            link.next(|kind| matches!(kind, sync_response::Kind::JoinRequests(_)).then_some(()))
                .await;

            db.delete_auth_session(&token).await.unwrap();
            let (_, events) = Phone::new().start_squats(now_ms());
            match wake {
                "join request" => {
                    db.create_join_request("r1", &frank.id, &erin.id)
                        .await
                        .unwrap()
                        .unwrap();
                }
                "own events" => {
                    db.push_events(&erin.id, events).await.unwrap();
                }
                _ => {
                    db.push_events(&frank.id, events).await.unwrap();
                }
            }
            let status = ends_unsent(&mut link).await;
            assert_eq!(status.code(), tonic::Code::Unauthenticated, "{wake}");
        }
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

    /// A device signed out while another of the account's devices trains
    /// is sent none of what that one records: the stream ends instead.
    #[tokio::test]
    async fn a_signed_out_stream_hears_nothing_of_another_device() {
        let db = db().await;
        let channel = serve(db.clone()).await;
        let (hal, lost) = db
            .get_or_create_user_with_auth_session("hal")
            .await
            .unwrap();
        let kept = db.create_auth_session(&hal.id).await.unwrap();
        let mut stolen = Link::open(channel.clone(), &lost).await;
        stolen
            .next(|kind| matches!(kind, sync_response::Kind::JoinRequests(_)).then_some(()))
            .await;
        let mut phone = Link::open(channel, &kept).await;
        phone
            .next(|kind| matches!(kind, sync_response::Kind::JoinRequests(_)).then_some(()))
            .await;

        db.delete_auth_session(&lost).await.unwrap();
        let (_, events) = Phone::new().start_squats(1_000);
        phone.push(events).await;
        phone.events_through(1).await;
        let status = tokio::time::timeout(Duration::from_secs(5), async {
            loop {
                match stolen.down.message().await {
                    Ok(Some(message)) => assert!(
                        !matches!(message.kind, Some(sync_response::Kind::Events(_))),
                        "another device's events reached a signed-out stream"
                    ),
                    Ok(None) => panic!("closed without a status"),
                    Err(status) => return status,
                }
            }
        })
        .await
        .expect("the stream ends");
        assert_eq!(status.code(), tonic::Code::Unauthenticated);
    }

    /// A login that expires while its stream is open is told of by no
    /// change: once the stream last found it good longer ago than it
    /// trusts (a second in tests, a minute in production), the next thing
    /// it would send ends it instead.
    #[tokio::test]
    async fn an_expired_stream_hears_nothing_of_another_device() {
        let db = db().await;
        let channel = serve(db.clone()).await;
        let (hal, token) = db
            .get_or_create_user_with_auth_session("hal")
            .await
            .unwrap();
        let mut link = Link::open(channel, &token).await;
        link.next(|kind| matches!(kind, sync_response::Kind::JoinRequests(_)).then_some(()))
            .await;

        sqlx::query("UPDATE logins SET expires_at = 0 WHERE user_id = ?")
            .bind(&hal.id)
            .execute(&db.read_pool)
            .await
            .unwrap();
        tokio::time::sleep(Duration::from_millis(1_200)).await;
        // Another device's workout, placed as its push would be.
        let (_, events) = Phone::new().start_squats(1_000);
        db.push_events(&hal.id, events).await.unwrap();
        let status = ends_unsent(&mut link).await;
        assert_eq!(status.code(), tonic::Code::Unauthenticated);
    }

    /// A device that connects gets everything after what it holds, in
    /// pieces, and another of the same account's devices hears new events
    /// as they are placed.
    #[tokio::test]
    async fn a_device_catches_up_and_hears_the_others() {
        let db = db().await;
        let channel = serve(db.clone()).await;
        let (gil, token) = db
            .get_or_create_user_with_auth_session("gil")
            .await
            .unwrap();
        let mut phone = Phone::new();
        let (started, first) = phone.start_squats(now_ms());
        let (_, beats) = phone.write(now_ms(), |call| {
            for n in 0..1_200 {
                call.record_heart_rate(
                    &started.id,
                    &[WorkoutHeartRatePoint {
                        sampled_at_ms: n,
                        bpm: 100.0,
                    }],
                )
                .unwrap();
            }
        });
        db.push_events(&gil.id, [first, beats].concat())
            .await
            .unwrap();

        // A fresh install: everything, in pieces, in order.
        let mut tablet = Link::open(channel.clone(), &token).await;
        let all = tablet.events_through(1_201).await;
        assert_eq!(
            all.iter().map(|e| e.seq).collect::<Vec<_>>(),
            (1..=1_201).collect::<Vec<_>>()
        );
        assert_eq!(Account::fold(&all), phone.account);
        // A device that holds most of it: only the rest.
        let mut laptop = Link::open_after(channel, &token, 1_199).await;
        assert_eq!(laptop.events_through(1_201).await.len(), 2);

        // The phone writes; both other devices hear it.
        let (_, end) = phone.write(now_ms(), |call| {
            call.end_workout(EndWorkoutRequest {
                workout_id: started.id.clone(),
                ended_at_ms: 0,
                rating: None,
            })
            .unwrap()
        });
        db.push_events(&gil.id, end).await.unwrap();
        assert_eq!(tablet.events_through(1_202).await.len(), 1);
        assert_eq!(laptop.events_through(1_202).await.len(), 1);
    }

    /// A server restored from an older backup holds less than the phone.
    /// Every app pushes what waits as it opens, before it hears the head;
    /// placed then, those events would go ahead of the older ones the server
    /// lost, which the phone sends again once it hears. So the stream tells
    /// the head and ends unread, and the phone's next stream, opened at the
    /// head, has its events placed in the order it recorded them, and sent
    /// back.
    #[tokio::test]
    async fn a_server_behind_the_phone_gets_its_events_back_in_order() {
        let db = db().await;
        let channel = serve(db.clone()).await;
        let (gil, token) = db
            .get_or_create_user_with_auth_session("gil")
            .await
            .unwrap();
        let mut phone = Phone::new();
        let (started, held) = phone.start_squats(now_ms());
        let (_, lost) = phone.write(now_ms(), |call| {
            for n in 0..2 {
                call.record_heart_rate(
                    &started.id,
                    &[WorkoutHeartRatePoint {
                        sampled_at_ms: n,
                        bpm: 100.0,
                    }],
                )
                .unwrap();
            }
        });
        let (_, waiting) = phone.write(now_ms(), |call| {
            call.end_workout(EndWorkoutRequest {
                workout_id: started.id.clone(),
                ended_at_ms: 0,
                rating: None,
            })
            .unwrap()
        });
        db.push_events(&gil.id, held.clone()).await.unwrap();
        let head = held.len() as i64;

        let confirmed = head + lost.len() as i64;
        let mut link = Link::open_after(channel.clone(), &token, confirmed).await;
        link.push(waiting.clone()).await;
        assert_eq!(link.head().await, head);
        let end = tokio::time::timeout(Duration::from_secs(5), link.down.message())
            .await
            .expect("the stream ends");
        assert!(matches!(end, Ok(None)), "ended, not {end:?}");
        assert_eq!(db.head(&gil.id).await.unwrap(), head, "nothing placed");

        // What the server lacks, then what waited, as the phone queues them.
        let mut link = Link::open_after(channel, &token, head).await;
        link.push([lost, waiting].concat()).await;
        let back = link.events_through(phone.log.len() as i64).await;
        let ids = |events: &[Event]| events.iter().map(|e| e.id.clone()).collect::<Vec<_>>();
        assert_eq!(ids(&back), ids(&phone.log[held.len()..]));
        let server = db.events_after(&gil.id, 0, i64::MAX).await.unwrap();
        assert_eq!(ids(&server), ids(&phone.log));
    }

    /// The stream needs a signed-in caller.
    #[tokio::test]
    async fn a_stranger_is_turned_away() {
        let channel = serve(db().await).await;
        let (_up, rx) = mpsc::channel::<SyncRequest>(1);
        let status = SyncServiceClient::new(channel)
            .sync(authed("nope", ReceiverStream::new(rx)))
            .await
            .unwrap_err();
        assert_eq!(status.code(), tonic::Code::Unauthenticated);
    }

    /// Opening with `open`: a device that folds by the server's rules and is
    /// new or far behind gets its account whole; one on other rules, or just
    /// behind, gets the events.
    mod open {
        use super::*;

        /// A history of `workouts` short workouts, as one phone records them.
        fn history(workouts: usize) -> (Phone, Vec<Event>) {
            let mut phone = Phone::new();
            let mut all = Vec::new();
            for n in 0..workouts {
                let at = 1_700_000_000_000 + n as i64 * 86_400_000;
                let (started, events) = phone.start_squats(at);
                all.extend(events);
                let (_, ended) = phone.write(at + 600_000, |call| {
                    call.end_workout(EndWorkoutRequest {
                        workout_id: started.id.clone(),
                        ended_at_ms: at + 600_000,
                        rating: None,
                    })
                    .unwrap()
                });
                all.extend(ended);
            }
            (phone, all)
        }

        #[tokio::test]
        async fn a_new_device_on_the_same_rules_gets_its_account_whole() {
            let db = db().await;
            let token = db.create_auth_session("u1").await.unwrap();
            let (phone, events) = history(300);
            let (placed, waiting) = events.split_at(events.len() - 4);
            db.push_events("u1", placed.to_vec()).await.unwrap();
            let channel = serve(db.clone()).await;
            // It recorded the last four (two placed already, unheard; two not).
            let mut pending_ids: Vec<String> = placed[placed.len() - 2..]
                .iter()
                .map(|e| e.id.clone())
                .collect();
            pending_ids.extend(waiting.iter().map(|e| e.id.clone()));
            let mut link = Link::open_with(
                channel,
                &token,
                SyncOpen {
                    after_seq: 0,
                    fold: schlift_core::FOLD.to_string(),
                    pending_ids: pending_ids.clone(),
                    last_id: String::new(),
                },
            )
            .await;
            let state = link
                .next(|kind| match kind {
                    sync_response::Kind::Account(a) => Some(a),
                    _ => None,
                })
                .await;
            assert_eq!(state.seq, placed.len() as i64);
            assert_eq!(
                state.placed_ids,
                pending_ids[..2].to_vec(),
                "the two it holds"
            );
            let (account, seq) = schlift_core::snapshot::restore(&state.snapshot).unwrap();
            assert_eq!(seq, state.seq);
            assert!(account == Account::fold_without_heart_rate(placed));
            // Where it is now: nothing before it is sent again.
            // Its waiting ones go up and come back placed after the snapshot.
            link.push(events[events.len() - 4..].to_vec()).await;
            let back = link.events_through(events.len() as i64 - 2).await;
            assert_eq!(
                back.iter().map(|e| e.id.clone()).collect::<Vec<_>>(),
                waiting.iter().map(|e| e.id.clone()).collect::<Vec<_>>(),
                "only the two not placed, once"
            );
            drop(phone);
        }

        /// A server restored from an older backup that has placed others'
        /// events since: the device's last event isn't its at that seq, so
        /// it gets this server's account whole rather than events onto a
        /// history that parted.
        #[tokio::test]
        async fn a_device_whose_history_parted_gets_the_account_whole() {
            let db = db().await;
            let token = db.create_auth_session("u1").await.unwrap();
            let (_, events) = history(20);
            db.push_events("u1", events.clone()).await.unwrap();
            let channel = serve(db.clone()).await;
            let mut link = Link::open_with(
                channel,
                &token,
                SyncOpen {
                    after_seq: 10,
                    fold: schlift_core::FOLD.to_string(),
                    pending_ids: Vec::new(),
                    last_id: "an event this server never placed there".to_string(),
                },
            )
            .await;
            let state = link
                .next(|kind| match kind {
                    sync_response::Kind::Account(a) => Some(a),
                    _ => None,
                })
                .await;
            assert_eq!(state.seq, events.len() as i64);
            assert_eq!(state.last_id, events.last().unwrap().id);
        }

        /// A device opening current (it holds the head), by these rules.
        async fn open_current(
            db: &ServerDb,
            channel: Channel,
            token: &str,
            pending: &[Event],
        ) -> Link {
            let (head, last_id) = db.last_written("u1").await.unwrap();
            let open = SyncOpen {
                after_seq: head,
                fold: schlift_core::FOLD.to_string(),
                pending_ids: pending.iter().map(|e| e.id.clone()).collect(),
                last_id,
            };
            let mut link = Link::open_with(channel, token, open).await;
            assert_eq!(link.head().await, head);
            link
        }

        /// The server told to take `events` again by a device that is
        /// current: none is placed twice, and the device hears which it may
        /// let go.
        async fn resent_once(db: &ServerDb, link: &mut Link, events: &[Event], all: &[Event]) {
            link.push(events.to_vec()).await;
            let state = link
                .next(|kind| match kind {
                    sync_response::Kind::Account(a) => Some(a),
                    _ => None,
                })
                .await;
            let mut told = state.placed_ids.clone();
            let mut sent: Vec<String> = events.iter().map(|e| e.id.clone()).collect();
            told.sort();
            sent.sort();
            assert_eq!(told, sent, "every one is known");
            db.flush().await.unwrap();
            let stored = db.events_after("u1", 0, i64::MAX).await.unwrap();
            assert_eq!(
                stored.iter().map(|e| &e.id).collect::<Vec<_>>(),
                all.iter().map(|e| &e.id).collect::<Vec<_>>(),
                "each event once"
            );
        }

        /// An old export imported on a phone that is current: its events,
        /// long written, go up again on an open stream, and after one.
        #[tokio::test]
        async fn an_old_export_sent_up_by_a_current_device_is_placed_once() {
            let db = db().await;
            let token = db.create_auth_session("u1").await.unwrap();
            let (_, events) = history(30);
            db.push_events("u1", events.clone()).await.unwrap();
            let channel = serve(db.clone()).await;
            let export = &events[..20];
            let mut link = open_current(&db, channel.clone(), &token, export).await;
            resent_once(&db, &mut link, export, &events).await;
            // Again on the same stream: not its first push.
            resent_once(&db, &mut link, export, &events).await;
        }

        /// An export from further back than the ids kept with the snapshot,
        /// sent up in pieces smaller than them.
        #[tokio::test]
        async fn an_export_from_long_ago_is_placed_once() {
            let db = db().await;
            let token = db.create_auth_session("u1").await.unwrap();
            let (_, events) = history(1_100);
            db.push_events("u1", events.clone()).await.unwrap();
            let channel = serve(db.clone()).await;
            let mut link = open_current(&db, channel.clone(), &token, &[]).await;
            resent_once(&db, &mut link, &events[..20], &events).await;
            // A phone that imported opens from nothing, naming what waits.
            let open = SyncOpen {
                after_seq: 0,
                fold: schlift_core::FOLD.to_string(),
                pending_ids: events[..20].iter().map(|e| e.id.clone()).collect(),
                last_id: events.last().unwrap().id.clone(),
            };
            let mut link = Link::open_with(channel, &token, open).await;
            let state = link
                .next(|kind| match kind {
                    sync_response::Kind::Account(a) => Some(a),
                    _ => None,
                })
                .await;
            assert_eq!(state.placed_ids.len(), 20);
        }

        /// A phone whose link drops as its events are written: the new
        /// stream opens before the write, and its push lands after.
        #[tokio::test]
        async fn events_written_between_an_open_and_its_push_are_placed_once() {
            let db = db().await;
            let token = db.create_auth_session("u1").await.unwrap();
            let (_, mut events) = history(3);
            db.push_events("u1", events[..4].to_vec()).await.unwrap();
            let now = now_ms();
            for event in &mut events {
                event.at_ms = now;
            }
            let channel = serve(db.clone()).await;
            let waiting = &events[4..];
            let link = open_current(&db, channel, &token, waiting).await;
            db.buffer_events("u1", waiting.to_vec(), false)
                .await
                .unwrap();
            db.flush().await.unwrap();
            link.push(waiting.to_vec()).await;
            tokio::time::sleep(Duration::from_millis(300)).await;
            db.flush().await.unwrap();
            let stored = db.events_after("u1", 0, i64::MAX).await.unwrap();
            assert_eq!(
                stored.iter().map(|e| &e.id).collect::<Vec<_>>(),
                events.iter().map(|e| &e.id).collect::<Vec<_>>(),
                "each event once"
            );
        }

        /// A new phone signing in to an account it doesn't hold gets the
        /// account whole, then the head as events, nothing in them: what
        /// tells it it has caught up and may send what it records.
        #[tokio::test]
        async fn a_new_phone_hears_the_head_after_the_account() {
            let db = db().await;
            let token = db.create_auth_session("u1").await.unwrap();
            let (_, events) = history(20);
            db.push_events("u1", events.clone()).await.unwrap();
            let channel = serve(db.clone()).await;
            let mut link = Link::open_with(
                channel,
                &token,
                SyncOpen {
                    after_seq: 0,
                    fold: schlift_core::FOLD.to_string(),
                    pending_ids: Vec::new(),
                    last_id: String::new(),
                },
            )
            .await;
            let state = link
                .next(|kind| match kind {
                    sync_response::Kind::Account(a) => Some(a),
                    _ => None,
                })
                .await;
            assert_eq!(state.seq, events.len() as i64);
            let head = link
                .next(|kind| match kind {
                    sync_response::Kind::Events(e) => Some(e),
                    _ => None,
                })
                .await;
            assert!(head.packed.is_empty());
            assert_eq!(head.head, state.seq);
        }

        /// An app folding by other rules (a release on its way out, or in)
        /// can't read this server's account whole: it gets the events it
        /// lacks from the files and folds them itself. One whose history
        /// parted from this server's can't be caught up so: it updates.
        /// One on these rules just behind (another device wrote since)
        /// gets the account whole: no events are read from the files.
        #[tokio::test]
        async fn other_rules_get_events_and_one_behind_gets_the_account_whole() {
            let db = db().await;
            let token = db.create_auth_session("u1").await.unwrap();
            let (_, events) = history(300);
            db.push_events("u1", events.clone()).await.unwrap();
            let channel = serve(db.clone()).await;
            let mut old = Link::open_with(
                channel.clone(),
                &token,
                SyncOpen {
                    after_seq: 100,
                    fold: "an older core".to_string(),
                    pending_ids: Vec::new(),
                    last_id: events[99].id.clone(),
                },
            )
            .await;
            let caught_up = old.events_through(events.len() as i64).await;
            assert_eq!(
                caught_up.iter().map(|e| e.id.clone()).collect::<Vec<_>>(),
                events[100..]
                    .iter()
                    .map(|e| e.id.clone())
                    .collect::<Vec<_>>(),
                "the events after its own, from the files"
            );
            let mut parted = Link::open_with(
                channel.clone(),
                &token,
                SyncOpen {
                    after_seq: 100,
                    fold: "an older core".to_string(),
                    pending_ids: Vec::new(),
                    last_id: "an event this server never placed there".to_string(),
                },
            )
            .await;
            let status = tokio::time::timeout(Duration::from_secs(5), parted.down.message())
                .await
                .unwrap()
                .unwrap_err();
            assert_eq!(status.code(), tonic::Code::FailedPrecondition);
            assert_eq!(status.message(), "app_update_required");
            let behind = events.len() as i64 - 10;
            let mut link = Link::open_with(
                channel,
                &token,
                SyncOpen {
                    after_seq: behind,
                    fold: schlift_core::FOLD.to_string(),
                    pending_ids: Vec::new(),
                    last_id: events[behind as usize - 1].id.clone(),
                },
            )
            .await;
            let state = link
                .next(|kind| match kind {
                    sync_response::Kind::Account(a) => Some(a),
                    _ => None,
                })
                .await;
            assert_eq!(state.seq, events.len() as i64);
            assert_eq!(state.last_id, events.last().unwrap().id);
        }
    }
}
