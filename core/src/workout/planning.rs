//! Laying out a flat-set workout. A workout is an ordered list of
//! ProposedSets; "the sets for one exercise" is derived, never stored.
//! Each lift's block is laid out from its recorded decision (`layout`). Four
//! operations cover everything the app can do to a plan mid-session: add
//! exercises, adjust a weight, remove an exercise, reorder blocks — plus
//! the calibration ramp's appends (`rungs` has their weights), which the
//! reducer drives. Grouping lifts is in `groups`.

use super::*;
use crate::collections::{FastMap, FastSet};
use crate::history::done_set_ids;
use crate::ids::Ids;
use crate::pb::{
    ExerciseDecision, ExerciseLog, Measure, SetRole, SetStyle, WeightChange, WeightChangeCause,
};
use crate::program::Program;
use crate::weight_units::AppWeightUnit;

mod groups;
mod layout;
mod rungs;
#[cfg(test)]
mod tests;

pub use groups::{apply_group_exercises, apply_ungroup_exercises};
pub use layout::{calibration_set, dress, scaled, share, working_sets_after_calibration};
pub use rungs::{
    answered_calibration_weight, jumped_calibration_weight, next_calibration_weight,
    stepped_down_calibration_weight,
};

use layout::{block_sets, warmup_sets};

/// Splice `sets` in straight after the set `after_id`, ahead of whatever
/// follows it (another exercise's block included), and renumber. Falls
/// back to the end when the anchor is missing.
pub fn insert_sets_after(workout_ref: &mut WorkoutRecord, after_id: &str, sets: Vec<ProposedSet>) {
    let at = workout_ref
        .proposed_sets
        .iter()
        .position(|s| s.id == after_id)
        .map(|idx| idx + 1)
        .unwrap_or(workout_ref.proposed_sets.len());
    workout_ref.proposed_sets.splice(at..at, sets);
    workout_ref.renumber_sets();
}

/// Plan ops only make sense on a live workout.
fn require_open_workout(workout_ref: &WorkoutRecord) -> Result<(), WorkoutError> {
    if workout_ref.workout.ended_at_ms > 0 {
        return Err(WorkoutError::FailedPrecondition("Workout already ended"));
    }
    Ok(())
}

/// Append one block per decision at the end of the workout, each starting
/// its lift's weight log.
pub fn apply_add_exercises(
    workout_ref: &mut WorkoutRecord,
    decisions: &[ExerciseDecision],
    unit: AppWeightUnit,
    ids: &mut Ids,
) -> Result<(), WorkoutError> {
    require_open_workout(workout_ref)?;
    let workout_id = workout_ref.workout.id.clone();
    let program = workout_ref.program.clone();
    for decision in decisions {
        if decision.exercise.is_empty() {
            continue;
        }
        let generated = block_sets(&program, &workout_id, decision, unit, ids);
        workout_ref.proposed_sets.extend(generated);
        workout_ref.exercise_logs.push(ExerciseLog {
            decision: Some(decision.clone()),
            ..Default::default()
        });
    }
    workout_ref.renumber_sets();
    Ok(())
}

