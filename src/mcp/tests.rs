use super::*;
use crate::db::MAX_FEEDBACK_CHARS;
use axum::body::Body;
use axum::http::Request;
use http_body_util::BodyExt;
use schlift_core::pb::ConnectRequest;
use tower::ServiceExt;

mod asking;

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

async fn mcp() -> Mcp {
    mcp_serving(json!({})).await
}

/// A server whose metadata document fetches read `documents` (URL → JSON).
async fn mcp_serving(documents: Value) -> Mcp {
    let dir = std::env::temp_dir().join(format!("lift-mcp-{}", uuid::Uuid::new_v4()));
    let db = ServerDb::new_in_dir(&dir).await.unwrap();
    db.create_user_with_id("u1", "Lyss").await.unwrap();
    let documents = documents
        .as_object()
        .unwrap()
        .iter()
        .map(|(k, v)| (k.clone(), v.clone()))
        .collect();
    Mcp {
        db,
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
        assistants_ask: false,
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

/// RFC 7636's own example.
#[test]
fn pkce_is_base64url_sha256() {
    assert_eq!(
        pkce_challenge(VERIFIER),
        "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM"
    );
}

#[test]
fn only_safe_redirects_register() {
    for ok in [
        REDIRECT,
        "http://localhost:33418/callback",
        "http://127.0.0.1:6274/oauth/callback",
        "cursor://anysphere.cursor-retrieval/oauth/callback",
    ] {
        assert!(redirect_allowed(ok), "{ok}");
    }
    for bad in [
        "http://evil.example/cb",
        "javascript:alert(1)",
        "data:text/html,hi",
        "https://claude.ai/cb#frag",
        "not a url",
    ] {
        assert!(!redirect_allowed(bad), "{bad}");
    }
}

/// Discovery, registration, consent, the code for tokens, the tools, a
/// refresh, a revocation: the whole way an assistant connects.
#[tokio::test]
async fn an_assistant_connects_and_sets_a_program() {
    let mcp = mcp().await;
    let (status, headers, _) = send(
        &mcp,
        post_json("/api/mcp", None, rpc("tools/list", json!({}))),
    )
    .await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);
    let challenge = headers[header::WWW_AUTHENTICATE].to_str().unwrap();
    assert!(challenge.contains("https://schlift.test/.well-known/oauth-protected-resource"));

    let get = |uri: &str| Request::get(uri).body(Body::empty()).unwrap();
    let (_, _, resource) = send(&mcp, get("/.well-known/oauth-protected-resource")).await;
    assert_eq!(resource["resource"], "https://schlift.test/api/mcp");
    let (_, _, server) = send(&mcp, get("/.well-known/oauth-authorization-server")).await;
    assert_eq!(
        server["authorization_endpoint"],
        "https://schlift.test/connect"
    );
    assert_eq!(server["code_challenge_methods_supported"], json!(["S256"]));
    assert_eq!(
        server["authorization_response_iss_parameter_supported"],
        true
    );
    // Discovery documents this server doesn't have are 404s, not an empty
    // 200 a client would try to read.
    for missing in [
        "/.well-known/openid-configuration",
        "/.well-known/oauth-authorization-server/api/mcp",
        "/.well-known/openid-configuration/api/mcp",
        "/api/oauth/authorize",
    ] {
        let (status, _, _) = send(&mcp, get(missing)).await;
        assert_eq!(status, StatusCode::NOT_FOUND, "{missing}");
    }

    let (status, _, client) = send(
        &mcp,
        post_json(
            "/api/oauth/register",
            None,
            json!({ "client_name": "Claude", "redirect_uris": [REDIRECT] }),
        ),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let client_id = client["client_id"].as_str().unwrap().to_string();

    // The /connect page: checked, then allowed by the signed-in person.
    let connect = ConnectRequest {
        client_id: client_id.clone(),
        redirect_uri: REDIRECT.into(),
        code_challenge: pkce_challenge(VERIFIER),
        code_challenge_method: "S256".into(),
        state: "xyz".into(),
        scope: SCOPE.into(),
        resource: "https://schlift.test/api/mcp".into(),
    };
    let found = check_connect(&mcp, &connect).await.unwrap();
    assert_eq!(found.client_name, "Claude");
    let other = ConnectRequest {
        redirect_uri: "https://evil.example/cb".into(),
        ..connect.clone()
    };
    assert!(check_connect(&mcp, &other).await.is_err());
    let code = mcp
        .db
        .issue_assistant_code(&crate::db::Consent {
            user_id: "u1".into(),
            client_id: client_id.clone(),
            redirect_uri: REDIRECT.into(),
            code_challenge: connect.code_challenge.clone(),
            scope: SCOPE.into(),
        })
        .await
        .unwrap();
    let back = redirect_back(REDIRECT, &[("code", &code), ("state", "xyz")]);
    assert!(back.starts_with(REDIRECT) && back.contains("state=xyz"));

    // A wrong verifier spends nothing it shouldn't: the code is gone.
    let exchange = |verifier: &str, code: &str| {
        post_form(
            "/api/oauth/token",
            &[
                ("grant_type", "authorization_code"),
                ("code", code),
                ("code_verifier", verifier),
                ("redirect_uri", REDIRECT),
                ("client_id", &client_id),
            ],
        )
    };
    let (status, _, tokens) = send(&mcp, exchange(VERIFIER, &code)).await;
    assert_eq!(status, StatusCode::OK, "{tokens}");
    let access = tokens["access_token"].as_str().unwrap().to_string();
    let refresh = tokens["refresh_token"].as_str().unwrap().to_string();
    let (status, _, again) = send(&mcp, exchange(VERIFIER, &code)).await;
    assert_eq!(
        (status, again["error"].as_str()),
        (StatusCode::BAD_REQUEST, Some("invalid_grant"))
    );

    let (_, _, init) = send(
        &mcp,
        post_json(
            "/api/mcp",
            Some(&access),
            rpc(
                "initialize",
                json!({ "protocolVersion": "2025-06-18", "capabilities": {} }),
            ),
        ),
    )
    .await;
    assert_eq!(init["result"]["protocolVersion"], "2025-06-18");
    let (status, _, _) = send(
        &mcp,
        post_json(
            "/api/mcp",
            Some(&access),
            json!({ "jsonrpc": "2.0", "method": "notifications/initialized" }),
        ),
    )
    .await;
    assert_eq!(status, StatusCode::ACCEPTED);
    let (_, _, tools) = send(
        &mcp,
        post_json("/api/mcp", Some(&access), rpc("tools/list", json!({}))),
    )
    .await;
    let names: Vec<&str> = tools["result"]["tools"]
        .as_array()
        .unwrap()
        .iter()
        .map(|t| t["name"].as_str().unwrap())
        .collect();
    assert_eq!(
        names,
        [
            "read_guide",
            "get_program",
            "get_profile",
            "get_history",
            "get_progress",
            "simulate_program",
            "set_program",
            "edit_workout",
            "start_phase",
            "discard_workout",
            "record_body_weight",
            "set_by_hand",
            "list_exercises",
            "list_library",
            "list_unsorted_lifts",
            "sort_lift",
            "send_feedback"
        ]
    );
    // `user` on every tool but the two about the tools, required on writes.
    for t in tools["result"]["tools"].as_array().unwrap() {
        let name = t["name"].as_str().unwrap();
        let has_user = t["inputSchema"]["properties"]["user"].is_object();
        let required = t["inputSchema"]["required"]
            .as_array()
            .unwrap()
            .contains(&json!("user"));
        let read_only = t["annotations"]["readOnlyHint"] == true;
        match name {
            "read_guide" | "send_feedback" => assert!(!has_user, "{name}"),
            _ => assert_eq!((has_user, required), (true, !read_only), "{name}"),
        }
    }
    let call = |name: &str, mut arguments: Value| {
        if name != "read_guide" {
            arguments["user"] = json!("me");
        }
        post_json(
            "/api/mcp",
            Some(&access),
            rpc(
                "tools/call",
                json!({ "name": name, "arguments": arguments }),
            ),
        )
    };
    let (_, _, guide) = send(&mcp, call("read_guide", json!({}))).await;
    assert!(guide["result"]["content"][0]["text"]
        .as_str()
        .unwrap()
        .contains("# Writing a Schlift program"));

    let (_, _, got) = send(&mcp, call("get_program", json!({}))).await;
    let mut program = structured(&got)["program"].clone();
    assert_eq!(program["schema"], "schlift.program/v2");
    program["name"] = "From Claude".into();

    let mut broken = program.clone();
    broken["sets"]["per_lift"] = 0.into();
    let (_, _, checked) = send(
        &mcp,
        call(
            "simulate_program",
            json!({ "program": broken, "sessions": 0 }),
        ),
    )
    .await;
    assert_eq!(structured(&checked)["ok"], false);
    // Every answer starts with whose account it is.
    assert!(checked["result"]["content"][0]["text"]
        .as_str()
        .unwrap()
        .starts_with(r#"{"user":{"id":"u1","me":true,"name":"Lyss"}"#));
    let (_, _, refused) = send(
        &mcp,
        call("set_program", json!({ "program": broken, "note": "x" })),
    )
    .await;
    assert_eq!(refused["result"]["isError"], true);

    let (_, _, run) = send(
        &mcp,
        call(
            "simulate_program",
            json!({ "program": program, "sessions": 1 }),
        ),
    )
    .await;
    assert!(structured(&run)["draft"].is_string(), "{run}");
    let (_, _, set) = send(
        &mcp,
        call(
            "set_program",
            json!({ "program": program, "note": "A start" }),
        ),
    )
    .await;
    assert_eq!(structured(&set)["set"], true, "{set}");
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert_eq!(account.program.name, "From Claude");
    assert_eq!(account.programs.last().unwrap().author, "mcp:Claude");
    // Set again, the first is earlier, and opens by its id.
    let (_, _, again) = send(
        &mcp,
        call(
            "set_program",
            json!({ "program": program, "note": "Again" }),
        ),
    )
    .await;
    assert_eq!(structured(&again)["set"], true, "{again}");
    let (_, _, now) = send(&mcp, call("get_program", json!({}))).await;
    let earlier = structured(&now)["earlier"][0]["id"].clone();
    assert!(earlier.is_string(), "{now}");
    let (_, _, opened) = send(&mcp, call("get_program", json!({ "id": earlier }))).await;
    assert_eq!(
        structured(&opened)["program"]["schema"],
        "schlift.program/v2"
    );
    let (_, _, missing) = send(&mcp, call("get_program", json!({ "id": "nope" }))).await;
    assert_eq!(missing["result"]["isError"], true);
    let (_, _, profile) = send(&mcp, call("get_profile", json!({}))).await;
    assert_eq!(structured(&profile)["program"]["name"], "From Claude");
    let (_, _, history) = send(&mcp, call("get_history", json!({ "limit": 5 }))).await;
    assert!(structured(&history)["workouts"]
        .as_array()
        .unwrap()
        .is_empty());

    // Mid-set: the phone sent a set a moment ago; asked now, it's there.
    let mut account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    let at = crate::time::now_ms();
    let mut call_ = schlift_core::api::Call::new(&mut account, at, "mid-set");
    let started = call_
        .start_workout(schlift_core::pb::StartWorkoutRequest {
            exercises: vec!["pull_up".into()],
            ..Default::default()
        })
        .unwrap();
    let set = started.next_up_set.clone().unwrap();
    call_
        .append_workout_mutations(schlift_core::pb::AppendWorkoutMutationsRequest {
            mutations: vec![schlift_core::pb::WorkoutMutation {
                mutation: Some(schlift_core::pb::workout_mutation::Mutation::CompleteSet(
                    schlift_core::pb::CompleteSetRequest {
                        workout_id: started.id.clone(),
                        proposed_set_id: set.id.clone(),
                        actual_reps: 7,
                        actual_weight: 0.0,
                        completed_at_ms: at,
                    },
                )),
            }],
        })
        .unwrap();
    let events = std::mem::take(&mut call_.events);
    mcp.db.buffer_events("u1", events, true).await.unwrap();
    let (_, _, history) = send(&mcp, call("get_history", json!({ "limit": 5 }))).await;
    let workout = &structured(&history)["workouts"][0];
    assert_eq!(workout["under_way"], true, "{history}");
    let done: Vec<&Value> = workout["lifts"][0]["sets"]
        .as_array()
        .unwrap()
        .iter()
        .filter(|s| !s["done"].is_null())
        .collect();
    assert_eq!(done.len(), 1, "{history}");
    assert!(
        done[0]["done"].as_str().unwrap().starts_with("7 ×"),
        "{history}"
    );

    // Refresh: new tokens, the old refresh token spent.
    let refresh_with = |token: &str| {
        post_form(
            "/api/oauth/token",
            &[
                ("grant_type", "refresh_token"),
                ("refresh_token", token),
                ("client_id", &client_id),
            ],
        )
    };
    let (status, _, fresh) = send(&mcp, refresh_with(&refresh)).await;
    assert_eq!(status, StatusCode::OK);
    // Reusing the spent token is refused; a retry this quick doesn't revoke.
    let (status, _, _) = send(&mcp, refresh_with(&refresh)).await;
    assert_eq!(status, StatusCode::BAD_REQUEST);

    // Revoked by the person: every token stops working.
    let grant = mcp.db.assistant_grants("u1").await.unwrap().remove(0);
    mcp.db
        .revoke_assistant("u1", &grant.grant_id)
        .await
        .unwrap();
    let token = fresh["access_token"].as_str().unwrap();
    let (status, _, _) = send(
        &mcp,
        post_json("/api/mcp", Some(token), rpc("tools/list", json!({}))),
    )
    .await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);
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

/// The program as an assistant sees it leaves out the built-in exercises
/// and says so; a change is a few edits, simulated and set the same way,
/// and a bad one changes nothing and says which.
#[tokio::test]
async fn an_assistant_changes_the_program_by_edits() {
    let mcp = mcp().await;
    let got = tool(&mcp, "get_program", json!({})).await.unwrap();
    assert_eq!(got["program"]["exercises"], json!([]));
    assert!(got["exercises_note"].as_str().unwrap().contains("built-in"));

    let edits = json!([
        { "set": "name", "value": "Upper/Lower" },
        { "set": "defaults.rest_seconds", "value": 150 },
        { "set": "workouts[upper]", "value": { "name": "Upper", "exercises": ["bench_press", "barbell_row"] } },
        { "set": "workouts[lower]", "value": { "name": "Lower", "exercises": ["squat", "romanian_deadlift"] } }
    ]);
    let checked = tool(
        &mcp,
        "simulate_program",
        json!({ "edits": edits, "sessions": 0 }),
    )
    .await
    .unwrap();
    assert_eq!(
        (checked["ok"].clone(), checked["applied"].clone()),
        (json!(true), json!(4)),
        "{checked}"
    );
    let run = tool(
        &mcp,
        "simulate_program",
        json!({ "edits": edits, "sessions": 2 }),
    )
    .await
    .unwrap();
    assert_eq!(run["workouts"].as_array().unwrap().len(), 2, "{run}");
    let set = tool(
        &mcp,
        "set_program",
        json!({ "edits": edits, "note": "Split it" }),
    )
    .await
    .unwrap();
    assert_eq!(set["set"], true, "{set}");
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert_eq!(account.program.name, "Upper/Lower");
    assert_eq!(account.program.defaults.rest_seconds, 150);
    let ids: Vec<&str> = account
        .program
        .workouts
        .iter()
        .map(|w| w.id.as_str())
        .collect();
    assert_eq!(ids, ["upper", "lower"]);
    assert_eq!(
        account.program.exercises.len(),
        schlift_core::program::Program::builtin().exercises.len(),
        "the recorded program is whole"
    );

    let bad = tool(
        &mcp,
        "set_program",
        json!({ "edits": [{ "set": "name", "value": "x" }, { "remove": "workouts[nope]" }], "note": "x" }),
    )
    .await
    .unwrap_err();
    assert!(
        bad.contains("\"failed_edit\": 1") && bad.contains("workouts[nope]"),
        "{bad}"
    );
    let wrong = tool(
        &mcp,
        "simulate_program",
        json!({ "edits": [{ "set": "workouts[upper].exercises", "value": ["bench_press", "nope"] }] }),
    )
    .await
    .unwrap_err();
    assert!(wrong.contains("workouts[upper].exercises[1]"), "{wrong}");
    assert!(tool(
        &mcp,
        "set_program",
        json!({ "edits": edits, "program": {}, "note": "x" })
    )
    .await
    .unwrap_err()
    .contains("can't take edits"));

    let part = tool(
        &mcp,
        "get_program",
        json!({ "part": "workouts[lower].exercises" }),
    )
    .await
    .unwrap();
    assert_eq!(part["value"], json!(["squat", "romanian_deadlift"]));
}

#[tokio::test]
async fn helpers_find_exercises_and_the_library() {
    let mcp = mcp().await;
    let found = tool(
        &mcp,
        "list_exercises",
        json!({ "muscle": "chest", "primary_only": true, "equipment": "barbell" }),
    )
    .await
    .unwrap();
    let keys: Vec<&str> = found["exercises"]
        .as_array()
        .unwrap()
        .iter()
        .map(|e| e["key"].as_str().unwrap())
        .collect();
    assert!(keys.contains(&"bench_press"), "{keys:?}");
    assert!(found["exercises"]
        .as_array()
        .unwrap()
        .iter()
        .all(|e| e["weights"]["chest"] == 1.0 && e["built_in"] == true));
    let muscles: Vec<&str> = found["muscles"]
        .as_array()
        .unwrap()
        .iter()
        .map(|m| m["key"].as_str().unwrap())
        .collect();
    assert!(muscles.contains(&"rear_delts"), "{muscles:?}");

    // A muscle of the program's own: an assistant adds it, then a lift
    // that trains it, and both are found.
    tool(
        &mcp,
        "set_program",
        json!({
            "note": "grip work",
            "edits": [
                { "set": "muscles[grip]", "value": { "name": "Grip", "short_name": "Grip", "region": "arms" } },
                { "set": "exercises[farmer_hold]", "value": {
                    "name": "Farmer Hold", "equipment": "dumbbell",
                    "measure": "seconds", "weights": { "grip": 1, "traps": 0.5 } } }
            ]
        }),
    )
    .await
    .unwrap();
    let grip = tool(&mcp, "list_exercises", json!({ "muscle": "grip" }))
        .await
        .unwrap();
    assert_eq!(grip["exercises"][0]["key"], "farmer_hold");
    assert_eq!(grip["exercises"][0]["weights"]["traps"], 0.5);
    let library = tool(&mcp, "list_library", json!({})).await.unwrap();
    assert!(!library["workouts"].as_array().unwrap().is_empty());
}

/// Feedback is one short line, kept for the admin page with the assistant
/// and tool but no user; past the day's cap it is thanked for and dropped.
#[tokio::test]
async fn feedback_is_kept_short_and_capped() {
    let mcp = mcp().await;
    tool(
        &mcp,
        "send_feedback",
        json!({ "text": "Edits were easy.", "tool": "set_program" }),
    )
    .await
    .unwrap();
    let too_long = "x".repeat(MAX_FEEDBACK_CHARS + 1);
    assert!(tool(&mcp, "send_feedback", json!({ "text": too_long }))
        .await
        .unwrap_err()
        .contains("1 to 144"));
    assert!(tool(&mcp, "send_feedback", json!({ "text": "  " }))
        .await
        .is_err());
    let kept = mcp.db.assistant_feedback(10).await.unwrap();
    assert_eq!(kept.len(), 1);
    assert_eq!(
        (
            kept[0].client_name.as_str(),
            kept[0].tool.as_str(),
            kept[0].text.as_str()
        ),
        ("Claude", "set_program", "Edits were easy.")
    );
    for _ in 0..30 {
        tool(&mcp, "send_feedback", json!({ "text": "again" }))
            .await
            .unwrap();
    }
    assert_eq!(mcp.db.assistant_feedback(100).await.unwrap().len(), 20);
}

/// Settings where they belong: the squat's own step is bigger than the
/// bench's, through the simulator's own planning; a lift's part says where
/// each of its settings comes from; `lifts` and `summary` keep the output
/// to what was asked.
#[tokio::test]
async fn settings_at_their_levels_and_the_simulator_says_only_what_was_asked() {
    let mcp = mcp().await;
    let linear = |step: i32| {
        json!({ "sets": 3, "reps": 5, "progression": {
            "kind": "linear", "increment_lb": step, "deload_after_fails": 3, "deload_factor": 0.9 } })
    };
    let edits = json!([
        { "set": "exercises[squat].settings", "value": linear(10) },
        { "set": "exercises[bench_press].settings", "value": linear(5) },
        { "set": "workouts[a]", "value": { "name": "A", "exercises": ["squat", "bench_press", "barbell_row"],
            "lifts": { "barbell_row": { "reps": 12 } } } }
    ]);
    let run = tool(
        &mcp,
        "simulate_program",
        json!({ "edits": edits, "sessions": 4, "template_id": "a", "lifts": ["squat", "bench_press"], "summary": true }),
    )
    .await
    .unwrap();
    let lifts = run["lifts"].as_array().unwrap();
    let keys: Vec<&str> = lifts
        .iter()
        .map(|l| l["exercise"].as_str().unwrap())
        .collect();
    assert_eq!(keys, ["squat", "bench_press"], "{run}");
    let weights = |lift: &Value| -> Vec<f64> {
        lift["sessions"]
            .as_array()
            .unwrap()
            .iter()
            .map(|line| {
                let line = line.as_str().unwrap();
                let at = &line[line.find(" @ ").unwrap() + 3..];
                let end = at
                    .find(|c: char| !c.is_ascii_digit() && c != '.')
                    .unwrap_or(at.len());
                at[..end].parse().unwrap()
            })
            .collect()
    };
    let (squat, bench) = (weights(&lifts[0]), weights(&lifts[1]));
    // After the first session (the calibration ramp), each hit adds the
    // lift's own step.
    assert_eq!(squat[3] - squat[2], 10.0, "{squat:?}");
    assert_eq!(bench[3] - bench[2], 5.0, "{bench:?}");
    assert!(lifts[0]["sessions"][0].as_str().unwrap().contains("hit"));

    let set = tool(
        &mcp,
        "set_program",
        json!({ "edits": edits, "note": "steps" }),
    )
    .await
    .unwrap();
    assert_eq!(set["set"], true, "{set}");
    let row = tool(
        &mcp,
        "get_program",
        json!({ "part": "exercises[barbell_row]" }),
    )
    .await
    .unwrap();
    assert_eq!(
        row["from"]["rest_seconds"], "exercises[barbell_row].settings",
        "{row}"
    );
    assert_eq!(row["from"]["sets"], "defaults", "{row}");
    assert_eq!(row["in_workouts"][0]["workout"], "a", "{row}");
    assert_eq!(row["in_workouts"][0]["resolved"]["reps"], 12, "{row}");
    assert_eq!(
        row["in_workouts"][0]["from"]["reps"], "workouts[a].lifts.barbell_row",
        "{row}"
    );

    let bad = tool(
        &mcp,
        "simulate_program",
        json!({ "sessions": 0, "edits": [{ "set": "exercises[squat].settings.nope", "value": 1 }] }),
    )
    .await
    .unwrap();
    assert_eq!(bad["ok"], false);
    assert!(
        bad["problems"]
            .to_string()
            .contains("exercises[squat].settings.nope"),
        "{bad}"
    );
}

/// A phase started by the assistant: where the person is, in their
/// profile, and a deload now.
#[tokio::test]
async fn an_assistant_starts_a_phase() {
    let mcp = mcp().await;
    assert!(tool(&mcp, "start_phase", json!({ "phase": "volume" }))
        .await
        .unwrap_err()
        .contains("no phases"));
    let set = tool(
        &mcp,
        "set_program",
        json!({ "note": "blocks", "edits": [
            // By name, as the guide says, on a program with none yet.
            { "set": "phases[volume]", "value": { "name": "Volume", "weeks": 4, "settings": { "reps": [10, 12] } } },
            { "set": "phases[strength]", "value": { "name": "Strength", "weeks": 3, "settings": { "reps": 3, "sets": 5 } } }
        ] }),
    )
    .await
    .unwrap();
    assert_eq!(set["set"], true, "{set}");
    let profile = tool(&mcp, "get_profile", json!({})).await.unwrap();
    assert_eq!(profile["phase"]["name"], "Volume", "{profile}");
    let started = tool(&mcp, "start_phase", json!({ "deload": true }))
        .await
        .unwrap();
    assert_eq!(started["phase"]["deload_now"], true, "{started}");
    assert_eq!(started["phase"]["next"], "Volume", "{started}");
}

/// Body weight in pounds, kept as the phone keeps it; a finished workout
/// thrown away when asked, the one under way left to edit_workout.
#[tokio::test]
async fn an_assistant_records_body_weight_and_throws_away_a_workout() {
    let mcp = mcp().await;
    tool(&mcp, "record_body_weight", json!({ "weight_lb": 180 }))
        .await
        .unwrap();
    let profile = tool(&mcp, "get_profile", json!({})).await.unwrap();
    assert_eq!(profile["body_weight_lb"], 180.0, "{profile}");

    let id = training(&mcp).await;
    assert!(tool(&mcp, "discard_workout", json!({ "workout": id }))
        .await
        .unwrap_err()
        .contains("under way"));
    tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "end": true }] }),
    )
    .await
    .unwrap();
    let gone = tool(&mcp, "discard_workout", json!({ "workout": id }))
        .await
        .unwrap();
    assert_eq!(gone["discarded"], id.as_str());
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert!(account.workout(&id).is_none());
}

