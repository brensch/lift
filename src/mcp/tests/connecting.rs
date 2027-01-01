//! An assistant connects: by registering, or by its metadata document.

use super::*;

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
    // One more once accounts count by small muscles.
    let one_more = mcp.small_muscles;
    assert_eq!(names.contains(&"get_muscles"), one_more);
    let names: Vec<&str> = names.into_iter().filter(|n| *n != "get_muscles").collect();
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
            "set_weight",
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
    let version = if mcp.small_muscles { 3 } else { 2 };
    assert_eq!(program["schema"], format!("schlift.program/v{version}"));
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
    let sent = structured(&set);
    assert_eq!(sent["status"], "waiting", "{set}");
    assert_eq!(answer(&mcp, "u1", change_id(sent), true).await, "");
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert_eq!(account.program.name, "From Claude");
    assert_eq!(account.programs.last().unwrap().author, "person:Lyss");
    // Set again, the first is earlier, and opens by its id.
    let (_, _, again) = send(
        &mcp,
        call(
            "set_program",
            json!({ "edits": [{ "set": "notes", "value": "Again" }], "note": "Again" }),
        ),
    )
    .await;
    let sent = structured(&again);
    assert_eq!(answer(&mcp, "u1", change_id(sent), true).await, "");
    let (_, _, now) = send(&mcp, call("get_program", json!({}))).await;
    let earlier = structured(&now)["earlier"][0]["id"].clone();
    assert!(earlier.is_string(), "{now}");
    let (_, _, opened) = send(&mcp, call("get_program", json!({ "id": earlier }))).await;
    assert_eq!(
        structured(&opened)["program"]["schema"],
        format!("schlift.program/v{version}")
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

/// Each call is counted for the admin page: whose assistant, the tool and
/// what came of it, and nothing of what was said.
#[tokio::test]
async fn each_tool_call_is_counted() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    let client = mcp
        .db
        .register_assistant("Claude", &[REDIRECT.into()])
        .await
        .unwrap();
    let tokens = mcp
        .db
        .grant_assistant(&crate::db::Consent {
            user_id: "u1".into(),
            client_id: client.client_id,
            redirect_uri: REDIRECT.into(),
            code_challenge: "c".into(),
            scope: SCOPE.into(),
        })
        .await
        .unwrap();
    for (name, arguments) in [
        ("get_profile", json!({})),
        ("get_history", json!({ "user": "Sam" })),
        (
            "record_body_weight",
            json!({ "user": "me", "weight_lb": 181 }),
        ),
        ("record_body_weight", json!({ "weight_lb": 181 })),
        ("use_plan", json!({})),
        ("my secret plan", json!({})),
    ] {
        let call = rpc(
            "tools/call",
            json!({ "name": name, "arguments": arguments }),
        );
        send(
            &mcp,
            post_json("/api/mcp", Some(&tokens.access_token), call),
        )
        .await;
    }
    let calls = mcp.db.tool_calls_since(0).await.unwrap();
    let seen: Vec<_> = calls
        .iter()
        .map(|c| (c.tool.as_str(), c.outcome, c.for_friend))
        .collect();
    use crate::db::Outcome::{Answered, Refused, Sent};
    assert_eq!(
        seen,
        [
            ("get_profile", Answered, false),
            ("get_history", Answered, true),
            ("record_body_weight", Sent, false),
            ("record_body_weight", Refused, false),
            ("use_plan", Refused, false),
            ("unknown", Refused, false),
        ]
    );
    assert!(calls
        .iter()
        .all(|c| c.username == "Lyss" && c.client_name == "Claude"));
    assert!(calls[0].answer_bytes > 100);
}
