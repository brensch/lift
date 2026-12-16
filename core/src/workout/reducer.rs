use super::planning::scaled;
use super::*;
use crate::history::done_set_ids;
use crate::ids::{derived_id, Ids};
use crate::pb::{OnMiss, RepsLeft, WeightChange, WeightChangeCause, Workout};
use crate::program::Program;
use crate::progress::{compute_next_up_set, is_done};
use crate::weight_units::AppWeightUnit;

const STATE_ALL_DONE: i32 = 1;
const STATE_RESTING: i32 = 3;
const STATE_READY: i32 = 5;
const STATE_YAPPING: i32 = 6;
const STATE_LIFTING: i32 = 7;

pub fn active_proposed_sets(proposed_sets: &[ProposedSet]) -> Vec<ProposedSet> {
    proposed_sets
        .iter()
        .filter(|set| !set.cancelled)
        .cloned()
        .collect()
}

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

/// The most recently finished set, by `ended_at_ms`.
fn last_done_set(completed_sets: &[CompletedSet]) -> Option<&CompletedSet> {
    completed_sets
        .iter()
        .filter(|set| set.ended_at_ms != 0)
        .max_by_key(|set| set.ended_at_ms)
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
        effort_question_set_id: effort_question(active).unwrap_or_default(),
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
        // other workouts.
        past_notes: Vec::new(),
        records: Vec::new(),
        left: None,
    }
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
        .map(|def| crate::api::exercise_info(&active.program, def))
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

/// Begin a set: the workout is LIFTING it until its Done. Open questions
/// resolve first, as for Done, so a rung's would-be next set exists to be
/// started. Starting a set already being lifted keeps its first start;
/// starting another moves the start; a done, cancelled or unknown set is a
/// no-op.
pub fn apply_start_set_to_active(workout_ref: &mut WorkoutRecord, req: &SetStarted) {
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
    proposed
        .on_miss
        .as_ref()
        .filter(|_| !proposed.warmup && !proposed.calibration && reps < proposed.target_reps)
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

/// A calibration rung, done: append what its reps call for (see
/// `would_append`) straight after it, and log the weight it moves to.
fn settle_rung(
    workout_ref: &mut WorkoutRecord,
    completed_set_id: &str,
    unit: AppWeightUnit,
    at: i64,
) {
    let Some(rung) = rung_of(workout_ref, completed_set_id) else {
        return;
    };
    let Some(decision) = workout_ref.decision(&rung.exercise).cloned() else {
        return;
    };
    let appended = would_append(
        &workout_ref.program,
        &workout_ref.proposed_sets,
        &workout_ref.completed_sets,
        &rung,
        completed_set_id,
        &decision,
        unit,
    );
    if let Some(first) = appended.first() {
        let cause = if first.calibration {
            WeightChangeCause::CalibrationStep
        } else {
            WeightChangeCause::CalibrationSettled
        };
        let change = WeightChange {
            at_ms: at,
            from_set_id: first.id.clone(),
            before: rung.target_weight,
            after: first.target_weight,
            cause: cause as i32,
        };
        workout_ref.log_change(&rung.exercise, change);
    }
    planning::insert_sets_after(workout_ref, &rung.id, appended);
}

/// Recompute what a calibration rung leads to, after its reps or its answer
/// changed: take back what it appended and settle it afresh — unless it's a
/// full rung still waiting for its "how was that" answer, which appends
/// nothing (the ramp holds there). Only while what is pending for the
/// exercise is exactly that append (empty while it awaits its answer); once a
/// set after it is done or the weight was typed, the plan stands.
fn resettle_rung(
    workout_ref: &mut WorkoutRecord,
    completed_set_id: &str,
    unit: AppWeightUnit,
    at: i64,
) {
    let Some(rung) = rung_of(workout_ref, completed_set_id) else {
        return;
    };
    let ours = appended_ids(completed_set_id);
    // A set this rung appended is lifted or done: the plan was built on it, so
    // it stands.
    if append_lifted(workout_ref, &ours) {
        return;
    }
    let done = done_set_ids(&workout_ref.completed_sets);
    let pending: Vec<&ProposedSet> = workout_ref
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == rung.exercise && !s.cancelled && !done.contains(s.id.as_str()))
        .collect();
    if !pending.iter().all(|s| ours.contains(&s.id)) {
        return;
    }
    if !pending.is_empty() && !take_back_append(workout_ref, completed_set_id) {
        return;
    }
    if !rung_awaits_answer(workout_ref, completed_set_id) {
        settle_rung(workout_ref, completed_set_id, unit, at);
    }
}

/// A full calibration rung with no answer yet: the ramp holds here (nothing
/// appended) until the person says how it went — Easy or Hard.
fn rung_awaits_answer(workout_ref: &WorkoutRecord, completed_set_id: &str) -> bool {
    let Some(rung) = rung_of(workout_ref, completed_set_id) else {
        return false;
    };
    workout_ref
        .completed_sets
        .iter()
        .find(|c| c.id == completed_set_id && c.ended_at_ms != 0)
        .is_some_and(|done| {
            done.actual_reps >= rung.target_reps
                && done.reps_left == RepsLeft::Unspecified as i32
                && done.jump_lb == 0.0
        })
}

/// The ramp set whose "how many more could you have done?" is open, as a
/// proposed set id: the workout's latest done set, a calibration rung done
/// in full and unanswered, with nothing pending for its lift but the rung
/// it appended, and nothing being lifted. Its answer can still change what
/// comes next; once anything else happens the question is gone.
pub fn rung_question(workout_ref: &WorkoutRecord) -> Option<String> {
    if workout_ref.workout.ended_at_ms > 0 {
        return None;
    }
    let done = done_set_ids(&workout_ref.completed_sets);
    let lifting = workout_ref.proposed_sets.iter().any(|s| {
        s.id == workout_ref.workout.lifting_set_id && !s.cancelled && !done.contains(s.id.as_str())
    });
    if lifting {
        return None;
    }
    let last = last_done_set(&workout_ref.completed_sets)?;
    let rung = rung_of(workout_ref, &last.id)?;
    if last.actual_reps < rung.target_reps
        || last.reps_left != RepsLeft::Unspecified as i32
        || last.jump_lb != 0.0
    {
        return None;
    }
    // The rung hasn't settled yet (nothing appended after it), so the lift has
    // nothing pending: the ramp waits here for the answer.
    let nothing_pending = !workout_ref
        .proposed_sets
        .iter()
        .any(|s| s.exercise == rung.exercise && !s.cancelled && !done.contains(s.id.as_str()));
    nothing_pending.then_some(rung.id)
}

/// The set whose effort question is open: the last set done, if it has an
/// effort target, isn't a rung, has no answer yet, nothing is being lifted,
/// and it's its lift's last set with a target: one question a lift a
/// workout, after its last such set (each set's target still shows). Doing
/// another set closes it, answered or not.
pub fn effort_question(workout_ref: &WorkoutRecord) -> Option<String> {
    if !workout_ref.workout.lifting_set_id.is_empty() {
        return None;
    }
    let last = workout_ref
        .completed_sets
        .iter()
        .filter(|c| c.ended_at_ms != 0)
        .max_by_key(|c| (c.ended_at_ms, c.id.clone()))?;
    let set = workout_ref
        .proposed_sets
        .iter()
        .find(|s| s.id == last.proposed_set_id && !s.cancelled)?;
    let later_target = workout_ref.proposed_sets.iter().any(|s| {
        s.exercise == set.exercise
            && !s.cancelled
            && s.target_rir.is_some()
            && s.workout_order > set.workout_order
    });
    // A miss already says how it went: only a set done in full asks.
    (set.target_rir.is_some()
        && last.actual_reps >= set.target_reps
        && !later_target
        && !set.calibration
        && !set.warmup
        && last.reps_left == RepsLeft::Unspecified as i32)
        .then(|| set.id.clone())
}

/// The answer to an open effort question (`effort_question`), recorded on
/// the done set. An answer to any other set, or not one of the answers, is
/// a no-op.
pub fn apply_answer_effort_to_active(workout_ref: &mut WorkoutRecord, req: &EffortAnswered) {
    let answer = RepsLeft::try_from(req.reps_left).unwrap_or(RepsLeft::Unspecified);
    if answer == RepsLeft::Unspecified
        || effort_question(workout_ref).as_deref() != Some(req.proposed_set_id.as_str())
    {
        return;
    }
    if let Some(done) = workout_ref
        .completed_sets
        .iter_mut()
        .filter(|c| c.proposed_set_id == req.proposed_set_id && c.ended_at_ms != 0)
        .max_by_key(|c| c.ended_at_ms)
    {
        done.reps_left = answer as i32;
    }
}

