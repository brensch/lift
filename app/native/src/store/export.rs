//! The account as a file to take away, with its readable tables, and one
//! brought back in.

use super::*;
use schlift_core::projection::{
    account_export_statements, Statement, Value, ACCOUNT_SCHEMA, READABLE_TABLES, WORKOUT_SCHEMA,
};

/// The oldest export that still comes in: 2.0's.
const MOVABLE: i64 = 5;

impl Store {
    /// Bring in an export of this account: every event in it this file
    /// doesn't hold (by id, placed here or waiting) waits after the rest,
    /// in the export's order, for the server to place; the server skips any
    /// it holds. Heart rate gathered for a workout under way comes along.
    /// So an import only ever adds: nothing here is removed, and the same
    /// file brought in again adds nothing. Returns how many events it
    /// added. A file that won't read whole adds nothing.
    ///
    /// The ids folded into the base aren't kept, so events placed long ago
    /// may wait again: the next stream opens from nothing (`opens_after`),
    /// and the server answers which of them it holds. Meanwhile a workout
    /// the account has isn't started a second time.
    ///
    /// Another account's export adds its training instead (`import_other`):
    /// the app asks the person first.
    pub fn import(&mut self, path: &Path, now_ms: i64) -> StoreResult<usize> {
        let (owner, _) = file_owner(path)?;
        if owner != self.user_id {
            return self.import_other(path, now_ms);
        }
        let (conn, format) = open_export(path)?;
        let moved = |sql| events_in(&conn, format, sql);
        let placed = moved("SELECT event FROM placed ORDER BY seq")?;
        let waiting = moved("SELECT event FROM pending ORDER BY n")?;
        let heart_rate: Vec<(String, i64, f64)> = {
            let mut query = conn
                .prepare("SELECT workout_id, sampled_at_ms, bpm FROM heart_rate")
                .map_err(storage)?;
            let rows = query
                .query_map([], |r| Ok((r.get(0)?, r.get(1)?, r.get(2)?)))
                .map_err(storage)?;
            rows.collect::<Result<_, _>>().map_err(storage)?
        };
        // The heart rate it keeps apart (an export from before kept it in
        // its base, which moves it out when it becomes this one's).
        let kept_heart_rate = heart_rate_in(&conn)?;
        // A phone holding nothing the server placed (its copy lost) takes
        // the export's places as they are: its base and placed, so they
        // aren't sent up again. A phone holding some keeps its own, and
        // the export's go up as pending, where the server knows them.
        // (Only from a file of this format: an older one's base was folded
        // from its events in their old shapes.)
        let empty = format == FORMAT && self.confirmed_seq == 0 && self.placed()?.is_empty();
        let base: Option<(i64, String, Vec<u8>)> = if empty {
            conn.query_row("SELECT seq, fold, state FROM base", [], |r| {
                Ok((r.get(0)?, r.get(1)?, r.get(2)?))
            })
            .optional()
            .map_err(storage)?
        } else {
            None
        };
        let last_id: Option<String> = if empty {
            conn.query_row("SELECT value FROM meta WHERE key = 'last_id'", [], |r| {
                r.get(0)
            })
            .optional()
            .map_err(storage)?
        } else {
            None
        };
        let (kept, placed): (Vec<Event>, Vec<Event>) = if empty && last_id.is_some() {
            (placed, Vec::new())
        } else {
            (Vec::new(), placed)
        };
        let mut held: HashSet<String> = self.placed()?.into_iter().map(|e| e.id).collect();
        held.extend(self.pending_ids()?);
        held.extend(kept.iter().map(|e| e.id.clone()));
        let added: Vec<Event> = placed
            .into_iter()
            .chain(waiting)
            .filter(|e| held.insert(e.id.clone()))
            // A workout's id is its start's.
            .filter(|e| {
                !matches!(e.fact, Fact::WorkoutStarted(_))
                    || self.confirmed.workout(&e.id).is_none()
            })
            .map(|e| Event { seq: 0, ..e })
            .collect();
        let tx = self.conn.transaction().map_err(storage)?;
        if let Some(last_id) = &last_id {
            if let Some((seq, fold, state)) = &base {
                tx.execute(
                    "INSERT OR REPLACE INTO base (id, seq, fold, state) VALUES (1, ?, ?, ?)",
                    params![seq, fold, state],
                )
                .map_err(storage)?;
            }
            for event in &kept {
                tx.execute(
                    "INSERT OR IGNORE INTO placed (seq, id, event) VALUES (?, ?, ?)",
                    params![event.seq, event.id, wire::encode(event)],
                )
                .map_err(storage)?;
            }
            tx.execute(
                "INSERT OR REPLACE INTO meta (key, value) VALUES ('last_id', ?)",
                params![last_id],
            )
            .map_err(storage)?;
            keep_heart_rate(&tx, &kept)?;
        }
        for recorded in kept_heart_rate.iter().filter(|r| !r.is_empty()) {
            keep_recorded(&tx, recorded, false)?;
        }
        add_pending(&tx, &added)?;
        if !added.is_empty() {
            tx.execute(
                "INSERT OR REPLACE INTO meta (key, value) VALUES ('imported', '1')",
                [],
            )
            .map_err(storage)?;
        }
        for (workout_id, sampled_at, bpm) in &heart_rate {
            tx.execute(
                "INSERT OR IGNORE INTO heart_rate (workout_id, sampled_at_ms, bpm) VALUES (?, ?, ?)",
                params![workout_id, sampled_at, bpm],
            )
            .map_err(storage)?;
        }
        tx.commit().map_err(storage)?;
        if last_id.is_some() {
            self.load_confirmed()?;
        }
        if !added.is_empty() || last_id.is_some() {
            self.refold()?;
        }
        Ok(added.len() + kept.len())
    }

