//! Connected apps: each workout a person finishes, sent on to the training
//! apps they connected (Strava, intervals.icu) by the server, with nothing
//! for them to do. A workout is sent when the ledger writes its end
//! (`Topic::Finished`); a sweep every few minutes sends what that missed
//! (a restart, a service that was down) and tries failures again, a few
//! times, further apart each time. What was sent is kept
//! (`connection_uploads`), so nothing goes twice; only workouts that end
//! after a service is connected go at all.

pub mod http;
pub mod intervals;
pub mod strava;

use std::collections::{HashMap, HashSet};
use std::sync::{Arc, Mutex};
use std::time::Duration;

use schlift::workout::v1::{ConnectedService, Connection};
use schlift_core::activity::Activity;
use schlift_core::api::View;
use schlift_core::pb::WorkoutHeartRatePoint;

use crate::db::{Change, Link, ServerDb, Topic};
use crate::time::now_ms;

pub const STRAVA: &str = "strava";
pub const INTERVALS: &str = "intervals";

/// Tries at sending one workout before it's left alone.
const MAX_ATTEMPTS: i64 = 5;
/// How often the sweep runs.
const SWEEP_EVERY: Duration = Duration::from_secs(10 * 60);
/// How far back the sweep looks for workouts not sent.
const LOOKBACK_MS: i64 = 7 * 24 * 60 * 60 * 1000;
/// How long a sign-in at a service may take, start to back.
const SIGN_IN_MS: i64 = 15 * 60 * 1000;

/// A workout sent: its id at the service.
pub struct Sent {
    pub remote_id: String,
}

impl Sent {
    /// The service no longer takes the link's tokens.
    pub const UNAUTHORIZED: &'static str = "unauthorized";

    pub fn new(remote_id: String) -> Self {
        Self { remote_id }
    }
}

pub fn service_name(service: ConnectedService) -> Option<&'static str> {
    match service {
        ConnectedService::Strava => Some(STRAVA),
        ConnectedService::Intervals => Some(INTERVALS),
        ConnectedService::Unspecified => None,
    }
}

#[derive(Clone)]
pub struct Connect {
    inner: Arc<Inner>,
}

struct Inner {
    db: ServerDb,
    http: http::Http,
    strava: Option<strava::App>,
    intervals: intervals::Api,
    /// Where people come back to from a service's sign-in.
    origin: String,
    /// Sign-ins under way: their state, whose, and until when.
    signing_in: Mutex<HashMap<String, (String, i64)>>,
    /// One send at a time: an event and the sweep never send one workout
    /// twice.
    sending: tokio::sync::Mutex<()>,
}

impl Connect {
    pub fn from_env(db: ServerDb) -> Self {
        let origin = std::env::var("PUBLIC_ORIGIN")
            .or_else(|_| std::env::var("WEBAUTHN_RP_ORIGIN"))
            .unwrap_or_else(|_| "http://localhost:50051".to_string());
        Self::new(
            db,
            strava::App::from_env(),
            intervals::Api::from_env(),
            &origin,
        )
    }

    pub fn new(
        db: ServerDb,
        strava: Option<strava::App>,
        intervals: intervals::Api,
        origin: &str,
    ) -> Self {
        Self {
            inner: Arc::new(Inner {
                db,
                http: http::Http::new(),
                strava,
                intervals,
                origin: origin.trim_end_matches('/').to_string(),
                signing_in: Mutex::default(),
                sending: tokio::sync::Mutex::new(()),
            }),
        }
    }

    /// Send workouts as they're written, and sweep up what that misses.
    pub fn start(&self) {
        let me = self.clone();
        let mut finished = self.inner.db.watch(Topic::Finished);
        tokio::spawn(async move {
            let mut sweep = tokio::time::interval(SWEEP_EVERY);
            loop {
                tokio::select! {
                    change = finished.recv() => match change {
                        Ok(Change::Finished { user_id, workout_id }) => {
                            me.send_workout(&user_id, &workout_id).await;
                        }
                        Ok(_) => {}
                        Err(tokio::sync::broadcast::error::RecvError::Lagged(_)) => me.sweep().await,
                        Err(tokio::sync::broadcast::error::RecvError::Closed) => break,
                    },
                    _ = sweep.tick() => me.sweep().await,
                }
            }
        });
    }

    // ─── What the app asks ────────────────────────────────────────────

