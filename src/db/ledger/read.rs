//! Reading an account: its snapshot with the held events folded on, its
//! written events, a workout's, and heart rate. Every file is read under a
//! lease (`files::lease`).

use rusqlite::OptionalExtension;

use super::*;

/// How far back, in an account's newest event files, a workout's start is
/// looked for: a workout reaches back three hours on show, and an
/// account's files are compacted by the hour and the day.
const MAX_FILES_FOR_A_WORKOUT: i64 = 64;

/// Heart rate files read at once: a read decodes whole row groups, so a
/// rush of phones filling in theirs (after a release) waits its turn
/// instead of taking every core.
static BEATS_READS: tokio::sync::Semaphore = tokio::sync::Semaphore::const_new(2);

/// Accounts whose every id is read from the files at once (`written`).
static IDS_READS: tokio::sync::Semaphore = tokio::sync::Semaphore::const_new(2);

impl Ledger {
    // ── Reading ──

    /// The account when its snapshot can't be used: empty with no events
    /// written, else folded again from the files.
    async fn without_snapshot(
        &self,
        user_id: &str,
        ours: bool,
    ) -> DbResult<(Account, Vec<String>)> {
        if ours {
            if self.head_in_files(user_id).await? == 0 {
                return Ok((Account::fold_without_heart_rate([]), Vec::new()));
            }
            tracing::warn!(%user_id, "no snapshot that reads; folding from the files");
        }
        let (account, _, recent) = self.fold_from_files(user_id).await?;
        Ok((account, recent))
    }

    /// The account folded from every event the files hold (heart rate
    /// skipped), the seq of the last it read and its latest ids: after a
    /// release changed the rules. All three are of one read of the files: a
    /// write meanwhile is in all or none of them.
    pub(super) async fn fold_from_files(
        &self,
        user_id: &str,
    ) -> DbResult<(Account, i64, Vec<String>)> {
        let rows = self.read_user(user_id, 0, true).await?;
        tokio::task::spawn_blocking(move || -> DbResult<_> {
            let mut account = Account::fold_without_heart_rate([]);
            let mut ids = Vec::with_capacity(rows.len());
            for row in &rows {
                if !row.heart_rate {
                    account.replay(&wire::decode(&row.event)?);
                }
                ids.push(row.id.clone());
            }
            let seq = rows.last().map_or(0, |r| r.seq);
            let recent = ids.split_off(ids.len().saturating_sub(RECENT_IDS));
            Ok((account, seq, recent))
        })
        .await?
    }

    pub(super) async fn head_in_files(&self, user_id: &str) -> DbResult<i64> {
        let head: Option<i64> =
            sqlx::query_scalar("SELECT MAX(max_seq) FROM event_files WHERE user_id = ?")
                .bind(user_id)
                .fetch_one(&self.read_pool)
                .await?;
        Ok(head.unwrap_or(0))
    }

    /// The account's events in the files after `after`, in order; heart
    /// rate only with `heart_rate`. Only a refold after a rule change, the
    /// old apps' catch-up, and tests read these.
    pub(super) async fn read_user(
        &self,
        user_id: &str,
        after: i64,
        heart_rate: bool,
    ) -> DbResult<Vec<Row>> {
        self.read_some(user_id, after, usize::MAX, heart_rate).await
    }

