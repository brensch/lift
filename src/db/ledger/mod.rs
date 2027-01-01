//! The ledger: every account's events and its snapshot, kept so that a
//! push costs a few memory writes, a read costs one snapshot read, and
//! nothing in normal running reads the event files.
//!
//! - **The phone is the storage until a workout ends.** It holds every
//!   event it records until it hears it back placed (its ack), and sends
//!   what it holds again on every new stream. The server holds an account's
//!   unacked events in memory, and only those: no folded account.
//! - **Partners see each event at once** (`Change::Live`), unplaced.
//! - **An account is written when its workout ends** (or a write outside a
//!   workout goes quiet, or for a write no phone holds at once, or when
//!   memory runs short): its events get their places, go into the events
//!   file of that batch (one Parquet file for every account written
//!   together, every couple of seconds), its heart rate into the batch's
//!   heart-rate file, and its new snapshot (the old one with the events
//!   folded on) into `account_snapshots`, all synced, in one go; then the
//!   devices hear the events placed (`Change::Account`), which is their
//!   ack, and the events leave memory. So a snapshot always holds every
//!   event written: an account's head is its snapshot's seq.
//! - **A read** (the website, an assistant) folds the snapshot and the
//!   events in memory, answers, and drops it: the set done a moment ago is
//!   in it.
//! - **After a restart** the server holds snapshots only; the phones send
//!   what they hold again.
//! - **The event files are read** only to fold an account again after a
//!   release changes the rules (its snapshot is by other ones), for an app
//!   folding by other rules catching up (`events_after`), for an import
//!   resent whole, by compaction (`compact`), and for a session partner's
//!   workout under way that memory no longer holds from its start
//!   (`workout_events`): one written before the restart, or written in
//!   pieces while it went on. Heart-rate files are read for a workout's
//!   heart rate, which a phone asks for.
//! - **Every read of a file is under a lease** (`files::lease`): the index
//!   query and the files it names are one state of the index, and none of
//!   them is deleted while the read holds them, whatever compaction does
//!   meanwhile.
//!
//! A file never changes once written. Compaction writes new ones, points
//! the index at them, and deletes the old once no lease holds them.
//! Deleting an account removes its index rows and snapshot at once; its
//! rows leave the shared files when compaction next rewrites them
//! (`purge_files`).

pub mod cli;
pub mod compact;
pub mod files;
mod log;
mod read;
pub mod small_muscles;
mod startup;
#[cfg(test)]
mod tests;
mod write;

use std::collections::{HashMap, HashSet};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, AtomicUsize, Ordering};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

use futures_util::StreamExt;
use schlift_core::account::Account;
use schlift_core::events::{wire, Event, Fact};
use schlift_core::session::{shared_with_partners, SHOWN_FOR_MS};
use sqlx::{Pool, Sqlite};
use tokio::sync::{oneshot, Notify};

use super::changes::Changes;
use super::reader::Reader;
use super::{Change, DbResult, Topic};
use crate::time::{now_ms, now_unix};
use files::{Beats, Kind, Leases, Row};
use log::Log;

/// The ledger's timings and memory, from the environment.
#[derive(Clone, Copy, Debug)]
pub struct Timing {
    /// How often accounts due a write are written, together.
    pub batch_every: Duration,
    /// A workout with nothing new for this long is written as it is
    /// (walked off from, or the app killed).
    pub abandoned: Duration,
    /// A write outside a workout (a setting, the program) waits this long
    /// for more before it is written.
    pub quiet: Duration,
    /// Past this many bytes of events held, the workouts held longest are
    /// written early (and acked) until under it again.
    pub memory_budget: usize,
}

impl Timing {
    pub fn from_env() -> Self {
        let ms = |name: &str, default: u64| {
            Duration::from_millis(
                std::env::var(name)
                    .ok()
                    .and_then(|v| v.parse().ok())
                    .unwrap_or(default),
            )
        };
        let test = cfg!(test);
        Self {
            batch_every: ms("LEDGER_BATCH_MS", if test { 10 } else { 2_000 }),
            // In tests a workout is written soon after its last event, as
            // the tests of streams expect events placed as they go; the
            // ledger's own tests hold them with `Timing` of their own.
            abandoned: ms("LEDGER_ABANDONED_MS", if test { 100 } else { 30 * 60_000 }),
            quiet: ms("LEDGER_QUIET_MS", if test { 50 } else { 90_000 }),
            memory_budget: std::env::var("LEDGER_MEMORY_MB")
                .ok()
                .and_then(|v| v.parse::<usize>().ok())
                .unwrap_or(8_192)
                << 20,
        }
    }
}

