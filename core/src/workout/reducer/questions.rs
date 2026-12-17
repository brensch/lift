//! "How many more could you have done?": when a done set asks it, and what
//! its answer changes.

use super::ramp::{resettle_rung, rung_of};
use super::state::last_done_set;
use super::*;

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
