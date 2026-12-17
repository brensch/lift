//! What a start does before anything is read or written: events moved to
//! new shapes, once, and the files made to agree with the index.

use std::collections::BTreeSet;

use super::files::Lease;
use super::write::beats_of;
use super::*;

/// What an unnamed file holds that the files the index names don't, or why
/// that can't be told.
type Lacking = std::io::Result<usize>;

/// An account moved to 1.0: its id, seq, snapshot, latest ids and workout
/// under way.
type Moved = (String, i64, Vec<u8>, String, String);

/// The move to 1.0 worked out: each new file and what it holds, each
/// account's snapshot, and how many events moved.
type Rewritten = (Vec<(String, Vec<files::Span>)>, Vec<Moved>, usize);

impl Ledger {
    // ── The index and the files ──

    /// Deletes the files the index doesn't name, each once everything in it
    /// is in those it does name: a merge's inputs, a rewrite's old files,
    /// or a batch that never committed and whose events were sent again.
    /// One holding anything more stays where it is, unread, with an error
    /// logged at each start until what it holds is written again: the
    /// database may be older than its files, and that the only copy.
    /// Nothing is read when the index names every file. Half written files
    /// go.
    pub(super) async fn reconcile(&self) -> DbResult<()> {
        let mut left = false;
        for kind in [Kind::Events, Kind::Beats] {
            let dir = self.leases.dir(kind);
            let unnamed = self.unnamed(kind).await?;
            let mut covered = Vec::new();
            if !unnamed.is_empty() {
                let files = self.leases.lease_current(kind, &unnamed).await?;
                let names: Vec<String> =
                    files.files().iter().map(|f| f.name().to_string()).collect();
                let lacking = match kind {
                    Kind::Events => self.events_lacking(files).await?,
                    Kind::Beats => self.beats_lacking(files).await?,
                };
                for (name, lacking) in names.into_iter().zip(lacking) {
                    let path = dir.join(&name);
                    let file = path.display();
                    match lacking {
                        Ok(0) => covered.push(path),
                        Ok(lacking) => {
                            left = true;
                            tracing::error!(%file, lacking, "a file the index doesn't name holds events the index lacks: left as it is");
                        }
                        Err(error) => {
                            left = true;
                            tracing::error!(%file, %error, "a file the index doesn't name couldn't be checked: left as it is");
                        }
                    }
                }
            }
            if !covered.is_empty() {
                tracing::info!(
                    files = covered.len(),
                    ?kind,
                    "deleting files whose events are in the files the index names"
                );
            }
            tokio::task::spawn_blocking(move || -> std::io::Result<()> {
                for path in covered {
                    std::fs::remove_file(path)?;
                }
                files::tidy(&dir)
            })
            .await??;
        }
        self.unnamed_left.store(left, Ordering::Relaxed);
        Ok(())
    }

    /// The files in `kind`'s folder the index doesn't name.
    async fn unnamed(&self, kind: Kind) -> DbResult<Vec<String>> {
        let named: HashSet<String> = sqlx::query_scalar(match kind {
            Kind::Events => "SELECT DISTINCT file FROM event_files",
            Kind::Beats => "SELECT DISTINCT file FROM heart_rate_files",
        })
        .fetch_all(&self.read_pool)
        .await?
        .into_iter()
        .collect();
        let dir = self.leases.dir(kind);
        let mut listed = tokio::task::spawn_blocking(move || files::list(&dir)).await??;
        listed.retain(|file| !named.contains(file));
        Ok(listed)
    }

