//! What a start does before anything is read or written: events moved to
//! new shapes, once, and the files made to agree with the index.

use super::*;

/// An account moved to 1.0: its id, seq, snapshot, latest ids and workout
/// under way.
type Moved = (String, i64, Vec<u8>, String, String);

/// The move to 1.0 worked out: each new file and what it holds, each
/// account's snapshot, and how many events moved.
type Rewritten = (Vec<(String, Vec<files::Span>)>, Vec<Moved>, usize);

impl Ledger {
    // ── The index and the files ──

    /// Files no index names are set aside (`files::ORPHANED`), never read:
    /// a batch's files are indexed in the transaction that writes its
    /// snapshots, so one the index lacks is a write that never committed
    /// (its events were never acked, and the phones send them again), and
    /// compaction's are a merge to redo or inputs already merged. Half
    /// written files go.
    pub(super) async fn reconcile(&self) -> DbResult<()> {
        for (dir, indexed) in [
            (self.events_dir(), "SELECT DISTINCT file FROM event_files"),
            (
                self.beats_dir(),
                "SELECT DISTINCT file FROM heart_rate_files",
            ),
        ] {
            let named: HashSet<String> = sqlx::query_scalar(indexed)
                .fetch_all(&self.read_pool)
                .await?
                .into_iter()
                .collect();
            let moved = tokio::task::spawn_blocking(move || -> std::io::Result<usize> {
                files::clear_temporary(&dir)?;
                let mut moved = 0;
                for file in files::list(&dir)? {
                    if named.contains(&file) {
                        continue;
                    }
                    let to = dir.join(files::ORPHANED).join(&file);
                    if let Some(parent) = to.parent() {
                        std::fs::create_dir_all(parent)?;
                    }
                    std::fs::rename(dir.join(&file), to)?;
                    moved += 1;
                }
                Ok(moved)
            })
            .await??;
            if moved > 0 {
                tracing::warn!(files = moved, "set aside files no index names");
            }
        }
        Ok(())
    }

    /// A move of every account's events to new shapes
    /// (`schlift_core::rewrite`, named in `ledger_rewrites`), once: every
    /// account's events, read from the files the index names, are written
    /// again in the core's shapes (numbered from 1) as new files, and in one
    /// transaction the index points at those, each account's snapshot is
    /// folded from them, and the move is marked done. `reconcile` then
    /// sets the old files aside. A crash before the commit leaves the old
    /// index whole, and the move runs again. Heart-rate files are already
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
        // Each move's files in a folder of its own: an earlier move's may
        // still be the ones the index names. A crashed try of this one is
        // cleared.
        let out = format!("rewrite/{name}");
        let _ = std::fs::remove_dir_all(dir.join(&out));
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