/// The ids of snapshot events kept with it: those a phone that lost its ack
/// is told are placed.
const RECENT_IDS: usize = 2_000;

/// Statements a batch's snapshot reads are split across, at once, on their
/// own connections (`Ledger::snapshot_pool`): a cold snapshot is a few
/// random page reads, and the disk serves many more at once than the
/// read pool's sixteen ask for.
const SNAPSHOT_READERS: usize = 64;

/// Accounts folded again from the files in one round of writing, after a
/// release changed the rules: the rest wait for the next round, so the
/// accounts that need no such fold are acked meanwhile.
const REFOLDS_A_ROUND: usize = if cfg!(test) { 2 } else { 64 };

/// An account holding more than this is written at the next batch, under
/// way or not: one account can't fill the server's memory however it
/// pushes (a long workout's events are a few hundred KB).
const MAX_HELD_BYTES_PER_ACCOUNT: usize = 32 << 20;
const MAX_HELD_EVENTS_PER_ACCOUNT: usize = 20_000;

/// Sets planned by the held events of one account past this are refused:
/// folding a workout costs with the sets it holds, on the server and on
/// every partner's phone (a real workout plans a few dozen). Room for a
/// phone that trained a year before it synced: StrongLifts, the program a
/// new account starts on, plans 15 working sets a session, some 2,400 a
/// year at three a week.
const MAX_PLANNED_SETS_HELD: usize = 5_000;

/// An event recorded longer ago than this may have been written any time
/// since (an export brought in again): looked for among every id the
/// account holds, not only its latest. Longer than any workout, so phones
/// sending theirs again after a restart cost no such look.
pub const LONG_AGO_MS: i64 = 12 * 3_600_000;

pub struct Ledger {
    /// The files, read only under a lease (`files::lease`): compaction
    /// deletes the files it replaced once no read holds them.
    leases: Leases,
    read_pool: Pool<Sqlite>,
    /// Where an account is, read as it loads (`Ledger::load`).
    reader: Arc<Reader>,
    /// Snapshots read whole (`Ledger::read_account`), off the async
    /// threads: apart from `reader`, so a slow disk under one never holds
    /// up a small read made on them.
    snapshots: Arc<Reader>,
    /// A batch's snapshot reads, apart from every other read.
    snapshot_pool: Pool<Sqlite>,
    write_pool: Pool<Sqlite>,
    changes: Arc<Changes>,
    timing: Timing,
    users: Mutex<HashMap<String, Arc<tokio::sync::Mutex<Log>>>>,
    /// Accounts holding unacked events, and when each is due a write.
    due: Mutex<HashMap<String, Instant>>,
    /// Bytes of events held across accounts, roughly.
    held: AtomicUsize,
    wake: Arc<Notify>,
    /// One write at a time: each assigns places from the heads the last left.
    writing: tokio::sync::Mutex<()>,
    files_written: AtomicU64,
    /// Files the index doesn't name were left at start (`reconcile`): they
    /// may hold a deleted account's events, so who was deleted is kept.
    unnamed_left: std::sync::atomic::AtomicBool,
    /// Set in tests to stand for a process that died: nothing more writes.
    stopped: std::sync::atomic::AtomicBool,
}

fn encoded(event: &Event) -> Vec<u8> {
    wire::encode(event)
}

fn is_heart_rate(event: &Event) -> bool {
    matches!(event.fact, Fact::HeartRateRecorded(_))
}

fn approx_bytes(event: &Event) -> usize {
    // What the event holds, as its encoding (a phone chose its strings and
    // lists: a guess by kind let a few huge events count as small ones),
    // and at least the guess by kind: held in memory, an event takes more
    // than its bytes.
    let floor = match &event.fact {
        Fact::HeartRateRecorded(h) => 128 + 4 * h.gaps_ms.len(),
        Fact::WorkoutStarted(_) => 8_192,
        _ => 384,
    };
    prost::Message::encoded_len(&event.to_message()).max(floor)
}

