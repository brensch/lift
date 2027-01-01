use super::migrate::token_hash;
use super::*;
use rusqlite::OptionalExtension;
use schlift::workout::v1::User;

/// How long a login lasts unused: every use pushes it back to this.
const LOGIN_SECONDS: i64 = 30 * 24 * 60 * 60;

/// How stale a login's expiry may get before a use writes it forward: at
/// most one write a day per login, not one per request.
const LOGIN_EXTEND_AFTER_SECONDS: i64 = 24 * 60 * 60;

const USER_COLUMNS: &str =
    "id, username, created_at, emoji, color_hex, body_weight_kg, body_weight_set_at_ms";

fn user_from(row: &rusqlite::Row<'_>) -> rusqlite::Result<User> {
    Ok(User {
        id: row.get("id")?,
        name: row.get("username")?,
        created_at: row.get("created_at")?,
        profile_emoji: row.get("emoji")?,
        profile_color_hex: row.get("color_hex")?,
        body_weight_kg: row.get::<_, f64>("body_weight_kg")? as f32,
        body_weight_set_at_ms: row.get("body_weight_set_at_ms")?,
    })
}

fn default_profile_emoji() -> &'static str {
    "💪"
}

fn default_profile_color_hex() -> &'static str {
    "#6B7280"
}

fn normalize_profile_emoji(value: &str) -> String {
    let trimmed = value.trim();
    if trimmed.is_empty() {
        default_profile_emoji().to_string()
    } else {
        trimmed.chars().take(8).collect()
    }
}

fn normalize_profile_color_hex(value: &str) -> String {
    let trimmed = value.trim();
    let hex = trimmed.strip_prefix('#').unwrap_or(trimmed);
    if hex.len() == 6 && hex.chars().all(|c| c.is_ascii_hexdigit()) {
        format!("#{}", hex.to_ascii_uppercase())
    } else {
        default_profile_color_hex().to_string()
    }
}

/// A new user, with the default profile.
async fn insert_user(
    conn: &mut sqlx::SqliteConnection,
    user_id: &str,
    username: &str,
) -> DbResult<User> {
    let user = User {
        id: user_id.to_string(),
        name: username.trim().to_string(),
        created_at: now_unix(),
        profile_emoji: default_profile_emoji().to_string(),
        profile_color_hex: default_profile_color_hex().to_string(),
        body_weight_kg: 0.0,
        body_weight_set_at_ms: 0,
    };
    sqlx::query(
        "INSERT INTO users (id, username, invite_token, created_at, emoji, color_hex)
         VALUES (?, ?, ?, ?, ?, ?)",
    )
    .bind(&user.id)
    .bind(&user.name)
    .bind(Uuid::new_v4().to_string())
    .bind(user.created_at)
    .bind(&user.profile_emoji)
    .bind(&user.profile_color_hex)
    .execute(conn)
    .await?;
    Ok(user)
}

/// A new passkey. A credential id already held, by anyone, is an error:
/// credential ids are public, and must never move between accounts.
async fn insert_passkey(
    conn: &mut sqlx::SqliteConnection,
    credential_id: &str,
    user_id: &str,
    credential_json: &str,
    created_at_ip: Option<&str>,
) -> DbResult<()> {
    sqlx::query(
        "INSERT INTO passkeys (credential_id, user_id, passkey_json, created_at, created_ip)
         VALUES (?, ?, ?, ?, ?)",
    )
    .bind(credential_id)
    .bind(user_id)
    .bind(credential_json)
    .bind(now_unix())
    .bind(created_at_ip)
    .execute(conn)
    .await?;
    Ok(())
}

impl ServerDb {
    // ── Users ──

    /// A user with no passkey: tests and the test-auth dev login only.
    #[cfg(any(test, feature = "test-auth"))]
    pub async fn create_user_with_id(&self, user_id: &str, username: &str) -> DbResult<User> {
        let mut conn = self.write_pool.acquire().await?;
        insert_user(&mut conn, user_id, username).await
    }

    /// What a new account is told before anything is done in it. One it
    /// couldn't be written to is told at the server's next start.
    pub async fn begin_account(&self, user_id: &str) {
        if crate::server::small_muscles() {
            if let Err(error) = self.count_by_small_muscles(user_id).await {
                tracing::error!(%user_id, %error, "a new account isn't switched to small muscles");
            }
        }
    }

