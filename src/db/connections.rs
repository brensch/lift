//! The training apps people send their workouts to (`crate::connect`): who
//! is connected to what, with what tokens, and what has been sent.

use super::*;

/// A person's link to one training app.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Link {
    pub user_id: String,
    pub service: String,
    pub athlete_id: String,
    pub athlete_name: String,
    pub access_token: String,
    pub refresh_token: String,
    /// When the access token runs out, unix seconds; 0 = never.
    pub expires_at: i64,
    pub connected_at_ms: i64,
}

/// A workout's last try at one service.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Upload {
    pub workout_id: String,
    pub state: String,
    pub remote_id: String,
    pub error: String,
    pub attempts: i64,
    pub updated_at_ms: i64,
}

type LinkRow = (String, String, String, String, String, String, i64, i64);

fn link(row: LinkRow) -> Link {
    Link {
        user_id: row.0,
        service: row.1,
        athlete_id: row.2,
        athlete_name: row.3,
        access_token: row.4,
        refresh_token: row.5,
        expires_at: row.6,
        connected_at_ms: row.7,
    }
}

const LINK_COLUMNS: &str = "user_id, service, athlete_id, athlete_name, access_token, \
     refresh_token, expires_at, connected_at_ms";

impl ServerDb {
    /// Connected (again): a link made over again keeps when it was first
    /// made, so reconnecting never sends old workouts.
    pub async fn save_link(&self, l: &Link) -> DbResult<()> {
        sqlx::query(
            "INSERT INTO connections (user_id, service, athlete_id, athlete_name, access_token,
                 refresh_token, expires_at, connected_at_ms) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
             ON CONFLICT (user_id, service) DO UPDATE SET athlete_id = excluded.athlete_id,
                 athlete_name = excluded.athlete_name, access_token = excluded.access_token,
                 refresh_token = excluded.refresh_token, expires_at = excluded.expires_at",
        )
        .bind(&l.user_id)
        .bind(&l.service)
        .bind(&l.athlete_id)
        .bind(&l.athlete_name)
        .bind(&l.access_token)
        .bind(&l.refresh_token)
        .bind(l.expires_at)
        .bind(l.connected_at_ms)
        .execute(&self.write_pool)
        .await?;
        Ok(())
    }

    /// New tokens for a link, refreshed.
    pub async fn refresh_link(
        &self,
        user_id: &str,
        service: &str,
        access_token: &str,
        refresh_token: &str,
        expires_at: i64,
    ) -> DbResult<()> {
        sqlx::query(
            "UPDATE connections SET access_token = ?, refresh_token = ?, expires_at = ?
             WHERE user_id = ? AND service = ?",
        )
        .bind(access_token)
        .bind(refresh_token)
        .bind(expires_at)
        .bind(user_id)
        .bind(service)
        .execute(&self.write_pool)
        .await?;
        Ok(())
    }

    pub async fn delete_link(&self, user_id: &str, service: &str) -> DbResult<()> {
        let mut tx = self.write_pool.begin().await?;
        sqlx::query("DELETE FROM connections WHERE user_id = ? AND service = ?")
            .bind(user_id)
            .bind(service)
            .execute(&mut *tx)
            .await?;
        sqlx::query("DELETE FROM connection_uploads WHERE user_id = ? AND service = ?")
            .bind(user_id)
            .bind(service)
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
        Ok(())
    }

    pub async fn links(&self, user_id: &str) -> DbResult<Vec<Link>> {
        let rows: Vec<LinkRow> = sqlx::query_as(sqlx::AssertSqlSafe(format!(
            "SELECT {LINK_COLUMNS} FROM connections WHERE user_id = ? ORDER BY service"
        )))
        .bind(user_id)
        .fetch_all(&self.read_pool)
        .await?;
        Ok(rows.into_iter().map(link).collect())
    }

    /// Everyone's links: for the sweep that sends what was missed.
    pub async fn all_links(&self) -> DbResult<Vec<Link>> {
        let rows: Vec<LinkRow> = sqlx::query_as(sqlx::AssertSqlSafe(format!(
            "SELECT {LINK_COLUMNS} FROM connections ORDER BY user_id, service"
        )))
        .fetch_all(&self.read_pool)
        .await?;
        Ok(rows.into_iter().map(link).collect())
    }

    /// What has been tried of a person's workouts at a service.
    pub async fn uploads(&self, user_id: &str, service: &str) -> DbResult<Vec<Upload>> {
        let rows: Vec<(String, String, String, String, i64, i64)> = sqlx::query_as(
            "SELECT workout_id, state, remote_id, error, attempts, updated_at_ms
             FROM connection_uploads WHERE user_id = ? AND service = ?
             ORDER BY updated_at_ms DESC",
        )
        .bind(user_id)
        .bind(service)
        .fetch_all(&self.read_pool)
        .await?;
        Ok(rows
            .into_iter()
            .map(|r| Upload {
                workout_id: r.0,
                state: r.1,
                remote_id: r.2,
                error: r.3,
                attempts: r.4,
                updated_at_ms: r.5,
            })
            .collect())
    }

    /// A try at sending a workout: done (with its id there) or failed
    /// (with why), counted.
    pub async fn record_upload(
        &self,
        user_id: &str,
        service: &str,
        workout_id: &str,
        result: Result<&str, &str>,
    ) -> DbResult<()> {
        let (state, remote_id, error) = match result {
            Ok(remote) => ("done", remote, ""),
            Err(error) => ("failed", "", error),
        };
        sqlx::query(
            "INSERT INTO connection_uploads (user_id, service, workout_id, state, remote_id,
                 error, attempts, updated_at_ms) VALUES (?, ?, ?, ?, ?, ?, 1, ?)
             ON CONFLICT (user_id, service, workout_id) DO UPDATE SET state = excluded.state,
                 remote_id = excluded.remote_id, error = excluded.error,
                 attempts = attempts + 1, updated_at_ms = excluded.updated_at_ms",
        )
        .bind(user_id)
        .bind(service)
        .bind(workout_id)
        .bind(state)
        .bind(remote_id)
        .bind(error)
        .bind(crate::time::now_ms())
        .execute(&self.write_pool)
        .await?;
        Ok(())
    }
}
