//! What went wrong in people's apps (`failures`), as their apps' logs told
//! it, and what the owner was told of it (`failure_alerts`).

use std::collections::HashMap;

use schlift::workout::v1::{AppFailure, FailureLog, GetFailureLogsRequest};

use super::{DbResult, ServerDb};

pub const DAY_MS: i64 = 86_400_000;

/// How long a log line is kept.
const LOG_DAYS: i64 = 30;
/// How long what failed is counted, once its line is gone.
const COUNT_DAYS: i64 = 180;

/// The rows one person can add in a day, of what needs fixing and, apart
/// from those, of what was to be expected. An app fails in a few ways a day;
/// without this one account could fill the page.
const ROWS_A_DAY: i64 = 20;

/// What makes two failures the same one, in any version: a line moves with
/// every edit above it, so it isn't part of this.
#[derive(Clone, Debug, PartialEq, Eq, Hash, sqlx::FromRow)]
pub struct What {
    pub tag: String,
    pub message: String,
    pub kind: String,
    pub file: String,
}

/// One failure in one version, over everyone.
#[derive(Clone, Debug, sqlx::FromRow)]
pub struct Stat {
    #[sqlx(flatten)]
    pub what: What,
    pub app_version: String,
    pub line: i64,
    pub expected: bool,
    /// Comma-separated.
    pub platforms: String,
    pub people: i64,
    pub count: i64,
    pub first_at_ms: i64,
    pub last_at_ms: i64,
}

/// One failure lately, over everyone and every version.
#[derive(Clone, Debug, sqlx::FromRow)]
pub struct Recent {
    #[sqlx(flatten)]
    pub what: What,
    /// Comma-separated.
    pub app_versions: String,
    /// Comma-separated.
    pub platforms: String,
    pub people: i64,
}

/// How many people something failed for on a day, in any version.
#[derive(Clone, Debug, sqlx::FromRow)]
pub struct Day {
    #[sqlx(flatten)]
    pub what: What,
    pub epoch_day: i64,
    pub people: i64,
}

/// What the owner was told, or is about to be.
#[derive(Clone, Debug, PartialEq, sqlx::FromRow)]
pub struct Alert {
    #[sqlx(flatten)]
    pub what: What,
    /// `NEW` or for `MORE` people, told at once; or new, told in the day's
    /// `DIGEST`.
    pub about: String,
    pub app_version: String,
    pub people: i64,
    pub told_at_ms: i64,
}

pub const NEW: &str = "new";
pub const MORE: &str = "more";
pub const DIGEST: &str = "digest";

