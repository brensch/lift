//! What the account file is made of: its tables, the format it says it is,
//! and the moves of a file from before.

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

-- Events the server placed after the base, in its order, each an `Event`
-- (events.proto) as the server sent it: folded into the base once there are
-- `FOLD_PLACED_AT`, and deleted.
CREATE TABLE IF NOT EXISTS placed (
    seq INTEGER PRIMARY KEY,
    id TEXT NOT NULL UNIQUE,
    event BLOB NOT NULL
);

-- Events recorded on this device that the server hasn't given a place yet,
-- oldest first, each an `Event`: sent on every connect until they come
-- back with one.
CREATE TABLE IF NOT EXISTS pending (
    n INTEGER PRIMARY KEY AUTOINCREMENT,
    id TEXT NOT NULL UNIQUE,
    event BLOB NOT NULL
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
-- start, and its readings: a `HeartRateRecorded` holding only them), from
-- its events, an import, or the server filling in what a base from it left
-- out. Empty `readings`: the server holds none, so it isn't asked again.
CREATE TABLE IF NOT EXISTS workout_heart_rate (
    workout_id TEXT PRIMARY KEY,
    start_ms INTEGER NOT NULL,
    readings BLOB NOT NULL
) WITHOUT ROWID;

-- Who else was in each session, as the server last said
-- (`SessionRoster`, encoded; no partners for one the server didn't name).
CREATE TABLE IF NOT EXISTS session_roster (
    session_id TEXT PRIMARY KEY,
    roster BLOB NOT NULL
) WITHOUT ROWID;
"#;

/// What `PRAGMA user_version` says a file is: 8 since events are stored as
/// protobuf (7 since programs say what an answer to how a lift went does, 6
/// since built-in muscles' names stopped being stored, 5 was 2.0's). A file
/// of 7 moves in place ([from_json]); one from before keeps only who it's
/// for, its events not yet sent and the heart rate it keeps ([from_before]);
/// the server sends the rest again.
pub(super) const FORMAT: i64 = 8;

/// The last format that stored events as JSON.
pub(super) const JSON: i64 = 7;

/// A file of format 7 moved to 8 where it is, in one transaction: each
/// event, placed and waiting, written again as protobuf, and the heart
/// rate kept. An event waiting that no longer reads stops the move (the
/// file stays as it was, and doesn't open): what waits is never dropped.
/// One placed that doesn't read lets go of the base and everything placed,
/// for the server to send again; heart rate that doesn't read is asked
/// for again. The base stays, the phase and the changes in it moved too: it
/// says by which rules it was folded, and is what shows until the server
/// sends the account again. One that doesn't read goes, as those do.
pub(super) fn from_json(conn: &mut Connection) -> StoreResult<()> {
    let tx = conn.transaction().map_err(storage)?;
    tx.execute_batch(
        "ALTER TABLE placed RENAME TO placed_json;
         ALTER TABLE pending RENAME TO pending_json;
         ALTER TABLE workout_heart_rate RENAME TO workout_heart_rate_json;",
    )
    .map_err(storage)?;
    tx.execute_batch(SCHEMA).map_err(storage)?;
    let placed = texts(&tx, "SELECT event FROM placed_json ORDER BY seq")?
        .into_iter()
        .map(|json| moved(&json))
        .collect::<StoreResult<Vec<Event>>>();
    let base = tx
        .query_row("SELECT state FROM base", [], |r| r.get::<_, Vec<u8>>(0))
        .optional()
        .map_err(storage)?
        .map(|state| schlift_core::legacy::base(&state))
        .transpose();
    match placed.and_then(|placed| Ok((placed, base?))) {
        Ok((placed, base)) => {
            if let Some(state) = base {
                tx.execute("UPDATE base SET state = ?", [state])
                    .map_err(storage)?;
            }
            for event in &placed {
                tx.prepare_cached("INSERT INTO placed (seq, id, event) VALUES (?, ?, ?)")
                    .and_then(|mut insert| {
                        insert.execute(params![event.seq, event.id, wire::encode(event)])
                    })
                    .map_err(storage)?;
            }
        }
        Err(_) => {
            tx.execute("DELETE FROM base", []).map_err(storage)?;
            write_last_id(&tx, "")?;
        }
    }
    // In their order: `n` is kept.
    let mut query = tx
        .prepare("SELECT n, event FROM pending_json ORDER BY n")
        .map_err(storage)?;
    let waiting = query
        .query_map([], |r| Ok((r.get::<_, i64>(0)?, r.get::<_, String>(1)?)))
        .map_err(storage)?
        .collect::<Result<Vec<_>, _>>()
        .map_err(storage)?;
    drop(query);
    for (n, json) in waiting {
        let event = moved(&json)?;
        tx.prepare_cached("INSERT INTO pending (n, id, event) VALUES (?, ?, ?)")
            .and_then(|mut insert| insert.execute(params![n, event.id, wire::encode(&event)]))
            .map_err(storage)?;
    }
    let mut query = tx
        .prepare("SELECT workout_id, start_ms, packed FROM workout_heart_rate_json")
        .map_err(storage)?;
    let kept = query
        .query_map([], |r| {
            Ok((
                r.get::<_, String>(0)?,
                r.get::<_, i64>(1)?,
                r.get::<_, String>(2)?,
            ))
        })
        .map_err(storage)?
        .collect::<Result<Vec<_>, _>>()
        .map_err(storage)?;
    drop(query);
    for (workout_id, start_ms, packed) in kept {
        if let Ok(recorded) = schlift_core::legacy::heart_rate(&workout_id, start_ms, &packed) {
            tx.execute(
                "INSERT INTO workout_heart_rate (workout_id, start_ms, readings) VALUES (?, ?, ?)",
                params![workout_id, start_ms, readings(&recorded)],
            )
            .map_err(storage)?;
        }
    }
    tx.execute_batch(&format!(
        "DROP TABLE placed_json;
         DROP TABLE pending_json;
         DROP TABLE workout_heart_rate_json;
         PRAGMA user_version = {FORMAT};"
    ))
    .map_err(storage)?;
    tx.commit().map_err(storage)
}

/// An event stored as JSON, as it is now.
pub(super) fn moved(json: &str) -> StoreResult<Event> {
    let value = serde_json::from_str(json).map_err(storage)?;
    schlift_core::legacy::read(value)
        .map_err(|e| storage(format!("an event that no longer reads: {e}")))
}

/// The text `sql` selects, a row each.
pub(super) fn texts(conn: &Connection, sql: &str) -> StoreResult<Vec<String>> {
    let mut query = conn.prepare(sql).map_err(storage)?;
    let rows = query
        .query_map([], |r| r.get::<_, String>(0))
        .map_err(storage)?
        .collect::<Result<Vec<_>, _>>()
        .map_err(storage);
    rows
}

/// A file from before [JSON] (or a new one): who it's for, its events not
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
    let waiting: Vec<Event> = if has_pending {
        texts(conn, "SELECT event FROM pending ORDER BY n")?
            .iter()
            .filter_map(|json| moved(json).ok())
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
        let Ok(recorded) = schlift_core::legacy::heart_rate(workout_id, *start_ms, packed) else {
            continue;
        };
        tx.execute(
            "INSERT INTO workout_heart_rate (workout_id, start_ms, readings) VALUES (?, ?, ?)",
            params![workout_id, start_ms, readings(&recorded)],
        )
        .map_err(storage)?;
    }
    for event in waiting {
        let event = Event { seq: 0, ..event };
        tx.execute(
            "INSERT OR IGNORE INTO pending (id, event) VALUES (?, ?)",
            params![event.id, wire::encode(&event)],
        )
        .map_err(storage)?;
    }
    tx.execute_batch(&format!("PRAGMA user_version = {FORMAT};"))
        .map_err(storage)?;
    tx.commit().map_err(storage)
}