    /// Add the training in another account's export to this account
    /// (`Call::import_account`). Its events aren't taken: they would set this
    /// account's programme and settings to the other's. What it holds is
    /// recorded here as this account's. Returns how many events that took.
    fn import_other(&mut self, path: &Path, now_ms: i64) -> StoreResult<usize> {
        let other = exported_account(path)?;
        let event_id = uuid::Uuid::new_v4().to_string();
        let mut call = Call::new(&mut self.account, now_ms, event_id);
        call.set_options = self.set_options;
        call.revert_changes = self.revert_changes;
        let done = call.import_account(&other);
        let events = std::mem::take(&mut call.events);
        // All of it is written, or none: what went into memory comes out.
        let written = match done {
            Ok(()) => self.add_pending(&events),
            Err(error) => Err(core_error(error)),
        };
        if let Err(error) = written {
            self.refold()?;
            return Err(error);
        }
        Ok(events.len())
    }

    /// A copy of the whole file at `dest`, with the readable tables
    /// written in: the export.
    pub fn export(&self, dest: &Path) -> StoreResult<()> {
        let _ = std::fs::remove_file(dest);
        self.conn
            .execute("VACUUM INTO ?", [dest.to_string_lossy()])
            .map_err(storage)?;
        let mut conn = Connection::open(dest).map_err(storage)?;
        let tx = conn.transaction().map_err(storage)?;
        for table in READABLE_TABLES {
            tx.execute_batch(&format!("DROP TABLE IF EXISTS {table};"))
                .map_err(storage)?;
        }
        tx.execute_batch(&format!("{WORKOUT_SCHEMA}{ACCOUNT_SCHEMA}"))
            .map_err(storage)?;
        // The readable tables show the heart rate kept apart.
        let mut account = self.account.clone();
        self.put_heart_rate(&mut account, None)?;
        for statement in account_export_statements(&self.user_id, &account) {
            run(&tx, statement)?;
        }
        tx.commit().map_err(storage)
    }
}

/// An export, opened to be read, and its format. A damaged file is turned
/// away whole, wherever the damage is, and so is one from before 2.0.
fn open_export(path: &Path) -> StoreResult<(Connection, i64)> {
    let conn = Connection::open_with_flags(path, rusqlite::OpenFlags::SQLITE_OPEN_READ_ONLY)
        .map_err(storage)?;
    let check: String = conn
        .query_row("PRAGMA quick_check", [], |r| r.get(0))
        .map_err(storage)?;
    if check != "ok" {
        return Err(format!("file_damaged: that file is damaged ({check})"));
    }
    let format: i64 = conn
        .query_row("PRAGMA user_version", [], |r| r.get(0))
        .map_err(storage)?;
    if !(MOVABLE..=FORMAT).contains(&format) {
        return Err("file_old: that file is from an older app".to_string());
    }
    Ok((conn, format))
}

/// The events `sql` reads from an export of `format`, an older one's moved
/// from JSON to today's shapes (`schlift_core::legacy`).
fn events_in(conn: &Connection, format: i64, sql: &str) -> StoreResult<Vec<Event>> {
    if format == FORMAT {
        return read(conn, sql);
    }
    texts(conn, sql)?.iter().map(|json| moved(json)).collect()
}

