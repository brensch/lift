use super::*;
use crate::db::MAX_FEEDBACK_CHARS;
use axum::body::Body;
use axum::http::Request;
use http_body_util::BodyExt;
use schlift_core::pb::ConnectRequest;
use tower::ServiceExt;

mod asking;
mod connecting;
mod friends;
mod from_now_on;
mod muscles;
mod programmes;
mod streams;
mod workouts;

const VERIFIER: &str = "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk";
const REDIRECT: &str = "https://claude.ai/api/mcp/auth_callback";

/// Metadata documents served from a table, not the network.
struct Documents(std::sync::Mutex<std::collections::HashMap<String, Value>>);

#[tonic::async_trait]
impl cimd::Fetch for Documents {
    async fn get(&self, url: &url::Url) -> Result<Vec<u8>, String> {
        let docs = self.0.lock().unwrap();
        docs.get(url.as_str())
            .map(|d| d.to_string().into_bytes())
            .ok_or_else(|| "404".to_string())
    }
}

/// Someone signs up, and is told how their sets are counted.
async fn joins(db: &ServerDb, id: &str, name: &str) {
    db.create_user_with_id(id, name).await.unwrap();
    db.begin_account(id).await;
}

async fn mcp() -> Mcp {
    mcp_serving(json!({})).await
}

/// A server whose metadata document fetches read `documents` (URL → JSON).
async fn mcp_serving(documents: Value) -> Mcp {
    let dir = std::env::temp_dir().join(format!("lift-mcp-{}", uuid::Uuid::new_v4()));
    let db = ServerDb::new_in_dir(&dir).await.unwrap();
    joins(&db, "u1", "Lyss").await;
    let documents = documents
        .as_object()
        .unwrap()
        .iter()
        .map(|(k, v)| (k.clone(), v.clone()))
        .collect();
    Mcp {
        small_muscles: crate::server::small_muscles(),
        db,
        set_options: true,
        origin: "https://schlift.test".into(),
        registrations: std::sync::Arc::new(crate::rate::Limiter::new(
            1000,
            std::time::Duration::from_secs(1),
        )),
        proposals: std::sync::Arc::new(crate::rate::Limiter::new(
            super::PROPOSALS_BURST,
            std::time::Duration::from_secs(180),
        )),
        calls: std::sync::Arc::new(crate::rate::Limiter::new(
            super::CALLS_BURST,
            std::time::Duration::from_secs(3600),
        )),
        simulations: std::sync::Arc::new(crate::rate::Limiter::new(
            super::SIMULATIONS_BURST,
            std::time::Duration::from_secs(3600),
        )),
        connects: std::sync::Arc::new(crate::rate::Limiter::new(
            super::CONNECTS_BURST,
            std::time::Duration::from_secs(3600),
        )),
        simulating: std::sync::Arc::new(tokio::sync::Semaphore::new(2)),
        cimd: std::sync::Arc::new(cimd::Cimd::new(std::sync::Arc::new(Documents(
            std::sync::Mutex::new(documents),
        )))),
        drafts: Default::default(),
        live: Default::default(),
    }
}

async fn send(mcp: &Mcp, request: Request<Body>) -> (StatusCode, HeaderMap, Value) {
    let response = router(mcp.clone()).oneshot(request).await.unwrap();
    let status = response.status();
    let headers = response.headers().clone();
    let bytes = response.into_body().collect().await.unwrap().to_bytes();
    let body = serde_json::from_slice(&bytes).unwrap_or(Value::Null);
    (status, headers, body)
}

fn post_json(uri: &str, token: Option<&str>, body: Value) -> Request<Body> {
    let mut request = Request::post(uri).header(header::CONTENT_TYPE, "application/json");
    if let Some(token) = token {
        request = request.header(header::AUTHORIZATION, format!("Bearer {token}"));
    }
    request.body(Body::from(body.to_string())).unwrap()
}

fn post_form(uri: &str, form: &[(&str, &str)]) -> Request<Body> {
    let body = url::form_urlencoded::Serializer::new(String::new())
        .extend_pairs(form)
        .finish();
    Request::post(uri)
        .header(header::CONTENT_TYPE, "application/x-www-form-urlencoded")
        .body(Body::from(body))
        .unwrap()
}

fn rpc(method: &str, params: Value) -> Value {
    json!({ "jsonrpc": "2.0", "id": 1, "method": method, "params": params })
}

/// The tool's result as the structured value it wrote.
fn structured(reply: &Value) -> &Value {
    &reply["result"]["structuredContent"]
}

/// A tool called as the server calls it, for the person "u1" by Claude:
/// for their own account (`user: "me"`) unless the arguments say whose.
async fn tool(mcp: &Mcp, name: &str, arguments: Value) -> Result<Value, String> {
    tool_as(mcp, "u1", name, arguments).await
}