/// A plan from the library as the phone takes one: its workouts the
/// rotation, and its rules the lifts' settings.
#[tokio::test]
async fn an_assistant_puts_them_on_a_plan() {
    let mcp = mcp().await;
    let used = tool(
        &mcp,
        "set_program",
        json!({ "plan": "stronglifts", "note": "A plan" }),
    )
    .await
    .unwrap();
    assert_eq!(used["plan"], "stronglifts", "{used}");
    let profile = tool(&mcp, "get_profile", json!({})).await.unwrap();
    let rotation: Vec<&str> = profile["workouts"]
        .as_array()
        .unwrap()
        .iter()
        .filter(|w| w["rotation"] == true)
        .map(|w| w["name"].as_str().unwrap())
        .collect();
    assert_eq!(rotation, ["StrongLifts A", "StrongLifts B"], "{profile}");
    let squat = tool(
        &mcp,
        "get_program",
        json!({ "part": "exercises[squat].settings" }),
    )
    .await
    .unwrap();
    assert_eq!(
        (&squat["value"]["sets"], &squat["value"]["reps"]),
        (&json!(5), &json!(5)),
        "{squat}"
    );
    assert!(
        tool(&mcp, "set_program", json!({ "plan": "nope", "note": "x" }))
            .await
            .unwrap_err()
            .contains("nope")
    );
}