    /// The first `limit` of those: the files are read in order, only as far
    /// as the one that completes them.
    async fn read_some(
        &self,
        user_id: &str,
        after: i64,
        limit: usize,
        heart_rate: bool,
    ) -> DbResult<Vec<Row>> {
        let query = sqlx::query_as::<_, (String, i64)>(
            "SELECT file, min_seq FROM event_files
             WHERE user_id = ? AND max_seq > ? ORDER BY min_seq",
        )
        .bind(user_id)
        .bind(after)
        .fetch_all(&self.read_pool);
        let (lease, found) = self
            .leases
            .lease(
                Kind::Events,
                async { Ok(query.await?) },
                |found: &Vec<(String, i64)>| found.iter().map(|(file, _)| file.clone()).collect(),
            )
            .await?;
        let user = user_id.to_string();
        tokio::task::spawn_blocking(move || -> DbResult<Vec<Row>> {
            let in_order = |rows: &mut Vec<Row>| {
                rows.sort_by_key(|r| r.seq);
                rows.dedup_by_key(|r| r.seq);
            };
            let mut rows: Vec<Row> = Vec::new();
            for (file, (_, from)) in lease.files().iter().zip(found) {
                if rows.len() >= limit {
                    in_order(&mut rows);
                    // Every row still to read is at `from` or after it.
                    if rows.get(limit - 1).is_some_and(|last| last.seq < from) {
                        break;
                    }
                }
                rows.extend(
                    files::read_rows(file, Some(&user))?
                        .into_iter()
                        .filter(|r| r.seq > after && (heart_rate || !r.heart_rate)),
                );
            }
            in_order(&mut rows);
            rows.truncate(limit);
            Ok(rows)
        })
        .await?
    }

    /// The last seq written for the account.
    pub async fn head(&self, user_id: &str) -> DbResult<i64> {
        Ok(self.user(user_id).await?.lock().await.head)
    }

    /// The id of the event at the account's head, and the head.
    pub async fn last(&self, user_id: &str) -> DbResult<(i64, String)> {
        let log = self.user(user_id).await?;
        let log = log.lock().await;
        Ok((log.head, log.last_id.clone()))
    }

    /// Of `ids`, those the account has written, in their order: a device's
    /// pending events written while it was away. The snapshot's latest ids
    /// say, or with `any`, for events that may be from long ago (an export
    /// brought in again), every id the account holds.
    pub async fn written_among(
        &self,
        user_id: &str,
        ids: &[String],
        any: bool,
    ) -> DbResult<Vec<String>> {
        let mut written = self
            .written(
                user_id,
                &ids.iter().map(String::as_str).collect::<Vec<_>>(),
                any,
            )
            .await?;
        let log = self.user(user_id).await?;
        let log = log.lock().await;
        written.extend(ids.iter().filter(|id| log.lately.contains(*id)).cloned());
        drop(log);
        Ok(ids
            .iter()
            .filter(|id| written.contains(*id))
            .cloned()
            .collect())
    }

    /// `written_among`, as a set. The files are read only with `any`, and
    /// only for an account with more events than its snapshot keeps ids of.
    pub(super) async fn written(
        &self,
        user_id: &str,
        ids: &[&str],
        any: bool,
    ) -> DbResult<HashSet<String>> {
        if ids.is_empty() {
            return Ok(HashSet::new());
        }
        let mut written: HashSet<String> = sqlx::query_scalar(
            "SELECT j.value FROM account_snapshots s, json_each(s.recent_ids) j
             WHERE s.user_id = ? AND j.value IN (SELECT value FROM json_each(?))",
        )
        .bind(user_id)
        .bind(serde_json::to_string(ids)?)
        .fetch_all(&self.read_pool)
        .await?
        .into_iter()
        .collect();
        if !any || ids.iter().all(|id| written.contains(*id)) {
            return Ok(written);
        }
        // The latest ids are all of them only when there are as many as
        // events. Otherwise every file is read, not just those before the
        // ids kept: a snapshot folded again by an earlier server kept none
        // of heart rate, so its latest ids may have gaps.
        let all_kept: Option<bool> = sqlx::query_scalar(
            "SELECT json_array_length(recent_ids) >= seq FROM account_snapshots WHERE user_id = ?",
        )
        .bind(user_id)
        .fetch_optional(&self.read_pool)
        .await?;
        if all_kept.unwrap_or(false) {
            return Ok(written);
        }
        let query =
            sqlx::query_scalar("SELECT file FROM event_files WHERE user_id = ? ORDER BY min_seq")
                .bind(user_id)
                .fetch_all(&self.read_pool);
        let (lease, _) = self
            .leases
            .lease(Kind::Events, async { Ok(query.await?) }, Clone::clone)
            .await?;
        let user = user_id.to_string();
        let wanted: HashSet<String> = ids
            .iter()
            .filter(|id| !written.contains(**id))
            .map(|id| id.to_string())
            .collect();
        let _reading = IDS_READS.acquire().await?;
        let found = tokio::task::spawn_blocking(move || -> std::io::Result<Vec<String>> {
            let mut found = Vec::new();
            for file in lease.files() {
                found.extend(
                    files::read_ids(file, &user)?
                        .into_iter()
                        .filter(|id| wanted.contains(id)),
                );
            }
            Ok(found)
        })
        .await??;
        written.extend(found);
        Ok(written)
    }

