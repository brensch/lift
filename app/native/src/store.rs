//! The account file: one SQLite file per account. It holds the account as
//! the server last placed it, written down (`base`, a snapshot as of a seq),
//! the events the server placed since (`placed`, folded into the base now_ms
//! and then and let go), and the ones recorded here that the server hasn't
//! placed yet (`pending`). The account itself lives in memory: the base with
//! the placed events folded on, then the pending applied on top. The server
//! keeps every event; this file keeps the account. The readable tables
//! (`schlift_core::projection`) are written only into an export.
//!
//! Heart rate is kept apart from the account, as the server keeps it
//! (`workout_heart_rate`): the account is folded without it, so a base from
//! the server (which never holds it) loses nothing, and the account in
//! memory stays small. Who trained in a session is the server's; the file
//! keeps what it last said (`session_roster`), so a past workout opens with
//! it.

use std::collections::{HashMap, HashSet};
use std::path::Path;
use std::sync::Arc;

use prost::Message;
use rusqlite::{params, Connection, OptionalExtension};
use schlift_core::account::Account;
use schlift_core::api::{self, Call};
use schlift_core::events::{Event, Fact, HeartRateRecorded};
use schlift_core::pb::{
    AppendWorkoutHeartRateRequest, AppendWorkoutHeartRateResponse, GetSessionRostersRequest,
    GetSessionRostersResponse, GetWorkoutFileRequest, GetWorkoutHeartRateRequest,
    GetWorkoutHeartRateResponse, KeepHeartRatesRequest, KeepHeartRatesResponse,
    KeepSessionRostersRequest, KeepSessionRostersResponse, ListHeartRatesResponse, SessionRoster,
    WorkoutHeartRatePoint,
};
use schlift_core::projection::{
    account_export_statements, Statement, Value, ACCOUNT_SCHEMA, READABLE_TABLES, WORKOUT_SCHEMA,
};

const SCHEMA: &str = r#"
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

/// What `PRAGMA user_version` says a file is: 2.0's (5). A file from before
/// keeps only who it's for and its events not yet sent, moved to 2.0
/// (`schlift_core::rewrite`); the server sends the rest again.
const FORMAT: i64 = 5;

/// Placed events held before they're folded into the base and let go.
const FOLD_PLACED_AT: i64 = 256;

/// The most events in one push.
pub const PUSH_EVENTS: i64 = 500;

/// A store error, as the app shows it: `code: message`, where code is
/// invalid_argument, not_found, failed_precondition or storage; or, for a
/// file being opened, file_damaged, file_old, file_not_ours or
/// file_other_account.
pub type StoreResult<T> = Result<T, String>;

fn storage(error: impl std::fmt::Display) -> String {
    format!("storage: {error}")
}