/// The sets a held event plans: a workout's start and its added lifts,
/// and the set count an adjust asks for.
fn planned_sets(event: &Event) -> usize {
    let sets = |decisions: &[schlift_core::pb::ExerciseDecision]| {
        decisions
            .iter()
            .map(|d| usize::try_from(d.sets).unwrap_or(0))
            .sum::<usize>()
    };
    match &event.fact {
        Fact::WorkoutStarted(started) => sets(&started.decisions),
        Fact::ExercisesAdded(added) => sets(&added.decisions),
        Fact::ExerciseAdjusted(adjusted) => usize::try_from(adjusted.sets).unwrap_or(0),
        _ => 0,
    }
}

/// A push the ledger refuses: what the caller is told.
#[derive(Debug)]
pub struct Refused(pub &'static str);

impl std::fmt::Display for Refused {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(self.0)
    }
}

impl std::error::Error for Refused {}

impl Ledger {
    /// The ledger over `data_dir`, its events moved to 1.0 if they aren't
    /// yet, and its index reconciled with the files there.
    pub(super) async fn open(
        data_dir: &Path,
        read_pool: Pool<Sqlite>,
        reader: Arc<Reader>,
        write_pool: Pool<Sqlite>,
        changes: Arc<Changes>,
        timing: Timing,
    ) -> DbResult<Arc<Self>> {
        let leases = Leases::new(data_dir);
        std::fs::create_dir_all(leases.dir(Kind::Events))?;
        std::fs::create_dir_all(leases.dir(Kind::Beats))?;
        let snapshot_pool = sqlx::sqlite::SqlitePoolOptions::new()
            .max_connections(SNAPSHOT_READERS as u32)
            .min_connections(0)
            .idle_timeout(Duration::from_secs(60))
            .connect_lazy_with((*read_pool.connect_options()).clone().read_only(true));
        let snapshots = Reader::open(
            read_pool.connect_options().get_filename(),
            std::thread::available_parallelism().map_or(4, |n| n.get()),
        )?;
        let ledger = Arc::new(Self {
            leases,
            snapshots: Arc::new(snapshots),
            snapshot_pool,
            read_pool,
            reader,
            write_pool,
            changes,
            timing,
            users: Mutex::new(HashMap::new()),
            due: Mutex::new(HashMap::new()),
            held: AtomicUsize::new(0),
            wake: Arc::new(Notify::new()),
            writing: tokio::sync::Mutex::new(()),
            files_written: AtomicU64::new(0),
            unnamed_left: Default::default(),
            stopped: Default::default(),
        });
        ledger.rewrite().await?;
        ledger.reconcile().await?;
        Ok(ledger)
    }

    /// Where events files are written and listed; read through a lease.
    fn events_dir(&self) -> PathBuf {
        self.leases.dir(Kind::Events)
    }

    /// Where heart-rate files are written and listed; read through a lease.
    fn beats_dir(&self) -> PathBuf {
        self.leases.dir(Kind::Beats)
    }

    /// Write what is due every `batch_every`, or when woken, for as long as
    /// the ledger lives; drop accounts not in use from memory; compact.
    pub fn run(self: &Arc<Self>) {
        let ledger = Arc::downgrade(self);
        let every = self.timing.batch_every;
        tokio::spawn(async move {
            let mut swept = Instant::now();
            let mut dropped: Option<Instant> = None;
            // At a fixed rate: a write that took a while is followed by the
            // next at once, not by a whole interval more (an end would wait
            // up to twice the interval for its ack).
            let mut tick = tokio::time::interval(every);
            tick.set_missed_tick_behavior(tokio::time::MissedTickBehavior::Delay);
            loop {
                let Some(this) = ledger.upgrade() else { return };
                let wake = this.wake.clone();
                drop(this);
                tokio::select! {
                    _ = tick.tick() => {}
                    _ = wake.notified() => {}
                }
                let Some(this) = ledger.upgrade() else { return };
                if this.stopped.load(Ordering::Relaxed) {
                    return;
                }
                if let Err(error) = this.write_due(false, REFOLDS_A_ROUND).await {
                    tracing::error!(%error, "writing accounts; kept for the next try");
                    tokio::time::sleep(Duration::from_millis(500)).await;
                }
                if swept.elapsed() > Duration::from_secs(60) {
                    this.sweep();
                    swept = Instant::now();
                }
                if dropped.is_none_or(|at| at.elapsed() > Duration::from_secs(3_600)) {
                    this.drop_retired().await;
                    dropped = Some(Instant::now());
                }
            }
        });
        compact::run(self);
    }