    /// Up to `limit` of the account's written events after `after_seq`, from
    /// the files: what an app from before the snapshots catches up with.
    pub async fn events_after(
        &self,
        user_id: &str,
        after_seq: i64,
        limit: usize,
    ) -> DbResult<Vec<Event>> {
        // Nothing is written past the head: an app that holds it (nearly
        // every one that opens) is answered without a look at the index.
        if limit == 0 || self.head(user_id).await? <= after_seq {
            return Ok(Vec::new());
        }
        self.read_some(user_id, after_seq, limit, true)
            .await?
            .into_iter()
            .map(|r| Ok(wire::decode(&r.event)?))
            .collect()
    }

    /// Look at the account as it is now: its snapshot with the events held
    /// unacked folded on (heart rate aside), folded for this read and
    /// dropped. All of it is one task off the async threads.
    pub async fn read_account<R: Send + 'static>(
        &self,
        user_id: &str,
        read: impl FnOnce(&Account) -> R + Send + 'static,
    ) -> DbResult<R> {
        let log = self.user(user_id).await?;
        let (ours, held) = {
            let log = log.lock().await;
            let held: Vec<Arc<Event>> = log.held().cloned().collect();
            (log.snapshot_ours, held)
        };
        // What was written meanwhile is asked only with something held.
        let with_ids = !held.is_empty();
        let answer = move |mut account: Account, recent: Vec<String>| {
            // A write may have finished since they were listed: written in
            // order, so up to the last one the base has, it has them all.
            let recent: HashSet<String> = recent.into_iter().collect();
            let written = held
                .iter()
                .rposition(|e| recent.contains(&e.id))
                .map_or(0, |last| last + 1);
            for event in held[written..].iter().filter(|e| !is_heart_rate(e)) {
                account.replay(event);
            }
            read(&account)
        };
        let answer = if ours {
            let (reader, user) = (self.snapshots.clone(), user_id.to_string());
            let read = tokio::task::spawn_blocking(move || -> DbResult<_> {
                Ok(match stored(&reader, &user, with_ids)? {
                    Some((account, recent)) => Ok(answer(account, recent)),
                    None => Err(answer),
                })
            });
            match read.await?? {
                Ok(read) => return Ok(read),
                Err(answer) => answer,
            }
        } else {
            answer
        };
        let (account, recent) = self.without_snapshot(user_id, ours).await?;
        Ok(tokio::task::spawn_blocking(move || answer(account, recent)).await?)
    }

    /// The account as written (its snapshot), its seq, and the id there:
    /// what a device that needs it whole is sent. The stored bytes as they
    /// are, unless they are by other rules.
    pub async fn snapshot_now(&self, user_id: &str) -> DbResult<(Vec<u8>, i64, String)> {
        let log = self.user(user_id).await?;
        let ours = log.lock().await.snapshot_ours;
        if ours {
            let saved: Option<(i64, Vec<u8>, String)> = sqlx::query_as(
                "SELECT seq, state, last_id FROM account_snapshots WHERE user_id = ? AND fold = ?",
            )
            .bind(user_id)
            .bind(schlift_core::FOLD)
            .fetch_optional(&self.read_pool)
            .await?;
            if let Some((seq, state, last_id)) = saved {
                return Ok((state, seq, last_id));
            }
        }
        let (account, seq, recent) = self.fold_from_files(user_id).await?;
        let last_id = recent.last().cloned().unwrap_or_default();
        let active = account.active_workout_id.clone();
        let state =
            tokio::task::spawn_blocking(move || schlift_core::snapshot::snapshot(&account, seq))
                .await?;
        // Save the re-fold we just paid for, so the next open reads the
        // snapshot instead of the files again (a fold change — any deploy —
        // leaves every snapshot stale until it's rewritten). Only the fold and
        // the state it produced change; seq, last_id and recent_ids are the
        // events, not the rules. Guarded to this same stale row — its seq with
        // an older fold — so a newer write placed meanwhile is never clobbered,
        // and a row already current is left alone.
        let saved = sqlx::query(
            "UPDATE account_snapshots
                SET state = ?2, fold = ?3, active_workout = ?4, updated_at = ?5
              WHERE user_id = ?1 AND seq = ?6 AND fold <> ?3",
        )
        .bind(user_id)
        .bind(&state)
        .bind(schlift_core::FOLD)
        .bind(&active)
        .bind(now_unix())
        .bind(seq)
        .execute(&self.write_pool)
        .await
        .map(|r| r.rows_affected())
        .unwrap_or_else(|error| {
            // Only a saving missed: the next open folds from the files again.
            tracing::warn!(%user_id, %error, "a re-folded snapshot wasn't saved");
            0
        });
        if saved > 0 {
            // The files won't be read again for this account this session; a
            // reload after a sweep reads the now-current snapshot by its fold.
            log.lock().await.snapshot_ours = true;
        }
        Ok((state, seq, last_id))
    }

    /// A workout of the account's as their session partners see it: its
    /// shared events, written (if on show) and held, in order.
    pub async fn workout_events(&self, user_id: &str, workout_id: &str) -> DbResult<Vec<Event>> {
        let log = self.user(user_id).await?;
        if let Some(events) = log.lock().await.workout(workout_id) {
            return Ok(events);
        }
        let written = self.read_workout(user_id, workout_id).await?;
        let events = log.lock().await.found(workout_id, written, now_ms());
        Ok(events)
    }

    /// A workout's shared events from the files, newest file first back to
    /// the one with its start: what memory no longer holds of a workout
    /// written before the server started, or written in pieces.
    pub(super) async fn read_workout(
        &self,
        user_id: &str,
        workout_id: &str,
    ) -> DbResult<Vec<Event>> {
        let query = sqlx::query_scalar(
            "SELECT file FROM event_files WHERE user_id = ? ORDER BY max_seq DESC LIMIT ?",
        )
        .bind(user_id)
        .bind(MAX_FILES_FOR_A_WORKOUT)
        .fetch_all(&self.read_pool);
        let (lease, _) = self
            .leases
            .lease(Kind::Events, async { Ok(query.await?) }, Clone::clone)
            .await?;
        let (user, workout) = (user_id.to_string(), workout_id.to_string());
        let mut rows = tokio::task::spawn_blocking(move || -> DbResult<Vec<Row>> {
            let mut rows = Vec::new();
            for file in lease.files() {
                let found: Vec<Row> = files::read_rows(file, Some(&user))?
                    .into_iter()
                    .filter(|r| r.workout_id == workout && !r.heart_rate)
                    .collect();
                let started = found.iter().any(|r| r.id == workout);
                rows.extend(found);
                if started {
                    break;
                }
            }
            Ok(rows)
        })
        .await??;
        rows.sort_by_key(|r| r.seq);
        rows.dedup_by_key(|r| r.seq);
        let mut events = Vec::new();
        for row in rows {
            let event = wire::decode(&row.event)?;
            if shared_with_partners(&event.fact) {
                events.push(event);
            }
        }
        Ok(events)
    }

    /// A workout's heart rate, by its id, from the file the index names.
    pub async fn heart_rate(&self, user_id: &str, workout_id: &str) -> DbResult<Option<Beats>> {
        let query = sqlx::query_scalar(
            "SELECT file FROM heart_rate_files WHERE user_id = ? AND workout_id = ?",
        )
        .bind(user_id)
        .bind(workout_id)
        .fetch_optional(&self.read_pool);
        let (lease, _) = self
            .leases
            .lease(
                Kind::Beats,
                async { Ok(query.await?) },
                |file: &Option<String>| file.iter().cloned().collect(),
            )
            .await?;
        let (user, workout) = (user_id.to_string(), workout_id.to_string());
        let _reading = BEATS_READS.acquire().await?;
        Ok(tokio::task::spawn_blocking(move || match lease.files() {
            [file] => files::read_beats(file, &user, &workout),
            _ => Ok(None),
        })
        .await??)
    }

    /// The account's workouts with heart rate written, from the index
    /// alone.
    pub async fn heart_rate_workouts(&self, user_id: &str) -> DbResult<Vec<String>> {
        Ok(
            sqlx::query_scalar("SELECT workout_id FROM heart_rate_files WHERE user_id = ?")
                .bind(user_id)
                .fetch_all(&self.read_pool)
                .await?,
        )
    }

    /// The heart rate of those of `workout_ids` written, each file read
    /// once for all of the account's in it.
    pub async fn heart_rates(&self, user_id: &str, workout_ids: &[String]) -> DbResult<Vec<Beats>> {
        let wanted = serde_json::to_string(workout_ids)?;
        let query = sqlx::query_as::<_, (String, String)>(
            "SELECT workout_id, file FROM heart_rate_files
             WHERE user_id = ? AND workout_id IN (SELECT value FROM json_each(?))
             ORDER BY file, workout_id",
        )
        .bind(user_id)
        .bind(&wanted)
        .fetch_all(&self.read_pool);
        let (lease, found) = self
            .leases
            .lease(
                Kind::Beats,
                async { Ok(query.await?) },
                |found: &Vec<(String, String)>| found.iter().map(|(_, f)| f.clone()).collect(),
            )
            .await?;
        let mut by_file: HashMap<String, HashSet<String>> = HashMap::new();
        for (workout, file) in found {
            by_file.entry(file).or_default().insert(workout);
        }
        let lease = Arc::new(lease);
        let mut out = Vec::new();
        for at in 0..lease.files().len() {
            let (lease, user) = (lease.clone(), user_id.to_string());
            let wanted = by_file.remove(lease.files()[at].name()).unwrap_or_default();
            let _reading = BEATS_READS.acquire().await?;
            let beats = tokio::task::spawn_blocking(move || {
                files::read_all_beats(&lease.files()[at], Some(&user))
            })
            .await??;
            out.extend(beats.into_iter().filter(|b| wanted.contains(&b.workout_id)));
        }
        Ok(out)
    }
}

/// The account's snapshot as stored, with the ids of its latest events if
/// asked for; None when there is none by these rules, or it doesn't read.
/// Blocking: off the async threads.
fn stored(
    reader: &Reader,
    user_id: &str,
    with_ids: bool,
) -> DbResult<Option<(Account, Vec<String>)>> {
    let saved: Option<(Vec<u8>, String)> = reader.read(|c| {
        c.prepare_cached(
            "SELECT state, iif(?3, recent_ids, '[]') FROM account_snapshots
             WHERE user_id = ?1 AND fold = ?2",
        )?
        .query_row((user_id, schlift_core::FOLD, with_ids), |r| {
            Ok((r.get(0)?, r.get(1)?))
        })
        .optional()
    })?;
    let Some((state, recent)) = saved else {
        return Ok(None);
    };
    let recent = serde_json::from_str(&recent)?;
    Ok(schlift_core::snapshot::restore(&state)
        .ok()
        .map(|(account, _)| (account, recent)))
}