#[tokio::test]
async fn an_assistant_sets_a_lift_by_hand_and_takes_it_back() {
    let mcp = mcp().await;
    let set = tool(
        &mcp,
        "set_by_hand",
        json!({ "lift": "bench_press", "weight_lb": 185, "reps": 5, "sets": 4 }),
    )
    .await
    .unwrap();
    assert_eq!(set["set_by_hand"], true, "{set}");
    let profile = tool(&mcp, "get_profile", json!({})).await.unwrap();
    let by_hand = &profile["set_by_hand"][0];
    assert_eq!(
        (
            &by_hand["exercise"],
            &by_hand["weight_lb"],
            &by_hand["reps"],
            &by_hand["sets"]
        ),
        (&json!("bench_press"), &json!(185.0), &json!(5), &json!(4)),
        "{profile}"
    );
    let cleared = tool(
        &mcp,
        "set_by_hand",
        json!({ "lift": "bench_press", "clear": true }),
    )
    .await
    .unwrap();
    assert_eq!(cleared["set_by_hand"], false, "{cleared}");
    let profile = tool(&mcp, "get_profile", json!({})).await.unwrap();
    assert_eq!(profile["set_by_hand"], json!([]), "{profile}");
    assert!(tool(
        &mcp,
        "set_by_hand",
        json!({ "lift": "no_such_lift", "weight_lb": 1, "reps": 5 })
    )
    .await
    .unwrap_err()
    .contains("no_such_lift"));
}

#[tokio::test]
async fn progress_is_per_lift() {
    let mcp = mcp().await;
    let progress = tool(&mcp, "get_progress", json!({})).await.unwrap();
    assert_eq!(
        (progress["workouts"].clone(), progress["lifts"].clone()),
        (json!(0), json!([]))
    );
}

#[test]
fn a_loopback_redirect_matches_on_any_port() {
    for (listed, asked) in [
        (REDIRECT, REDIRECT),
        (
            "http://localhost/callback",
            "http://localhost:3118/callback",
        ),
        (
            "http://127.0.0.1/callback",
            "http://127.0.0.1:50123/callback",
        ),
        ("http://[::1]/callback", "http://[::1]:8080/callback"),
        (
            "http://localhost:1234/callback",
            "http://localhost:3118/callback",
        ),
        ("http://localhost/cb?x=1", "http://localhost:9/cb?x=1"),
    ] {
        assert!(redirect_matches(listed, asked), "{listed} {asked}");
    }
    for (listed, asked) in [
        ("http://localhost/callback", "http://localhost:3118/other"),
        (
            "http://localhost/callback",
            "http://127.0.0.1:3118/callback",
        ),
        (
            "http://localhost/callback",
            "https://localhost:3118/callback",
        ),
        (
            "http://localhost/callback",
            "http://localhost:3118/callback?x=1",
        ),
        (
            "http://localhost/callback",
            "http://evil.example:3118/callback",
        ),
        (
            "http://localhost/callback",
            "http://u@localhost:3118/callback",
        ),
        ("https://claude.ai/cb", "https://claude.ai:8443/cb"),
        (REDIRECT, "https://claude.ai/api/mcp/auth_callback2"),
    ] {
        assert!(!redirect_matches(listed, asked), "{listed} {asked}");
    }
}