    // ── Accounts in memory ──

    async fn user(&self, user_id: &str) -> DbResult<Arc<tokio::sync::Mutex<Log>>> {
        let log = {
            let mut users = self.users.lock().unwrap_or_else(|e| e.into_inner());
            users.entry(user_id.to_string()).or_default().clone()
        };
        {
            let mut held = log.lock().await;
            if !held.loaded {
                self.load(user_id, &mut held).await?;
                held.loaded = true;
            }
            held.last_used = Some(Instant::now());
        }
        Ok(log)
    }

    /// An account into memory: whether it exists, and where its snapshot
    /// is (its head), in one query. Nothing else is read.
    async fn load(&self, user_id: &str, log: &mut Log) -> DbResult<()> {
        type Loaded = (
            bool,
            Option<i64>,
            Option<String>,
            Option<bool>,
            Option<String>,
        );
        let (exists, seq, last_id, ours, active): Loaded = self.reader.read(|c| {
            c.prepare_cached(
                // The snapshot's row found once, not once a column; NULLs
                // without one.
                "SELECT EXISTS (SELECT 1 FROM users WHERE id = ?1),
                        s.seq, s.last_id, s.fold = ?2, s.active_workout
                   FROM (SELECT 1) LEFT JOIN account_snapshots s ON s.user_id = ?1",
            )?
            .query_row((user_id, schlift_core::FOLD), |r| {
                Ok((r.get(0)?, r.get(1)?, r.get(2)?, r.get(3)?, r.get(4)?))
            })
        })?;
        log.exists = exists;
        log.head = seq.unwrap_or(0);
        log.last_id = last_id.unwrap_or_default();
        log.snapshot_ours = ours.unwrap_or(true);
        log.active = active.unwrap_or_default();
        if seq.is_none() {
            // No snapshot, but events written (one lost, or never made):
            // the head is the files', and the account is folded from them.
            let head = self.head_in_files(user_id).await?;
            if head > 0 {
                log.head = head;
                log.snapshot_ours = false;
            }
        }
        Ok(())
    }

    /// Drop accounts from memory that hold nothing unacked and haven't been
    /// used for a while: what's left of them is a few bytes and a snapshot.
    fn sweep(&self) {
        let idle = Duration::from_secs(600);
        let mut users = self.users.lock().unwrap_or_else(|e| e.into_inner());
        users.retain(|_, log| match log.try_lock() {
            Ok(mut held) => {
                held.forget_lately();
                held.held().next().is_some()
                    || !held.shown.is_empty()
                    || held.last_used.is_some_and(|used| used.elapsed() < idle)
            }
            Err(_) => true,
        });
    }

    /// Nothing more writes, as if the process died.
    #[cfg(test)]
    pub fn stop_writing(&self) {
        self.stopped.store(true, Ordering::Relaxed);
    }

    /// Forget a deleted account: nothing of it stays in memory.
    pub fn forget(&self, user_id: &str) {
        self.users
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .remove(user_id);
        self.due
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .remove(user_id);
    }

    // ── Pushing ──

    /// A device's events: those the account doesn't hold yet (by id: a
    /// device resends until it hears back; with `check_written`, also
    /// against the snapshot's ids, for a stream's first push, which may
    /// resend what was written while it was away). Returns them, unplaced,
    /// for the account's session partners; they are written with the
    /// account, as `due` says.
    pub async fn buffer(
        &self,
        user_id: &str,
        events: Vec<Event>,
        check_written: bool,
    ) -> DbResult<Vec<Arc<Event>>> {
        self.take(user_id, events, None, check_written).await
    }