/// The answer to an open rung question (`rung_question`): recorded on the
/// done set, and the ramp settled again from it (`would_append`). The
/// answer is a range (`reps_left`) or a specific jump (`jump_lb`), exactly
/// one of them; a jump must be over 0 and at most
/// `calibration.max_jump_fraction` of the rung's weight. Both, neither, a jump out of range, or an answer
/// to any other set is a no-op.
pub fn apply_answer_rung_to_active(
    workout_ref: &mut WorkoutRecord,
    req: &RungAnswered,
    unit: AppWeightUnit,
    at: i64,
) {
    let ranged = req.reps_left != RepsLeft::Unspecified as i32;
    let jumped = req.jump_lb != 0.0;
    if ranged == jumped
        || (ranged && RepsLeft::try_from(req.reps_left).is_err())
        || rung_question(workout_ref).as_deref() != Some(req.proposed_set_id.as_str())
    {
        return;
    }
    let Some(done) = workout_ref
        .completed_sets
        .iter()
        .filter(|c| c.proposed_set_id == req.proposed_set_id && c.ended_at_ms != 0)
        .max_by_key(|c| c.ended_at_ms)
    else {
        return;
    };
    if jumped {
        let lifted = if done.actual_weight > 0.0 {
            done.actual_weight
        } else {
            workout_ref
                .proposed_sets
                .iter()
                .find(|s| s.id == req.proposed_set_id)
                .map_or(0.0, |s| s.target_weight)
        };
        if !jump_in_range(&workout_ref.program, req.jump_lb, lifted) {
            return;
        }
    }
    let Some(done) = workout_ref
        .completed_sets
        .iter_mut()
        .filter(|c| c.proposed_set_id == req.proposed_set_id && c.ended_at_ms != 0)
        .max_by_key(|c| c.ended_at_ms)
    else {
        return;
    };
    done.reps_left = req.reps_left;
    done.jump_lb = req.jump_lb;
    let completed_set_id = done.id.clone();
    // The answer drives the ramp now: append what it calls for, then set the
    // rest it earns — a short 30 s when it was easy (five-plus reps in
    // reserve), otherwise the lift's usual rest.
    resettle_rung(workout_ref, &completed_set_id, unit, at);
    set_rung_rest(workout_ref, &completed_set_id, req.reps_left);
}

/// A just-answered calibration rung's rest: 30 s when it was easy (five-plus
/// reps in reserve), otherwise the lift's usual rest.
fn set_rung_rest(workout_ref: &mut WorkoutRecord, completed_set_id: &str, reps_left: i32) {
    let Some(rung) = rung_of(workout_ref, completed_set_id) else {
        return;
    };
    let Some((started_at_ms, ended_at_ms)) = workout_ref
        .completed_sets
        .iter()
        .find(|c| c.id == completed_set_id)
        .map(|c| (c.started_at_ms, c.ended_at_ms))
    else {
        return;
    };
    let rest_until_ms = if reps_left == RepsLeft::FivePlus as i32 {
        ended_at_ms.saturating_add(30_000)
    } else {
        usual_rest_until(
            &workout_ref.program,
            &rung,
            false,
            started_at_ms,
            ended_at_ms,
        )
    };
    if let Some(done) = workout_ref
        .completed_sets
        .iter_mut()
        .find(|c| c.id == completed_set_id)
    {
        done.rest_until_ms = rest_until_ms;
    }
}

/// Whether `jump_lb` is a jump a rung lifted at `lifted` lb can be
/// answered with: over 0, at most `calibration.max_jump_fraction` of the
/// rung (past it, a typo, not a jump).
pub fn jump_in_range(program: &Program, jump_lb: f32, lifted: f32) -> bool {
    jump_lb.is_finite()
        && jump_lb > 0.0
        && jump_lb <= lifted * program.calibration.max_jump_fraction + 1e-3
}

/// The calibration rung a done set lifted, if it was one.
fn rung_of(workout_ref: &WorkoutRecord, completed_set_id: &str) -> Option<ProposedSet> {
    let done = workout_ref
        .completed_sets
        .iter()
        .find(|c| c.id == completed_set_id && c.ended_at_ms != 0)?;
    workout_ref
        .proposed_sets
        .iter()
        .find(|s| s.id == done.proposed_set_id && s.calibration && !s.cancelled)
        .cloned()
}

/// What a finished rung leads to: another rung at a weight, or the ramp
/// settled from a set's weight, reps and reserve.
enum Next {
    Rung(f32),
    Settle {
        weight: f32,
        reps: i32,
        reserve: f32,
    },
}

/// The ramp rule, pure, by the workout's program (`calibration`): what a
/// done `rung` appends. Too heavy (fewer than `too_heavy_reps` reps), with
/// rungs left → the next rung `step_down` of it
/// (`planning::stepped_down_calibration_weight`), though never back at or
/// under the heaviest rung already done in full; with nothing loadable
/// left between the two, the ramp settles from that full rung. A too-heavy
/// rung never gives the max itself. Every rep, with rungs left → the next
/// rung up: the larger of one step and `rung_factor`, or with an answer of
/// 2–4 or 5+ the weight the max it implies leaves the usual reserve on
/// (`planning::answered_calibration_weight`), never less, or with a
/// specific jump the rung plus it (`planning::jumped_calibration_weight`).
/// A miss short of the reps but not too heavy — a set to failure —, an
/// answer of 0–1, or the last rung → the decision's working sets, planned
/// from the max the rung shows (`Estimate::shown_max`: no reserve on a
/// miss, the answer's on an answered rung, the usual on a full rung
/// otherwise). A too-heavy last rung, or one already at the lightest
/// load, settles as a miss of at least one rep. Ids are
/// `uuid5(NAMESPACE_OID, "{completed_set_id}:{n}")`, whatever was appended.
pub fn would_append(
    program: &Program,
    proposed_sets: &[ProposedSet],
    completed_sets: &[CompletedSet],
    rung: &ProposedSet,
    completed_set_id: &str,
    decision: &crate::pb::ExerciseDecision,
    unit: AppWeightUnit,
) -> Vec<ProposedSet> {
    // The rungs the lift has, this one included: a rung done again after
    // an undo, out of order, still counts the ones past it.
    let rungs = proposed_sets
        .iter()
        .filter(|set| set.exercise == rung.exercise && set.calibration && !set.cancelled)
        .count();
    let Some(done) = completed_sets
        .iter()
        .find(|c| c.id == completed_set_id && c.ended_at_ms != 0)
    else {
        return Vec::new();
    };
    let c = &program.calibration;
    let usual = program.estimate.reserve_when_hit;
    let full = done.actual_reps >= rung.target_reps;
    let answer = full.then(|| c.answered_reserve(done.reps_left)).flatten();
    let settled_by_answer = full && done.reps_left == RepsLeft::ZeroToOne as i32;
    let lifted = if done.actual_weight > 0.0 {
        done.actual_weight
    } else {
        rung.target_weight
    };
    let workout_id = &rung.workout_id;
    let more = rungs < c.max_rungs;
    let too_heavy = done.actual_reps < c.too_heavy_reps;
    let stepped = if too_heavy && more {
        let best_full = heaviest_full_rung(
            proposed_sets,
            completed_sets,
            &rung.exercise,
            completed_set_id,
        );
        match planning::stepped_down_calibration_weight(
            program,
            &rung.exercise,
            lifted,
            best_full.map(|(w, _, _)| w),
            unit,
        ) {
            Some(weight) => Some(Next::Rung(weight)),
            // Too heavy, and nothing loads between it and the heaviest
            // rung done in full: the ramp ends at that rung, as if it had
            // settled there.
            None => best_full.map(|(weight, reps, reps_left)| Next::Settle {
                weight,
                reps,
                reserve: c.answered_reserve(reps_left).unwrap_or(usual),
            }),
        }
    } else {
        None
    };
    let next = stepped.unwrap_or_else(|| {
        if full && !settled_by_answer && more {
            Next::Rung(match answer {
                Some(reserve) => planning::answered_calibration_weight(
                    program,
                    &rung.exercise,
                    lifted,
                    reserve,
                    unit,
                ),
                None if done.jump_lb > 0.0 => planning::jumped_calibration_weight(
                    program,
                    &rung.exercise,
                    lifted,
                    done.jump_lb,
                    unit,
                ),
                None => planning::next_calibration_weight(
                    program,
                    &rung.exercise,
                    rung.target_weight,
                    unit,
                ),
            })
        } else {
            // A too-heavy rung settles only when the ramp can go no further
            // (the sixth rung, or nothing lighter loads): read as best it
            // can be, with at least one rep.
            Next::Settle {
                weight: lifted,
                reps: done.actual_reps.max(1),
                reserve: match (full, answer) {
                    (false, _) => 0.0,
                    (true, Some(reserve)) => reserve,
                    (true, None) => usual,
                },
            }
        }
    });
    let mut appended = match next {
        Next::Rung(weight) => vec![planning::dress(
            planning::calibration_set(program, workout_id, &rung.exercise, weight),
            decision,
        )],
        Next::Settle {
            weight,
            reps,
            reserve,
        } => {
            let max = program
                .estimate
                .shown_max(weight, reps, reserve, 1, false)
                .min(failure_cap(
                    program,
                    proposed_sets,
                    completed_sets,
                    &rung.exercise,
                ));
            planning::working_sets_after_calibration(program, workout_id, decision, max, unit)
        }
    };
    for (n, set) in appended.iter_mut().enumerate() {
        set.id = derived_id(completed_set_id, n);
    }
    appended
}

/// The most any rung of `exercise` short of its reps allows: such a set ran
/// to failure, so the max is no more than it shows (at least one rep). An
/// answer on a rung done in full ("5+") can never outbid it, so fewer reps
/// on a rung never plan heavier. Infinite when no rung fell short.
fn failure_cap(
    program: &Program,
    proposed_sets: &[ProposedSet],
    completed_sets: &[CompletedSet],
    exercise: &str,
) -> f32 {
    done_rungs(proposed_sets, completed_sets, exercise)
        .filter(|(c, rung, _)| c.actual_reps < rung.target_reps)
        .map(|(c, _, weight)| {
            program
                .estimate
                .shown_max(weight, c.actual_reps.max(1), 0.0, 1, false)
        })
        .fold(f32::INFINITY, f32::min)
}

/// Each done calibration rung of `exercise`: the done set, its rung, and
/// the weight lifted (as typed, or the rung's target).
fn done_rungs<'a>(
    proposed_sets: &'a [ProposedSet],
    completed_sets: &'a [CompletedSet],
    exercise: &'a str,
) -> impl Iterator<Item = (&'a CompletedSet, &'a ProposedSet, f32)> {
    completed_sets
        .iter()
        .filter(|c| c.ended_at_ms != 0)
        .filter_map(move |c| {
            let rung = proposed_sets.iter().find(|s| {
                s.id == c.proposed_set_id && s.exercise == exercise && s.calibration && !s.cancelled
            })?;
            let weight = if c.actual_weight > 0.0 {
                c.actual_weight
            } else {
                rung.target_weight
            };
            Some((c, rung, weight))
        })
}