/// Move an exercise's remaining working sets to a new weight, in place, and
/// regenerate its pending warmups for it, logging the change at `at`.
/// Completed sets are untouched: N completed warmups consume the first
/// (lightest) N rungs of the fresh ladder, and no recalculated rung sits at
/// or below a warmup already done.
pub fn apply_adjust_exercise_weight(
    workout_ref: &mut WorkoutRecord,
    req: &ExerciseAdjusted,
    unit: AppWeightUnit,
    ids: &mut Ids,
    at: i64,
) -> Result<(), WorkoutError> {
    require_open_workout(workout_ref)?;
    if !(0.0..=2000.0).contains(&req.working_weight) {
        return Err(WorkoutError::FailedPrecondition("Weight out of range"));
    }
    if !(0..=100).contains(&req.target_reps) {
        return Err(WorkoutError::FailedPrecondition("Reps out of range"));
    }
    if !(0..=MAX_WORKING_SETS).contains(&req.sets) {
        return Err(WorkoutError::FailedPrecondition("Sets out of range"));
    }
    // On a lift still ramping this moves the pending rung: the ramp goes
    // on from the weight given, and the reps decide where it stops.
    apply_target_reps(workout_ref, req);
    let exercise = req.exercise.as_str();
    let program = workout_ref.program.clone();
    let lifts_measure = workout_ref.decision(exercise).map(|d| d.measure);
    let done = done_set_ids(&workout_ref.completed_sets);
    let before = workout_ref.planned_weight(exercise);

    // Working sets move in place — same count, same reps, same rest — each
    // to its share of the new weight (a back-off, a drop, a pyramid step).
    let mut rest = None;
    let mut dressed: Option<ProposedSet> = None;
    let mut from_set_id = String::new();
    for set in workout_ref
        .proposed_sets
        .iter_mut()
        .filter(|s| s.exercise == exercise && !s.warmup && !s.cancelled)
    {
        rest.get_or_insert(set.rest_seconds);
        dressed.get_or_insert_with(|| set.clone());
        if !done.contains(&set.id) {
            set.target_weight = scaled(
                &program,
                exercise,
                req.working_weight,
                share(set.fraction),
                unit,
            );
            set.own_weight = false;
            if from_set_id.is_empty() {
                from_set_id = set.id.clone();
            }
        }
    }
    let rest = rest.unwrap_or(0);
    workout_ref.move_lift_weight(exercise, req.working_weight);
    workout_ref.log_change(
        exercise,
        WeightChange {
            at_ms: at,
            from_set_id,
            before,
            after: req.working_weight,
            cause: WeightChangeCause::UserAdjust as i32,
        },
    );
    apply_set_count(workout_ref, req, ids);

    // Warmups regenerate only while some are still pending; once you're past
    // warming up there is nothing to recalculate.
    let pending_warmups = workout_ref
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == exercise && s.warmup && !s.cancelled && !done.contains(&s.id))
        .count();
    if pending_warmups == 0 {
        workout_ref.renumber_sets();
        return Ok(());
    }

    // Two guards, both driven by what was actually lifted: the pending
    // ladder keeps only as many rungs as are still pending (completed
    // warmups consumed the lightest ones), and no recalculated rung sits at
    // or below a warmup already done. The skip
    // is derived from the pending count rather than the completed count so
    // a re-added exercise (whose earlier block completed its whole ladder)
    // still gets its fresh rungs recalculated instead of deleted.
    let max_done_weight = workout_ref
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == exercise && s.warmup && done.contains(&s.id))
        .map(|s| s.target_weight)
        .fold(f32::MIN, f32::max);
    let has_done_warmup = max_done_weight > f32::MIN;

    let ladder = warmup_sets(
        &program,
        &req.workout_id,
        exercise,
        req.working_weight,
        rest,
        unit,
    );
    let skip = ladder.len().saturating_sub(pending_warmups);
    let mut fresh_rungs: Vec<ProposedSet> = ladder
        .into_iter()
        .skip(skip)
        .filter(|s| !has_done_warmup || s.target_weight > max_done_weight + 1e-3)
        .collect();
    for set in &mut fresh_rungs {
        set.id = ids.new_id();
        // The lift's own: what its number counts, sides, tempo, its group.
        if let Some(like) = &dressed {
            set.measure = lifts_measure.unwrap_or(like.measure);
            set.per_side = like.per_side;
            set.tempo = like.tempo.clone();
            set.group = like.group.clone();
        }
    }

    // Splice: the fresh rungs take the position of the first pending warmup;
    // every old pending warmup goes away (never lifted, safe to hard-remove).
    let mut out = Vec::with_capacity(workout_ref.proposed_sets.len());
    let mut inserted = false;
    for set in workout_ref.proposed_sets.drain(..) {
        let pending_warmup =
            set.exercise == exercise && set.warmup && !set.cancelled && !done.contains(&set.id);
        if pending_warmup {
            if !inserted {
                out.extend(fresh_rungs.iter().cloned());
                inserted = true;
            }
            continue;
        }
        out.push(set);
    }
    workout_ref.proposed_sets = out;
    workout_ref.renumber_sets();
    Ok(())
}

/// The most working sets an exercise can be given by hand.
pub const MAX_WORKING_SETS: i32 = 20;

