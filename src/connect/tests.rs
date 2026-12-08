//! Connected apps against a fake Strava and intervals.icu on loopback: the
//! real database, ledger and worker, only the services stood in for.

use std::sync::{Arc, Mutex};
use std::time::Duration;

use axum::extract::{Path, State};
use axum::http::{HeaderMap, StatusCode};
use axum::routing::{get, post, put};
use axum::{Json, Router};
use schlift::workout::v1::ConnectedService;
use schlift_core::events::{Event, Fact, WorkoutEnded, WorkoutStarted};
use serde_json::{json, Value};
use url::Url;

use super::{intervals, strava, Connect, INTERVALS, STRAVA};
use crate::db::ServerDb;
use crate::time::now_ms;

/// What the fake services were asked, in order: "METHOD /path".
#[derive(Clone, Default)]
struct Fake {
    asked: Arc<Mutex<Vec<String>>>,
    /// Each request's authorization header, in order.
    auth: Arc<Mutex<Vec<String>>>,
}

impl Fake {
    fn note(&self, what: &str, headers: &HeaderMap) {
        self.asked.lock().unwrap().push(what.to_string());
        let auth = headers
            .get("authorization")
            .and_then(|h| h.to_str().ok())
            .unwrap_or("")
            .to_string();
        self.auth.lock().unwrap().push(auth);
    }

    fn asked(&self) -> Vec<String> {
        self.asked.lock().unwrap().clone()
    }

    fn count(&self, what: &str) -> usize {
        self.asked().iter().filter(|a| *a == what).count()
    }
}

async fn token(State(f): State<Fake>, headers: HeaderMap, body: String) -> Json<Value> {
    let grant = if body.contains("grant_type=refresh_token") {
        "refresh"
    } else {
        "code"
    };
    f.note(&format!("POST /oauth/token {grant}"), &headers);
    Json(json!({
        "access_token": format!("access-{grant}"),
        "refresh_token": "refresh-1",
        "expires_at": crate::time::now_unix() + 6 * 3600,
        "athlete": {"id": 777, "firstname": "Bren", "lastname": "S"},
    }))
}

async fn uploads(State(f): State<Fake>, headers: HeaderMap, body: String) -> Json<Value> {
    f.note("POST /api/v3/uploads", &headers);
    assert!(body.contains("name=\"data_type\"\r\n\r\ntcx"), "{body}");
    assert!(body.contains("<TrainingCenterDatabase"), "{body}");
    // Not made yet: asked after.
    Json(json!({"id": 55, "activity_id": null, "error": null}))
}

async fn upload_status(State(f): State<Fake>, headers: HeaderMap) -> Json<Value> {
    f.note("GET /api/v3/uploads/55", &headers);
    Json(json!({"id": 55, "activity_id": 4242, "error": null}))
}

async fn activity(
    State(f): State<Fake>,
    Path(id): Path<String>,
    headers: HeaderMap,
    Json(body): Json<Value>,
) -> StatusCode {
    f.note(&format!("PUT /api/v3/activities/{id}"), &headers);
    assert_eq!(body["sport_type"], "WeightTraining");
    StatusCode::OK
}

async fn deauthorize(State(f): State<Fake>, headers: HeaderMap) -> StatusCode {
    f.note("POST /oauth/deauthorize", &headers);
    StatusCode::OK
}

async fn athlete(
    State(f): State<Fake>,
    Path(id): Path<String>,
    headers: HeaderMap,
) -> (StatusCode, Json<Value>) {
    f.note(&format!("GET /api/v1/athlete/{id}"), &headers);
    // The key is "good" (basic auth of API_KEY:good).
    let good = headers
        .get("authorization")
        .is_some_and(|h| h == "Basic QVBJX0tFWTpnb29k");
    if good {
        (StatusCode::OK, Json(json!({"id": id, "name": "Bren"})))
    } else {
        (StatusCode::UNAUTHORIZED, Json(json!({})))
    }
}

async fn intervals_upload(
    State(f): State<Fake>,
    Path(id): Path<String>,
    headers: HeaderMap,
) -> Json<Value> {
    f.note(&format!("POST /api/v1/athlete/{id}/activities"), &headers);
    Json(json!({"id": "i9001"}))
}

async fn intervals_activity(
    State(f): State<Fake>,
    Path(id): Path<String>,
    headers: HeaderMap,
) -> StatusCode {
    f.note(&format!("PUT /api/v1/activity/{id}"), &headers);
    StatusCode::OK
}

async fn fake() -> (Fake, Url) {
    let f = Fake::default();
    let app = Router::new()
        .route("/oauth/token", post(token))
        .route("/oauth/deauthorize", post(deauthorize))
        .route("/api/v3/uploads", post(uploads))
        .route("/api/v3/uploads/55", get(upload_status))
        .route("/api/v3/activities/{id}", put(activity))
        .route("/api/v1/athlete/{id}", get(athlete))
        .route("/api/v1/athlete/{id}/activities", post(intervals_upload))
        .route("/api/v1/activity/{id}", put(intervals_activity))
        .with_state(f.clone());
    let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
    let at = listener.local_addr().unwrap();
    tokio::spawn(async move { axum::serve(listener, app).await.unwrap() });
    (f, Url::parse(&format!("http://{at}")).unwrap())
}

