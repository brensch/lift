//! The live stream, the person's own and a friend's.

use super::*;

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

fn listen_to(token: &str, user: &str) -> Request<Body> {
    Request::get(format!("/api/mcp?user={user}"))
        .header(header::ACCEPT, "text/event-stream")
        .header(header::AUTHORIZATION, format!("Bearer {token}"))
        .body(Body::empty())
        .unwrap()
}

/// `?user=` follows one of the person's friends: their training, not
/// what others send them; it ends the moment they remove the person from their friends.
#[tokio::test]
async fn a_friends_stream_carries_their_training_until_they_let_go() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    mcp.db.create_user_with_id("u3", "Kim").await.unwrap();
    mcp.db.befriend("u2", "u3").await.unwrap();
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
    mcp.db
        .remove_friend("u2", "u1", crate::time::now_ms())
        .await
        .unwrap();
    assert!(stream.ended().await);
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