    /// A new account and its first passkey, together or not at all: an
    /// account left without one could never be signed in to, and would
    /// hold its name for good.
    pub async fn create_user_with_passkey(
        &self,
        user_id: &str,
        username: &str,
        credential_id: &str,
        credential_json: &str,
        created_at_ip: Option<&str>,
    ) -> DbResult<()> {
        let mut tx = self.write_pool.begin().await?;
        insert_user(&mut tx, user_id, username).await?;
        insert_passkey(
            &mut tx,
            credential_id,
            user_id,
            credential_json,
            created_at_ip,
        )
        .await?;
        tx.commit().await?;
        self.begin_account(user_id).await;
        Ok(())
    }

    #[cfg(any(test, feature = "test-auth"))]
    pub async fn get_or_create_user_with_auth_session(
        &self,
        username: &str,
    ) -> DbResult<(User, String)> {
        let user = match self.get_user_by_name(username).await? {
            Some(user) => user,
            None => {
                self.create_user_with_id(&Uuid::new_v4().to_string(), username)
                    .await?
            }
        };
        let token = self.create_auth_session(&user.id).await?;
        Ok((user, token))
    }

    pub async fn get_user(&self, user_id: &str) -> DbResult<Option<User>> {
        self.user_where("id", user_id)
    }

    /// The user holding `username`, whatever its case.
    pub async fn get_user_by_name(&self, username: &str) -> DbResult<Option<User>> {
        self.user_where("username", username.trim())
    }

    fn user_where(&self, column: &'static str, is: &str) -> DbResult<Option<User>> {
        self.reader.read(|c| {
            c.prepare_cached(&format!(
                "SELECT {USER_COLUMNS} FROM users WHERE {column} = ?"
            ))?
            .query_row([is], user_from)
            .optional()
        })
    }

    /// Change what was given: an empty emoji or colour, or no weight, keeps
    /// what the user had. A weight is set at [weight_measured_at_ms] when it
    /// is a reading from Health, and taken only if that is after the
    /// weight the user has was set; else (0) it is the user's own, set now.
    pub async fn update_user_profile(
        &self,
        user_id: &str,
        profile_emoji: &str,
        profile_color_hex: &str,
        body_weight_kg: f32,
        weight_measured_at_ms: i64,
    ) -> DbResult<Option<User>> {
        let given = |value: &str| !value.trim().is_empty();
        let set_at_ms = if weight_measured_at_ms > 0 {
            weight_measured_at_ms
        } else {
            now_ms()
        };
        // The same condition on both columns: the weight and its time
        // change together or not at all.
        sqlx::query(
            "UPDATE users SET
               emoji = CASE WHEN ?3 THEN ?4 ELSE emoji END,
               color_hex = CASE WHEN ?5 THEN ?6 ELSE color_hex END,
               body_weight_kg = CASE
                 WHEN ?1 > 0 AND (?8 = 0 OR ?2 > body_weight_set_at_ms) THEN ?1
                 ELSE body_weight_kg END,
               body_weight_set_at_ms = CASE
                 WHEN ?1 > 0 AND (?8 = 0 OR ?2 > body_weight_set_at_ms) THEN ?2
                 ELSE body_weight_set_at_ms END
             WHERE id = ?7",
        )
        .bind(body_weight_kg)
        .bind(set_at_ms)
        .bind(given(profile_emoji))
        .bind(normalize_profile_emoji(profile_emoji))
        .bind(given(profile_color_hex))
        .bind(normalize_profile_color_hex(profile_color_hex))
        .bind(user_id)
        .bind(weight_measured_at_ms)
        .execute(&self.write_pool)
        .await?;
        self.get_user(user_id).await
    }

