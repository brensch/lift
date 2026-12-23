//! What assistants use: each tool call counted for the admin page
//! (`tool_calls`), never what it asked or was answered.

use std::sync::LazyLock;
use std::time::{Duration, Instant};

use serde_json::Value;

use super::tools::{self, Failure};
use super::{people, Mcp};
use crate::db::{Outcome, ToolCall};
use crate::rate::Limiter;

/// The calls counted for one person: far more than an assistant at work
/// makes, since each is a row kept. Past it they are answered, not counted.
static COUNTED: LazyLock<Limiter> = LazyLock::new(|| Limiter::new(5_000, Duration::from_secs(10)));

/// Count a call to `name` that began at `started` and came to `called`. A
/// call is answered whether or not it could be counted.
pub(super) async fn record(
    mcp: &Mcp,
    caller: &str,
    client_name: &str,
    name: &str,
    called: &Result<Value, Failure>,
    started: Instant,
) {
    let duration_ms = i64::try_from(started.elapsed().as_millis()).unwrap_or(i64::MAX);
    if !COUNTED.allow(caller) {
        return;
    }
    let (outcome, for_friend, answer_bytes) = match called {
        Ok(answer) => {
            let said = &answer["structuredContent"];
            let outcome = if said["status"] == people::WAITING {
                Outcome::Sent
            } else {
                Outcome::Answered
            };
            let text = answer["content"][0]["text"].as_str().unwrap_or_default();
            (outcome, said["user"]["me"] == false, text.len())
        }
        Err(Failure::Tool(why)) => (Outcome::Refused, false, why.len()),
        Err(Failure::Unknown) => (Outcome::Refused, false, 0),
        Err(Failure::Server(_)) => (Outcome::Failed, false, 0),
    };
    // A name no tool has is the assistant's own words: not kept.
    let tool = if tools::named(name) || people::retired(name).is_some() {
        name
    } else {
        "unknown"
    };
    let call = ToolCall {
        user_id: caller,
        client_name,
        tool,
        outcome,
        for_friend,
        duration_ms,
        answer_bytes: i64::try_from(answer_bytes).unwrap_or(i64::MAX),
        called_at_ms: crate::time::now_ms(),
    };
    if let Err(error) = mcp.db.record_tool_call(&call).await {
        tracing::error!(%error, tool, "counting an assistant's tool call");
    }
}