    /// Events no phone holds (an assistant's write, a change sent, a
    /// seed): written now, and returned placed.
    pub async fn push_now(&self, user_id: &str, events: Vec<Event>) -> DbResult<Vec<Event>> {
        let (done, placed) = oneshot::channel();
        let taken = self.take(user_id, events, Some(done), true).await?;
        if taken.is_empty() {
            return Ok(Vec::new());
        }
        self.wake.notify_one();
        Ok(placed
            .await
            .map_err(|_| "the ledger stopped before writing it")?)
    }

    async fn take(
        &self,
        user_id: &str,
        events: Vec<Event>,
        done: Option<oneshot::Sender<Vec<Event>>>,
        check_written: bool,
    ) -> DbResult<Vec<Arc<Event>>> {
        let log = self.user(user_id).await?;
        let mut log = log.lock().await;
        if !log.exists {
            // Looked again: it may have been made since it was loaded.
            log.exists = sqlx::query_scalar("SELECT EXISTS (SELECT 1 FROM users WHERE id = ?)")
                .bind(user_id)
                .fetch_one(&self.read_pool)
                .await?;
            if !log.exists {
                return Err(format!("no account {user_id}").into());
            }
        }
        let written: HashSet<String> = if check_written && log.head > 0 {
            let ids: Vec<&str> = events.iter().map(|e| e.id.as_str()).collect();
            let long_ago = now_ms() - LONG_AGO_MS;
            // Larger than the ids a snapshot keeps, or from before them.
            let any = events.len() > RECENT_IDS / 2 || events.iter().any(|e| e.at_ms < long_ago);
            self.written(user_id, &ids, any).await?
        } else {
            HashSet::new()
        };
        let new = || {
            events
                .iter()
                .filter(|e| !log.has(&e.id) && !written.contains(&e.id))
        };
        let planned: usize = log
            .unacked
            .iter()
            .map(|e| planned_sets(e))
            .chain(new().map(planned_sets))
            .sum();
        if planned > MAX_PLANNED_SETS_HELD {
            return Err(Box::new(Refused(
                "more sets planned than any workout holds",
            )));
        }
        let mut taken = Vec::new();
        let mut ended = false;
        for mut event in events {
            if log.has(&event.id) || written.contains(&event.id) {
                continue;
            }
            event.seq = 0;
            match &event.fact {
                Fact::WorkoutStarted(_) => log.active = event.id.clone(),
                Fact::WorkoutEnded(_) | Fact::WorkoutDiscarded(_) => {
                    if event.workout_id() == Some(log.active.as_str()) {
                        log.active.clear();
                    }
                    ended = true;
                }
                _ => {}
            }
            let event = Arc::new(event);
            let bytes = approx_bytes(&event);
            log.bytes += bytes;
            self.held.fetch_add(bytes, Ordering::Relaxed);
            log.unacked_ids.insert(event.id.clone());
            log.unacked.push(event.clone());
            taken.push(event);
        }
        if let Some(done) = done {
            log.waiters.push(done);
        }
        if taken.is_empty() && log.waiters.is_empty() {
            return Ok(taken);
        }
        let now = Instant::now();
        log.since.get_or_insert(now);
        // Waited on (no phone holds it): written now. A workout's end: with
        // the next batch, so the ends of a busy minute share their files
        // rather than each making its own.
        let urgent = !log.waiters.is_empty();
        let too_much = log.bytes > MAX_HELD_BYTES_PER_ACCOUNT
            || log.unacked.len() > MAX_HELD_EVENTS_PER_ACCOUNT;
        let write_by = if urgent || ended || too_much {
            now
        } else if !log.active.is_empty() {
            now + self.timing.abandoned
        } else {
            now + self.timing.quiet
        };
        drop(log);
        // A deadline slides with each event (written once quiet, or once a
        // workout is abandoned); one due now stays due now.
        let mut due = self.due.lock().unwrap_or_else(|e| e.into_inner());
        let by = due.entry(user_id.to_string()).or_insert(write_by);
        *by = if write_by <= now || *by <= now {
            (*by).min(write_by)
        } else {
            write_by
        };
        drop(due);
        if urgent {
            self.wake.notify_one();
        }
        Ok(taken)
    }
}
