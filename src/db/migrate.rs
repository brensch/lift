//! The database's shape, one version at a time. `PRAGMA user_version` is the
//! version a database is at; [migrate] runs every step past it, in order,
//! each in its own transaction, at startup. A new database is made at the
//! latest version whole ([BASELINE]); a database from before 1.0's
//! (version 13, 0.26) is refused: nothing older is running. A new step is a
//! new `if version < N` block at the end, and the same change made to
//! [BASELINE]: never edit a step that has shipped.
//!
//! What lives here is only what the server owns: who people are, how they
//! sign in, who trained together, and telemetry. A person's training is
//! their account's events, in the ledger's files (`ledger`), never
//! interpreted by SQL; `account_snapshots` saves folding them again.

use super::DbResult;
use sha2::{Digest, Sha256};
use sqlx::{Pool, Sqlite};

/// The version [BASELINE] and the steps below bring a database to.
const LATEST: i64 = 21;

/// The oldest version a step here starts from.
const OLDEST: i64 = 13;

pub(super) async fn migrate(pool: &Pool<Sqlite>) -> DbResult<()> {
    let version: i64 = sqlx::query_scalar("PRAGMA user_version")
        .fetch_one(pool)
        .await?;
    if version == 0 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(BASELINE).execute(&mut *tx).await?;
        sqlx::query(sqlx::AssertSqlSafe(format!(
            "PRAGMA user_version = {LATEST}"
        )))
        .execute(&mut *tx)
        .await?;
        tx.commit().await?;
        return Ok(());
    }
    if version < OLDEST {
        return Err(format!(
            "this database is at version {version}: only {OLDEST} (0.26) or later moves to 1.0"
        )
        .into());
    }
    if version < 14 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V14).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 14")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 15 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V15).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 15")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 16 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V16).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 16")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 17 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V17).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 17")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 18 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V18).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 18")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 19 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V19).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 19")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 20 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V20).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 20")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 21 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V21).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 21")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    Ok(())
}

/// A login token as stored: its SHA-256, so the table never holds a token
/// that would let someone in.
pub(super) fn token_hash(token: &str) -> String {
    Sha256::digest(token.as_bytes())
        .iter()
        .map(|b| format!("{b:02x}"))
        .collect()
}

/// 1.0: who trained together is kept in ms, as accounts are; and every
/// account's events are moved to 1.0's shapes (`schlift_core::rewrite`) by
/// the ledger when it opens, once.
const V14: &str = r#"
ALTER TABLE session_members RENAME COLUMN joined_at TO joined_at_ms;
ALTER TABLE session_members RENAME COLUMN left_at TO left_at_ms;
ALTER TABLE session_members RENAME COLUMN ended_at TO ended_at_ms;
UPDATE session_members SET
    joined_at_ms = joined_at_ms * 1000,
    left_at_ms = left_at_ms * 1000,
    ended_at_ms = ended_at_ms * 1000;
CREATE TABLE ledger_rewrites (
    name TEXT PRIMARY KEY,
    done_at INTEGER NOT NULL DEFAULT 0
) WITHOUT ROWID;
INSERT INTO ledger_rewrites (name) VALUES ('1.0');
"#;

/// Bug reports from the app.
const V15: &str = r#"
-- What someone reported from the app's Report a bug page: their words and
-- the app's log of the minutes before. Sent on to the owner as it comes.
CREATE TABLE bug_reports (
    id INTEGER PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    body TEXT NOT NULL,
    logs TEXT NOT NULL,
    -- From the app's headers: "1.0.0", "android".
    app_version TEXT NOT NULL DEFAULT '',
    platform TEXT NOT NULL DEFAULT '',
    created_at_ms INTEGER NOT NULL
);
CREATE INDEX bug_reports_user ON bug_reports(user_id, created_at_ms);
"#;

/// 1.0.1: when each user's body weight was set, so a reading from Health
/// only replaces one entered before it was measured. A weight set before
/// this counts as set at 0: any reading from Health is newer.
const V16: &str = r#"
ALTER TABLE users ADD COLUMN body_weight_set_at_ms INTEGER NOT NULL DEFAULT 0;
"#;

/// Notifications pushed to phones: their tokens, and what each person is
/// told of which friend.
const V17: &str = r#"
-- The phones a person is sent notifications on: each one's token from its
-- platform's push service (`push`), and which service: 'apns', 'apns-sandbox'
-- (a development build) or 'fcm'. A token the service says is gone is dropped.
CREATE TABLE push_tokens (
    token TEXT PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    platform TEXT NOT NULL,
    updated_at INTEGER NOT NULL
);
CREATE INDEX push_tokens_user ON push_tokens(user_id);

