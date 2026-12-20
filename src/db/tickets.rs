//! Bug reports and feature requests as tickets: what each person sent
//! (`bug_reports`), what the owner said back, and whether it is closed.

use std::collections::HashMap;

use schlift::workout::v1::{AdminTicket, Ticket, TicketReply};
use sqlx::sqlite::SqliteRow;
use sqlx::Row;

use super::{DbResult, ServerDb};
use crate::time::now_ms;

const TICKETS: &str = "SELECT r.id, r.title, r.body, r.created_at_ms, r.app_version, r.platform,
        u.username, COALESCE(c.closed_at_ms, 0) AS closed_at_ms,
        EXISTS (SELECT 1 FROM bug_photos p WHERE p.report_id = r.id) AS has_photo
    FROM bug_reports r
    JOIN users u ON u.id = r.user_id
    LEFT JOIN closed_tickets c ON c.report_id = r.id";

fn ticket(row: &SqliteRow) -> Result<AdminTicket, sqlx::Error> {
    Ok(AdminTicket {
        ticket: Some(Ticket {
            id: row.try_get("id")?,
            title: row.try_get("title")?,
            body: row.try_get("body")?,
            created_at_ms: row.try_get("created_at_ms")?,
            has_photo: row.try_get("has_photo")?,
            closed_at_ms: row.try_get("closed_at_ms")?,
            replies: Vec::new(),
        }),
        username: row.try_get("username")?,
        app_version: row.try_get("app_version")?,
        platform: row.try_get("platform")?,
    })
}

impl ServerDb {
    /// What one person sent, newest first, at most 100.
    pub async fn tickets_of(&self, user_id: &str) -> DbResult<Vec<Ticket>> {
        let rows = sqlx::query(sqlx::AssertSqlSafe(format!(
            "{TICKETS} WHERE r.user_id = ? ORDER BY r.id DESC LIMIT 100"
        )))
        .bind(user_id)
        .fetch_all(&self.read_pool)
        .await?;
        let tickets = self.with_replies(&rows).await?;
        Ok(tickets.into_iter().filter_map(|t| t.ticket).collect())
    }

    /// Everyone's, newest first, at most 200; the closed only if asked.
    pub async fn tickets(&self, closed: bool) -> DbResult<Vec<AdminTicket>> {
        let rows = sqlx::query(sqlx::AssertSqlSafe(format!(
            "{TICKETS} WHERE ? OR c.report_id IS NULL ORDER BY r.id DESC LIMIT 200"
        )))
        .bind(closed)
        .fetch_all(&self.read_pool)
        .await?;
        self.with_replies(&rows).await
    }

    async fn with_replies(&self, rows: &[SqliteRow]) -> DbResult<Vec<AdminTicket>> {
        let mut tickets = rows.iter().map(ticket).collect::<Result<Vec<_>, _>>()?;
        let ids: Vec<i64> = tickets
            .iter()
            .filter_map(|t| Some(t.ticket.as_ref()?.id))
            .collect();
        let mut replies: HashMap<i64, Vec<TicketReply>> = HashMap::new();
        for row in sqlx::query(
            "SELECT report_id, body, at_ms FROM ticket_replies
             WHERE report_id IN (SELECT value FROM json_each(?)) ORDER BY id",
        )
        .bind(serde_json::to_string(&ids)?)
        .fetch_all(&self.read_pool)
        .await?
        {
            replies
                .entry(row.try_get("report_id")?)
                .or_default()
                .push(TicketReply {
                    body: row.try_get("body")?,
                    at_ms: row.try_get("at_ms")?,
                });
        }
        for t in tickets.iter_mut().filter_map(|t| t.ticket.as_mut()) {
            t.replies = replies.remove(&t.id).unwrap_or_default();
        }
        Ok(tickets)
    }

    /// The photo on a person's own ticket; None for no photo, or a ticket
    /// that isn't theirs.
    pub async fn ticket_photo_of(&self, user_id: &str, id: i64) -> DbResult<Option<Vec<u8>>> {
        Ok(sqlx::query_scalar(
            "SELECT p.jpeg FROM bug_photos p JOIN bug_reports r ON r.id = p.report_id
             WHERE r.id = ? AND r.user_id = ?",
        )
        .bind(id)
        .bind(user_id)
        .fetch_optional(&self.read_pool)
        .await?)
    }

    /// A ticket's photo (empty for none) and log; None for no such ticket.
    pub async fn ticket_files(&self, id: i64) -> DbResult<Option<(Vec<u8>, String)>> {
        let row = sqlx::query(
            "SELECT r.logs, p.jpeg FROM bug_reports r
             LEFT JOIN bug_photos p ON p.report_id = r.id WHERE r.id = ?",
        )
        .bind(id)
        .fetch_optional(&self.read_pool)
        .await?;
        Ok(match row {
            Some(row) => Some((
                row.try_get::<Option<Vec<u8>>, _>("jpeg")?
                    .unwrap_or_default(),
                row.try_get("logs")?,
            )),
            None => None,
        })
    }

    /// Say `body` (if anything) on a ticket and close or open it: the ticket
    /// after, whose it is, and whether this closed it. None for no such
    /// ticket.
    pub async fn answer_ticket(
        &self,
        id: i64,
        body: &str,
        close: bool,
    ) -> DbResult<Option<(AdminTicket, String, bool)>> {
        let now = now_ms();
        let mut tx = self.write_pool.begin().await?;
        let Some(user_id) =
            sqlx::query_scalar::<_, String>("SELECT user_id FROM bug_reports WHERE id = ?")
                .bind(id)
                .fetch_optional(&mut *tx)
                .await?
        else {
            return Ok(None);
        };
        if !body.is_empty() {
            sqlx::query("INSERT INTO ticket_replies (report_id, body, at_ms) VALUES (?, ?, ?)")
                .bind(id)
                .bind(body)
                .bind(now)
                .execute(&mut *tx)
                .await?;
        }
        let closed = if close {
            sqlx::query(
                "INSERT OR IGNORE INTO closed_tickets (report_id, closed_at_ms) VALUES (?, ?)",
            )
            .bind(id)
            .bind(now)
            .execute(&mut *tx)
            .await?
            .rows_affected()
                > 0
        } else {
            sqlx::query("DELETE FROM closed_tickets WHERE report_id = ?")
                .bind(id)
                .execute(&mut *tx)
                .await?;
            false
        };
        tx.commit().await?;
        let rows = sqlx::query(sqlx::AssertSqlSafe(format!("{TICKETS} WHERE r.id = ?")))
            .bind(id)
            .fetch_all(&self.read_pool)
            .await?;
        Ok(self
            .with_replies(&rows)
            .await?
            .pop()
            .map(|ticket| (ticket, user_id, closed)))
    }
}