    /// How many events each of `unnamed` holds that the files the index
    /// names don't, by account and id; or why it can't be told. A deleted
    /// account's are to be erased, so they count for nothing.
    pub(super) async fn events_lacking(&self, unnamed: Lease) -> DbResult<Vec<Lacking>> {
        let purged = compact::purged(self).await?;
        let held: Vec<std::io::Result<Vec<(String, String)>>> =
            tokio::task::spawn_blocking(move || {
                unnamed
                    .files()
                    .iter()
                    .map(|file| {
                        let mut ids = files::event_ids(file, None)?;
                        ids.retain(|(user, _)| !purged.contains(user));
                        Ok(ids)
                    })
                    .collect()
            })
            .await?;
        let mut lacking: HashMap<String, HashSet<String>> = HashMap::new();
        for (user, id) in held.iter().flatten().flatten() {
            match lacking.get_mut(user) {
                Some(ids) => {
                    ids.insert(id.clone());
                }
                None => {
                    lacking.insert(user.clone(), HashSet::from([id.clone()]));
                }
            }
        }
        let users: Vec<&String> = lacking.keys().collect();
        let named: Vec<(String, String)> = sqlx::query_as(
            "SELECT file, user_id FROM event_files
             WHERE user_id IN (SELECT value FROM json_each(?))",
        )
        .bind(serde_json::to_string(&users)?)
        .fetch_all(&self.read_pool)
        .await?;
        let mut by_file: HashMap<String, BTreeSet<String>> = HashMap::new();
        for (file, user) in named {
            by_file.entry(file).or_default().insert(user);
        }
        let names: Vec<String> = by_file.keys().cloned().collect();
        // Those there: a database older than its files names some that
        // compaction has since replaced.
        let named = self.leases.lease_current(Kind::Events, &names).await?;
        let lacking = tokio::task::spawn_blocking(move || {
            for file in named.files() {
                let there = files::event_ids(file, by_file.get(file.name()));
                let there = there.unwrap_or_else(|error| {
                    tracing::warn!(file = file.name(), %error, "reading a file the index names");
                    Vec::new()
                });
                for (user, id) in there {
                    if let Some(ids) = lacking.get_mut(&user) {
                        ids.remove(&id);
                    }
                }
            }
            lacking
        })
        .await?;
        let lacks =
            |(user, id): &&(String, String)| lacking.get(user).is_some_and(|ids| ids.contains(id));
        Ok(held
            .into_iter()
            .map(|ids| ids.map(|ids| ids.iter().filter(lacks).count()))
            .collect())
    }

    /// How many workouts' heart rate each of `unnamed` holds that isn't in
    /// the files the index names: the same row, or the event it was
    /// recorded by (readings since recorded again are in no other
    /// heart-rate file); or why it can't be told.
    async fn beats_lacking(&self, unnamed: Lease) -> DbResult<Vec<Lacking>> {
        let purged = compact::purged(self).await?;
        let held: Vec<std::io::Result<Vec<Beats>>> = tokio::task::spawn_blocking(move || {
            unnamed
                .files()
                .iter()
                .map(|file| files::read_all_beats(file, None))
                .collect()
        })
        .await?;
        let mut lacking = Vec::with_capacity(held.len());
        for rows in held {
            let rows = match rows {
                Ok(rows) => rows,
                Err(error) => {
                    lacking.push(Err(error));
                    continue;
                }
            };
            let mut lacks = 0;
            for row in rows.iter().filter(|r| !purged.contains(&r.user_id)) {
                if !self.beats_named(row).await {
                    lacks += 1;
                }
            }
            lacking.push(Ok(lacks));
        }
        Ok(lacking)
    }

    /// Whether the files the index names hold these readings. One that
    /// can't be read holds nothing.
    async fn beats_named(&self, row: &Beats) -> bool {
        let (user, workout) = (&row.user_id, &row.workout_id);
        if let Ok(Some(named)) = self.heart_rate(user, workout).await {
            if named == *row {
                return true;
            }
        }
        let events = self.read_user(user, 0, true).await.unwrap_or_default();
        events
            .iter()
            .filter(|e| e.event.contains(workout.as_str()))
            .filter_map(|e| serde_json::from_str::<Event>(&e.event).ok())
            .any(|event| beats_of(user, &event).contains(row))
    }