/// A tool called by `caller`'s assistant, Claude; `user: "me"` when the
/// arguments don't say whose (and the tool takes it).
async fn tool_as(
    mcp: &Mcp,
    caller: &str,
    name: &str,
    mut arguments: Value,
) -> Result<Value, String> {
    if !["read_guide", "send_feedback"].contains(&name) && arguments.get("user").is_none() {
        arguments["user"] = json!("me");
    }
    match tools::call(mcp, caller, "Claude", name, &arguments).await {
        Ok(v) => Ok(v["structuredContent"].clone()),
        Err(tools::Failure::Tool(m)) => Err(m),
        Err(tools::Failure::Server(m)) => panic!("server failure: {m}"),
        Err(tools::Failure::Unknown) => panic!("no tool {name}"),
    }
}

fn change_id(sent: &Value) -> &str {
    sent["change_id"]
        .as_str()
        .unwrap_or_else(|| panic!("{sent}"))
}

/// A change `caller`'s assistant makes to `caller`'s own account, accepted
/// on their phone: what the assistant was told when it sent it.
async fn accepted_as(mcp: &Mcp, caller: &str, name: &str, arguments: Value) -> Value {
    let sent = tool_as(mcp, caller, name, arguments)
        .await
        .unwrap_or_else(|why| panic!("{name}: {why}"));
    assert_eq!(sent["status"], "waiting", "{name}: {sent}");
    let problem = answer(mcp, caller, change_id(&sent), true).await;
    assert_eq!(problem, "", "{name}");
    sent
}

/// [`accepted_as`] the person "u1".
async fn accepted(mcp: &Mcp, name: &str, arguments: Value) -> Value {
    accepted_as(mcp, "u1", name, arguments).await
}

/// The person's newest workout, as get_history gives it.
async fn newest_workout(mcp: &Mcp) -> Value {
    let history = tool(mcp, "get_history", json!({ "limit": 1 }))
        .await
        .unwrap();
    history["workouts"][0].clone()
}

/// edit_workout's `changes` to the workout under way, accepted: the
/// workout after them.
async fn edited(mcp: &Mcp, changes: Value) -> Value {
    accepted(mcp, "edit_workout", json!({ "changes": changes })).await;
    newest_workout(mcp).await
}

// ── The live stream ──

/// An access token for the person, from a grant made the way consent makes
/// one.
async fn grant(mcp: &Mcp, user_id: &str) -> String {
    let client = mcp
        .db
        .register_assistant("Claude", &[REDIRECT.into()])
        .await
        .unwrap();
    mcp.db
        .grant_assistant(&crate::db::Consent {
            user_id: user_id.into(),
            client_id: client.client_id,
            redirect_uri: REDIRECT.into(),
            code_challenge: pkce_challenge(VERIFIER),
            scope: SCOPE.into(),
        })
        .await
        .unwrap()
        .access_token
}

/// The phone, mid-workout: a squat and bench workout started and the first
/// set done, sent as the phone sends them (not written yet).
async fn training(mcp: &Mcp) -> String {
    training_for(mcp, "u1").await
}

/// A workout under way for `user`, as `training` makes for "u1".
async fn training_for(mcp: &Mcp, user: &str) -> String {
    use schlift_core::pb::{workout_mutation::Mutation, *};
    let mut account = mcp.db.read_account(user, Clone::clone).await.unwrap();
    let at = crate::time::now_ms();
    // Lifts they know their weights for: straight sets, no ramp.
    for (exercise, weight) in [("squat", 225.0), ("bench_press", 165.0)] {
        let mut call =
            schlift_core::api::Call::new(&mut account, at - 1, format!("known-{exercise}"));
        call.set_override(SetOverrideRequest {
            exercise: exercise.into(),
            weight,
            reps: 5,
            sets: Some(3),
        })
        .unwrap();
        let events = std::mem::take(&mut call.events);
        mcp.db.buffer_events(user, events, true).await.unwrap();
    }
    let mut call = schlift_core::api::Call::new(&mut account, at, "phone-start");
    let started = call
        .start_workout(StartWorkoutRequest {
            exercises: vec!["squat".into(), "bench_press".into()],
            ..Default::default()
        })
        .unwrap();
    let set = started.next_up_set.clone().unwrap();
    call.append_workout_mutations(AppendWorkoutMutationsRequest {
        mutations: vec![WorkoutMutation {
            mutation: Some(Mutation::CompleteSet(CompleteSetRequest {
                workout_id: started.id.clone(),
                proposed_set_id: set.id,
                actual_reps: 5,
                actual_weight: 45.0,
                completed_at_ms: at,
            })),
        }],
    })
    .unwrap();
    let events = std::mem::take(&mut call.events);
    mcp.db.buffer_events(user, events, true).await.unwrap();
    started.id
}

// ── Acting for someone else (docs/plans/act-for.md) ──

/// "u2" (Sam) and "u1" (Lyss) are friends.
async fn with_sam(mcp: &Mcp) {
    joins(&mcp.db, "u2", "Sam").await;
    mcp.db.befriend("u2", "u1").await.unwrap();
}

