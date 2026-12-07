//! What sending notifications to phones needs (`crate::push`): each phone's
//! token from its platform's push service, and what each person is told of
//! which friend.

use super::*;

/// A phone to send to: its platform's push service and its token there.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct PushToken {
    pub platform: String,
    pub token: String,
}

impl ServerDb {
    /// The user's phone has `token` from `platform`'s push service. A token
    /// is one phone's: one held for someone else (another account signed in
    /// on that phone since) is theirs no longer.
    pub async fn save_push_token(
        &self,
        user_id: &str,
        platform: &str,
        token: &str,
    ) -> DbResult<()> {
        sqlx::query(
            "INSERT INTO push_tokens (token, user_id, platform, updated_at) VALUES (?, ?, ?, ?)
             ON CONFLICT (token) DO UPDATE SET user_id = excluded.user_id,
                 platform = excluded.platform, updated_at = excluded.updated_at",
        )
        .bind(token)
        .bind(user_id)
        .bind(platform)
        .bind(crate::time::now_unix())
        .execute(&self.write_pool)
        .await?;
        Ok(())
    }

    /// The user's phone is to be sent nothing more (signed out on it).
    pub async fn delete_push_token(&self, user_id: &str, token: &str) -> DbResult<()> {
        sqlx::query("DELETE FROM push_tokens WHERE token = ? AND user_id = ?")
            .bind(token)
            .bind(user_id)
            .execute(&self.write_pool)
            .await?;
        Ok(())
    }

    /// A token its push service says is no longer good, whoever's it was.
    pub async fn drop_push_token(&self, token: &str) -> DbResult<()> {
        sqlx::query("DELETE FROM push_tokens WHERE token = ?")
            .bind(token)
            .execute(&self.write_pool)
            .await?;
        Ok(())
    }

    pub async fn push_tokens(&self, user_id: &str) -> DbResult<Vec<PushToken>> {
        let rows: Vec<(String, String)> =
            sqlx::query_as("SELECT platform, token FROM push_tokens WHERE user_id = ?")
                .bind(user_id)
                .fetch_all(&self.read_pool)
                .await?;
        Ok(rows
            .into_iter()
            .map(|(platform, token)| PushToken { platform, token })
            .collect())
    }

    /// Whether `user_id` is told when `friend_id` does `kind`.
    pub async fn set_friend_alert(
        &self,
        user_id: &str,
        friend_id: &str,
        kind: &str,
        on: bool,
    ) -> DbResult<()> {
        if on {
            sqlx::query(
                "INSERT INTO friend_alerts (user_id, friend_id, kind, created_at) VALUES (?, ?, ?, ?)
                 ON CONFLICT (user_id, friend_id, kind) DO NOTHING",
            )
            .bind(user_id)
            .bind(friend_id)
            .bind(kind)
            .bind(crate::time::now_unix())
            .execute(&self.write_pool)
            .await?;
        } else {
            sqlx::query(
                "DELETE FROM friend_alerts WHERE user_id = ? AND friend_id = ? AND kind = ?",
            )
            .bind(user_id)
            .bind(friend_id)
            .bind(kind)
            .execute(&self.write_pool)
            .await?;
        }
        Ok(())
    }

    /// The friends `user_id` is told about when they do `kind`.
    pub async fn alerted_about(&self, user_id: &str, kind: &str) -> DbResult<Vec<String>> {
        Ok(
            sqlx::query_scalar(
                "SELECT friend_id FROM friend_alerts WHERE user_id = ? AND kind = ?",
            )
            .bind(user_id)
            .bind(kind)
            .fetch_all(&self.read_pool)
            .await?,
        )
    }

    /// Who is told when `friend_id` does `kind`.
    pub async fn alerted_of(&self, friend_id: &str, kind: &str) -> DbResult<Vec<String>> {
        Ok(
            sqlx::query_scalar(
                "SELECT user_id FROM friend_alerts WHERE friend_id = ? AND kind = ?",
            )
            .bind(friend_id)
            .bind(kind)
            .fetch_all(&self.read_pool)
            .await?,
        )
    }
}