-- What a person is told of a friend: user_id hears when friend_id does
-- `kind` ('started': starts a workout). Off unless asked for.
CREATE TABLE friend_alerts (
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    friend_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    kind TEXT NOT NULL,
    created_at INTEGER NOT NULL,
    PRIMARY KEY (user_id, friend_id, kind)
);
CREATE INDEX friend_alerts_friend ON friend_alerts(friend_id, kind);
"#;

/// Workouts sent on to the training apps a person connects (Strava,
/// intervals.icu).
const V18: &str = r#"
-- The training apps a person sends their workouts to (`connect`):
-- 'strava' (signed in with Strava; its tokens, refreshed as they run out)
-- or 'intervals' (intervals.icu: their athlete id and API key, in
-- access_token). Only workouts that end after connected_at_ms are sent.
CREATE TABLE connections (
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    service TEXT NOT NULL,
    athlete_id TEXT NOT NULL,
    athlete_name TEXT NOT NULL DEFAULT '',
    access_token TEXT NOT NULL,
    refresh_token TEXT NOT NULL DEFAULT '',
    expires_at INTEGER NOT NULL DEFAULT 0,
    connected_at_ms INTEGER NOT NULL,
    PRIMARY KEY (user_id, service)
);

-- Each workout sent to each service: 'done' (remote_id is its activity
-- there) or 'failed' (error says why; tried again until attempts runs out).
CREATE TABLE connection_uploads (
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    service TEXT NOT NULL,
    workout_id TEXT NOT NULL,
    state TEXT NOT NULL,
    remote_id TEXT NOT NULL DEFAULT '',
    error TEXT NOT NULL DEFAULT '',
    attempts INTEGER NOT NULL DEFAULT 0,
    updated_at_ms INTEGER NOT NULL,
    PRIMARY KEY (user_id, service, workout_id)
);
"#;

/// The connected apps gone: Strava wants a paid subscription for its API,
/// and intervals.icu alone wasn't worth keeping. Their tokens go with them.
const V19: &str = r#"
DROP TABLE connection_uploads;
DROP TABLE connections;
"#;

/// Friends someone removed from their list.
/// Workouts lose `from_library` (a workout is the library entry of its
/// name): every account's events are written again without it.
const V21: &str = r#"
INSERT INTO ledger_rewrites (name) VALUES ('from_library');
"#;

const V20: &str = r#"
CREATE TABLE removed_friends (
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    friend_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    -- When they were removed, unix ms: they come back once the two start
    -- a session together after it.
    removed_at_ms INTEGER NOT NULL,
    PRIMARY KEY (user_id, friend_id)
);
"#;