/// The heaviest calibration rung of `exercise` done in full, other than
/// the done set `except`: its weight lifted, reps and answer (`RepsLeft`).
fn heaviest_full_rung(
    proposed_sets: &[ProposedSet],
    completed_sets: &[CompletedSet],
    exercise: &str,
    except: &str,
) -> Option<(f32, i32, i32)> {
    done_rungs(proposed_sets, completed_sets, exercise)
        .filter(|(c, _, _)| c.id != except)
        .filter_map(|(c, rung, weight)| {
            (c.actual_reps >= rung.target_reps).then_some((weight, c.actual_reps, c.reps_left))
        })
        .fold(None, |best: Option<(f32, i32, i32)>, next| match best {
            Some(b) if b.0 >= next.0 => Some(b),
            _ => Some(next),
        })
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
    }
    // An undone rung takes back what it appended while none of it is
    // lifted: done again, it appends afresh, never a second time.
    if rung.is_some() {
        take_back_append(workout_ref, &req.completed_set_id);
    }
}

/// The ids of the sets a done set `completed_set_id` may append.
fn appended_ids(completed_set_id: &str) -> std::collections::HashSet<String> {
    (0..64).map(|n| derived_id(completed_set_id, n)).collect()
}

/// Whether one of the sets the done set `completed_set_id` appended has
/// been lifted.
fn append_lifted(workout_ref: &WorkoutRecord, ours: &std::collections::HashSet<String>) -> bool {
    workout_ref
        .completed_sets
        .iter()
        .any(|c| ours.contains(&c.proposed_set_id))
}

/// Whether `completed_set_id` is a done calibration rung whose append has
/// been lifted: undone then, it would keep that append and append again
/// when done anew, so it is not undone (the caller refuses it).
pub fn rung_append_lifted(workout_ref: &WorkoutRecord, completed_set_id: &str) -> bool {
    rung_of(workout_ref, completed_set_id).is_some()
        && append_lifted(workout_ref, &appended_ids(completed_set_id))
}