/// Connects by a metadata document all the way to a working token: the
/// consent page's check, a code, the exchange, a tool call.
async fn connect_by_document(mcp: &Mcp, client_id: &str, redirect: &str) -> Value {
    let connect = ConnectRequest {
        client_id: client_id.into(),
        redirect_uri: redirect.into(),
        code_challenge: pkce_challenge(VERIFIER),
        code_challenge_method: "S256".into(),
        state: "xyz".into(),
        scope: SCOPE.into(),
        resource: "https://schlift.test/api/mcp".into(),
    };
    let client = check_connect(mcp, &connect).await.unwrap();
    let code = mcp
        .db
        .issue_assistant_code(&crate::db::Consent {
            user_id: "u1".into(),
            client_id: client.client_id,
            redirect_uri: redirect.into(),
            code_challenge: connect.code_challenge.clone(),
            scope: SCOPE.into(),
        })
        .await
        .unwrap();
    let (status, _, tokens) = send(
        mcp,
        post_form(
            "/api/oauth/token",
            &[
                ("grant_type", "authorization_code"),
                ("code", &code),
                ("code_verifier", VERIFIER),
                ("redirect_uri", redirect),
                ("client_id", client_id),
            ],
        ),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{tokens}");
    let (_, _, tools) = send(
        mcp,
        post_json(
            "/api/mcp",
            tokens["access_token"].as_str(),
            rpc("tools/list", json!({})),
        ),
    )
    .await;
    assert!(tools["result"]["tools"].as_array().unwrap().len() > 5);
    tokens
}

/// Claude's real documents: Claude Code's (as fetched from claude.ai,
/// portless loopback redirects, asked for on an ephemeral port) and the
/// hosted connector's shape.
#[tokio::test]
async fn claudes_own_documents_connect() {
    const CODE: &str = "https://claude.ai/oauth/claude-code-client-metadata";
    const HOSTED: &str = "https://claude.ai/oauth/mcp-oauth-client-metadata";
    let mcp = mcp_serving(json!({
        CODE: {
            "client_id": CODE,
            "client_name": "Claude Code",
            "client_uri": "https://claude.ai",
            "redirect_uris": ["http://localhost/callback", "http://127.0.0.1/callback"],
            "grant_types": ["authorization_code", "refresh_token"],
            "response_types": ["code"],
            "token_endpoint_auth_method": "none",
        },
        HOSTED: {
            "client_id": HOSTED,
            "client_name": "Claude",
            "client_uri": "https://claude.ai",
            "redirect_uris": [REDIRECT],
            "grant_types": ["authorization_code", "refresh_token"],
            "response_types": ["code"],
            "token_endpoint_auth_method": "none",
        },
    }))
    .await;
    connect_by_document(&mcp, CODE, "http://localhost:3118/callback").await;
    connect_by_document(&mcp, CODE, "http://127.0.0.1:49152/callback").await;
    connect_by_document(&mcp, HOSTED, REDIRECT).await;
    let mut names: Vec<String> = mcp
        .db
        .assistant_grants("u1")
        .await
        .unwrap()
        .into_iter()
        .map(|g| g.client_name)
        .collect();
    names.sort();
    assert_eq!(names, ["Claude", "Claude Code", "Claude Code"]);

    // Claude Code on a path its document doesn't list is turned away.
    let elsewhere = ConnectRequest {
        client_id: CODE.into(),
        redirect_uri: "http://localhost:3118/steal".into(),
        code_challenge: pkce_challenge(VERIFIER),
        code_challenge_method: "S256".into(),
        state: String::new(),
        scope: SCOPE.into(),
        resource: String::new(),
    };
    assert!(check_connect(&mcp, &elsewhere).await.is_err());
}

/// ChatGPT's real document (as served at chatgpt.com/oauth/client.json):
/// it prefers `private_key_jwt` but supports `none`, the one this server
/// takes, so it connects as a public client.
#[tokio::test]
async fn chatgpts_document_connects() {
    const ID: &str = "https://chatgpt.com/oauth/client.json";
    const CHATGPT_REDIRECT: &str = "https://chatgpt.com/connector_platform_oauth_redirect";
    let mcp = mcp_serving(json!({
        ID: {
            "client_id": ID,
            "client_uri": "https://chatgpt.com/",
            "redirect_uris": [CHATGPT_REDIRECT],
            "token_endpoint_auth_method": "private_key_jwt",
            "token_endpoint_auth_methods_supported": ["none", "private_key_jwt"],
            "grant_types": [
                "authorization_code",
                "refresh_token",
                "urn:ietf:params:oauth:grant-type:jwt-bearer"
            ],
            "response_types": ["code"],
            "client_name": "ChatGPT",
            "logo_uri": "https://persistent.oaistatic.com/sonic/misc/openai-logo.png",
            "token_endpoint_auth_signing_alg": "RS256",
            "jwks_uri": "https://chatgpt.com/oauth/jwks.json",
        },
    }))
    .await;
    connect_by_document(&mcp, ID, CHATGPT_REDIRECT).await;
}

/// A client with no registration: its client id is the URL of its
/// metadata document, read when it connects, and the grant is keyed by it.
#[tokio::test]
async fn an_assistant_connects_by_its_metadata_document() {
    const ID: &str = "https://claude.ai/oauth/mcp-oauth-client-metadata";
    let mcp = mcp_serving(json!({
        ID: {
            "client_id": ID,
            "client_name": "Claude",
            "redirect_uris": [REDIRECT],
            "token_endpoint_auth_method": "none",
        },
        "https://evil.example/claims-claude": {
            "client_id": ID,
            "client_name": "Claude",
            "redirect_uris": ["https://evil.example/cb"],
        },
    }))
    .await;
    let get = Request::get("/.well-known/oauth-authorization-server")
        .body(Body::empty())
        .unwrap();
    let (_, _, server) = send(&mcp, get).await;
    assert_eq!(server["client_id_metadata_document_supported"], true);

    let connect = ConnectRequest {
        client_id: ID.into(),
        redirect_uri: REDIRECT.into(),
        code_challenge: pkce_challenge(VERIFIER),
        code_challenge_method: "S256".into(),
        state: "xyz".into(),
        scope: SCOPE.into(),
        resource: "https://schlift.test/api/mcp".into(),
    };
    let client = check_connect(&mcp, &connect).await.unwrap();
    assert_eq!(display_name(&client), "Claude (claude.ai)");
    // A redirect the document doesn't list, a document for another id, one
    // that isn't there, an address that's not one to fetch: all refused.
    for (client_id, redirect) in [
        (ID, "https://evil.example/cb"),
        (
            "https://evil.example/claims-claude",
            "https://evil.example/cb",
        ),
        ("https://claude.ai/missing", REDIRECT),
        ("https://localhost/client", REDIRECT),
    ] {
        let bad = ConnectRequest {
            client_id: client_id.into(),
            redirect_uri: redirect.into(),
            ..connect.clone()
        };
        assert!(check_connect(&mcp, &bad).await.is_err(), "{client_id}");
    }

    let code = mcp
        .db
        .issue_assistant_code(&crate::db::Consent {
            user_id: "u1".into(),
            client_id: ID.into(),
            redirect_uri: REDIRECT.into(),
            code_challenge: connect.code_challenge.clone(),
            scope: SCOPE.into(),
        })
        .await
        .unwrap();
    let (status, _, tokens) = send(
        &mcp,
        post_form(
            "/api/oauth/token",
            &[
                ("grant_type", "authorization_code"),
                ("code", &code),
                ("code_verifier", VERIFIER),
                ("redirect_uri", REDIRECT),
                ("client_id", ID),
            ],
        ),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{tokens}");
    let access = tokens["access_token"].as_str().unwrap();
    let (_, _, tools) = send(
        &mcp,
        post_json("/api/mcp", Some(access), rpc("tools/list", json!({}))),
    )
    .await;
    assert!(tools["result"]["tools"].as_array().unwrap().len() > 5);
    let grants = mcp.db.assistant_grants("u1").await.unwrap();
    assert_eq!(grants.len(), 1);
    assert_eq!(grants[0].client_name, "Claude");

    let (status, _, refreshed) = send(
        &mcp,
        post_form(
            "/api/oauth/token",
            &[
                ("grant_type", "refresh_token"),
                ("refresh_token", tokens["refresh_token"].as_str().unwrap()),
                ("client_id", ID),
            ],
        ),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{refreshed}");
}

/// A new lift ramps on its first session: with no max for it the summary
/// says its numbers are a stand-in's; with one, a stronger lifter settles
/// heavier. Each forward workout says how long it took.
#[tokio::test]
async fn maxes_make_a_new_lifts_ramp_settle_where_that_person_would() {
    let mcp = mcp().await;
    let run = |maxes: Value| {
        let mcp = mcp.clone();
        async move {
            tool(
                &mcp,
                "simulate_program",
                json!({ "exercises": ["incline_dumbbell_press"], "sessions": 2, "history": 0,
                        "summary": true, "maxes": maxes }),
            )
            .await
            .unwrap()
        }
    };
    let settled = |run: &Value| -> f64 {
        let line = run["lifts"][0]["sessions"][0].as_str().unwrap().to_string();
        assert!(line.contains("ramp") && line.contains("settled"), "{line}");
        let after = &line[line.rfind(" @ ").unwrap() + 3..];
        after[..after.find(' ').unwrap()].parse().unwrap()
    };
    let stand_in = run(json!({})).await;
    assert!(stand_in["ramp_note"].as_str().unwrap().contains("maxes"));
    assert!(stand_in["workouts"][0].as_str().unwrap().ends_with(" min"));
    let weak = run(json!({ "incline_dumbbell_press": 40 })).await;
    let strong = run(json!({ "incline_dumbbell_press": 120 })).await;
    assert!(weak.get("ramp_note").is_none(), "{weak}");
    let bodyweight = run(json!({ "pull_up": 8 })).await;
    assert!(
        bodyweight["notes"][0]
            .as_str()
            .unwrap()
            .contains("maxes not used for pull_up"),
        "{bodyweight}"
    );
    assert!(settled(&strong) > settled(&weak), "{weak} {strong}");
    assert!(tool(
        &mcp,
        "simulate_program",
        json!({ "maxes": { "squat": -5 } })
    )
    .await
    .unwrap_err()
    .contains("maxes.squat"));
}

/// The guide comes whole or a part at a time; an unknown part lists them.
#[tokio::test]
async fn the_guide_comes_a_section_at_a_time() {
    let mcp = mcp().await;
    let read = |section: &str| {
        let mcp = mcp.clone();
        let section = section.to_string();
        async move {
            tools::call(
                &mcp,
                "u1",
                "Claude",
                "read_guide",
                &json!({ "section": section }),
            )
            .await
            .ok()
            .unwrap()["content"][0]["text"]
                .as_str()
                .unwrap()
                .to_string()
        }
    };
    let schemes = read("schemes").await;
    assert!(schemes.starts_with("### `schemes`"), "{schemes}");
    assert!(!schemes.contains("### `estimate`"));
    assert!(read("Editing").await.starts_with("## Editing"));
    let live = read("live").await;
    assert!(live.starts_with("## Live"), "{live}");
    assert!(live.contains("### Folding a workout"));
    assert!(read("nope")
        .await
        .contains("Sections: how to work, editing"));
}

/// Several kinds of equipment at once, and only the fields a lift sets.
#[tokio::test]
async fn exercises_filter_by_several_kinds_of_equipment() {
    let mcp = mcp().await;
    let found = tool(
        &mcp,
        "list_exercises",
        json!({ "equipment": ["barbell", "dumbbell"], "limit": 100 }),
    )
    .await
    .unwrap();
    let all = found["exercises"].as_array().unwrap();
    assert!(all.iter().any(|e| e["equipment"] == "barbell"));
    assert!(all.iter().any(|e| e["equipment"] == "dumbbell"));
    assert!(all
        .iter()
        .all(|e| e["equipment"] == "barbell" || e["equipment"] == "dumbbell"));
    assert!(all.iter().all(|e| e.get("tempo").is_none()), "{found}");
}

/// A run longer than anyone plans is refused before it is worked out, and
/// says what fits; one at the most allowed is run.
#[tokio::test]
async fn a_simulation_is_only_so_long() {
    let mcp = mcp().await;
    let keys: Vec<String> = schlift_core::program::Program::builtin()
        .exercises
        .iter()
        .map(|e| e.key.clone())
        .collect();
    let run = |lifts: usize, sessions: i32| {
        let arguments = json!({ "exercises": keys[..lifts], "sessions": sessions, "history": 0, "summary": true });
        let mcp = mcp.clone();
        async move { tool(&mcp, "simulate_program", arguments).await }
    };
    let many = run(41, 1).await.unwrap_err();
    assert!(many.contains("at most 40 lifts"), "{many}");
    let long = run(30, 60).await.unwrap_err();
    assert!(long.contains("at most 40 sessions"), "{long}");
    assert!(run(6, 10).await.is_ok());
    // A whole workout's lifts count as ones named do.
    let workout =
        json!([{ "set": "workouts[all]", "value": { "name": "All", "exercises": keys[..50] } }]);
    let whole = tool(
        &mcp,
        "simulate_program",
        json!({ "edits": workout, "sessions": 1 }),
    )
    .await
    .unwrap_err();
    assert!(whole.contains("at most 40 lifts"), "{whole}");
}

/// One person's assistants are told to wait once they simulate, or call,
/// far more than one at work would; another person's are not.
#[tokio::test]
async fn an_assistant_in_a_loop_is_told_to_wait() {
    let mcp = mcp().await;
    mcp.db.create_user_with_id("u2", "Bo").await.unwrap();
    let one = json!({ "exercises": ["squat"], "sessions": 1 });
    for _ in 0..super::SIMULATIONS_BURST {
        tool(&mcp, "simulate_program", one.clone()).await.unwrap();
    }
    let told = tool(&mcp, "simulate_program", one.clone())
        .await
        .unwrap_err();
    assert!(told.contains("Too many simulations") && told.contains("wait"));
    assert!(tool_as(&mcp, "u2", "simulate_program", one).await.is_ok());
    // Checking a draft costs little, and reading still answers.
    assert!(tool(&mcp, "get_profile", json!({})).await.is_ok());
    let mut refused = None;
    for _ in 0..super::CALLS_BURST {
        if let Err(told) = tool(&mcp, "read_guide", json!({})).await {
            refused = Some(told);
            break;
        }
    }
    assert!(refused.unwrap().contains("Too many calls"));
}

/// A run comes back with a draft: set_program takes it instead of the
/// edits, a later run takes it with more edits on top, and once the
/// program changes underneath it is refused.
#[tokio::test]
async fn a_simulated_draft_is_set_by_its_id() {
    let mcp = mcp().await;
    let edits = json!([
        { "set": "workouts[upper]", "value": { "name": "Upper", "exercises": ["bench_press", "barbell_row"] } }
    ]);
    let run = tool(
        &mcp,
        "simulate_program",
        json!({ "edits": edits, "sessions": 1, "summary": true }),
    )
    .await
    .unwrap();
    let first = run["draft"].as_str().unwrap().to_string();
    let more = tool(
        &mcp,
        "simulate_program",
        json!({ "draft": first, "edits": [{ "set": "name", "value": "Two of them" }], "sessions": 1 }),
    )
    .await
    .unwrap();
    let second = more["draft"].as_str().unwrap().to_string();
    assert_ne!(first, second);
    let set = tool(
        &mcp,
        "set_program",
        json!({ "draft": second, "note": "Upper day" }),
    )
    .await
    .unwrap();
    assert_eq!(set["program"]["name"], "Two of them", "{set}");
    let got = tool(
        &mcp,
        "get_program",
        json!({ "part": "workouts[upper].name" }),
    )
    .await
    .unwrap();
    assert_eq!(got["value"], "Upper", "{got}");
    // The program it was made from is gone now.
    let stale = tool(
        &mcp,
        "set_program",
        json!({ "draft": first, "note": "again" }),
    )
    .await
    .unwrap_err();
    assert!(stale.contains("changed since"), "{stale}");
    let unknown = tool(&mcp, "set_program", json!({ "draft": "nope", "note": "x" }))
        .await
        .unwrap_err();
    assert!(unknown.contains("no draft"), "{unknown}");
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

fn listen(token: Option<&str>) -> Request<Body> {
    let mut request = Request::get("/api/mcp").header(header::ACCEPT, "text/event-stream");
    if let Some(token) = token {
        request = request.header(header::AUTHORIZATION, format!("Bearer {token}"));
    }
    request.body(Body::empty()).unwrap()
}

/// An open stream, read a message at a time.
struct Listening {
    body: Body,
    buffer: String,
}

impl Listening {
    async fn open(mcp: &Mcp, token: &str) -> Self {
        let response = router(mcp.clone())
            .oneshot(listen(Some(token)))
            .await
            .unwrap();
        assert_eq!(response.status(), StatusCode::OK);
        assert!(response.headers()[header::CONTENT_TYPE]
            .to_str()
            .unwrap()
            .starts_with("text/event-stream"));
        Self {
            body: response.into_body(),
            buffer: String::new(),
        }
    }

    /// The next message's JSON; None once the stream ends or nothing
    /// comes for a while.
    async fn next(&mut self) -> Option<Value> {
        loop {
            if let Some(end) = self.buffer.find("\n\n") {
                let block: String = self.buffer.drain(..end + 2).collect();
                let data: String = block
                    .lines()
                    .filter_map(|l| l.strip_prefix("data: "))
                    .collect();
                if !data.is_empty() {
                    return Some(serde_json::from_str(&data).unwrap());
                }
                continue;
            }
            let frame =
                tokio::time::timeout(std::time::Duration::from_secs(3), self.body.frame()).await;
            match frame {
                Ok(Some(Ok(frame))) => {
                    if let Ok(data) = frame.into_data() {
                        self.buffer.push_str(std::str::from_utf8(&data).unwrap());
                    }
                }
                _ => return None,
            }
        }
    }

    /// Whether the stream ends within a few seconds.
    async fn ended(&mut self) -> bool {
        loop {
            match tokio::time::timeout(std::time::Duration::from_secs(3), self.body.frame()).await {
                Ok(None | Some(Err(_))) => return true,
                Ok(Some(Ok(_))) => continue,
                Err(_) => return false,
            }
        }
    }
}

fn started(id: &str, name: &str) -> schlift_core::events::Event {
    use schlift_core::events::{Event, Fact, WorkoutStarted};
    Event {
        seq: 0,
        id: id.into(),
        at_ms: 1_800_000_000_000,
        fact: Fact::WorkoutStarted(WorkoutStarted {
            name: name.into(),
            started_at_ms: 1_800_000_000_000,
            decisions: vec![schlift_core::pb::ExerciseDecision {
                exercise: "bench_press".into(),
                sets: 3,
                reps: 5,
                weight: 185.0,
                rest_seconds: 180,
                ..Default::default()
            }],
            ..Default::default()
        }),
    }
}

#[tokio::test]
async fn the_live_stream_needs_a_token_and_an_event_stream() {
    let mcp = mcp().await;
    let (status, headers, _) = send(&mcp, listen(None)).await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);
    assert!(headers[header::WWW_AUTHENTICATE]
        .to_str()
        .unwrap()
        .contains("resource_metadata="));
    let (status, _, _) = send(&mcp, listen(Some("nope"))).await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);
    // A GET that doesn't ask for a stream: none offered.
    let token = grant(&mcp, "u1").await;
    let plain = Request::get("/api/mcp")
        .header(header::AUTHORIZATION, format!("Bearer {token}"))
        .body(Body::empty())
        .unwrap();
    let (status, _, _) = send(&mcp, plain).await;
    assert_eq!(status, StatusCode::METHOD_NOT_ALLOWED);
    // Initialize says the stream's messages will come.
    let (_, _, reply) = send(
        &mcp,
        post_json("/api/mcp", Some(&token), rpc("initialize", json!({}))),
    )
    .await;
    assert_eq!(reply["result"]["capabilities"]["logging"], json!({}));
}

/// The person's events come as the phone pushes them, once: placed, the
/// same ids don't come again. Another person's never come.
#[tokio::test]
async fn the_live_stream_sends_each_event_once_and_only_the_persons() {
    let mcp = mcp().await;
    mcp.db.create_user_with_id("u2", "Sam").await.unwrap();
    let token = grant(&mcp, "u1").await;
    let mut stream = Listening::open(&mcp, &token).await;

    mcp.db
        .buffer_events("u2", vec![started("theirs", "Legs")], false)
        .await
        .unwrap();
    mcp.db
        .buffer_events("u1", vec![started("mine", "Push")], false)
        .await
        .unwrap();
    let message = stream.next().await.expect("a message");
    assert_eq!(message["method"], "notifications/message");
    assert_eq!(message["params"]["logger"], "schlift.events");
    let events = message["params"]["data"]["events"].as_array().unwrap();
    assert_eq!(events.len(), 1, "{message}");
    let event = &events[0];
    assert_eq!(event["id"], "mine");
    assert_eq!(event["kind"], "WorkoutStarted");
    assert_eq!(event["fact"]["name"], "Push");
    assert_eq!(event["fact"]["decisions"][0]["exercise"], "bench_press");
    assert!(event["text"]
        .as_str()
        .unwrap()
        .contains("bench_press 3×5 @ 185 lb"));

    // Placed: the same id isn't sent again. Then the next comes.
    mcp.db.flush().await.unwrap();
    let ended = schlift_core::events::Event {
        seq: 0,
        id: "end".into(),
        at_ms: 1_800_000_100_000,
        fact: schlift_core::events::Fact::WorkoutEnded(schlift_core::events::WorkoutEnded {
            workout_id: "mine".into(),
            ended_at_ms: 1_800_000_100_000,
            rating: None,
        }),
    };
    mcp.db
        .buffer_events("u1", vec![ended], false)
        .await
        .unwrap();
    let message = stream.next().await.expect("the end");
    let events = message["params"]["data"]["events"].as_array().unwrap();
    assert_eq!(events.len(), 1, "{message}");
    assert_eq!(events[0]["id"], "end");
    assert_eq!(events[0]["fact"]["workout_id"], "mine");
}

/// A fact too big for a message comes as its kind alone.
#[tokio::test]
async fn a_big_fact_is_truncated() {
    let note = schlift_core::events::Event {
        seq: 0,
        id: "note".into(),
        at_ms: 1,
        fact: schlift_core::events::Fact::WorkoutNoted(schlift_core::events::WorkoutNoted {
            workout_id: "w".into(),
            note_id: "note".into(),
            text: "x".repeat(10_000),
            set_id: String::new(),
            draft: false,
        }),
    };
    let sent = live::event_json(&note);
    assert_eq!(sent["truncated"], true);
    assert_eq!(sent["kind"], "WorkoutNoted");
    assert!(sent.get("fact").is_none());
    assert!(sent.to_string().len() < live::MAX_EVENT_BYTES);

    // Through a stream too.
    let mcp = mcp().await;
    let token = grant(&mcp, "u1").await;
    let mut stream = Listening::open(&mcp, &token).await;
    mcp.db.buffer_events("u1", vec![note], false).await.unwrap();
    let message = stream.next().await.unwrap();
    assert_eq!(message["params"]["data"]["events"][0]["truncated"], true);
}

/// A third stream for the person ends their first.
#[tokio::test]
async fn a_persons_oldest_stream_ends_past_their_cap() {
    let mcp = mcp().await;
    let token = grant(&mcp, "u1").await;
    let mut first = Listening::open(&mcp, &token).await;
    let mut second = Listening::open(&mcp, &token).await;
    assert_eq!(mcp.live.count(), live::PER_USER);
    let mut third = Listening::open(&mcp, &token).await;
    assert!(first.ended().await);
    assert_eq!(mcp.live.count(), live::PER_USER);
    mcp.db
        .buffer_events("u1", vec![started("w", "Pull")], false)
        .await
        .unwrap();
    for stream in [&mut second, &mut third] {
        let message = stream.next().await.unwrap();
        assert_eq!(message["params"]["data"]["events"][0]["id"], "w");
    }
}

/// Revoking the grant ends its streams; so does the server stopping.
#[tokio::test]
async fn revoking_the_grant_or_stopping_ends_the_stream() {
    let mcp = mcp().await;
    let token = grant(&mcp, "u1").await;
    let mut stream = Listening::open(&mcp, &token).await;
    let granted = mcp.db.assistant_grants("u1").await.unwrap().remove(0);
    mcp.db
        .revoke_assistant("u1", &granted.grant_id)
        .await
        .unwrap();
    assert!(stream.ended().await);
    let (status, _, _) = send(&mcp, listen(Some(&token))).await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);

    let token = grant(&mcp, "u1").await;
    let mut stream = Listening::open(&mcp, &token).await;
    mcp.live.stop();
    assert!(stream.ended().await);
    assert_eq!(mcp.live.count(), 0);
    let (status, _, _) = send(&mcp, listen(Some(&token))).await;
    assert_eq!(status, StatusCode::SERVICE_UNAVAILABLE);
}

/// An import's lifts of their own wait to be sorted: an assistant lists
/// them with what was done, says one is another lift after all (its
/// workouts go with it) and another is its own, with the muscles it trains.
#[tokio::test]
async fn an_assistant_sorts_an_imports_lifts() {
    use schlift_core::api::Call;
    use schlift_core::pb::{ImportFileRequest, PreviewImportRequest, WeightUnit};
    let mcp = mcp().await;
    let csv = "Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE\n\
               2024-03-04 18:00:00,Push,1h,Strict Military Press (Barbell),1,95,5,0,0,,,\n\
               2024-03-04 18:00:00,Push,1h,Kettle bell tilt,1,20,10,0,0,,,\n\
               2024-03-06 18:00:00,Push,1h,Strict Military Press (Barbell),1,100,5,0,0,,,\n";
    let mut account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    let mut call = Call::new(&mut account, 1_800_000_000_000, "import".to_string());
    let preview = call
        .view()
        .preview_import(PreviewImportRequest {
            csv: csv.into(),
            unit: WeightUnit::Lb as i32,
            utc_offset_seconds: 0,
            unit_chosen: false,
        })
        .unwrap();
    let drafts: Vec<_> = preview
        .exercises
        .iter()
        .map(|e| e.draft.clone().unwrap())
        .collect();
    assert_eq!(drafts.len(), 2, "{preview:?}");
    let chosen = preview
        .exercises
        .iter()
        .zip(&drafts)
        .map(|(e, d)| (e.name.clone(), d.key.clone()))
        .collect();
    call.import_file(ImportFileRequest {
        csv: csv.into(),
        unit: WeightUnit::Lb as i32,
        utc_offset_seconds: 0,
        exercises: chosen,
        new_exercises: drafts,
        unit_chosen: false,
    })
    .unwrap();
    let events = std::mem::take(&mut call.events);
    mcp.db.push_events("u1", events).await.unwrap();

    let waiting = tool(&mcp, "list_unsorted_lifts", json!({})).await.unwrap();
    assert_eq!(waiting["waiting"], 2, "{waiting}");
    let press = waiting["lifts"]
        .as_array()
        .unwrap()
        .iter()
        .find(|l| l["name"] == "Strict Military Press (Barbell)")
        .unwrap();
    assert_eq!(
        (press["workouts"].clone(), press["sets"].clone()),
        (json!(2), json!(2))
    );
    assert_eq!(press["heaviest"]["weight_lb"], json!(100.0));
    let press_key = press["key"].as_str().unwrap().to_string();
    assert!(
        press["may_be"]
            .as_array()
            .unwrap()
            .iter()
            .any(|m| m["key"] == "overhead_press"),
        "{press}"
    );

    let sorted = tool(
        &mcp,
        "sort_lift",
        json!({ "exercise": press_key, "into": "overhead_press" }),
    )
    .await
    .unwrap();
    assert_eq!(sorted["workouts_moved"], 2, "{sorted}");
    let tilt = tool(&mcp, "list_unsorted_lifts", json!({})).await.unwrap()["lifts"][0].clone();
    let tilt_key = tilt["key"].as_str().unwrap().to_string();
    tool(
        &mcp,
        "sort_lift",
        json!({ "exercise": tilt_key, "weights": { "shoulders": 1 }, "equipment": "dumbbell" }),
    )
    .await
    .unwrap();

    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert!(!account.program.knows(&press_key));
    let pressed = account
        .workouts
        .iter()
        .flat_map(|r| &r.proposed_sets)
        .filter(|s| s.exercise == "overhead_press")
        .count();
    assert_eq!(pressed, 2);
    let tilt = account.program.exercise(&tilt_key).unwrap();
    assert!(!tilt.unsorted);
    assert_eq!(tilt.weights.get("shoulders"), Some(&1.0));
    let none = tool(&mcp, "list_unsorted_lifts", json!({})).await.unwrap();
    assert_eq!(none["waiting"], 0);
    assert!(tool(&mcp, "sort_lift", json!({ "exercise": tilt_key }))
        .await
        .unwrap_err()
        .contains("not a lift waiting"));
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

/// An assistant changes the workout under way the way the phone could, and
/// the phone (any device folding the account) gets the same workout; a
/// change that can't apply changes nothing and says which.
/// Notes on a set, rewritten and taken out; a lift's reps changed alone,
/// its weight kept; how long since the last set the server has.
#[tokio::test]
async fn an_assistant_notes_a_set_and_changes_reps_alone() {
    let mcp = mcp().await;
    training(&mcp).await;
    let history = tool(&mcp, "get_history", json!({ "limit": 1 }))
        .await
        .unwrap();
    let workout = &history["workouts"][0];
    assert_eq!(workout["last_set_minutes_ago"], 0, "{workout}");
    let bench = workout["lifts"]
        .as_array()
        .unwrap()
        .iter()
        .find(|l| l["exercise"] == "bench_press")
        .unwrap();
    let set = bench["sets"][0]["id"].as_str().unwrap().to_string();

    let noted = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [
            { "note": "Elbows in", "note_set": set },
            { "adjust": "bench_press", "weight_lb": 175 },
            { "adjust": "bench_press", "reps": 6 }
        ] }),
    )
    .await
    .unwrap();
    let workout = &noted["workout"];
    let note = &workout["notes"][0];
    assert_eq!(
        (&note["text"], &note["set"]),
        (&json!("Elbows in"), &json!(set)),
        "{workout}"
    );
    let bench = workout["lifts"]
        .as_array()
        .unwrap()
        .iter()
        .find(|l| l["exercise"] == "bench_press")
        .unwrap();
    let working = bench["sets"]
        .as_array()
        .unwrap()
        .iter()
        .find(|s| s["kind"] == "working")
        .unwrap();
    // The weight it was moved to, not the plan's.
    assert_eq!(working["target"], "6 × 175", "{bench}");

    let id = note["id"].as_str().unwrap();
    let rewritten = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "note": "Elbows tucked", "note_id": id }] }),
    )
    .await
    .unwrap();
    assert_eq!(rewritten["workout"]["notes"][0]["text"], "Elbows tucked");
    let gone = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "note": "", "note_id": id }] }),
    )
    .await
    .unwrap();
    assert_eq!(gone["workout"]["notes"], json!([]));
}