/// A new database, at [LATEST].
const BASELINE: &str = r#"
CREATE TABLE users (
    id TEXT PRIMARY KEY,
    username TEXT NOT NULL UNIQUE COLLATE NOCASE,
    invite_token TEXT NOT NULL UNIQUE,
    created_at INTEGER NOT NULL,
    emoji TEXT NOT NULL,
    color_hex TEXT NOT NULL,
    body_weight_kg REAL NOT NULL DEFAULT 0,
    -- When the user was made an admin (`schlift admin add`); NULL if not one.
    admin_since INTEGER,
    -- When body_weight_kg was set, unix ms: when it was sent, or for one
    -- read from Health, when Health measured it. 0 = never.
    body_weight_set_at_ms INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE passkeys (
    credential_id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    -- webauthn-rs's Passkey, with the name the user gave it as "cred_name".
    passkey_json TEXT NOT NULL,
    created_at INTEGER NOT NULL,
    created_ip TEXT
);
CREATE INDEX passkeys_user ON passkeys(user_id);

CREATE TABLE logins (
    token_hash TEXT PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    expires_at INTEGER NOT NULL,
    created_at INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX logins_user ON logins(user_id);

-- Who trained together, in unix ms. A user is in at most one session at a
-- time: the row with left_at_ms 0. ended_at_ms is when their workout ended
-- it (on show to the others a while after); workout_id is the workout they
-- do in it, '' until the first event that puts one there.
CREATE TABLE session_members (
    session_id TEXT NOT NULL,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    joined_at_ms INTEGER NOT NULL,
    left_at_ms INTEGER NOT NULL DEFAULT 0,
    ended_at_ms INTEGER NOT NULL DEFAULT 0,
    workout_id TEXT NOT NULL DEFAULT '',
    PRIMARY KEY (session_id, user_id)
) WITHOUT ROWID;
CREATE INDEX session_members_user ON session_members(user_id, joined_at_ms DESC);
CREATE UNIQUE INDEX session_members_current ON session_members(user_id) WHERE left_at_ms = 0;

-- First-party usage analytics: one row per screen visit. (user, session, seq)
-- is the identity so a retried upload is ignored, not double counted.
CREATE TABLE page_views (
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    app_session_id TEXT NOT NULL,
    seq INTEGER NOT NULL,
    page TEXT NOT NULL,
    entered_at_ms INTEGER NOT NULL,
    duration_ms INTEGER NOT NULL DEFAULT 0,
    platform TEXT NOT NULL DEFAULT '',
    app_version TEXT NOT NULL DEFAULT '',
    PRIMARY KEY (user_id, app_session_id, seq)
);
CREATE INDEX page_views_entered ON page_views(entered_at_ms);

-- One row per passkey ceremony the server started. attempt_id is the
-- pre-allocated user id for a registration and the challenge id for a login.
-- A row still 'started' long after started_at is a ceremony that died on the
-- device. Deliberately no username: most of these people never got an account.
CREATE TABLE auth_attempts (
    attempt_id TEXT PRIMARY KEY,
    kind TEXT NOT NULL,
    started_at INTEGER NOT NULL,
    finished_at INTEGER NOT NULL DEFAULT 0,
    outcome TEXT NOT NULL DEFAULT 'started',
    reason TEXT NOT NULL DEFAULT '',
    platform TEXT NOT NULL DEFAULT '',
    app_version TEXT NOT NULL DEFAULT ''
);
CREATE INDEX auth_attempts_started ON auth_attempts(started_at);

-- A passkey on a new device, waiting for the account's owner (or an admin)
-- to let it in.
CREATE TABLE passkey_recoveries (
    request_id TEXT PRIMARY KEY,
    -- NULL when nobody holds asked_username.
    user_id TEXT REFERENCES users(id) ON DELETE CASCADE,
    -- The username as it was typed.
    asked_username TEXT NOT NULL DEFAULT '',
    code TEXT NOT NULL UNIQUE,
    credential_id TEXT NOT NULL,
    passkey_json TEXT NOT NULL,
    created_at INTEGER NOT NULL,
    created_ip TEXT,
    platform TEXT NOT NULL DEFAULT '',
    status TEXT NOT NULL DEFAULT 'pending',
    decided_at INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX passkey_recoveries_user ON passkey_recoveries(user_id);
CREATE INDEX passkey_recoveries_credential ON passkey_recoveries(credential_id);

-- Assistants connected over MCP (`db/assistants.rs`): the clients that
-- registered, the codes a consent issued, the grants made and their tokens,
-- each code and token stored as its hash.
CREATE TABLE assistant_clients (
    client_id TEXT PRIMARY KEY,
    client_name TEXT NOT NULL,
    -- A JSON array of the exact redirect URIs it registered.
    redirect_uris TEXT NOT NULL,
    created_at INTEGER NOT NULL
);
CREATE TABLE assistant_codes (
    code_hash TEXT PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    client_id TEXT NOT NULL REFERENCES assistant_clients(client_id) ON DELETE CASCADE,
    redirect_uri TEXT NOT NULL,
    code_challenge TEXT NOT NULL,
    scope TEXT NOT NULL,
    expires_at INTEGER NOT NULL
);
CREATE TABLE assistant_grants (
    grant_id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    client_id TEXT NOT NULL REFERENCES assistant_clients(client_id) ON DELETE CASCADE,
    scope TEXT NOT NULL,
    created_at INTEGER NOT NULL,
    last_used_at INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX assistant_grants_user ON assistant_grants(user_id);
CREATE TABLE assistant_tokens (
    token_hash TEXT PRIMARY KEY,
    grant_id TEXT NOT NULL REFERENCES assistant_grants(grant_id) ON DELETE CASCADE,
    -- 'access' or 'refresh'.
    kind TEXT NOT NULL,
    expires_at INTEGER NOT NULL,
    used_at INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX assistant_tokens_grant ON assistant_tokens(grant_id);
CREATE TABLE assistant_feedback (
    id INTEGER PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    -- As the client registered it ("Claude").
    client_name TEXT NOT NULL,
    -- The tool it is about, or ''.
    tool TEXT NOT NULL DEFAULT '',
    text TEXT NOT NULL,
    created_at INTEGER NOT NULL
);
CREATE INDEX assistant_feedback_user ON assistant_feedback(user_id, created_at);

-- Who may suggest changes to whose program.
CREATE TABLE program_editors (
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    editor_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    created_at INTEGER NOT NULL,
    PRIMARY KEY (user_id, editor_id)
);
CREATE INDEX program_editors_editor ON program_editors(editor_id);

-- The ledger's index (`ledger`): what of each account each events file
-- holds, and which file holds each workout's heart rate.
CREATE TABLE event_files (
    file TEXT NOT NULL,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    min_seq INTEGER NOT NULL,
    max_seq INTEGER NOT NULL,
    events INTEGER NOT NULL,
    PRIMARY KEY (user_id, file)
) WITHOUT ROWID;
CREATE INDEX event_files_file ON event_files(file);
CREATE TABLE heart_rate_files (
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    workout_id TEXT NOT NULL,
    file TEXT NOT NULL,
    PRIMARY KEY (user_id, workout_id)
) WITHOUT ROWID;
CREATE INDEX heart_rate_files_file ON heart_rate_files(file);

-- Each account folded as of its last written event, written in the same
-- transaction as that event's place in the files.
CREATE TABLE account_snapshots (
    user_id TEXT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    -- The last event folded into it.
    seq INTEGER NOT NULL,
    -- The rules that folded it: schlift_core::FOLD.
    fold TEXT NOT NULL,
    -- The id of the event at `seq`.
    last_id TEXT NOT NULL DEFAULT '',
    -- The workout under way as of `seq` (its id, or ''): what the events
    -- after it are held for until it ends.
    active_workout TEXT NOT NULL DEFAULT '',
    updated_at INTEGER NOT NULL,
    -- A JSON array of the latest ids placed: a resend is placed once.
    recent_ids TEXT NOT NULL DEFAULT '[]',
    -- schlift_core::snapshot, without heart rate.
    state BLOB NOT NULL
);

-- Deleted accounts whose rows the files still hold, and the files to scrub.
CREATE TABLE purged_accounts (
    user_id TEXT PRIMARY KEY
) WITHOUT ROWID;
CREATE TABLE purge_files (
    file TEXT NOT NULL,
    kind TEXT NOT NULL,
    -- Which deleted account's rows this file still holds, so a tombstone
    -- can be dropped once its files are all scrubbed.
    user_id TEXT NOT NULL,
    PRIMARY KEY (file, kind, user_id)
) WITHOUT ROWID;

-- One-off moves of every account's events to new shapes, run by the ledger
-- when it opens (`Ledger::rewrite`); done_at is 0 until one has run.
CREATE TABLE ledger_rewrites (
    name TEXT PRIMARY KEY,
    done_at INTEGER NOT NULL DEFAULT 0
) WITHOUT ROWID;

-- What someone reported from the app's Report a bug page: their words and
-- the app's log of the minutes before. Sent on to the owner as it comes.
CREATE TABLE bug_reports (
    id INTEGER PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    body TEXT NOT NULL,
    logs TEXT NOT NULL,
    -- From the app's headers: "1.0.0", "android".
    app_version TEXT NOT NULL DEFAULT '',
    platform TEXT NOT NULL DEFAULT '',
    created_at_ms INTEGER NOT NULL
);
CREATE INDEX bug_reports_user ON bug_reports(user_id, created_at_ms);

-- The phones a person is sent notifications on: each one's token from its
-- platform's push service (`push`), and which service: 'apns', 'apns-sandbox'
-- (a development build) or 'fcm'. A token the service says is gone is dropped.
CREATE TABLE push_tokens (
    token TEXT PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    platform TEXT NOT NULL,
    updated_at INTEGER NOT NULL
);
CREATE INDEX push_tokens_user ON push_tokens(user_id);

-- What a person is told of a friend: user_id hears when friend_id does
-- `kind` ('started': starts a workout). Off unless asked for.
CREATE TABLE friend_alerts (
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    friend_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    kind TEXT NOT NULL,
    created_at INTEGER NOT NULL,
    PRIMARY KEY (user_id, friend_id, kind)
);
CREATE INDEX friend_alerts_friend ON friend_alerts(friend_id, kind);

CREATE TABLE removed_friends (
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    friend_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    -- When they were removed, unix ms: they come back once the two start
    -- a session together after it.
    removed_at_ms INTEGER NOT NULL,
    PRIMARY KEY (user_id, friend_id)
);
"#;

#[cfg(test)]
mod tests {
    use crate::db::ServerDb;
    use sqlx::Row;
    use uuid::Uuid;

    fn temp_dir() -> std::path::PathBuf {
        let dir = std::env::temp_dir().join(format!("lift-migrate-test-{}", Uuid::new_v4()));
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    async fn version(pool: &sqlx::SqlitePool) -> i64 {
        sqlx::query_scalar("PRAGMA user_version")
            .fetch_one(pool)
            .await
            .unwrap()
    }

    /// The schema as `sqlite_master` lists it, but for the SQL's layout.
    async fn schema(pool: &sqlx::SqlitePool) -> Vec<(String, Vec<String>)> {
        let tables: Vec<String> =
            sqlx::query_scalar("SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name")
                .fetch_all(pool)
                .await
                .unwrap();
        let mut out = Vec::new();
        for table in tables {
            let columns: Vec<String> = sqlx::query(sqlx::AssertSqlSafe(format!(
                "SELECT name, type, \"notnull\", dflt_value, pk FROM pragma_table_info('{table}')"
            )))
            .fetch_all(pool)
            .await
            .unwrap()
            .iter()
            .map(|r| {
                format!(
                    "{} {} {} {:?} {}",
                    r.get::<String, _>(0),
                    r.get::<String, _>(1),
                    r.get::<i64, _>(2),
                    r.get::<Option<String>, _>(3),
                    r.get::<i64, _>(4)
                )
            })
            .collect();
            out.push((table, columns));
        }
        out
    }

    #[tokio::test]
    async fn a_fresh_database_starts_at_the_latest_version() {
        let dir = temp_dir();
        let db = ServerDb::new_in_dir(&dir).await.unwrap();
        assert_eq!(version(&db.read_pool).await, super::LATEST);
        drop(db);
        // Opening again runs nothing.
        let db = ServerDb::new_in_dir(&dir).await.unwrap();
        assert_eq!(version(&db.read_pool).await, super::LATEST);
    }

    /// A database at 0.26's version (13) moves to the same schema a new
    /// one has, its session times in ms, and its events marked to move.
    #[tokio::test]
    async fn a_database_from_0_26_moves_to_the_baseline() {
        let fresh = sqlx::SqlitePool::connect("sqlite::memory:").await.unwrap();
        sqlx::raw_sql(super::BASELINE)
            .execute(&fresh)
            .await
            .unwrap();
        let old = sqlx::SqlitePool::connect("sqlite::memory:").await.unwrap();
        // The baseline as it was at 13: session times in seconds, no
        // rewrites, no time on the body weight.
        let at_13 = super::BASELINE
            .replace(
                ",\n    -- When body_weight_kg was set, unix ms: when it was sent, or for one\n    -- read from Health, when Health measured it. 0 = never.\n    body_weight_set_at_ms INTEGER NOT NULL DEFAULT 0",
                "",
            )
            .replace("joined_at_ms", "joined_at")
            .replace("left_at_ms", "left_at")
            .replace("ended_at_ms", "ended_at");
        let at_13 = &at_13[..at_13.find("CREATE TABLE ledger_rewrites").unwrap()];
        sqlx::raw_sql(sqlx::AssertSqlSafe(at_13.to_string()))
            .execute(&old)
            .await
            .unwrap();
        sqlx::raw_sql(
            "PRAGMA user_version = 13;
             INSERT INTO users (id, username, invite_token, created_at, emoji, color_hex)
                 VALUES ('u', 'u', 'i', 0, '', '');
             INSERT INTO session_members (session_id, user_id, joined_at, left_at, ended_at)
                 VALUES ('s', 'u', 1700000000, 1700000060, 1700000060);",
        )
        .execute(&old)
        .await
        .unwrap();
        super::migrate(&old).await.unwrap();
        assert_eq!(version(&old).await, super::LATEST);
        assert_eq!(schema(&old).await, schema(&fresh).await);
        let (joined, left): (i64, i64) =
            sqlx::query_as("SELECT joined_at_ms, left_at_ms FROM session_members")
                .fetch_one(&old)
                .await
                .unwrap();
        assert_eq!((joined, left), (1_700_000_000_000, 1_700_000_060_000));
        let pending: Vec<String> =
            sqlx::query_scalar("SELECT name FROM ledger_rewrites WHERE done_at = 0")
                .fetch_all(&old)
                .await
                .unwrap();
        assert_eq!(pending, ["1.0", "from_library"]);
    }

    #[tokio::test]
    async fn a_database_from_before_0_26_is_refused() {
        let old = sqlx::SqlitePool::connect("sqlite::memory:").await.unwrap();
        sqlx::query("PRAGMA user_version = 12")
            .execute(&old)
            .await
            .unwrap();
        assert!(super::migrate(&old).await.is_err());
    }
}
