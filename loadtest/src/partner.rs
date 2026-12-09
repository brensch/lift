//! A friend training beside you, live, on a dev backend: `make partner
//! TO=<account>`. The friend (`--from`, made by dev login and onboarded if
//! new) joins `--to`'s session, as scanning their invite does, starts a
//! workout of their own in it and lifts set by set, a set every
//! `--set-secs` with `--rest-secs` between, pushing each event up the sync
//! stream as a phone would. A phone signed in as `--to` sees them as a
//! partner, their sets as they happen, and afterwards who it trained with.
//!
//! Dev login (`TestLogin`) signs both in, so only a `--features test-auth`
//! backend: never production.

use clap::Parser;
use prost::Message;
use schlift::workout::v1::auth_service_client::AuthServiceClient;
use schlift::workout::v1::multiplayer_service_client::MultiplayerServiceClient;
use schlift::workout::v1::sync_service_client::SyncServiceClient;
use schlift::workout::v1::*;
use schlift_core::events::Event;
use schlift_native::store::Store;
use schlift_testkit::{Lifter, Move};
use std::collections::HashSet;
use std::path::Path;
use std::time::{Duration, SystemTime, UNIX_EPOCH};
use tokio::sync::mpsc;
use tokio_stream::wrappers::ReceiverStream;
use tonic::Request;

/// Past any version gate a dev backend sets.
const APP_VERSION: &str = "999.0.0";

#[derive(Parser)]
struct Args {
    /// The account the phone is signed in as.
    #[arg(long)]
    to: String,
    /// The friend; dev login makes them if new.
    #[arg(long, default_value = "gym_buddy")]
    from: String,
    /// Seconds a set takes.
    #[arg(long, default_value_t = 15)]
    set_secs: u64,
    /// Seconds of rest after each set.
    #[arg(long, default_value_t = 20)]
    rest_secs: u64,
    /// Sets before the friend ends their workout.
    #[arg(long, default_value_t = 8)]
    sets: usize,
    #[arg(long, default_value = "http://127.0.0.1:50051")]
    server: String,
}

fn now_ms() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |d| d.as_millis() as i64)
}

fn request<T>(message: T, token: &str) -> Request<T> {
    let mut request = Request::new(message);
    let metadata = request.metadata_mut();
    if !token.is_empty() {
        metadata.insert("x-session-token", token.parse().expect("ascii token"));
    }
    metadata.insert("x-app-version", APP_VERSION.parse().expect("ascii"));
    metadata.insert("x-platform", "seed".parse().expect("ascii"));
    request
}

async fn login(
    channel: &tonic::transport::Channel,
    username: &str,
) -> Result<AuthResponse, String> {
    Ok(AuthServiceClient::new(channel.clone())
        .test_login(request(
            TestLoginRequest {
                username: username.into(),
            },
            "",
        ))
        .await
        .map_err(|s| format!("dev login as {username}: {}", s.message()))?
        .into_inner())
}

/// The friend's phone: their account, and the stream to the server.
struct Friend {
    store: Store,
    up: mpsc::Sender<SyncRequest>,
    sent: HashSet<String>,
}

impl Friend {
    /// `method` answered by the friend's core, and what it recorded pushed.
    async fn call<Req: Message, Resp: Message + Default>(
        &mut self,
        method: &str,
        req: Req,
    ) -> Result<Resp, String> {
        let answer = self.store.call(method, &req.encode_to_vec(), now_ms())?;
        self.push().await?;
        Resp::decode(answer.as_slice()).map_err(|e| e.to_string())
    }

    async fn mutate(
        &mut self,
        mutation: workout_mutation::Mutation,
    ) -> Result<GetWorkoutResponse, String> {
        let response: AppendWorkoutMutationsResponse = self
            .call(
                "AppendWorkoutMutations",
                AppendWorkoutMutationsRequest {
                    mutations: vec![WorkoutMutation {
                        mutation: Some(mutation),
                    }],
                },
            )
            .await?;
        Ok(response.workout_state.unwrap_or_default())
    }

    /// What the core recorded that hasn't gone up yet, an event a push.
    async fn push(&mut self) -> Result<(), String> {
        let waiting: Vec<Event> = self
            .store
            .pending()?
            .into_iter()
            .filter(|e| !self.sent.contains(&e.id))
            .collect();
        for event in waiting {
            self.sent.insert(event.id.clone());
            self.up
                .send(SyncRequest {
                    kind: Some(sync_request::Kind::Events(schlift_core::sync::pack(
                        std::slice::from_ref(&event),
                    ))),
                })
                .await
                .map_err(|_| "sync stream closed".to_string())?;
        }
        Ok(())
    }
}

