//! What each thing done to a set makes of the workout: started, done,
//! corrected, undone, its warmups skipped. A done set's rest and what a
//! miss changes are decided here; what it leads to is in `ramp`, what it
//! asks in `questions`, and how the workout then stands in `state`.

use super::planning::scaled;
use super::*;
use crate::history::done_set_ids;
use crate::ids::{derived_id, Ids};
use crate::pb::{LiftAnswer, OnMiss, RepsLeft, WeightChange, WeightChangeCause, Workout};
use crate::program::Program;
use crate::progress::is_done;
use crate::weight_units::AppWeightUnit;

mod questions;
mod ramp;
mod state;
#[cfg(test)]
mod tests;

pub use questions::{
    apply_answer_effort_to_active, apply_answer_lift_to_active, apply_answer_rung_to_active,
    lift_asks, lift_done,
};
pub use ramp::rung_append_lifted;
pub use state::{get_workout_response_from_active, start_workout_response_from_active};

use ramp::{resettle_rung, rung_of, settle_rung, take_back_append};

pub fn is_final_set_of_exercise_after_completion(
    proposed_set_id: &str,
    proposed_sets: &[ProposedSet],
    completed_sets: &[CompletedSet],
) -> bool {
    let Some(current) = proposed_sets
        .iter()
        .find(|set| set.id == proposed_set_id && !set.cancelled)
    else {
        return false;
    };

    let exercise = current.exercise.as_str();
    // A lift in a group goes on to the next lift of the round, not to a new
    // lift: it's the last only when the whole group is done.
    let together = |set: &ProposedSet| {
        set.exercise == exercise || (!current.group.is_empty() && set.group == current.group)
    };

    // Finishing a working set puts the exercise's undone warmups behind
    // you (`is_passed_warmup`): they don't keep it open.
    !proposed_sets
        .iter()
        .filter(|set| {
            together(set)
                && !set.cancelled
                && set.id != proposed_set_id
                && (current.warmup || !set.warmup)
        })
        .any(|set| !is_done(&set.id, completed_sets))
}

/// Skip a warmup, or (no set named) all of the exercise's undone warmups:
/// they are marked skipped.
/// Nothing is removed; they stay in the plan, nothing waits on them
/// (`is_passed_warmup`), and doing one later still records it.
pub fn apply_skip_warmups_to_active(workout_ref: &mut WorkoutRecord, req: &WarmupsSkipped) {
    let done = done_set_ids(&workout_ref.completed_sets);
    for set in workout_ref.proposed_sets.iter_mut().filter(|s| {
        s.exercise == req.exercise
            && s.warmup
            && !s.cancelled
            && !done.contains(s.id.as_str())
            && (req.proposed_set_id.is_empty() || s.id == req.proposed_set_id)
    }) {
        set.skipped = true;
    }
}

/// Begin a set: the workout is LIFTING it until its Done. An open question
/// is passed over first (`ramp::pass_over_question`), as for Done. Starting a set already being lifted keeps its first start;
/// starting another moves the start; a done, cancelled or unknown set is a
/// no-op.
pub fn apply_start_set_to_active(
    workout_ref: &mut WorkoutRecord,
    req: &SetStarted,
    unit: AppWeightUnit,
) {
    let pending = workout_ref
        .proposed_sets
        .iter()
        .any(|p| p.id == req.proposed_set_id && !p.cancelled)
        && !workout_ref
            .completed_sets
            .iter()
            .any(|c| c.proposed_set_id == req.proposed_set_id);
    if !pending || workout_ref.workout.lifting_set_id == req.proposed_set_id {
        return;
    }
    ramp::pass_over_question(workout_ref, unit, req.started_at_ms);
    workout_ref.workout.lifting_set_id = req.proposed_set_id.clone();
    workout_ref.workout.lifting_started_at_ms = req.started_at_ms;
}