    /// Every service, connected or not, as the app lists them.
    pub async fn list(&self, user_id: &str) -> Result<Vec<Connection>, String> {
        let db = &self.inner.db;
        let links = db.links(user_id).await.map_err(|e| e.to_string())?;
        let mut out = Vec::new();
        for (service, name, available) in [
            (
                ConnectedService::Strava,
                STRAVA,
                self.inner.strava.is_some(),
            ),
            (ConnectedService::Intervals, INTERVALS, true),
        ] {
            let mut connection = Connection {
                service: service as i32,
                available,
                by_key: name == INTERVALS,
                ..Default::default()
            };
            if let Some(link) = links.iter().find(|l| l.service == name) {
                connection.connected = true;
                connection.account_name = if link.athlete_name.is_empty() {
                    link.athlete_id.clone()
                } else {
                    link.athlete_name.clone()
                };
                connection.connected_at_ms = link.connected_at_ms;
                let uploads = db.uploads(user_id, name).await.map_err(|e| e.to_string())?;
                connection.last_sent_at_ms = uploads
                    .iter()
                    .filter(|u| u.state == "done")
                    .map(|u| u.updated_at_ms)
                    .max()
                    .unwrap_or(0);
                if let Some(last) = uploads.first().filter(|u| u.state == "failed") {
                    connection.last_error = last.error.clone();
                }
            }
            out.push(connection);
        }
        Ok(out)
    }

    /// Where to sign in with Strava, to connect it.
    pub fn start_strava(&self, user_id: &str) -> Result<String, String> {
        let app = self
            .inner
            .strava
            .as_ref()
            .ok_or("Strava isn't set up on this server")?;
        let state = uuid::Uuid::new_v4().simple().to_string();
        let now = now_ms();
        let mut signing_in = self
            .inner
            .signing_in
            .lock()
            .unwrap_or_else(|e| e.into_inner());
        signing_in.retain(|_, (_, until)| *until > now);
        signing_in.insert(state.clone(), (user_id.to_string(), now + SIGN_IN_MS));
        Ok(app.authorize_url(&self.redirect(), &state))
    }

    fn redirect(&self) -> String {
        format!("{}/api/connect/strava/callback", self.inner.origin)
    }

    /// Strava sent the person back: connected, or why not.
    pub async fn strava_back(
        &self,
        state: &str,
        code: Option<&str>,
        scope: Option<&str>,
    ) -> Result<String, String> {
        let user_id = {
            let mut signing_in = self
                .inner
                .signing_in
                .lock()
                .unwrap_or_else(|e| e.into_inner());
            match signing_in.remove(state) {
                Some((user, until)) if until > now_ms() => user,
                _ => return Err("That sign-in ran out. Start again from Schlift.".to_string()),
            }
        };
        let code = code.ok_or("Strava wasn't allowed. Nothing was connected.")?;
        if !scope
            .unwrap_or("")
            .split(',')
            .any(|s| s == "activity:write")
        {
            return Err(
                "Schlift needs to upload activities to connect. Start again and leave that ticked."
                    .to_string(),
            );
        }
        let app = self
            .inner
            .strava
            .as_ref()
            .ok_or("Strava isn't set up on this server")?;
        let tokens = app.exchange(&self.inner.http, code).await?;
        let name = tokens.athlete_name.clone();
        self.inner
            .db
            .save_link(&Link {
                user_id: user_id.clone(),
                service: STRAVA.to_string(),
                athlete_id: tokens.athlete_id,
                athlete_name: tokens.athlete_name,
                access_token: tokens.access_token,
                refresh_token: tokens.refresh_token,
                expires_at: tokens.expires_at,
                connected_at_ms: now_ms(),
            })
            .await
            .map_err(|e| e.to_string())?;
        tracing::info!(%user_id, "Strava connected");
        Ok(name)
    }

    /// intervals.icu, connected with an athlete id and key once they're
    /// found good.
    pub async fn connect_intervals(
        &self,
        user_id: &str,
        athlete_id: &str,
        key: &str,
    ) -> Result<Connection, String> {
        let athlete_id = athlete_id.trim();
        let key = key.trim();
        let name = self
            .inner
            .intervals
            .check(&self.inner.http, athlete_id, key)
            .await?;
        self.inner
            .db
            .save_link(&Link {
                user_id: user_id.to_string(),
                service: INTERVALS.to_string(),
                athlete_id: athlete_id.to_string(),
                athlete_name: name,
                access_token: key.to_string(),
                refresh_token: String::new(),
                expires_at: 0,
                connected_at_ms: now_ms(),
            })
            .await
            .map_err(|e| e.to_string())?;
        tracing::info!(%user_id, "intervals.icu connected");
        self.list(user_id)
            .await?
            .into_iter()
            .find(|c| c.service == ConnectedService::Intervals as i32)
            .ok_or_else(|| "not listed".to_string())
    }

