//! The calls assistants make to the MCP tools (`tool_calls`): who, which
//! tool, what came of it and what it cost, for the admin page.

use super::{DbResult, ServerDb};

/// What came of a call.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Outcome {
    Answered,
    /// A change put to someone, waiting for their yes.
    Sent,
    /// Refused, with why.
    Refused,
    /// The server's own fault.
    Failed,
}

impl Outcome {
    fn slug(self) -> &'static str {
        match self {
            Outcome::Answered => "answered",
            Outcome::Sent => "sent",
            Outcome::Refused => "refused",
            Outcome::Failed => "failed",
        }
    }
}

impl From<String> for Outcome {
    fn from(slug: String) -> Self {
        match slug.as_str() {
            "answered" => Outcome::Answered,
            "sent" => Outcome::Sent,
            "refused" => Outcome::Refused,
            _ => Outcome::Failed,
        }
    }
}

/// One call, to be kept.
#[derive(Clone, Debug)]
pub struct ToolCall<'a> {
    /// Whose assistant called.
    pub user_id: &'a str,
    pub client_name: &'a str,
    pub tool: &'a str,
    pub outcome: Outcome,
    /// Answered about a friend's account.
    pub for_friend: bool,
    pub duration_ms: i64,
    /// The text it was answered with.
    pub answer_bytes: i64,
    pub called_at_ms: i64,
}

/// One call, as the admin page counts it.
#[derive(Clone, Debug, PartialEq, sqlx::FromRow)]
pub struct UsedTool {
    pub username: String,
    pub client_name: String,
    pub tool: String,
    #[sqlx(try_from = "String")]
    pub outcome: Outcome,
    pub for_friend: bool,
    pub duration_ms: i64,
    pub answer_bytes: i64,
    pub called_at_ms: i64,
}

/// An assistant someone has connected now.
#[derive(Clone, Debug, PartialEq, sqlx::FromRow)]
pub struct Connected {
    pub username: String,
    pub client_name: String,
    /// Unix seconds, both; `last_used_at` to within a few minutes.
    pub created_at: i64,
    pub last_used_at: i64,
}

impl ServerDb {
    pub async fn record_tool_call(&self, call: &ToolCall<'_>) -> DbResult<()> {
        sqlx::query(
            "INSERT INTO tool_calls (user_id, client_name, tool, outcome, for_friend,
                 duration_ms, answer_bytes, called_at_ms)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
        )
        .bind(call.user_id)
        .bind(call.client_name)
        .bind(call.tool)
        .bind(call.outcome.slug())
        .bind(call.for_friend)
        .bind(call.duration_ms)
        .bind(call.answer_bytes)
        .bind(call.called_at_ms)
        .execute(&self.write_pool)
        .await?;
        Ok(())
    }

    /// Everyone's calls since `since_ms`, oldest first.
    pub async fn tool_calls_since(&self, since_ms: i64) -> DbResult<Vec<UsedTool>> {
        Ok(sqlx::query_as(
            "SELECT u.username, c.client_name, c.tool, c.outcome, c.for_friend,
                 c.duration_ms, c.answer_bytes, c.called_at_ms
             FROM tool_calls c JOIN users u ON u.id = c.user_id
             WHERE c.called_at_ms >= ? ORDER BY c.called_at_ms, c.id",
        )
        .bind(since_ms)
        .fetch_all(&self.read_pool)
        .await?)
    }

    /// Every assistant connected now, whoever's, the latest used first.
    pub async fn connected_assistants(&self) -> DbResult<Vec<Connected>> {
        Ok(sqlx::query_as(
            "SELECT u.username, c.client_name, g.created_at, g.last_used_at
             FROM assistant_grants g
             JOIN users u ON u.id = g.user_id
             JOIN assistant_clients c ON c.client_id = g.client_id
             ORDER BY MAX(g.last_used_at, g.created_at) DESC",
        )
        .fetch_all(&self.read_pool)
        .await?)
    }
}
