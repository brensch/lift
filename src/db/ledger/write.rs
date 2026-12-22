//! Writing accounts: which are due, and each batch's events placed, folded
//! onto their snapshots and put in the files, all in one transaction.

use super::*;

/// Accounts written in one batch at most.
const ACCOUNTS_PER_BATCH: usize = 5_000;

/// Accounts folded from the files at once within a write.
const REFOLDS_AT_ONCE: usize = 4;

/// An account whose write failed is tried again this much later, not with
/// every batch.
const FAILED_RETRY: Duration = Duration::from_secs(60);

/// An account's held events taken for a write: who, its log, the events,
/// its head and the writes waiting on it.
type Taken = (
    String,
    Arc<tokio::sync::Mutex<Log>>,
    Vec<Arc<Event>>,
    i64,
    Vec<oneshot::Sender<Vec<Event>>>,
);

impl Ledger {
    // ── Writing ──

    /// Write the accounts due (with `all`, every account holding events:
    /// shutdown, and tests), and those the memory valve picks; of those
    /// whose snapshot is by other rules, at most `refolds`, after the rest.
    pub(super) async fn write_due(&self, all: bool, refolds: usize) -> DbResult<()> {
        let _one_at_a_time = self.writing.lock().await;
        let now = Instant::now();
        let mut picked: Vec<String> = {
            let due = self.due.lock().unwrap_or_else(|e| e.into_inner());
            due.iter()
                .filter(|(_, by)| all || **by <= now)
                .map(|(user, _)| user.clone())
                .collect()
        };
        // The release valve: over budget, the accounts holding events
        // longest are written early, until it would be under again.
        let held = self.held.load(Ordering::Relaxed);
        if !all && held > self.timing.memory_budget {
            let mut oldest: Vec<(Instant, String, usize)> = Vec::new();
            let users: Vec<(String, Arc<tokio::sync::Mutex<Log>>)> = {
                let due = self.due.lock().unwrap_or_else(|e| e.into_inner());
                let users = self.users.lock().unwrap_or_else(|e| e.into_inner());
                due.keys()
                    .filter_map(|u| users.get(u).map(|l| (u.clone(), l.clone())))
                    .collect()
            };
            for (user, log) in users {
                if let Ok(log) = log.try_lock() {
                    if let Some(since) = log.since {
                        oldest.push((since, user, log.bytes));
                    }
                }
            }
            oldest.sort();
            let mut freed = 0;
            let target = held - self.timing.memory_budget * 9 / 10;
            for (_, user, bytes) in oldest {
                if freed >= target {
                    break;
                }
                freed += bytes;
                picked.push(user);
            }
            tracing::warn!(
                held_mb = held >> 20,
                "over the memory budget: writing early"
            );
        }
        picked.sort();
        picked.dedup();
        let (mut ours, mut stale) = (Vec::new(), Vec::new());
        for user in picked {
            let log = self.user(&user).await?;
            let by_these_rules = log.lock().await.snapshot_ours;
            if by_these_rules {
                ours.push(user);
            } else {
                stale.push(user);
            }
        }
        // Those left are still due: the next round has them.
        stale.truncate(refolds);
        for chunk in ours
            .chunks(ACCOUNTS_PER_BATCH)
            .chain(stale.chunks(ACCOUNTS_PER_BATCH))
        {
            self.write_batch(chunk).await?;
        }
        Ok(())
    }

