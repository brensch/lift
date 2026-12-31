//! The workout as it stands, worked out from its sets: whether it is
//! ready, lifting, resting or done, the set up next, and the responses the
//! app draws it from.

use super::questions::{lift_question, rung_question};
use super::*;
use crate::progress::compute_next_up_set;

pub(super) const STATE_ALL_DONE: i32 = 1;
pub(super) const STATE_RESTING: i32 = 3;
pub(super) const STATE_READY: i32 = 5;
pub(super) const STATE_YAPPING: i32 = 6;
pub(super) const STATE_LIFTING: i32 = 7;

pub fn active_proposed_sets(proposed_sets: &[ProposedSet]) -> Vec<ProposedSet> {
    proposed_sets
        .iter()
        .filter(|set| !set.cancelled)
        .cloned()
        .collect()
}

/// The most recently finished set, by `ended_at_ms`.
fn last_done_set(completed_sets: &[CompletedSet]) -> Option<&CompletedSet> {
    completed_sets
        .iter()
        .filter(|set| set.ended_at_ms != 0)
        .max_by_key(|set| set.ended_at_ms)
}

/// The set done last, of a workout: by the order its sets were recorded. A
/// clock put back, or a watch's running behind, can stamp a later set
/// earlier; workouts started before `done_in_order` go by the stamp still.
pub(super) fn last_done(record: &WorkoutRecord) -> Option<&CompletedSet> {
    if record.done_in_order {
        let mut latest = record.completed_sets.iter().rev();
        return latest.find(|set| set.ended_at_ms != 0);
    }
    last_done_set(&record.completed_sets)
}

/// The workout's state, derived from its sets and lifting marker (see
/// `WorkoutState` in workout.proto): LIFTING while the marker points at a
/// set that is still pending; otherwise, after a done set, RESTING while its
/// rest runs and YAPPING once it has run out; READY before any set; ALL_DONE
/// with nothing left.
pub fn workout_state_snapshot(
    workout: &Workout,
    proposed_sets: &[ProposedSet],
    completed_sets: &[CompletedSet],
    now_ms: i64,
) -> WorkoutStateSnapshot {
    let proposed_active = active_proposed_sets(proposed_sets);
    let next_up_set = compute_next_up_set(&proposed_active, completed_sets);

    // A started set that is still pending is being lifted, whatever the
    // rest: the timer counts up from its start.
    if !workout.lifting_set_id.is_empty() {
        let lifting = proposed_active
            .iter()
            .find(|p| p.id == workout.lifting_set_id)
            .filter(|p| !is_done(&p.id, completed_sets));
        if let Some(set) = lifting {
            return WorkoutStateSnapshot {
                state: STATE_LIFTING,
                display_set: Some(set.clone()),
                rest_until_ms: 0,
                lifting_started_at_ms: workout.lifting_started_at_ms,
            };
        }
    }

    // Nothing left to do: the workout is finished. Resting only matters when
    // there is a next set to rest *before* — after the final set there is no set
    // to do, so we must not linger in RESTING/READY (which would offer a Done
    // button pointing at the just-finished set and log it in a loop).
    let Some(next) = next_up_set else {
        return WorkoutStateSnapshot {
            state: STATE_ALL_DONE,
            display_set: None,
            rest_until_ms: 0,
            lifting_started_at_ms: 0,
        };
    };

    // A set is up next. The state comes from one moment, when the last set was
    // done, and its prescribed rest: resting while that rest runs, yapping once
    // it has run out, and ready only before the first set. Either way
    // `display_set` is that next set — every consumer (phone bar, watch,
    // workout screen) uses display_set as the set its Done button targets, so
    // it must be the upcoming one. `rest_until_ms` is what both timers count
    // from: down to it while resting, up from it while yapping.
    if let Some(last) = last_done_set(completed_sets) {
        let rest_end = last.rest_until_ms.max(last.ended_at_ms);
        return WorkoutStateSnapshot {
            // No rest at all (straight into a drop): ready, not yapping.
            state: if last.rest_until_ms <= last.ended_at_ms {
                STATE_READY
            } else if rest_end > now_ms {
                STATE_RESTING
            } else {
                STATE_YAPPING
            },
            display_set: Some(next),
            rest_until_ms: rest_end,
            lifting_started_at_ms: 0,
        };
    }

    WorkoutStateSnapshot {
        state: STATE_READY,
        display_set: Some(next),
        rest_until_ms: 0,
        lifting_started_at_ms: 0,
    }
}

