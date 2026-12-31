//! The calibration ramp: what a done rung appends (the next rung, or the
//! working sets the ramp settles on), and that append taken back or
//! settled afresh when its rung changes.

use super::*;
use crate::collections::FastSet;

/// A calibration rung, done: append what its reps call for (see
/// `would_append`) straight after it, and log the weight it moves to.
pub(super) fn settle_rung(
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
    if workout_ref.done_in_order && has_append(workout_ref, completed_set_id) {
        return;
    }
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

/// Another set is started or done while a rung's "how was that" is open:
/// the question goes unanswered, so the usual next rung stands, and the
/// lift can still be finished.
pub(super) fn pass_over_question(workout_ref: &mut WorkoutRecord, unit: AppWeightUnit, at: i64) {
    let Some(set_id) = super::questions::rung_question(workout_ref) else {
        return;
    };
    let Some(done) = workout_ref
        .completed_sets
        .iter()
        .find(|c| c.proposed_set_id == set_id && c.ended_at_ms != 0)
        .map(|c| c.id.clone())
    else {
        return;
    };
    settle_rung(workout_ref, &done, unit, at);
}

/// Recompute what a calibration rung leads to, after its reps or its answer
/// changed: take back what it appended and settle it afresh — unless it's a
/// full rung still waiting for its "how was that" answer, which appends
/// nothing (the ramp holds there). Only while what is pending for the
/// exercise is exactly that append (empty while it awaits its answer); once a
/// set after it is done or the weight was typed, the plan stands.
pub(super) fn resettle_rung(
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
/// appended) until the person says how it went — Easy, Perfect or Hard — or moves on
/// to another set (`pass_over_question`): it is still the latest done set,
/// with nothing being lifted.
fn rung_awaits_answer(workout_ref: &WorkoutRecord, completed_set_id: &str) -> bool {
    let Some(rung) = rung_of(workout_ref, completed_set_id) else {
        return false;
    };
    workout_ref.workout.lifting_set_id.is_empty()
        && super::state::last_done(workout_ref).is_some_and(|done| {
            done.id == completed_set_id
                && done.actual_reps >= rung.target_reps
                && done.reps_left == RepsLeft::Unspecified as i32
                && done.jump_lb == 0.0
        })
}

/// The calibration rung a done set lifted, if it was one.
pub(super) fn rung_of(workout_ref: &WorkoutRecord, completed_set_id: &str) -> Option<ProposedSet> {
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
/// done `rung` appends. Too heavy (fewer than `too_heavy_reps` reps, `Calibration::too_heavy`), with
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
/// answer of 0–1 or just right, or the last rung → the decision's working sets, planned
/// from the max the rung shows (`Estimate::shown_max`: no reserve on a
/// miss, the answer's on an answered rung, what the working sets need on
/// one just right, so they land on its weight, the usual on a full rung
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
    // The right weight: the working sets go at it, so its max is the one
    // they take (`Estimate::max_needed`).
    let just_right = full && done.reps_left == RepsLeft::JustRight as i32;
    let settled_by_answer = just_right || (full && done.reps_left == RepsLeft::ZeroToOne as i32);
    let lifted = if done.actual_weight > 0.0 {
        done.actual_weight
    } else {
        rung.target_weight
    };
    let workout_id = &rung.workout_id;
    let more = rungs < c.max_rungs;
    let metres = program.goes_further(&rung.exercise, &decision.progression_kind);
    let too_heavy = c.too_heavy(done.actual_reps, rung.target_reps, metres);
    let rung_reps = if metres { rung.target_reps } else { c.reps };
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
    // Rules with longer steps after "5+" (`five_plus_factor`): once a rung
    // fell short, none climbs back to its weight. A jump asked for goes
    // where it says.
    let failed = (c.five_plus_factor > 1.0)
        .then(|| lightest_short(proposed_sets, completed_sets, &rung.exercise))
        .flatten();
    let long_step = (c.five_plus_factor > 1.0
        && failed.is_none()
        && full
        && done.reps_left == RepsLeft::FivePlus as i32)
        .then(|| program.snap_lb(&rung.exercise, lifted * c.five_plus_factor, unit));
    // Under the failure by a step; None when that is no heavier than what
    // was just done: the ramp settles there.
    let under_failure = |weight: f32| match failed {
        Some(short) if done.jump_lb <= 0.0 => {
            let step = program.step_lb(&rung.exercise, unit);
            let most = program.snap_down_lb(&rung.exercise, short - step, unit);
            (most > lifted + 1e-3).then(|| weight.min(most))
        }
        _ => Some(weight),
    };
    let next = stepped.unwrap_or_else(|| {
        let up = (full && !settled_by_answer && more)
            .then(|| match answer {
                Some(reserve) => planning::answered_calibration_weight(
                    program,
                    &rung.exercise,
                    (lifted, rung_reps),
                    reserve,
                    unit,
                )
                .max(long_step.unwrap_or(0.0)),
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
            .and_then(under_failure);
        if let Some(weight) = up {
            Next::Rung(weight)
        } else {
            // A too-heavy rung settles only when the ramp can go no further
            // (the sixth rung, or nothing lighter loads): read as best it
            // can be, with at least one rep.
            Next::Settle {
                weight: lifted,
                reps: done.actual_reps.max(1),
                reserve: match (full, answer) {
                    (false, _) => 0.0,
                    _ if just_right => program.estimate.reserve(decision.sets),
                    (true, Some(reserve)) => reserve,
                    (true, None) => usual,
                },
            }
        }
    });
    let mut appended = match next {
        Next::Rung(weight) => vec![planning::rung(program, workout_id, decision, weight)],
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

/// The lightest rung of `exercise` short of its reps.
fn lightest_short(
    proposed_sets: &[ProposedSet],
    completed_sets: &[CompletedSet],
    exercise: &str,
) -> Option<f32> {
    done_rungs(proposed_sets, completed_sets, exercise)
        .filter(|(c, rung, _)| c.actual_reps < rung.target_reps)
        .map(|(_, _, weight)| weight)
        .reduce(f32::min)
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

/// The ids of the sets a done set `completed_set_id` may append.
fn appended_ids(completed_set_id: &str) -> FastSet<String> {
    (0..64).map(|n| derived_id(completed_set_id, n)).collect()
}

/// Whether the done set `completed_set_id` appended sets already, removed
/// since or not.
fn has_append(workout_ref: &WorkoutRecord, completed_set_id: &str) -> bool {
    let ours = appended_ids(completed_set_id);
    workout_ref
        .proposed_sets
        .iter()
        .any(|s| ours.contains(&s.id))
}

/// Whether one of the sets the done set `completed_set_id` appended has
/// been lifted.
fn append_lifted(workout_ref: &WorkoutRecord, ours: &FastSet<String>) -> bool {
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
pub(super) fn take_back_append(workout_ref: &mut WorkoutRecord, completed_set_id: &str) -> bool {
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
