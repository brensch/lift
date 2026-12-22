//! Bug reports from the app, and the counts the owner's channel is told.

use super::{DbResult, ServerDb};
use crate::time::now_ms;

/// Reports one person may send in any hour.
pub const PER_HOUR: i64 = 5;
const HOUR_MS: i64 = 3_600_000;

/// A report as the app sent it, with who and what sent it.
pub struct BugReport<'a> {
    pub user_id: &'a str,
    pub title: &'a str,
    pub body: &'a str,
    pub logs: &'a str,
    pub app_version: &'a str,
    pub platform: &'a str,
    /// A JPEG; empty for none.
    pub photo: &'a [u8],
}

impl ServerDb {
    /// Keep a report; its id, or None when they have sent [PER_HOUR] in the
    /// last hour.
    pub async fn record_bug_report(&self, report: &BugReport<'_>) -> DbResult<Option<i64>> {
        let now = now_ms();
        let mut tx = self.write_pool.begin().await?;
        // Counted and written in one statement, so two at once can't both
        // be the last allowed.
        let kept = sqlx::query(
            "INSERT INTO bug_reports
                 (user_id, title, body, logs, app_version, platform, created_at_ms)
             SELECT ?1, ?2, ?3, ?4, ?5, ?6, ?7
             WHERE (SELECT COUNT(*) FROM bug_reports
                    WHERE user_id = ?1 AND created_at_ms > ?8) < ?9",
        )
        .bind(report.user_id)
        .bind(report.title)
        .bind(report.body)
        .bind(report.logs)
        .bind(report.app_version)
        .bind(report.platform)
        .bind(now)
        .bind(now - HOUR_MS)
        .bind(PER_HOUR)
        .execute(&mut *tx)
        .await?;
        if kept.rows_affected() == 0 {
            return Ok(None);
        }
        let id = kept.last_insert_rowid();
        if !report.photo.is_empty() {
            sqlx::query("INSERT INTO bug_photos (report_id, jpeg) VALUES (?, ?)")
                .bind(id)
                .bind(report.photo)
                .execute(&mut *tx)
                .await?;
        }
        tx.commit().await?;
        Ok(Some(id))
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
            photo: b"\xff\xd8\xff jpeg",
        };
        db.record_bug_report(&report).await.unwrap().unwrap();
        assert_eq!(db.count_users().await.unwrap(), 1);
        let kept: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM bug_reports")
            .fetch_one(&db.read_pool)
            .await
            .unwrap();
        assert_eq!(kept, 1);
        let photos = || async {
            sqlx::query_scalar::<_, Vec<u8>>("SELECT jpeg FROM bug_photos")
                .fetch_all(&db.read_pool)
                .await
                .unwrap()
        };
        assert_eq!(photos().await, [report.photo]);
        db.delete_user_account_and_data("ann").await.unwrap();
        assert!(photos().await.is_empty());
    }

    #[tokio::test]
    async fn five_reports_an_hour_each() {
        let dir = std::env::temp_dir().join(format!("lift-bug-reports-{}", uuid::Uuid::new_v4()));
        let db = ServerDb::new_in_dir(&dir).await.unwrap();
        for user in ["ann", "bob"] {
            db.create_user_with_id(user, user).await.unwrap();
        }
        let send = |user_id| {
            let db = &db;
            async move {
                db.record_bug_report(&BugReport {
                    user_id,
                    title: "Stuck",
                    body: "",
                    logs: "",
                    app_version: "",
                    platform: "",
                    photo: b"",
                })
                .await
                .unwrap()
            }
        };
        for _ in 0..PER_HOUR {
            assert!(send("ann").await.is_some());
        }
        assert!(send("ann").await.is_none());
        assert!(send("bob").await.is_some());
        // An hour after the first, one more.
        sqlx::query("UPDATE bug_reports SET created_at_ms = created_at_ms - 3600001 WHERE id = 1")
            .execute(&db.write_pool)
            .await
            .unwrap();
        assert!(send("ann").await.is_some());
        assert!(send("ann").await.is_none());
    }
}
