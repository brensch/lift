//! What the account file is made of: its tables, the format it says it is,
//! and the move of a file from before 2.0.

use super::*;

pub(super) const SCHEMA: &str = r#"
CREATE TABLE IF NOT EXISTS meta (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL
);

-- The account as placed up to `seq`, written down (schlift_core::snapshot,
-- by the rules `fold`): from the server whole, or this file's own fold of
-- what it placed.
CREATE TABLE IF NOT EXISTS base (
    id INTEGER PRIMARY KEY CHECK (id = 1),
    seq INTEGER NOT NULL,
    fold TEXT NOT NULL,
    state BLOB NOT NULL
);

-- Events the server placed after the base, in its order, each an event as
-- JSON (schlift_core::events): folded into the base once there are
-- `FOLD_PLACED_AT`, and deleted.
CREATE TABLE IF NOT EXISTS placed (
    seq INTEGER PRIMARY KEY,
    id TEXT NOT NULL UNIQUE,
    event TEXT NOT NULL
);

-- Events recorded on this device that the server hasn't given a place yet,
-- oldest first: sent on every connect until they come back with one.
CREATE TABLE IF NOT EXISTS pending (
    n INTEGER PRIMARY KEY AUTOINCREMENT,
    id TEXT NOT NULL UNIQUE,
    event TEXT NOT NULL
);

-- Heart rate heard during a workout under way, this device's alone and
-- never synced: once the workout ends it is recorded whole, as one event,
-- and cleared from here.
CREATE TABLE IF NOT EXISTS heart_rate (
    workout_id TEXT NOT NULL,
    sampled_at_ms INTEGER NOT NULL,
    bpm REAL NOT NULL,
    PRIMARY KEY (workout_id, sampled_at_ms)
) WITHOUT ROWID;

-- Each finished workout's heart rate as last recorded (HeartRateRecorded's
-- start and packed readings), from its events, an import, or the server
-- filling in what a base from it left out. An empty `packed`: the server
-- holds none, so it isn't asked again.
CREATE TABLE IF NOT EXISTS workout_heart_rate (
    workout_id TEXT PRIMARY KEY,
    start_ms INTEGER NOT NULL,
    packed TEXT NOT NULL
) WITHOUT ROWID;

-- Who else was in each session, as the server last said
-- (`SessionRoster`, encoded; no partners for one the server didn't name).
CREATE TABLE IF NOT EXISTS session_roster (
    session_id TEXT PRIMARY KEY,
    roster BLOB NOT NULL
) WITHOUT ROWID;
"#;

/// What `PRAGMA user_version` says a file is: 7 since programs say what an
/// answer to how a lift went does (6 since built-in muscles' names stopped
/// being stored, 5 was 2.0's). A file from before keeps only
/// who it's for and its events not yet sent, moved to today's shapes
/// (`schlift_core::rewrite`); the server sends the rest again.
pub(super) const FORMAT: i64 = 7;

/// A file from before [FORMAT] (or a new one): who it's for, its events not
/// yet sent, moved to today's shapes, and the heart rate it keeps (the
/// server sends the account again, never with that); everything else (the
/// base, what was placed, heart rate heard) goes.
pub(super) fn from_before(conn: &mut Connection) -> StoreResult<()> {
    let has = |table: &str| -> StoreResult<bool> {
        conn.query_row(
            "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?",
            [table],
            |_| Ok(()),
        )
        .optional()
        .map(|found| found.is_some())
        .map_err(storage)
    };
    let (has_pending, has_meta) = (has("pending")?, has("meta")?);
    let heart_rate: Vec<(String, i64, String)> = if has("workout_heart_rate")? {
        let mut query = conn
            .prepare("SELECT workout_id, start_ms, packed FROM workout_heart_rate")
            .map_err(storage)?;
        let rows = query
            .query_map([], |r| Ok((r.get(0)?, r.get(1)?, r.get(2)?)))
            .map_err(storage)?
            .collect::<Result<Vec<_>, _>>()
            .map_err(storage)?;
        rows
    } else {
        Vec::new()
    };
    let waiting: Vec<serde_json::Value> = if has_pending {
        let mut query = conn
            .prepare("SELECT event FROM pending ORDER BY n")
            .map_err(storage)?;
        let rows = query
            .query_map([], |r| r.get::<_, String>(0))
            .map_err(storage)?
            .collect::<Result<Vec<_>, _>>()
            .map_err(storage)?;
        rows.iter()
            .filter_map(|json| serde_json::from_str(json).ok())
            .collect()
    } else {
        Vec::new()
    };
    let tx = conn.transaction().map_err(storage)?;
    let kept: Vec<(String, String)> = if has_meta {
        let mut query = tx
            .prepare("SELECT key, value FROM meta WHERE key IN ('user_id', 'name')")
            .map_err(storage)?;
        let rows = query
            .query_map([], |r| Ok((r.get(0)?, r.get(1)?)))
            .map_err(storage)?
            .collect::<Result<Vec<_>, _>>()
            .map_err(storage)?;
        rows
    } else {
        Vec::new()
    };
    let tables: Vec<String> = {
        let mut query = tx
            .prepare(
                "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
            )
            .map_err(storage)?;
        let rows = query
            .query_map([], |r| r.get(0))
            .map_err(storage)?
            .collect::<Result<Vec<_>, _>>()
            .map_err(storage)?;
        rows
    };
    for table in tables {
        tx.execute_batch(&format!("DROP TABLE \"{table}\""))
            .map_err(storage)?;
    }
    tx.execute_batch(SCHEMA).map_err(storage)?;
    for (key, value) in kept {
        tx.execute("INSERT INTO meta (key, value) VALUES (?, ?)", [key, value])
            .map_err(storage)?;
    }
    for (workout_id, start_ms, packed) in &heart_rate {
        tx.execute(
            "INSERT INTO workout_heart_rate (workout_id, start_ms, packed) VALUES (?, ?, ?)",
            params![workout_id, start_ms, packed],
        )
        .map_err(storage)?;
    }
    for event in waiting.iter().filter_map(schlift_core::rewrite::event) {
        let json = serde_json::to_string(&Event {
            seq: 0,
            ..event.clone()
        })
        .map_err(storage)?;
        tx.execute(
            "INSERT OR IGNORE INTO pending (id, event) VALUES (?, ?)",
            [&event.id, &json],
        )
        .map_err(storage)?;
    }
    tx.execute_batch(&format!("PRAGMA user_version = {FORMAT};"))
        .map_err(storage)?;
    tx.commit().map_err(storage)
}