    /// The account and everything it owns: the cascade takes its events,
    /// logins, passkeys, sessions and page views. Its partners' streams
    /// hear the session without it, and its requests to join go.
    pub async fn delete_user_account_and_data(&self, user_id: &str) -> DbResult<()> {
        let session = self.get_user_session_pointer(user_id).await?;
        // Those who let them in, read before the cascade takes the rows.
        let owners = self.friends_of(user_id).await?;
        // On the one write connection: a push already under way lands
        // before it (and goes with it), one after finds no account.
        let mut tx = self.write_pool.begin().await?;
        // Record the account as purged and note the files that hold its
        // events, read from the index before the cascade takes it. Deleting
        // the user makes the account unreadable (its snapshot and index go);
        // the purge pass later rewrites these files so the rows themselves
        // leave the shared Parquet.
        sqlx::query("INSERT OR IGNORE INTO purged_accounts (user_id) VALUES (?)")
            .bind(user_id)
            .execute(&mut *tx)
            .await?;
        sqlx::query(
            "INSERT OR IGNORE INTO purge_files (file, kind, user_id)
             SELECT DISTINCT file, 'events', user_id FROM event_files WHERE user_id = ?",
        )
        .bind(user_id)
        .execute(&mut *tx)
        .await?;
        sqlx::query(
            "INSERT OR IGNORE INTO purge_files (file, kind, user_id)
             SELECT DISTINCT file, 'beats', user_id FROM heart_rate_files WHERE user_id = ?",
        )
        .bind(user_id)
        .execute(&mut *tx)
        .await?;
        // And every telemetry archive, which has no index of who is in it
        // (`archive::Archive::scrub`).
        sqlx::query(
            "INSERT OR IGNORE INTO purge_files (file, kind, user_id) VALUES ('', 'telemetry', ?)",
        )
        .bind(user_id)
        .execute(&mut *tx)
        .await?;
        sqlx::query("DELETE FROM users WHERE id = ?")
            .bind(user_id)
            .execute(&mut *tx)
            .await?;
        // A registration attempt is keyed by the user id it went on to create.
        sqlx::query("DELETE FROM auth_attempts WHERE attempt_id = ?")
            .bind(user_id)
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
        // Its events stay in the files, under an id nothing points to now.
        self.ledger.forget(user_id);
        self.forget_join_requests(user_id);
        if let Some(session) = session {
            self.session_changed(&session);
        }
        self.notify(Topic::User(user_id.to_string()), Change::SignedOut);
        // What they sent that still waits is withdrawn; a failure doesn't
        // undo the deletion, which has happened.
        for owner in owners {
            if let Err(error) = self.access_removed(&owner, user_id).await {
                tracing::warn!(%error, %owner, "withdrawing a deleted account's changes");
            }
        }
        Ok(())
    }

    // ── Logins ──

    /// A new login for the user. Logins already expired, anyone's, are
    /// deleted on the way.
    pub async fn create_auth_session(&self, user_id: &str) -> DbResult<String> {
        let now = now_unix();
        let token = Uuid::new_v4().to_string();
        let mut tx = self.write_pool.begin().await?;
        sqlx::query("DELETE FROM logins WHERE expires_at <= ?")
            .bind(now)
            .execute(&mut *tx)
            .await?;
        sqlx::query(
            "INSERT INTO logins (token_hash, user_id, expires_at, created_at) VALUES (?, ?, ?, ?)",
        )
        .bind(token_hash(&token))
        .bind(user_id)
        .bind(now + LOGIN_SECONDS)
        .bind(now)
        .execute(&mut *tx)
        .await?;
        tx.commit().await?;
        Ok(token)
    }

    /// The user a login belongs to, if it hasn't expired. A login in use
    /// stays signed in: its expiry slides to `LOGIN_SECONDS` from now
    /// (written once it is more than a day old).
    #[cfg(test)]
    pub async fn validate_auth_session(&self, token: &str) -> DbResult<Option<String>> {
        Ok(self
            .validate_auth_session_until(token)
            .await?
            .map(|(user_id, _)| user_id))
    }

    /// The same, with when the login expires (after any slide): a stream
    /// checks it again then, not before (signing out, and deleting the
    /// account, are told to it at once).
    pub async fn validate_auth_session_until(
        &self,
        token: &str,
    ) -> DbResult<Option<(String, i64)>> {
        let now = now_unix();
        let hash = token_hash(token);
        let row: Option<(String, i64)> = self.reader.read(|c| {
            c.prepare_cached(
                "SELECT user_id, expires_at FROM logins WHERE token_hash = ? AND expires_at > ?",
            )?
            .query_row((&hash, now), |r| Ok((r.get(0)?, r.get(1)?)))
            .optional()
        })?;
        let Some((user_id, expires_at)) = row else {
            return Ok(None);
        };
        if expires_at < now + LOGIN_SECONDS - LOGIN_EXTEND_AFTER_SECONDS {
            sqlx::query("UPDATE logins SET expires_at = ? WHERE token_hash = ? AND expires_at > ?")
                .bind(now + LOGIN_SECONDS)
                .bind(&hash)
                .bind(now)
                .execute(&self.write_pool)
                .await?;
            return Ok(Some((user_id, now + LOGIN_SECONDS)));
        }
        Ok(Some((user_id, expires_at)))
    }