    /// Write `users`' held events, each account's after its head, as one
    /// events file and one heart-rate file, with their new snapshots, then
    /// tell their devices.
    async fn write_batch(&self, users: &[String]) -> DbResult<()> {
        // Taken out of each account, in order; put back in front if the
        // write fails.
        let mut taken: Vec<Taken> = Vec::new();
        for user in users {
            let log = self.user(user).await?;
            let mut held = log.lock().await;
            let events = std::mem::take(&mut held.unacked);
            let waiters = std::mem::take(&mut held.waiters);
            held.writing.clone_from(&events);
            let freed = std::mem::take(&mut held.bytes);
            self.held.fetch_sub(freed, Ordering::Relaxed);
            held.since = None;
            let head = held.head;
            drop(held);
            self.due
                .lock()
                .unwrap_or_else(|e| e.into_inner())
                .remove(user);
            taken.push((user.clone(), log, events, head, waiters));
        }
        let result = self.write_taken(&taken).await;
        match result {
            Ok(written) => {
                for ((user, log, events, _, waiters), written) in taken.into_iter().zip(written) {
                    let Some(written) = written else {
                        // Not written (logged): held again, and tried later
                        // than the rest, so it doesn't fail every batch.
                        self.put_back(user, &log, events, waiters, Instant::now() + FAILED_RETRY)
                            .await;
                        continue;
                    };
                    let mut held = log.lock().await;
                    if let Some(last) = written.last() {
                        held.head = last.seq;
                        held.last_id = last.id.clone();
                    }
                    held.snapshot_ours = true;
                    held.writing.clear();
                    held.forget_lately();
                    for event in &events {
                        held.unacked_ids.remove(&event.id);
                        held.lately.insert(event.id.clone());
                    }
                    held.lately_at = Some(Instant::now());
                    let in_session = self.in_session(&user).await.unwrap_or(false);
                    let now = now_ms();
                    held.shown.retain(|(_, until, _)| *until > now);
                    if in_session {
                        held.show(&written, now);
                    }
                    drop(held);
                    if !written.is_empty() {
                        self.changes.notify(
                            Topic::User(user.clone()),
                            Change::Account(written.as_slice().into()),
                        );
                    }
                    for waiter in waiters {
                        let _ = waiter.send(written.clone());
                    }
                }
                Ok(())
            }
            Err(error) => {
                // Nothing written: the events go back in front, as they were.
                for (user, log, events, _, waiters) in taken {
                    self.put_back(user, &log, events, waiters, Instant::now())
                        .await;
                }
                Err(error)
            }
        }
    }

    /// Taken events not written: back in front of the account's held ones,
    /// as they were, due again at `due`.
    async fn put_back(
        &self,
        user: String,
        log: &tokio::sync::Mutex<Log>,
        events: Vec<Arc<Event>>,
        waiters: Vec<oneshot::Sender<Vec<Event>>>,
        due: Instant,
    ) {
        let mut held = log.lock().await;
        held.writing.clear();
        let later = std::mem::take(&mut held.unacked);
        let bytes: usize = events.iter().map(|e| approx_bytes(e)).sum();
        held.bytes += bytes;
        self.held.fetch_add(bytes, Ordering::Relaxed);
        held.unacked = events.into_iter().chain(later).collect();
        held.unacked_ids = held.unacked.iter().map(|e| e.id.clone()).collect();
        held.waiters.splice(0..0, waiters);
        held.since.get_or_insert(Instant::now());
        drop(held);
        self.due
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .insert(user, due);
    }