/// Log a set as done. A calibration rung settles there and then: it
/// appends the next rung or the working sets, in [unit].
pub fn apply_complete_set_to_active(
    workout_ref: &mut WorkoutRecord,
    req: &SetCompleted,
    unit: AppWeightUnit,
    ids: &mut Ids,
) {
    // Done is idempotent: a set already logged is never logged twice (a
    // re-sent watch intent, a double tap that raced the snapshot).
    if workout_ref
        .completed_sets
        .iter()
        .any(|c| c.proposed_set_id == req.proposed_set_id)
    {
        return;
    }
    let proposed = match workout_ref
        .proposed_sets
        .iter()
        .find(|p| p.id == req.proposed_set_id && !p.cancelled)
        .cloned()
    {
        Some(p) => p,
        // Set gone (skipped/cancelled, or a stale/duplicate at-least-once intent). No-op
        // rather than erroring — erroring permanently desynced the watch. The next snapshot
        // reconciles the watch to the real state.
        None => return,
    };
    let ended_at_ms = req.completed_at_ms;
    ramp::pass_over_question(workout_ref, unit, ended_at_ms);
    let is_final_set_of_exercise = is_final_set_of_exercise_after_completion(
        &req.proposed_set_id,
        &workout_ref.proposed_sets,
        &workout_ref.completed_sets,
    );
    // The set's start, if it was started; any Done ends the lifting.
    let started_at_ms = if workout_ref.workout.lifting_set_id == req.proposed_set_id {
        workout_ref.workout.lifting_started_at_ms
    } else {
        0
    };
    // A full calibration rung holds its rest until the "how was that" answer
    // sets it (apply_answer_rung_to_active): Easy a short 30 s, Hard the usual.
    let awaits_answer = proposed.calibration && req.actual_reps >= proposed.target_reps;
    let rest_until_ms = if awaits_answer {
        0
    } else {
        rest_until_ms(
            &workout_ref.program,
            &proposed,
            is_final_set_of_exercise,
            started_at_ms,
            ended_at_ms,
            req.actual_reps,
        )
    };
    workout_ref.workout.lifting_set_id.clear();
    workout_ref.workout.lifting_started_at_ms = 0;
    let completed_set_id = ids.new_id();
    workout_ref.completed_sets.push(CompletedSet {
        id: completed_set_id.clone(),
        workout_id: req.workout_id.clone(),
        proposed_set_id: req.proposed_set_id.clone(),
        actual_reps: req.actual_reps,
        actual_weight: req.actual_weight,
        ended_at_ms,
        rest_until_ms,
        started_at_ms,
        reps_left: RepsLeft::Unspecified as i32,
        jump_lb: 0.0,
    });
    // A calibration rung settles when done (`would_append`) — but a full rung
    // waits for its answer first, so the next rung never loads into the workout
    // before the person says how it went.
    if proposed.calibration && !awaits_answer {
        settle_rung(workout_ref, &completed_set_id, unit, ended_at_ms);
    }
    apply_on_miss(workout_ref, &req.proposed_set_id, unit, ended_at_ms);
}

/// The set's rule for a miss, when it has one and `reps` miss its target.
/// Warmups and ramp sets never miss this way.
fn miss_rule(proposed: &ProposedSet, reps: i32) -> Option<&OnMiss> {
    proposed.on_miss.as_ref().filter(|_| {
        !proposed.warmup
            && !proposed.calibration
            && !proposed.off_measure
            && reps < proposed.target_reps
    })
}