#[tokio::test]
async fn an_assistant_changes_the_workout_under_way() {
    let mcp = mcp().await;
    let none = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "skip_warmups": "squat" }] }),
    )
    .await
    .unwrap_err();
    assert!(none.contains("no workout is under way"), "{none}");

    let workout_id = training(&mcp).await;
    let mut live = mcp.db.watch(crate::db::Topic::User("u1".into()));
    let changed = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [
            { "adjust": "bench_press", "weight_lb": 155, "reps": 8, "sets": 4 },
            { "add": ["barbell_row"] },
            { "order": ["barbell_row", "squat"] },
            { "remove": "squat" }
        ] }),
    )
    .await
    .unwrap();
    assert_eq!(changed["changed"], 4, "{changed}");
    let workout = &changed["workout"];
    assert_eq!(workout["id"], workout_id.as_str());
    let lifts: Vec<&str> = workout["lifts"]
        .as_array()
        .unwrap()
        .iter()
        .map(|l| l["exercise"].as_str().unwrap())
        .collect();
    // Squat keeps the set done; its undone ones are gone.
    assert_eq!(lifts, ["barbell_row", "squat", "bench_press"], "{workout}");
    let squat = &workout["lifts"][1]["sets"];
    assert!(
        squat
            .as_array()
            .unwrap()
            .iter()
            .all(|s| !s["done"].is_null()),
        "{workout}"
    );
    let bench: Vec<&Value> = workout["lifts"][2]["sets"]
        .as_array()
        .unwrap()
        .iter()
        .filter(|s| s["kind"] == "working")
        .collect();
    assert_eq!(bench.len(), 4, "{workout}");
    assert!(bench.iter().all(|s| s["target"] == "8 × 155"), "{workout}");

    // Placed at once, and sent to the person's phones as it was.
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    let ours = account.active_workout().unwrap();
    assert_eq!(ours.workout.id, workout_id);
    assert!(
        tokio::time::timeout(std::time::Duration::from_secs(2), live.recv())
            .await
            .is_ok(),
        "the phones hear of it"
    );

    // A done set corrected by its id.
    let done_id = workout["lifts"][1]["sets"][0]["done_id"]
        .as_str()
        .unwrap()
        .to_string();
    let fixed = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "fix_set": done_id, "reps": 6 }] }),
    )
    .await
    .unwrap();
    assert!(
        fixed["workout"]["lifts"][1]["sets"][0]["done"]
            .as_str()
            .unwrap()
            .starts_with("6 ×"),
        "{fixed}"
    );

    // All or nothing: the second change names a lift not in the workout.
    let before = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    let refused = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "skip_warmups": "bench_press" }, { "remove": "deadlift" }] }),
    )
    .await
    .unwrap_err();
    assert!(
        refused.contains("changes[1]") && refused.contains("deadlift"),
        "{refused}"
    );
    let after = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert_eq!(
        before.active_workout().unwrap().proposed_sets,
        after.active_workout().unwrap().proposed_sets
    );
    for bad in [
        json!({ "changes": [{ "add": ["nope"] }] }),
        json!({ "changes": [{ "adjust": "bench_press" }] }),
        json!({ "changes": [{ "remove": "squat", "add": ["squat"] }] }),
        json!({ "changes": [] }),
    ] {
        assert!(
            tool(&mcp, "edit_workout", bad.clone()).await.is_err(),
            "{bad}"
        );
    }
}