    /// A move of every account's events to new shapes
    /// (`schlift_core::rewrite`, named in `ledger_rewrites`), once: every
    /// account's events, read from the files the index names, are written
    /// again in the core's shapes (numbered from 1) as new files, and in one
    /// transaction the index points at those, each account's snapshot is
    /// folded from them, and the move is marked done. `reconcile` then
    /// deletes the old files. A crash before the commit leaves the old index
    /// whole, and the move runs again. Heart-rate files are already
    /// in ms and stay as they are.
    pub(super) async fn rewrite(&self) -> DbResult<()> {
        let pending: Option<String> = sqlx::query_scalar(
            "SELECT name FROM ledger_rewrites WHERE done_at = 0 ORDER BY name LIMIT 1",
        )
        .fetch_optional(&self.read_pool)
        .await?;
        let Some(name) = pending else {
            return Ok(());
        };
        let query = sqlx::query_as::<_, (String, String, i64, i64)>(
            "SELECT file, user_id, min_seq, max_seq FROM event_files",
        )
        .fetch_all(&self.read_pool);
        let (lease, spans) = self
            .leases
            .lease(
                Kind::Events,
                async { Ok(query.await?) },
                |spans: &Vec<(String, String, i64, i64)>| {
                    spans.iter().map(|(f, _, _, _)| f.clone()).collect()
                },
            )
            .await?;
        let dir = self.events_dir();
        // Each move's files in a folder of its own, beside any there: a
        // crashed try's, or those of a database newer than this one, which
        // `reconcile` sees to.
        let out = format!("rewrite/{name}");
        let (index, snapshots, events) =
            tokio::task::spawn_blocking(move || -> DbResult<Rewritten> {
                // What the index names of each account: its seqs, from the
                // files that hold them.
                let mut by_file: HashMap<String, Vec<(String, i64, i64)>> = HashMap::new();
                for (file, user, min, max) in spans {
                    by_file.entry(file).or_default().push((user, min, max));
                }
                let mut stored: HashMap<String, std::collections::BTreeMap<i64, String>> =
                    HashMap::new();
                for file in lease.files() {
                    let named = &by_file[file.name()];
                    for (user, seq, json) in files::read_stored(file)? {
                        if named
                            .iter()
                            .any(|(u, min, max)| *u == user && (*min..=*max).contains(&seq))
                        {
                            stored.entry(user).or_default().insert(seq, json);
                        }
                    }
                }
                let mut users: Vec<String> = stored.keys().cloned().collect();
                users.sort();
                let mut rows = Vec::new();
                let mut snapshots = Vec::new();
                for user_id in users {
                    let values: Vec<serde_json::Value> = stored[&user_id]
                        .values()
                        .filter_map(|json| serde_json::from_str(json).ok())
                        .collect();
                    let moved = schlift_core::rewrite::account(&values);
                    let mut folded = Account::fold_without_heart_rate([]);
                    for event in &moved {
                        if !is_heart_rate(event) {
                            folded.replay(event);
                        }
                        rows.push(Row {
                            user_id: user_id.clone(),
                            seq: event.seq,
                            id: event.id.clone(),
                            at_ms: event.at_ms,
                            kind: event.fact.name().to_string(),
                            workout_id: event.workout_id().unwrap_or_default().to_string(),
                            heart_rate: is_heart_rate(event),
                            event: json(event),
                        });
                    }
                    let seq = moved.last().map_or(0, |e| e.seq);
                    let ids: Vec<&String> = moved.iter().map(|e| &e.id).collect();
                    let recent = &ids[ids.len().saturating_sub(RECENT_IDS)..];
                    snapshots.push((
                        user_id,
                        seq,
                        schlift_core::snapshot::snapshot(&folded, seq),
                        serde_json::to_string(recent)?,
                        folded.active_workout_id.clone(),
                    ));
                }
                let mut index = Vec::new();
                for (part, chunk) in rows.chunks(200_000).enumerate() {
                    let file = format!("{out}/r-{part:06}.parquet");
                    let file = files::unused(&dir, Path::new(&file));
                    let file = file.to_string_lossy().into_owned();
                    files::write_events(&dir.join(&file), chunk, 3)?;
                    index.push((file, files::spans(chunk)));
                }
                Ok((index, snapshots, rows.len()))
            })
            .await??;
        let mut tx = self.write_pool.begin().await?;
        sqlx::query("DELETE FROM event_files")
            .execute(&mut *tx)
            .await?;
        for (file, spans) in &index {
            let rows: Vec<(&str, &str, i64, i64, i64)> = spans
                .iter()
                .map(|s| {
                    (
                        file.as_str(),
                        s.user_id.as_str(),
                        s.min_seq,
                        s.max_seq,
                        s.events,
                    )
                })
                .collect();
            sqlx::query(
                "INSERT INTO event_files (file, user_id, min_seq, max_seq, events)
                 SELECT value ->> 0, value ->> 1, value ->> 2, value ->> 3, value ->> 4
                 FROM json_each(?) WHERE EXISTS (SELECT 1 FROM users WHERE id = value ->> 1)",
            )
            .bind(serde_json::to_string(&rows)?)
            .execute(&mut *tx)
            .await?;
        }
        // An account with no events left starts again from nothing.
        sqlx::query("DELETE FROM account_snapshots")
            .execute(&mut *tx)
            .await?;
        let now = now_unix();
        for (user, seq, state, recent, active) in &snapshots {
            sqlx::query(
                "INSERT INTO account_snapshots
                     (user_id, seq, fold, state, recent_ids, updated_at, active_workout, last_id)
                 SELECT ?1, ?2, ?3, ?4, ?5, ?6, ?7, coalesce(?5 ->> '$[#-1]', '')
                 WHERE EXISTS (SELECT 1 FROM users WHERE id = ?1)",
            )
            .bind(user)
            .bind(seq)
            .bind(schlift_core::FOLD)
            .bind(state)
            .bind(recent)
            .bind(now)
            .bind(active)
            .execute(&mut *tx)
            .await?;
        }
        sqlx::query("UPDATE ledger_rewrites SET done_at = ? WHERE name = ?")
            .bind(now)
            .bind(&name)
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
        tracing::info!(
            rewrite = name,
            events,
            accounts = snapshots.len(),
            "moved account events to new shapes"
        );
        Ok(())
    }
}