/// A finished workout of `user`'s: its id.
async fn finished_for(mcp: &Mcp, user: &str) -> String {
    use schlift_core::pb::*;
    let mut account = mcp.db.read_account(user, Clone::clone).await.unwrap();
    let at = crate::time::now_ms() - 3_600_000;
    let mut call = schlift_core::api::Call::new(&mut account, at, "done-start");
    let started = call
        .start_workout(StartWorkoutRequest {
            exercises: vec!["squat".into()],
            ..Default::default()
        })
        .unwrap();
    // A set done: an empty workout isn't kept.
    let set = started.next_up_set.clone().unwrap();
    call.append_workout_mutations(AppendWorkoutMutationsRequest {
        mutations: vec![WorkoutMutation {
            mutation: Some(workout_mutation::Mutation::CompleteSet(
                CompleteSetRequest {
                    workout_id: started.id.clone(),
                    proposed_set_id: set.id,
                    actual_reps: 5,
                    actual_weight: 45.0,
                    completed_at_ms: at + 30_000,
                },
            )),
        }],
    })
    .unwrap();
    call.end_workout(EndWorkoutRequest {
        workout_id: started.id.clone(),
        ended_at_ms: at + 60_000,
        rating: None,
    })
    .unwrap();
    let events = std::mem::take(&mut call.events);
    mcp.db.buffer_events(user, events, true).await.unwrap();
    // Ended, the account is written: settled before it is read.
    mcp.db.flush().await.unwrap();
    started.id
}

/// Answer a waiting change on `owner`'s account, as their phone would: the
/// problem, if accepting it no longer applies.
async fn answer(mcp: &Mcp, owner: &str, change_id: &str, accept: bool) -> String {
    let mut account = mcp.db.read_account(owner, Clone::clone).await.unwrap();
    let mut call = schlift_core::api::Call::new(
        &mut account,
        crate::time::now_ms(),
        uuid::Uuid::new_v4().to_string(),
    );
    let answered = call
        .answer_change(schlift_core::pb::AnswerChangeRequest {
            change_id: change_id.into(),
            accept,
            ..Default::default()
        })
        .unwrap();
    let events = std::mem::take(&mut call.events);
    mcp.db.buffer_events(owner, events, true).await.unwrap();
    answered.problem
}

async fn read_changes(mcp: &Mcp, user: &str) -> Vec<schlift_core::account::Change> {
    mcp.db
        .read_account(user, |a| a.changes.clone())
        .await
        .unwrap()
}

/// The tools' source: `tools.rs` and every file of `tools/`.
fn tools_source() -> Vec<(String, String)> {
    let mcp = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("src/mcp");
    let mut files = vec![mcp.join("tools.rs")];
    files.extend(
        std::fs::read_dir(mcp.join("tools"))
            .unwrap()
            .map(|f| f.unwrap().path()),
    );
    files
        .iter()
        .map(|f| (f.display().to_string(), std::fs::read_to_string(f).unwrap()))
        .collect()
}

/// Only the owner's phone answers a change: no tool does, and the only
/// answer the server records is a withdrawal (in the core's
/// `withdraw_changes`, on revoking or unfriending).
#[test]
fn no_tool_answers_a_change() {
    let others = [
        ("people.rs", include_str!("people.rs")),
        ("live.rs", include_str!("live.rs")),
        ("mod.rs", include_str!("mod.rs")),
        ("../db/session.rs", include_str!("../db/session.rs")),
    ]
    .map(|(file, source)| (file.to_string(), source.to_string()));
    for (file, source) in tools_source().into_iter().chain(others) {
        assert!(!source.contains("answer_change"), "{file}");
        assert!(!source.contains("ChangeAnswered {"), "{file}");
    }
}

/// Every handler reads and writes the account the call's `user` names:
/// none takes the caller's id for one.
#[test]
fn no_handler_picks_an_account_by_the_callers_id() {
    let people = (
        "people.rs".to_string(),
        include_str!("people.rs").to_string(),
    );
    for (file, source) in tools_source().into_iter().chain([people]) {
        for call in [".read_account(", ".push_events("] {
            for (at, _) in source.match_indices(call) {
                let argument: String = source[at + call.len()..]
                    .trim_start()
                    .chars()
                    .take_while(|c| *c != ',')
                    .collect();
                assert!(
                    matches!(
                        argument.as_str(),
                        "&user.id" | "&from.id" | "&self.owner.id"
                    ),
                    "{file}: {call}{argument}: an account by anything but a resolved user"
                );
            }
        }
    }
}

/// A workout sent from the app.
fn sent_workout(from: &str, name: &str, note: &str) -> schlift_core::events::ChangeProposed {
    use schlift_core::program::{edit, Program, ProgramRef};
    let edits = vec![
        json!({ "set": "workouts[sent]", "value": { "name": "Sent", "exercises": ["squat"] } }),
    ];
    let doc = edit::apply(&Program::builtin(), &edits).unwrap();
    schlift_core::events::ChangeProposed {
        ops: vec![schlift_core::events::ChangeOp::SetProgram {
            program: ProgramRef::new(Program::parse(&doc.to_string()).unwrap()),
            edits,
            note: String::new(),
        }],
        note: note.into(),
        title: "Legs".into(),
        from: format!("person:{from}"),
        from_name: name.into(),
        ..Default::default()
    }
}
