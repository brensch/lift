//! Per-muscle recovery from workout history: "are my legs ready?"
//!
//! One recovery window per muscle of the program's (its `recovery_hours`,
//! or `recovery.default_hours`). For each muscle the most recent workout
//! that trained it (a lift counting at least `recovery.min_credit` of a set
//! for it) sets `last_trained_at_ms`, from when that workout started (so a
//! long session does not push its first lift's recovery back); recovered
//! at `last + window`.
//!
//! A small muscle is trained by a workout that gave it `recovery.min_sets`
//! sets or more, counted as the week counts them: a set or two that only
//! brushed it doesn't start it over.

use crate::collections::FastMap;
use crate::history::WorkoutRecord;
use crate::program::Program;
use crate::progress::is_done;

const HOUR_MS: i64 = 3_600_000;

#[derive(Clone, Debug)]
pub struct MuscleRecovery {
    /// The muscle's key.
    pub muscle: String,
    /// Start of the most recent workout that trained it, unix ms (0 = never).
    pub last_trained_at_ms: i64,
    /// `last_trained_at_ms + window` (0 = never trained).
    pub recovered_at_ms: i64,
}

impl MuscleRecovery {
    pub fn is_recovered(&self, now_ms: i64) -> bool {
        self.last_trained_at_ms == 0 || now_ms >= self.recovered_at_ms
    }
    /// Hours until recovered (0 if already).
    pub fn hours_remaining(&self, now_ms: i64) -> i64 {
        self.recovered_at_ms
            .saturating_sub(now_ms)
            .saturating_add(HOUR_MS - 1)
            .max(0)
            / HOUR_MS
    }
}

/// Exercises the user actually completed a working set for in a workout.
fn trained_exercises(record: &WorkoutRecord) -> Vec<&str> {
    let mut out: Vec<&str> = Vec::new();
    for proposed in &record.proposed_sets {
        if proposed.warmup {
            continue;
        }
        if is_done(&proposed.id, &record.completed_sets)
            && !out.contains(&proposed.exercise.as_str())
        {
            out.push(&proposed.exercise);
        }
    }
    out
}

/// Recovery for every muscle of the program, from history, by the
/// program's windows.
pub fn per_muscle_recovery(
    program: &Program,
    history: &[impl AsRef<WorkoutRecord>],
) -> Vec<MuscleRecovery> {
    if program.small() {
        return small_muscle_recovery(program, history);
    }
    let mut latest: FastMap<String, i64> = FastMap::default();
    let min_credit = program.recovery.min_credit;

    for record in history.iter().map(AsRef::as_ref) {
        let t = record.workout.started_at_ms;
        if t <= 0 {
            continue;
        }
        for ex in trained_exercises(record) {
            for (muscle, weight) in program.weights(ex) {
                if weight < min_credit {
                    continue;
                }
                let entry = latest.entry(muscle).or_insert(0);
                if t > *entry {
                    *entry = t;
                }
            }
        }
    }

    program
        .muscles
        .iter()
        .map(|def| {
            let muscle = def.key.clone();
            let last = latest.get(&muscle).copied().unwrap_or(0);
            if last == 0 {
                return MuscleRecovery {
                    muscle,
                    last_trained_at_ms: 0,
                    recovered_at_ms: 0,
                };
            }
            MuscleRecovery {
                muscle,
                last_trained_at_ms: last,
                recovered_at_ms: last.saturating_add(
                    def.recovery_hours.unwrap_or(program.recovery.default_hours) * HOUR_MS,
                ),
            }
        })
        .collect()
}

/// Longer than anything takes to recover: `recovery.hours` is at most ten
/// days.
const LONGEST_MS: i64 = 11 * 24 * HOUR_MS;

/// Recovery for each small muscle that still has some to do at its last
/// workout, or had lately.
fn small_muscle_recovery(
    program: &Program,
    history: &[impl AsRef<WorkoutRecord>],
) -> Vec<MuscleRecovery> {
    let started = |r: &WorkoutRecord| r.workout.started_at_ms;
    let last = history.iter().map(|r| started(r.as_ref())).max();
    let since = last.unwrap_or(0).saturating_sub(LONGEST_MS).max(0);
    let mut latest: std::collections::BTreeMap<String, i64> = Default::default();
    for record in history.iter().map(AsRef::as_ref) {
        let at = started(record);
        if at <= since {
            continue;
        }
        let one = std::slice::from_ref(&record);
        for (muscle, sets) in crate::volume::sets_done(program, one, i64::MIN) {
            if sets >= program.recovery.min_sets {
                let entry = latest.entry(muscle).or_insert(0);
                *entry = (*entry).max(at);
            }
        }
    }
    latest
        .into_iter()
        .map(|(muscle, at)| MuscleRecovery {
            last_trained_at_ms: at,
            recovered_at_ms: at.saturating_add(program.recovery_hours(&muscle) * HOUR_MS),
            muscle,
        })
        .collect()
}

#[cfg(test)]
mod tests;
