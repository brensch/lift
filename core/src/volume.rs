//! Weekly volume per muscle; the template suggestion built on it is in
//! `suggest`.
//!
//! Volume is the clearest dose-response lever in hypertrophy training, so
//! the app makes it visible: weighted hard sets per muscle over the
//! program's window (`volume.window_days`), against its band
//! (`target_low`–`target_high`). A completed working set counts what its
//! lift's weights say for each muscle (`Program::weights`: 1 is a whole
//! set); warmups and cancelled sets count 0.
//!
//! Sets are counted per small muscle, and the account's muscle groups say
//! how far along each is (`crate::muscles`). A programme of the schema
//! before counts for its own groups instead, and has no small muscles.

use crate::collections::FastMap;
use std::collections::BTreeMap;

use crate::history::WorkoutRecord;
use crate::muscles::MuscleGroups;
use crate::pb::MuscleVolume;
use crate::plan::DAY_MS;
use crate::program::{Context, Next, Program, WorkoutDef};

mod suggest;
#[cfg(test)]
mod tests;

pub use suggest::{suggest, suggest_template, upcoming, Standing, Suggestion};

/// Weighted hard sets per muscle in the program's window, by key. Counts
/// completed, non-warmup, non-cancelled sets from every workout in the
/// window — the in-progress one included, so the display moves while you
/// train. Calibration rungs count as warmups; drops and minis part of a set.
pub fn weekly_sets(
    program: &Program,
    history: &[impl AsRef<WorkoutRecord>],
    now_ms: i64,
) -> BTreeMap<String, f32> {
    let cutoff = now_ms - program.volume.window_days * DAY_MS;
    sets_done(program, history, cutoff)
}