/// The heart rate an export keeps apart, by workout (none where it holds
/// "none", or what it holds doesn't read): as `readings` since format 8,
/// `packed` text before. An export from before either kept it in its base,
/// which moves it out when it becomes this one's.
fn heart_rate_in(conn: &Connection) -> StoreResult<Vec<HeartRateRecorded>> {
    let has = conn
        .query_row(
            "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'workout_heart_rate'",
            [],
            |_| Ok(()),
        )
        .optional()
        .map_err(storage)?
        .is_some();
    if !has {
        return Ok(Vec::new());
    }
    let mut query = conn
        .prepare("SELECT workout_id, start_ms, readings FROM workout_heart_rate")
        .or_else(|_| conn.prepare("SELECT workout_id, start_ms, packed FROM workout_heart_rate"))
        .map_err(storage)?;
    let rows = query
        .query_map([], |r| {
            Ok((
                r.get::<_, String>(0)?,
                r.get::<_, i64>(1)?,
                r.get::<_, rusqlite::types::Value>(2)?,
            ))
        })
        .map_err(storage)?
        .collect::<Result<Vec<_>, _>>()
        .map_err(storage)?;
    Ok(rows
        .into_iter()
        .filter_map(|(workout_id, start_ms, kept)| match kept {
            rusqlite::types::Value::Blob(readings) => recorded(&workout_id, start_ms, &readings),
            rusqlite::types::Value::Text(packed) => {
                schlift_core::legacy::heart_rate(&workout_id, start_ms, &packed).ok()
            }
            _ => None,
        })
        .collect())
}

/// The account in an export, with its heart rate, from the file alone: its
/// base as best it reads (an older app folded it by other rules, and there
/// is no server to send it again), then its events. `Store::open` won't do:
/// it empties an older file, for the server to fill. A base that doesn't
/// read is an error, never an empty account.
fn exported_account(path: &Path) -> StoreResult<Account> {
    let (conn, format) = open_export(path)?;
    let base: Option<Vec<u8>> = conn
        .query_row("SELECT state FROM base", [], |r| r.get(0))
        .optional()
        .map_err(storage)?;
    let mut account = match base {
        Some(state) => {
            let state = if format < FORMAT {
                schlift_core::legacy::base(&state)
                    .map_err(|e| format!("file_old: its account doesn't read ({e})"))?
            } else {
                state
            };
            schlift_core::snapshot::restore_by_any_rules(&state)
                .map_err(|e| format!("file_old: its account doesn't read ({e})"))?
                .0
        }
        None => Account::default(),
    };
    for sql in [
        "SELECT event FROM placed ORDER BY seq",
        "SELECT event FROM pending ORDER BY n",
    ] {
        for event in events_in(&conn, format, sql)? {
            account.replay(&event);
        }
    }
    let kept: HashMap<String, HeartRateRecorded> = heart_rate_in(&conn)?
        .into_iter()
        .map(|r| (r.workout_id.clone(), r))
        .collect();
    for record in &mut account.workouts {
        if let Some(samples) = kept.get(&record.workout.id).and_then(|r| r.samples()) {
            if !samples.is_empty() {
                Arc::make_mut(record).heart_rate = samples;
            }
        }
    }
    Ok(account)
}

/// Whose account an exported file holds — the user's id and name —
/// without opening it as the store.
pub fn file_owner(path: &Path) -> StoreResult<(String, String)> {
    let conn = Connection::open_with_flags(path, rusqlite::OpenFlags::SQLITE_OPEN_READ_ONLY)
        .map_err(storage)?;
    let meta = |key: &str| {
        conn.query_row("SELECT value FROM meta WHERE key = ?", [key], |r| {
            r.get::<_, String>(0)
        })
        .optional()
    };
    let not_ours = || "file_not_ours: not a Schlift account file".to_string();
    let user_id = meta("user_id")
        .map_err(|_| not_ours())?
        .ok_or_else(not_ours)?;
    // The id names the account's file, so it must be an id the server made.
    uuid::Uuid::parse_str(&user_id).map_err(|_| not_ours())?;
    let name = meta("name").map_err(|_| not_ours())?.unwrap_or_default();
    Ok((user_id, name))
}

fn run(tx: &rusqlite::Transaction, statement: Statement) -> StoreResult<()> {
    let params: Vec<rusqlite::types::Value> = statement
        .params
        .into_iter()
        .map(|v| match v {
            Value::Int(v) => rusqlite::types::Value::Integer(v),
            Value::Real(v) => rusqlite::types::Value::Real(v),
            Value::Text(v) => rusqlite::types::Value::Text(v),
            Value::Blob(v) => rusqlite::types::Value::Blob(v),
        })
        .collect();
    tx.prepare_cached(statement.sql)
        .and_then(|mut query| query.execute(rusqlite::params_from_iter(params)))
        .map_err(storage)?;
    Ok(())
}