    /// The write itself: what each account's events become, in the files
    /// and its snapshot. The events placed, per account, in `taken`'s order;
    /// None for an account that couldn't be placed (its snapshot didn't
    /// read, its fold failed): left out, so one account never stops the
    /// others being written.
    async fn write_taken(&self, taken: &[Taken]) -> DbResult<Vec<Option<Vec<Event>>>> {
        // The snapshots these fold onto, and the ids kept with them, in one
        // query; accounts whose snapshot is by other rules are folded again
        // from the files (after a release changed them).
        let ids: Vec<&str> = taken.iter().map(|t| t.0.as_str()).collect();
        // Read in pieces at once: a cold snapshot is a few random page reads,
        // which the disk serves many of together but one statement asks for
        // one at a time (20k accounts in one statement: a minute).
        let mut reads = tokio::task::JoinSet::new();
        let started = Instant::now();
        for chunk in ids.chunks(ids.len().div_ceil(SNAPSHOT_READERS).max(1)) {
            let (pool, chunk) = (self.snapshot_pool.clone(), serde_json::to_string(chunk)?);
            reads.spawn(async move {
                sqlx::query_as::<_, (String, Vec<u8>, String, String)>(
                    "SELECT s.user_id, s.state, s.recent_ids, s.fold
                     FROM json_each(?) j CROSS JOIN account_snapshots s ON s.user_id = j.value",
                )
                .bind(chunk)
                .fetch_all(&pool)
                .await
            });
        }
        let mut saved: HashMap<String, (Vec<u8>, String, String)> = HashMap::new();
        while let Some(read) = reads.join_next().await {
            for (u, state, recent, fold) in read?? {
                saved.insert(u, (state, recent, fold));
            }
        }
        let read = started.elapsed();
        // Each account's base: its stored snapshot (read in `place`), an
        // empty account, or (by other rules) folded again from the files.
        let mut bases: Vec<Option<Base>> = Vec::with_capacity(taken.len());
        let mut stale = Vec::new();
        for (i, (user, _, _, head, _)) in taken.iter().enumerate() {
            bases.push(match saved.get(user) {
                Some((_, recent, fold)) if fold == schlift_core::FOLD => {
                    Some(Ok((None, serde_json::from_str(recent).unwrap_or_default())))
                }
                _ if *head == 0 => {
                    Some(Ok((Some(Account::fold_without_heart_rate([])), Vec::new())))
                }
                _ => {
                    stale.push((i, user.clone()));
                    None
                }
            });
        }
        let mut refolds = futures_util::stream::iter(stale)
            .map(|(i, user)| async move { (i, self.fold_from_files(&user).await) })
            .buffer_unordered(REFOLDS_AT_ONCE);
        while let Some((i, folded)) = refolds.next().await {
            bases[i] = Some(
                folded
                    .map(|(account, _, recent)| (Some(account), recent))
                    .map_err(|e| format!("folding from the files: {e}")),
            );
        }
        drop(refolds);
        let bases = bases
            .into_iter()
            .map(|base| base.unwrap_or_else(|| Err("no base".to_string())));
        // Places, rows and new snapshots: folding is the work, spread over
        // the cores.
        let now = now_ms();
        let mut jobs = Vec::new();
        let mut placed: Vec<Option<Placed>> = (0..taken.len()).map(|_| None).collect();
        for (i, ((user, _, events, head, _), base)) in taken.iter().zip(bases).enumerate() {
            let (base, recent) = match base {
                Ok(base) => base,
                Err(error) => {
                    tracing::error!(user_id = %user, %error, "an account couldn't be written");
                    continue;
                }
            };
            let state = saved
                .get(user)
                .filter(|(_, _, fold)| fold == schlift_core::FOLD)
                .map(|(state, _, _)| state.clone());
            jobs.push((
                i,
                Job {
                    user_id: user.clone(),
                    events: events.clone(),
                    head: *head,
                    base,
                    state,
                    recent,
                },
            ));
        }
        let parts = std::thread::available_parallelism()
            .map_or(4, |n| n.get())
            .max(1);
        let per = jobs.len().div_ceil(parts).max(1);
        let mut handles = Vec::new();
        let mut jobs = jobs.into_iter();
        loop {
            let chunk: Vec<_> = jobs.by_ref().take(per).collect();
            if chunk.is_empty() {
                break;
            }
            // Each account on its own: a fold that fails or panics (an
            // event no app makes) leaves that account out, not the batch.
            handles.push(tokio::task::spawn_blocking(move || {
                chunk
                    .into_iter()
                    .map(|(i, job)| {
                        let user = job.user_id.clone();
                        let result =
                            std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| place(job)))
                                .map_err(|_| "its fold panicked".to_string())
                                .and_then(|r| r.map_err(|e| e.to_string()));
                        (i, user, result)
                    })
                    .collect::<Vec<_>>()
            }));
        }
        for handle in handles {
            for (i, user, result) in handle.await? {
                match result {
                    Ok(p) => placed[i] = Some(p),
                    Err(error) => {
                        tracing::error!(user_id = %user, %error, "an account couldn't be written");
                    }
                }
            }
        }
        let (fold, files_from) = (started.elapsed() - read, Instant::now());
        // The files: events, and heart rate, of the whole batch.
        let mut rows: Vec<Row> = placed
            .iter()
            .flatten()
            .flat_map(|p| p.rows.iter().cloned())
            .collect();
        rows.sort_by(|a, b| (&a.user_id, a.seq).cmp(&(&b.user_id, b.seq)));
        let beats: Vec<Beats> = placed
            .iter()
            .flatten()
            .flat_map(|p| p.beats.iter().cloned())
            .collect();
        let beats = files::latest_beats(beats);
        let n = self.files_written.fetch_add(1, Ordering::Relaxed) % 1_000_000;
        let part = files::partition(now);
        let batch = part.join(format!("b-{now:013}-{n:06}.parquet"));
        let events_file = files::unused(&self.events_dir(), &batch);
        let beats_file = files::unused(&self.beats_dir(), &batch);
        let spans = files::spans(&rows);
        {
            let (events_path, beats_path) = (
                self.events_dir().join(&events_file),
                self.beats_dir().join(&beats_file),
            );
            let write_beats = !beats.is_empty();
            let write_rows = !rows.is_empty();
            tokio::task::spawn_blocking(move || -> std::io::Result<()> {
                if write_rows {
                    files::write_events(&events_path, &rows, 3)?;
                }
                if write_beats {
                    files::write_beats(&beats_path, &beats, 3)?;
                }
                Ok(())
            })
            .await??;
        }
        let (files, commit_from) = (files_from.elapsed(), Instant::now());
        // The index, the heart-rate index and the snapshots, in one go.
        let events_file = events_file.to_string_lossy().into_owned();
        let beats_file = beats_file.to_string_lossy().into_owned();
        let mut tx = self.write_pool.begin().await?;
        let index: Vec<(&str, &str, i64, i64, i64)> = spans
            .iter()
            .map(|s| {
                (
                    events_file.as_str(),
                    s.user_id.as_str(),
                    s.min_seq,
                    s.max_seq,
                    s.events,
                )
            })
            .collect();
        sqlx::query(
            "INSERT OR IGNORE INTO event_files (file, user_id, min_seq, max_seq, events)
             SELECT value ->> 0, value ->> 1, value ->> 2, value ->> 3, value ->> 4
             FROM json_each(?) WHERE EXISTS (SELECT 1 FROM users WHERE id = value ->> 1)",
        )
        .bind(serde_json::to_string(&index)?)
        .execute(&mut *tx)
        .await?;
        let users = spans.iter().map(|s| s.user_id.as_str()).collect();
        compact::mark_deleted(&mut tx, Kind::Events, &events_file, &users).await?;
        let beat_index: Vec<(&str, &str, &str)> = placed
            .iter()
            .flatten()
            .flat_map(|p| {
                p.beats.iter().map(|b| {
                    (
                        b.user_id.as_str(),
                        b.workout_id.as_str(),
                        beats_file.as_str(),
                    )
                })
            })
            .collect();
        if !beat_index.is_empty() {
            sqlx::query(
                "INSERT OR REPLACE INTO heart_rate_files (user_id, workout_id, file)
                 SELECT value ->> 0, value ->> 1, value ->> 2 FROM json_each(?)
                 WHERE EXISTS (SELECT 1 FROM users WHERE id = value ->> 0)",
            )
            .bind(serde_json::to_string(&beat_index)?)
            .execute(&mut *tx)
            .await?;
            let users = beat_index.iter().map(|(user, _, _)| *user).collect();
            compact::mark_deleted(&mut tx, Kind::Beats, &beats_file, &users).await?;
        }
        let unix = now_unix();
        for p in placed.iter().flatten() {
            if p.events.is_empty() {
                continue;
            }
            sqlx::query(
                "INSERT INTO account_snapshots
                     (user_id, seq, fold, state, recent_ids, updated_at, active_workout, last_id)
                 SELECT ?1, ?2, ?3, ?4, ?5, ?6, ?7, coalesce(?5 ->> '$[#-1]', '')
                 WHERE EXISTS (SELECT 1 FROM users WHERE id = ?1)
                 ON CONFLICT (user_id) DO UPDATE SET
                     active_workout = excluded.active_workout, last_id = excluded.last_id,
                     seq = excluded.seq, fold = excluded.fold, state = excluded.state,
                     recent_ids = excluded.recent_ids, updated_at = excluded.updated_at",
            )
            .bind(&p.user_id)
            .bind(p.head)
            .bind(schlift_core::FOLD)
            .bind(&p.snapshot)
            .bind(&p.recent)
            .bind(unix)
            .bind(&p.active)
            .execute(&mut *tx)
            .await?;
        }
        tx.commit().await?;
        if started.elapsed() > self.timing.batch_every {
            // Slower than batches come: say where the time went.
            tracing::warn!(
                accounts = taken.len(),
                read_ms = read.as_millis() as u64,
                fold_ms = fold.as_millis() as u64,
                files_ms = files.as_millis() as u64,
                commit_ms = commit_from.elapsed().as_millis() as u64,
                "a write took longer than the batch interval"
            );
        }
        Ok(placed.into_iter().map(|p| p.map(|p| p.events)).collect())
    }

    /// Whether the account is in a session, or ended one still on show:
    /// its written workouts are kept for partners who appear later.
    async fn in_session(&self, user_id: &str) -> DbResult<bool> {
        Ok(sqlx::query_scalar(
            "SELECT EXISTS (SELECT 1 FROM session_members
             WHERE user_id = ? AND (left_at_ms = 0 OR ended_at_ms > ?))",
        )
        .bind(user_id)
        .bind(now_ms() - SHOWN_FOR_MS)
        .fetch_one(&self.read_pool)
        .await?)
    }

    /// Write every account holding events now: tests, and the demo seed.
    #[cfg(any(test, feature = "test-auth"))]
    pub async fn flush(&self) -> DbResult<()> {
        self.write_due(true, usize::MAX).await
    }

    /// What a stopping server writes: what is due now (workouts ended,
    /// writes waited on, quiet ones), not workouts under way, which their
    /// phones hold and send again.
    pub async fn shut_down(&self) -> DbResult<()> {
        self.write_due(false, usize::MAX).await
    }
}

