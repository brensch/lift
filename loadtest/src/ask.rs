//! A friend asking someone to train, on a dev backend: for trying the ask
//! by push end to end with a phone or emulator signed in as `--to`.
//!
//! `pair` makes them have trained together (the friend joins `--to`'s
//! invite, then leaves); `ask` asks, and prints the request or why it was
//! refused; `answer` answers the friend's last ask as `--to` (for
//! checking the notification goes from the phone). Dev login (`TestLogin`)
//! signs both in, so only a `--features test-auth` backend: never
//! production.

use clap::{Parser, ValueEnum};
use schlift::workout::v1::auth_service_client::AuthServiceClient;
use schlift::workout::v1::multiplayer_service_client::MultiplayerServiceClient;
use schlift::workout::v1::*;
use tonic::transport::Channel;
use tonic::Request;

const APP_VERSION: &str = "999.0.0";

#[derive(Clone, Copy, ValueEnum)]
enum Step {
    Pair,
    Ask,
    Answer,
}

#[derive(Parser)]
struct Args {
    #[arg(value_enum)]
    step: Step,
    /// Who asks.
    #[arg(long, default_value = "ask_friend")]
    from: String,
    /// Who is asked: the account the phone is signed in as.
    #[arg(long)]
    to: String,
    /// For `answer`: join (else decline).
    #[arg(long)]
    accept: bool,
    #[arg(long, default_value = "http://127.0.0.1:50051")]
    server: String,
}

fn request<T>(message: T, token: &str) -> Request<T> {
    let mut request = Request::new(message);
    let metadata = request.metadata_mut();
    metadata.insert("x-session-token", token.parse().expect("ascii token"));
    metadata.insert("x-app-version", APP_VERSION.parse().expect("ascii"));
    metadata.insert("x-platform", "seed".parse().expect("ascii"));
    request
}

async fn login(channel: &Channel, username: &str) -> Result<AuthResponse, String> {
    let mut request = Request::new(TestLoginRequest {
        username: username.into(),
    });
    request
        .metadata_mut()
        .insert("x-app-version", APP_VERSION.parse().expect("ascii"));
    Ok(AuthServiceClient::new(channel.clone())
        .test_login(request)
        .await
        .map_err(|s| format!("dev login as {username}: {}", s.message()))?
        .into_inner())
}

async fn run(args: Args) -> Result<(), String> {
    let channel = tonic::transport::Endpoint::from_shared(args.server.clone())
        .map_err(|e| e.to_string())?
        .connect()
        .await
        .map_err(|e| format!("{}: {e}", args.server))?;
    let from = login(&channel, &args.from).await?;
    let to = login(&channel, &args.to).await?;
    let mut mp = MultiplayerServiceClient::new(channel);
    match args.step {
        Step::Pair => {
            let invite = mp
                .get_my_invite_token(request(GetMyInviteTokenRequest {}, &to.session_token))
                .await
                .map_err(|s| s.message().to_string())?
                .into_inner()
                .invite_token;
            mp.join_via_invite(request(
                JoinViaInviteRequest {
                    invite_token: invite,
                },
                &from.session_token,
            ))
            .await
            .map_err(|s| s.message().to_string())?;
            mp.leave_current_session(request(LeaveCurrentSessionRequest {}, &from.session_token))
                .await
                .map_err(|s| s.message().to_string())?;
            println!("{} and {} have trained together", args.from, args.to);
        }
        Step::Ask => {
            match mp
                .request_join_partner(request(
                    RequestJoinPartnerRequest {
                        partner_user_id: to.user_id.clone(),
                    },
                    &from.session_token,
                ))
                .await
            {
                Ok(r) => println!("asked: {}", r.into_inner().request_id),
                Err(s) => println!("refused ({:?}): {}", s.code(), s.message()),
            }
        }
        Step::Answer => {
            let requests = mp
                .get_join_requests(request(GetJoinRequestsRequest {}, &to.session_token))
                .await
                .map_err(|s| s.message().to_string())?
                .into_inner();
            let Some(id) = requests.requests.first().map(|r| r.request_id.clone()) else {
                return Err("no request waiting".into());
            };
            mp.respond_join_request(request(
                RespondJoinRequestRequest {
                    request_id: id.clone(),
                    accept: args.accept,
                },
                &to.session_token,
            ))
            .await
            .map_err(|s| s.message().to_string())?;
            println!("answered {id}: accept={}", args.accept);
        }
    }
    Ok(())
}

#[tokio::main]
async fn main() {
    if let Err(error) = run(Args::parse()).await {
        eprintln!("ask: {error}");
        std::process::exit(1);
    }
}
