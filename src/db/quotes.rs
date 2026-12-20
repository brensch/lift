//! The motivational quotes people suggest, and the ones accepted.

use schlift::workout::v1::{Quote, QuoteStatus};
use sqlx::sqlite::SqliteRow;
use sqlx::Row;

use super::{DbResult, ServerDb};
use crate::time::now_ms;

/// Quotes one person may suggest in any hour.
pub const PER_HOUR: i64 = 3;
const HOUR_MS: i64 = 3_600_000;

const QUOTES: &str = "SELECT q.id, q.text, q.status, q.created_at_ms, u.username
    FROM quotes q JOIN users u ON u.id = q.user_id";

fn quotes(rows: &[SqliteRow]) -> DbResult<Vec<Quote>> {
    rows.iter()
        .map(|row| {
            Ok(Quote {
                id: row.try_get("id")?,
                text: row.try_get("text")?,
                username: row.try_get("username")?,
                status: row.try_get("status")?,
                created_at_ms: row.try_get("created_at_ms")?,
            })
        })
        .collect()
}

impl ServerDb {
    /// Keep a suggestion, waiting; None when they have made [PER_HOUR] in
    /// the last hour.
    pub async fn suggest_quote(&self, user_id: &str, text: &str) -> DbResult<Option<Quote>> {
        let now = now_ms();
        // Counted and written in one statement, so two at once can't both
        // be the last allowed.
        let kept = sqlx::query(
            "INSERT INTO quotes (user_id, text, created_at_ms)
             SELECT ?1, ?2, ?3
             WHERE (SELECT COUNT(*) FROM quotes
                    WHERE user_id = ?1 AND created_at_ms > ?4) < ?5",
        )
        .bind(user_id)
        .bind(text)
        .bind(now)
        .bind(now - HOUR_MS)
        .bind(PER_HOUR)
        .execute(&self.write_pool)
        .await?;
        if kept.rows_affected() == 0 {
            return Ok(None);
        }
        self.quote(kept.last_insert_rowid()).await
    }

    async fn quote(&self, id: i64) -> DbResult<Option<Quote>> {
        let rows = sqlx::query(sqlx::AssertSqlSafe(format!("{QUOTES} WHERE q.id = ?")))
            .bind(id)
            .fetch_all(&self.read_pool)
            .await?;
        Ok(quotes(&rows)?.pop())
    }

    /// What one person suggested, newest first, at most 100.
    pub async fn quotes_of(&self, user_id: &str) -> DbResult<Vec<Quote>> {
        let rows = sqlx::query(sqlx::AssertSqlSafe(format!(
            "{QUOTES} WHERE q.user_id = ? ORDER BY q.id DESC LIMIT 100"
        )))
        .bind(user_id)
        .fetch_all(&self.read_pool)
        .await?;
        quotes(&rows)
    }

    /// The accepted ones: 500 at most, at random when there are more.
    pub async fn accepted_quotes(&self) -> DbResult<Vec<Quote>> {
        let rows = sqlx::query(sqlx::AssertSqlSafe(format!(
            "{QUOTES} WHERE q.status = ? ORDER BY random() LIMIT 500"
        )))
        .bind(QuoteStatus::Accepted as i32)
        .fetch_all(&self.read_pool)
        .await?;
        quotes(&rows)
    }

    /// Everyone's, newest first, at most 500; the decided only if asked.
    pub async fn suggested_quotes(&self, decided: bool) -> DbResult<Vec<Quote>> {
        let rows = sqlx::query(sqlx::AssertSqlSafe(format!(
            "{QUOTES} WHERE ? OR q.status = ? ORDER BY q.id DESC LIMIT 500"
        )))
        .bind(decided)
        .bind(QuoteStatus::Waiting as i32)
        .fetch_all(&self.read_pool)
        .await?;
        quotes(&rows)
    }

    /// Decide on a quote: as it is after, whose it is, and whether this
    /// changed anything. None for no such quote.
    pub async fn decide_quote(
        &self,
        id: i64,
        status: QuoteStatus,
    ) -> DbResult<Option<(Quote, String, bool)>> {
        let changed = sqlx::query("UPDATE quotes SET status = ?1 WHERE id = ?2 AND status != ?1")
            .bind(status as i32)
            .bind(id)
            .execute(&self.write_pool)
            .await?
            .rows_affected()
            > 0;
        let user_id: Option<String> = sqlx::query_scalar("SELECT user_id FROM quotes WHERE id = ?")
            .bind(id)
            .fetch_optional(&self.read_pool)
            .await?;
        Ok(match (self.quote(id).await?, user_id) {
            (Some(quote), Some(user_id)) => Some((quote, user_id, changed)),
            _ => None,
        })
    }
}