/// Bring the lift in line with whether `set_id` is a miss now: missed, its
/// rule lightens (`fraction`) or drops (`stop`) the lift's sets still to
/// do, each marked with it; put back to every rep, or undone, they're as
/// they were (any done since stay done). Folding the same facts always
/// gives the same sets: it reads only the record.
fn apply_on_miss(workout_ref: &mut WorkoutRecord, set_id: &str, unit: AppWeightUnit, at: i64) {
    let Some(proposed) = workout_ref
        .proposed_sets
        .iter()
        .find(|p| p.id == set_id)
        .cloned()
    else {
        return;
    };
    let Some(rule) = proposed.on_miss else {
        return;
    };
    let missed = workout_ref.completed_sets.iter().any(|c| {
        c.proposed_set_id == set_id
            && c.ended_at_ms != 0
            && miss_rule(&proposed, c.actual_reps).is_some()
    });
    let applied = workout_ref
        .proposed_sets
        .iter()
        .any(|s| s.miss_from == set_id);
    if missed == applied {
        return;
    }
    let done = done_set_ids(&workout_ref.completed_sets);
    let program = workout_ref.program.clone();
    let mut moved: Option<(f32, f32)> = None;
    for s in workout_ref.proposed_sets.iter_mut() {
        if missed {
            let later = s.exercise == proposed.exercise
                && s.workout_order > proposed.workout_order
                && !s.warmup
                && !s.calibration
                && !s.cancelled
                && s.miss_from.is_empty()
                && !done.contains(s.id.as_str());
            if !later {
                continue;
            }
            s.miss_from = set_id.to_string();
            if rule.stop {
                s.cancelled = true;
            } else if rule.fraction > 0.0 {
                let lighter = scaled(&program, &s.exercise, s.target_weight, rule.fraction, unit);
                moved.get_or_insert((s.target_weight, lighter));
                s.weight_before_miss = s.target_weight;
                s.target_weight = lighter;
            }
        } else if s.miss_from == set_id {
            s.miss_from.clear();
            if rule.stop {
                s.cancelled = false;
            } else if s.weight_before_miss > 0.0 {
                if !done.contains(s.id.as_str()) {
                    moved.get_or_insert((s.target_weight, s.weight_before_miss));
                    s.target_weight = s.weight_before_miss;
                }
                s.weight_before_miss = 0.0;
            }
        }
    }
    if let Some((before, after)) = moved {
        workout_ref.log_change(
            &proposed.exercise,
            WeightChange {
                at_ms: at,
                from_set_id: set_id.to_string(),
                before,
                after,
                cause: WeightChangeCause::Miss as i32,
            },
        );
    }
}

/// How long to rest after a set: its own rest, or the program's short
/// between-exercise rest after an exercise's final set. A calibration rung
/// always rests its own — the ramp continues after it, so it is never
/// final.
fn rest_seconds_after(program: &Program, proposed: &ProposedSet, is_final: bool) -> i64 {
    if is_final && !proposed.calibration && !proposed.rest_fixed {
        return program.end_of_exercise_rest_seconds;
    }
    proposed.rest_seconds as i64
}

/// The rest under way at `at`: the last done set's, while it lasts, with
/// when the usual rule ends it in this plan (`None` if its set is gone).
pub fn rest_under_way(workout_ref: &WorkoutRecord, at: i64) -> Option<(usize, i64, i64)> {
    let (i, done) = workout_ref
        .completed_sets
        .iter()
        .enumerate()
        .filter(|(_, c)| c.ended_at_ms > 0)
        .max_by_key(|(_, c)| c.ended_at_ms)?;
    if done.rest_until_ms <= at {
        return None;
    }
    let proposed = workout_ref
        .proposed_sets
        .iter()
        .find(|p| p.id == done.proposed_set_id)?;
    let is_final = is_final_set_of_exercise_after_completion(
        &done.proposed_set_id,
        &workout_ref.proposed_sets,
        &workout_ref.completed_sets,
    );
    let by_rule = rest_until_ms(
        &workout_ref.program,
        proposed,
        is_final,
        done.started_at_ms,
        done.ended_at_ms,
        done.actual_reps,
    );
    Some((i, done.rest_until_ms, by_rule))
}

/// When the rest after a set ends: its rest from when it ended, or, for an
/// EMOM set that isn't its lift's last, its interval from when it started
/// (from its end, if it was done without a start).
fn rest_until_ms(
    program: &Program,
    proposed: &ProposedSet,
    is_final: bool,
    started_at_ms: i64,
    ended_at_ms: i64,
    reps: i32,
) -> i64 {
    let usual = usual_rest_until(program, proposed, is_final, started_at_ms, ended_at_ms);
    // A miss rests what the program says after one, if it says: more, never
    // less, than the set's usual rest.
    match miss_rule(proposed, reps)
        .map(|m| m.rest_seconds)
        .filter(|r| *r > 0)
    {
        Some(rest) => usual.max(ended_at_ms.saturating_add(i64::from(rest) * 1000)),
        None => usual,
    }
}

