use axum::serve::ListenerExt;
use axum::{routing::get, Json};
use http::{header::HeaderName, Method};
use schlift::workout::v1::{
    admin_service_server::AdminServiceServer, analytics_service_server::AnalyticsServiceServer,
    assistant_service_server::AssistantServiceServer, auth_service_server::AuthServiceServer,
    multiplayer_service_server::MultiplayerServiceServer,
    settings_service_server::SettingsServiceServer, sync_service_server::SyncServiceServer,
    user_service_server::UserServiceServer, workout_service_server::WorkoutServiceServer,
};
use std::net::SocketAddr;
use tonic_web::GrpcWebLayer;
use tower_http::cors::{Any, CorsLayer};

#[cfg(not(target_env = "msvc"))]
#[global_allocator]
static ALLOCATOR: tikv_jemallocator::Jemalloc = tikv_jemallocator::Jemalloc;

mod auth;
mod db;
#[cfg(feature = "test-auth")]
mod demo_seed;
mod discord;
mod mcp;
mod push;
mod rate;
mod server;
mod time;
mod tls;

use auth::AuthState;
use db::ServerDb;
use server::{
    ServerAdminService, ServerAnalyticsService, ServerAssistantService, ServerAuthService,
    ServerMultiplayerService, ServerSettingsService, ServerSyncService, ServerUserService,
    ServerWorkoutService,
};
use tracing::{error, info};
use tracing_subscriber::{fmt, EnvFilter};

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error + Send + Sync>> {
    let env_filter = EnvFilter::try_from_default_env().unwrap_or_else(|_| EnvFilter::new("warn"));
    fmt()
        .json()
        .with_env_filter(env_filter)
        .with_current_span(false)
        .with_span_list(false)
        .flatten_event(true)
        .init();
    info!("Starting server...");

    // Catch panics and log them
    std::panic::set_hook(Box::new(|panic_info| {
        let location = panic_info
            .location()
            .map(|l| format!("{}:{}", l.file(), l.line()))
            .unwrap_or_else(|| "unknown".to_string());
        let payload = panic_info.payload();
        let message = if let Some(s) = payload.downcast_ref::<&str>() {
            *s
        } else if let Some(s) = payload.downcast_ref::<String>() {
            s.as_str()
        } else {
            "no message"
        };
        error!("PANIC at {}: {}", location, message);
    }));

    discord::init();
    push::init();
    let data_dir = std::env::var("DATA_DIR").unwrap_or_else(|_| "data".to_string());
    let args: Vec<String> = std::env::args().skip(1).collect();
    // `schlift ledger …` looks at the events and their rewrites, then
    // exits; most of it before the database is opened (and migrated).
    if args.first().map(String::as_str) == Some("ledger") {
        return ledger_command(std::path::Path::new(&data_dir), &args[1..]).await;
    }
    let server_db = ServerDb::new_in_dir(data_dir).await?;

    // `schlift admin add|remove|list [username]` manages who may read the
    // stats page, then exits. It opens the same DATA_DIR, and is safe to run
    // beside a live server (WAL + busy timeout).
    if args.first().map(String::as_str) == Some("admin") {
        return admin_command(&server_db, &args[1..]).await;
    }
    server::settle_small_muscles(&server_db).await?;
    // Dev/demo only: SEED_DEMO_USER=<name> writes a lifter with weeks of
    // history (store screenshots, local demos). Compiled out of prod.
    #[cfg(feature = "test-auth")]
    if let Ok(name) = std::env::var("SEED_DEMO_USER") {
        demo_seed::seed_demo_user(&server_db, &name).await?;
    }
    // SEED_SCENES=<file>: every account a scene file describes
    // (store/scenes.yaml, the store screenshots).
    #[cfg(feature = "test-auth")]
    if let Ok(path) = std::env::var("SEED_SCENES") {
        demo_seed::seed_scenes(&server_db, &path).await?;
    }
    let auth_state = std::sync::Arc::new(AuthState::new(server_db.clone()));

    // Loopback only: Caddy, on the same host, is the way in. PORT lets a
    // throwaway instance (the API invariant harness, a second dev backend)
    // run alongside the usual one on 50051.
    let port = std::env::var("PORT").unwrap_or_else(|_| "50051".to_string());
    let addr: SocketAddr = format!("127.0.0.1:{port}").parse()?;

    let cors = CorsLayer::new()
        .allow_origin(Any)
        .allow_headers(Any)
        .allow_methods([Method::POST, Method::OPTIONS, Method::GET])
        .expose_headers([
            HeaderName::from_static("grpc-status"),
            HeaderName::from_static("grpc-message"),
            HeaderName::from_static("grpc-status-details-bin"),
            HeaderName::from_static("x-grpc-web"),
            HeaderName::from_static("x-user-agent"),
        ]);

    let mcp = mcp::Mcp::new(server_db.clone());
    let live_streams = mcp.live.clone();
    let grpc_router =
        tonic::service::Routes::new(WorkoutServiceServer::new(ServerWorkoutService {
            db: server_db.clone(),
        }))
        .add_service(UserServiceServer::new(ServerUserService::new(
            server_db.clone(),
        )))
        .add_service(MultiplayerServiceServer::new(ServerMultiplayerService {
            db: server_db.clone(),
        }))
        .add_service(AuthServiceServer::new(ServerAuthService {
            db: server_db.clone(),
            auth_state: auth_state.clone(),
        }))
        .add_service(
            SyncServiceServer::new(ServerSyncService::new(server_db.clone()))
                // A push may unpack to schlift_core::sync's limit; packed, it is
                // smaller still. (Phones push in pieces well under this.)
                .max_decoding_message_size(16 << 20),
        )
        .add_service(SettingsServiceServer::new(ServerSettingsService {
            db: server_db.clone(),
        }))
        .add_service(AnalyticsServiceServer::new(ServerAnalyticsService {
            db: server_db.clone(),
        }))
        .add_service(AdminServiceServer::new(ServerAdminService {
            db: server_db.clone(),
        }))
        .add_service(AssistantServiceServer::new(ServerAssistantService {
            db: server_db.clone(),
            mcp: mcp.clone(),
        }))
        .into_axum_router()
        // tonic-web 0.14 removed per-service `enable`; apply grpc-web translation
        // to the whole gRPC router as a single layer instead.
        .layer(GrpcWebLayer::new());

    let app = axum::Router::new()
        .route("/api/health", get(|| async { "ok" }))
        .route("/.well-known/assetlinks.json", get(assetlinks_handler))
        .route(
            "/.well-known/apple-app-site-association",
            get(apple_app_site_association_handler),
        )
        .route(
            "/apple-app-site-association",
            get(apple_app_site_association_handler),
        )
        .merge(mcp::router(mcp))
        .fallback_service(grpc_router)
        .layer(cors);

    println!("Server listening on {} (gRPC-Web)", addr);

    let listener = tokio::net::TcpListener::bind(addr).await?.tap_io(|tcp| {
        // axum 0.8 dropped Serve::tcp_nodelay; set it per accepted connection.
        // Without it a small RPC response can stall on the ~40ms delayed-ACK timer.
        let _ = tcp.set_nodelay(true);
    });

    // A deploy restarts this process with SIGTERM. Stop accepting (Caddy holds
    // and retries new requests until the next process listens), let requests
    // already running finish, then exit. A Sync stream lasts a whole workout,
    // so the wait is capped: the app redials and resends anything pending.
    let (stopping, mut stop) = tokio::sync::watch::channel(false);
    tokio::spawn(async move {
        shutdown_signal().await;
        // Assistants' live streams end at once (they reconnect to the next
        // process); the phones' Sync streams are cut after the drain.
        live_streams.stop();
        let _ = stopping.send(true);
    });
    // The apps' own listener (src/tls.rs), when TLS_PORT is set. Not bound
    // (the port taken, no certificate) stops the server here.
    if let Some(config) = tls::Config::from_env()? {
        let listener = tls::bind(config).await?;
        let (app, stop) = (app.clone(), stop.clone());
        tokio::spawn(async move {
            if let Err(error) = tls::serve(listener, app, stop).await {
                eprintln!("TLS listener stopped: {error}");
            }
        });
    }
    // Once it listens: phones are answered while programmes are put right.
    let correct_db = server_db.clone();
    tokio::spawn(async move {
        if server::small_muscles() {
            match correct_db.switch_to_small_muscles().await {
                Ok(done) => info!(
                    told = done.told,
                    already = done.already,
                    left = done.left.len(),
                    "accounts switched to small muscles"
                ),
                Err(error) => error!(%error, "switching accounts to small muscles"),
            }
        }
        match correct_db.correct_programs().await {
            Ok(accounts) => info!(accounts, "programmes put right"),
            Err(error) => error!(%error, "putting programmes right"),
        }
    });
    server::watch_failures(server_db.clone());
    let mut drain_stop = stop.clone();
    let flush_db = server_db.clone();
    let server = axum::serve(
        listener,
        app.into_make_service_with_connect_info::<SocketAddr>(),
    )
    .with_graceful_shutdown(async move {
        let _ = stop.wait_for(|s| *s).await;
    });
    tokio::select! {
        served = server => served?,
        () = async move {
            let _ = drain_stop.wait_for(|s| *s).await;
            tokio::time::sleep(SHUTDOWN_DRAIN).await;
        } => {
            println!("Shutdown: open streams cut after {SHUTDOWN_DRAIN:?}");
        }
    }
    // What is due a write (workouts ended, writes waited on) is written
    // before exiting; workouts under way are left to the phones holding
    // them, which send them again when they reconnect: a busy server would
    // otherwise take minutes to stop.
    if let Err(error) = flush_db.shut_down().await {
        eprintln!("Shutdown: writing what was due failed: {error}");
    }

    Ok(())
}