/// Remove what the done set `completed_set_id` appended (its derived
/// ids), and their log entries, unless one of them was lifted. Returns
/// whether it did.
fn take_back_append(workout_ref: &mut WorkoutRecord, completed_set_id: &str) -> bool {
    let ours = appended_ids(completed_set_id);
    if append_lifted(workout_ref, &ours) {
        return false;
    }
    workout_ref.proposed_sets.retain(|s| !ours.contains(&s.id));
    for log in &mut workout_ref.exercise_logs {
        log.changes.retain(|c| !ours.contains(&c.from_set_id));
    }
    workout_ref.renumber_sets();
    true
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::pb::Workout;
    use uuid::Uuid;

    fn proposed(id: &str, order: i32, warmup: bool) -> ProposedSet {
        ProposedSet {
            id: id.to_string(),
            workout_id: "w1".to_string(),
            workout_order: order,
            exercise: "squat".to_string(),
            target_reps: 5,
            target_weight: 135.0,
            warmup,
            rest_seconds: 180,
            cancelled: false,
            calibration: false,
            skipped: false,
            ..Default::default()
        }
    }

    fn active_with(sets: Vec<ProposedSet>) -> WorkoutRecord {
        WorkoutRecord::new(
            Workout {
                id: "w1".to_string(),
                name: "Test".to_string(),
                started_at_ms: 1_000,
                ended_at_ms: 0,
                session_id: String::new(),
                ..Default::default()
            },
            sets,
            vec![],
        )
    }

    /// Done at the set's own weight.
    fn complete(active: &mut WorkoutRecord, set_id: &str, reps: i32, at: i64) {
        let weight = active
            .proposed_sets
            .iter()
            .find(|s| s.id == set_id)
            .map(|s| s.target_weight)
            .unwrap_or(0.0);
        apply_complete_set_to_active(
            active,
            &SetCompleted {
                workout_id: "w1".to_string(),
                proposed_set_id: set_id.to_string(),
                actual_reps: reps,
                actual_weight: weight,
                completed_at_ms: at,
            },
            AppWeightUnit::Lb,
            &mut Ids::new(&Uuid::new_v4().to_string()),
        );
    }

    fn start(active: &mut WorkoutRecord, set_id: &str, at: i64) {
        apply_start_set_to_active(
            active,
            &SetStarted {
                workout_id: "w1".to_string(),
                proposed_set_id: set_id.to_string(),
                started_at_ms: at,
            },
        );
    }

    // ── StartSet ────────────────────────────────────────────────────────────

    #[test]
    fn start_lifts_the_set_until_its_done() {
        let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
        start(&mut active, "s1", 1_000);
        let snap = snapshot(&active, 1_010);
        assert_eq!(snap.state, STATE_LIFTING);
        assert_eq!(snap.display_set.unwrap().id, "s1");
        assert_eq!(
            snap.lifting_started_at_ms, 1_000,
            "the timer counts up from Start"
        );
        assert_eq!(snap.rest_until_ms, 0);

        complete(&mut active, "s1", 5, 1_040);
        assert_eq!(
            active.completed_sets[0].started_at_ms, 1_000,
            "the done set keeps its start"
        );
        assert!(
            active.workout.lifting_set_id.is_empty() && active.workout.lifting_started_at_ms == 0,
            "Done ends the lifting"
        );
        assert_eq!(snapshot(&active, 1_050).state, STATE_RESTING);
    }

    #[test]
    fn starting_while_resting_is_lifting() {
        let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
        complete(&mut active, "s1", 5, 1_000);
        assert_eq!(snapshot(&active, 1_010).state, STATE_RESTING);
        start(&mut active, "s2", 1_010);
        let snap = snapshot(&active, 1_020);
        assert_eq!(snap.state, STATE_LIFTING, "Start ends the rest early");
        assert_eq!(snap.display_set.unwrap().id, "s2");
    }

    #[test]
    fn restarting_keeps_the_first_start_and_another_set_moves_it() {
        let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
        start(&mut active, "s1", 1_000);
        start(&mut active, "s1", 1_005);
        assert_eq!(
            active.workout.lifting_started_at_ms, 1_000,
            "a re-sent Start"
        );
        start(&mut active, "s2", 1_010);
        assert_eq!(active.workout.lifting_set_id, "s2");
        assert_eq!(active.workout.lifting_started_at_ms, 1_010);
    }

    #[test]
    fn starting_a_done_or_unknown_set_is_a_no_op() {
        let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
        complete(&mut active, "s1", 5, 1_000);
        start(&mut active, "s1", 1_010);
        start(&mut active, "nope", 1_010);
        assert!(active.workout.lifting_set_id.is_empty());
        assert_eq!(snapshot(&active, 1_020).state, STATE_RESTING);
    }

    #[test]
    fn a_done_set_never_started_has_no_start() {
        let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
        complete(&mut active, "s1", 5, 1_000);
        assert_eq!(active.completed_sets[0].started_at_ms, 0);
    }

    // ── CompleteSet ─────────────────────────────────────────────────────────

    #[test]
    fn complete_set_creates_the_done_row() {
        let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
        complete(&mut active, "s1", 5, 2_040);

        assert_eq!(active.completed_sets.len(), 1);
        let c = &active.completed_sets[0];
        assert_eq!(c.proposed_set_id, "s1");
        assert_eq!(c.ended_at_ms, 2_040);
        assert_eq!(c.actual_reps, 5);
    }

    #[test]
    fn a_set_rests_its_own_rest_hit_or_not() {
        for reps in [5, 3] {
            let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
            complete(&mut active, "s1", reps, 2_000);
            assert_eq!(active.completed_sets[0].rest_until_ms, 2_000 + 180_000);
        }
    }

    #[test]
    fn the_last_set_of_an_exercise_gets_the_short_between_exercise_rest() {
        // No point resting three minutes when the next thing is a different
        // exercise — the final set of an exercise rests Program::builtin().end_of_exercise_rest_seconds.
        let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
        complete(&mut active, "s1", 5, 2_000);
        complete(&mut active, "s2", 5, 2_300);

        let last = active
            .completed_sets
            .iter()
            .find(|c| c.proposed_set_id == "s2")
            .unwrap();
        assert_eq!(
            last.rest_until_ms,
            2_300 + Program::builtin().end_of_exercise_rest_seconds * 1000,
            "the exercise's final set should use the short rest"
        );
    }

    #[test]
    fn completing_a_cancelled_set_is_a_no_op() {
        let mut sets = vec![proposed("s1", 0, true), proposed("s2", 1, false)];
        sets[0].cancelled = true;
        let mut active = active_with(sets);
        complete(&mut active, "s1", 5, 2_000);
        assert!(active.completed_sets.is_empty());
    }

    // ── Any set, any order: warmups are never removed ───────────────────────

    fn snap_at(active: &WorkoutRecord, now_ms: i64) -> WorkoutStateSnapshot {
        workout_state_snapshot(
            &active.workout,
            &active.proposed_sets,
            &active.completed_sets,
            now_ms,
        )
    }

    #[test]
    fn a_working_set_moves_past_its_warmups() {
        let mut active = active_with(vec![
            proposed("w1", 0, true),
            proposed("w2", 1, true),
            proposed("s1", 2, false),
            proposed("s2", 3, false),
        ]);
        complete(&mut active, "w1", 5, 2_000);
        complete(&mut active, "s1", 5, 2_100);
        let snap = snap_at(&active, 2_150);
        assert_eq!(
            snap.display_set.unwrap().id,
            "s2",
            "the warmup left behind is not up next"
        );
        complete(&mut active, "s2", 5, 2_300);
        assert_eq!(
            snap_at(&active, 2_400).state,
            STATE_ALL_DONE,
            "an undone warmup doesn't hold the workout open"
        );
        assert!(
            !active.proposed_sets.iter().any(|p| p.cancelled),
            "nothing is removed"
        );
    }

    #[test]
    fn the_last_working_set_rests_short_with_warmups_undone() {
        let mut active = active_with(vec![proposed("w1", 0, true), proposed("s1", 1, false)]);
        complete(&mut active, "s1", 5, 2_000);
        assert_eq!(
            active.completed_sets[0].rest_until_ms,
            2_000 + Program::builtin().end_of_exercise_rest_seconds * 1000,
            "the exercise is finished: its warmup was moved past"
        );
    }

    #[test]
    fn skipping_one_warmup_leaves_the_rest() {
        let mut active = active_with(vec![
            proposed("w1", 0, true),
            proposed("w2", 1, true),
            proposed("s1", 2, false),
        ]);
        apply_skip_warmups_to_active(
            &mut active,
            &WarmupsSkipped {
                workout_id: "w1".to_string(),
                exercise: "squat".to_string(),
                proposed_set_id: "w1".to_string(),
            },
        );
        let by_id = |id: &str| active.proposed_sets.iter().find(|p| p.id == id).unwrap();
        assert!(by_id("w1").skipped);
        assert!(!by_id("w2").skipped);
        assert_eq!(
            snap_at(&active, 2_050).display_set.unwrap().id,
            "w2",
            "up next is the next warmup"
        );
    }

    #[test]
    fn skipping_warmups_marks_them_and_moves_past() {
        let mut active = active_with(vec![
            proposed("w1", 0, true),
            proposed("w2", 1, true),
            proposed("s1", 2, false),
        ]);
        complete(&mut active, "w1", 5, 2_000);
        apply_skip_warmups_to_active(
            &mut active,
            &WarmupsSkipped {
                workout_id: "w1".to_string(),
                exercise: "squat".to_string(),
                proposed_set_id: String::new(),
            },
        );
        let by_id = |id: &str| active.proposed_sets.iter().find(|p| p.id == id).unwrap();
        assert!(!by_id("w1").skipped, "a done warmup isn't skipped");
        assert!(by_id("w2").skipped);
        assert!(!by_id("w2").cancelled, "nothing is removed");
        assert_eq!(
            snap_at(&active, 2_050).display_set.unwrap().id,
            "s1",
            "up next is the working set"
        );

        // A skipped warmup can still be done; it records like any set.
        complete(&mut active, "w2", 5, 2_100);
        assert!(active
            .completed_sets
            .iter()
            .any(|c| c.proposed_set_id == "w2"));
    }

    #[test]
    fn up_next_is_the_first_open_set_in_order() {
        let mut sets = vec![
            proposed("a1", 0, false),
            proposed("a2", 1, false),
            proposed("b1", 2, false),
            proposed("b2", 3, false),
        ];
        for s in &mut sets[2..] {
            s.exercise = "bench_press".to_string();
        }
        let mut active = active_with(sets);
        complete(&mut active, "b1", 5, 2_000);
        assert_eq!(
            snap_at(&active, 2_050).display_set.unwrap().id,
            "a1",
            "a set done out of order doesn't move up next off the top"
        );
    }

    // ── DeleteCompletedSet ──────────────────────────────

    #[test]
    fn deleting_a_completed_set_returns_it_to_pending() {
        let mut active = active_with(vec![proposed("s1", 0, false)]);
        complete(&mut active, "s1", 5, 2_000);
        let completed_id = active.completed_sets[0].id.clone();

        apply_delete_completed_set_to_active(
            &mut active,
            &SetUndone {
                workout_id: "w1".to_string(),
                completed_set_id: completed_id,
            },
            AppWeightUnit::Lb,
            0,
        );

        assert!(active.completed_sets.is_empty());
        let snap = workout_state_snapshot(
            &active.workout,
            &active.proposed_sets,
            &active.completed_sets,
            3_000,
        );
        assert_eq!(snap.state, STATE_READY, "the set should be up again");
        assert_eq!(snap.display_set.unwrap().id, "s1");
    }

    // ── Snapshot state machine ──────────────────────────────────────────────

    #[test]
    fn resting_snapshot_focuses_the_next_set_not_the_finished_one() {
        // Two sets in one group. Finish the first; while resting, the snapshot
        // must point display_set at the SECOND set — that's the set every UI's
        // Done button acts on. Pointing it back at the finished set logs it
        // in an infinite loop (dev regression: a warmup completed 6× in 40s and
        // the workout never advanced past set 0).
        let mut active = active_with(vec![proposed("s1", 0, true), proposed("s2", 1, false)]);
        complete(&mut active, "s1", 5, 2_000);
        let snap = workout_state_snapshot(
            &active.workout,
            &active.proposed_sets,
            &active.completed_sets,
            2_050,
        );
        assert_eq!(snap.state, STATE_RESTING);
        assert_eq!(
            snap.display_set.unwrap().id,
            "s2",
            "resting must focus the upcoming set, not the one just finished"
        );
    }

    #[test]
    fn snapshot_walks_ready_resting_done() {
        // Two sets so RESTING is genuinely reachable (rest happens *before* the
        // next set). A single-set workout would jump straight to ALL_DONE after
        // the last set — there is nothing to rest for.
        let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);

        let snap = workout_state_snapshot(
            &active.workout,
            &active.proposed_sets,
            &active.completed_sets,
            1_000,
        );
        assert_eq!(snap.state, STATE_READY);
        assert_eq!(snap.display_set.unwrap().id, "s1");

        // Finish set 1: resting before set 2, focused on set 2.
        complete(&mut active, "s1", 5, 2_040);
        let snap = workout_state_snapshot(
            &active.workout,
            &active.proposed_sets,
            &active.completed_sets,
            2_050,
        );
        assert_eq!(snap.state, STATE_RESTING);
        assert_eq!(snap.display_set.unwrap().id, "s2");
        assert_eq!(snap.rest_until_ms, 2_040 + 180_000);

        // Rest expires: yapping until set 2 is done, counting up from the rest end.
        let snap = workout_state_snapshot(
            &active.workout,
            &active.proposed_sets,
            &active.completed_sets,
            200_000,
        );
        assert_eq!(snap.state, STATE_YAPPING);
        assert_eq!(snap.display_set.unwrap().id, "s2");
        assert_eq!(
            snap.rest_until_ms,
            2_040 + 180_000,
            "yapping carries the rest end so its count-up survives a reload"
        );

        // Finish the final set: done immediately, no lingering rest state that
        // could re-offer the just-finished set (dev regression: the last set was
        // logged 10× because rest fell back to it).
        complete(&mut active, "s2", 5, 200_140);
        let snap = workout_state_snapshot(
            &active.workout,
            &active.proposed_sets,
            &active.completed_sets,
            200_150,
        );
        assert_eq!(
            snap.state, STATE_ALL_DONE,
            "after the final set there is nothing to rest for"
        );
        assert!(snap.display_set.is_none());
    }

    #[test]
    fn cancelled_sets_do_not_hold_the_workout_open() {
        let mut sets = vec![proposed("s1", 0, true), proposed("s2", 1, false)];
        sets[0].cancelled = true;
        let mut active = active_with(sets);
        complete(&mut active, "s2", 5, 2_000);

        let snap = workout_state_snapshot(
            &active.workout,
            &active.proposed_sets,
            &active.completed_sets,
            9_000,
        );
        assert_eq!(
            snap.state, STATE_ALL_DONE,
            "a cancelled warmup must not keep the workout in READY"
        );
    }

    // ── Exceptions: edit a done set ──────────────────────────────────────

    fn done_id(active: &WorkoutRecord, proposed_id: &str) -> String {
        active
            .completed_sets
            .iter()
            .find(|c| c.proposed_set_id == proposed_id)
            .unwrap()
            .id
            .clone()
    }

    fn edit(active: &mut WorkoutRecord, completed_id: &str, reps: i32, weight: f32) {
        apply_edit_completed_set_to_active(
            active,
            &SetEdited {
                workout_id: "w1".to_string(),
                completed_set_id: completed_id.to_string(),
                actual_reps: reps,
                actual_weight: weight,
            },
            AppWeightUnit::Lb,
            9_000,
        )
        .unwrap();
    }

    fn snapshot(active: &WorkoutRecord, now_ms: i64) -> WorkoutStateSnapshot {
        workout_state_snapshot(
            &active.workout,
            &active.proposed_sets,
            &active.completed_sets,
            now_ms,
        )
    }

    #[test]
    fn editing_a_done_set_recomputes_its_rest_from_when_it_ended() {
        let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
        complete(&mut active, "s1", 5, 2_000);
        let id = done_id(&active, "s1");
        assert_eq!(active.completed_sets[0].rest_until_ms, 182_000);

        // Reps and weight change; the rest stays anchored at ended_at_ms.
        edit(&mut active, &id, 3, 125.0);
        let c = &active.completed_sets[0];
        assert_eq!((c.actual_reps, c.actual_weight), (3, 125.0));
        assert_eq!(c.rest_until_ms, 182_000);

        // The exercise's final set keeps the short between-exercise rest.
        complete(&mut active, "s2", 5, 2_400);
        let last = done_id(&active, "s2");
        edit(&mut active, &last, 2, 135.0);
        let c = active.completed_sets.iter().find(|c| c.id == last).unwrap();
        assert_eq!(
            c.rest_until_ms,
            2_400 + Program::builtin().end_of_exercise_rest_seconds * 1000
        );
    }

    #[test]
    fn editing_an_unknown_set_is_a_no_op() {
        let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
        complete(&mut active, "s1", 5, 2_000);
        let before = active.completed_sets.clone();
        edit(&mut active, "nope", 1, 1.0);
        assert_eq!(active.completed_sets, before);
    }

    // ── Calibration ramp ────────────────────────────────────────────────────

    /// A squat rung at `weight` followed by another exercise's set, so the
    /// splice point is observable.
    fn ramp_workout(weight: f32) -> WorkoutRecord {
        let mut rung = proposed("c1", 0, false);
        rung.calibration = true;
        rung.target_reps = 5;
        rung.target_weight = weight;
        rung.rest_seconds = 90;
        let mut other = proposed("b1", 1, false);
        other.exercise = "bench_press".to_string();
        let mut active = active_with(vec![rung, other]);
        active.exercise_logs.push(crate::pb::ExerciseLog {
            decision: Some(ramp_decision(weight)),
            changes: Vec::new(),
        });
        active
    }

    /// A squat never done: 3 sets, a ramp from `weight`.
    fn ramp_decision(weight: f32) -> crate::pb::ExerciseDecision {
        crate::pb::ExerciseDecision {
            exercise: "squat".to_string(),
            sets: 3,
            reps: 5,
            weight,
            rest_seconds: 180,
            warmups: true,
            rep_low: 5,
            rep_high: 8,
            calibration: true,
            ..Default::default()
        }
    }

    fn causes(active: &WorkoutRecord) -> Vec<(WeightChangeCause, f32, f32)> {
        active.exercise_logs[0]
            .changes
            .iter()
            .map(|c| {
                (
                    WeightChangeCause::try_from(c.cause).unwrap(),
                    c.before,
                    c.after,
                )
            })
            .collect()
    }

    fn squat_sets(active: &WorkoutRecord) -> Vec<&ProposedSet> {
        active
            .proposed_sets
            .iter()
            .filter(|s| s.exercise == "squat")
            .collect()
    }

    fn adjust(active: &mut WorkoutRecord, exercise: &str, weight: f32) {
        apply_adjust_exercise_weight(
            active,
            &ExerciseAdjusted {
                workout_id: "w1".to_string(),
                exercise: exercise.to_string(),
                working_weight: weight,
                target_reps: 0,
                sets: 0,
            },
            AppWeightUnit::Lb,
            &mut Ids::new(&Uuid::new_v4().to_string()),
            3_000,
        )
        .unwrap();
    }

    fn uuid5(base: &str, n: usize) -> String {
        Uuid::new_v5(&Uuid::NAMESPACE_OID, format!("{base}:{n}").as_bytes()).to_string()
    }

    /// The squat sets after the first, as (weight, calibration).
    fn squat_plan(active: &WorkoutRecord) -> Vec<(f32, bool)> {
        squat_sets(active)
            .iter()
            .skip(1)
            .map(|s| (s.target_weight, s.calibration))
            .collect()
    }

    #[test]
    fn a_full_rung_climbs_ahead_of_the_next_exercise() {
        let mut active = ramp_workout(45.0);
        complete(&mut active, "c1", 5, 2_000);
        answer(&mut active, "c1", RepsLeft::FivePlus);
        let done = done_id(&active, "c1");
        let next = &active.proposed_sets[1];
        assert!(next.calibration, "another rung");
        assert_eq!(next.target_weight, 50.0, "easy climbs");
        assert_eq!(next.id, uuid5(&done, 0), "derived from the done set");
        assert_eq!(
            active.proposed_sets[2].id, "b1",
            "spliced in ahead of bench"
        );
        assert_eq!(
            active.completed_sets[0].rest_until_ms, 32_000,
            "easy rests 30 s"
        );
    }

    #[test]
    fn a_big_rung_climbs_on_easy() {
        let mut active = ramp_workout(200.0);
        complete(&mut active, "c1", 5, 2_000);
        answer(&mut active, "c1", RepsLeft::FivePlus);
        assert_eq!(active.proposed_sets[1].target_weight, 235.0);
    }

    /// A miss ends the ramp: the missed rung, a set to failure, gives the
    /// max, and the decision's working sets are planned from it.
    #[test]
    fn a_miss_settles_from_the_max_the_rung_shows() {
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        answer(&mut active, "c1", RepsLeft::FivePlus);
        let rung2 = active.proposed_sets[1].id.clone();
        assert_eq!(active.proposed_sets[1].target_weight, 115.0);
        complete(&mut active, &rung2, 4, 2_200);
        let done2 = done_id(&active, &rung2);
        let working: Vec<&ProposedSet> = squat_sets(&active)
            .into_iter()
            .filter(|s| !s.calibration)
            .collect();
        assert_eq!(working.len(), 3, "the decision's sets");
        // 115 × 4 to failure shows a higher max; it settles to 105 × 5.
        for (n, set) in working.iter().enumerate() {
            assert_eq!((set.target_weight, set.target_reps), (105.0, 5));
            assert_eq!(set.id, uuid5(&done2, n));
            assert_eq!(set.rest_seconds, 180);
        }
        assert_eq!(active.proposed_sets.last().unwrap().id, "b1");
        assert_eq!(
            causes(&active),
            vec![
                (WeightChangeCause::CalibrationStep, 100.0, 115.0),
                (WeightChangeCause::CalibrationSettled, 115.0, 105.0),
            ]
        );
    }

    #[test]
    fn a_first_rung_missed_settles_under_it() {
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 3, 2_000);
        // 100 × 3 shows 110: 85 covers 6 at the bottom of the range.
        assert_eq!(squat_plan(&active), vec![(85.0, false); 3]);
        assert_eq!(
            squat_sets(&active).last().unwrap().target_reps,
            6,
            "a rep more before the next plate"
        );
    }

    #[test]
    fn the_sixth_rung_settles_whatever_it_did() {
        let mut active = ramp_workout(100.0);
        let mut at = 2_000;
        for _ in 0..Program::builtin().calibration.max_rungs {
            let rung = squat_sets(&active)
                .into_iter()
                .find(|s| {
                    s.calibration
                        && !active
                            .completed_sets
                            .iter()
                            .any(|c| c.proposed_set_id == s.id)
                })
                .unwrap()
                .clone();
            complete(&mut active, &rung.id, 5, at);
            answer(&mut active, &rung.id, RepsLeft::FivePlus);
            at += 200;
        }
        let rungs: Vec<f32> = squat_sets(&active)
            .iter()
            .filter(|s| s.calibration)
            .map(|s| s.target_weight)
            .collect();
        assert_eq!(rungs.len(), Program::builtin().calibration.max_rungs);
        let top = *rungs.last().unwrap();
        // The last rung was answered Easy (five-plus reps left), so it settles
        // from that reserve, not a full rung's.
        let max = Program::builtin().estimate.shown_max(top, 5, 8.0, 1, false);
        let (weight, reps) = Program::builtin().choose(
            "squat",
            max,
            None,
            crate::plan::Shape {
                sets: 3,
                rep_low: 5,
                rep_high: 8,
            },
            AppWeightUnit::Lb,
        );
        let working: Vec<(f32, i32)> = squat_sets(&active)
            .iter()
            .filter(|s| !s.calibration)
            .map(|s| (s.target_weight, s.target_reps))
            .collect();
        assert_eq!(working, vec![(weight, reps); 3]);
    }

    // ── Too heavy: a rung under TOO_HEAVY_REPS steps the ramp down ──────

    /// The calibration rung pending for the squat, if any.
    fn pending_rung(active: &WorkoutRecord) -> Option<ProposedSet> {
        squat_sets(active)
            .into_iter()
            .find(|s| {
                s.calibration
                    && !active
                        .completed_sets
                        .iter()
                        .any(|c| c.proposed_set_id == s.id)
            })
            .cloned()
    }

    /// 0, 1 or 2 reps: not a max, the next rung a fifth lighter (snapped
    /// down to what loads), no question, a CALIBRATION_STEP down.
    #[test]
    fn too_few_reps_step_the_ramp_down_a_fifth() {
        for reps in 0..Program::builtin().calibration.too_heavy_reps {
            let mut active = ramp_workout(200.0);
            complete(&mut active, "c1", reps, 2_000);
            assert_eq!(squat_plan(&active), vec![(160.0, true)], "{reps} reps");
            assert_eq!(rung_question(&active), None, "{reps} reps: no question");
            assert_eq!(
                causes(&active),
                vec![(WeightChangeCause::CalibrationStep, 200.0, 160.0)]
            );
            assert_eq!(active.proposed_sets[2].id, "b1", "ahead of bench");
        }
        // 0.8 × 135 = 108 snaps down to 105.
        let mut active = ramp_workout(135.0);
        complete(&mut active, "c1", 1, 2_000);
        assert_eq!(squat_plan(&active), vec![(105.0, true)]);
    }

    /// Where a fifth lighter snaps back to the same weight, one step under
    /// it; never under the empty bar.
    #[test]
    fn a_step_down_is_always_lighter_and_never_under_the_bar() {
        let step = |w: f32| {
            planning::stepped_down_calibration_weight(
                &Program::builtin(),
                "squat",
                w,
                None,
                AppWeightUnit::Lb,
            )
        };
        assert_eq!(step(50.0), Some(45.0), "0.8 × 50 is under the bar");
        assert_eq!(step(45.0), None, "nothing under the empty bar");
        // A stack in steps of 5: 0.8 × 5 = 4 snaps to 5, the same weight.
        let press = "leg_press";
        let machine = |w: f32| {
            planning::stepped_down_calibration_weight(
                &Program::builtin(),
                press,
                w,
                None,
                AppWeightUnit::Lb,
            )
        };
        assert_eq!(machine(10.0), Some(5.0));
        assert_eq!(machine(5.0), None);
        for w in [50.0, 95.0, 135.0, 225.0, 315.0] {
            let down = step(w).unwrap();
            assert!(down < w && down >= 45.0, "{w} → {down}");
        }
        // Kilograms: 0.8 × 100 kg = 80 kg.
        let kg = crate::weight_units::kg_to_pounds;
        let down = planning::stepped_down_calibration_weight(
            &Program::builtin(),
            "squat",
            kg(100.0),
            None,
            AppWeightUnit::Kg,
        )
        .unwrap();
        assert!((crate::weight_units::pounds_to_kg(down) - 80.0).abs() < 0.01);
    }

    /// A too-heavy rung on the empty bar has nothing lighter to try: the
    /// ramp settles from it as a set to failure of at least one rep.
    #[test]
    fn too_heavy_on_the_bar_settles() {
        let mut active = ramp_workout(45.0);
        complete(&mut active, "c1", 0, 2_000);
        assert!(squat_plan(&active).iter().all(|(_, rung)| !rung));
        assert_eq!(squat_plan(&active).len(), 3);
    }

    /// 3 or 4 reps settle the ramp, as a miss always did.
    #[test]
    fn three_or_four_reps_settle() {
        for reps in [3, 4] {
            let mut active = ramp_workout(200.0);
            complete(&mut active, "c1", reps, 2_000);
            let plan = squat_plan(&active);
            assert_eq!(plan.len(), 3, "{reps} reps");
            assert!(plan.iter().all(|(_, rung)| !rung), "{reps} reps");
        }
    }

    /// A step down then a full rung: the question is asked, as on any full
    /// rung, and the ramp climbs from there.
    #[test]
    fn a_full_rung_after_a_step_down_asks() {
        let mut active = ramp_workout(200.0);
        complete(&mut active, "c1", 0, 2_000);
        let rung2 = pending_rung(&active).unwrap();
        complete(&mut active, &rung2.id, 5, 2_200);
        assert_eq!(rung_question(&active).as_deref(), Some(rung2.id.as_str()));
        answer(&mut active, &rung2.id, RepsLeft::FivePlus);
        assert_eq!(
            pending_rung(&active).unwrap().target_weight,
            190.0,
            "easy climbs from 160"
        );
    }

    /// A step down then a 3–4 miss: the working sets come from that rung,
    /// not the too-heavy one.
    #[test]
    fn a_miss_after_a_step_down_settles_from_it() {
        let mut active = ramp_workout(200.0);
        complete(&mut active, "c1", 1, 2_000);
        let rung2 = pending_rung(&active).unwrap();
        complete(&mut active, &rung2.id, 4, 2_200);
        let decision = ramp_decision(200.0);
        let want = planning::working_sets_after_calibration(
            &Program::builtin(),
            "w1",
            &decision,
            Program::builtin()
                .estimate
                .shown_max(160.0, 4, 0.0, 1, false),
            AppWeightUnit::Lb,
        );
        let working: Vec<(f32, i32)> = squat_sets(&active)
            .iter()
            .filter(|s| !s.calibration)
            .map(|s| (s.target_weight, s.target_reps))
            .collect();
        let want: Vec<(f32, i32)> = want
            .iter()
            .map(|s| (s.target_weight, s.target_reps))
            .collect();
        assert_eq!(working, want);
        assert_eq!(
            causes(&active),
            vec![
                (WeightChangeCause::CalibrationStep, 200.0, 160.0),
                (WeightChangeCause::CalibrationSettled, 160.0, want[0].0),
            ]
        );
    }

    /// Too heavy after a rung done in full: the step down never goes back
    /// to or under that rung, it splits the gap; with nothing loadable
    /// between, the ramp settles from the full rung.
    #[test]
    fn a_step_down_stays_over_a_full_rung() {
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        answer(&mut active, "c1", RepsLeft::FivePlus);
        let rung2 = pending_rung(&active).unwrap();
        assert_eq!(rung2.target_weight, 115.0);
        complete(&mut active, &rung2.id, 2, 2_200);
        assert_eq!(
            pending_rung(&active).unwrap().target_weight,
            105.0,
            "steps down but stays over the 100 done in full"
        );

        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        answer(&mut active, "c1", RepsLeft::FivePlus);
        let rung2 = pending_rung(&active).unwrap();
        adjust(&mut active, "squat", 105.0);
        let rung2 = squat_sets(&active)
            .into_iter()
            .find(|s| s.id == rung2.id)
            .unwrap()
            .clone();
        assert_eq!(rung2.target_weight, 105.0);
        complete(&mut active, &rung2.id, 0, 2_200);
        // Settled from the 100 done in full, capped by the 105 it failed.
        let max = Program::builtin()
            .estimate
            .shown_max(100.0, 5, 1.0, 1, false)
            .min(
                Program::builtin()
                    .estimate
                    .shown_max(105.0, 1, 0.0, 1, false),
            );
        let want = planning::working_sets_after_calibration(
            &Program::builtin(),
            "w1",
            &ramp_decision(100.0),
            max,
            AppWeightUnit::Lb,
        );
        let working: Vec<(f32, i32)> = squat_sets(&active)
            .iter()
            .filter(|s| !s.calibration)
            .map(|s| (s.target_weight, s.target_reps))
            .collect();
        assert_eq!(working.len(), 3, "settled from the 100 done in full");
        assert_eq!(working[0], (want[0].target_weight, want[0].target_reps));
    }

    /// The sixth rung too heavy: the ramp can go no further, so it settles
    /// from that rung as best it can — a set to failure, at least one rep.
    #[test]
    fn a_too_heavy_sixth_rung_settles() {
        let mut active = ramp_workout(300.0);
        let mut at = 2_000;
        for n in 0..Program::builtin().calibration.max_rungs {
            let rung = pending_rung(&active).unwrap();
            complete(&mut active, &rung.id, 0, at);
            at += 200;
            let rungs = squat_sets(&active).iter().filter(|s| s.calibration).count();
            if n + 1 < Program::builtin().calibration.max_rungs {
                assert_eq!(rungs, n + 2, "rung {} steps down", n + 1);
            }
        }
        let rungs: Vec<f32> = squat_sets(&active)
            .iter()
            .filter(|s| s.calibration)
            .map(|s| s.target_weight)
            .collect();
        assert_eq!(rungs.len(), Program::builtin().calibration.max_rungs);
        assert!(rungs.windows(2).all(|w| w[1] < w[0]), "{rungs:?}");
        let last = *rungs.last().unwrap();
        let want = planning::working_sets_after_calibration(
            &Program::builtin(),
            "w1",
            &ramp_decision(300.0),
            Program::builtin()
                .estimate
                .shown_max(last, 1, 0.0, 1, false),
            AppWeightUnit::Lb,
        );
        let working: Vec<(f32, i32)> = squat_sets(&active)
            .iter()
            .filter(|s| !s.calibration)
            .map(|s| (s.target_weight, s.target_reps))
            .collect();
        assert_eq!(working.len(), 3);
        assert_eq!(working[0], (want[0].target_weight, want[0].target_reps));
    }

    /// Corrections either way re-settle by the same rules: a too-heavy rung
    /// corrected to 3 settles, and back to 2 steps down again; a 3-rep rung
    /// corrected to 2 steps down.
    #[test]
    fn correcting_a_too_heavy_rung_resettles_it() {
        let mut active = ramp_workout(200.0);
        complete(&mut active, "c1", 2, 2_000);
        let done = done_id(&active, "c1");
        assert_eq!(squat_plan(&active), vec![(160.0, true)]);
        edit(&mut active, &done, 3, 200.0);
        let plan = squat_plan(&active);
        assert_eq!(plan.len(), 3);
        assert!(plan.iter().all(|(_, rung)| !rung), "settled at 3");
        assert_eq!(
            causes(&active)
                .iter()
                .filter(|c| c.0 == WeightChangeCause::CalibrationStep)
                .count(),
            0,
            "the step down it took back is gone from the log"
        );
        edit(&mut active, &done, 2, 200.0);
        assert_eq!(squat_plan(&active), vec![(160.0, true)], "and back");

        let mut active = ramp_workout(200.0);
        complete(&mut active, "c1", 4, 2_000);
        let done = done_id(&active, "c1");
        edit(&mut active, &done, 1, 200.0);
        assert_eq!(squat_plan(&active), vec![(160.0, true)]);
    }

    /// Tapping a rep off a rung after Done (the way a miss is recorded)
    /// settles it again — while nothing after it has been lifted.
    #[test]
    fn tapping_a_rep_off_a_rung_settles_it() {
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        assert_eq!(squat_plan(&active), vec![], "waits for its answer");
        let done = done_id(&active, "c1");
        // Tapping a rep off records a miss: the ramp settles from it.
        edit(&mut active, &done, 4, 100.0);
        assert_eq!(squat_plan(&active), vec![(90.0, false); 3]);
        assert_eq!(
            causes(&active),
            vec![(WeightChangeCause::CalibrationSettled, 100.0, 90.0)],
        );
        // Back to a full rung: it waits for its answer again.
        edit(&mut active, &done, 5, 100.0);
        assert_eq!(squat_plan(&active), vec![], "waits again");
        assert_eq!(rung_question(&active).as_deref(), Some("c1"), "asks again");
    }

    #[test]
    fn a_rung_stands_once_a_set_after_it_is_lifted() {
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        answer(&mut active, "c1", RepsLeft::FivePlus);
        let rung2 = active.proposed_sets[1].id.clone();
        complete(&mut active, &rung2, 5, 2_200);
        let plan = squat_plan(&active);
        let done = done_id(&active, "c1");
        edit(&mut active, &done, 4, 100.0);
        assert_eq!(squat_plan(&active), plan);
    }

    /// Once a working set the rung settled is lifted, correcting the rung
    /// leaves the plan, and that set, where they are.
    #[test]
    fn a_settled_set_lifted_keeps_the_rung_settled() {
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 3, 2_000);
        let first = active.proposed_sets[1].id.clone();
        complete(&mut active, &first, 5, 2_200);
        let plan = squat_plan(&active);
        let done = done_id(&active, "c1");
        edit(&mut active, &done, 5, 100.0);
        assert_eq!(squat_plan(&active), plan);
        assert!(active.completed_sets.iter().all(|c| active
            .proposed_sets
            .iter()
            .any(|s| s.id == c.proposed_set_id)));
    }

    /// A weight typed mid-ramp moves the pending rung there: it is still a
    /// rung, with its id, and the ramp goes on from it.
    #[test]
    fn typing_a_weight_mid_ramp_moves_the_pending_rung() {
        let mut active = ramp_workout(45.0);
        complete(&mut active, "c1", 5, 2_000);
        answer(&mut active, "c1", RepsLeft::FivePlus);
        let pending_rung = active.proposed_sets[1].id.clone();
        assert!(active.proposed_sets[1].calibration);

        adjust(&mut active, "squat", 100.0);
        let squat = squat_sets(&active);
        assert_eq!(squat.len(), 2, "the done rung and the pending one");
        assert_eq!(squat[1].id, pending_rung, "the same rung");
        assert!(squat[1].calibration, "still ramping");
        assert_eq!(squat[1].target_weight, 100.0);
        assert_eq!(
            active.proposed_sets.last().unwrap().id,
            "b1",
            "other exercises stay behind"
        );
        assert_eq!(
            causes(&active).last(),
            Some(&(WeightChangeCause::UserAdjust, 50.0, 100.0))
        );
    }

    /// Fixing a done set's weight is a correction on the log; fixing only
    /// its reps is not a weight change.
    #[test]
    fn a_fixed_weight_is_a_correction() {
        let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
        active.exercise_logs.push(crate::pb::ExerciseLog {
            decision: Some(crate::pb::ExerciseDecision {
                exercise: "squat".to_string(),
                weight: 135.0,
                ..Default::default()
            }),
            changes: Vec::new(),
        });
        complete(&mut active, "s1", 5, 2_000);
        let id = done_id(&active, "s1");
        edit(&mut active, &id, 4, 135.0);
        assert!(causes(&active).is_empty());
        edit(&mut active, &id, 4, 125.0);
        assert_eq!(
            causes(&active),
            vec![(WeightChangeCause::Correction, 135.0, 125.0)]
        );
        let change = &active.exercise_logs[0].changes[0];
        assert_eq!((change.at_ms, change.from_set_id.as_str()), (9_000, "s1"));
        assert_eq!(
            active.planned_weight("squat"),
            135.0,
            "the plan's weight stands"
        );
    }

    #[test]
    fn adjusting_without_a_pending_rung_is_unchanged() {
        let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
        complete(&mut active, "s1", 5, 2_000);
        adjust(&mut active, "squat", 102.0);
        let ids: Vec<&str> = active.proposed_sets.iter().map(|s| s.id.as_str()).collect();
        assert_eq!(ids, vec!["s1", "s2"], "no sets added or removed");
        assert_eq!(
            active.proposed_sets[0].target_weight, 135.0,
            "done set untouched"
        );
        assert_eq!(
            active.proposed_sets[1].target_weight, 102.0,
            "moved in place, as before"
        );
    }

    #[test]
    fn done_twice_on_the_same_set_is_a_no_op() {
        let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
        complete(&mut active, "s1", 5, 2_000);
        let before = active.completed_sets.clone();
        complete(&mut active, "s1", 3, 2_050);
        assert_eq!(active.completed_sets, before, "one row, untouched");
    }

    /// Undoing a rung takes back the rung it appended, so doing it again
    /// appends one, not a second.
    #[test]
    fn an_undone_rung_takes_back_its_append() {
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        answer(&mut active, "c1", RepsLeft::FivePlus);
        assert_eq!(squat_plan(&active), vec![(115.0, true)], "climbed on easy");
        let done = done_id(&active, "c1");
        apply_delete_completed_set_to_active(
            &mut active,
            &SetUndone {
                workout_id: "w1".to_string(),
                completed_set_id: done,
            },
            AppWeightUnit::Lb,
            0,
        );
        assert_eq!(squat_plan(&active), Vec::<(f32, bool)>::new());
        assert!(causes(&active).is_empty(), "and its log entry");
        complete(&mut active, "c1", 5, 2_100);
        answer(&mut active, "c1", RepsLeft::FivePlus);
        assert_eq!(squat_plan(&active), vec![(115.0, true)], "appends once");
    }

    // ── How many more could you have done? ──────────────────────────────────

    fn answer(active: &mut WorkoutRecord, set_id: &str, reps_left: RepsLeft) {
        send_answer(active, set_id, reps_left, 0.0, AppWeightUnit::Lb);
    }

    /// A specific jump of `jump_lb` for the next rung.
    fn jump(active: &mut WorkoutRecord, set_id: &str, jump_lb: f32, unit: AppWeightUnit) {
        send_answer(active, set_id, RepsLeft::Unspecified, jump_lb, unit);
    }

    fn send_answer(
        active: &mut WorkoutRecord,
        set_id: &str,
        reps_left: RepsLeft,
        jump_lb: f32,
        unit: AppWeightUnit,
    ) {
        apply_answer_rung_to_active(
            active,
            &RungAnswered {
                workout_id: "w1".to_string(),
                proposed_set_id: set_id.to_string(),
                reps_left: reps_left as i32,
                jump_lb,
            },
            unit,
            3_000,
        );
    }

    /// A specific jump: the next rung is the rung plus it, snapped to
    /// what loads, still a rung, logged as a calibration step.
    #[test]
    fn a_jump_climbs_by_it_and_the_ramp_goes_on() {
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        jump(&mut active, "c1", 37.0, AppWeightUnit::Lb);
        assert_eq!(squat_plan(&active), vec![(135.0, true)], "137 loads as 135");
        assert_eq!(
            causes(&active),
            vec![(WeightChangeCause::CalibrationStep, 100.0, 135.0)]
        );
        assert_eq!(rung_question(&active), None, "answered");
        let done = &active.completed_sets[0];
        assert_eq!((done.jump_lb, done.reps_left), (37.0, 0));
        // The ramp goes on: the jumped rung asks in turn.
        let rung2 = squat_sets(&active)[1].id.clone();
        complete(&mut active, &rung2, 5, 2_200);
        assert_eq!(rung_question(&active).as_deref(), Some(rung2.as_str()));
        answer(&mut active, &rung2, RepsLeft::FivePlus);
        assert!(squat_plan(&active)[1].1, "a third rung");

        // Too small to load: still one step up.
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        jump(&mut active, "c1", 1.0, AppWeightUnit::Lb);
        assert_eq!(squat_plan(&active), vec![(105.0, true)]);
    }

    /// In kilograms the jump lands on kilogram plates.
    #[test]
    fn a_jump_in_kilograms_snaps_to_kilogram_plates() {
        use crate::weight_units::kg_to_pounds;
        let rung = kg_to_pounds(60.0);
        let mut active = ramp_workout(rung);
        complete(&mut active, "c1", 5, 2_000);
        jump(&mut active, "c1", kg_to_pounds(7.0), AppWeightUnit::Kg);
        let next = squat_plan(&active);
        assert_eq!(next.len(), 1);
        assert!(next[0].1);
        assert!(
            (next[0].0 - kg_to_pounds(67.5)).abs() < 0.01,
            "67 kg loads as 67.5: {}",
            next[0].0
        );
    }

    /// Exactly one of a range and a jump, and a jump in range: anything
    /// else is ignored, as is a jump to a question no longer open.
    #[test]
    fn a_bad_or_stale_jump_is_a_no_op() {
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        let before = active.clone();
        let lb = AppWeightUnit::Lb;
        send_answer(&mut active, "c1", RepsLeft::FivePlus, 20.0, lb);
        assert_eq!(active, before, "both");
        send_answer(&mut active, "c1", RepsLeft::Unspecified, 0.0, lb);
        assert_eq!(active, before, "neither");
        for bad in [-10.0, 200.5, f32::NAN, f32::INFINITY] {
            jump(&mut active, "c1", bad, lb);
            assert_eq!(active, before, "out of range: {bad}");
        }
        jump(&mut active, "c1", 200.0, lb);
        assert_eq!(
            squat_plan(&active),
            vec![(300.0, true)],
            "twice the rung is fine"
        );

        // Answered already, by a range or a jump: a jump is ignored.
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        answer(&mut active, "c1", RepsLeft::TwoToFour);
        let answered = active.clone();
        jump(&mut active, "c1", 50.0, lb);
        assert_eq!(active, answered, "answered by a range");
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        jump(&mut active, "c1", 50.0, lb);
        let jumped = active.clone();
        jump(&mut active, "c1", 20.0, lb);
        answer(&mut active, "c1", RepsLeft::ZeroToOne);
        assert_eq!(active, jumped, "answered by a jump");

        // The next rung started: too late.
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        answer(&mut active, "c1", RepsLeft::FivePlus);
        let rung2 = squat_sets(&active)[1].id.clone();
        start(&mut active, &rung2, 2_100);
        let before = active.clone();
        jump(&mut active, "c1", 50.0, lb);
        assert_eq!(active, before, "something is being lifted");
    }

    /// A jumped rung corrected to a miss drops the jump, and settles as a
    /// miss.
    #[test]
    fn a_jumped_rung_corrected_to_a_miss_drops_its_jump() {
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        jump(&mut active, "c1", 50.0, AppWeightUnit::Lb);
        let done = done_id(&active, "c1");
        edit(&mut active, &done, 4, 100.0);
        assert_eq!(active.completed_sets[0].jump_lb, 0.0);
        let max = Program::builtin()
            .estimate
            .shown_max(100.0, 4, 0.0, 1, false);
        assert_eq!(squat_plan(&active), settled_at(max));
    }

    /// The working sets a squat max gives this ramp's decision.
    fn settled_at(max: f32) -> Vec<(f32, bool)> {
        let (weight, _) = Program::builtin().choose(
            "squat",
            max,
            None,
            crate::plan::Shape {
                sets: 3,
                rep_low: 5,
                rep_high: 8,
            },
            AppWeightUnit::Lb,
        );
        vec![(weight, false); 3]
    }

    #[test]
    fn a_full_rung_asks_and_a_short_one_does_not() {
        let mut active = ramp_workout(100.0);
        assert_eq!(rung_question(&active), None, "nothing done yet");
        complete(&mut active, "c1", 5, 2_000);
        assert_eq!(rung_question(&active).as_deref(), Some("c1"));
        assert_eq!(
            get_workout_response_from_active(&active, 2_010).rung_question_set_id,
            "c1"
        );

        let mut short = ramp_workout(100.0);
        complete(&mut short, "c1", 4, 2_000);
        assert_eq!(rung_question(&short), None, "a miss settles, no question");

        let mut working = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
        complete(&mut working, "s1", 5, 2_000);
        assert_eq!(rung_question(&working), None, "a working set never asks");
    }

    /// 0–1: the ramp ends at that set, its max counting half a rep in
    /// reserve, laid out as a miss's is.
    #[test]
    fn zero_to_one_settles_the_ramp_at_that_set() {
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        answer(&mut active, "c1", RepsLeft::ZeroToOne);
        let max = Program::builtin()
            .estimate
            .shown_max(100.0, 5, 0.5, 1, false);
        assert_eq!(squat_plan(&active), settled_at(max));
        assert_eq!(squat_plan(&active), vec![(95.0, false); 3]);
        let done = done_id(&active, "c1");
        assert_eq!(
            squat_sets(&active)[1].id,
            uuid5(&done, 0),
            "ids from the done set, as a miss's"
        );
        assert_eq!(
            causes(&active),
            vec![(WeightChangeCause::CalibrationSettled, 100.0, 95.0)],
            "the step it took back is gone from the log"
        );
        assert_eq!(rung_question(&active), None, "answered");
        assert_eq!(
            active.completed_sets[0].reps_left,
            RepsLeft::ZeroToOne as i32
        );
    }

    /// 2–3 and 4+: the next rung is where the max they imply leaves a rep
    /// in reserve on five, never under the usual +10%.
    #[test]
    fn more_left_climbs_to_one_rep_in_reserve() {
        let unit = AppWeightUnit::Lb;
        for weight in [100.0, 200.0, 450.0] {
            for (reps_left, reserve) in [(RepsLeft::TwoToFour, 3.0), (RepsLeft::FivePlus, 8.0)] {
                let mut active = ramp_workout(weight);
                complete(&mut active, "c1", 5, 2_000);
                answer(&mut active, "c1", reps_left);
                let usual =
                    planning::next_calibration_weight(&Program::builtin(), "squat", weight, unit);
                let max = Program::builtin()
                    .estimate
                    .shown_max(weight, 5, reserve, 1, false);
                let next = squat_plan(&active);
                assert_eq!(next.len(), 1);
                assert!(next[0].1, "still a rung");
                assert!(
                    next[0].0 >= usual,
                    "never under +10%: {weight} {reps_left:?}"
                );
                assert!(
                    next[0].0 * 1.2 <= max + 1e-3 || next[0].0 == usual,
                    "a rep in reserve on five: {weight} {reps_left:?}"
                );
                assert_eq!(
                    causes(&active),
                    vec![(WeightChangeCause::CalibrationStep, weight, next[0].0)]
                );
            }
        }
        // 2–4 implies 1.27× the rung: a rep left at 1.06×, so +10% stands.
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        answer(&mut active, "c1", RepsLeft::TwoToFour);
        assert_eq!(squat_plan(&active), vec![(110.0, true)]);
        // 5+ implies 1.43×: a rep left at about 1.19×, well past +10%.
        let mut active = ramp_workout(200.0);
        complete(&mut active, "c1", 5, 2_000);
        answer(&mut active, "c1", RepsLeft::FivePlus);
        assert_eq!(
            planning::next_calibration_weight(&Program::builtin(), "squat", 200.0, unit),
            220.0
        );
        assert_eq!(squat_plan(&active), vec![(235.0, true)]);
    }

    #[test]
    fn a_full_rung_waits_for_its_answer_then_climbs() {
        let mut active = ramp_workout(450.0);
        complete(&mut active, "c1", 5, 2_000);
        // Nothing loads into the workout until the rung is answered.
        assert_eq!(squat_plan(&active), vec![], "the rung waits for its answer");
        answer(&mut active, "c1", RepsLeft::FivePlus);
        assert_eq!(
            squat_plan(&active),
            vec![(535.0, true)],
            "easy climbs bigger"
        );
    }

    /// An answered rung, then a miss on the rung after it: the miss
    /// settles the ramp as ever.
    #[test]
    fn a_miss_after_an_answer_still_settles_it() {
        let mut active = ramp_workout(450.0);
        complete(&mut active, "c1", 5, 2_000);
        answer(&mut active, "c1", RepsLeft::FivePlus);
        let (rung2, weight) = {
            let set = &squat_sets(&active)[1];
            (set.id.clone(), set.target_weight)
        };
        complete(&mut active, &rung2, 4, 2_200);
        let max = Program::builtin()
            .estimate
            .shown_max(weight, 4, 0.0, 1, false);
        assert_eq!(squat_plan(&active)[1..], settled_at(max)[..]);
        assert_eq!(rung_question(&active), None);
    }

    /// An answer only counts on the open question: not twice, not to a set
    /// before the latest, not once something is lifted, not on a miss.
    #[test]
    fn a_stale_answer_is_a_no_op() {
        // Answered already: the second answer changes nothing.
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        answer(&mut active, "c1", RepsLeft::ZeroToOne);
        let settled = active.clone();
        answer(&mut active, "c1", RepsLeft::FivePlus);
        assert_eq!(active, settled, "the ramp settled: ignored");

        // A rung after it done: the first rung's question is gone.
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        answer(&mut active, "c1", RepsLeft::FivePlus);
        let rung2 = squat_sets(&active)[1].id.clone();
        complete(&mut active, &rung2, 5, 2_200);
        let before = active.clone();
        answer(&mut active, "c1", RepsLeft::ZeroToOne);
        assert_eq!(active, before, "not the latest rung");
        answer(&mut active, &rung2, RepsLeft::Unspecified);
        assert_eq!(active, before, "no answer");
        answer(&mut active, "nope", RepsLeft::ZeroToOne);
        assert_eq!(active, before, "an unknown set");

        // The next rung started: the weight is on the bar.
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        answer(&mut active, "c1", RepsLeft::FivePlus);
        let rung2 = squat_sets(&active)[1].id.clone();
        start(&mut active, &rung2, 2_100);
        assert_eq!(rung_question(&active), None);
        let before = active.clone();
        answer(&mut active, "c1", RepsLeft::ZeroToOne);
        assert_eq!(active, before, "something is being lifted");

        // Another lift's set done after it.
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        complete(&mut active, "b1", 5, 2_100);
        let before = active.clone();
        answer(&mut active, "c1", RepsLeft::ZeroToOne);
        assert_eq!(active, before, "not the latest set");

        // A miss: it ran to failure, nothing to ask.
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 4, 2_000);
        let before = active.clone();
        answer(&mut active, "c1", RepsLeft::FivePlus);
        assert_eq!(active, before, "a miss");
    }

    /// The sixth rung asks like any other; answering it settles the ramp.
    #[test]
    fn the_sixth_rung_asks_before_settling() {
        let mut active = ramp_workout(100.0);
        let mut at = 2_000;
        fn next_rung(active: &WorkoutRecord) -> String {
            squat_sets(active)
                .into_iter()
                .find(|s| {
                    s.calibration
                        && !active
                            .completed_sets
                            .iter()
                            .any(|c| c.proposed_set_id == s.id)
                })
                .unwrap()
                .id
                .clone()
        }
        for _ in 0..Program::builtin().calibration.max_rungs - 1 {
            let rung = next_rung(&active);
            complete(&mut active, &rung, 5, at);
            answer(&mut active, &rung, RepsLeft::FivePlus);
            at += 200;
        }
        let sixth = next_rung(&active);
        complete(&mut active, &sixth, 5, at);
        assert_eq!(
            rung_question(&active).as_deref(),
            Some(sixth.as_str()),
            "the last rung asks too"
        );
        answer(&mut active, &sixth, RepsLeft::FivePlus);
        assert_eq!(rung_question(&active), None, "answered, and settled");
    }

    /// A rung answered, then corrected to a miss: the answer goes with it.
    #[test]
    fn a_rung_corrected_to_a_miss_drops_its_answer() {
        let mut active = ramp_workout(450.0);
        complete(&mut active, "c1", 5, 2_000);
        answer(&mut active, "c1", RepsLeft::FivePlus);
        let done = done_id(&active, "c1");
        edit(&mut active, &done, 4, 450.0);
        assert_eq!(
            active.completed_sets[0].reps_left,
            RepsLeft::Unspecified as i32
        );
        edit(&mut active, &done, 5, 450.0);
        assert_eq!(squat_plan(&active), vec![], "waits for its answer again");
        assert_eq!(rung_question(&active).as_deref(), Some("c1"), "asks again");
    }
}