    /// The user a valid login belongs to, with when the login was created —
    /// for the sensitive actions that require a recently-proved passkey
    /// (`authed_fresh_user_id`). None if the login is unknown or expired.
    pub async fn login_user_and_created(&self, token: &str) -> DbResult<Option<(String, i64)>> {
        let now = now_unix();
        Ok(sqlx::query_as(
            "SELECT user_id, created_at FROM logins WHERE token_hash = ? AND expires_at > ?",
        )
        .bind(token_hash(token))
        .bind(now)
        .fetch_optional(&self.read_pool)
        .await?)
    }

    /// When one of the user's logins was last used, to within a day (a
    /// use slides its expiry; see `validate_auth_session`); 0 with none.
    pub async fn last_login_use(&self, user_id: &str) -> DbResult<i64> {
        let latest: Option<i64> = sqlx::query_scalar(
            "SELECT MAX(expires_at) FROM logins WHERE user_id = ? AND expires_at > ?",
        )
        .bind(user_id)
        .bind(now_unix())
        .fetch_one(&self.read_pool)
        .await?;
        Ok(latest.map_or(0, |expires_at| expires_at - LOGIN_SECONDS))
    }

    /// Sign a login out; the user's open streams hear of it and end the
    /// one it opened.
    pub async fn delete_auth_session(&self, token: &str) -> DbResult<()> {
        let user_id: Option<String> =
            sqlx::query_scalar("DELETE FROM logins WHERE token_hash = ? RETURNING user_id")
                .bind(token_hash(token))
                .fetch_optional(&self.write_pool)
                .await?;
        if let Some(user_id) = user_id {
            self.notify(Topic::User(user_id), Change::SignedOut);
        }
        Ok(())
    }

    // ── Passkeys ──

    /// Whether any account holds this passkey.
    pub async fn credential_registered(&self, credential_id: &str) -> DbResult<bool> {
        let held: bool =
            sqlx::query_scalar("SELECT COUNT(*) > 0 FROM passkeys WHERE credential_id = ?")
                .bind(credential_id)
                .fetch_one(&self.read_pool)
                .await?;
        Ok(held)
    }

    /// Store another passkey for an existing user (see `insert_passkey`).
    pub async fn store_credential(
        &self,
        credential_id: &str,
        user_id: &str,
        credential_json: &str,
        created_at_ip: Option<&str>,
    ) -> DbResult<()> {
        let mut conn = self.write_pool.acquire().await?;
        insert_passkey(
            &mut conn,
            credential_id,
            user_id,
            credential_json,
            created_at_ip,
        )
        .await
    }

    /// Delete one of the user's passkeys, unless it is their last: false,
    /// and nothing deleted, so nobody locks themselves out. Deleting one
    /// signs out every other login of the user (a lost phone's among them,
    /// as nothing ties a login to its passkey); `caller_token`'s stays.
    pub async fn delete_credential(
        &self,
        user_id: &str,
        credential_id: &str,
        caller_token: &str,
    ) -> DbResult<bool> {
        let mut tx = self.write_pool.begin().await?;
        let count: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM passkeys WHERE user_id = ?")
            .bind(user_id)
            .fetch_one(&mut *tx)
            .await?;
        if count <= 1 {
            return Ok(false);
        }
        // Stuck passkeys: remove once none is left (docs/architecture/auth.md).
        // Nor the last passkey a sign-in can find while stuck ones remain: that
        // would make the account stuck, and a stuck account adds a passkey
        // with no step-up, so a stolen login could keep the account.
        let (findable, findable_after): (i64, i64) = sqlx::query_as(
            "SELECT COUNT(*), COUNT(*) FILTER (WHERE credential_id != ?)
             FROM passkeys WHERE user_id = ? AND undiscoverable = 0",
        )
        .bind(credential_id)
        .bind(user_id)
        .fetch_one(&mut *tx)
        .await?;
        if findable > 0 && findable_after == 0 {
            return Ok(false);
        }
        let deleted = sqlx::query("DELETE FROM passkeys WHERE user_id = ? AND credential_id = ?")
            .bind(user_id)
            .bind(credential_id)
            .execute(&mut *tx)
            .await?
            .rows_affected();
        if deleted > 0 {
            sqlx::query("DELETE FROM logins WHERE user_id = ? AND token_hash != ?")
                .bind(user_id)
                .bind(token_hash(caller_token))
                .execute(&mut *tx)
                .await?;
        }
        tx.commit().await?;
        if deleted > 0 {
            self.notify(Topic::User(user_id.to_string()), Change::SignedOut);
        }
        Ok(true)
    }