async fn setup() -> (Connect, Fake, String) {
    let dir = std::env::temp_dir().join(format!("lift-connect-test-{}", uuid::Uuid::new_v4()));
    let db = ServerDb::new_in_dir(&dir).await.unwrap();
    let (user, _) = db
        .get_or_create_user_with_auth_session("lifter")
        .await
        .unwrap();
    let (f, base) = fake().await;
    let connect = Connect::new(
        db,
        Some(strava::App {
            client_id: "1".into(),
            client_secret: "secret".into(),
            base: base.clone(),
        }),
        intervals::Api { base },
        "https://schlift.test/",
    );
    (connect, f, user.id)
}

fn db(c: &Connect) -> &ServerDb {
    &c.inner.db
}

/// A workout started and ended `ago_ms` back, written.
async fn train(c: &Connect, user: &str, id: &str, ended_at_ms: i64) {
    let started_at_ms = ended_at_ms - 45 * 60 * 1000;
    let events = vec![
        Event {
            seq: 0,
            id: id.into(),
            at_ms: started_at_ms,
            fact: Fact::WorkoutStarted(WorkoutStarted {
                name: "Push".into(),
                started_at_ms,
                ..Default::default()
            }),
        },
        Event {
            seq: 0,
            id: format!("{id}-end"),
            at_ms: ended_at_ms,
            fact: Fact::WorkoutEnded(WorkoutEnded {
                workout_id: id.into(),
                ended_at_ms,
            }),
        },
    ];
    db(c).buffer_events(user, events, false).await.unwrap();
    db(c).flush().await.unwrap();
}

async fn sign_in_with_strava(c: &Connect, user: &str) {
    let url = Url::parse(&c.start_strava(user).unwrap()).unwrap();
    let pairs: std::collections::HashMap<_, _> = url.query_pairs().into_owned().collect();
    assert_eq!(
        pairs["redirect_uri"],
        "https://schlift.test/api/connect/strava/callback"
    );
    assert_eq!(pairs["scope"], "activity:write,read");
    let name = c
        .strava_back(
            &pairs["state"],
            Some("the-code"),
            Some("read,activity:write"),
        )
        .await
        .unwrap();
    assert_eq!(name, "Bren S");
}

/// Waits for the workout's upload at the service to be recorded.
async fn sent(
    c: &Connect,
    user: &str,
    service: &str,
    workout: &str,
) -> crate::db::connections::Upload {
    for _ in 0..200 {
        let uploads = db(c).uploads(user, service).await.unwrap();
        if let Some(u) = uploads.into_iter().find(|u| u.workout_id == workout) {
            return u;
        }
        tokio::time::sleep(Duration::from_millis(50)).await;
    }
    panic!("{workout} never sent to {service}");
}

#[tokio::test]
async fn a_workout_ended_goes_to_strava_as_weight_training() {
    let (c, f, user) = setup().await;
    sign_in_with_strava(&c, &user).await;
    c.start();
    train(&c, &user, "w1", now_ms()).await;
    let upload = sent(&c, &user, STRAVA, "w1").await;
    assert_eq!(
        (upload.state.as_str(), upload.remote_id.as_str()),
        ("done", "4242")
    );
    assert_eq!(
        f.asked(),
        [
            "POST /oauth/token code",
            "POST /api/v3/uploads",
            "GET /api/v3/uploads/55",
            "PUT /api/v3/activities/4242",
        ]
    );
    assert_eq!(f.auth.lock().unwrap()[1], "Bearer access-code");
    // Listed as connected, as who, and when it last sent.
    let listed = c.list(&user).await.unwrap();
    let strava = &listed[0];
    assert_eq!(strava.service, ConnectedService::Strava as i32);
    assert!(strava.available && strava.connected && !strava.by_key);
    assert_eq!(strava.account_name, "Bren S");
    assert!(strava.last_sent_at_ms > 0);
    assert_eq!(strava.last_error, "");
    // Sent again (the sweep, an event twice): nothing more goes.
    c.send_workout(&user, "w1").await;
    c.sweep().await;
    assert_eq!(f.count("POST /api/v3/uploads"), 1);
}

#[tokio::test]
async fn only_workouts_that_end_after_connecting_are_sent() {
    let (c, f, user) = setup().await;
    train(&c, &user, "before", now_ms() - 60_000).await;
    sign_in_with_strava(&c, &user).await;
    c.sweep().await;
    assert_eq!(f.count("POST /api/v3/uploads"), 0);
    assert!(db(&c).uploads(&user, STRAVA).await.unwrap().is_empty());
}