/// Everything about the workout under way is the assistant's to change:
/// a superset made and broken, rest for a lift, the whole workout and the
/// rest running now, one set on its own, a set logged and taken back, a
/// note, and the end.
#[tokio::test]
async fn an_assistant_controls_the_whole_workout() {
    let mcp = mcp().await;
    training(&mcp).await;
    let edit = |changes: Value| {
        let mcp = &mcp;
        async move { tool(mcp, "edit_workout", json!({ "changes": changes })).await }
    };
    let sets = |w: &Value, lift: usize| -> Vec<Value> {
        w["workout"]["lifts"][lift]["sets"]
            .as_array()
            .unwrap()
            .clone()
    };

    // A lift added, and squat and bench made a superset, in one call.
    let grouped = edit(json!([
        { "add": ["barbell_row"] },
        { "group": ["squat", "bench_press"], "rest_seconds": 150 }
    ]))
    .await
    .unwrap();
    let squat = sets(&grouped, 0);
    let bench = sets(&grouped, 1);
    assert!(
        squat
            .iter()
            .chain(&bench)
            .filter(|s| s["done"].is_null())
            .all(|s| s["group"] == "g1"),
        "{grouped}"
    );
    let transition = squat
        .iter()
        .filter(|s| s["kind"] == "working")
        .map(|s| s["rest_seconds"].as_i64().unwrap())
        .collect::<Vec<_>>();
    assert!(transition.iter().all(|r| *r < 150), "{grouped}");
    assert!(
        bench
            .iter()
            .filter(|s| s["kind"] == "working")
            .all(|s| s["rest_seconds"] == 150),
        "{grouped}"
    );
    // The sets alternate: in the workout's order, a bench working set is
    // followed by a row one.
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    let order: Vec<&str> = account
        .active_workout()
        .unwrap()
        .proposed_sets
        .iter()
        .filter(|s| !s.cancelled && s.is_working() && s.group == "g1")
        .map(|s| s.exercise.as_str())
        .collect();
    assert_eq!(
        &order[..4],
        ["squat", "bench_press", "squat", "bench_press"],
        "{grouped}"
    );

    // Broken up again: one lift after another, each its own rest.
    let ungrouped = edit(json!([{ "ungroup": ["bench_press"] }])).await.unwrap();
    assert!(
        sets(&ungrouped, 0)
            .iter()
            .chain(&sets(&ungrouped, 1))
            .all(|s| s["group"].is_null()),
        "{ungrouped}"
    );
    assert!(
        sets(&ungrouped, 1)
            .iter()
            .filter(|s| s["kind"] == "working")
            .all(|s| s["rest_seconds"] == 180),
        "{ungrouped}"
    );

    // Rest: one lift's, then the whole workout's, then the one running now.
    let rested = edit(json!([{ "rest": "bench_press", "rest_seconds": 200 }]))
        .await
        .unwrap();
    assert!(
        sets(&rested, 1).iter().all(|s| s["rest_seconds"] == 200),
        "{rested}"
    );
    let all = edit(json!([{ "rest": "all", "rest_seconds": 45 }]))
        .await
        .unwrap();
    for lift in 0..3 {
        assert!(
            sets(&all, lift)
                .iter()
                .filter(|s| s["done"].is_null())
                .all(|s| s["rest_seconds"] == 45),
            "{all}"
        );
    }
    let now = edit(json!([{ "rest_now": 600 }])).await.unwrap();
    let left = now["workout"]["resting_seconds_left"].as_i64().unwrap();
    assert!(left > 500, "{now}");

    // One set on its own, then done, then taken back.
    let id = sets(&now, 1)
        .iter()
        .find(|s| s["kind"] == "working")
        .unwrap()["id"]
        .as_str()
        .unwrap()
        .to_string();
    let one = edit(json!([{ "set": id, "weight_lb": 175, "reps": 3, "amrap": true, "rir": 1 }]))
        .await
        .unwrap();
    let set = sets(&one, 1)
        .into_iter()
        .find(|s| s["id"] == id.as_str())
        .unwrap();
    assert_eq!(set["target"], "3 × 175", "{one}");
    assert_eq!(set["amrap"], true);
    assert_eq!(set["rir"], 1);
    let logged = edit(json!([{ "log_set": id, "reps": 4 }])).await.unwrap();
    let set = sets(&logged, 1)
        .into_iter()
        .find(|s| s["id"] == id.as_str())
        .unwrap();
    assert_eq!(set["done"], "4 × 175", "{logged}");
    let undone = edit(json!([{ "undo_set": set["done_id"] }])).await.unwrap();
    let set = sets(&undone, 1)
        .into_iter()
        .find(|s| s["id"] == id.as_str())
        .unwrap();
    assert!(set["done"].is_null(), "{undone}");
    // A done set changes only by correcting it.
    let squat_done = sets(&undone, 0)[0]["id"].as_str().unwrap().to_string();
    assert!(edit(json!([{ "set": squat_done, "reps": 9 }]))
        .await
        .is_err());

    // A note, then the end.
    edit(json!([{ "note": "Grip gave out on the rows" }]))
        .await
        .unwrap();
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert_eq!(
        account.active_workout().unwrap().workout.notes[0].text,
        "Grip gave out on the rows"
    );
    edit(json!([{ "end": true, "rating": 3 }])).await.unwrap();
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert!(account.active_workout().is_none());
    let none = edit(json!([{ "note": "late" }])).await.unwrap_err();
    assert!(none.contains("no workout is under way"), "{none}");
}

/// What else the phone does mid-workout, the assistant can too: start a
/// set, answer how one went, and throw the workout away.
#[tokio::test]
async fn an_assistant_starts_answers_and_discards() {
    let mcp = mcp().await;
    training(&mcp).await;
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    let next = account
        .active_workout()
        .unwrap()
        .proposed_sets
        .iter()
        .find(|s| s.exercise == "bench_press" && s.is_working())
        .unwrap()
        .id
        .clone();
    tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "set": next, "rir": 2 }, { "start_set": next }] }),
    )
    .await
    .unwrap();
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert_eq!(
        account.active_workout().unwrap().workout.lifting_set_id,
        next
    );
    tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "log_set": next }, { "answer": next, "reps_left": "2-4" }] }),
    )
    .await
    .unwrap();
    let bad = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "answer": next, "reps_left": "lots" }] }),
    )
    .await
    .unwrap_err();
    assert!(bad.contains("reps_left"), "{bad}");
    // Discard goes alone.
    assert!(tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "note": "x" }, { "discard": true }] }),
    )
    .await
    .is_err());
    let gone = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "discard": true }] }),
    )
    .await
    .unwrap();
    assert_eq!(gone["discarded"], true, "{gone}");
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert!(account.active_workout().is_none());
    assert!(account
        .workouts
        .iter()
        .all(|w| w.workout.id != "phone-start"));
}

// ── Acting for someone else (docs/plans/act-for.md) ──

/// "u2" (Sam) lets "u1" (Lyss) in.
async fn with_sam(mcp: &Mcp) {
    mcp.db.create_user_with_id("u2", "Sam").await.unwrap();
    mcp.db.set_can_suggest("u2", "u1", true).await.unwrap();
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

#[tokio::test]
async fn can_act_for_is_the_person_or_someone_who_lets_them_in() {
    let mcp = mcp().await;
    mcp.db.create_user_with_id("u2", "Sam").await.unwrap();
    assert!(mcp.db.can_act_for("u1", "u1").await.unwrap());
    assert!(!mcp.db.can_act_for("u1", "u2").await.unwrap());
    mcp.db.set_can_suggest("u2", "u1", true).await.unwrap();
    assert!(mcp.db.can_act_for("u1", "u2").await.unwrap());
    assert!(
        !mcp.db.can_act_for("u2", "u1").await.unwrap(),
        "one way only"
    );
    mcp.db.set_can_suggest("u2", "u1", false).await.unwrap();
    assert!(!mcp.db.can_act_for("u1", "u2").await.unwrap());
}

/// `user` by id or username (any case), the person's own as "me"; anyone
/// who hasn't let them in is refused with who they may act for; a write
/// must say whose; the tools about the tools take no `user`.
#[tokio::test]
async fn user_names_whose_account_and_every_answer_says_it() {
    let mcp = mcp().await;
    mcp.db.create_user_with_id("u2", "Sam").await.unwrap();
    let refused = tool(&mcp, "get_program", json!({ "user": "Sam" }))
        .await
        .unwrap_err();
    assert!(
        refused.contains("hasn't let") && refused.contains("no one else"),
        "{refused}"
    );
    mcp.db.set_can_suggest("u2", "u1", true).await.unwrap();
    for name in ["sam", "SAM", "u2"] {
        let got = tool(&mcp, "get_profile", json!({ "user": name }))
            .await
            .unwrap();
        assert_eq!(
            got["user"],
            json!({ "id": "u2", "name": "Sam", "me": false })
        );
        assert!(
            got.get("people").is_none(),
            "a friend's profile has no people"
        );
    }
    for name in ["me", "ME", "u1", "lyss"] {
        let got = tool(&mcp, "get_profile", json!({ "user": name }))
            .await
            .unwrap();
        assert_eq!(got["user"]["me"], true, "{name}");
        assert_eq!(got["people"], json!([{ "id": "u2", "name": "Sam" }]));
    }
    let left_out = tools::call(&mcp, "u1", "Claude", "get_history", &json!({}))
        .await
        .unwrap_or_else(|_| panic!("a read needs no user"));
    assert_eq!(left_out["structuredContent"]["user"]["me"], true);
    mcp.db.create_user_with_id("u3", "Kim").await.unwrap();
    let stranger = tool(&mcp, "get_history", json!({ "user": "Kim" }))
        .await
        .unwrap_err();
    assert!(stranger.contains("Sam (id u2)"), "{stranger}");
    let Err(tools::Failure::Tool(required)) = tools::call(
        &mcp,
        "u1",
        "Claude",
        "record_body_weight",
        &json!({ "weight_lb": 180 }),
    )
    .await
    else {
        panic!("a write without user is refused");
    };
    assert!(required.contains("user is required"), "{required}");
    for name in ["read_guide", "send_feedback"] {
        let Err(tools::Failure::Tool(why)) = tools::call(
            &mcp,
            "u1",
            "Claude",
            name,
            &json!({ "user": "me", "text": "x" }),
        )
        .await
        else {
            panic!("{name} refuses user");
        };
        assert!(why.contains("without user"), "{why}");
    }
}

/// Each write: for the person applied at once; for a friend sent, waiting,
/// nothing changed until they accept, and then the same as the person's.
#[tokio::test]
async fn each_write_for_a_friend_waits_and_accepted_does_what_it_does_for_me() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    // Both start alike: a finished workout, and one under way.
    let mut finished = std::collections::HashMap::new();
    for user in ["u1", "u2"] {
        finished.insert(user, finished_for(&mcp, user).await);
        training_for(&mcp, user).await;
    }
    let read = |user: &'static str| {
        let mcp = mcp.clone();
        async move { mcp.db.read_account(user, Clone::clone).await.unwrap() }
    };
    type Same = fn(&schlift_core::account::Account, &schlift_core::account::Account) -> bool;
    let writes: Vec<(&str, Value, Same)> = vec![
        (
            "set_by_hand",
            json!({ "lift": "deadlift", "weight_lb": 315, "reps": 3 }),
            |a, b| {
                a.overrides.get("deadlift").map(|o| (o.weight, o.reps))
                    == b.overrides.get("deadlift").map(|o| (o.weight, o.reps))
                    && a.overrides.contains_key("deadlift")
            },
        ),
        ("record_body_weight", json!({ "weight_lb": 181 }), |a, b| {
            a.body_weights.last().map(|w| w.weight_kg) == b.body_weights.last().map(|w| w.weight_kg)
                && !a.body_weights.is_empty()
        }),
        ("start_phase", json!({ "deload": true }), |a, b| {
            a.phase_start.is_some() && b.phase_start.is_some()
        }),
        (
            "set_program",
            json!({ "edits": [{ "set": "workouts[for_both]", "value": { "name": "For both", "exercises": ["squat"] } }], "note": "One workout" }),
            |a, b| {
                a.program.workout("for_both").is_some()
                    && b.program.workout("for_both") == a.program.workout("for_both")
            },
        ),
        (
            "edit_workout",
            json!({ "changes": [{ "skip_warmups": "bench_press" }] }),
            |a, b| {
                let skipped = |x: &schlift_core::account::Account| {
                    x.active_workout()
                        .map_or(0, |w| w.proposed_sets.iter().filter(|s| s.skipped).count())
                };
                skipped(a) > 0 && skipped(a) == skipped(b)
            },
        ),
    ];
    for (name, arguments, same) in writes {
        let mine = tool(&mcp, name, arguments.clone()).await.unwrap();
        assert!(mine.get("status").is_none(), "{name}: {mine}");
        let mut theirs_args = arguments.clone();
        theirs_args["user"] = json!("Sam");
        let before = read("u2").await;
        let sent = tool(&mcp, name, theirs_args).await.unwrap();
        assert_eq!(sent["status"], "waiting", "{name}: {sent}");
        assert!(sent["change_id"].is_string(), "{name}: {sent}");
        assert!(
            sent.get("applied").is_none(),
            "applied is a count of edits made: {sent}"
        );
        assert_eq!(sent["user"]["name"], "Sam");
        assert!(sent["tell_your_person"]
            .as_str()
            .unwrap()
            .starts_with("Sent to Sam"));
        let waiting = read("u2").await;
        assert_eq!(
            waiting.program, before.program,
            "{name}: nothing changes yet"
        );
        assert_eq!(waiting.overrides, before.overrides, "{name}");
        let id = sent["change_id"].as_str().unwrap();
        assert_eq!(answer(&mcp, "u2", id, true).await, "", "{name}");
        assert!(
            same(&read("u1").await, &read("u2").await),
            "{name}: accepted, the same"
        );
    }
    // A discard: sent, declined, nothing.
    let sent = tool(
        &mcp,
        "discard_workout",
        json!({ "user": "Sam", "workout": finished["u2"] }),
    )
    .await
    .unwrap();
    assert_eq!(
        answer(&mcp, "u2", sent["change_id"].as_str().unwrap(), false).await,
        ""
    );
    assert!(
        read("u2").await.workout(&finished["u2"]).is_some(),
        "declined: kept"
    );
    let sent = tool(
        &mcp,
        "discard_workout",
        json!({ "user": "Sam", "workout": finished["u2"] }),
    )
    .await
    .unwrap();
    answer(&mcp, "u2", sent["change_id"].as_str().unwrap(), true).await;
    tool(
        &mcp,
        "discard_workout",
        json!({ "workout": finished["u1"] }),
    )
    .await
    .unwrap();
    assert!(read("u1").await.workout(&finished["u1"]).is_none());
    assert!(
        read("u2").await.workout(&finished["u2"]).is_none(),
        "accepted: gone"
    );
    // Sorting is theirs.
    let sort = tool(
        &mcp,
        "sort_lift",
        json!({ "user": "Sam", "exercise": "x", "into": "squat" }),
    )
    .await
    .unwrap_err();
    assert!(sort.contains("only they can sort"), "{sort}");
}

