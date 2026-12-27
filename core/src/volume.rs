//! Weekly volume per muscle; the template suggestion built on it is in
//! `suggest`.
//!
//! Volume is the clearest dose-response lever in hypertrophy training, so
//! the app makes it visible: weighted hard sets per muscle over the
//! program's window (`volume.window_days`), against its band
//! (`target_low`–`target_high`). A completed working set counts what its
//! lift's weights say for each muscle (`Program::weights`: 1 is a whole
//! set); warmups and cancelled sets count 0.

use crate::collections::FastMap;
use std::collections::BTreeMap;

use crate::history::WorkoutRecord;
use crate::pb::MuscleVolume;
use crate::plan::DAY_MS;
use crate::program::Program;

mod suggest;
#[cfg(test)]
mod tests;

pub use suggest::{suggest_template, upcoming, Suggestion};

/// Weighted hard sets per muscle in the program's window, by key. Counts
/// completed, non-warmup, non-cancelled sets from every workout in the
/// window — the in-progress one included, so the display moves while you
/// train. Calibration rungs count as warmups; drops and minis part of a set.
pub fn weekly_sets(
    program: &Program,
    history: &[impl AsRef<WorkoutRecord>],
    now_ms: i64,
) -> BTreeMap<String, f32> {
    let mut sets: BTreeMap<String, f32> = BTreeMap::new();
    for (_, muscle, credit) in dated_sets(program, history, now_ms) {
        *sets.entry(muscle).or_insert(0.0) += credit;
    }
    sets
}

/// What [`weekly_sets`] sums, each part with when its set ended: (ended at
/// ms, muscle, credit). For a projection to let them leave the window.
pub fn dated_sets(
    program: &Program,
    history: &[impl AsRef<WorkoutRecord>],
    now_ms: i64,
) -> Vec<(i64, String, f32)> {
    dated_sets_after(
        program,
        history,
        now_ms - program.volume.window_days * DAY_MS,
    )
}

/// The same parts for every set that ended after `cutoff` (unix ms): what
/// any stretch of weeks is counted from.
pub fn dated_sets_after(
    program: &Program,
    history: &[impl AsRef<WorkoutRecord>],
    cutoff: i64,
) -> Vec<(i64, String, f32)> {
    let mut out = Vec::new();
    let mut weights: FastMap<&str, Vec<(String, f32)>> = FastMap::default();

    for record in history.iter().map(AsRef::as_ref) {
        let mut counted = record
            .completed_sets
            .iter()
            .filter(|c| c.ended_at_ms > cutoff && c.ended_at_ms != 0)
            .peekable();
        // Nearly every workout there has been is before a week's cutoff.
        if counted.peek().is_none() {
            continue;
        }
        let proposed_by_id: FastMap<&str, _> = record
            .proposed_sets
            .iter()
            .map(|set| (set.id.as_str(), set))
            .collect();
        for completed in counted {
            let Some(proposed) = proposed_by_id.get(completed.proposed_set_id.as_str()) else {
                continue;
            };
            if !proposed.is_working() || proposed.cancelled {
                continue;
            }
            // A drop or a mini counts part of a set (`volume.partial_credit`).
            let share = if proposed.is_partial() {
                program.volume.partial_credit
            } else {
                1.0
            };
            let lift = weights
                .entry(proposed.exercise.as_str())
                .or_insert_with(|| program.weights(&proposed.exercise));
            for (muscle, credit) in lift.iter() {
                out.push((completed.ended_at_ms, muscle.clone(), credit * share));
            }
        }
    }
    out
}

/// The window's sets per tracked muscle, against the band, as Home shows
/// them.
pub fn muscle_volume(
    program: &Program,
    history: &[impl AsRef<WorkoutRecord>],
    now_ms: i64,
) -> Vec<MuscleVolume> {
    volume_rows(program, &weekly_sets(program, history, now_ms))
}

/// Every tracked muscle's sets, against its band, in the program's order.
pub fn volume_rows(program: &Program, sets: &BTreeMap<String, f32>) -> Vec<MuscleVolume> {
    program
        .muscles
        .iter()
        .filter(|m| m.tracked)
        .map(|m| {
            let (low, high) = program.band(&m.key);
            MuscleVolume {
                completed_sets_7d: sets.get(&m.key).copied().unwrap_or(0.0),
                target_low: low,
                target_high: high,
                key: m.key.clone(),
            }
        })
        .collect()
}

/// The tracked muscles a list of lifts trains — some lift counts at least
/// `recovery.min_credit` of a set for it — each with the sets one pass
/// through the lifts gives it (`rotation_check.sets_per_lift` a lift, each
/// lift once), in the order the lifts first train them.
pub fn trained_muscles(program: &Program, exercises: &[String]) -> Vec<(String, f32)> {
    let per_lift = program.rotation_check.sets_per_lift;
    let tracked: Vec<String> = program
        .muscles
        .iter()
        .filter(|m| m.tracked)
        .map(|m| m.key.clone())
        .collect();
    let mut seen: Vec<&String> = Vec::new();
    let mut out: Vec<(String, f32)> = Vec::new();
    let mut main: Vec<String> = Vec::new();
    for ex in exercises {
        if seen.contains(&ex) {
            continue;
        }
        seen.push(ex);
        for (muscle, weight) in program.weights(ex) {
            if !tracked.contains(&muscle) {
                continue;
            }
            if weight >= program.recovery.min_credit && !main.contains(&muscle) {
                main.push(muscle.clone());
            }
            match out.iter_mut().find(|(m, _)| *m == muscle) {
                Some((_, sets)) => *sets += weight * per_lift,
                None => out.push((muscle, weight * per_lift)),
            }
        }
    }
    out.retain(|(m, _)| main.contains(m));
    out.sort_by_key(|(m, _)| main.iter().position(|k| k == m));
    out
}