/// A file from before 2.0 (or a new one): who it's for, its events not yet
/// sent, moved to 2.0, and the heart rate it keeps (the server sends the
/// account again, never with that); everything else (the base, what was
/// placed, heart rate heard) goes.
fn before_2_0(conn: &mut Connection) -> StoreResult<()> {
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

pub struct Store {
    conn: Connection,
    user_id: String,
    /// The account as the server placed it: the base, the placed folded on.
    confirmed: Account,
    /// The last seq the server placed that `confirmed` holds, and the id
    /// of the event there (`meta` 'last_id').
    confirmed_seq: i64,
    confirmed_id: String,
    /// The base was folded by other rules (an app update since): it is
    /// shown until the server sends the account again, and the stream
    /// opens from nothing so it does.
    stale: bool,
    /// What the app shows: `confirmed`, with the pending applied on top.
    account: Account,
    /// Session partners' workouts, as the events the server forwarded:
    /// folded for what they're up to, held only while the app runs.
    partners: HashMap<String, Vec<Event>>,
}

impl Store {
    /// Open (or create) the file for `user_id`, known as `name` (kept in
    /// the file so it opens with no server). A file belonging to someone
    /// else is refused.
    pub fn open(path: &Path, user_id: &str, name: &str) -> StoreResult<Self> {
        let conn = Connection::open(path).map_err(storage)?;
        // A damaged file is turned away whole, wherever the damage is.
        let check: String = conn
            .query_row("PRAGMA quick_check", [], |r| r.get(0))
            .map_err(storage)?;
        if check != "ok" {
            return Err(format!("file_damaged: that file is damaged ({check})"));
        }
        let format: i64 = conn
            .query_row("PRAGMA user_version", [], |r| r.get(0))
            .map_err(storage)?;
        let mut conn = conn;
        if format != FORMAT {
            before_2_0(&mut conn)?;
        }
        // Tables added since a file was made (each `IF NOT EXISTS`).
        conn.execute_batch(SCHEMA).map_err(storage)?;
        let owner: Option<String> = conn
            .query_row("SELECT value FROM meta WHERE key = 'user_id'", [], |r| {
                r.get(0)
            })
            .optional()
            .map_err(storage)?;
        match owner {
            Some(owner) if owner != user_id => {
                return Err(format!(
                    "failed_precondition: this file belongs to another account ({owner})"
                ))
            }
            Some(_) => {}
            None => {
                conn.execute(
                    "INSERT INTO meta (key, value) VALUES ('user_id', ?)",
                    [user_id],
                )
                .map_err(storage)?;
            }
        }
        if !name.is_empty() {
            conn.execute(
                "INSERT INTO meta (key, value) VALUES ('name', ?)
                 ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                [name],
            )
            .map_err(storage)?;
        }
        let mut store = Self {
            conn,
            user_id: user_id.to_string(),
            confirmed: Account::default(),
            confirmed_seq: 0,
            confirmed_id: String::new(),
            stale: false,
            account: Account::default(),
            partners: HashMap::new(),
        };
        store.load_confirmed()?;
        store.fold_placed_if_due()?;
        store.refold()?;
        Ok(store)
    }

    /// The account as placed, from the file: the base, then the placed
    /// events folded on.
    fn load_confirmed(&mut self) -> StoreResult<()> {
        let base: Option<(i64, String, Vec<u8>)> = self
            .conn
            .query_row("SELECT seq, fold, state FROM base WHERE id = 1", [], |r| {
                Ok((r.get(0)?, r.get(1)?, r.get(2)?))
            })
            .optional()
            .map_err(storage)?;
        let (mut account, mut seq, stale) = match base {
            None => (Account::default(), 0, false),
            Some((seq, _, state)) => match schlift_core::snapshot::restore(&state) {
                Ok((account, _)) => (account, seq, false),
                // Folded by other rules (an app update): shown as best it
                // reads, until the server sends the account again.
                Err(_) => {
                    let shown = schlift_core::snapshot::restore_by_any_rules(&state)
                        .map(|(account, _)| account)
                        .unwrap_or_default();
                    (shown, seq, true)
                }
            },
        };
        // Heart rate is kept apart, never folded in. A base this file wrote
        // before held it in the account: it moves out to be kept, and the
        // base is written again without it. A file's first open since also
        // keeps what its placed and waiting events recorded.
        account.without_heart_rate = true;
        let moved = take_heart_rate(&mut account);
        let first = self
            .conn
            .query_row(
                "SELECT 1 FROM meta WHERE key = 'heart_rate_kept'",
                [],
                |_| Ok(()),
            )
            .optional()
            .map_err(storage)?
            .is_none();
        let placed = self.placed()?;
        if first || !moved.is_empty() {
            let waiting = if first { self.pending()? } else { Vec::new() };
            let tx = self.conn.transaction().map_err(storage)?;
            for (workout_id, samples) in &moved {
                keep_recorded(&tx, &HeartRateRecorded::new(workout_id, samples), false)?;
            }
            if first {
                keep_heart_rate(&tx, &placed)?;
                keep_heart_rate(&tx, &waiting)?;
                tx.execute(
                    "INSERT OR REPLACE INTO meta (key, value) VALUES ('heart_rate_kept', '1')",
                    [],
                )
                .map_err(storage)?;
            }
            if !moved.is_empty() && !stale {
                write_base(&tx, seq, &schlift_core::snapshot::snapshot(&account, seq))?;
            }
            tx.commit().map_err(storage)?;
        }
        for event in placed {
            account.replay(&event);
            seq = event.seq;
        }
        self.confirmed = account;
        self.confirmed_seq = seq;
        self.confirmed_id = self
            .conn
            .query_row("SELECT value FROM meta WHERE key = 'last_id'", [], |r| {
                r.get(0)
            })
            .optional()
            .map_err(storage)?
            .unwrap_or_default();
        self.stale = stale;
        Ok(())
    }

    /// Once enough placed events are held, they're folded into the base,
    /// written down, and let go.
    fn fold_placed_if_due(&mut self) -> StoreResult<()> {
        let held: i64 = self
            .conn
            .query_row("SELECT COUNT(*) FROM placed", [], |r| r.get(0))
            .map_err(storage)?;
        if held < FOLD_PLACED_AT || self.stale {
            return Ok(());
        }
        let state = schlift_core::snapshot::snapshot(&self.confirmed, self.confirmed_seq);
        let tx = self.conn.transaction().map_err(storage)?;
        write_base(&tx, self.confirmed_seq, &state)?;
        tx.execute("DELETE FROM placed", []).map_err(storage)?;
        tx.commit().map_err(storage)
    }

    /// What the app shows again: the placed account, then what's pending.
    fn refold(&mut self) -> StoreResult<()> {
        let mut account = self.confirmed.clone();
        for event in self.pending()? {
            account.replay(&event);
        }
        self.account = account;
        Ok(())
    }

    /// The account as the server placed it (pending aside).
    pub fn confirmed_account(&self) -> &Account {
        &self.confirmed
    }

    /// Answer one RPC; a write's events are stored before the answer is
    /// given, so nothing the app was told happened can be lost.
    pub fn call(&mut self, method: &str, request: &[u8], now_ms: i64) -> StoreResult<Vec<u8>> {
        match method {
            // Gathered here until the workout ends, not recorded as it comes.
            "AppendWorkoutHeartRate" => {
                let req = AppendWorkoutHeartRateRequest::decode(request).map_err(|e| {
                    format!("invalid_argument: bad AppendWorkoutHeartRate request: {e}")
                })?;
                self.gather_heart_rate(&req.workout_id, &req.samples)?;
                return Ok(AppendWorkoutHeartRateResponse {}.encode_to_vec());
            }
            // Kept apart from the account: what was recorded, then what is
            // gathered still. The core's answer says the workout is there.
            "GetWorkoutHeartRate" => {
                self.answer(method, request, now_ms)?;
                let req = GetWorkoutHeartRateRequest::decode(request).map_err(storage)?;
                let mut samples = self.kept_heart_rate(&req.workout_id)?;
                samples.extend(self.gathered(&req.workout_id)?);
                samples.sort_by_key(|s| s.sampled_at_ms);
                samples.dedup_by_key(|s| s.sampled_at_ms);
                return Ok(GetWorkoutHeartRateResponse { samples }.encode_to_vec());
            }
            // The file carries the workout's heart rate: the account with it
            // put back, for this answer alone.
            "GetWorkoutFile" => {
                let req = GetWorkoutFileRequest::decode(request)
                    .map_err(|e| format!("invalid_argument: bad GetWorkoutFile request: {e}"))?;
                let mut account = self.account.clone();
                self.put_heart_rate(&mut account, Some(&req.workout_id))?;
                let mut call = Call::new(&mut account, now_ms, String::new());
                return api::call(&mut call, method, request).map_err(core_error);
            }
            // This file's own, not the core's: heart rate and rosters the
            // server holds, kept here.
            "ListHeartRates" => {
                return Ok(ListHeartRatesResponse {
                    workout_ids: self.without_heart_rate()?,
                }
                .encode_to_vec());
            }
            "KeepHeartRates" => {
                let req = KeepHeartRatesRequest::decode(request)
                    .map_err(|e| format!("invalid_argument: bad KeepHeartRates request: {e}"))?;
                self.keep_server_heart_rate(&req, now_ms)?;
                return Ok(KeepHeartRatesResponse {}.encode_to_vec());
            }
            "KeepSessionRosters" => {
                let req = KeepSessionRostersRequest::decode(request).map_err(|e| {
                    format!("invalid_argument: bad KeepSessionRosters request: {e}")
                })?;
                self.keep_rosters(&req)?;
                return Ok(KeepSessionRostersResponse {}.encode_to_vec());
            }
            "KeptSessionRosters" => {
                let req = GetSessionRostersRequest::decode(request).map_err(|e| {
                    format!("invalid_argument: bad KeptSessionRosters request: {e}")
                })?;
                return Ok(self.kept_rosters(&req.session_ids)?.encode_to_vec());
            }
            _ => {}
        }
        let response = self.answer(method, request, now_ms)?;
        self.record_ended_heart_rate(now_ms)?;
        Ok(response)
    }

    /// The core's answer, its events stored first.
    fn answer(&mut self, method: &str, request: &[u8], now_ms: i64) -> StoreResult<Vec<u8>> {
        let event_id = uuid::Uuid::new_v4().to_string();
        let mut call = Call::new(&mut self.account, now_ms, event_id);
        let answered = api::call(&mut call, method, request);
        let events = std::mem::take(&mut call.events);
        let response = match answered {
            Ok(response) => response,
            Err(e) => {
                // A call can fail after recording some of its events: they
                // are in memory but not written, so go back to the file.
                if !events.is_empty() {
                    self.refold()?;
                }
                return Err(core_error(e));
            }
        };
        if !events.is_empty() {
            if let Err(error) = self.add_pending(&events) {
                // Memory ran ahead of the file: go back to what was written.
                self.refold()?;
                return Err(error);
            }
        }
        Ok(response)
    }

    fn add_pending(&mut self, events: &[Event]) -> StoreResult<()> {
        let tx = self.conn.transaction().map_err(storage)?;
        add_pending(&tx, events)?;
        tx.commit().map_err(storage)
    }

    fn gather_heart_rate(
        &mut self,
        workout_id: &str,
        samples: &[WorkoutHeartRatePoint],
    ) -> StoreResult<()> {
        let tx = self.conn.transaction().map_err(storage)?;
        for sample in samples {
            tx.prepare_cached(
                "INSERT OR IGNORE INTO heart_rate (workout_id, sampled_at_ms, bpm) VALUES (?, ?, ?)",
            )
            .and_then(|mut insert| {
                insert.execute(params![workout_id, sample.sampled_at_ms, sample.bpm])
            })
            .map_err(storage)?;
        }
        tx.commit().map_err(storage)
    }

    /// The heart rate gathered for a workout and not yet recorded.
    fn gathered(&self, workout_id: &str) -> StoreResult<Vec<WorkoutHeartRatePoint>> {
        let mut query = self
            .conn
            .prepare_cached(
                "SELECT sampled_at_ms, bpm FROM heart_rate WHERE workout_id = ? ORDER BY sampled_at_ms",
            )
            .map_err(storage)?;
        let rows = query
            .query_map([workout_id], |r| {
                Ok(WorkoutHeartRatePoint {
                    sampled_at_ms: r.get(0)?,
                    bpm: r.get::<_, f64>(1)? as f32,
                })
            })
            .map_err(storage)?;
        rows.collect::<Result<_, _>>().map_err(storage)
    }

    /// A workout's heart rate as kept (none, if none is), within its end:
    /// an end moved earlier leaves the readings after it out, as the
    /// account did when it held them.
    fn kept_heart_rate(&self, workout_id: &str) -> StoreResult<Vec<WorkoutHeartRatePoint>> {
        let row: Option<(i64, String)> = self
            .conn
            .prepare_cached("SELECT start_ms, packed FROM workout_heart_rate WHERE workout_id = ?")
            .and_then(|mut query| {
                query
                    .query_row([workout_id], |r| Ok((r.get(0)?, r.get(1)?)))
                    .optional()
            })
            .map_err(storage)?;
        let Some((start_ms, packed)) = row else {
            return Ok(Vec::new());
        };
        let recorded = HeartRateRecorded {
            workout_id: workout_id.to_string(),
            start_ms,
            packed,
        };
        let end = self
            .account
            .workout(workout_id)
            .map_or(0, |r| r.workout.ended_at_ms);
        Ok(recorded
            .samples()
            .unwrap_or_default()
            .into_iter()
            .filter(|s| end == 0 || s.sampled_at_ms <= end)
            .collect())
    }

    /// `account` with the heart rate kept put back into its workouts (only
    /// `workout_id`'s, if given): for an answer that carries it.
    fn put_heart_rate(&self, account: &mut Account, workout_id: Option<&str>) -> StoreResult<()> {
        for record in account.workouts.iter_mut() {
            if workout_id.is_some_and(|id| id != record.workout.id) {
                continue;
            }
            let samples = self.kept_heart_rate(&record.workout.id)?;
            if !samples.is_empty() {
                Arc::make_mut(record).heart_rate = samples;
            }
        }
        Ok(())
    }

    /// The finished workouts with no heart rate kept (not even "none"),
    /// newest first: what to ask the server for.
    fn without_heart_rate(&self) -> StoreResult<Vec<String>> {
        let kept: HashSet<String> = {
            let mut query = self
                .conn
                .prepare_cached("SELECT workout_id FROM workout_heart_rate")
                .map_err(storage)?;
            let rows = query.query_map([], |r| r.get(0)).map_err(storage)?;
            rows.collect::<Result<_, _>>().map_err(storage)?
        };
        Ok(self
            .account
            .workouts
            .iter()
            .rev()
            .filter(|r| r.workout.ended_at_ms != 0 && !kept.contains(&r.workout.id))
            .map(|r| r.workout.id.clone())
            .collect())
    }

    /// Heart rate the server sent, kept where none is; and "none" for the
    /// workouts it holds none for, once ended an hour (a workout's events
    /// are on the server's disk well before; one more recent is asked
    /// again).
    fn keep_server_heart_rate(
        &mut self,
        req: &KeepHeartRatesRequest,
        now_ms: i64,
    ) -> StoreResult<()> {
        const SETTLED_MS: i64 = 3_600_000;
        let settled: Vec<&String> = req
            .none
            .iter()
            .filter(|id| {
                self.account.workout(id).is_some_and(|r| {
                    r.workout.ended_at_ms != 0 && now_ms - r.workout.ended_at_ms > SETTLED_MS
                })
            })
            .collect();
        let tx = self.conn.transaction().map_err(storage)?;
        for sent in &req.heart_rates {
            let recorded = HeartRateRecorded {
                workout_id: sent.workout_id.clone(),
                start_ms: sent.start_ms,
                packed: sent.packed.clone(),
            };
            keep_recorded(&tx, &recorded, false)?;
        }
        for workout_id in settled {
            tx.execute(
                "INSERT OR IGNORE INTO workout_heart_rate (workout_id, start_ms, packed)
                 VALUES (?, 0, '')",
                [workout_id],
            )
            .map_err(storage)?;
        }
        tx.commit().map_err(storage)
    }

    /// The rosters the server sent, kept: each asked session's, or none
    /// for one it didn't name (the caller wasn't in it).
    fn keep_rosters(&mut self, req: &KeepSessionRostersRequest) -> StoreResult<()> {
        let tx = self.conn.transaction().map_err(storage)?;
        for session_id in &req.session_ids {
            let roster = req
                .rosters
                .iter()
                .find(|r| &r.session_id == session_id)
                .cloned()
                .unwrap_or_else(|| SessionRoster {
                    session_id: session_id.clone(),
                    partners: Vec::new(),
                });
            tx.execute(
                "INSERT OR REPLACE INTO session_roster (session_id, roster) VALUES (?, ?)",
                params![session_id, roster.encode_to_vec()],
            )
            .map_err(storage)?;
        }
        tx.commit().map_err(storage)
    }

    /// The kept rosters of `session_ids`, in that order; one not kept is
    /// left out.
    fn kept_rosters(&self, session_ids: &[String]) -> StoreResult<GetSessionRostersResponse> {
        let mut query = self
            .conn
            .prepare_cached("SELECT roster FROM session_roster WHERE session_id = ?")
            .map_err(storage)?;
        let mut rosters = Vec::new();
        for session_id in session_ids {
            let bytes: Option<Vec<u8>> = query
                .query_row([session_id], |r| r.get(0))
                .optional()
                .map_err(storage)?;
            if let Some(bytes) = bytes {
                rosters.push(SessionRoster::decode(bytes.as_slice()).map_err(storage)?);
            }
        }
        Ok(GetSessionRostersResponse { rosters })
    }

    /// Each workout that has ended with heart rate gathered gets it
    /// recorded, whole (with any recorded before), as one event; what was
    /// gathered goes in the same transaction.
    fn record_ended_heart_rate(&mut self, now_ms: i64) -> StoreResult<()> {
        let workouts: Vec<String> = {
            let mut query = self
                .conn
                .prepare_cached("SELECT DISTINCT workout_id FROM heart_rate")
                .map_err(storage)?;
            let rows = query.query_map([], |r| r.get(0)).map_err(storage)?;
            rows.collect::<Result<_, _>>().map_err(storage)?
        };
        for workout_id in workouts {
            let Some(record) = self.account.workout(&workout_id) else {
                // Thrown away: its heart rate goes with it.
                self.conn
                    .execute("DELETE FROM heart_rate WHERE workout_id = ?", [&workout_id])
                    .map_err(storage)?;
                continue;
            };
            if record.workout.ended_at_ms == 0 {
                continue;
            }
            // With what was recorded before: the event replaces it whole.
            let mut samples = self.kept_heart_rate(&workout_id)?;
            samples.extend(self.gathered(&workout_id)?);
            let event_id = uuid::Uuid::new_v4().to_string();
            let mut call = Call::new(&mut self.account, now_ms, event_id);
            // The workout is there, so this can't be refused.
            call.record_heart_rate(&workout_id, &samples)
                .map_err(|e| format!("failed_precondition: {e}"))?;
            let events = std::mem::take(&mut call.events);
            let stored = (|| {
                let tx = self.conn.transaction().map_err(storage)?;
                add_pending(&tx, &events)?;
                tx.execute("DELETE FROM heart_rate WHERE workout_id = ?", [&workout_id])
                    .map_err(storage)?;
                tx.commit().map_err(storage)
            })();
            if let Err(error) = stored {
                self.refold()?;
                return Err(error);
            }
        }
        Ok(())
    }

    /// A session partner's workout events from the server: their workout so
    /// far (`whole`, replacing what was held) or more of it. One already
    /// held is skipped.
    pub fn receive_partner(&mut self, partner: &str, events: Vec<Event>, whole: bool) {
        let held = self.partners.entry(partner.to_string()).or_default();
        if whole {
            held.clear();
        }
        for event in events {
            if !held.iter().any(|e| e.id == event.id) {
                held.push(event);
            }
        }
    }

    /// Where a partner is up to, folded from their events (see
    /// `schlift_core::session::partner_status`), as proto bytes; None once
    /// they're off show.
    pub fn partner_status(
        &self,
        partner: &str,
        joined_at_ms: i64,
        ended_at_ms: i64,
        now_ms: i64,
    ) -> Option<Vec<u8>> {
        let held = self.partners.get(partner).map_or(&[][..], Vec::as_slice);
        schlift_core::session::partner_status(held, joined_at_ms, ended_at_ms, now_ms)
            .map(|status| status.encode_to_vec())
    }

    /// Drop the partners no longer in the session.
    pub fn keep_partners(&mut self, partners: &[String]) {
        self.partners
            .retain(|partner, _| partners.contains(partner));
    }

    /// The last seq this file holds placed: where the server picks up.
    pub fn confirmed(&self) -> StoreResult<i64> {
        Ok(self.confirmed_seq)
    }

    /// What a Sync stream opens with: the last seq placed, or nothing while
    /// the base is by other rules, so the server sends the account whole.
    /// Nothing too after an import, until the server has said which of the
    /// events it brought are placed already.
    pub fn opens_after(&self) -> StoreResult<i64> {
        let imported = self
            .conn
            .query_row("SELECT 1 FROM meta WHERE key = 'imported'", [], |_| Ok(()))
            .optional()
            .map_err(storage)?
            .is_some();
        Ok(if self.stale || imported {
            0
        } else {
            self.confirmed_seq
        })
    }

    /// The id of the last event the server placed that this file holds:
    /// what a stream opens with, so a server holding another there sends
    /// the account whole.
    pub fn confirmed_id(&self) -> &str {
        &self.confirmed_id
    }

    /// The placed events held since the base, in order.
    pub fn placed(&self) -> StoreResult<Vec<Event>> {
        self.read("SELECT event FROM placed ORDER BY seq")
    }

    /// The ids of what waits for the server, oldest first: sent when a
    /// stream opens, so the server says which it holds by the account it
    /// sends whole.
    pub fn pending_ids(&self) -> StoreResult<Vec<String>> {
        let mut query = self
            .conn
            .prepare_cached("SELECT id FROM pending ORDER BY n")
            .map_err(storage)?;
        let ids = query
            .query_map([], |r| r.get(0))
            .map_err(storage)?
            .collect::<Result<Vec<String>, _>>()
            .map_err(storage)?;
        Ok(ids)
    }

    /// When the oldest event waiting for the server was recorded (Unix
    /// seconds), if one waits: the app says it's unsynced only once that is
    /// a while ago: the server acks a workout when it ends, anything else a
    /// minute or two after it is pushed.
    pub fn oldest_pending_at_ms(&self) -> StoreResult<Option<i64>> {
        // The server holds a workout under way until it ends, and places it
        // then: its events waiting is normal, not unsynced.
        let active = self.account.active_workout().map(|w| w.workout.id.as_str());
        Ok(self
            .pending()?
            .iter()
            .filter(|e| active.is_none() || e.workout_id() != active)
            .map(|e| e.at_ms)
            .min())
    }

    /// What this device recorded that the server hasn't placed, oldest first.
    pub fn pending(&self) -> StoreResult<Vec<Event>> {
        self.read("SELECT event FROM pending ORDER BY n")
    }

    /// Up to `PUSH_EVENTS` pending events after the one numbered `after` (a
    /// stream's last sent), and the number of the last: the next push. A
    /// long time offline goes up in pieces, each well inside what the
    /// server takes in one message.
    pub fn pending_after(&self, after: i64) -> StoreResult<(Vec<Event>, i64)> {
        let mut query = self
            .conn
            .prepare_cached("SELECT n, event FROM pending WHERE n > ? ORDER BY n LIMIT ?")
            .map_err(storage)?;
        let rows = query
            .query_map([after, PUSH_EVENTS], |r| {
                Ok((r.get::<_, i64>(0)?, r.get::<_, String>(1)?))
            })
            .map_err(storage)?
            .collect::<Result<Vec<_>, _>>()
            .map_err(storage)?;
        let last = rows.last().map_or(after, |(n, _)| *n);
        let events = rows
            .iter()
            .map(|(_, json)| serde_json::from_str(json).map_err(storage))
            .collect::<StoreResult<Vec<Event>>>()?;
        Ok((events, last))
    }

    /// How many events wait for the server.
    pub fn pending_count(&self) -> StoreResult<i64> {
        self.conn
            .query_row("SELECT COUNT(*) FROM pending", [], |r| r.get(0))
            .map_err(storage)
    }

    fn read(&self, sql: &str) -> StoreResult<Vec<Event>> {
        read(&self.conn, sql)
    }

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
    pub fn import(&mut self, path: &Path) -> StoreResult<usize> {
        let (owner, _) = file_owner(path)?;
        if owner != self.user_id {
            return Err("file_other_account: that file is a different account".to_string());
        }
        let conn = Connection::open_with_flags(path, rusqlite::OpenFlags::SQLITE_OPEN_READ_ONLY)
            .map_err(storage)?;
        // A damaged file is turned away whole, wherever the damage is.
        let check: String = conn
            .query_row("PRAGMA quick_check", [], |r| r.get(0))
            .map_err(storage)?;
        if check != "ok" {
            return Err(format!("file_damaged: that file is damaged ({check})"));
        }
        let format: i64 = conn
            .query_row("PRAGMA user_version", [], |r| r.get(0))
            .map_err(storage)?;
        if format != FORMAT {
            return Err("file_old: that file is from an older app".to_string());
        }
        let placed = read(&conn, "SELECT event FROM placed ORDER BY seq")?;
        let waiting = read(&conn, "SELECT event FROM pending ORDER BY n")?;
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
        let kept_heart_rate: Vec<HeartRateRecorded> = conn
            .prepare("SELECT workout_id, start_ms, packed FROM workout_heart_rate")
            .and_then(|mut query| {
                query
                    .query_map([], |r| {
                        Ok(HeartRateRecorded {
                            workout_id: r.get(0)?,
                            start_ms: r.get(1)?,
                            packed: r.get(2)?,
                        })
                    })?
                    .collect::<Result<Vec<_>, _>>()
            })
            .unwrap_or_default();
        // A phone holding nothing the server placed (its copy lost) takes
        // the export's places as they are: its base and placed, so they
        // aren't sent up again. A phone holding some keeps its own, and
        // the export's go up as pending, where the server knows them.
        let empty = self.confirmed_seq == 0 && self.placed()?.is_empty();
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
                    params![
                        event.seq,
                        event.id,
                        serde_json::to_string(event).map_err(storage)?
                    ],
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
        for recorded in kept_heart_rate.iter().filter(|r| !r.packed.is_empty()) {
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

    /// Events from the server, in its order, and the last seq it holds.
    /// Ones this device recorded leave `pending`. Returns whether the
    /// account changed under the app: another device's events arrived. A
    /// gap after what this file holds is refused and changes nothing (the
    /// next stream picks up from here).
    pub fn receive(&mut self, events: Vec<Event>) -> StoreResult<bool> {
        // A base by other rules, and a server sending every event from the
        // first (one on other rules than this app's, which can't send the
        // account whole in them): folded again from the start, here.
        if self.stale && events.first().is_some_and(|e| e.seq == 1) {
            let tx = self.conn.transaction().map_err(storage)?;
            tx.execute("DELETE FROM base", []).map_err(storage)?;
            tx.execute("DELETE FROM placed", []).map_err(storage)?;
            write_last_id(&tx, "")?;
            tx.commit().map_err(storage)?;
            self.confirmed = Account::fold_without_heart_rate([]);
            self.confirmed_seq = 0;
            self.confirmed_id = String::new();
            self.stale = false;
        }
        let held = self.confirmed_seq;
        // Events held already, sent again as the stream opened from nothing
        // (`opens_after`): those an import brought back wait no more.
        let (known, new): (Vec<Event>, Vec<Event>) =
            events.into_iter().partition(|e| e.seq <= held);
        let mut let_go = 0;
        if !known.is_empty() {
            let tx = self.conn.transaction().map_err(storage)?;
            for event in &known {
                let_go += tx
                    .prepare_cached("DELETE FROM pending WHERE id = ?")
                    .and_then(|mut delete| delete.execute([&event.id]))
                    .map_err(storage)?;
            }
            if known.last().is_some_and(|e| e.seq == held) {
                told_of_import(&tx)?;
            }
            tx.commit().map_err(storage)?;
        }
        let Some(first) = new.first() else {
            if let_go > 0 {
                self.refold()?;
            }
            return Ok(let_go > 0);
        };
        if first.seq != held + 1 {
            return Err(format!(
                "failed_precondition: the server's events start at {}, after {held}",
                first.seq
            ));
        }
        let pending = self.pending()?;
        // The usual case: the server placed this device's own events, next
        // in line, and nothing else; the account already has them.
        let ours =
            new.len() <= pending.len() && new.iter().zip(&pending).all(|(n, p)| n.id == p.id);
        let tx = self.conn.transaction().map_err(storage)?;
        for event in &new {
            let json = serde_json::to_string(event).map_err(storage)?;
            tx.execute(
                "INSERT OR REPLACE INTO placed (seq, id, event) VALUES (?, ?, ?)",
                params![event.seq, event.id, json],
            )
            .map_err(storage)?;
            tx.execute("DELETE FROM pending WHERE id = ?", [&event.id])
                .map_err(storage)?;
        }
        keep_heart_rate(&tx, &new)?;
        let last = new.last().map(|e| e.id.clone()).unwrap_or_default();
        write_last_id(&tx, &last)?;
        tx.commit().map_err(storage)?;
        for event in &new {
            self.confirmed.replay(event);
            self.confirmed_seq = event.seq;
        }
        self.confirmed_id = last;
        self.fold_placed_if_due()?;
        if ours && let_go == 0 {
            return Ok(false);
        }
        self.refold()?;
        Ok(true)
    }

    /// The account whole from the server (`schlift_core::snapshot`), as of
    /// `seq`, and which of this device's pending events it holds already:
    /// those leave `pending`, and it becomes the base. What was placed here
    /// before goes; what waits is applied on top as ever.
    pub fn receive_account(
        &mut self,
        snapshot: &[u8],
        seq: i64,
        last_id: &str,
        placed_ids: &[String],
    ) -> StoreResult<()> {
        // The server's account leaves heart rate out, as this file's does:
        // what was recorded is kept apart, untouched by a base.
        let (mut account, _) = schlift_core::snapshot::restore(snapshot)
            .map_err(|e| format!("failed_precondition: the account doesn't read: {e}"))?;
        account.without_heart_rate = true;
        let tx = self.conn.transaction().map_err(storage)?;
        write_base(&tx, seq, snapshot)?;
        write_last_id(&tx, last_id)?;
        tx.execute("DELETE FROM placed", []).map_err(storage)?;
        for id in placed_ids {
            tx.execute("DELETE FROM pending WHERE id = ?", [id])
                .map_err(storage)?;
        }
        told_of_import(&tx)?;
        tx.commit().map_err(storage)?;
        self.confirmed = account;
        self.confirmed_seq = seq;
        self.confirmed_id = last_id.to_string();
        self.stale = false;
        self.refold()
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

/// The id of the last placed event this file holds.
fn write_last_id(tx: &rusqlite::Transaction, id: &str) -> StoreResult<()> {
    tx.execute(
        "INSERT INTO meta (key, value) VALUES ('last_id', ?)
         ON CONFLICT (key) DO UPDATE SET value = excluded.value",
        [id],
    )
    .map_err(storage)?;
    Ok(())
}

/// The server has said which of an import's events it holds.
fn told_of_import(tx: &rusqlite::Transaction) -> StoreResult<()> {
    tx.execute("DELETE FROM meta WHERE key = 'imported'", [])
        .map_err(storage)?;
    Ok(())
}

/// The base, as of `seq`: replaced whole.
fn write_base(tx: &rusqlite::Transaction, seq: i64, state: &[u8]) -> StoreResult<()> {
    tx.execute(
        "INSERT INTO base (id, seq, fold, state) VALUES (1, ?, ?, ?)
         ON CONFLICT (id) DO UPDATE SET seq = excluded.seq, fold = excluded.fold,
             state = excluded.state",
        params![seq, schlift_core::FOLD, state],
    )
    .map_err(storage)?;
    Ok(())
}

/// The events `sql` selects, one JSON event a row.
fn read(conn: &Connection, sql: &str) -> StoreResult<Vec<Event>> {
    let mut query = conn.prepare_cached(sql).map_err(storage)?;
    let rows = query
        .query_map([], |r| r.get::<_, String>(0))
        .map_err(storage)?
        .collect::<Result<Vec<_>, _>>()
        .map_err(storage)?;
    rows.iter()
        .map(|json| serde_json::from_str(json).map_err(storage))
        .collect()
}

fn add_pending(tx: &rusqlite::Transaction, events: &[Event]) -> StoreResult<()> {
    for event in events {
        let json = serde_json::to_string(event).map_err(storage)?;
        tx.prepare_cached("INSERT INTO pending (id, event) VALUES (?, ?)")
            .and_then(|mut insert| insert.execute(params![event.id, json]))
            .map_err(storage)?;
    }
    keep_heart_rate(tx, events)
}

/// A core error as the app shows it.
fn core_error(e: schlift_core::account::CoreError) -> String {
    let code = match e {
        schlift_core::account::CoreError::InvalidArgument(_) => "invalid_argument",
        schlift_core::account::CoreError::NotFound(_) => "not_found",
        schlift_core::account::CoreError::FailedPrecondition(_) => "failed_precondition",
    };
    format!("{code}: {e}")
}

/// A workout's heart rate as recorded, kept: replacing what is (`replace`:
/// it is the workout's latest), or only where none is or "none" is (an
/// import's, a base's, the server's).
fn keep_recorded(
    tx: &rusqlite::Transaction,
    recorded: &HeartRateRecorded,
    replace: bool,
) -> StoreResult<()> {
    let sql = if replace {
        "INSERT INTO workout_heart_rate (workout_id, start_ms, packed) VALUES (?, ?, ?)
         ON CONFLICT (workout_id) DO UPDATE SET start_ms = excluded.start_ms,
             packed = excluded.packed"
    } else {
        "INSERT INTO workout_heart_rate (workout_id, start_ms, packed) VALUES (?, ?, ?)
         ON CONFLICT (workout_id) DO UPDATE SET start_ms = excluded.start_ms,
             packed = excluded.packed
         WHERE workout_heart_rate.packed = ''"
    };
    tx.prepare_cached(sql)
        .and_then(|mut query| {
            query.execute(params![
                recorded.workout_id,
                recorded.start_ms,
                recorded.packed
            ])
        })
        .map_err(storage)?;
    Ok(())
}

/// What `events` (placed or recorded here) say of the heart rate kept: a
/// workout's recorded, an import's, a workout thrown away with its own.
fn keep_heart_rate(tx: &rusqlite::Transaction, events: &[Event]) -> StoreResult<()> {
    for event in events {
        match &event.fact {
            Fact::HeartRateRecorded(recorded) => keep_recorded(tx, recorded, true)?,
            Fact::HistoryImported(imported) => {
                for w in &imported.workouts {
                    let Some(workout) = &w.workout else { continue };
                    if !w.heart_rate.is_empty() {
                        let recorded = HeartRateRecorded::new(&workout.id, &w.heart_rate);
                        keep_recorded(tx, &recorded, false)?;
                    }
                }
            }
            Fact::WorkoutDiscarded(discarded) => {
                tx.execute(
                    "DELETE FROM workout_heart_rate WHERE workout_id = ?",
                    [&discarded.workout_id],
                )
                .map_err(storage)?;
            }
            _ => {}
        }
    }
    Ok(())
}

/// The heart rate `account` holds, taken out of it, by workout.
fn take_heart_rate(account: &mut Account) -> Vec<(String, Vec<WorkoutHeartRatePoint>)> {
    account
        .workouts
        .iter_mut()
        .filter(|record| !record.heart_rate.is_empty())
        .map(|record| {
            let record = Arc::make_mut(record);
            (
                record.workout.id.clone(),
                std::mem::take(&mut record.heart_rate),
            )
        })
        .collect()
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

#[cfg(test)]
mod tests {
    use super::*;
    use schlift_core::pb::{
        CompleteOnboardingRequest, EndWorkoutRequest, GetHomeRequest, GetHomeResponse,
        StartWorkoutRequest, StartWorkoutResponse, WeightUnit,
    };

    fn temp(name: &str) -> std::path::PathBuf {
        std::env::temp_dir().join(format!(
            "schlift-native-{name}-{}.sqlite",
            uuid::Uuid::new_v4()
        ))
    }

    const U1: &str = "6f1c1d6e-6a39-4c55-9a7e-1b8a8f3f2a01";
    const U2: &str = "0b6d2c9a-3f5e-4d1a-8c2b-7e9f1a4d5c02";

    fn start(store: &mut Store, template_id: &str) -> StartWorkoutResponse {
        StartWorkoutResponse::decode(
            store
                .call(
                    "StartWorkout",
                    &StartWorkoutRequest {
                        template_id: template_id.to_string(),
                        ..Default::default()
                    }
                    .encode_to_vec(),
                    2_000_000,
                )
                .unwrap()
                .as_slice(),
        )
        .unwrap()
    }

    fn onboard(store: &mut Store) -> GetHomeResponse {
        store
            .call(
                "CompleteOnboarding",
                // One workout, not a plan: setup is one event.
                &CompleteOnboardingRequest {
                    unit: WeightUnit::Kg as i32,
                    library_ids: vec!["stronglifts_a".into()],
                    ..Default::default()
                }
                .encode_to_vec(),
                1_000,
            )
            .unwrap();
        let bytes = store
            .call("GetHome", &GetHomeRequest::default().encode_to_vec(), 1_000)
            .unwrap();
        GetHomeResponse::decode(bytes.as_slice()).unwrap()
    }

    /// The server's part: give `events` the next places after `head`.
    fn place(events: Vec<Event>, head: i64) -> Vec<Event> {
        events
            .into_iter()
            .zip(head + 1..)
            .map(|(e, seq)| Event { seq, ..e })
            .collect()
    }

    #[test]
    fn a_reopened_file_is_the_same_account() {
        let path = temp("reopen");
        let mut store = Store::open(&path, U1, "una").unwrap();
        let home = onboard(&mut store);
        let placed = place(store.pending().unwrap(), 0);
        store.receive(placed).unwrap();
        let started = start(&mut store, &home.templates[0].id);
        let before = store.account.clone();
        drop(store);

        let store = Store::open(&path, U1, "una").unwrap();
        assert_eq!(store.account, before, "history, then what's pending");
        assert_eq!(store.account.active_workout_id, started.id);
    }

    #[test]
    fn someone_elses_file_is_refused() {
        let path = temp("owner");
        Store::open(&path, U1, "una").unwrap();
        assert!(Store::open(&path, U2, "").is_err());
        assert_eq!(file_owner(&path).unwrap(), (U1.into(), "una".into()));
    }

    #[test]
    fn a_file_whose_owner_is_not_an_id_is_refused() {
        let path = temp("not-an-id");
        Store::open(&path, "../../elsewhere", "").unwrap();
        assert!(file_owner(&path).is_err());
    }

    #[test]
    fn own_events_placed_by_the_server_leave_pending() {
        let mut store = Store::open(&temp("own"), U1, "").unwrap();
        onboard(&mut store);
        let pending = store.pending().unwrap();
        assert_eq!(pending.len(), 1);
        assert_eq!(store.confirmed().unwrap(), 0);
        let before = store.account.clone();
        assert!(
            !store.receive(place(pending, 0)).unwrap(),
            "nothing new to the app"
        );
        assert!(store.pending().unwrap().is_empty());
        assert_eq!(store.confirmed().unwrap(), 1);
        assert_eq!(store.account, before);
        // The same events again change nothing.
        let again = store.placed().unwrap();
        assert!(!store.receive(again).unwrap());
    }

    #[test]
    fn another_devices_events_go_first_and_ours_replay_after() {
        let mut phone = Store::open(&temp("phone"), U1, "").unwrap();
        let mut tablet = Store::open(&temp("tablet"), U1, "").unwrap();
        let home = onboard(&mut tablet);
        let theirs = place(tablet.pending().unwrap(), 0);
        tablet.receive(theirs.clone()).unwrap();
        // The phone, offline, starts a workout from the same library.
        phone.receive(theirs.clone()).unwrap();
        let started = start(&mut phone, &home.templates[0].id);
        // The tablet saves a setting meanwhile, placed first.
        tablet
            .call(
                "UpdateSetting",
                &schlift_core::pb::UpdateSettingRequest {
                    setting: Some(schlift_core::pb::UserSetting {
                        setting: Some(schlift_core::pb::user_setting::Setting::WeightUnit(
                            schlift_core::pb::WeightUnitConfig {
                                unit: WeightUnit::Lb as i32,
                            },
                        )),
                    }),
                }
                .encode_to_vec(),
                3_000,
            )
            .unwrap();
        let setting = place(tablet.pending().unwrap(), 1);
        let ours = place(phone.pending().unwrap(), 2);
        assert!(
            phone.receive(setting.clone()).unwrap(),
            "the account moved under the app"
        );
        assert_eq!(
            phone.pending().unwrap().len(),
            1,
            "still waiting for a place"
        );
        assert_eq!(
            phone.account.active_workout_id, started.id,
            "replayed on top"
        );
        assert!(!phone.receive(ours.clone()).unwrap());
        let history = [theirs, setting, ours].concat();
        assert_eq!(phone.placed().unwrap(), history);
        assert_eq!(phone.account, Account::fold_without_heart_rate(&history));
        assert_eq!(
            phone.confirmed_account(),
            &Account::fold_without_heart_rate(&history)
        );
    }

    #[test]
    fn a_file_from_before_drops_its_events_for_the_server_to_resend() {
        let path = temp("old");
        let conn = Connection::open(&path).unwrap();
        conn.execute_batch(&format!(
            "CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
             INSERT INTO meta VALUES ('user_id', '{U1}'), ('acked', '7');
             CREATE TABLE events (seq INTEGER PRIMARY KEY, id TEXT NOT NULL,
                 at INTEGER NOT NULL, event_blob BLOB NOT NULL);
             INSERT INTO events VALUES (1, 'e', 1, x'0801');"
        ))
        .unwrap();
        drop(conn);
        let store = Store::open(&path, U1, "").unwrap();
        assert_eq!(store.confirmed().unwrap(), 0);
        assert_eq!(store.account, Account::fold_without_heart_rate([]));
        drop(store);
        // Opening again keeps what it has.
        let mut store = Store::open(&path, U1, "").unwrap();
        onboard(&mut store);
        drop(store);
        assert_eq!(
            Store::open(&path, U1, "").unwrap().pending().unwrap().len(),
            1
        );
    }

    /// The workout's start, in ms: test readings are counted from it.
    fn start_ms(store: &Store, workout_id: &str) -> i64 {
        store
            .account
            .workout(workout_id)
            .unwrap()
            .workout
            .started_at_ms
    }

    /// Readings at `at` ms after the workout's start.
    fn heart_rate(store: &mut Store, workout_id: &str, at: &[i64], now: i64) {
        let base = start_ms(store, workout_id);
        store
            .call(
                "AppendWorkoutHeartRate",
                &AppendWorkoutHeartRateRequest {
                    workout_id: workout_id.to_string(),
                    samples: at
                        .iter()
                        .map(|&after| WorkoutHeartRatePoint {
                            sampled_at_ms: base + after,
                            bpm: 120.0,
                        })
                        .collect(),
                }
                .encode_to_vec(),
                now,
            )
            .unwrap();
    }

    fn end(store: &mut Store, workout_id: &str, now: i64) {
        store
            .call(
                "EndWorkout",
                &EndWorkoutRequest {
                    workout_id: workout_id.to_string(),
                    ended_at_ms: now,
                    rating: None,
                }
                .encode_to_vec(),
                now,
            )
            .unwrap();
    }

    /// The readings shown, in ms after the workout's start.
    fn shown_heart_rate(store: &mut Store, workout_id: &str) -> Vec<i64> {
        let base = start_ms(store, workout_id);
        let answer = store
            .call(
                "GetWorkoutHeartRate",
                &GetWorkoutHeartRateRequest {
                    workout_id: workout_id.to_string(),
                }
                .encode_to_vec(),
                0,
            )
            .unwrap();
        GetWorkoutHeartRateResponse::decode(answer.as_slice())
            .unwrap()
            .samples
            .iter()
            .map(|s| s.sampled_at_ms - base)
            .collect()
    }

    /// The server places a workout when it ends: until then its events
    /// waiting don't make the app unsynced; anything else waiting does.
    #[test]
    fn a_workout_under_way_is_not_unsynced() {
        let mut store = Store::open(&temp("unsynced"), U1, "").unwrap();
        let home = onboard(&mut store);
        let onboarded = store.oldest_pending_at_ms().unwrap();
        assert!(onboarded.is_some(), "onboarding waits like any write");
        let placed = place(store.pending().unwrap(), 0);
        store.receive(placed).unwrap();
        assert_eq!(store.oldest_pending_at_ms().unwrap(), None);
        let started = start(&mut store, &home.templates[0].id);
        assert!(!store.pending().unwrap().is_empty());
        assert_eq!(store.oldest_pending_at_ms().unwrap(), None, "under way");
        end(&mut store, &started.id, 2_010_000);
        assert!(
            store.oldest_pending_at_ms().unwrap().is_some(),
            "ended: waits"
        );
    }

    #[test]
    fn heart_rate_is_recorded_once_when_the_workout_ends() {
        let path = temp("hr");
        let mut store = Store::open(&path, U1, "").unwrap();
        let home = onboard(&mut store);
        let started = start(&mut store, &home.templates[0].id);
        let before = store.pending().unwrap().len();
        heart_rate(&mut store, &started.id, &[1_000, 3_000], 2_001_000);
        heart_rate(&mut store, &started.id, &[3_000, 5_000], 2_002_000);
        assert_eq!(
            store.pending().unwrap().len(),
            before,
            "gathered, not recorded"
        );
        // Kept through a restart, and shown while the workout runs.
        let mut store = Store::open(&path, U1, "").unwrap();
        assert_eq!(
            shown_heart_rate(&mut store, &started.id),
            vec![1_000, 3_000, 5_000]
        );

        end(&mut store, &started.id, 2_010_000);
        let recorded: Vec<Event> = store
            .pending()
            .unwrap()
            .into_iter()
            .filter(|e| matches!(e.fact, schlift_core::events::Fact::HeartRateRecorded(_)))
            .collect();
        assert_eq!(recorded.len(), 1, "one event, the whole workout");
        assert_eq!(
            shown_heart_rate(&mut store, &started.id),
            vec![1_000, 3_000, 5_000]
        );
        let gathered: i64 = store
            .conn
            .query_row("SELECT COUNT(*) FROM heart_rate", [], |r| r.get(0))
            .unwrap();
        assert_eq!(gathered, 0, "nothing left gathered");
        // A late reading after the end is recorded too, with the rest.
        heart_rate(&mut store, &started.id, &[7_000], 2_020_000);
        any_call(&mut store);
        assert_eq!(
            shown_heart_rate(&mut store, &started.id),
            vec![1_000, 3_000, 5_000, 7_000]
        );
        assert_eq!(Store::open(&path, U1, "").unwrap().account, store.account);
    }

    #[test]
    fn heart_rate_goes_with_a_discarded_workout() {
        let mut store = Store::open(&temp("discard"), U1, "").unwrap();
        let home = onboard(&mut store);
        let started = start(&mut store, &home.templates[0].id);
        heart_rate(&mut store, &started.id, &[1_000, 2_000], 2_001_000);
        store
            .call(
                "DiscardWorkout",
                &schlift_core::pb::DiscardWorkoutRequest {
                    workout_id: started.id.clone(),
                }
                .encode_to_vec(),
                2_002_000,
            )
            .unwrap();
        let gathered: i64 = store
            .conn
            .query_row("SELECT COUNT(*) FROM heart_rate", [], |r| r.get(0))
            .unwrap();
        assert_eq!(gathered, 0);
        assert!(store.account.workout(&started.id).is_none());
    }

    /// Any write: what's gathered for an ended workout is recorded after it.
    fn any_call(store: &mut Store) {
        store
            .call(
                "GetHome",
                &GetHomeRequest::default().encode_to_vec(),
                2_030_000,
            )
            .unwrap();
    }

    #[test]
    fn a_long_outbox_goes_up_in_pieces() {
        let mut store = Store::open(&temp("pieces"), U1, "").unwrap();
        let setting = schlift_core::pb::UpdateSettingRequest {
            setting: Some(schlift_core::pb::UserSetting {
                setting: Some(schlift_core::pb::user_setting::Setting::WeightUnit(
                    schlift_core::pb::WeightUnitConfig {
                        unit: WeightUnit::Kg as i32,
                    },
                )),
            }),
        }
        .encode_to_vec();
        let recorded = PUSH_EVENTS as usize + 20;
        for n in 0..recorded {
            store.call("UpdateSetting", &setting, n as i64).unwrap();
        }
        let (first, last) = store.pending_after(0).unwrap();
        assert_eq!(first.len(), PUSH_EVENTS as usize);
        let (rest, end) = store.pending_after(last).unwrap();
        assert_eq!(rest.len(), 20);
        assert!(store.pending_after(end).unwrap().0.is_empty());
    }

    #[test]
    fn an_export_opens_as_the_same_account() {
        let mut store = Store::open(&temp("x"), U1, "una").unwrap();
        let home = onboard(&mut store);
        let started = start(&mut store, &home.templates[0].id);
        heart_rate(&mut store, &started.id, &[1_000, 2_000, 3_000], 2_005_000);
        end(&mut store, &started.id, 2_006_000);
        let dest = temp("export");
        store.export(&dest).unwrap();
        assert_eq!(file_owner(&dest).unwrap(), (U1.into(), "una".into()));
        let readable = |path: &Path| {
            let exported = Connection::open(path).unwrap();
            let samples: i64 = exported
                .query_row(
                    "SELECT COUNT(*) FROM workout_heart_rate_samples WHERE workout_id = ?",
                    [&started.id],
                    |r| r.get(0),
                )
                .unwrap();
            assert_eq!(samples, 3, "the export has the readable tables");
            let in_rotation: i64 = exported
                .query_row(
                    "SELECT in_rotation FROM workout_templates WHERE id = ?",
                    [&home.templates[0].id],
                    |r| r.get(0),
                )
                .unwrap();
            assert_eq!(in_rotation, i64::from(home.templates[0].in_rotation));
        };
        readable(&dest);
        let reopened = Store::open(&dest, U1, "").unwrap();
        assert_eq!(reopened.account, store.account);

        // An account opened from an export exports again.
        let again = temp("export-again");
        reopened.export(&again).unwrap();
        readable(&again);
    }

    #[test]
    fn an_export_from_an_older_build_exports_again() {
        let path = temp("older");
        let mut store = Store::open(&path, U1, "una").unwrap();
        let home = onboard(&mut store);
        let started = start(&mut store, &home.templates[0].id);
        end(&mut store, &started.id, 2_006_000);
        drop(store);
        // An older build's export: the readable tables without the columns
        // added since.
        Connection::open(&path)
            .unwrap()
            .execute_batch(
                "CREATE TABLE completed_sets (user_id TEXT, id TEXT, PRIMARY KEY (user_id, id));
                 CREATE TABLE workout_templates (id TEXT PRIMARY KEY, user_id TEXT);",
            )
            .unwrap();
        let reopened = Store::open(&path, U1, "").unwrap();
        let dest = temp("older-export");
        reopened.export(&dest).unwrap();
        let templates: i64 = Connection::open(&dest)
            .unwrap()
            .query_row("SELECT COUNT(*) FROM workout_templates", [], |r| r.get(0))
            .unwrap();
        assert_eq!(templates, home.templates.len() as i64);
    }

    #[test]
    fn readable_tables_names_every_exported_table() {
        let conn = Connection::open_in_memory().unwrap();
        conn.execute_batch(&format!("{WORKOUT_SCHEMA}{ACCOUNT_SCHEMA}"))
            .unwrap();
        let mut created: Vec<String> = conn
            .prepare("SELECT name FROM sqlite_master WHERE type = 'table'")
            .unwrap()
            .query_map([], |r| r.get(0))
            .unwrap()
            .collect::<Result<_, _>>()
            .unwrap();
        created.sort();
        let mut listed: Vec<String> = READABLE_TABLES.iter().map(|t| t.to_string()).collect();
        listed.sort();
        assert_eq!(created, listed);
    }

    #[test]
    fn server_events_after_a_gap_are_refused_and_change_nothing() {
        let mut store = Store::open(&temp("gap"), U1, "").unwrap();
        onboard(&mut store);
        let pending = store.pending().unwrap();
        let before = store.account.clone();
        // Placed at 2 while this file holds nothing: seq 1 is missing.
        let error = store.receive(place(pending.clone(), 1)).unwrap_err();
        assert!(error.starts_with("failed_precondition"), "{error}");
        assert!(store.placed().unwrap().is_empty());
        assert_eq!(store.pending().unwrap(), pending);
        assert_eq!(store.confirmed().unwrap(), 0);
        assert_eq!(store.account, before);
    }

    /// The server's placement, as `push_events` does it: what it doesn't
    /// hold, by id, after the head.
    fn push(server: &mut Vec<Event>, events: Vec<Event>) {
        for event in events {
            if !server.iter().any(|e| e.id == event.id) {
                let seq = server.len() as i64 + 1;
                server.push(Event { seq, ..event });
            }
        }
    }

    /// A stream, as the app opens one: from where the store says, all the
    /// server holds after that, until the store takes it (a stream opened
    /// past the head is ended unread). Then what waits goes up and comes
    /// back placed.
    fn sync(store: &mut Store, server: &mut Vec<Event>) {
        for _ in 0..16 {
            let after = store.opens_after().unwrap() as usize;
            let head = server.len() as i64;
            let sent = server.get(after..).map_or(Vec::new(), <[Event]>::to_vec);
            if store.receive(sent).is_ok() && after as i64 <= head {
                push(server, store.pending().unwrap());
                let confirmed = store.confirmed().unwrap() as usize;
                store.receive(server[confirmed..].to_vec()).unwrap();
                return;
            }
        }
        panic!("never caught up");
    }

    /// `count` settings saved, one event each.
    fn settings(store: &mut Store, count: usize) {
        for n in 0..count {
            let unit = if n % 2 == 0 {
                WeightUnit::Lb
            } else {
                WeightUnit::Kg
            };
            let request = schlift_core::pb::UpdateSettingRequest {
                setting: Some(schlift_core::pb::UserSetting {
                    setting: Some(schlift_core::pb::user_setting::Setting::WeightUnit(
                        schlift_core::pb::WeightUnitConfig { unit: unit as i32 },
                    )),
                }),
            };
            store
                .call("UpdateSetting", &request.encode_to_vec(), 3_000 + n as i64)
                .unwrap();
        }
    }

    /// An import only ever adds: an export brought in again adds nothing,
    /// an older one after newer events removes nothing, and the server,
    /// skipping what it holds, ends with each event once.
    #[test]
    fn an_import_only_adds_and_never_twice() {
        let mut server = Vec::new();
        let mut phone = Store::open(&temp("import-phone"), U1, "una").unwrap();
        let home = onboard(&mut phone);
        settings(&mut phone, 2);
        sync(&mut phone, &mut server);
        let older = temp("import-older");
        phone.export(&older).unwrap();
        let started = start(&mut phone, &home.templates[0].id);
        end(&mut phone, &started.id, 2_100);
        sync(&mut phone, &mut server);
        // One more, not yet sent.
        settings(&mut phone, 1);
        let newer = temp("import-newer");
        phone.export(&newer).unwrap();
        let state = |store: &Store| (store.placed().unwrap(), store.pending().unwrap());
        let before = (state(&phone), phone.account.clone());
        let recorded = before.0 .0.len() + before.0 .1.len();

        for file in [&newer, &newer, &older] {
            assert_eq!(phone.import(file).unwrap(), 0, "it has them all");
        }
        assert_eq!((state(&phone), phone.account.clone()), before);

        // A phone that lost its copy: the older export, then the newer, then
        // the newer again.
        let mut fresh = Store::open(&temp("import-fresh"), U1, "").unwrap();
        assert_eq!(fresh.import(&older).unwrap(), 3);
        assert_eq!(fresh.import(&newer).unwrap(), recorded - 3);
        assert_eq!(fresh.import(&newer).unwrap(), 0);
        assert_eq!(fresh.import(&older).unwrap(), 0);
        assert_eq!(fresh.account, phone.account);

        sync(&mut fresh, &mut server);
        sync(&mut phone, &mut server);
        assert_eq!(server.len(), recorded, "each event once");
        for store in [&phone, &fresh] {
            assert_eq!(
                store.confirmed_account(),
                &Account::fold_without_heart_rate(&server)
            );
            assert!(store.pending().unwrap().is_empty());
            assert_eq!(store.account, Account::fold_without_heart_rate(&server));
        }

        // Another account's export brings in nothing.
        let mut theirs = Store::open(&temp("import-theirs"), U2, "").unwrap();
        assert!(theirs.import(&newer).is_err());
        assert!(theirs.pending().unwrap().is_empty());
    }

    /// An older export brought in once its events are folded into the base
    /// (where no ids are kept): no workout comes twice, none is left under
    /// way, and the stream opens from nothing so the server says which of
    /// them it holds.
    #[test]
    fn an_import_after_the_base_folded_brings_no_workout_twice() {
        let mut server = Vec::new();
        let mut phone = Store::open(&temp("import-folded"), U1, "una").unwrap();
        let home = onboard(&mut phone);
        let started = start(&mut phone, &home.templates[0].id);
        end(&mut phone, &started.id, 2_100);
        // One export with the workout still waiting, one with it placed.
        let waiting = temp("import-folded-waiting");
        phone.export(&waiting).unwrap();
        sync(&mut phone, &mut server);
        let placed = temp("import-folded-placed");
        phone.export(&placed).unwrap();
        settings(&mut phone, FOLD_PLACED_AT as usize);
        sync(&mut phone, &mut server);
        assert!(phone.placed().unwrap().is_empty(), "all in the base");
        let before = phone.account.clone();
        let recorded = server.len();

        for export in [&waiting, &placed] {
            phone.import(export).unwrap();
            assert_eq!(phone.account.workouts.len(), 1);
            assert!(phone.account.active_workout().is_none());
            assert_eq!(phone.opens_after().unwrap(), 0);
            // Said again after the app is closed.
            let path = temp("import-folded-reopened");
            phone.export(&path).unwrap();
            let reopened = Store::open(&path, U1, "").unwrap();
            assert_eq!(reopened.opens_after().unwrap(), 0);
        }

        // By the account whole.
        let mut by_account = Store::open(&temp("import-folded-whole"), U1, "").unwrap();
        by_account.import(&placed).unwrap();
        let held: Vec<String> = phone.pending_ids().unwrap();
        let whole = schlift_core::snapshot::snapshot(
            &Account::fold_without_heart_rate(&server),
            recorded as i64,
        );
        let last = server.last().unwrap().id.clone();
        let file = temp("import-folded-copy");
        phone.export(&file).unwrap();
        let mut copy = Store::open(&file, U1, "").unwrap();
        copy.receive_account(&whole, recorded as i64, &last, &held)
            .unwrap();
        assert_eq!(copy.account, before);
        assert!(copy.pending().unwrap().is_empty());
        assert_eq!(copy.opens_after().unwrap(), recorded as i64);

        // By every event from the first (a server by other rules).
        sync(&mut phone, &mut server);
        assert_eq!(server.len(), recorded, "each event once");
        assert!(phone.pending().unwrap().is_empty());
        assert_eq!(phone.account, before);
        assert_eq!(phone.opens_after().unwrap(), recorded as i64);
    }

    /// Heart rate gathered for a workout under way comes along with an
    /// export, and is recorded when the workout ends on the new phone.
    #[test]
    fn an_import_brings_the_heart_rate_of_a_workout_under_way() {
        let mut phone = Store::open(&temp("hr-phone"), U1, "").unwrap();
        let home = onboard(&mut phone);
        let started = start(&mut phone, &home.templates[0].id);
        heart_rate(&mut phone, &started.id, &[1_000, 3_000], 2_001_000);
        let export = temp("hr-export");
        phone.export(&export).unwrap();

        let mut fresh = Store::open(&temp("hr-fresh"), U1, "").unwrap();
        fresh.import(&export).unwrap();
        // Brought in again, nothing is gathered twice.
        fresh.import(&export).unwrap();
        heart_rate(&mut fresh, &started.id, &[5_000], 2_002_000);
        end(&mut fresh, &started.id, 2_010_000);
        assert_eq!(
            shown_heart_rate(&mut fresh, &started.id),
            vec![1_000, 3_000, 5_000]
        );
    }

    /// The server's placed events are folded into the base once there are
    /// enough of them, and let go: the file holds the account, not the
    /// history, and opens as the same account.
    #[test]
    fn placed_events_fold_into_the_base_and_the_file_opens_the_same() {
        let path = temp("base");
        let mut server = Vec::new();
        let mut store = Store::open(&path, U1, "").unwrap();
        onboard(&mut store);
        for _ in 0..3 {
            settings(&mut store, 200);
            sync(&mut store, &mut server);
        }
        assert_eq!(store.confirmed().unwrap(), server.len() as i64);
        assert!(
            store.placed().unwrap().len() < FOLD_PLACED_AT as usize,
            "folded in and let go"
        );
        assert_eq!(
            store.confirmed_account(),
            &Account::fold_without_heart_rate(&server)
        );
        let account = store.account.clone();
        drop(store);
        let store = Store::open(&path, U1, "").unwrap();
        assert_eq!(store.account, account);
        assert_eq!(store.opens_after().unwrap(), server.len() as i64);
    }

    /// The account whole from the server becomes the base: what it says it
    /// holds of this phone's waiting events goes, the rest is applied on
    /// top, and events from its seq carry on from there.
    #[test]
    fn an_account_from_the_server_becomes_the_base() {
        let mut server = Vec::new();
        let mut tablet = Store::open(&temp("whole-tablet"), U1, "").unwrap();
        onboard(&mut tablet);
        settings(&mut tablet, 40);
        sync(&mut tablet, &mut server);
        // A phone, with three of its own waiting; the server placed two of
        // them already (their acks lost).
        let mut phone = Store::open(&temp("whole-phone"), U1, "").unwrap();
        settings(&mut phone, 3);
        let waiting = phone.pending().unwrap();
        push(&mut server, waiting[..2].to_vec());
        let snapshot = schlift_core::snapshot::snapshot(
            &Account::fold_without_heart_rate(&server),
            server.len() as i64,
        );
        let held: Vec<String> = waiting[..2].iter().map(|e| e.id.clone()).collect();
        phone
            .receive_account(
                &snapshot,
                server.len() as i64,
                &server.last().unwrap().id,
                &held,
            )
            .unwrap();
        assert_eq!(phone.confirmed().unwrap(), server.len() as i64);
        assert_eq!(phone.pending_ids().unwrap(), vec![waiting[2].id.clone()]);
        let mut shown = Account::fold_without_heart_rate(&server);
        shown.replay(&waiting[2]);
        assert_eq!(phone.account, shown);
        // The last goes up and comes back placed after the snapshot.
        sync(&mut phone, &mut server);
        assert!(phone.pending().unwrap().is_empty());
        assert_eq!(
            phone.confirmed_account(),
            &Account::fold_without_heart_rate(&server)
        );
    }

    /// A workout's heart rate the server placed while the app was closed
    /// (the end pushed, the app gone before it came back) isn't lost with
    /// the account whole, which leaves heart rate out: it is kept apart.
    #[test]
    fn heart_rate_the_server_holds_survives_the_account_whole() {
        let mut server = Vec::new();
        let path = temp("hr-whole");
        let mut phone = Store::open(&path, U1, "").unwrap();
        let home = onboard(&mut phone);
        let started = start(&mut phone, &home.templates[0].id);
        heart_rate(&mut phone, &started.id, &[1_000, 3_000], 2_001_000);
        end(&mut phone, &started.id, 2_010_000);
        // Pushed and written; the app closed before they came back.
        let waiting = phone.pending().unwrap();
        push(&mut server, waiting.clone());
        let mut phone = Store::open(&path, U1, "").unwrap();
        let snapshot = schlift_core::snapshot::snapshot(
            &Account::fold_without_heart_rate(&server),
            server.len() as i64,
        );
        let held: Vec<String> = waiting.iter().map(|e| e.id.clone()).collect();
        phone
            .receive_account(
                &snapshot,
                server.len() as i64,
                &server.last().unwrap().id,
                &held,
            )
            .unwrap();
        assert_eq!(
            shown_heart_rate(&mut phone, &started.id),
            vec![1_000, 3_000]
        );
        // Kept apart: nothing to record again.
        any_call(&mut phone);
        assert!(phone.pending().unwrap().is_empty());
        let mut phone = Store::open(&path, U1, "").unwrap();
        assert_eq!(
            shown_heart_rate(&mut phone, &started.id),
            vec![1_000, 3_000]
        );
    }

    /// The server's whole account, as it sends one: no heart rate.
    fn whole(phone: &mut Store, server: &[Event]) {
        let snapshot = schlift_core::snapshot::snapshot(
            &Account::fold_without_heart_rate(server),
            server.len() as i64,
        );
        phone
            .receive_account(
                &snapshot,
                server.len() as i64,
                &server.last().unwrap().id,
                &[],
            )
            .unwrap();
    }

    /// A workout with readings 1 s and 3 s in, ended, placed and folded
    /// into the base: long settled.
    fn settled_workout(path: &Path, server: &mut Vec<Event>) -> (Store, String) {
        let mut phone = Store::open(path, U1, "").unwrap();
        let home = onboard(&mut phone);
        let started = start(&mut phone, &home.templates[0].id);
        heart_rate(&mut phone, &started.id, &[1_000, 3_000], 2_001_000);
        end(&mut phone, &started.id, 2_010_000);
        sync(&mut phone, server);
        settings(&mut phone, 300);
        sync(&mut phone, server);
        (phone, started.id)
    }

    /// The account whole long after a workout was placed (an app update,
    /// a phone behind) leaves its heart rate as it was: it is kept apart,
    /// and the account in memory holds none.
    #[test]
    fn heart_rate_outlives_any_account_whole() {
        let path = temp("hr-outlives");
        let mut server = Vec::new();
        let (mut phone, workout) = settled_workout(&path, &mut server);
        whole(&mut phone, &server);
        assert_eq!(shown_heart_rate(&mut phone, &workout), vec![1_000, 3_000]);
        assert!(phone
            .account
            .workouts
            .iter()
            .all(|w| w.heart_rate.is_empty()));
        drop(phone);
        let mut phone = Store::open(&path, U1, "").unwrap();
        assert_eq!(shown_heart_rate(&mut phone, &workout), vec![1_000, 3_000]);
    }

    /// A file from before heart rate was kept apart: its base held it.
    /// Opened, the readings move out, and the base is written without them.
    #[test]
    fn a_base_holding_heart_rate_moves_it_out() {
        let path = temp("hr-move");
        let mut server = Vec::new();
        let (phone, workout) = settled_workout(&path, &mut server);
        drop(phone);
        let conn = Connection::open(&path).unwrap();
        let seq: i64 = conn
            .query_row("SELECT seq FROM base", [], |r| r.get(0))
            .unwrap();
        let old = schlift_core::snapshot::snapshot(&Account::fold(&server[..seq as usize]), seq);
        conn.execute("UPDATE base SET state = ?", [old]).unwrap();
        conn.execute_batch(
            "DELETE FROM workout_heart_rate; DELETE FROM meta WHERE key = 'heart_rate_kept';",
        )
        .unwrap();
        drop(conn);
        let mut phone = Store::open(&path, U1, "").unwrap();
        assert_eq!(shown_heart_rate(&mut phone, &workout), vec![1_000, 3_000]);
        let state: Vec<u8> = phone
            .conn
            .query_row("SELECT state FROM base", [], |r| r.get(0))
            .unwrap();
        let (base, _) = schlift_core::snapshot::restore(&state).unwrap();
        assert!(base.workouts.iter().all(|w| w.heart_rate.is_empty()));
    }

    /// Readings heard after the end (a watch catching up) are recorded
    /// with those before, not in their place; a thrown-away workout's go.
    #[test]
    fn late_readings_join_and_a_discard_takes_them() {
        let path = temp("hr-late");
        let mut server = Vec::new();
        let (mut phone, workout) = settled_workout(&path, &mut server);
        whole(&mut phone, &server);
        heart_rate(&mut phone, &workout, &[5_000], 2_100_000);
        any_call(&mut phone);
        assert_eq!(
            shown_heart_rate(&mut phone, &workout),
            vec![1_000, 3_000, 5_000]
        );
        phone
            .call(
                "DiscardWorkout",
                &schlift_core::pb::DiscardWorkoutRequest {
                    workout_id: workout.clone(),
                }
                .encode_to_vec(),
                2_200_000,
            )
            .unwrap();
        let kept: i64 = phone
            .conn
            .query_row("SELECT COUNT(*) FROM workout_heart_rate", [], |r| r.get(0))
            .unwrap();
        assert_eq!(kept, 0);
    }

    /// The server fills in what a phone lacks: heart rate where none is
    /// kept, and "none" only for a workout ended an hour ago (its events
    /// are on the server's disk by then).
    #[test]
    fn heart_rate_from_the_server_fills_in() {
        let path = temp("hr-fill");
        let mut server = Vec::new();
        let (mut phone, workout) = settled_workout(&path, &mut server);
        phone
            .conn
            .execute("DELETE FROM workout_heart_rate", [])
            .unwrap();
        let ask = |phone: &mut Store| -> Vec<String> {
            let answer = phone.call("ListHeartRates", &[], 2_020_000).unwrap();
            ListHeartRatesResponse::decode(answer.as_slice())
                .unwrap()
                .workout_ids
        };
        assert_eq!(ask(&mut phone), vec![workout.clone()]);
        let keep = |phone: &mut Store, req: KeepHeartRatesRequest, now: i64| {
            phone
                .call("KeepHeartRates", &req.encode_to_vec(), now)
                .unwrap();
        };
        // Too soon to say it has none: asked again.
        let none = KeepHeartRatesRequest {
            heart_rates: Vec::new(),
            none: vec![workout.clone()],
        };
        keep(&mut phone, none.clone(), 2_020_000);
        assert_eq!(ask(&mut phone), vec![workout.clone()]);
        // An hour on: none, and not asked again.
        keep(&mut phone, none, 2_010_000 + 3_600_001);
        assert!(ask(&mut phone).is_empty());
        assert!(shown_heart_rate(&mut phone, &workout).is_empty());
        // What the server sends is kept over "none".
        let base = start_ms(&phone, &workout);
        let recorded = HeartRateRecorded::new(
            &workout,
            &[WorkoutHeartRatePoint {
                sampled_at_ms: base + 2_000,
                bpm: 130.0,
            }],
        );
        let sent = schlift_core::pb::RecordedHeartRate {
            workout_id: workout.clone(),
            start_ms: recorded.start_ms,
            packed: recorded.packed,
        };
        keep(
            &mut phone,
            KeepHeartRatesRequest {
                heart_rates: vec![sent],
                none: Vec::new(),
            },
            2_020_000,
        );
        assert_eq!(shown_heart_rate(&mut phone, &workout), vec![2_000]);
    }

    /// A roster kept is what the server last said; a session it didn't
    /// name is kept with nobody, so it isn't asked again.
    #[test]
    fn rosters_are_kept_and_a_missing_one_as_nobody() {
        let mut phone = Store::open(&temp("rosters"), U1, "").unwrap();
        let roster = SessionRoster {
            session_id: "s1".to_string(),
            partners: vec![schlift_core::pb::User {
                id: "u2".to_string(),
                ..Default::default()
            }],
        };
        phone
            .call(
                "KeepSessionRosters",
                &KeepSessionRostersRequest {
                    session_ids: vec!["s1".to_string(), "s2".to_string()],
                    rosters: vec![roster.clone()],
                }
                .encode_to_vec(),
                0,
            )
            .unwrap();
        let answer = phone
            .call(
                "KeptSessionRosters",
                &GetSessionRostersRequest {
                    session_ids: vec!["s2".to_string(), "s1".to_string(), "s3".to_string()],
                }
                .encode_to_vec(),
                0,
            )
            .unwrap();
        let kept = GetSessionRostersResponse::decode(answer.as_slice()).unwrap();
        assert_eq!(
            kept.rosters,
            vec![
                SessionRoster {
                    session_id: "s2".to_string(),
                    partners: Vec::new(),
                },
                roster,
            ]
        );
    }

    /// A file made before heart rate and rosters were kept gets their
    /// tables when it opens, and moves its base's heart rate into one.
    #[test]
    fn a_file_from_before_the_kept_tables_opens() {
        let path = temp("hr-before-tables");
        let mut server = Vec::new();
        let (phone, workout) = settled_workout(&path, &mut server);
        drop(phone);
        let conn = Connection::open(&path).unwrap();
        let seq: i64 = conn
            .query_row("SELECT seq FROM base", [], |r| r.get(0))
            .unwrap();
        let old = schlift_core::snapshot::snapshot(&Account::fold(&server[..seq as usize]), seq);
        conn.execute("UPDATE base SET state = ?", [old]).unwrap();
        conn.execute_batch(
            "DROP TABLE workout_heart_rate; DROP TABLE session_roster;
             DELETE FROM meta WHERE key = 'heart_rate_kept';",
        )
        .unwrap();
        drop(conn);
        let mut phone = Store::open(&path, U1, "").unwrap();
        assert_eq!(shown_heart_rate(&mut phone, &workout), vec![1_000, 3_000]);
    }

    /// The workout file and the export carry the heart rate kept apart.
    #[test]
    fn the_file_and_the_export_carry_heart_rate() {
        let path = temp("hr-file");
        let mut server = Vec::new();
        let (mut phone, workout) = settled_workout(&path, &mut server);
        let answer = phone
            .call(
                "GetWorkoutFile",
                &GetWorkoutFileRequest {
                    workout_id: workout.clone(),
                }
                .encode_to_vec(),
                2_020_000,
            )
            .unwrap();
        let file = schlift_core::pb::GetWorkoutFileResponse::decode(answer.as_slice()).unwrap();
        assert!(
            file.tcx.contains("HeartRateBpm"),
            "the file has the readings"
        );
        let export = temp("hr-export");
        phone.export(&export).unwrap();
        let conn = Connection::open(&export).unwrap();
        let rows: i64 = conn
            .query_row("SELECT COUNT(*) FROM workout_heart_rate_samples", [], |r| {
                r.get(0)
            })
            .unwrap();
        assert_eq!(rows, 2);
    }

    /// A file from before 2.0 keeps who it's for and its events not yet
    /// sent, moved to 2.0; its base and what was placed go, for the server
    /// to send again.
    #[test]
    fn a_file_from_before_2_0_keeps_only_what_waits() {
        let path = temp("before-2-0");
        let conn = Connection::open(&path).unwrap();
        conn.execute_batch(&format!(
            "CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
             INSERT INTO meta VALUES ('user_id', '{U1}'), ('name', 'una'), ('last_id', 'x');
             CREATE TABLE placed (seq INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE,
                 event TEXT NOT NULL);
             INSERT INTO placed VALUES (1, 'x', '{{}}');
             CREATE TABLE pending (n INTEGER PRIMARY KEY AUTOINCREMENT,
                 id TEXT NOT NULL UNIQUE, event TEXT NOT NULL);
             INSERT INTO pending (id, event) VALUES ('e1',
                 '{{\"seq\":0,\"id\":\"e1\",\"at_ms\":1700000000000,\"ExercisesAdded\":
                   {{\"workout_id\":\"w\",\"decisions\":[{{\"exercise\":\"squat\",
                     \"progression\":\"estimated_max\",\"progression_kind\":\"estimated_max\"}}]}}}}');
             PRAGMA user_version = 4;"
        ))
        .unwrap();
        drop(conn);
        let store = Store::open(&path, U1, "").unwrap();
        assert_eq!(file_owner(&path).unwrap(), (U1.into(), "una".into()));
        assert_eq!(store.confirmed().unwrap(), 0);
        assert!(store.placed().unwrap().is_empty());
        let pending = store.pending().unwrap();
        assert_eq!(pending.len(), 1);
        let schlift_core::events::Fact::ExercisesAdded(added) = &pending[0].fact else {
            panic!("{:?}", pending[0].fact);
        };
        assert_eq!(added.decisions[0].progression_kind, "estimated_max");
    }

    /// After an update that changes the rules, the base by the old ones is
    /// shown, and the stream opens from nothing so the server sends the
    /// account again by the new.
    #[test]
    fn a_base_by_other_rules_is_shown_until_the_server_sends_the_account() {
        let path = temp("other-rules");
        let mut server = Vec::new();
        let mut store = Store::open(&path, U1, "").unwrap();
        onboard(&mut store);
        settings(&mut store, 300);
        sync(&mut store, &mut server);
        let account = store.account.clone();
        drop(store);
        let conn = Connection::open(&path).unwrap();
        let state: Vec<u8> = conn
            .query_row("SELECT state FROM base", [], |r| r.get(0))
            .unwrap();
        let mut message: schlift_core::pb::AccountSnapshot =
            prost::Message::decode(zstd::decode_all(state.as_slice()).unwrap().as_slice()).unwrap();
        message.fold = "an older core".to_string();
        let state = zstd::encode_all(message.encode_to_vec().as_slice(), 1).unwrap();
        conn.execute("UPDATE base SET state = ?, fold = 'an older core'", [state])
            .unwrap();
        drop(conn);
        let store = Store::open(&path, U1, "").unwrap();
        assert_eq!(store.account, account, "shown as it was");
        assert_eq!(store.opens_after().unwrap(), 0, "and sent again whole");
    }

    /// A server on other rules than this app's sends every event instead
    /// of the account whole: a base by other rules is let go, and they're
    /// folded here from the first.
    #[test]
    fn a_base_by_other_rules_is_folded_again_from_every_event() {
        let path = temp("other-rules-events");
        let mut server = Vec::new();
        let mut store = Store::open(&path, U1, "").unwrap();
        onboard(&mut store);
        settings(&mut store, 300);
        sync(&mut store, &mut server);
        let account = store.account.clone();
        drop(store);
        let conn = Connection::open(&path).unwrap();
        let state: Vec<u8> = conn
            .query_row("SELECT state FROM base", [], |r| r.get(0))
            .unwrap();
        let mut message: schlift_core::pb::AccountSnapshot =
            prost::Message::decode(zstd::decode_all(state.as_slice()).unwrap().as_slice()).unwrap();
        message.fold = "an older core".to_string();
        let state = zstd::encode_all(message.encode_to_vec().as_slice(), 1).unwrap();
        conn.execute("UPDATE base SET state = ?, fold = 'an older core'", [state])
            .unwrap();
        drop(conn);
        let mut store = Store::open(&path, U1, "").unwrap();
        let head = server.len() as i64;
        // In two messages, as a server sends a long history.
        store.receive(server[..100].to_vec()).unwrap();
        store.receive(server[100..].to_vec()).unwrap();
        assert_eq!(store.account, account);
        assert_eq!(store.opens_after().unwrap(), head);
        drop(store);
        let store = Store::open(&path, U1, "").unwrap();
        assert_eq!(store.account, account, "and written down by these rules");
        assert_eq!(store.opens_after().unwrap(), head);
    }
}