    /// Nothing more sent there; Strava told Schlift may no longer use it.
    pub async fn disconnect(&self, user_id: &str, service: &str) -> Result<(), String> {
        let links = self
            .inner
            .db
            .links(user_id)
            .await
            .map_err(|e| e.to_string())?;
        if let Some(link) = links.iter().find(|l| l.service == service) {
            self.let_go(link).await;
        }
        self.inner
            .db
            .delete_link(user_id, service)
            .await
            .map_err(|e| e.to_string())
    }

    /// Every service told to let go, for an account being deleted (its rows
    /// go with it).
    pub async fn let_go_all(&self, user_id: &str) {
        if let Ok(links) = self.inner.db.links(user_id).await {
            for link in &links {
                self.let_go(link).await;
            }
        }
    }

    async fn let_go(&self, link: &Link) {
        if link.service == STRAVA {
            if let Some(app) = &self.inner.strava {
                if let Err(error) = app.deauthorize(&self.inner.http, &link.access_token).await {
                    tracing::warn!(user_id = %link.user_id, %error, "Strava: not deauthorized");
                }
            }
        }
    }

    // ─── Sending ──────────────────────────────────────────────────────

    /// One workout, to each service the person connected that hasn't it.
    pub async fn send_workout(&self, user_id: &str, workout_id: &str) {
        let Ok(links) = self.inner.db.links(user_id).await else {
            return;
        };
        if links.is_empty() {
            return;
        }
        let _one = self.inner.sending.lock().await;
        let Some(activity) = self.activity(user_id, workout_id).await else {
            return;
        };
        for link in links {
            if activity.ended_at_ms < link.connected_at_ms {
                continue;
            }
            let tried = self
                .inner
                .db
                .uploads(user_id, &link.service)
                .await
                .unwrap_or_default()
                .into_iter()
                .find(|u| u.workout_id == workout_id);
            if let Some(tried) = &tried {
                if tried.state == "done" || !due_again(tried.attempts, tried.updated_at_ms) {
                    continue;
                }
            }
            self.send_one(link, &activity).await;
        }
    }

    /// The workouts of the last week no service has yet, sent.
    pub async fn sweep(&self) {
        let Ok(links) = self.inner.db.all_links().await else {
            return;
        };
        let users: HashSet<String> = links.iter().map(|l| l.user_id.clone()).collect();
        for user_id in users {
            let since = now_ms() - LOOKBACK_MS;
            let finished = self
                .inner
                .db
                .read_account(&user_id, move |account| {
                    View::new(account, now_ms())
                        .finished()
                        .into_iter()
                        .filter(|r| r.workout.ended_at_ms >= since)
                        .map(|r| r.workout.id.clone())
                        .collect::<Vec<_>>()
                })
                .await
                .unwrap_or_default();
            for workout_id in finished {
                self.send_workout(&user_id, &workout_id).await;
            }
        }
    }

    async fn activity(&self, user_id: &str, workout_id: &str) -> Option<Activity> {
        let heart_rate: Vec<WorkoutHeartRatePoint> = self
            .inner
            .db
            .workout_heart_rate(user_id, workout_id)
            .await
            .ok()
            .flatten()
            .map(|b| {
                b.t_ms
                    .iter()
                    .zip(&b.bpm)
                    .map(|(&sampled_at_ms, &bpm)| WorkoutHeartRatePoint {
                        sampled_at_ms,
                        bpm: f32::from(bpm),
                    })
                    .collect()
            })
            .unwrap_or_default();
        let workout_id = workout_id.to_string();
        self.inner
            .db
            .read_account(user_id, move |account| {
                View::new(account, now_ms())
                    .activity(&workout_id, &heart_rate)
                    .ok()
            })
            .await
            .ok()
            .flatten()
    }

    async fn send_one(&self, link: Link, activity: &Activity) {
        let result = match link.service.as_str() {
            STRAVA => self.send_strava(link.clone(), activity).await,
            INTERVALS => {
                self.inner
                    .intervals
                    .upload(
                        &self.inner.http,
                        &link.athlete_id,
                        &link.access_token,
                        activity,
                    )
                    .await
            }
            _ => return,
        };
        let db = &self.inner.db;
        let recorded = match &result {
            Ok(sent) => {
                tracing::info!(user_id = %link.user_id, service = %link.service,
                    workout_id = %activity.workout_id, remote_id = %sent.remote_id, "sent");
                db.record_upload(
                    &link.user_id,
                    &link.service,
                    &activity.workout_id,
                    Ok(&sent.remote_id),
                )
                .await
            }
            Err(error) => {
                tracing::warn!(user_id = %link.user_id, service = %link.service,
                    workout_id = %activity.workout_id, %error, "not sent");
                let shown = if error == Sent::UNAUTHORIZED {
                    "The connection was lost. Disconnect and connect again."
                } else {
                    error.as_str()
                };
                db.record_upload(
                    &link.user_id,
                    &link.service,
                    &activity.workout_id,
                    Err(shown),
                )
                .await
            }
        };
        if let Err(error) = recorded {
            tracing::error!(%error, "connect: not recorded");
        }
    }