    pub async fn update_credential_json(
        &self,
        credential_id: &str,
        new_json: &str,
    ) -> DbResult<()> {
        sqlx::query("UPDATE passkeys SET passkey_json = ? WHERE credential_id = ?")
            .bind(new_json)
            .bind(credential_id)
            .execute(&self.write_pool)
            .await?;
        Ok(())
    }

    // Stuck passkeys: remove once none is left (docs/architecture/auth.md).
    /// Whether every passkey the user has is undiscoverable (migrate's
    /// V22): then no sign-in here may find one, and they are asked to add a
    /// new one. One good passkey is enough not to ask.
    pub async fn needs_new_passkey(&self, user_id: &str) -> DbResult<bool> {
        let all_bad: Option<i64> =
            sqlx::query_scalar("SELECT MIN(undiscoverable) FROM passkeys WHERE user_id = ?")
                .bind(user_id)
                .fetch_one(&self.read_pool)
                .await?;
        Ok(all_bad == Some(1))
    }

    /// Push a user's logins `seconds` into the past: step-up tests.
    #[cfg(test)]
    pub async fn age_logins(&self, user_id: &str, seconds: i64) -> DbResult<()> {
        sqlx::query("UPDATE logins SET created_at = created_at - ? WHERE user_id = ?")
            .bind(seconds)
            .bind(user_id)
            .execute(&self.write_pool)
            .await?;
        Ok(())
    }

    // Stuck passkeys: remove once none is left (docs/architecture/auth.md).
    /// Mark every passkey a user has as migrate's V22 marks those no sign-in
    /// may find.
    #[cfg(test)]
    pub async fn mark_undiscoverable(&self, user_id: &str) -> DbResult<()> {
        sqlx::query("UPDATE passkeys SET undiscoverable = 1 WHERE user_id = ?")
            .bind(user_id)
            .execute(&self.write_pool)
            .await?;
        Ok(())
    }

    pub async fn get_credentials_for_user(&self, user_id: &str) -> DbResult<Vec<String>> {
        let rows = sqlx::query_scalar("SELECT passkey_json FROM passkeys WHERE user_id = ?")
            .bind(user_id)
            .fetch_all(&self.read_pool)
            .await?;
        Ok(rows)
    }

    /// (credential id, created at, passkey json, created from)
    pub async fn list_passkey_metadata(
        &self,
        user_id: &str,
    ) -> DbResult<Vec<(String, i64, String, Option<String>)>> {
        let rows = sqlx::query_as(
            "SELECT credential_id, created_at, passkey_json, created_ip FROM passkeys
             WHERE user_id = ? ORDER BY created_at DESC",
        )
        .bind(user_id)
        .fetch_all(&self.read_pool)
        .await?;
        Ok(rows)
    }
}

#[cfg(test)]
mod tests {
    use super::{now_ms, now_unix, token_hash, LOGIN_SECONDS};
    use crate::db::ServerDb;
    use sqlx::Row;
    use uuid::Uuid;

    async fn temp_db() -> ServerDb {
        let dir = std::env::temp_dir().join(format!("lift-auth-test-{}", Uuid::new_v4()));
        ServerDb::new_in_dir(&dir).await.unwrap()
    }