/// The heart rate an event brings, as the heart-rate files hold it: a
/// workout's readings once it has ended, or imported workouts' own.
pub(super) fn beats_of(user_id: &str, event: &Event) -> Vec<Beats> {
    let beats = |workout_id: &str, samples: &[schlift_core::pb::WorkoutHeartRatePoint]| Beats {
        user_id: user_id.to_string(),
        workout_id: workout_id.to_string(),
        start_ms: samples.first().map_or(0, |s| s.sampled_at_ms),
        t_ms: samples.iter().map(|s| s.sampled_at_ms).collect(),
        bpm: samples.iter().map(|s| s.bpm.round() as u16).collect(),
    };
    match &event.fact {
        Fact::HeartRateRecorded(h) => h
            .samples()
            .map(|samples| beats(&h.workout_id, &samples))
            .into_iter()
            .collect(),
        Fact::HistoryImported(imported) => imported
            .workouts
            .iter()
            .filter(|w| !w.heart_rate.is_empty())
            .filter_map(|w| Some(beats(&w.workout.as_ref()?.id, &w.heart_rate)))
            .collect(),
        _ => Vec::new(),
    }
}

/// One account's write, worked out off the async threads.
struct Placed {
    user_id: String,
    head: i64,
    events: Vec<Event>,
    rows: Vec<Row>,
    beats: Vec<Beats>,
    snapshot: Vec<u8>,
    recent: String,
    /// The workout under way once these are folded (or empty).
    active: String,
}