impl ServerDb {
    /// Count already-checked failures for the day each last happened: how
    /// many were, past [`ROWS_A_DAY`] only those that had a row. An upload
    /// whose answer was lost is sent again, so a count can be too high; who
    /// it happened to can't.
    pub async fn record_failures(
        &self,
        user_id: &str,
        platform: &str,
        app_version: &str,
        failures: &[AppFailure],
        now_ms: i64,
    ) -> DbResult<usize> {
        if failures.is_empty() {
            return Ok(0);
        }
        let mut recorded = 0;
        let mut tx = self.write_pool.begin().await?;
        for f in failures {
            let done = sqlx::query(
                "INSERT INTO failures (user_id, epoch_day, app_version, platform, tag, message,
                     kind, file, line, expected, count, first_at_ms, last_at_ms, log, added_at_ms)
                 SELECT ?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13, ?14, ?15
                 WHERE (SELECT COUNT(*) FROM failures
                        WHERE user_id = ?1 AND expected = ?10 AND added_at_ms > ?16) < ?17
                    OR EXISTS (SELECT 1 FROM failures
                        WHERE tag = ?5 AND message = ?6 AND kind = ?7 AND file = ?8
                          AND app_version = ?3 AND line = ?9 AND epoch_day = ?2
                          AND user_id = ?1 AND platform = ?4)
                 ON CONFLICT DO UPDATE SET
                     count = count + excluded.count,
                     first_at_ms = MIN(first_at_ms, excluded.first_at_ms),
                     last_at_ms = MAX(last_at_ms, excluded.last_at_ms),
                     log = IIF(excluded.last_at_ms >= last_at_ms, excluded.log, log)",
            )
            .bind(user_id)
            .bind(f.last_at_ms.div_euclid(DAY_MS))
            .bind(app_version)
            .bind(platform)
            .bind(&f.tag)
            .bind(&f.message)
            .bind(&f.kind)
            .bind(&f.file)
            .bind(f.line)
            .bind(f.expected)
            .bind(f.count)
            .bind(f.first_at_ms)
            .bind(f.last_at_ms)
            .bind(&f.log)
            .bind(now_ms)
            .bind(now_ms - DAY_MS)
            .bind(ROWS_A_DAY)
            .execute(&mut *tx)
            .await?;
            recorded += done.rows_affected() as usize;
        }
        tx.commit().await?;
        Ok(recorded)
    }

    /// Each failure in each version since `since_day`.
    pub async fn failure_stats(&self, since_day: i64) -> DbResult<Vec<Stat>> {
        Ok(sqlx::query_as(
            "SELECT tag, message, kind, file, app_version, line, MIN(expected) AS expected,
                 GROUP_CONCAT(DISTINCT platform) AS platforms,
                 COUNT(DISTINCT user_id) AS people, SUM(count) AS count,
                 MIN(first_at_ms) AS first_at_ms, MAX(last_at_ms) AS last_at_ms
             FROM failures WHERE epoch_day >= ?
             GROUP BY tag, message, kind, file, app_version, line",
        )
        .bind(since_day)
        .fetch_all(&self.read_pool)
        .await?)
    }

    /// Every version each failure was seen in, of all that is kept.
    pub async fn failure_versions(&self) -> DbResult<HashMap<What, Vec<String>>> {
        #[derive(sqlx::FromRow)]
        struct Seen {
            #[sqlx(flatten)]
            what: What,
            app_version: String,
        }
        let rows: Vec<Seen> =
            sqlx::query_as("SELECT DISTINCT tag, message, kind, file, app_version FROM failures")
                .fetch_all(&self.read_pool)
                .await?;
        let mut versions: HashMap<What, Vec<String>> = HashMap::new();
        for seen in rows {
            versions
                .entry(seen.what)
                .or_default()
                .push(seen.app_version);
        }
        Ok(versions)
    }

    /// The latest log lines still kept of one failure.
    pub async fn failure_logs(
        &self,
        of: &GetFailureLogsRequest,
        limit: i64,
    ) -> DbResult<Vec<FailureLog>> {
        let rows: Vec<(String, String, i64, i64, String)> = sqlx::query_as(
            "SELECT u.username, f.platform, f.last_at_ms, f.count, f.log
             FROM failures f JOIN users u ON u.id = f.user_id
             WHERE f.tag = ? AND f.message = ? AND f.kind = ? AND f.file = ?
               AND f.app_version = ? AND f.line = ? AND f.log <> ''
             ORDER BY f.last_at_ms DESC LIMIT ?",
        )
        .bind(&of.tag)
        .bind(&of.message)
        .bind(&of.kind)
        .bind(&of.file)
        .bind(&of.app_version)
        .bind(of.line)
        .bind(limit)
        .fetch_all(&self.read_pool)
        .await?;
        Ok(rows
            .into_iter()
            .map(|(username, platform, at_ms, count, log)| FailureLog {
                username,
                platform,
                at_ms,
                count,
                log,
            })
            .collect())
    }

    /// What failed since `since_day` that wasn't to be expected.
    pub async fn recent_failures(&self, since_day: i64) -> DbResult<Vec<Recent>> {
        Ok(sqlx::query_as(
            "SELECT tag, message, kind, file, COUNT(DISTINCT user_id) AS people,
                 GROUP_CONCAT(DISTINCT platform) AS platforms,
                 GROUP_CONCAT(DISTINCT app_version) AS app_versions
             FROM failures WHERE epoch_day >= ? AND NOT expected
             GROUP BY tag, message, kind, file",
        )
        .bind(since_day)
        .fetch_all(&self.read_pool)
        .await?)
    }

    /// How many people each thing that wasn't to be expected failed for, by
    /// day, since `since_day`.
    pub async fn failure_days(&self, since_day: i64) -> DbResult<Vec<Day>> {
        Ok(sqlx::query_as(
            "SELECT tag, message, kind, file, epoch_day, COUNT(DISTINCT user_id) AS people
             FROM failures WHERE epoch_day >= ? AND NOT expected
             GROUP BY tag, message, kind, file, epoch_day",
        )
        .bind(since_day)
        .fetch_all(&self.read_pool)
        .await?)
    }

    /// Everything the owner was told, for as long as failures are counted.
    pub async fn failure_alerts(&self) -> DbResult<Vec<Alert>> {
        Ok(sqlx::query_as(
            "SELECT tag, message, kind, file, about, app_version, people, told_at_ms
             FROM failure_alerts",
        )
        .fetch_all(&self.read_pool)
        .await?)
    }

    pub async fn record_failure_alerts(&self, alerts: &[Alert]) -> DbResult<()> {
        let mut tx = self.write_pool.begin().await?;
        for alert in alerts {
            sqlx::query(
                "INSERT INTO failure_alerts
                     (tag, message, kind, file, about, app_version, people, told_at_ms)
                 VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
            )
            .bind(&alert.what.tag)
            .bind(&alert.what.message)
            .bind(&alert.what.kind)
            .bind(&alert.what.file)
            .bind(&alert.about)
            .bind(&alert.app_version)
            .bind(alert.people)
            .bind(alert.told_at_ms)
            .execute(&mut *tx)
            .await?;
        }
        tx.commit().await?;
        Ok(())
    }

    /// Drop the log lines, and later the counts, that are past their time.
    pub async fn forget_old_failures(&self, now_ms: i64) -> DbResult<()> {
        let today = now_ms.div_euclid(DAY_MS);
        let mut tx = self.write_pool.begin().await?;
        sqlx::query("UPDATE failures SET log = '' WHERE epoch_day < ? AND log <> ''")
            .bind(today - LOG_DAYS)
            .execute(&mut *tx)
            .await?;
        sqlx::query("DELETE FROM failures WHERE epoch_day < ?")
            .bind(today - COUNT_DAYS)
            .execute(&mut *tx)
            .await?;
        sqlx::query("DELETE FROM failure_alerts WHERE told_at_ms < ?")
            .bind(now_ms - COUNT_DAYS * DAY_MS)
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
        Ok(())
    }
}