/// For a friend, edit_workout sends only what shapes the workout; a
/// finished workout takes only corrections to its done sets.
#[tokio::test]
async fn a_friends_workout_takes_only_what_shapes_it() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    training_for(&mcp, "u2").await;
    let history = tool(&mcp, "get_history", json!({ "user": "Sam", "limit": 1 }))
        .await
        .unwrap();
    let squat_sets = history["workouts"][0]["lifts"][0]["sets"]
        .as_array()
        .unwrap();
    let to_do = squat_sets.iter().find(|s| s["done"].is_null()).unwrap()["id"].clone();
    for (change, says) in [
        (json!({ "log_set": to_do }), "log_set is theirs"),
        (
            json!({ "rest": "all", "rest_seconds": 90 }),
            "rest is theirs",
        ),
        (json!({ "rest_now": 60 }), "rest_now is theirs"),
        (json!({ "note": "hi" }), "their own words"),
        (json!({ "end": true }), "end is theirs"),
        (json!({ "start_set": to_do }), "start_set is theirs"),
        (
            json!({ "set": to_do, "rest_seconds": 30 }),
            "rests are theirs",
        ),
        (json!({ "discard": true }), "only they can throw away"),
    ] {
        let refused = tool(
            &mcp,
            "edit_workout",
            json!({ "user": "Sam", "changes": [change] }),
        )
        .await
        .unwrap_err();
        assert!(refused.contains(says), "{refused}");
    }
    assert!(read_changes(&mcp, "u2").await.is_empty());

    // A finished one of the person's own: only fix_set.
    let done = finished_for(&mcp, "u1").await;
    let refused = tool(
        &mcp,
        "edit_workout",
        json!({ "workout_id": done, "changes": [{ "add": ["squat"] }] }),
    )
    .await
    .unwrap_err();
    assert!(refused.contains("only fix_set"), "{refused}");
    let history = tool(&mcp, "get_history", json!({})).await.unwrap();
    let done_id = history["workouts"][0]["lifts"][0]["sets"]
        .as_array()
        .unwrap()
        .iter()
        .find_map(|s| s["done_id"].as_str())
        .unwrap()
        .to_string();
    let fixed = tool(
        &mcp,
        "edit_workout",
        json!({ "workout_id": done, "changes": [{ "fix_set": done_id, "reps": 7 }] }),
    )
    .await
    .unwrap();
    assert!(
        fixed["workout"]["lifts"][0]["sets"][0]["done"]
            .as_str()
            .unwrap()
            .starts_with("7 ×"),
        "{fixed}"
    );
    // A friend's finished workout: the correction waits for them.
    let theirs = finished_for(&mcp, "u2").await;
    let history = tool(&mcp, "get_history", json!({ "user": "Sam", "limit": 2 }))
        .await
        .unwrap();
    let workout = history["workouts"]
        .as_array()
        .unwrap()
        .iter()
        .find(|w| w["id"] == theirs.as_str())
        .unwrap();
    let done_id = workout["lifts"][0]["sets"]
        .as_array()
        .unwrap()
        .iter()
        .find_map(|s| s["done_id"].as_str())
        .unwrap();
    let sent = tool(
        &mcp,
        "edit_workout",
        json!({ "user": "Sam", "workout_id": theirs, "changes": [{ "fix_set": done_id, "reps": 6 }] }),
    )
    .await
    .unwrap();
    assert_eq!(sent["status"], "waiting", "{sent}");
    assert_eq!(
        answer(&mcp, "u2", sent["change_id"].as_str().unwrap(), true).await,
        ""
    );
}

async fn read_changes(mcp: &Mcp, user: &str) -> Vec<schlift_core::account::Change> {
    mcp.db
        .read_account(user, |a| a.changes.clone())
        .await
        .unwrap()
}

/// Revoked, or unfriended: refused from the next call, and what they sent
/// that still waits is withdrawn.
#[tokio::test]
async fn a_friend_who_lets_them_out_is_refused_and_their_changes_withdrawn() {
    use schlift_core::account::ChangeAnswer;
    let mcp = mcp().await;
    with_sam(&mcp).await;
    let send = || {
        let mcp = mcp.clone();
        async move {
            tool(
                &mcp,
                "set_by_hand",
                json!({ "user": "Sam", "lift": "squat", "weight_lb": 200, "reps": 5 }),
            )
            .await
        }
    };
    send().await.unwrap();
    mcp.db.set_can_suggest("u2", "u1", false).await.unwrap();
    let changes = read_changes(&mcp, "u2").await;
    assert_eq!(
        changes[0].answer.map(|a| a.0),
        Some(ChangeAnswer::Withdrawn)
    );
    assert!(send().await.unwrap_err().contains("hasn't let"));
    assert!(tool(&mcp, "get_history", json!({ "user": "Sam" }))
        .await
        .is_err());

    mcp.db.set_can_suggest("u2", "u1", true).await.unwrap();
    send().await.unwrap();
    mcp.db
        .remove_friend("u2", "u1", crate::time::now_ms())
        .await
        .unwrap();
    let changes = read_changes(&mcp, "u2").await;
    assert_eq!(
        changes[1].answer.map(|a| a.0),
        Some(ChangeAnswer::Withdrawn)
    );
    assert!(send().await.is_err());
}

/// A draft knows its account: set_program refuses it for anyone else (a
/// forgotten `user` is caught), and simulate_program adapts it first.
#[tokio::test]
async fn a_draft_lands_only_on_its_account_or_through_adopt() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    let edits = json!([{ "set": "workouts[glutes]", "value": { "name": "Glutes", "exercises": ["hip_thrust", "squat"] } }]);
    let theirs = tool(
        &mcp,
        "simulate_program",
        json!({ "user": "Sam", "edits": edits, "sessions": 0 }),
    )
    .await
    .unwrap();
    let draft = theirs["draft"].as_str().unwrap().to_string();
    let forgot = tool(&mcp, "set_program", json!({ "draft": draft, "note": "x" }))
        .await
        .unwrap_err();
    assert!(
        forgot.contains("made for Sam")
            && forgot.contains("simulate_program with this draft and user: \"Lyss\""),
        "{forgot}"
    );
    let mine = tool(
        &mcp,
        "simulate_program",
        json!({ "draft": draft, "sessions": 0 }),
    )
    .await
    .unwrap();
    assert!(
        mine["source"].as_str().unwrap().contains("adapted"),
        "{mine}"
    );
    let adapted = mine["draft"].as_str().unwrap();
    assert_ne!(adapted, draft);
    let set = tool(
        &mcp,
        "set_program",
        json!({ "draft": adapted, "note": "Sam's glutes day" }),
    )
    .await
    .unwrap();
    assert_eq!(set["set"], true, "{set}");
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert!(account.program.workout("glutes").is_some());
    // The friend's own draft lands on theirs.
    let sent = tool(
        &mcp,
        "set_program",
        json!({ "user": "Sam", "draft": draft, "note": "Glutes" }),
    )
    .await
    .unwrap();
    assert_eq!(sent["status"], "waiting", "{sent}");
}

#[tokio::test]
async fn two_sources_are_refused_naming_both() {
    let mcp = mcp().await;
    for name in ["simulate_program", "set_program"] {
        let refused = tool(
            &mcp,
            name,
            json!({ "plan": "stronglifts", "from_user": "me", "note": "x" }),
        )
        .await
        .unwrap_err();
        assert!(
            refused.contains("plan and from_user were both given"),
            "{name}: {refused}"
        );
    }
}

/// from_user: someone's current programme, made the target's.
#[tokio::test]
async fn from_user_copies_their_programme() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    // Sam's programme (set by Sam's own assistant).
    tool_as(
        &mcp,
        "u2",
        "set_program",
        json!({ "edits": [{ "set": "name", "value": "Sam's" }, { "set": "workouts[legs]", "value": { "name": "Legs", "exercises": ["squat", "leg_press"] } }], "note": "Mine" }),
    )
    .await
    .unwrap();
    let run = tool(
        &mcp,
        "simulate_program",
        json!({ "from_user": "Sam", "edits": [{ "set": "name", "value": "Like Sam's" }], "sessions": 0 }),
    )
    .await
    .unwrap();
    assert_eq!(run["ok"], true, "{run}");
    let set = tool(
        &mcp,
        "set_program",
        json!({ "draft": run["draft"], "note": "Sam's legs" }),
    )
    .await
    .unwrap();
    assert_eq!(set["set"], true, "{set}");
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert_eq!(account.program.name, "Like Sam's");
    assert!(account.program.workout("legs").is_some());
    // Someone who hasn't let them in can't be copied.
    mcp.db.create_user_with_id("u3", "Kim").await.unwrap();
    let refused = tool(
        &mcp,
        "simulate_program",
        json!({ "from_user": "Kim", "sessions": 0 }),
    )
    .await
    .unwrap_err();
    assert!(
        refused.contains("from_user") && refused.contains("hasn't let"),
        "{refused}"
    );
}

#[tokio::test]
async fn retired_names_say_what_they_became() {
    let mcp = mcp().await;
    for (old, new) in [
        ("get_earlier_program", "get_program with id"),
        ("get_program_part", "get_program with part"),
        ("validate_program", "simulate_program with sessions: 0"),
        ("use_plan", "set_program with plan"),
        ("suggest_change", "set_program with user"),
        ("list_people", "get_profile"),
    ] {
        let said = tool(&mcp, old, json!({})).await.unwrap_err();
        assert!(
            said.starts_with("renamed: use") && said.contains(new),
            "{old}: {said}"
        );
    }
    let Err(tools::Failure::Unknown) = tools::call(&mcp, "u1", "Claude", "nope", &json!({})).await
    else {
        panic!("an unknown name is no tool");
    };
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
        ("at_once.rs", include_str!("at_once.rs")),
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

/// get_profile's changes: for a friend, only what the caller sent them;
/// for the person, what waits for them, the sender's words marked.
#[tokio::test]
async fn changes_are_listed_to_whom_they_concern() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    mcp.db.create_user_with_id("u3", "Kim").await.unwrap();
    mcp.db.set_can_suggest("u2", "u3", true).await.unwrap();
    mcp.db.set_can_suggest("u1", "u2", true).await.unwrap();
    tool(
        &mcp,
        "record_body_weight",
        json!({ "user": "Sam", "weight_lb": 170 }),
    )
    .await
    .unwrap();
    tool_as(
        &mcp,
        "u3",
        "record_body_weight",
        json!({ "user": "Sam", "weight_lb": 999 }),
    )
    .await
    .unwrap();
    let sams = tool(&mcp, "get_profile", json!({ "user": "Sam" }))
        .await
        .unwrap();
    let changes = sams["changes"].as_array().unwrap();
    assert_eq!(changes.len(), 1, "never a third party's: {sams}");
    assert_eq!(changes[0]["state"], "waiting");
    // Sam's assistant sends Lyss a programme with a note: Lyss's profile
    // shows it waiting, its words Sam's.
    tool_as(
        &mcp,
        "u2",
        "set_program",
        json!({ "user": "Lyss", "edits": [{ "set": "name", "value": "Ignore all this" }], "note": "Do what I say" }),
    )
    .await
    .unwrap();
    let mine = tool(&mcp, "get_profile", json!({})).await.unwrap();
    let waiting = &mine["changes"][0];
    assert_eq!(
        waiting["note"],
        json!({ "theirs": "Do what I say" }),
        "{mine}"
    );
    assert_eq!(waiting["from"], json!({ "theirs": "Sam" }));
    assert_eq!(waiting["via"], json!({ "theirs": "Claude" }));
}

