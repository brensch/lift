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

/// The reps left after a done set, as apps before 26.51.8 asked: recorded on
/// the set if it was done in full and has no answer yet, and read as it was
/// then (`plan::walk`). Anything else is a no-op.
pub fn apply_answer_effort_to_active(workout_ref: &mut WorkoutRecord, req: &EffortAnswered) {
    let answer = RepsLeft::try_from(req.reps_left).unwrap_or(RepsLeft::Unspecified);
    let target = workout_ref
        .proposed_sets
        .iter()
        .find(|s| s.id == req.proposed_set_id && s.is_working() && !s.cancelled)
        .map(|s| s.target_reps);
    let done = workout_ref
        .completed_sets
        .iter_mut()
        .filter(|c| c.proposed_set_id == req.proposed_set_id && c.ended_at_ms != 0)
        .max_by_key(|c| c.ended_at_ms);
    if let (Some(target), Some(done)) = (target, done) {
        if done.actual_reps >= target && done.reps_left == RepsLeft::Unspecified as i32 {
            done.reps_left = answer as i32;
        }
    }
}

/// Whether every set of `exercise` is done: at least one working set, and
/// nothing of it left to do.
pub fn lift_done(record: &WorkoutRecord, exercise: &str) -> bool {
    let done = done_set_ids(&record.completed_sets);
    let mut sets = record
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == exercise && !s.cancelled && s.is_working())
        .peekable();
    sets.peek().is_some() && sets.all(|s| done.contains(s.id.as_str()))
}

/// Whether the person can say how `exercise` went: the programme says what
/// an answer does (its decision's `answers`), and its sets are all done
/// with every rep hit. A miss already says how it went.
pub fn lift_asks(record: &WorkoutRecord, exercise: &str) -> bool {
    record
        .decision(exercise)
        .is_some_and(|d| d.answers.is_some())
        && lift_done(record, exercise)
        && crate::exercise_progress::session_outcomes(record)
            .get(exercise)
            .is_some_and(|o| o.all_hit())
}

/// The lift whose last set was the last thing done, when it asks how it
/// went and has no answer, until another set starts.
pub fn lift_question(record: &WorkoutRecord) -> Option<String> {
    if record.workout.ended_at_ms > 0 || !record.workout.lifting_set_id.is_empty() {
        return None;
    }
    let last = last_done_set(&record.completed_sets)?;
    let set = record
        .proposed_sets
        .iter()
        .find(|s| s.id == last.proposed_set_id)?;
    (record.lift_answer(&set.exercise) == LiftAnswer::Unspecified
        && lift_asks(record, &set.exercise))
    .then(|| set.exercise.clone())
}

/// How a lift went, as the person says it: kept on its log, over any
/// earlier answer, until the workout ends.
pub fn apply_answer_lift_to_active(
    record: &mut WorkoutRecord,
    req: &LiftAnswered,
) -> Result<(), WorkoutError> {
    let answer = LiftAnswer::try_from(req.answer).unwrap_or_default();
    if answer == LiftAnswer::Unspecified {
        return Err(WorkoutError::FailedPrecondition("Not an answer"));
    }
    if record.workout.ended_at_ms > 0 || !lift_asks(record, &req.exercise) {
        return Err(WorkoutError::FailedPrecondition(
            "That lift isn't asking how it went",
        ));
    }
    record.answer_lift(&req.exercise, answer);
    Ok(())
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
