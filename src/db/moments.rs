//! What people did in the app outside a workout that achievements count
//! (`schlift_core::gym_stats::Known`): the releases they used, the release
//! notes they opened, the changes of emoji, the first motivation sent, the
//! first quote accepted, the first share saved, and which workouts were the
//! first anyone finished on a release.

use schlift_core::gym_stats::Known;
use sqlx::Row;

use super::{DbResult, ServerDb};

/// The most of one kind kept for a person: more than any achievement
/// counts.
const MOST_OF_A_KIND: i64 = 1000;

/// The kinds of moment, as stored.
pub const RELEASE: &str = "release";
pub const RELEASE_NOTES: &str = "release_notes";
pub const EMOJI: &str = "emoji";
pub const MOTIVATION: &str = "motivation";
pub const QUOTE_ACCEPTED: &str = "quote_accepted";
/// They have been told of [`QUOTE_ACCEPTED`].
pub const QUOTE_SEEN: &str = "quote_seen";
pub const SHARE: &str = "share";
const FIRST: &str = "first";

impl ServerDb {
    /// `user_id` did `kind` at `at_ms`; whether that is news: `detail` is
    /// not one of theirs already.
    pub async fn record_moment(
        &self,
        user_id: &str,
        kind: &str,
        detail: &str,
        at_ms: i64,
    ) -> DbResult<bool> {
        let done = sqlx::query(
            "INSERT OR IGNORE INTO moments (user_id, kind, detail, at_ms)
             SELECT ?1, ?2, ?3, ?4
             WHERE (SELECT COUNT(*) FROM moments WHERE user_id = ?1 AND kind = ?2) < ?5",
        )
        .bind(user_id)
        .bind(kind)
        .bind(detail)
        .bind(at_ms)
        .bind(MOST_OF_A_KIND)
        .execute(&self.write_pool)
        .await?;
        Ok(done.rows_affected() > 0)
    }

    /// `workout_id` was finished on `release`: the first, unless anyone had
    /// one before. Admins, who have every release before it is out, never
    /// are.
    pub async fn claim_first(
        &self,
        user_id: &str,
        release: &str,
        workout_id: &str,
        at_ms: i64,
    ) -> DbResult<()> {
        sqlx::query(
            "INSERT OR IGNORE INTO moments (user_id, kind, detail, at_ms, workout_id)
             SELECT id, ?2, ?3, ?4, ?5 FROM users WHERE id = ?1 AND admin_since IS NULL",
        )
        .bind(user_id)
        .bind(FIRST)
        .bind(release)
        .bind(at_ms)
        .bind(workout_id)
        .execute(&self.write_pool)
        .await?;
        Ok(())
    }

    /// All the server knows of `user_id` that achievements count.
    pub async fn known(&self, user_id: &str) -> DbResult<Known> {
        let mut known = Known {
            company: self.trained_with(user_id).await?.into_values().collect(),
            ..Default::default()
        };
        let rows = sqlx::query(
            "SELECT kind, at_ms, workout_id FROM moments WHERE user_id = ? ORDER BY at_ms",
        )
        .bind(user_id)
        .fetch_all(&self.read_pool)
        .await?;
        for row in rows {
            let at_ms = row.get("at_ms");
            match row.get::<String, _>("kind").as_str() {
                RELEASE => known.releases.push(at_ms),
                RELEASE_NOTES => known.release_notes.push(at_ms),
                EMOJI => known.emoji_changes.push(at_ms),
                MOTIVATION => known.motivations.push(at_ms),
                QUOTE_ACCEPTED => known.quotes.push(at_ms),
                SHARE => known.shares.push(at_ms),
                FIRST => known.firsts.push(row.get("workout_id")),
                _ => {}
            }
        }
        Ok(known)
    }
}