/// How long a stopping server waits for running requests before it exits anyway.
const SHUTDOWN_DRAIN: std::time::Duration = std::time::Duration::from_secs(3);

/// SIGTERM (systemd stopping the unit) or Ctrl-C (a local run).
async fn shutdown_signal() {
    let ctrl_c = async {
        let _ = tokio::signal::ctrl_c().await;
    };
    #[cfg(unix)]
    let terminate = async {
        match tokio::signal::unix::signal(tokio::signal::unix::SignalKind::terminate()) {
            Ok(mut s) => {
                s.recv().await;
            }
            Err(_) => std::future::pending::<()>().await,
        }
    };
    #[cfg(not(unix))]
    let terminate = std::future::pending::<()>();
    tokio::select! {
        () = ctrl_c => {},
        () = terminate => {},
    }
    println!("Shutdown: stopped accepting, finishing running requests");
}

async fn assetlinks_handler() -> Json<serde_json::Value> {
    let mut fingerprints = vec![
        "1F:0C:6B:FD:A7:5A:7D:18:7A:AE:53:1B:33:30:CD:11:7F:31:F5:05:8E:05:A9:21:FF:23:B0:E8:74:C2:21:EC".to_string(),
        "90:40:E8:C2:90:6F:32:DF:2B:8D:5B:1B:36:8C:FD:D7:D9:B7:1A:34:45:82:EA:23:F2:FE:16:26:ED:05:63:00".to_string(),
    ];
    // More, comma-separated: dev lists the debug key and the upload key
    // that signs its side-by-side app.
    if let Ok(env_fps) = std::env::var("ANDROID_CERT_SHA256") {
        for env_fp in env_fps.split(',').map(str::trim) {
            if !env_fp.is_empty() && !fingerprints.iter().any(|f| f == env_fp) {
                fingerprints.push(env_fp.to_string());
            }
        }
    }
    // One statement per package. The dev backend sets ANDROID_PACKAGE_NAMES to
    // include com.brensch.schlift.dev so the side-by-side dev app (a different
    // applicationId, same signing key) can associate passkeys on dev.schlift.com.
    let packages: Vec<String> = std::env::var("ANDROID_PACKAGE_NAMES")
        .ok()
        .map(|s| {
            s.split(',')
                .map(str::trim)
                .filter(|p| !p.is_empty())
                .map(ToOwned::to_owned)
                .collect::<Vec<_>>()
        })
        .filter(|v| !v.is_empty())
        .unwrap_or_else(|| vec!["com.brensch.schlift".to_string()]);

    let statements: Vec<serde_json::Value> = packages
        .iter()
        .map(|pkg| {
            serde_json::json!({
                "relation": ["delegate_permission/common.handle_all_urls", "delegate_permission/common.get_login_creds"],
                "target": {
                    "namespace": "android_app",
                    "package_name": pkg,
                    "sha256_cert_fingerprints": fingerprints
                }
            })
        })
        .collect();
    Json(serde_json::json!(statements))
}