/// An account's base to fold onto (folded already, or None for its stored
/// snapshot) and its latest ids; or why there is none.
type Base = Result<(Option<Account>, Vec<String>), String>;

/// One account's write to work out: its held events, its head, its base
/// (folded already, or its stored snapshot's bytes) and its latest ids.
struct Job {
    user_id: String,
    events: Vec<Arc<Event>>,
    head: i64,
    base: Option<Account>,
    state: Option<Vec<u8>>,
    recent: Vec<String>,
}

/// Give an account's held events their places after `head`, fold them onto
/// its snapshot (stored bytes, or a base folded from the files), and lay
/// out its rows and heart rate.
fn place(
    Job {
        user_id,
        events,
        head,
        base,
        state,
        mut recent,
    }: Job,
) -> DbResult<Placed> {
    let mut account = match (base, state) {
        (Some(account), _) => account,
        (None, Some(state)) => schlift_core::snapshot::restore(&state)
            .map(|(a, _)| a)
            .map_err(|e| format!("{user_id}'s snapshot: {e}"))?,
        (None, None) => Account::fold_without_heart_rate([]),
    };
    let mut seq = head;
    let mut placed = Vec::with_capacity(events.len());
    let mut rows = Vec::with_capacity(events.len());
    let mut beats = Vec::new();
    for event in &events {
        seq += 1;
        let mut event = (**event).clone();
        event.seq = seq;
        beats.extend(beats_of(&user_id, &event));
        if !is_heart_rate(&event) {
            account.replay(&event);
        }
        let bytes = encoded(&event);
        rows.push(Row {
            user_id: user_id.clone(),
            seq,
            id: event.id.clone(),
            at_ms: event.at_ms,
            kind: event.fact.name().to_string(),
            workout_id: event.workout_id().unwrap_or_default().to_string(),
            heart_rate: is_heart_rate(&event),
            event: bytes,
        });
        recent.push(event.id.clone());
        placed.push(event);
    }
    let recent = recent.split_off(recent.len().saturating_sub(RECENT_IDS));
    let snapshot = schlift_core::snapshot::snapshot(&account, seq);
    Ok(Placed {
        active: account.active_workout_id.clone(),
        user_id,
        head: seq,
        events: placed,
        rows,
        beats,
        snapshot,
        recent: serde_json::to_string(&recent)?,
    })
}