    /// A weight typed in is set when it was sent and always counts; one
    /// read from Health is set when Health measured it and counts only if
    /// that is after the weight the user has.
    #[tokio::test]
    async fn a_weight_from_health_counts_only_when_newer() {
        let db = temp_db().await;
        db.create_user_with_id("u", "u").await.unwrap();
        let weigh = |kg: f32, at: i64| db.update_user_profile("u", "", "", kg, at);

        let typed = weigh(80.0, 0).await.unwrap().unwrap();
        assert_eq!(typed.body_weight_kg, 80.0);
        let typed_at = typed.body_weight_set_at_ms;
        assert!((now_ms() - typed_at).abs() < 5_000, "set when it was sent");

        let older = weigh(90.0, typed_at - 3_600_000).await.unwrap().unwrap();
        assert_eq!(
            (older.body_weight_kg, older.body_weight_set_at_ms),
            (80.0, typed_at),
            "measured before the typed one: ignored"
        );

        let newer = weigh(78.5, typed_at + 60_000).await.unwrap().unwrap();
        assert_eq!(
            (newer.body_weight_kg, newer.body_weight_set_at_ms),
            (78.5, typed_at + 60_000),
            "measured after: taken, at its own time"
        );

        let typed_again = weigh(81.0, 0).await.unwrap().unwrap();
        assert_eq!(typed_again.body_weight_kg, 81.0, "typed: always counts");
        let unchanged = db
            .update_user_profile("u", "🦦", "", 0.0, 0)
            .await
            .unwrap()
            .unwrap();
        assert_eq!(unchanged.body_weight_kg, 81.0, "no weight given: kept");
    }