async fn apple_app_site_association_handler() -> Json<serde_json::Value> {
    let apps: Vec<String> = if let Ok(app_ids) = std::env::var("APPLE_APP_IDS") {
        app_ids
            .split(',')
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(ToOwned::to_owned)
            .collect()
    } else if let Ok(team_id) = std::env::var("APPLE_TEAM_ID") {
        let team_id = team_id.trim();
        if team_id.is_empty() {
            Vec::new()
        } else {
            vec![format!("{}.com.brensch.schlift", team_id)]
        }
    } else {
        Vec::new()
    };

    Json(serde_json::json!({
        // Universal Links: open the app for join links (schlift.com/?join=…) and
        // leave every other path to the website.
        "applinks": {
            "apps": [],
            "details": [{
                "appIDs": apps.clone(),
                "components": [{
                    "/": "/",
                    "?": { "join": "?*" },
                    "comment": "Open Schlift and join the multiplayer session"
                }]
            }]
        },
        // Passkeys.
        "webcredentials": {
            "apps": apps
        }
    }))
}

/// Admins are granted by username but stored by user id, so the name has to
/// belong to a real account at the moment of the grant.
/// `schlift ledger rewrites-known | rewrites-asked | census | events
/// <account> | small-muscles <copy of a data folder> | switch <copy of a data
/// folder> | verify-rewrite <copy of a data folder>` (`db::ledger::cli`).
async fn ledger_command(
    data_dir: &std::path::Path,
    args: &[String],
) -> Result<(), Box<dyn std::error::Error + Send + Sync>> {
    use db::ledger::cli;
    let args: Vec<&str> = args.iter().map(String::as_str).collect();
    let out = match args.as_slice() {
        ["rewrites-known"] => cli::rewrites_known(),
        ["rewrites-asked"] => cli::rewrites_asked(data_dir).await?,
        ["census"] => cli::census(data_dir)?,
        ["events", account] => {
            let db = ServerDb::new_in_dir(data_dir).await?;
            cli::events(&db, account).await?
        }
        ["small-muscles", copy] => {
            db::ledger::small_muscles::dry_run(std::path::Path::new(copy)).await?
        }
        ["switch", copy] => {
            db::ledger::small_muscles::rehearse(data_dir, std::path::Path::new(copy)).await?
        }
        ["verify-rewrite", copy] => cli::verify_rewrite(std::path::Path::new(copy)).await?,
        _ => return Err(
            "usage: schlift ledger rewrites-known | rewrites-asked | census | events <account> | small-muscles <copy of a data folder> | switch <copy of a data folder> | verify-rewrite <copy of a data folder>"
                .into(),
        ),
    };
    println!("{}", out.trim_end());
    Ok(())
}

async fn admin_command(
    db: &ServerDb,
    args: &[String],
) -> Result<(), Box<dyn std::error::Error + Send + Sync>> {
    let args: Vec<&str> = args.iter().map(String::as_str).collect();
    match args.as_slice() {
        ["add", username] => match db.grant_admin(username).await? {
            Some(user_id) => println!("{username} ({user_id}) is an admin"),
            None => {
                return Err(format!("no user named {username:?}; they must sign up first").into())
            }
        },
        ["remove", username] => {
            if db.revoke_admin(username).await? {
                println!("{username} is no longer an admin");
            } else {
                println!("{username} was not an admin");
            }
        }
        ["list"] => {
            for (username, user_id, granted_at) in db.list_admins().await? {
                println!("{username}\t{user_id}\tgranted_at={granted_at}");
            }
        }
        _ => return Err("usage: schlift admin add <username> | remove <username> | list".into()),
    }
    Ok(())
}