/// A set count given with the adjust: the exercise has that many working
/// sets from here on. More are copies of its last one, straight after it,
/// at the weight and reps just set; fewer cancels its last undone ones.
/// A set already done stays, so the count never goes under those; an
/// exercise still ramping has no working sets to count and is left alone.
fn apply_set_count(workout_ref: &mut WorkoutRecord, req: &ExerciseAdjusted, ids: &mut Ids) {
    if req.sets <= 0 {
        return;
    }
    let done = done_set_ids(&workout_ref.completed_sets);
    let working: Vec<usize> = workout_ref
        .proposed_sets
        .iter()
        .enumerate()
        .filter(|(_, s)| s.exercise == req.exercise && s.is_working() && !s.cancelled)
        .map(|(i, _)| i)
        .collect();
    let Some(&last) = working.last() else {
        return;
    };
    let wanted = req.sets as usize;
    if wanted > working.len() {
        let mut set = workout_ref.proposed_sets[last].clone();
        set.target_weight = req.working_weight;
        if req.target_reps > 0 {
            set.target_reps = req.target_reps;
        }
        set.skipped = false;
        for n in 0..wanted - working.len() {
            set.id = ids.new_id();
            workout_ref.proposed_sets.insert(last + 1 + n, set.clone());
        }
    } else {
        let mut extra = working.len() - wanted;
        for &i in working.iter().rev() {
            if extra == 0 {
                break;
            }
            let set = &mut workout_ref.proposed_sets[i];
            if !done.contains(&set.id) {
                set.cancelled = true;
                extra -= 1;
            }
        }
    }
    workout_ref.renumber_sets();
}

/// A rep target given with the adjust: every working set of the exercise
/// still to do takes it. Rungs and warmups keep theirs.
fn apply_target_reps(workout_ref: &mut WorkoutRecord, req: &ExerciseAdjusted) {
    if req.target_reps <= 0 {
        return;
    }
    let done = done_set_ids(&workout_ref.completed_sets);
    for set in workout_ref.proposed_sets.iter_mut().filter(|s| {
        s.exercise == req.exercise && s.is_working() && !s.cancelled && !done.contains(&s.id)
    }) {
        set.target_reps = req.target_reps;
    }
}

/// Cancel an exercise's pending sets. Completed sets stay — the work happened.
pub fn apply_remove_exercise(
    workout_ref: &mut WorkoutRecord,
    req: &ExerciseRemoved,
) -> Result<(), WorkoutError> {
    require_open_workout(workout_ref)?;
    let done = done_set_ids(&workout_ref.completed_sets);
    for set in workout_ref
        .proposed_sets
        .iter_mut()
        .filter(|s| s.exercise == req.exercise && !done.contains(&s.id))
    {
        set.cancelled = true;
    }
    Ok(())
}

/// Reorder the exercise blocks: listed exercises take the given order; anything
/// unlisted keeps its relative order after them. Stable within a block.
pub fn apply_reorder_exercises(
    workout_ref: &mut WorkoutRecord,
    req: &ExercisesReordered,
) -> Result<(), WorkoutError> {
    require_open_workout(workout_ref)?;
    let rank: FastMap<&str, usize> = req
        .exercises
        .iter()
        .enumerate()
        .map(|(idx, exercise)| (exercise.as_str(), idx))
        .collect();
    workout_ref.proposed_sets.sort_by_key(|s| {
        (
            rank.get(s.exercise.as_str()).copied().unwrap_or(usize::MAX),
            s.workout_order,
        )
    });
    workout_ref.renumber_sets();
    Ok(())
}

/// How often a set on an interval may start: 10 seconds to 10 minutes.
pub const EVERY_SECONDS: std::ops::RangeInclusive<i32> = 10..=600;
/// How long one paced rep may take: 1 to 30 seconds.
pub const REP_MS: std::ops::RangeInclusive<i32> = 1_000..=30_000;

/// Whether what a set is given is in range: an interval and a pace are 0
/// (none) or in theirs, a measure and a style ones this core knows.
pub fn in_range(
    measure: Option<i32>,
    every_seconds: Option<i32>,
    rep_ms: Option<i32>,
    style: Option<i32>,
) -> bool {
    measure.is_none_or(|m| Measure::try_from(m).is_ok())
        && every_seconds.is_none_or(|s| s == 0 || EVERY_SECONDS.contains(&s))
        && rep_ms.is_none_or(|ms| ms == 0 || REP_MS.contains(&ms))
        && style.is_none_or(|s| SetStyle::try_from(s).is_ok())
}

