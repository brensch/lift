//! Heart rate, kept in the file apart from the account: gathered while a
//! workout is under way, recorded once it has ended, kept as recorded or as
//! the server sends it, and put back into an answer that carries it.

use super::*;

impl Store {
    pub(super) fn gather_heart_rate(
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
    pub(super) fn gathered(&self, workout_id: &str) -> StoreResult<Vec<WorkoutHeartRatePoint>> {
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
    pub(super) fn kept_heart_rate(
        &self,
        workout_id: &str,
    ) -> StoreResult<Vec<WorkoutHeartRatePoint>> {
        let row: Option<(i64, Vec<u8>)> = self
            .conn
            .prepare_cached(
                "SELECT start_ms, readings FROM workout_heart_rate WHERE workout_id = ?",
            )
            .and_then(|mut query| {
                query
                    .query_row([workout_id], |r| Ok((r.get(0)?, r.get(1)?)))
                    .optional()
            })
            .map_err(storage)?;
        let Some(recorded) = row.and_then(|(start_ms, kept)| recorded(workout_id, start_ms, &kept))
        else {
            return Ok(Vec::new());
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
    pub(super) fn put_heart_rate(
        &self,
        account: &mut Account,
        workout_id: Option<&str>,
    ) -> StoreResult<()> {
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
    pub(super) fn without_heart_rate(&self) -> StoreResult<Vec<String>> {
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
    pub(super) fn keep_server_heart_rate(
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
        // One without readings is from a server on the other side of a change
        // of shape: asked for again, not taken for none.
        for sent in req.heart_rates.iter().filter(|h| !h.bpm_changes.is_empty()) {
            let recorded = HeartRateRecorded {
                workout_id: sent.workout_id.clone(),
                start_ms: sent.start_ms,
                gaps_ms: sent.gaps_ms.clone(),
                bpm_changes: sent.bpm_changes.clone(),
            };
            keep_recorded(&tx, &recorded, false)?;
        }
        for workout_id in settled {
            tx.execute(
                "INSERT OR IGNORE INTO workout_heart_rate (workout_id, start_ms, readings)
                 VALUES (?, 0, X'')",
                [workout_id],
            )
            .map_err(storage)?;
        }
        tx.commit().map_err(storage)
    }

    /// The workouts with heart rate gathered. Each is found from the one
    /// before, not by reading every row: an hour's training is thousands,
    /// and this is asked on every call.
    fn workouts_gathered(&self) -> StoreResult<Vec<String>> {
        let mut query = self
            .conn
            .prepare_cached(
                "SELECT workout_id FROM heart_rate WHERE workout_id > ? ORDER BY workout_id LIMIT 1",
            )
            .map_err(storage)?;
        let mut workouts: Vec<String> = Vec::new();
        while let Some(next) = query
            .query_row([workouts.last().map_or("", String::as_str)], |r| r.get(0))
            .optional()
            .map_err(storage)?
        {
            workouts.push(next);
        }
        Ok(workouts)
    }

    /// Each workout that has ended with heart rate gathered gets it
    /// recorded, whole (with any recorded before), as one event; what was
    /// gathered goes in the same transaction.
    pub(super) fn record_ended_heart_rate(&mut self, now_ms: i64) -> StoreResult<()> {
        for workout_id in self.workouts_gathered()? {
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
}

/// A workout's heart rate as recorded, kept: replacing what is (`replace`:
/// it is the workout's latest), or only where none is or "none" is (an
/// import's, a base's, the server's).
pub(super) fn keep_recorded(
    tx: &rusqlite::Transaction,
    recorded: &HeartRateRecorded,
    replace: bool,
) -> StoreResult<()> {
    let sql = if replace {
        "INSERT INTO workout_heart_rate (workout_id, start_ms, readings) VALUES (?, ?, ?)
         ON CONFLICT (workout_id) DO UPDATE SET start_ms = excluded.start_ms,
             readings = excluded.readings"
    } else {
        "INSERT INTO workout_heart_rate (workout_id, start_ms, readings) VALUES (?, ?, ?)
         ON CONFLICT (workout_id) DO UPDATE SET start_ms = excluded.start_ms,
             readings = excluded.readings
         WHERE length(workout_heart_rate.readings) = 0"
    };
    tx.prepare_cached(sql)
        .and_then(|mut query| {
            query.execute(params![
                recorded.workout_id,
                recorded.start_ms,
                readings(recorded)
            ])
        })
        .map_err(storage)?;
    Ok(())
}

/// A workout's readings as kept: a `HeartRateRecorded` holding only them
/// (its workout and start are the row's). None recorded is empty.
pub(super) fn readings(recorded: &HeartRateRecorded) -> Vec<u8> {
    HeartRateRecorded {
        workout_id: String::new(),
        start_ms: 0,
        gaps_ms: recorded.gaps_ms.clone(),
        bpm_changes: recorded.bpm_changes.clone(),
    }
    .encode_to_vec()
}

/// A workout's heart rate as kept: none if "none" is kept, or what is
/// kept doesn't read.
pub(super) fn recorded(
    workout_id: &str,
    start_ms: i64,
    readings: &[u8],
) -> Option<HeartRateRecorded> {
    let kept = HeartRateRecorded::decode(readings).ok()?;
    Some(HeartRateRecorded {
        workout_id: workout_id.to_string(),
        start_ms,
        gaps_ms: kept.gaps_ms,
        bpm_changes: kept.bpm_changes,
    })
}

/// What `events` (placed or recorded here) say of the heart rate kept: a
/// workout's recorded, an import's, a workout thrown away with its own.
pub(super) fn keep_heart_rate(tx: &rusqlite::Transaction, events: &[Event]) -> StoreResult<()> {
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
pub(super) fn take_heart_rate(account: &mut Account) -> Vec<(String, Vec<WorkoutHeartRatePoint>)> {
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
