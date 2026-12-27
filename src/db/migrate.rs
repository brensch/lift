//! The database's shape, one version at a time. `PRAGMA user_version` is the
//! version a database is at; [migrate] runs every step past it, in order,
//! each in its own transaction, at startup. A new database is made at the
//! latest version whole ([BASELINE]); a database from before 1.x's last
//! (version 20) is refused: nothing older is running. A new step is a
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
const LATEST: i64 = 35;

/// The oldest version a step here starts from: 1.x's.
const OLDEST: i64 = 20;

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
            "this database is at version {version}: only {OLDEST} (1.x) or later moves to 2.0"
        )
        .into());
    }
    if version < 21 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V21).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 21")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 22 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V22).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 22")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 23 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V23).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 23")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 24 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V24).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 24")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 25 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V25).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 25")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 26 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V26).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 26")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 27 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V27).execute(&mut *tx).await?;
        sqlx::raw_sql(V27_OURS).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 27")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 28 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V28).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 28")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 29 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V29).execute(&mut *tx).await?;
        sqlx::raw_sql(FRIENDSHIPS).execute(&mut *tx).await?;
        sqlx::raw_sql(V29_FRIENDS).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 29")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 30 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V30).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 30")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 31 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V31).execute(&mut *tx).await?;
        sqlx::raw_sql(V31_SO_FAR).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 31")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 32 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V32).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 32")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 33 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V33).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 33")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 34 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V34).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 34")
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
    }
    if version < 35 {
        let mut tx = pool.begin().await?;
        sqlx::raw_sql(V35).execute(&mut *tx).await?;
        sqlx::query("PRAGMA user_version = 35")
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

/// 2.0: every account's events are moved to 2.0's shapes (programs of
/// settings, `schlift_core::rewrite`) by the ledger when it opens, once.
const V21: &str = r#"
INSERT INTO ledger_rewrites (name) VALUES ('2.0');
"#;

/// Passkeys made before they were asked to be discoverable, and not
/// synced: Android kept such a passkey on the phone, found only by a
/// sign-in that names it, and every sign-in here names none. Each is
/// marked, so its account is asked to add a new one (`undiscoverable`).
const V22: &str = r#"
ALTER TABLE passkeys ADD COLUMN undiscoverable INTEGER NOT NULL DEFAULT 0;
UPDATE passkeys SET undiscoverable = 1
    WHERE json_extract(passkey_json, '$.cred.backup_eligible') = 0;
"#;

/// What every sign-in, token and registration looks up without reading the
/// whole table: the lapsed logins and tokens it clears, and whether anyone
/// connected a client.
const V23: &str = r#"
CREATE INDEX logins_expires ON logins(expires_at);
CREATE INDEX assistant_tokens_expires ON assistant_tokens(expires_at);
CREATE INDEX assistant_grants_client ON assistant_grants(client_id);
"#;

/// Built-in muscles' names are stored only when the person gave them
/// others: every account's events are moved so (`schlift_core::rewrite`)
/// by the ledger when it opens, once.
const V24: &str = r#"
INSERT INTO ledger_rewrites (name) VALUES ('muscle-names');
"#;

/// The photo sent with a report.
const V25: &str = r#"
CREATE TABLE bug_photos (
    report_id INTEGER PRIMARY KEY REFERENCES bug_reports(id) ON DELETE CASCADE,
    jpeg BLOB NOT NULL
);
"#;

/// What the owner says back on a report, and whether it is closed.
const V26: &str = r#"
CREATE TABLE ticket_replies (
    id INTEGER PRIMARY KEY,
    report_id INTEGER NOT NULL REFERENCES bug_reports(id) ON DELETE CASCADE,
    body TEXT NOT NULL,
    at_ms INTEGER NOT NULL
);
CREATE INDEX ticket_replies_report ON ticket_replies(report_id);
CREATE TABLE closed_tickets (
    report_id INTEGER PRIMARY KEY REFERENCES bug_reports(id) ON DELETE CASCADE,
    closed_at_ms INTEGER NOT NULL
);
"#;

/// Friends are one thing between two people (`FRIENDSHIPS`), made by
/// training together, gone for both when either removes it; every friend
/// may see the other's training and send them changes, so the switch's
/// table goes. A pair is kept if neither had removed the other since they
/// last trained together.
const V29: &str = r#"
DROP TABLE program_editors;
"#;

/// The friendships 29 makes, and what friends share, as [BASELINE] has them.
const FRIENDSHIPS: &str = r#"
-- Two people who are friends (gym bros), one row a pair, user_a < user_b:
-- made when they train together, deleted when either removes the other.
CREATE TABLE friendships (
    user_a TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    user_b TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    -- When they became friends (trained together), unix ms.
    made_at_ms INTEGER NOT NULL,
    PRIMARY KEY (user_a, user_b),
    CHECK (user_a < user_b)
) WITHOUT ROWID;
CREATE INDEX friendships_b ON friendships(user_b);
-- The workouts one friend has shared with another: each once, for as long as
-- they are friends.
CREATE TABLE shared_workouts (
    from_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    to_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    template_id TEXT NOT NULL,
    at_ms INTEGER NOT NULL,
    PRIMARY KEY (from_id, to_id, template_id)
) WITHOUT ROWID;
CREATE INDEX shared_workouts_to ON shared_workouts(to_id);
"#;

/// 29's friendships from who trained together and who removed whom.
const V29_FRIENDS: &str = r#"
INSERT INTO friendships (user_a, user_b, made_at_ms)
SELECT p.a, p.b, p.made FROM (
    SELECT m1.user_id AS a, m2.user_id AS b,
           MIN(MAX(m1.joined_at_ms, m2.joined_at_ms)) AS made,
           MAX(m1.joined_at_ms) AS last_a,
           MAX(m2.joined_at_ms) AS last_b
    FROM session_members m1
    JOIN session_members m2
      ON m2.session_id = m1.session_id AND m1.user_id < m2.user_id
    GROUP BY m1.user_id, m2.user_id
) p
WHERE NOT EXISTS (
    SELECT 1 FROM removed_friends r
    WHERE r.user_id = p.a AND r.friend_id = p.b AND r.removed_at_ms >= p.last_a
) AND NOT EXISTS (
    SELECT 1 FROM removed_friends r
    WHERE r.user_id = p.b AND r.friend_id = p.a AND r.removed_at_ms >= p.last_b
);
DROP TABLE removed_friends;
-- Being told of someone's starts goes with the friendship: a removal used
-- to leave the other side's.
DELETE FROM friend_alerts WHERE NOT EXISTS (
    SELECT 1 FROM friendships f
    WHERE f.user_a = MIN(user_id, friend_id) AND f.user_b = MAX(user_id, friend_id)
);
"#;

/// Programs say what an answer to how a lift went does, a target of reps
/// left is a hint, and an as-many-as-you-can set is a kind of set: every
/// account's events are moved so (`schlift_core::rewrite`) by the ledger
/// when it opens, once.
const V28: &str = r#"
INSERT INTO ledger_rewrites (name) VALUES ('lift-answers');
"#;

/// Events are stored as protobuf (events.proto), not JSON, and a change
/// that sets a lift's weight is a `SetWeight`, not a `SetByHand`: every
/// account's events are moved so (`schlift_core::rewrite`) by the ledger
/// when it opens, once, with any JSON move still waiting.
const V30: &str = r#"
INSERT INTO ledger_rewrites (name) VALUES ('proto-events');
"#;

/// What achievements count outside a workout.
const V31: &str = r#"
-- What people did in the app outside a workout that achievements count
-- (db/moments.rs): each release they used, the release notes opened, each
-- change of emoji. detail tells one from another of its kind, so one told
-- of twice is kept once. A 'first' is a workout_id that was the first
-- anyone finished on the release in detail: one person's, for good.
CREATE TABLE moments (
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    kind TEXT NOT NULL,
    detail TEXT NOT NULL DEFAULT '',
    at_ms INTEGER NOT NULL,
    workout_id TEXT NOT NULL DEFAULT '',
    PRIMARY KEY (user_id, kind, detail)
) WITHOUT ROWID;
CREATE UNIQUE INDEX moments_first ON moments(detail) WHERE kind = 'first';
"#;

/// The releases people used and the release notes they read before moments
/// were kept, from the page views still held.
const V31_SO_FAR: &str = r#"
INSERT INTO moments (user_id, kind, detail, at_ms)
SELECT user_id, 'release', app_version, MIN(entered_at_ms) FROM page_views
WHERE (app_version GLOB '[1-9]*.*.*' OR app_version GLOB '0.[1-9]*.*')
  AND user_id IN (SELECT id FROM users)
GROUP BY user_id, app_version;
INSERT INTO moments (user_id, kind, detail, at_ms)
SELECT user_id, 'release_notes', '', MIN(entered_at_ms) FROM page_views
WHERE page = '/changelog' AND user_id IN (SELECT id FROM users)
GROUP BY user_id;
"#;

/// The quotes accepted before moments of them were kept. When was never
/// kept: it is when the first was sent, or now where only the app's own
/// ([`V27_OURS`]), which have no time, were.
const V33: &str = r#"
INSERT OR IGNORE INTO moments (user_id, kind, at_ms)
SELECT user_id, 'quote_accepted',
    COALESCE(MIN(NULLIF(created_at_ms, 0)), CAST(strftime('%s', 'now') AS INTEGER) * 1000)
FROM quotes
WHERE status = 2 GROUP BY user_id;
"#;

/// Whether an assistant's feedback is that something went wrong.
const V34: &str = "ALTER TABLE assistant_feedback ADD COLUMN trouble INTEGER NOT NULL DEFAULT 0;";

/// What went wrong in the app, and what the owner was told of it.
const V35: &str = r#"
-- What went wrong in the app (db/failures.rs): one row for each thing (tag
-- to line) that failed for someone on a UTC day, in one version. log is
-- its latest line of the app's log, for as long as those are kept.
CREATE TABLE failures (
    id INTEGER PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    epoch_day INTEGER NOT NULL,
    app_version TEXT NOT NULL,
    platform TEXT NOT NULL,
    tag TEXT NOT NULL,
    message TEXT NOT NULL,
    kind TEXT NOT NULL,
    file TEXT NOT NULL,
    line INTEGER NOT NULL,
    expected INTEGER NOT NULL,
    count INTEGER NOT NULL,
    first_at_ms INTEGER NOT NULL,
    last_at_ms INTEGER NOT NULL,
    log TEXT NOT NULL,
    added_at_ms INTEGER NOT NULL,
    UNIQUE (tag, message, kind, file, app_version, line, epoch_day, user_id, platform)
);
CREATE INDEX failures_user ON failures(user_id);
CREATE INDEX failures_day ON failures(epoch_day);
-- What the owner was told of them: 'new' or 'more' people, at once, or new in
-- the day's 'digest'; and how many people it was then. All one message told
-- has one told_at_ms.
CREATE TABLE failure_alerts (
    about TEXT NOT NULL,
    tag TEXT NOT NULL,
    message TEXT NOT NULL,
    kind TEXT NOT NULL,
    file TEXT NOT NULL,
    app_version TEXT NOT NULL,
    people INTEGER NOT NULL,
    told_at_ms INTEGER NOT NULL
);
CREATE INDEX failure_alerts_told ON failure_alerts(told_at_ms);
"#;

/// Each call an assistant made to a tool (`tool_calls`).
const V32: &str = r#"
CREATE TABLE tool_calls (
    id INTEGER PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    client_name TEXT NOT NULL,
    tool TEXT NOT NULL,
    outcome TEXT NOT NULL,
    for_friend INTEGER NOT NULL,
    duration_ms INTEGER NOT NULL,
    answer_bytes INTEGER NOT NULL,
    called_at_ms INTEGER NOT NULL
);
CREATE INDEX tool_calls_user ON tool_calls(user_id);
CREATE INDEX tool_calls_called ON tool_calls(called_at_ms);
"#;

/// The motivational quotes people suggest, and what became of each
/// (`QuoteStatus`).
const V27: &str = r#"
CREATE TABLE quotes (
    id INTEGER PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    text TEXT NOT NULL,
    status INTEGER NOT NULL DEFAULT 1,
    created_at_ms INTEGER NOT NULL
);
CREATE INDEX quotes_user ON quotes(user_id);
CREATE INDEX quotes_status ON quotes(status);
"#;

/// The ones the app came with, as suggested by whoever wrote them, where
/// there is such an account.
const V27_OURS: &str = r#"
WITH ours(text) AS (VALUES
    ('lift more weight and you will become more huge.'),
    ('people will like you more if you lift more weight'),
    ('people who lift less weight are ok but people who lift more weight are nice.'),
    ('if you can''t lift the weight, then try harder so that you can lift that weight.'),
    ('don''t think of the weight as heavy, think of it as light, and then lift it'),
    ('to err is human, to lift is divine.'),
    ('you don''t need this motivation, you are strong and motivation comes from within (sick meta motivation)'),
    ('if you lift you will likely become stronger, which will lead to you being able to lift more, which will lead to you being stronger, etc you get it.'),
    ('lifting is the only thing you''re allowed to do in prison (uncited). you are likely not in prison, but you''re still allowed to lift. that is nice.'),
    ('keep on lifting, i think you''re really good at it (app riz)'),
    ('your butt looks really good when you lift'),
    ('the pump you feel while lifting is the same pump that Arnie feels while lifting'),
    ('you don''t need therapy, you need to lift, eat well, and sleep well (not a funny one, actual thought i have)'),
    ('if runners get marathons, then lifters should get something. and not like the one where that lady pooped her pants, something less cringe. not motivation, just a thought.')
)
INSERT INTO quotes (user_id, text, status, created_at_ms)
SELECT users.id, ours.text, 2, 0 FROM ours JOIN users ON users.username = 'brend';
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
    created_ip TEXT,
    -- 1: made before passkeys were asked to be discoverable, and not
    -- synced, so a sign-in that names no passkey may never find it (V22).
    undiscoverable INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX passkeys_user ON passkeys(user_id);

CREATE TABLE logins (
    token_hash TEXT PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    expires_at INTEGER NOT NULL,
    created_at INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX logins_user ON logins(user_id);
CREATE INDEX logins_expires ON logins(expires_at);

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

-- What people did in the app outside a workout that achievements count
-- (db/moments.rs): each release they used, the release notes opened, each
-- change of emoji. detail tells one from another of its kind, so one told
-- of twice is kept once. A 'first' is a workout_id that was the first
-- anyone finished on the release in detail: one person's, for good.
CREATE TABLE moments (
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    kind TEXT NOT NULL,
    detail TEXT NOT NULL DEFAULT '',
    at_ms INTEGER NOT NULL,
    workout_id TEXT NOT NULL DEFAULT '',
    PRIMARY KEY (user_id, kind, detail)
) WITHOUT ROWID;
CREATE UNIQUE INDEX moments_first ON moments(detail) WHERE kind = 'first';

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
CREATE INDEX assistant_grants_client ON assistant_grants(client_id);
CREATE TABLE assistant_tokens (
    token_hash TEXT PRIMARY KEY,
    grant_id TEXT NOT NULL REFERENCES assistant_grants(grant_id) ON DELETE CASCADE,
    -- 'access' or 'refresh'.
    kind TEXT NOT NULL,
    expires_at INTEGER NOT NULL,
    used_at INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX assistant_tokens_grant ON assistant_tokens(grant_id);
CREATE INDEX assistant_tokens_expires ON assistant_tokens(expires_at);
CREATE TABLE assistant_feedback (
    id INTEGER PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    -- As the client registered it ("Claude").
    client_name TEXT NOT NULL,
    -- The tool it is about, or ''.
    tool TEXT NOT NULL DEFAULT '',
    text TEXT NOT NULL,
    created_at INTEGER NOT NULL,
    -- Something went wrong, rather than how it went.
    trouble INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX assistant_feedback_user ON assistant_feedback(user_id, created_at);

-- One row per call to a tool: whose assistant, which tool, what came of it
-- (tool_calls::Outcome) and what it cost. Never what was asked or answered.
CREATE TABLE tool_calls (
    id INTEGER PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    client_name TEXT NOT NULL,
    tool TEXT NOT NULL,
    outcome TEXT NOT NULL,
    for_friend INTEGER NOT NULL,
    duration_ms INTEGER NOT NULL,
    answer_bytes INTEGER NOT NULL,
    called_at_ms INTEGER NOT NULL
);
CREATE INDEX tool_calls_user ON tool_calls(user_id);
CREATE INDEX tool_calls_called ON tool_calls(called_at_ms);

-- What went wrong in the app (db/failures.rs): one row for each thing (tag
-- to line) that failed for someone on a UTC day, in one version. log is
-- its latest line of the app's log, for as long as those are kept.
CREATE TABLE failures (
    id INTEGER PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    epoch_day INTEGER NOT NULL,
    app_version TEXT NOT NULL,
    platform TEXT NOT NULL,
    tag TEXT NOT NULL,
    message TEXT NOT NULL,
    kind TEXT NOT NULL,
    file TEXT NOT NULL,
    line INTEGER NOT NULL,
    expected INTEGER NOT NULL,
    count INTEGER NOT NULL,
    first_at_ms INTEGER NOT NULL,
    last_at_ms INTEGER NOT NULL,
    log TEXT NOT NULL,
    added_at_ms INTEGER NOT NULL,
    UNIQUE (tag, message, kind, file, app_version, line, epoch_day, user_id, platform)
);
CREATE INDEX failures_user ON failures(user_id);
CREATE INDEX failures_day ON failures(epoch_day);
-- What the owner was told of them: 'new' or 'more' people, at once, or new in
-- the day's 'digest'; and how many people it was then. All one message told
-- has one told_at_ms.
CREATE TABLE failure_alerts (
    about TEXT NOT NULL,
    tag TEXT NOT NULL,
    message TEXT NOT NULL,
    kind TEXT NOT NULL,
    file TEXT NOT NULL,
    app_version TEXT NOT NULL,
    people INTEGER NOT NULL,
    told_at_ms INTEGER NOT NULL
);
CREATE INDEX failure_alerts_told ON failure_alerts(told_at_ms);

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

-- Deleted accounts whose rows the files still hold, and the files to scrub
-- (kind 'telemetry': every telemetry archive, file '').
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

-- What someone sent from the app's Bug/feature page: their words and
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

-- The photo sent with a report, if there was one. It goes with its report:
-- when the account is deleted, or the report's month moves to its file.
CREATE TABLE bug_photos (
    report_id INTEGER PRIMARY KEY REFERENCES bug_reports(id) ON DELETE CASCADE,
    jpeg BLOB NOT NULL
);

-- The motivational quotes people suggest. status is QuoteStatus: waiting
-- (1), accepted (2) and given to everyone, or declined (3).
CREATE TABLE quotes (
    id INTEGER PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    text TEXT NOT NULL,
    status INTEGER NOT NULL DEFAULT 1,
    created_at_ms INTEGER NOT NULL
);
CREATE INDEX quotes_user ON quotes(user_id);
CREATE INDEX quotes_status ON quotes(status);

-- What the owner said back on a report, and the reports that are closed.
-- Both go with their report, as its photo does.
CREATE TABLE ticket_replies (
    id INTEGER PRIMARY KEY,
    report_id INTEGER NOT NULL REFERENCES bug_reports(id) ON DELETE CASCADE,
    body TEXT NOT NULL,
    at_ms INTEGER NOT NULL
);
CREATE INDEX ticket_replies_report ON ticket_replies(report_id);
CREATE TABLE closed_tickets (
    report_id INTEGER PRIMARY KEY REFERENCES bug_reports(id) ON DELETE CASCADE,
    closed_at_ms INTEGER NOT NULL
);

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

-- Two people who are friends (gym bros), one row a pair, user_a < user_b:
-- made when they train together, deleted when either removes the other.
CREATE TABLE friendships (
    user_a TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    user_b TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    -- When they became friends (trained together), unix ms.
    made_at_ms INTEGER NOT NULL,
    PRIMARY KEY (user_a, user_b),
    CHECK (user_a < user_b)
) WITHOUT ROWID;
CREATE INDEX friendships_b ON friendships(user_b);
-- The workouts one friend has shared with another: each once, for as long as
-- they are friends.
CREATE TABLE shared_workouts (
    from_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    to_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    template_id TEXT NOT NULL,
    at_ms INTEGER NOT NULL,
    PRIMARY KEY (from_id, to_id, template_id)
) WITHOUT ROWID;
CREATE INDEX shared_workouts_to ON shared_workouts(to_id);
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

    /// The tables 29 drops.
    const DROPPED_IN_29: &str = "
CREATE TABLE removed_friends (
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    friend_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    removed_at_ms INTEGER NOT NULL,
    PRIMARY KEY (user_id, friend_id)
);
CREATE TABLE program_editors (
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    editor_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    created_at INTEGER NOT NULL,
    PRIMARY KEY (user_id, editor_id)
);
CREATE INDEX program_editors_editor ON program_editors(editor_id);
";

    /// The schema at 21 (and 20; 21 only marked a rewrite): the baseline
    /// without the columns 22 and 34 add, the indexes 23 does and the tables 29,
    /// 31, 32 and 35 do, and with the tables 29 drops.
    fn v21_schema() -> String {
        let column = "created_ip TEXT,\n    -- 1: made before passkeys were asked to be discoverable, and not\n    -- synced, so a sign-in that names no passkey may never find it (V22).\n    undiscoverable INTEGER NOT NULL DEFAULT 0\n";
        assert!(super::BASELINE.contains(column));
        let mut schema = super::BASELINE.replace(column, "created_ip TEXT\n");
        for index in super::V23.lines().filter(|l| !l.is_empty()) {
            assert!(schema.contains(index), "{index}");
            schema = schema.replace(index, "");
        }
        for step in [
            super::V25,
            super::V26,
            super::V27,
            super::V31,
            super::V32,
            super::V35,
        ] {
            assert!(schema.contains(step.trim()));
            schema = schema.replace(step.trim(), "");
        }
        let column = "created_at INTEGER NOT NULL,\n    -- Something went wrong, rather than how it went.\n    trouble INTEGER NOT NULL DEFAULT 0\n";
        assert!(schema.contains(column));
        schema = schema.replace(column, "created_at INTEGER NOT NULL\n");
        assert!(schema.contains(super::FRIENDSHIPS.trim()));
        schema.replace(super::FRIENDSHIPS.trim(), "") + DROPPED_IN_29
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
        let indexes: Vec<String> = sqlx::query_scalar(
            "SELECT tbl_name || ' ' || name || ' ' || coalesce(sql, '') FROM sqlite_master
             WHERE type = 'index' ORDER BY name",
        )
        .fetch_all(pool)
        .await
        .unwrap();
        out.push(("indexes".to_string(), indexes));
        out
    }

    /// What a sign-in, a token and a registration run reads no table whole.
    #[tokio::test]
    async fn the_clean_ups_on_each_sign_in_use_indexes() {
        let db = ServerDb::new_in_dir(&temp_dir()).await.unwrap();
        // The clients, which are what is counted, and the codes (they last
        // ten minutes), are read whole; the grants never.
        let evicting: &[&str] = &["SCAN c", "SCAN assistant_codes"];
        for (query, read_whole) in [
            ("DELETE FROM logins WHERE expires_at <= 5", &[][..]),
            ("DELETE FROM assistant_tokens WHERE expires_at <= 5", &[]),
            (crate::db::EVICT_CLIENTS, evicting),
        ] {
            let plan: Vec<(i64, i64, i64, String)> =
                sqlx::query_as(sqlx::AssertSqlSafe(format!("EXPLAIN QUERY PLAN {query}")))
                    .fetch_all(&db.read_pool)
                    .await
                    .unwrap();
            for (_, _, _, step) in plan {
                assert!(
                    !step.starts_with("SCAN") || read_whole.contains(&step.as_str()),
                    "{query}: {step}"
                );
            }
        }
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

    /// A database at 1.x's version (20) has the baseline's schema, and its
    /// events are marked to move to 2.0.
    #[tokio::test]
    async fn a_database_from_1_x_moves_to_2_0() {
        let fresh = sqlx::SqlitePool::connect("sqlite::memory:").await.unwrap();
        sqlx::raw_sql(super::BASELINE)
            .execute(&fresh)
            .await
            .unwrap();
        let old = sqlx::SqlitePool::connect("sqlite::memory:").await.unwrap();
        sqlx::raw_sql(sqlx::AssertSqlSafe(v21_schema()))
            .execute(&old)
            .await
            .unwrap();
        sqlx::raw_sql("PRAGMA user_version = 20;")
            .execute(&old)
            .await
            .unwrap();
        super::migrate(&old).await.unwrap();
        assert_eq!(version(&old).await, super::LATEST);
        assert_eq!(schema(&old).await, schema(&fresh).await);
        let pending: Vec<String> =
            sqlx::query_scalar("SELECT name FROM ledger_rewrites WHERE done_at = 0 ORDER BY name")
                .fetch_all(&old)
                .await
                .unwrap();
        assert_eq!(
            pending,
            ["2.0", "lift-answers", "muscle-names", "proto-events"]
        );
    }

    /// 29 makes one friendship a pair that trained together, unless either
    /// had removed the other since they last did.
    #[tokio::test]
    async fn friends_become_one_friendship_a_pair() {
        let old = sqlx::SqlitePool::connect("sqlite::memory:").await.unwrap();
        sqlx::raw_sql(sqlx::AssertSqlSafe(v21_schema()))
            .execute(&old)
            .await
            .unwrap();
        sqlx::raw_sql(
            "PRAGMA user_version = 20;
             INSERT INTO users (id, username, invite_token, created_at, emoji, color_hex)
             VALUES ('a', 'a', 'ia', 0, '', ''), ('b', 'b', 'ib', 0, '', ''),
                    ('c', 'c', 'ic', 0, '', ''), ('d', 'd', 'id', 0, '', ''),
                    ('e', 'e', 'ie', 0, '', '');
             INSERT INTO session_members (session_id, user_id, joined_at_ms, left_at_ms)
             VALUES ('s1', 'a', 100, 1), ('s1', 'b', 110, 1),
                    ('s2', 'a', 100, 1), ('s2', 'c', 120, 1),
                    ('s3', 'a', 100, 1), ('s3', 'd', 100, 1),
                    ('s4', 'd', 300, 1), ('s4', 'a', 310, 1),
                    ('s5', 'e', 100, 1), ('s5', 'b', 100, 1);
             -- a removed b after s1; c removed a before s2; a removed d
             -- between s3 and s4; b removed e after s5.
             INSERT INTO removed_friends (user_id, friend_id, removed_at_ms)
             VALUES ('a', 'b', 200), ('c', 'a', 50), ('a', 'd', 200), ('b', 'e', 200);",
        )
        .execute(&old)
        .await
        .unwrap();
        // b is still told of a, who removed them; c of a, a friend.
        sqlx::raw_sql(
            "INSERT INTO friend_alerts (user_id, friend_id, kind, created_at)
             VALUES ('b', 'a', 'started', 1), ('c', 'a', 'started', 1);",
        )
        .execute(&old)
        .await
        .unwrap();
        super::migrate(&old).await.unwrap();
        let told: Vec<String> = sqlx::query_scalar("SELECT user_id FROM friend_alerts")
            .fetch_all(&old)
            .await
            .unwrap();
        assert_eq!(told, ["c"]);
        let pairs: Vec<(String, String, i64)> = sqlx::query_as(
            "SELECT user_a, user_b, made_at_ms FROM friendships ORDER BY user_a, user_b",
        )
        .fetch_all(&old)
        .await
        .unwrap();
        assert_eq!(
            pairs,
            [("a".into(), "c".into(), 120), ("a".into(), "d".into(), 100)]
        );
    }

    /// 27 gives the quotes the app came with to whoever wrote them, where
    /// there is such an account.
    #[tokio::test]
    async fn the_apps_own_quotes_are_their_writers() {
        for (name, quotes) in [("brend", 14), ("ann", 0)] {
            let old = sqlx::SqlitePool::connect("sqlite::memory:").await.unwrap();
            sqlx::raw_sql(sqlx::AssertSqlSafe(v21_schema()))
                .execute(&old)
                .await
                .unwrap();
            sqlx::query(
                "INSERT INTO users (id, username, invite_token, created_at, emoji, color_hex)
                 VALUES ('u', ?, 'i', 1, '', '')",
            )
            .bind(name)
            .execute(&old)
            .await
            .unwrap();
            sqlx::raw_sql("PRAGMA user_version = 21;")
                .execute(&old)
                .await
                .unwrap();
            super::migrate(&old).await.unwrap();
            let given: i64 = sqlx::query_scalar(
                "SELECT COUNT(*) FROM quotes WHERE user_id = 'u' AND status = 2",
            )
            .fetch_one(&old)
            .await
            .unwrap();
            assert_eq!(given, quotes);
        }
    }

    /// 22 marks the passkeys made before passkeys were asked to be
    /// discoverable and not synced, and asks only accounts with no other
    /// passkey for a new one.
    #[tokio::test]
    async fn passkeys_no_sign_in_may_find_are_marked() {
        let dir = temp_dir();
        let path = dir.join("server.sqlite");
        let old = sqlx::SqlitePool::connect_with(
            sqlx::sqlite::SqliteConnectOptions::new()
                .filename(&path)
                .create_if_missing(true),
        )
        .await
        .unwrap();
        sqlx::raw_sql(sqlx::AssertSqlSafe(v21_schema()))
            .execute(&old)
            .await
            .unwrap();
        sqlx::raw_sql("PRAGMA user_version = 21;")
            .execute(&old)
            .await
            .unwrap();
        let passkey = |user: &str, id: &str, synced: bool| {
            format!(
                "INSERT INTO passkeys (credential_id, user_id, passkey_json, created_at) VALUES \
                 ('{id}', '{user}', '{{\"cred\":{{\"backup_eligible\":{synced}}},\"cred_name\":\"k\"}}', 0);"
            )
        };
        let mut rows = String::new();
        for user in ["stuck", "mixed", "fine", "none"] {
            rows += &format!(
                "INSERT INTO users (id, username, invite_token, created_at, emoji, color_hex) \
                 VALUES ('{user}', '{user}', '{user}', 0, '', '');"
            );
        }
        rows += &passkey("stuck", "a", false);
        rows += &passkey("mixed", "b", false);
        rows += &passkey("mixed", "c", true);
        rows += &passkey("fine", "d", true);
        sqlx::raw_sql(sqlx::AssertSqlSafe(rows))
            .execute(&old)
            .await
            .unwrap();
        old.close().await;

        let db = ServerDb::new_in_dir(&dir).await.unwrap();
        let marked: Vec<String> = sqlx::query_scalar(
            "SELECT credential_id FROM passkeys WHERE undiscoverable = 1 ORDER BY credential_id",
        )
        .fetch_all(&db.read_pool)
        .await
        .unwrap();
        assert_eq!(marked, ["a", "b"]);
        // Stuck passkeys: remove once none is left (docs/architecture/auth.md).
        for (user, asked) in [
            ("stuck", true),
            ("mixed", false),
            ("fine", false),
            ("none", false),
        ] {
            assert_eq!(db.needs_new_passkey(user).await.unwrap(), asked, "{user}");
        }
    }

    /// Releases used and release notes read before moments were kept count
    /// from the page views of them.
    #[tokio::test]
    async fn moments_begin_with_the_page_views_held() {
        let db = sqlx::SqlitePool::connect("sqlite::memory:").await.unwrap();
        sqlx::raw_sql(
            "CREATE TABLE users (id TEXT PRIMARY KEY);
             CREATE TABLE page_views (user_id TEXT, page TEXT, entered_at_ms INTEGER, app_version TEXT);
             INSERT INTO users VALUES ('a');
             INSERT INTO page_views VALUES
                ('a', '/', 5, '26.52.3'), ('a', '/', 3, '26.52.3'), ('a', '/', 1, '0.0.0'),
                ('a', '/changelog', 4, '0.26.0'), ('a', '/', 2, ''),
                ('gone', '/changelog', 1, '26.52.3');",
        )
        .execute(&db)
        .await
        .unwrap();
        sqlx::raw_sql(super::V31).execute(&db).await.unwrap();
        sqlx::raw_sql(super::V31_SO_FAR).execute(&db).await.unwrap();
        let kept: Vec<(String, String, i64)> =
            sqlx::query_as("SELECT kind, detail, at_ms FROM moments ORDER BY at_ms, kind")
                .fetch_all(&db)
                .await
                .unwrap();
        let row = |kind: &str, detail: &str, at_ms| (kind.to_string(), detail.to_string(), at_ms);
        assert_eq!(
            kept,
            [
                row("release", "26.52.3", 3),
                row("release", "0.26.0", 4),
                row("release_notes", "", 4)
            ]
        );
    }

    /// Quotes accepted before their moments were kept count, the app's own
    /// (which have no time) too; ones waiting or declined don't.
    #[tokio::test]
    async fn quotes_accepted_so_far_count() {
        let db = sqlx::SqlitePool::connect("sqlite::memory:").await.unwrap();
        sqlx::raw_sql(
            "CREATE TABLE users (id TEXT PRIMARY KEY);
             INSERT INTO users VALUES ('a'), ('b'), ('c'), ('own');
             CREATE TABLE quotes (user_id TEXT, status INTEGER, created_at_ms INTEGER);
             INSERT INTO quotes VALUES
                ('a', 2, 9), ('a', 2, 5), ('a', 1, 3), ('own', 2, 0), ('b', 1, 1), ('c', 3, 1);",
        )
        .execute(&db)
        .await
        .unwrap();
        sqlx::raw_sql(super::V31).execute(&db).await.unwrap();
        sqlx::raw_sql(super::V33).execute(&db).await.unwrap();
        let kept: Vec<(String, i64)> = sqlx::query_as(
            "SELECT user_id, at_ms FROM moments WHERE kind = 'quote_accepted' ORDER BY user_id",
        )
        .fetch_all(&db)
        .await
        .unwrap();
        assert_eq!(kept[0], ("a".into(), 5));
        assert_eq!((kept.len(), kept[1].0.as_str()), (2, "own"));
        assert!(kept[1].1 > 0, "a time of 0 is one not earned");
    }

    #[tokio::test]
    async fn a_database_from_before_1_x_is_refused() {
        let old = sqlx::SqlitePool::connect("sqlite::memory:").await.unwrap();
        sqlx::query("PRAGMA user_version = 19")
            .execute(&old)
            .await
            .unwrap();
        assert!(super::migrate(&old).await.is_err());
    }
}