/// The same for every set that ended after `cutoff` (unix ms).
pub fn sets_done(
    program: &Program,
    history: &[impl AsRef<WorkoutRecord>],
    cutoff: i64,
) -> BTreeMap<String, f32> {
    let mut sets: BTreeMap<String, f32> = BTreeMap::new();
    for (_, muscle, credit) in dated_sets_after(program, history, cutoff) {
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

/// What each exercise's sets that ended after `cutoff` (unix ms) came to: its
/// key, how many there were, and the sets they count for each muscle.
pub fn by_exercise(
    program: &Program,
    history: &[impl AsRef<WorkoutRecord>],
    cutoff: i64,
) -> Vec<(String, i32, BTreeMap<String, f32>)> {
    let mut shares: BTreeMap<&str, (i32, f32)> = BTreeMap::new();
    for record in history.iter().map(AsRef::as_ref) {
        counted_sets(program, record, cutoff, |_, exercise, share| {
            let (sets, sum) = shares.entry(exercise).or_default();
            *sets += i32::from(share >= 1.0);
            *sum += share;
        });
    }
    shares
        .into_iter()
        .map(|(exercise, (sets, sum))| {
            let weights = program.weights(exercise).into_iter();
            let counted = weights.map(|(m, amount)| (m, amount * sum)).collect();
            (exercise.to_string(), sets, counted)
        })
        .collect()
}

/// Each set of `record` that counts and ended after `cutoff`: when, the
/// exercise, and how much of a set it is.
fn counted_sets<'r>(
    program: &Program,
    record: &'r WorkoutRecord,
    cutoff: i64,
    mut each: impl FnMut(i64, &'r str, f32),
) {
    let mut counted = record
        .completed_sets
        .iter()
        .filter(|c| c.ended_at_ms > cutoff && c.ended_at_ms != 0)
        .peekable();
    // Nearly every workout there has been is before a week's cutoff.
    if counted.peek().is_none() {
        return;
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
        each(completed.ended_at_ms, &proposed.exercise, share);
    }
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
        counted_sets(program, record, cutoff, |at_ms, exercise, share| {
            let lift = weights
                .entry(exercise)
                .or_insert_with(|| program.weights(exercise));
            for (muscle, credit) in lift.iter() {
                out.push((at_ms, muscle.clone(), credit * share));
            }
        });
    }
    out
}

/// How far along each group on Home is this week, as Home shows them.
pub fn muscle_volume(
    program: &Program,
    groups: &MuscleGroups,
    history: &[impl AsRef<WorkoutRecord>],
    now_ms: i64,
) -> Vec<MuscleVolume> {
    volume_rows(program, groups, &weekly_sets(program, history, now_ms))
}

/// Every group on Home given `sets`, against its target, in order.
pub fn volume_rows(
    program: &Program,
    groups: &MuscleGroups,
    sets: &BTreeMap<String, f32>,
) -> Vec<MuscleVolume> {
    if program.small() {
        return groups
            .on_home()
            .map(|g| {
                let (low, high) = g.band(program);
                let completion = g.completion(program, sets);
                MuscleVolume {
                    completed_sets_7d: completion * low as f32,
                    target_low: low,
                    target_high: high,
                    key: g.id.clone(),
                    completion,
                }
            })
            .collect();
    }
    program
        .muscles
        .iter()
        .filter(|m| m.tracked)
        .map(|m| {
            let (low, high) = program.band(&m.key);
            let sets = sets.get(&m.key).copied().unwrap_or(0.0);
            MuscleVolume {
                completed_sets_7d: sets,
                completion: crate::muscles::complete(sets, low),
                target_low: low,
                target_high: high,
                key: m.key.clone(),
            }
        })
        .collect()
}

/// The sets one pass through a list of lifts gives each muscle
/// (`rotation_check.sets_per_lift` a lift, each lift once).
pub fn sets_given(program: &Program, exercises: &[String]) -> BTreeMap<String, f32> {
    let per_lift = program.rotation_check.sets_per_lift;
    let mut out: BTreeMap<String, f32> = BTreeMap::new();
    for (i, ex) in exercises.iter().enumerate() {
        if exercises[..i].contains(ex) {
            continue;
        }
        for (muscle, amount) in program.weights(ex) {
            *out.entry(muscle).or_insert(0.0) += amount * per_lift;
        }
    }
    out
}

/// The sets a normal week of the programme gives each muscle: each day of a
/// schedule, or its rotation gone round at `workouts` a week, each lift for
/// the sets its settings say there.
pub fn normal_week(program: &Program, workouts: f32) -> BTreeMap<String, f32> {
    let mut times: Vec<(&WorkoutDef, f32)> = Vec::new();
    if program.next == Next::Schedule && !program.schedule.is_empty() {
        let days = program.schedule.values();
        times.extend(days.filter_map(|id| Some((program.workout(id)?, 1.0))));
    } else {
        let rotation = program.workouts.iter().filter(|w| w.rotation);
        let each = workouts / rotation.clone().count().max(1) as f32;
        times.extend(rotation.map(|w| (w, each)));
    }
    let mut out: BTreeMap<String, f32> = BTreeMap::new();
    for (workout, times) in times {
        for (i, ex) in workout.exercises.iter().enumerate() {
            if workout.exercises[..i].contains(ex) {
                continue;
            }
            let context = Context {
                workout: Some(&workout.id),
                phase: None,
            };
            let sets = program.resolve(ex, context).sets as f32 * times;
            for (muscle, amount) in program.weights(ex) {
                *out.entry(muscle).or_insert(0.0) += amount * sets;
            }
        }
    }
    out
}

/// The groups on Home a list of lifts trains — some lift counts at least
/// `recovery.min_credit` of a set for it — each with the sets one pass
/// through the lifts gives it (`rotation_check.sets_per_lift` a lift, each
/// lift once), in the order the lifts first train them.
pub fn trained_muscles(
    program: &Program,
    groups: &MuscleGroups,
    exercises: &[String],
) -> Vec<(String, f32)> {
    let per_lift = program.rotation_check.sets_per_lift;
    let small = program.small();
    let tracked: Vec<String> = if small {
        groups.on_home().map(|g| g.id.clone()).collect()
    } else {
        let tracked = program.muscles.iter().filter(|m| m.tracked);
        tracked.map(|m| m.key.clone()).collect()
    };
    let mut seen: Vec<&String> = Vec::new();
    let mut out: Vec<(String, f32)> = Vec::new();
    let mut main: Vec<String> = Vec::new();
    for ex in exercises {
        if seen.contains(&ex) {
            continue;
        }
        seen.push(ex);
        let weights = if small {
            program.exercise(ex).map_or_else(Vec::new, |e| {
                let credits = groups.credits(&e.trains).into_iter();
                credits.map(|(g, sets)| (g.id.clone(), sets)).collect()
            })
        } else {
            program.weights(ex)
        };
        for (muscle, weight) in weights {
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
