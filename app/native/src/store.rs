//! The account file: one SQLite file per account. It holds the account as
//! the server last placed it, written down (`base`, a snapshot as of a seq),
//! the events the server placed since (`placed`, folded into the base now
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
use rusqlite::{ffi, params, Connection, ErrorCode, OptionalExtension};
use schlift_core::account::Account;
use schlift_core::api::{self, Call};
use schlift_core::events::{wire, Event, Fact, HeartRateRecorded};
use schlift_core::pb::{
    AppendWorkoutHeartRateRequest, AppendWorkoutHeartRateResponse, GetSessionRostersRequest,
    GetSessionRostersResponse, GetWorkoutFileRequest, GetWorkoutHeartRateRequest,
    GetWorkoutHeartRateResponse, KeepHeartRatesRequest, KeepHeartRatesResponse,
    KeepSessionRostersRequest, KeepSessionRostersResponse, ListHeartRatesResponse,
    PhoneOptionsRequest, PhoneOptionsResponse, SessionRoster, WorkoutHeartRatePoint,
};

mod export;
mod format;
mod heart_rate;
#[cfg(test)]
mod tests;

pub use export::file_owner;

use format::{from_before, from_json, moved, texts, FORMAT, JSON, SCHEMA};
use heart_rate::{keep_heart_rate, keep_recorded, readings, recorded, take_heart_rate};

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