pub fn get_workout_response_from_active(active: &WorkoutRecord, now_ms: i64) -> GetWorkoutResponse {
    let state_snapshot = Some(workout_state_snapshot(
        &active.workout,
        &active.proposed_sets,
        &active.completed_sets,
        now_ms,
    ));
    let proposed_active = active_proposed_sets(&active.proposed_sets);
    let next_up_set = compute_next_up_set(&proposed_active, &active.completed_sets);
    let mut summary = crate::progress::compute_workout_summary(
        &active.workout,
        &active.proposed_sets,
        &active.completed_sets,
    );
    crate::progress::name_lifts(&mut summary, &active.program);
    let summary = Some(summary);
    let passed_warmup_ids = active
        .proposed_sets
        .iter()
        .filter(|s| {
            crate::progress::is_passed_warmup(s, &active.proposed_sets, &active.completed_sets)
        })
        .map(|s| s.id.clone())
        .collect();
    let first_time_set_ids = active
        .proposed_sets
        .iter()
        .filter(|s| crate::progress::is_first_time(s, active))
        .map(|s| s.id.clone())
        .collect();
    GetWorkoutResponse {
        rung_question_set_id: rung_question(active).unwrap_or_default(),
        passed_warmup_ids,
        first_time_set_ids,
        workout: Some(active.workout.clone()),
        proposed_sets: active.proposed_sets.clone(),
        completed_sets: active.completed_sets.clone(),
        next_up_set,
        state_snapshot,
        summary,
        exercise_logs: active.exercise_logs.clone(),
        exercises: workout_exercises(active),
        // The account's to fill (`View::workout_response`): they're from
        // other workouts, and the program.
        past_notes: Vec::new(),
        records: Vec::new(),
        template_offer: None,
        last_change: None,
        left: None,
        rest_if_done_ms: rest_if_done_ms(active, now_ms),
        next_times: Vec::new(),
        lift_question: lift_question(active).unwrap_or_default(),
    }
}

/// How long the rest is if the set being lifted is done now with its target
/// reps; 0 when nothing is, or that can't be said yet: a set that asks how it
/// went, one on an interval (its rest counts from its start), or the last.
fn rest_if_done_ms(active: &WorkoutRecord, now_ms: i64) -> i64 {
    let Some(set) = active
        .proposed_sets
        .iter()
        .find(|p| p.id == active.workout.lifting_set_id && !p.cancelled)
    else {
        return 0;
    };
    if is_done(&set.id, &active.completed_sets) || set.calibration || set.every_seconds > 0 {
        return 0;
    }
    let mut after = active.clone();
    after.workout.lifting_set_id.clear();
    after.completed_sets.push(CompletedSet {
        proposed_set_id: set.id.clone(),
        actual_reps: set.target_reps,
        ended_at_ms: now_ms,
        ..Default::default()
    });
    let left = active_proposed_sets(&after.proposed_sets);
    if compute_next_up_set(&left, &after.completed_sets).is_none() {
        return 0;
    }
    let is_final = is_final_set_of_exercise_after_completion(
        &set.id,
        &active.proposed_sets,
        &active.completed_sets,
    );
    rest_seconds_after(&active.program, set, is_final).max(0) * 1000
}

/// The workout's lifts, in the order they first appear, as the program it
/// was planned under defines them.
fn workout_exercises(active: &WorkoutRecord) -> Vec<crate::pb::ExerciseInfo> {
    let mut keys: Vec<String> = Vec::new();
    for set in &active.proposed_sets {
        if !keys.contains(&set.exercise) {
            keys.push(set.exercise.clone());
        }
    }
    active
        .program
        .definitions(&keys)
        .iter()
        .map(|def| {
            crate::api::exercise_info(&active.program, crate::muscles::standard_groups(), def)
        })
        .collect()
}

pub fn start_workout_response_from_active(
    active: &WorkoutRecord,
    now_ms: i64,
) -> StartWorkoutResponse {
    let resp = get_workout_response_from_active(active, now_ms);
    StartWorkoutResponse {
        id: active.workout.id.clone(),
        workout: resp.workout,
        proposed_sets: resp.proposed_sets,
        completed_sets: resp.completed_sets,
        next_up_set: resp.next_up_set,
        state_snapshot: resp.state_snapshot,
        exercises: resp.exercises,
        exercise_logs: resp.exercise_logs,
    }
}