    #[tokio::test]
    async fn a_held_credential_id_cannot_be_registered_again() {
        let db = temp_db().await;
        db.create_user_with_id("victim", "victim").await.unwrap();
        db.create_user_with_id("attacker", "attacker")
            .await
            .unwrap();
        db.store_credential("cred", "victim", r#"{"k":"victim"}"#, None)
            .await
            .unwrap();
        assert!(db.credential_registered("cred").await.unwrap());
        assert!(db
            .store_credential("cred", "attacker", r#"{"k":"attacker"}"#, None)
            .await
            .is_err());
        assert_eq!(
            db.get_credentials_for_user("victim").await.unwrap(),
            vec![r#"{"k":"victim"}"#.to_string()]
        );
        assert!(db
            .get_credentials_for_user("attacker")
            .await
            .unwrap()
            .is_empty());
    }

    /// A sign-up whose passkey can't be stored leaves no account behind to
    /// hold the name.
    #[tokio::test]
    async fn a_sign_up_is_the_account_and_its_passkey_or_nothing() {
        let db = temp_db().await;
        db.create_user_with_passkey("victim", "victim", "cred", "{}", None)
            .await
            .unwrap();
        assert!(db
            .create_user_with_passkey("new", "new", "cred", "{}", None)
            .await
            .is_err());
        assert!(db.get_user("new").await.unwrap().is_none());
        assert!(db.get_user_by_name("new").await.unwrap().is_none());
        assert_eq!(
            db.get_credentials_for_user("victim").await.unwrap().len(),
            1
        );
    }

    #[tokio::test]
    async fn a_login_in_use_keeps_sliding_forward() {
        let db = temp_db().await;
        db.create_user_with_id("u", "u").await.unwrap();
        let token = db.create_auth_session("u").await.unwrap();
        let expiry = || async {
            sqlx::query_scalar::<_, i64>("SELECT expires_at FROM logins WHERE token_hash = ?")
                .bind(token_hash(&token))
                .fetch_one(&db.read_pool)
                .await
                .unwrap()
        };
        let fresh = expiry().await;
        // Used the same day: no write.
        db.validate_auth_session(&token).await.unwrap();
        assert_eq!(expiry().await, fresh);
        // Twenty-nine days on (one day left), a use pushes it a month out.
        sqlx::query("UPDATE logins SET expires_at = ? WHERE token_hash = ?")
            .bind(now_unix() + 24 * 60 * 60)
            .bind(token_hash(&token))
            .execute(&db.write_pool)
            .await
            .unwrap();
        assert_eq!(
            db.validate_auth_session(&token).await.unwrap().as_deref(),
            Some("u")
        );
        assert!(expiry().await >= now_unix() + LOGIN_SECONDS - 5);
        // Left unused past its expiry, it is gone and a use doesn't revive it.
        sqlx::query("UPDATE logins SET expires_at = ? WHERE token_hash = ?")
            .bind(now_unix() - 1)
            .bind(token_hash(&token))
            .execute(&db.write_pool)
            .await
            .unwrap();
        assert_eq!(db.validate_auth_session(&token).await.unwrap(), None);
        assert!(expiry().await < now_unix());
    }

    /// A login remembers when it was minted, for the step-up on sensitive
    /// actions (`authed_fresh_user_id`): the server allows them only on a
    /// recently-created login.
    #[tokio::test]
    async fn a_login_remembers_when_it_was_created() {
        let db = temp_db().await;
        db.create_user_with_id("u", "u").await.unwrap();
        let token = db.create_auth_session("u").await.unwrap();
        let (user, created) = db.login_user_and_created(&token).await.unwrap().unwrap();
        assert_eq!(user, "u");
        assert!((now_unix() - created).abs() <= 2, "stamped at creation");
        // Aged: still returned (the freshness call is the server's), old time.
        sqlx::query("UPDATE logins SET created_at = ? WHERE token_hash = ?")
            .bind(now_unix() - 10 * 60)
            .bind(token_hash(&token))
            .execute(&db.write_pool)
            .await
            .unwrap();
        let (_, old) = db.login_user_and_created(&token).await.unwrap().unwrap();
        assert!(
            now_unix() - old >= 10 * 60,
            "an old login reports its old age"
        );
        assert!(db.login_user_and_created("nope").await.unwrap().is_none());
    }

    #[tokio::test]
    async fn logins_are_stored_hashed_and_expired_ones_cleared() {
        let db = temp_db().await;
        db.create_user_with_id("u", "u").await.unwrap();
        sqlx::query("INSERT INTO logins (token_hash, user_id, expires_at) VALUES ('old', 'u', 1)")
            .execute(&db.write_pool)
            .await
            .unwrap();
        let token = db.create_auth_session("u").await.unwrap();
        let stored: Vec<String> = sqlx::query_scalar("SELECT token_hash FROM logins")
            .fetch_all(&db.read_pool)
            .await
            .unwrap();
        assert_eq!(
            stored,
            vec![token_hash(&token)],
            "only the hash, and only the live one"
        );
        assert_eq!(
            db.validate_auth_session(&token).await.unwrap().as_deref(),
            Some("u")
        );
        assert_eq!(
            db.validate_auth_session(&token_hash(&token)).await.unwrap(),
            None
        );
        db.delete_auth_session(&token).await.unwrap();
        assert_eq!(db.validate_auth_session(&token).await.unwrap(), None);
    }

    /// Every table with a `user_id` column, from SQLite itself, so a new
    /// table is covered without anyone remembering to add it.
    async fn tables_with_user_id(db: &ServerDb) -> Vec<String> {
        let tables: Vec<String> = sqlx::query_scalar(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
        )
        .fetch_all(&db.read_pool)
        .await
        .unwrap();
        let mut out = Vec::new();
        for table in tables {
            let has: bool = sqlx::query_scalar(
                "SELECT COUNT(*) > 0 FROM pragma_table_info(?) WHERE name = 'user_id'",
            )
            .bind(&table)
            .fetch_one(&db.read_pool)
            .await
            .unwrap();
            // `purged_accounts` and `purge_files` hold the id of a DELETED
            // account so its rows can still be scrubbed from the files; their user_id
            // must outlive the user, so they deliberately have no cascade.
            if has && table != "purged_accounts" && table != "purge_files" {
                out.push(table);
            }
        }
        out
    }

    #[tokio::test]
    async fn every_user_keyed_table_goes_with_its_user() {
        let db = temp_db().await;
        let tables = tables_with_user_id(&db).await;
        assert!(tables.len() >= 5, "{tables:?}");
        for table in tables {
            let cascades = sqlx::query("SELECT * FROM pragma_foreign_key_list(?)")
                .bind(&table)
                .fetch_all(&db.read_pool)
                .await
                .unwrap()
                .iter()
                .any(|fk| {
                    fk.get::<String, _>("table") == "users"
                        && fk.get::<String, _>("from") == "user_id"
                        && fk.get::<String, _>("on_delete") == "CASCADE"
                });
            assert!(
                cascades,
                "{table}.user_id must reference users(id) ON DELETE CASCADE"
            );
        }
    }

    async fn seed(db: &ServerDb, u: &str) {
        db.create_user_with_id(u, u).await.unwrap();
        db.store_credential(&format!("{u}-cred"), u, "{}", None)
            .await
            .unwrap();
        db.create_auth_session(u).await.unwrap();
        db.join_session(&format!("{u}-session"), u).await.unwrap();
        db.store_recovery(crate::db::Held::of(
            &format!("{u}-recovery"),
            Some(u),
            u,
            &format!("{u}-new"),
        ))
        .await
        .unwrap()
        .unwrap();
        let client = db
            .register_assistant(u, &["https://claude.ai/cb".into()])
            .await
            .unwrap();
        let consent = crate::db::Consent {
            user_id: u.into(),
            client_id: client.client_id,
            redirect_uri: "https://claude.ai/cb".into(),
            code_challenge: "c".into(),
            scope: "program".into(),
        };
        db.issue_assistant_code(&consent).await.unwrap();
        db.grant_assistant(&consent).await.unwrap();
        db.record_assistant_feedback(u, "Claude", "", "Edits were easy.", false)
            .await
            .unwrap();
        db.record_tool_call(&crate::db::ToolCall {
            user_id: u,
            client_name: "Claude",
            tool: "get_program",
            outcome: crate::db::Outcome::Answered,
            for_friend: false,
            duration_ms: 5,
            answer_bytes: 100,
            called_at_ms: 1,
        })
        .await
        .unwrap();
        db.save_push_token(u, "fcm", &format!("{u}-phone"))
            .await
            .unwrap();
        db.set_friend_alert(u, u, "started", true).await.unwrap();
        db.record_bug_report(&crate::db::bug_reports::BugReport {
            user_id: u,
            title: "Stuck",
            body: "",
            logs: "",
            app_version: "",
            platform: "",
            photo: b"",
        })
        .await
        .unwrap();
        // An event, stored: its file indexed under the account.
        let event = schlift_core::events::Event {
            seq: 0,
            id: "e".into(),
            at_ms: 1,
            fact: schlift_core::events::Fact::WorkoutDiscarded(
                schlift_core::events::WorkoutDiscarded {
                    workout_id: "w".into(),
                    author: String::new(),
                },
            ),
        };
        db.push_events(u, vec![event]).await.unwrap();
        for sql in [
            "INSERT INTO page_views (user_id, app_session_id, seq, page, entered_at_ms)
             VALUES (?, 's', 1, 'home', 1)",
            "INSERT INTO heart_rate_files (user_id, workout_id, file) VALUES (?, 'w', 'f')",
            "INSERT INTO quotes (user_id, text, created_at_ms) VALUES (?, 'lift', 1)",
            "INSERT INTO moments (user_id, kind, at_ms) VALUES (?, 'release_notes', 1)",
            "INSERT INTO failures (user_id, epoch_day, app_version, platform, tag, message, kind,
                                   file, line, expected, count, first_at_ms, last_at_ms, log,
                                   added_at_ms)
             VALUES (?, 1, '1', 'ios', 'Food', 'not read', '', '', 0, 0, 1, 1, 1, 'a line', 1)",
        ] {
            sqlx::query(sql)
                .bind(u)
                .execute(&db.write_pool)
                .await
                .unwrap();
        }
    }

    async fn rows(db: &ServerDb, table: &str, u: &str) -> i64 {
        sqlx::query_scalar(sqlx::AssertSqlSafe(format!(
            "SELECT COUNT(*) FROM {table} WHERE user_id = ?"
        )))
        .bind(u)
        .fetch_one(&db.read_pool)
        .await
        .unwrap()
    }

    #[tokio::test]
    async fn deleting_an_account_leaves_nothing_of_it_and_no_one_else_touched() {
        let db = temp_db().await;
        seed(&db, "gone").await;
        seed(&db, "stays").await;
        db.befriend("gone", "stays").await.unwrap();
        db.delete_user_account_and_data("gone").await.unwrap();
        assert!(
            db.friends_of("stays").await.unwrap().is_empty(),
            "the friendship goes with them"
        );
        assert!(db.get_user("gone").await.unwrap().is_none());
        assert!(db.get_user("stays").await.unwrap().is_some());
        for table in tables_with_user_id(&db).await {
            assert_eq!(
                rows(&db, &table, "gone").await,
                0,
                "{table} kept the deleted user's rows"
            );
            assert!(
                rows(&db, &table, "stays").await > 0,
                "{table} lost the other user's rows"
            );
        }
    }
}