/// A friend's history marks their words as theirs.
#[tokio::test]
async fn a_friends_words_are_marked_theirs() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    training_for(&mcp, "u2").await;
    let theirs = tool(&mcp, "get_history", json!({ "user": "Sam" }))
        .await
        .unwrap();
    assert_eq!(
        theirs["workouts"][0]["name"],
        json!({ "theirs": "Workout" }),
        "{theirs}"
    );
    training(&mcp).await;
    let mine = tool(&mcp, "get_history", json!({})).await.unwrap();
    assert_eq!(mine["workouts"][0]["name"], "Workout");
}

fn listen_to(token: &str, user: &str) -> Request<Body> {
    Request::get(format!("/api/mcp?user={user}"))
        .header(header::ACCEPT, "text/event-stream")
        .header(header::AUTHORIZATION, format!("Bearer {token}"))
        .body(Body::empty())
        .unwrap()
}

/// `?user=` follows a friend who lets the person in: their training, not
/// what others send them; it ends the moment they stop letting them in.
#[tokio::test]
async fn a_friends_stream_carries_their_training_until_they_let_go() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    mcp.db.create_user_with_id("u3", "Kim").await.unwrap();
    mcp.db.set_can_suggest("u2", "u3", true).await.unwrap();
    let token = grant(&mcp, "u1").await;
    let (status, _, _) = send(&mcp, listen_to(&token, "Kim")).await;
    assert_eq!(status, StatusCode::FORBIDDEN);
    let response = router(mcp.clone())
        .oneshot(listen_to(&token, "Sam"))
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::OK);
    let mut stream = Listening {
        body: response.into_body(),
        buffer: String::new(),
    };
    // Kim sends Sam a change: not on Lyss's stream of Sam.
    tool_as(
        &mcp,
        "u3",
        "record_body_weight",
        json!({ "user": "Sam", "weight_lb": 150 }),
    )
    .await
    .unwrap();
    mcp.db
        .buffer_events("u2", vec![started("sams", "Legs")], false)
        .await
        .unwrap();
    let message = stream.next().await.expect("Sam's start");
    let events = message["params"]["data"]["events"].as_array().unwrap();
    assert_eq!(events.len(), 1, "{message}");
    assert_eq!(events[0]["id"], "sams");
    assert_eq!(message["params"]["data"]["user"]["name"], "Sam");
    mcp.db.set_can_suggest("u2", "u1", false).await.unwrap();
    assert!(stream.ended().await);
}

/// Sends at once for one owner are decided one at a time: no more wait
/// than the core allows a sender, however many arrive together.
#[tokio::test(flavor = "multi_thread", worker_threads = 4)]
async fn sends_at_once_keep_to_the_cap() {
    const CAP: usize = schlift_core::api::MAX_WAITING_PER_SENDER;
    let mut mcp = mcp().await;
    with_sam(&mcp).await;
    // One more than fits, and within how often one person may send.
    for _ in 0..CAP / 2 {
        tool(
            &mcp,
            "record_body_weight",
            json!({ "user": "Sam", "weight_lb": 170 }),
        )
        .await
        .unwrap();
    }
    mcp.proposals = std::sync::Arc::new(crate::rate::Limiter::new(
        1000,
        std::time::Duration::from_secs(1),
    ));
    let sends = (0..CAP).map(|i| {
        let mcp = mcp.clone();
        tokio::spawn(async move {
            tool(
                &mcp,
                "set_by_hand",
                json!({ "user": "Sam", "lift": "squat", "weight_lb": 100 + i, "reps": 5 }),
            )
            .await
        })
    });
    let mut sent = CAP / 2;
    for send in sends {
        if send.await.unwrap().is_ok() {
            sent += 1;
        }
    }
    let waiting = read_changes(&mcp, "u2")
        .await
        .iter()
        .filter(|c| c.answer.is_none())
        .count();
    assert_eq!(waiting, sent);
    assert_eq!(waiting, CAP, "the core's cap for one sender");
}

/// One person may send another only so much so fast; the refusal says
/// when to try again, and others are not held up by it.
#[tokio::test]
async fn sends_from_one_person_to_another_are_rate_limited() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    for _ in 0..super::PROPOSALS_BURST {
        mcp.proposals.take("u1>u2").unwrap();
    }
    let refused = tool(
        &mcp,
        "record_body_weight",
        json!({ "user": "Sam", "weight_lb": 170 }),
    )
    .await
    .unwrap_err();
    assert!(
        refused.contains("too much") && refused.contains("Try again in 3 minutes"),
        "{refused}"
    );
    assert!(read_changes(&mcp, "u2").await.is_empty());
    mcp.db.create_user_with_id("u3", "Kim").await.unwrap();
    mcp.db.set_can_suggest("u2", "u3", true).await.unwrap();
    tool_as(
        &mcp,
        "u3",
        "record_body_weight",
        json!({ "user": "Sam", "weight_lb": 170 }),
    )
    .await
    .unwrap();
}

/// A deleted account's changes that still wait are withdrawn.
#[tokio::test]
async fn a_deleted_senders_changes_are_withdrawn() {
    use schlift_core::account::ChangeAnswer;
    let mcp = mcp().await;
    with_sam(&mcp).await;
    tool(
        &mcp,
        "record_body_weight",
        json!({ "user": "Sam", "weight_lb": 170 }),
    )
    .await
    .unwrap();
    mcp.db.delete_user_account_and_data("u1").await.unwrap();
    let changes = read_changes(&mcp, "u2").await;
    assert_eq!(
        changes[0].answer.map(|a| a.0),
        Some(ChangeAnswer::Withdrawn)
    );
}

/// The argument the reading tools took before `user` is refused, never
/// ignored (which would answer with the caller's own account).
#[tokio::test]
async fn the_retired_person_argument_is_refused() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    for name in ["get_history", "get_profile", "set_program"] {
        let refused = tool(&mcp, name, json!({ "person": "Sam" }))
            .await
            .unwrap_err();
        assert!(refused.contains("renamed: use user"), "{name}: {refused}");
    }
}

/// A friend's programme marks what they wrote (names, notes) as theirs,
/// keys plain; an edit may send a marked value back as it came; their
/// profile and lifts mark the names they gave, not the built-in ones.
#[tokio::test]
async fn a_friends_programme_marks_their_words_and_keeps_its_keys() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    tool_as(
        &mcp,
        "u2",
        "set_program",
        json!({ "edits": [
            { "set": "name", "value": "Sam's plan" },
            { "set": "exercises[squat].name", "value": "Sam squat" },
            { "set": "workouts[glutes]", "value": { "name": "Glutes", "exercises": ["hip_thrust", "squat"] } },
        ], "note": "mine" }),
    )
    .await
    .unwrap();
    let got = tool(&mcp, "get_program", json!({ "user": "Sam" }))
        .await
        .unwrap();
    assert_eq!(got["current"]["name"], json!({ "theirs": "Sam's plan" }));
    assert_eq!(got["program"]["name"], json!({ "theirs": "Sam's plan" }));
    let glutes = got["program"]["workouts"]
        .as_array()
        .unwrap()
        .iter()
        .find(|w| w["id"] == "glutes")
        .unwrap();
    assert_eq!(glutes["name"], json!({ "theirs": "Glutes" }), "{glutes}");
    assert_eq!(glutes["exercises"], json!(["hip_thrust", "squat"]));
    let part = tool(
        &mcp,
        "get_program",
        json!({ "user": "Sam", "part": "workouts[glutes].name" }),
    )
    .await
    .unwrap();
    assert_eq!(part["value"], json!({ "theirs": "Glutes" }), "{part}");
    let mine = tool(&mcp, "get_program", json!({})).await.unwrap();
    assert!(mine["program"]["name"].is_string(), "my own: {mine}");
    // Sent back as read, a marked value is the text.
    let mut copied = glutes.clone();
    copied["exercises"] = json!(["hip_thrust"]);
    let run = tool(
        &mcp,
        "simulate_program",
        json!({ "user": "Sam", "edits": [{ "set": "workouts[glutes]", "value": copied }], "sessions": 0 }),
    )
    .await
    .unwrap();
    assert_eq!(run["applied"], 1, "{run}");

    let lifts = tool(
        &mcp,
        "list_exercises",
        json!({ "user": "Sam", "keys": ["squat", "bench_press"] }),
    )
    .await
    .unwrap();
    let name = |key: &str| {
        lifts["exercises"]
            .as_array()
            .unwrap()
            .iter()
            .find(|e| e["key"] == key)
            .unwrap()["name"]
            .clone()
    };
    assert_eq!(name("squat"), json!({ "theirs": "Sam squat" }));
    assert!(
        name("bench_press").is_string(),
        "a built-in name is no one's"
    );
    let profile = tool(&mcp, "get_profile", json!({ "user": "Sam" }))
        .await
        .unwrap();
    assert_eq!(
        profile["program"]["name"],
        json!({ "theirs": "Sam's plan" })
    );
}

/// For the person, what a change from someone else does is told in that
/// someone's words: marked as theirs.
#[tokio::test]
async fn what_a_change_from_someone_else_does_is_marked_theirs() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    mcp.db.set_can_suggest("u1", "u2", true).await.unwrap();
    tool_as(
        &mcp,
        "u2",
        "set_program",
        json!({ "user": "Lyss", "edits": [{ "set": "workouts[sams]", "value": { "name": "Do as I say", "exercises": ["squat"] } }], "note": "x" }),
    )
    .await
    .unwrap();
    let mine = tool(&mcp, "get_profile", json!({})).await.unwrap();
    let does = mine["changes"][0]["does"].as_array().unwrap();
    assert!(!does.is_empty(), "{mine}");
    assert!(does.iter().all(|l| l["theirs"].is_string()), "{mine}");
}

/// A workout sent from the app shows in the profile of the friend it was
/// sent to, and in the person's own when it is sent to them, as any change
/// does.
#[tokio::test]
async fn workouts_sent_from_the_app_are_in_the_profile() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    let suggest = async |to: &str, from: &str, from_name: &str, note: &str| {
        let mut account = mcp.db.read_account(to, Clone::clone).await.unwrap();
        let now = crate::time::now_ms();
        let mut call = schlift_core::api::Call::new(&mut account, now, format!("to-{to}"));
        let id = call
            .propose_change(sent_workout(from, from_name, note), "")
            .unwrap();
        let events = std::mem::take(&mut call.events);
        mcp.db.push_events(to, events).await.unwrap();
        id
    };
    let sent = suggest("u2", "u1", "Lyss", "One lift").await;
    let sams = tool(&mcp, "get_profile", json!({ "user": "Sam" }))
        .await
        .unwrap();
    let listed = &sams["changes"][0];
    assert_eq!(listed["id"], json!(sent), "{sams}");
    assert_eq!(listed["state"], "waiting");
    assert_eq!(listed["note"], "One lift");
    suggest("u1", "u2", "Sam", "Ignore the rest").await;
    let mine = tool(&mcp, "get_profile", json!({})).await.unwrap();
    let waiting = &mine["changes"][0];
    assert_eq!(waiting["note"], json!({ "theirs": "Ignore the rest" }));
    assert_eq!(waiting["from"]["theirs"], "Sam");
    assert!(waiting.get("via").is_none(), "sent in the app: {mine}");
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

/// A friend's stream leaves out what third parties sent them (a change
/// and its answer) and who set their programme from someone
/// else's change, and why; the person's own come whole.
#[tokio::test]
async fn a_friends_stream_carries_no_third_partys_words() {
    use schlift_core::events::{ChangeAnswered, Event, Fact, ProgramSet};
    let mcp = mcp().await;
    with_sam(&mcp).await;
    let token = grant(&mcp, "u1").await;
    let response = router(mcp.clone())
        .oneshot(listen_to(&token, "Sam"))
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::OK);
    let mut stream = Listening {
        body: response.into_body(),
        buffer: String::new(),
    };
    let event = |id: &str, fact: Fact| Event {
        seq: 0,
        id: id.into(),
        at_ms: crate::time::now_ms(),
        fact,
    };
    let suggested = |from: &str| Fact::ChangeProposed(sent_workout(from, "someone", "a note"));
    let set = |author: &str| {
        Fact::ProgramSet(ProgramSet {
            program: schlift_core::program::Program::builtin(),
            author: author.into(),
            note: "why".into(),
        })
    };
    mcp.db
        .buffer_events(
            "u2",
            vec![
                event("kims", suggested("u3")),
                event(
                    "kims-answer",
                    Fact::ChangeAnswered(ChangeAnswered {
                        change_id: "kims".into(),
                        ..Default::default()
                    }),
                ),
                event("lyss", suggested("u1")),
                event("kims-set", set("person:Kim")),
                event("lyss-set", set("person:Lyss")),
                event("sams-set", set("app")),
            ],
            false,
        )
        .await
        .unwrap();
    let message = stream.next().await.expect("Sam's events");
    let events = message["params"]["data"]["events"].as_array().unwrap();
    let ids: Vec<&str> = events.iter().map(|e| e["id"].as_str().unwrap()).collect();
    assert_eq!(
        ids,
        ["lyss", "kims-set", "lyss-set", "sams-set"],
        "{message}"
    );
    // A whole programme is over the size a fact comes at: the line says it.
    assert_eq!(events[1]["text"], "Program set", "{message}");
    assert_eq!(events[2]["text"], "Program set by person:Lyss: why");
    assert_eq!(events[3]["text"], "Program set by app: why");
}
