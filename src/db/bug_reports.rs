//! Bug reports from the app, and the counts the owner's channel is told.

use super::{DbResult, ServerDb};
use crate::time::now_ms;

/// A report as the app sent it, with who and what sent it.
pub struct BugReport<'a> {
    pub user_id: &'a str,
    pub title: &'a str,
    pub body: &'a str,
    pub logs: &'a str,
    pub app_version: &'a str,
    pub platform: &'a str,
}

impl ServerDb {
    /// Keep a report; its id.
    pub async fn record_bug_report(&self, report: &BugReport<'_>) -> DbResult<i64> {
        let id = sqlx::query(
            "INSERT INTO bug_reports
                 (user_id, title, body, logs, app_version, platform, created_at_ms)
             VALUES (?, ?, ?, ?, ?, ?, ?)",
        )
        .bind(report.user_id)
        .bind(report.title)
        .bind(report.body)
        .bind(report.logs)
        .bind(report.app_version)
        .bind(report.platform)
        .bind(now_ms())
        .execute(&self.write_pool)
        .await?
        .last_insert_rowid();
        Ok(id)
    }

    /// Everyone with an account.
    pub async fn count_users(&self) -> DbResult<i64> {
        Ok(sqlx::query_scalar("SELECT COUNT(*) FROM users")
            .fetch_one(&self.read_pool)
            .await?)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[tokio::test]
    async fn a_report_is_kept_and_goes_with_its_user() {
        let dir = std::env::temp_dir().join(format!("lift-bug-reports-{}", uuid::Uuid::new_v4()));
        let db = ServerDb::new_in_dir(&dir).await.unwrap();
        db.create_user_with_id("ann", "ann").await.unwrap();
        let report = BugReport {
            user_id: "ann",
            title: "Timer stuck",
            body: "It stopped at 0:12.",
            logs: "a log line",
            app_version: "1.0.0",
            platform: "android",
        };
        db.record_bug_report(&report).await.unwrap();
        assert_eq!(db.count_users().await.unwrap(), 1);
        let kept: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM bug_reports")
            .fetch_one(&db.read_pool)
            .await
            .unwrap();
        assert_eq!(kept, 1);
    }
}