async fn run(args: Args) -> Result<(), String> {
    let channel = tonic::transport::Endpoint::from_shared(args.server.clone())
        .map_err(|e| e.to_string())?
        .connect()
        .await
        .map_err(|e| format!("{}: {e}", args.server))?;
    let from = login(&channel, &args.from).await?;
    let to = login(&channel, &args.to).await?;

    // The friend's account as it stands, from the start of the stream.
    let (up, rx) = mpsc::channel(64);
    up.send(SyncRequest {
        kind: Some(sync_request::Kind::Open(SyncOpen::default())),
    })
    .await
    .map_err(|_| "sync stream closed".to_string())?;
    let mut down = SyncServiceClient::new(channel.clone())
        .max_decoding_message_size(64 << 20)
        .sync(request(ReceiverStream::new(rx), &from.session_token))
        .await
        .map_err(|s| format!("sync: {}", s.message()))?
        .into_inner();
    let mut held: Vec<Event> = Vec::new();
    loop {
        let message = tokio::time::timeout(Duration::from_secs(60), down.message())
            .await
            .map_err(|_| "the server went quiet".to_string())?
            .map_err(|s| s.to_string())?
            .ok_or("the server hung up")?;
        if let Some(sync_response::Kind::Events(events)) = message.kind {
            if !events.packed.is_empty() {
                held.extend(schlift_core::sync::unpack(&events.packed).map_err(|e| e.to_string())?);
            }
            if held.last().map_or(0, |e| e.seq) >= events.head {
                break;
            }
        }
    }
    // What the server sends from here (their own events back, the
    // partner's) is read and let go, so the stream never backs up.
    tokio::spawn(async move { while let Ok(Some(_)) = down.message().await {} });

    let mut friend = Friend {
        store: Store::open(Path::new(":memory:"), &from.user_id, &from.username)?,
        up,
        sent: HashSet::new(),
    };
    friend.store.receive(held)?;
    let home: GetHomeResponse = friend.call("GetHome", GetHomeRequest::default()).await?;
    if home.templates.is_empty() {
        let _: CompleteOnboardingResponse = friend
            .call("CompleteOnboarding", CompleteOnboardingRequest::default())
            .await?;
    }

    // Into the phone's session, as scanning its invite does.
    let mut mp = MultiplayerServiceClient::new(channel);
    let invite = mp
        .get_my_invite_token(request(GetMyInviteTokenRequest {}, &to.session_token))
        .await
        .map_err(|s| s.message().to_string())?
        .into_inner()
        .invite_token;
    let session_id = mp
        .join_via_invite(request(
            JoinViaInviteRequest {
                invite_token: invite,
            },
            &from.session_token,
        ))
        .await
        .map_err(|s| s.message().to_string())?
        .into_inner()
        .session_id;
    println!("{} joined {}'s session", args.from, args.to);

    let home: GetHomeResponse = friend.call("GetHome", GetHomeRequest::default()).await?;
    let template_id = match home.suggested_template_id.as_str() {
        "" => home
            .templates
            .first()
            .map(|t| t.id.clone())
            .unwrap_or_default(),
        id => id.to_string(),
    };
    let started: StartWorkoutResponse = friend
        .call(
            "StartWorkout",
            StartWorkoutRequest {
                template_id,
                started_at_ms: now_ms(),
                ..Default::default()
            },
        )
        .await?;
    let id = started.id.clone();
    let mut state = friend
        .mutate(workout_mutation::Mutation::SetSession(
            SetWorkoutSessionRequest {
                workout_id: id.clone(),
                session_id,
            },
        ))
        .await?;
    println!("{} started a workout", args.from);

    let mut lifter = Lifter::new(7);
    let mut sets = 0;
    while sets < args.sets {
        match lifter.next_move(&id, &state) {
            Move::AnswerRung(answer) => {
                state = friend
                    .mutate(workout_mutation::Mutation::AnswerRung(answer))
                    .await?;
            }
            Move::AnswerEffort(answer) => {
                state = friend
                    .mutate(workout_mutation::Mutation::AnswerEffort(answer))
                    .await?;
            }
            Move::Lift(mut begin, mut done) => {
                begin.started_at_ms = now_ms();
                friend
                    .mutate(workout_mutation::Mutation::StartSet(begin))
                    .await?;
                tokio::time::sleep(Duration::from_secs(args.set_secs)).await;
                done.completed_at_ms = now_ms();
                state = friend
                    .mutate(workout_mutation::Mutation::CompleteSet(done))
                    .await?;
                sets += 1;
                println!("set {sets} of {} done", args.sets);
                tokio::time::sleep(Duration::from_secs(args.rest_secs)).await;
            }
            Move::End => break,
        }
    }
    let _: EndWorkoutResponse = friend
        .call(
            "EndWorkout",
            EndWorkoutRequest {
                workout_id: id,
                ended_at_ms: now_ms(),
                rating: None,
            },
        )
        .await?;
    println!("{} ended their workout", args.from);
    // Long enough for the last events to be routed before the stream goes.
    tokio::time::sleep(Duration::from_secs(5)).await;
    Ok(())
}

#[tokio::main]
async fn main() {
    if let Err(e) = run(Args::parse()).await {
        eprintln!("partner: {e}");
        std::process::exit(1);
    }
}