    /// To Strava, with tokens fresh: refreshed first when they're about to
    /// run out, and once more if Strava turns them away.
    async fn send_strava(&self, mut link: Link, activity: &Activity) -> Result<Sent, String> {
        let app = self
            .inner
            .strava
            .as_ref()
            .ok_or("Strava isn't set up on this server")?;
        if link.expires_at > 0 && link.expires_at < crate::time::now_unix() + 120 {
            link = self.refresh(app, link).await?;
        }
        match app
            .upload(&self.inner.http, &link.access_token, activity)
            .await
        {
            Err(error) if error == Sent::UNAUTHORIZED => {
                let link = self.refresh(app, link).await?;
                app.upload(&self.inner.http, &link.access_token, activity)
                    .await
            }
            result => result,
        }
    }

    async fn refresh(&self, app: &strava::App, mut link: Link) -> Result<Link, String> {
        let tokens = app
            .refresh(&self.inner.http, &link.refresh_token)
            .await
            .map_err(|_| Sent::UNAUTHORIZED.to_string())?;
        self.inner
            .db
            .refresh_link(
                &link.user_id,
                &link.service,
                &tokens.access_token,
                &tokens.refresh_token,
                tokens.expires_at,
            )
            .await
            .map_err(|e| e.to_string())?;
        link.access_token = tokens.access_token;
        link.refresh_token = tokens.refresh_token;
        link.expires_at = tokens.expires_at;
        Ok(link)
    }
}

/// Every service told to let go of a person, for their account being
/// deleted (the links go with it), however this server was started.
pub async fn let_go_everywhere(db: &ServerDb, user_id: &str) {
    Connect::from_env(db.clone()).let_go_all(user_id).await;
}

/// Whether a failed workout is tried again yet: up to [MAX_ATTEMPTS],
/// waiting 5, 10, 20, 40 minutes between.
fn due_again(attempts: i64, last_ms: i64) -> bool {
    if attempts >= MAX_ATTEMPTS {
        return false;
    }
    let wait_ms = 5 * 60 * 1000 * (1_i64 << (attempts - 1).clamp(0, 10));
    now_ms() - last_ms >= wait_ms
}

/// Where Strava sends people back after they sign in.
pub fn router(connect: Connect) -> axum::Router {
    axum::Router::new()
        .route(
            "/api/connect/strava/callback",
            axum::routing::get(strava_callback),
        )
        .with_state(connect)
}

#[derive(serde::Deserialize)]
struct Back {
    #[serde(default)]
    state: String,
    code: Option<String>,
    scope: Option<String>,
}

async fn strava_callback(
    axum::extract::State(connect): axum::extract::State<Connect>,
    axum::extract::Query(back): axum::extract::Query<Back>,
) -> axum::response::Html<String> {
    let result = connect
        .strava_back(&back.state, back.code.as_deref(), back.scope.as_deref())
        .await;
    if let Err(error) = &result {
        tracing::warn!(%error, "Strava: not connected");
    }
    axum::response::Html(landing_page(&result))
}

/// The page a person lands on back from a service's sign-in.
pub fn landing_page(result: &Result<String, String>) -> String {
    let (title, body) = match result {
        Ok(name) if !name.is_empty() => (
            "Strava is connected",
            format!(
                "Your workouts will go to {} on Strava as you finish them. You can go back to Schlift.",
                escape(name)
            ),
        ),
        Ok(_) => (
            "Strava is connected",
            "Your workouts will go to Strava as you finish them. You can go back to Schlift."
                .to_string(),
        ),
        Err(error) => ("Strava isn't connected", escape(error)),
    };
    format!(
        "<!DOCTYPE html><html lang=\"en\"><head><meta charset=\"utf-8\">\
         <meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">\
         <title>{title}</title><style>\
         body{{margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;\
         background:#dbdad2;color:#111;font-family:system-ui,sans-serif}}\
         main{{max-width:420px;padding:32px}}\
         .mark{{font-family:ui-monospace,monospace;font-size:22px}}\
         h1{{font-size:28px;margin:16px 0 8px}}p{{color:#4a4a44;line-height:1.5}}\
         </style></head><body><main><div class=\"mark\">SCHLIFT</div>\
         <h1>{title}</h1><p>{body}</p></main></body></html>"
    )
}

fn escape(s: &str) -> String {
    s.replace('&', "&amp;")
        .replace('<', "&lt;")
        .replace('>', "&gt;")
        .replace('"', "&quot;")
}

#[cfg(test)]
mod tests;
