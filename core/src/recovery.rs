//! Per-muscle recovery from workout history: "are my legs ready?"
//!
//! One recovery window per muscle of the program's (its `recovery_hours`,
//! or `recovery.default_hours`). For each muscle the most recent workout
//! that trained it (a lift counting at least `recovery.min_credit` of a set
//! for it) sets `last_trained_at_ms`, from when that workout started (so a
//! long session does not push its first lift's recovery back); recovered
//! at `last + window`.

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
    let mut latest: crate::collections::FastMap<String, i64> =
        crate::collections::FastMap::default();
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

#[cfg(test)]
mod tests;