fn usual_rest_until(
    program: &Program,
    proposed: &ProposedSet,
    is_final: bool,
    started_at_ms: i64,
    ended_at_ms: i64,
) -> i64 {
    if proposed.every_seconds > 0 && !is_final {
        let from = if started_at_ms > 0 {
            started_at_ms
        } else {
            ended_at_ms
        };
        return from
            .saturating_add(i64::from(proposed.every_seconds) * 1000)
            .max(ended_at_ms);
    }
    ended_at_ms.saturating_add(rest_seconds_after(program, proposed, is_final).saturating_mul(1000))
}

/// Correct a done set after the fact: reps and weight change, the rest is
/// recomputed from `ended_at_ms` by the same rule Done used, and a weight
/// fixed is logged at `at` (a CORRECTION). An unknown set is a no-op.
pub fn apply_edit_completed_set_to_active(
    workout_ref: &mut WorkoutRecord,
    req: &SetEdited,
    unit: AppWeightUnit,
    at: i64,
) -> Result<(), WorkoutError> {
    if req.actual_reps < 0 {
        return Err(WorkoutError::FailedPrecondition("Reps out of range"));
    }
    if !(0.0..=2000.0).contains(&req.actual_weight) {
        return Err(WorkoutError::FailedPrecondition("Weight out of range"));
    }
    let Some(idx) = workout_ref
        .completed_sets
        .iter()
        .position(|c| c.id == req.completed_set_id && c.ended_at_ms != 0)
    else {
        return Ok(());
    };
    let proposed_id = workout_ref.completed_sets[idx].proposed_set_id.clone();
    let Some(proposed) = workout_ref
        .proposed_sets
        .iter()
        .find(|p| p.id == proposed_id)
        .cloned()
    else {
        return Ok(());
    };
    let is_final = is_final_set_of_exercise_after_completion(
        &proposed_id,
        &workout_ref.proposed_sets,
        &workout_ref.completed_sets,
    );
    let program = workout_ref.program.clone();
    let set = &mut workout_ref.completed_sets[idx];
    let weight_before = set.actual_weight;
    // A rung corrected to a miss ran to failure: it had nothing left.
    if req.actual_reps < proposed.target_reps {
        set.reps_left = RepsLeft::Unspecified as i32;
        set.jump_lb = 0.0;
    }
    set.actual_reps = req.actual_reps;
    set.actual_weight = req.actual_weight;
    set.rest_until_ms = rest_until_ms(
        &program,
        &proposed,
        is_final,
        set.started_at_ms,
        set.ended_at_ms,
        req.actual_reps,
    );
    let ended_at_ms = set.ended_at_ms;
    workout_ref.log_change(
        &proposed.exercise,
        WeightChange {
            at_ms: at,
            from_set_id: proposed.id.clone(),
            before: weight_before,
            after: req.actual_weight,
            cause: WeightChangeCause::Correction as i32,
        },
    );
    // A rung's reps decide what follows it: settle it again on the new count.
    if proposed.calibration {
        resettle_rung(workout_ref, &req.completed_set_id, unit, ended_at_ms);
    }
    apply_on_miss(workout_ref, &proposed_id, unit, at);
    Ok(())
}

pub fn apply_delete_completed_set_to_active(
    workout_ref: &mut WorkoutRecord,
    req: &SetUndone,
    unit: AppWeightUnit,
    at: i64,
) {
    let rung = rung_of(workout_ref, &req.completed_set_id);
    let undone_set = workout_ref
        .completed_sets
        .iter()
        .find(|c| c.workout_id == req.workout_id && c.id == req.completed_set_id)
        .map(|c| c.proposed_set_id.clone());
    workout_ref
        .completed_sets
        .retain(|c| !(c.workout_id == req.workout_id && c.id == req.completed_set_id));
    // Undone, it isn't a miss: what its miss changed goes back.
    if let Some(set_id) = undone_set {
        apply_on_miss(workout_ref, &set_id, unit, at);
        // Its lift isn't over any more, so how it went is asked again.
        let lift = workout_ref
            .proposed_sets
            .iter()
            .find(|s| s.id == set_id && s.is_working())
            .map(|s| s.exercise.clone());
        if let Some(lift) = lift {
            workout_ref.answer_lift(&lift, LiftAnswer::Unspecified);
        }
    }
    // An undone rung takes back what it appended while none of it is
    // lifted: done again, it appends afresh, never a second time.
    if rung.is_some() {
        take_back_append(workout_ref, &req.completed_set_id);
    }
}