/// The file at `path`, and what SQLite's check of it says ("ok").
///
/// A write is flushed to the disk once, to a log beside the file, not four
/// times (the journal, its name, the file, the journal gone): someone waits
/// for it on every set. As safe as before: `synchronous` stays FULL.
///
/// The log takes a little room even to read (its index, `-shm`). `full` is
/// for a phone with none left: the index stays in memory, which keeps every
/// other connection out, and the file is taken as it is. All of it reads,
/// and writes go through again once there is room.
fn connect(path: &Path, full: bool) -> rusqlite::Result<(Connection, String)> {
    let conn = Connection::open(path)?;
    // Closing leaves the log there: a full phone may have no room to make
    // even an empty one, and without it the file doesn't open.
    let mut keep: std::ffi::c_int = 1;
    // SAFETY: the connection is open, and SQLite reads one int.
    unsafe {
        ffi::sqlite3_file_control(
            conn.handle(),
            c"main".as_ptr(),
            ffi::SQLITE_FCNTL_PERSIST_WAL,
            (&raw mut keep).cast(),
        );
    }
    if full {
        conn.query_row("PRAGMA locking_mode = EXCLUSIVE", [], |_| Ok(()))?;
    }
    let check: String = conn.query_row("PRAGMA quick_check", [], |r| r.get(0))?;
    // The log goes into the file every 50 pages, not 1,000: left to grow to
    // 4 MB, a phone short of room refuses sets it had room for.
    conn.query_row("PRAGMA wal_autocheckpoint = 50", [], |_| Ok(()))?;
    if check == "ok" && !full {
        conn.query_row("PRAGMA journal_mode = WAL", [], |_| Ok(()))?;
        // The switch needs no index, the first read after it does: no room
        // for one is found out here, where `full` can still be tried.
        conn.query_row("SELECT count(*) FROM sqlite_schema", [], |_| Ok(()))?;
    }
    Ok((conn, check))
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
    /// The newer ways of doing a set are read by every app, as the server
    /// last said (`meta` 'set_options'): only then are they written.
    set_options: bool,
    /// The same of a change taken back (`meta` 'revert_changes').
    revert_changes: bool,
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
        let (mut conn, check) = connect(path, false)
            .or_else(|e| match e.sqlite_error_code() {
                Some(ErrorCode::SystemIoFailure | ErrorCode::DiskFull | ErrorCode::CannotOpen) => {
                    connect(path, true)
                }
                _ => Err(e),
            })
            .map_err(storage)?;
        // A damaged file is turned away whole, wherever the damage is.
        if check != "ok" {
            return Err(format!("file_damaged: that file is damaged ({check})"));
        }
        let format: i64 = conn
            .query_row("PRAGMA user_version", [], |r| r.get(0))
            .map_err(storage)?;
        if format == JSON {
            from_json(&mut conn)?;
        } else if format != FORMAT {
            from_before(&mut conn)?;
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
        let mut store = Self {
            conn,
            user_id: user_id.to_string(),
            confirmed: Account::default(),
            confirmed_seq: 0,
            confirmed_id: String::new(),
            stale: false,
            set_options: false,
            revert_changes: false,
            account: Account::default(),
            partners: HashMap::new(),
        };
        store.set_options = store.option_kept("set_options")?;
        store.revert_changes = store.option_kept("revert_changes")?;
        store.load_confirmed()?;
        store.fold_placed_if_due()?;
        store.refold()?;
        store.name(name)?;
        Ok(store)
    }

    /// Know the account as `name` (nothing when it's empty).
    pub fn name(&mut self, name: &str) -> StoreResult<()> {
        // Written only when it changed: a write is a flush to the disk,
        // and every start would pay for one.
        let held: Option<String> = self
            .conn
            .query_row("SELECT value FROM meta WHERE key = 'name'", [], |r| {
                r.get(0)
            })
            .optional()
            .map_err(storage)?;
        if !name.is_empty() && held.as_deref() != Some(name) {
            self.conn
                .execute(
                    "INSERT INTO meta (key, value) VALUES ('name', ?)
                 ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                    [name],
                )
                .map_err(storage)?;
        }
        Ok(())
    }

    /// Whether the server last said every app reads what `option` allows.
    fn option_kept(&self, option: &str) -> StoreResult<bool> {
        self.conn
            .query_row("SELECT 1 FROM meta WHERE key = ?", [option], |_| Ok(()))
            .optional()
            .map(|kept| kept.is_some())
            .map_err(storage)
    }

    /// Keep what the server says of `option`.
    fn keep_option(&self, option: &str, on: bool) -> StoreResult<()> {
        let sql = if on {
            "INSERT OR REPLACE INTO meta (key, value) VALUES (?, '1')"
        } else {
            "DELETE FROM meta WHERE key = ?"
        };
        self.conn.execute(sql, [option]).map_err(storage)?;
        Ok(())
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
            "PhoneOptions" => {
                let req = PhoneOptionsRequest::decode(request)
                    .map_err(|e| format!("invalid_argument: bad PhoneOptions request: {e}"))?;
                // Written only when it changed: a write is a flush to disk.
                if let Some(on) = req.set_options.filter(|on| *on != self.set_options) {
                    self.keep_option("set_options", on)?;
                    self.set_options = on;
                }
                if let Some(on) = req.revert_changes.filter(|on| *on != self.revert_changes) {
                    self.keep_option("revert_changes", on)?;
                    self.revert_changes = on;
                }
                return Ok(PhoneOptionsResponse {
                    set_options: self.set_options,
                    revert_changes: self.revert_changes,
                }
                .encode_to_vec());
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
        call.set_options = self.set_options;
        call.revert_changes = self.revert_changes;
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
                Ok((r.get::<_, i64>(0)?, r.get::<_, Vec<u8>>(1)?))
            })
            .map_err(storage)?
            .collect::<Result<Vec<_>, _>>()
            .map_err(storage)?;
        let last = rows.last().map_or(after, |(n, _)| *n);
        let events = rows
            .iter()
            .map(|(_, bytes)| wire::decode(bytes).map_err(storage))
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

    /// Events from the server, in its order, and the last seq it holds.
    /// Ones this device recorded leave `pending`. Returns whether the
    /// account changed under the app: another device's events arrived. A
    /// gap after what this file holds is refused and changes nothing (the
    /// next stream picks up from here).
    pub fn receive(&mut self, events: Vec<Event>) -> StoreResult<bool> {
        self.receive_as_sent(events.into_iter().map(|e| (wire::encode(&e), e)).collect())
    }

    /// [Store::receive], each event with its bytes as the server sent them:
    /// kept as they came, so a kind this app doesn't know (read as
    /// `Unknown`) is still whole when the next app folds it.
    pub fn receive_as_sent(&mut self, events: Vec<(Vec<u8>, Event)>) -> StoreResult<bool> {
        // A base by other rules, and a server sending every event from the
        // first (one on other rules than this app's, which can't send the
        // account whole in them): folded again from the start, here.
        if self.stale && events.first().is_some_and(|(_, e)| e.seq == 1) {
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
        let (known, new): (Vec<_>, Vec<_>) = events.into_iter().partition(|(_, e)| e.seq <= held);
        let known: Vec<Event> = known.into_iter().map(|(_, e)| e).collect();
        let (sent, new): (Vec<Vec<u8>>, Vec<Event>) = new.into_iter().unzip();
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
        for (event, bytes) in new.iter().zip(&sent) {
            tx.execute(
                "INSERT OR REPLACE INTO placed (seq, id, event) VALUES (?, ?, ?)",
                params![event.seq, event.id, bytes],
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

/// The events `sql` selects, one `Event` a row.
fn read(conn: &Connection, sql: &str) -> StoreResult<Vec<Event>> {
    let mut query = conn.prepare_cached(sql).map_err(storage)?;
    let rows = query
        .query_map([], |r| r.get::<_, Vec<u8>>(0))
        .map_err(storage)?;
    rows.map(|bytes| wire::decode(&bytes.map_err(storage)?).map_err(storage))
        .collect()
}

fn add_pending(tx: &rusqlite::Transaction, events: &[Event]) -> StoreResult<()> {
    for event in events {
        tx.prepare_cached("INSERT INTO pending (id, event) VALUES (?, ?)")
            .and_then(|mut insert| insert.execute(params![event.id, wire::encode(event)]))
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