#[tokio::test]
async fn tokens_about_to_run_out_are_refreshed_first() {
    let (c, f, user) = setup().await;
    sign_in_with_strava(&c, &user).await;
    db(&c)
        .refresh_link(
            &user,
            STRAVA,
            "access-old",
            "refresh-1",
            crate::time::now_unix() + 10,
        )
        .await
        .unwrap();
    train(&c, &user, "w1", now_ms()).await;
    c.send_workout(&user, "w1").await;
    assert_eq!(sent(&c, &user, STRAVA, "w1").await.state, "done");
    let asked = f.asked();
    assert_eq!(asked[1], "POST /oauth/token refresh");
    assert_eq!(asked[2], "POST /api/v3/uploads");
    assert_eq!(f.auth.lock().unwrap()[2], "Bearer access-refresh");
    let link = &db(&c).links(&user).await.unwrap()[0];
    assert_eq!(link.access_token, "access-refresh");
}

#[tokio::test]
async fn a_sign_in_is_good_once_and_needs_upload_allowed() {
    let (c, _f, user) = setup().await;
    let url = Url::parse(&c.start_strava(&user).unwrap()).unwrap();
    let state = url
        .query_pairs()
        .find(|(k, _)| k == "state")
        .unwrap()
        .1
        .to_string();
    // Upload left unticked: not connected.
    assert!(c
        .strava_back(&state, Some("code"), Some("read"))
        .await
        .is_err());
    // The state is spent either way.
    assert!(c
        .strava_back(&state, Some("code"), Some("read,activity:write"))
        .await
        .is_err());
    assert!(c
        .strava_back("made-up", Some("code"), Some("activity:write"))
        .await
        .is_err());
    assert!(db(&c).links(&user).await.unwrap().is_empty());
}

#[tokio::test]
async fn disconnecting_strava_lets_go_there_too() {
    let (c, f, user) = setup().await;
    sign_in_with_strava(&c, &user).await;
    c.disconnect(&user, STRAVA).await.unwrap();
    assert_eq!(f.count("POST /oauth/deauthorize"), 1);
    assert!(db(&c).links(&user).await.unwrap().is_empty());
    assert!(!c.list(&user).await.unwrap()[0].connected);
}

#[tokio::test]
async fn intervals_takes_a_good_key_and_gets_each_workout() {
    let (c, f, user) = setup().await;
    assert!(c.connect_intervals(&user, "i123", "bad").await.is_err());
    assert!(c
        .connect_intervals(&user, "../admin", "good")
        .await
        .is_err());
    let connection = c
        .connect_intervals(&user, " i123 ", " good ")
        .await
        .unwrap();
    assert!(connection.connected && connection.by_key);
    assert_eq!(connection.account_name, "Bren");
    train(&c, &user, "w1", now_ms()).await;
    c.send_workout(&user, "w1").await;
    let upload = sent(&c, &user, INTERVALS, "w1").await;
    assert_eq!(
        (upload.state.as_str(), upload.remote_id.as_str()),
        ("done", "i9001")
    );
    assert_eq!(
        f.asked()[2..],
        [
            "POST /api/v1/athlete/i123/activities",
            "PUT /api/v1/activity/i9001"
        ]
    );
    assert_eq!(f.auth.lock().unwrap()[2], "Basic QVBJX0tFWTpnb29k");
}

#[tokio::test]
async fn a_service_down_is_tried_again_later_and_said() {
    let (c, _f, user) = setup().await;
    // Nothing listens here.
    let gone = Connect::new(
        db(&c).clone(),
        None,
        intervals::Api {
            base: Url::parse("http://127.0.0.1:9").unwrap(),
        },
        "https://schlift.test",
    );
    db(&c)
        .save_link(&crate::db::Link {
            user_id: user.clone(),
            service: INTERVALS.into(),
            athlete_id: "i1".into(),
            athlete_name: String::new(),
            access_token: "good".into(),
            refresh_token: String::new(),
            expires_at: 0,
            connected_at_ms: 0,
        })
        .await
        .unwrap();
    train(&c, &user, "w1", now_ms()).await;
    gone.send_workout(&user, "w1").await;
    let upload = sent(&c, &user, INTERVALS, "w1").await;
    assert_eq!((upload.state.as_str(), upload.attempts), ("failed", 1));
    // Not again straight away.
    gone.send_workout(&user, "w1").await;
    assert_eq!(sent(&c, &user, INTERVALS, "w1").await.attempts, 1);
    let listed = gone.list(&user).await.unwrap();
    assert!(!listed[0].available, "Strava isn't set up here");
    assert!(
        listed[1].last_error.starts_with("connecting"),
        "{}",
        listed[1].last_error
    );
}

#[test]
fn failures_wait_longer_each_time_then_stop() {
    let now = now_ms();
    assert!(!super::due_again(1, now));
    assert!(super::due_again(1, now - 5 * 60 * 1000));
    assert!(!super::due_again(2, now - 5 * 60 * 1000));
    assert!(super::due_again(2, now - 10 * 60 * 1000));
    assert!(!super::due_again(super::MAX_ATTEMPTS, 0));
}

#[test]
fn the_landing_page_says_what_happened_safely() {
    let page = super::landing_page(&Ok("<b>".into()));
    assert!(page.contains("Strava is connected") && page.contains("&lt;b&gt;"));
    let page = super::landing_page(&Err("ran out".into()));
    assert!(page.contains("Strava isn't connected") && page.contains("ran out"));
}