/// Undone sets changed one by one; a rest for a done set is the rest after
/// it, from when it ended. A set it doesn't have, a change to a done set
/// other than its rest, or a number out of range changes nothing.
pub fn apply_plan_sets(
    workout_ref: &mut WorkoutRecord,
    req: &SetsPlanned,
    unit: AppWeightUnit,
) -> Result<(), WorkoutError> {
    require_open_workout(workout_ref)?;
    if req
        .lifts
        .iter()
        .any(|l| !(0.0..=2000.0).contains(&l.weight))
    {
        return Err(WorkoutError::FailedPrecondition("Out of range"));
    }
    let done = done_set_ids(&workout_ref.completed_sets);
    let program = workout_ref.program.clone();
    for change in &req.sets {
        let lift_weight = workout_ref
            .proposed_sets
            .iter()
            .find(|s| s.id == change.proposed_set_id)
            .map_or(0.0, |s| workout_ref.planned_weight(&s.exercise));
        let lifts_measure = workout_ref
            .proposed_sets
            .iter()
            .find(|s| s.id == change.proposed_set_id)
            .and_then(|s| workout_ref.decision(&s.exercise).map(|d| d.measure));
        let Some(set) = workout_ref
            .proposed_sets
            .iter_mut()
            .find(|s| s.id == change.proposed_set_id)
        else {
            return Err(WorkoutError::FailedPrecondition("Proposed set not found"));
        };
        if change
            .target_weight
            .is_some_and(|w| !(0.0..=2000.0).contains(&w))
            || change.target_reps.is_some_and(|r| !(0..=1000).contains(&r))
            || change
                .rest_seconds
                .is_some_and(|r| !(0..=3600).contains(&r))
            || change.tempo.as_ref().is_some_and(|t| t.len() > 20)
            || !in_range(
                change.measure,
                change.every_seconds,
                change.rep_ms,
                change.style,
            )
        {
            return Err(WorkoutError::FailedPrecondition("Out of range"));
        }
        if let Some(rest) = change.rest_seconds {
            set.rest_seconds = rest;
            set.rest_fixed = true;
        }
        if done.contains(&set.id) {
            let only_rest = SetPlanned {
                proposed_set_id: change.proposed_set_id.clone(),
                rest_seconds: change.rest_seconds,
                ..Default::default()
            };
            if *change != only_rest {
                return Err(WorkoutError::FailedPrecondition(
                    "A done set changes only by correcting it",
                ));
            }
            if let Some(rest) = change.rest_seconds {
                for c in workout_ref
                    .completed_sets
                    .iter_mut()
                    .filter(|c| c.proposed_set_id == change.proposed_set_id && c.ended_at_ms > 0)
                {
                    c.rest_until_ms = c.ended_at_ms.saturating_add(i64::from(rest) * 1000);
                }
            }
            continue;
        }
        if let Some(weight) = change.target_weight {
            set.target_weight = weight;
            let lifts = scaled(
                &program,
                &set.exercise,
                lift_weight,
                share(set.fraction),
                unit,
            );
            set.own_weight = (weight - lifts).abs() > 0.05;
            set.miss_from.clear();
            set.weight_before_miss = 0.0;
        }
        if let Some(reps) = change.target_reps {
            set.target_reps = reps;
        }
        if let Some(amrap) = change.amrap {
            set.role = match (amrap, set.role()) {
                (true, _) => SetRole::Amrap as i32,
                (false, SetRole::Amrap) => SetRole::Unspecified as i32,
                (false, role) => role as i32,
            };
        }
        if let Some(tempo) = &change.tempo {
            set.tempo = tempo.clone();
        }
        if let Some(measure) = change.measure {
            set.measure = measure;
            if set.measure() != Measure::Unspecified {
                set.rep_ms = 0;
                set.style = SetStyle::Unspecified as i32;
            }
        }
        if let Some(every) = change.every_seconds {
            set.every_seconds = every;
        }
        if let Some(rep_ms) = change.rep_ms {
            set.rep_ms = rep_ms;
        }
        if let Some(style) = change.style {
            set.style = style;
        }
        if change.measure.is_some() || change.style.is_some() {
            set.mark_off_measure(lifts_measure.unwrap_or_default());
        }
        if let Some(skipped) = change.skipped {
            set.skipped = skipped;
        }
        if let Some(cancelled) = change.cancelled {
            set.cancelled = cancelled;
            if cancelled && workout_ref.workout.lifting_set_id == set.id {
                workout_ref.workout.lifting_set_id.clear();
                workout_ref.workout.lifting_started_at_ms = 0;
            }
        }
    }
    // Last: a set's own weight is told from the lift's as it was.
    for lift in &req.lifts {
        workout_ref.set_lift_weight(&lift.exercise, lift.weight);
    }
    Ok(())
}
