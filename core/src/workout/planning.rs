//! Laying out a flat-set workout. A workout is an ordered list of
//! ProposedSets; "the sets for one exercise" is derived, never stored.
//! Each lift's block is laid out from its recorded decision. Four
//! operations cover everything the app can do to a plan mid-session: add
//! exercises, adjust a weight, remove an exercise, reorder blocks — plus
//! the calibration ramp's appends, which the reducer drives.

use super::*;
use crate::history::done_set_ids;
use crate::ids::Ids;
use crate::pb::{ExerciseDecision, ExerciseLog, WeightChange, WeightChangeCause};
use crate::plan::Shape;
use crate::program::Program;
use crate::weight_units::{simplest_loadable_near, AppWeightUnit};
use std::collections::HashSet;

/// The program's warmup ladder (`warmups.ladder`) climbing to the working
/// weight, each step expressed as the simplest plate step-up in `unit` —
/// empty bar first, then loads that prefer one big plate over several
/// small ones. Computed in the display unit and returned in pounds
/// (storage). The single source of warmup generation — the app renders
/// these, it never computes them.
fn generate_warmup_defs(
    program: &Program,
    working_weight_lb: f32,
    unit: AppWeightUnit,
) -> Vec<(f32, i32)> {
    let bar = program.equipment.plates.bar(unit);
    let pl = program.equipment.plates.plates(unit);
    let smallest = pl.last().copied().unwrap_or(2.5);

    let working = unit.from_lb(working_weight_lb);
    // Warmups must sit below the working weight by at least one small plate.
    let max = (working - smallest).max(smallest);

    let ladder = &program.warmups.ladder;
    let mut out = Vec::with_capacity(ladder.len());
    let mut prev = 0.0_f32; // in display units
    for (idx, step) in ladder.iter().enumerate() {
        let target = working * step.fraction;
        let mut chosen = if idx == 0 && max >= bar {
            bar // start with the empty bar
        } else {
            simplest_loadable_near(target, bar, pl, smallest, max)
        };
        if chosen < prev {
            chosen = prev;
        }
        // A rung at the same weight as the one before it is the same lift
        // again: a light working weight would otherwise warm up on the empty
        // bar four times. Keep the first rung at each weight.
        if idx > 0 && chosen == prev {
            continue;
        }
        prev = chosen;
        out.push((unit.to_lb(chosen), step.reps));
    }

    out
}

fn make_set(
    workout_id: &str,
    exercise: &str,
    reps: i32,
    weight: f32,
    warmup: bool,
    rest_seconds: i32,
) -> ProposedSet {
    ProposedSet {
        id: String::new(), // the caller gives it one
        workout_id: workout_id.to_string(),
        workout_order: 0, // assigned by renumbering
        exercise: exercise.to_string(),
        target_reps: reps,
        target_weight: weight,
        warmup,
        rest_seconds,
        cancelled: false,
        calibration: false,
        skipped: false,
        ..Default::default()
    }
}

/// What every set of a lift carries from its decision: what its number
/// counts, sides, a tempo cue and its group.
pub fn dress(mut set: ProposedSet, decision: &ExerciseDecision) -> ProposedSet {
    set.measure = decision.measure;
    set.per_side = decision.per_side;
    set.tempo = decision.tempo.clone();
    set.group = decision.group.clone();
    set
}

/// The warmup ladder up to `working_weight`. The last warmup rolls
/// straight into the first working set, so it rests `rest` like one
/// rather than the short between-warmups rest.
fn warmup_sets(
    program: &Program,
    workout_id: &str,
    exercise: &str,
    working_weight: f32,
    rest: i32,
    unit: AppWeightUnit,
) -> Vec<ProposedSet> {
    let defs = generate_warmup_defs(program, working_weight, unit);
    let count = defs.len();
    defs.into_iter()
        .enumerate()
        .map(|(idx, (weight, reps))| {
            let rest = if idx + 1 == count {
                rest
            } else {
                program.warmups.rest_seconds
            };
            make_set(workout_id, exercise, reps, weight, true, rest)
        })
        .collect()
}

/// One rung of the calibration ramp: the program's rung reps at `weight`,
/// its rung rest whatever happened.
pub fn calibration_set(
    program: &Program,
    workout_id: &str,
    exercise: &str,
    weight: f32,
) -> ProposedSet {
    let c = &program.calibration;
    let mut set = make_set(workout_id, exercise, c.reps, weight, false, c.rest_seconds);
    set.calibration = true;
    set
}

/// The next rung up from `weight`: the larger of one equipment step and
/// `calibration.rung_factor`, snapped to what the exercise can load.
pub fn next_calibration_weight(
    program: &Program,
    exercise: &str,
    weight: f32,
    unit: AppWeightUnit,
) -> f32 {
    let step = program.step_lb(exercise, unit);
    program.snap_lb(
        exercise,
        (weight + step).max(weight * program.calibration.rung_factor),
        unit,
    )
}

/// The rung after one too heavy at `weight` (fewer than
/// `calibration.too_heavy_reps` reps): `calibration.step_down` of it,
/// snapped down to what the exercise can load, and at least one step under
/// the rung. Never under the lightest load (the empty bar, or one step),
/// and never back at or under `above`, the heaviest rung this ramp already
/// did in full — that weight is known; the next to try is at least a step
/// over it. None when nothing loadable is left between: there is nothing
/// lighter to try.
pub fn stepped_down_calibration_weight(
    program: &Program,
    exercise: &str,
    weight: f32,
    above: Option<f32>,
    unit: AppWeightUnit,
) -> Option<f32> {
    let step = program.step_lb(exercise, unit);
    let lighter = program.snap_down_lb(exercise, weight * program.calibration.step_down, unit);
    let mut down = if lighter < weight - 1e-3 {
        lighter
    } else {
        program.snap_down_lb(exercise, weight - step, unit)
    };
    if let Some(full) = above {
        down = down.max(program.snap_lb(exercise, full + step, unit));
    }
    (down < weight - 1e-3).then_some(down)
}

/// The rung after one done in full at `weight` whose answer counted
/// `reserve` reps left: the max that shows (`Estimate::shown_max`), and
/// from it the heaviest loadable weight leaving the usual reserve on a
/// rung — never lighter than the usual rung (`next_calibration_weight`).
pub fn answered_calibration_weight(
    program: &Program,
    exercise: &str,
    weight: f32,
    reserve: f32,
    unit: AppWeightUnit,
) -> f32 {
    let usual = next_calibration_weight(program, exercise, weight, unit);
    let reps = program.calibration.reps;
    let max = program.estimate.shown_max(weight, reps, reserve, 1, false);
    let one_left = program.estimate.weight_for(max, reps, 1);
    program.snap_down_lb(exercise, one_left, unit).max(usual)
}

/// The rung after one done in full at `weight` answered with a specific
/// jump of `jump_lb`: `weight + jump_lb` snapped to what the exercise can
/// load, and at least one step over the rung, so a jump too small to load
/// still climbs.
pub fn jumped_calibration_weight(
    program: &Program,
    exercise: &str,
    weight: f32,
    jump_lb: f32,
    unit: AppWeightUnit,
) -> f32 {
    let snapped = program.snap_lb(exercise, weight + jump_lb, unit);
    if snapped > weight + 1e-3 {
        return snapped;
    }
    program.snap_lb(exercise, weight + program.step_lb(exercise, unit), unit)
}

/// The working sets a ramp settles on: the decision's sets, the weight and
/// reps the found `max` gives in its rep range (`Program::choose`, no last
/// weight), its rest.
pub fn working_sets_after_calibration(
    program: &Program,
    workout_id: &str,
    decision: &ExerciseDecision,
    max: f32,
    unit: AppWeightUnit,
) -> Vec<ProposedSet> {
    let (weight, reps) = program.choose(&decision.exercise, max, None, Shape::of(decision), unit);
    working_sets(program, workout_id, decision, weight, reps, unit)
}

/// The most working sets one decision lays out. The app decides at most 20
/// (`api.rs` refuses more); this only keeps a hand-made decision from
/// asking for billions.
const MOST_WORKING_SETS: i32 = 10_000;

/// The decision's working sets at `weight` × `reps`: its scheme's sets
/// one by one where it has them (each at its share of `weight`, a set
/// without its own number at `reps`), otherwise `sets` identical ones, as
/// every decision before schemes. Ids are fresh; callers set them.
fn working_sets(
    program: &Program,
    workout_id: &str,
    decision: &ExerciseDecision,
    weight: f32,
    reps: i32,
    unit: AppWeightUnit,
) -> Vec<ProposedSet> {
    if decision.scheme_sets.is_empty() {
        return (0..decision.sets.clamp(1, MOST_WORKING_SETS))
            .map(|_| {
                dress(
                    make_set(
                        workout_id,
                        &decision.exercise,
                        reps,
                        weight,
                        false,
                        decision.rest_seconds,
                    ),
                    decision,
                )
            })
            .collect();
    }
    decision
        .scheme_sets
        .iter()
        .take(MOST_WORKING_SETS as usize)
        .map(|planned| {
            let fraction = share(planned.fraction);
            let mut set = make_set(
                workout_id,
                &decision.exercise,
                if planned.reps > 0 { planned.reps } else { reps },
                scaled(program, &decision.exercise, weight, fraction, unit),
                false,
                planned.rest_seconds,
            );
            set.role = planned.role;
            set.amrap = planned.amrap;
            set.target_rir = planned.rir;
            set.every_seconds = planned.every_seconds;
            set.fraction = fraction;
            set.on_miss = planned.on_miss;
            dress(set, decision)
        })
        .collect()
}

/// A recorded share of the working weight: 0 (a set from before shares)
/// is the whole.
pub fn share(fraction: f32) -> f32 {
    if fraction > 0.0 {
        fraction
    } else {
        1.0
    }
}

/// `weight` × `fraction`, loadable: the whole weight is left as given (it
/// was snapped when it was decided).
pub fn scaled(
    program: &Program,
    exercise: &str,
    weight: f32,
    fraction: f32,
    unit: AppWeightUnit,
) -> f32 {
    if fraction == 1.0 {
        weight
    } else {
        program.snap_lb(exercise, weight * fraction, unit)
    }
}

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

/// One lift's block, laid out from its decision: the warmup ladder (where
/// it has one) then the working sets — or, on a calibration session, the
/// single opening rung. Orders are assigned by the caller's renumbering.
fn block_sets(
    program: &Program,
    workout_id: &str,
    decision: &ExerciseDecision,
    unit: AppWeightUnit,
    ids: &mut Ids,
) -> Vec<ProposedSet> {
    let mut sets = if decision.calibration {
        vec![dress(
            calibration_set(program, workout_id, &decision.exercise, decision.weight),
            decision,
        )]
    } else {
        let mut sets = if decision.warmups {
            warmup_sets(
                program,
                workout_id,
                &decision.exercise,
                decision.weight,
                decision.rest_seconds,
                unit,
            )
            .into_iter()
            .map(|set| dress(set, decision))
            .collect()
        } else {
            Vec::new()
        };
        sets.extend(working_sets(
            program,
            workout_id,
            decision,
            decision.weight,
            decision.reps,
            unit,
        ));
        sets
    };
    for set in &mut sets {
        set.id = ids.new_id();
    }
    sets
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
            changes: Vec::new(),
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
            if from_set_id.is_empty() {
                from_set_id = set.id.clone();
            }
        }
    }
    let rest = rest.unwrap_or(0);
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
            set.measure = like.measure;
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
    let rank: std::collections::HashMap<&str, usize> = req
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

/// Undone sets changed one by one; a rest for a done set is the rest after
/// it, from when it ended. A set it doesn't have, a change to a done set
/// other than its rest, or a number out of range changes nothing.
pub fn apply_plan_sets(
    workout_ref: &mut WorkoutRecord,
    req: &SetsPlanned,
) -> Result<(), WorkoutError> {
    require_open_workout(workout_ref)?;
    let done = done_set_ids(&workout_ref.completed_sets);
    for change in &req.sets {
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
            || change.target_rir.is_some_and(|r| r > 10)
            || change.tempo.as_ref().is_some_and(|t| t.len() > 20)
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
            set.miss_from.clear();
            set.weight_before_miss = 0.0;
        }
        if let Some(reps) = change.target_reps {
            set.target_reps = reps;
        }
        if let Some(amrap) = change.amrap {
            set.amrap = amrap;
        }
        if let Some(rir) = change.target_rir {
            set.target_rir = (rir >= 0).then_some(rir);
        }
        if let Some(tempo) = &change.tempo {
            set.tempo = tempo.clone();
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
    Ok(())
}

/// Whether a set ends its lift's round: the lift's next set is a main one
/// (not a drop or a mini-set), or it has none.
fn ends_round(sets: &[ProposedSet], k: usize) -> bool {
    let set = &sets[k];
    sets[k + 1..]
        .iter()
        .find(|s| s.exercise == set.exercise && !s.cancelled)
        .is_none_or(|next| {
            !matches!(
                crate::pb::SetRole::try_from(next.role),
                Ok(crate::pb::SetRole::Drop | crate::pb::SetRole::Mini)
            )
        })
}

/// The given lifts' undone sets moved together, each lift's in a block
/// and the lifts in the given order, to where the first of them is.
fn gather(workout_ref: &mut WorkoutRecord, exercises: &[String], done: &HashSet<String>) {
    let moved = |s: &ProposedSet| exercises.contains(&s.exercise) && !done.contains(&s.id);
    let Some(first) = workout_ref.proposed_sets.iter().position(moved) else {
        return;
    };
    let mut taken: Vec<ProposedSet> = Vec::new();
    let mut kept: Vec<ProposedSet> = Vec::new();
    for (i, set) in workout_ref.proposed_sets.drain(..).enumerate() {
        if i >= first && moved(&set) {
            taken.push(set);
        } else {
            kept.push(set);
        }
    }
    taken.sort_by_key(|s| exercises.iter().position(|e| *e == s.exercise));
    // Everything before the first moved set was kept.
    kept.splice(first..first, taken);
    workout_ref.proposed_sets = kept;
}

/// The given lifts made one group: their undone sets alternate, round by
/// round, where the first of them is. Each lift's round ends on the
/// program's transition rest, the last lift's on the group's rest (or its
/// own). A lift without sets to do, or fewer than two lifts, is refused.
pub fn apply_group_exercises(
    workout_ref: &mut WorkoutRecord,
    req: &ExercisesGrouped,
) -> Result<(), WorkoutError> {
    require_open_workout(workout_ref)?;
    let mut exercises: Vec<String> = Vec::new();
    for e in &req.exercises {
        if !exercises.contains(e) {
            exercises.push(e.clone());
        }
    }
    if exercises.len() < 2 {
        return Err(WorkoutError::FailedPrecondition(
            "A group is two lifts or more",
        ));
    }
    if !(0..=3600).contains(&req.rest_seconds) {
        return Err(WorkoutError::FailedPrecondition("Out of range"));
    }
    let done = done_set_ids(&workout_ref.completed_sets);
    let undone = |s: &ProposedSet| !s.cancelled && !done.contains(&s.id);
    for e in &exercises {
        if !workout_ref
            .proposed_sets
            .iter()
            .any(|s| s.exercise == *e && undone(s))
        {
            return Err(WorkoutError::FailedPrecondition(
                "A lift with no sets to do",
            ));
        }
    }
    // Out of any group they were in first, then in this one.
    apply_ungroup_exercises(
        workout_ref,
        &ExercisesUngrouped {
            workout_id: req.workout_id.clone(),
            exercises: exercises.clone(),
        },
    )?;
    let used: HashSet<String> = workout_ref
        .proposed_sets
        .iter()
        .map(|s| s.group.clone())
        .collect();
    let id = (1..)
        .map(|n| format!("g{n}"))
        .find(|g| !used.contains(g))
        .unwrap_or_default();
    let transition = workout_ref.program.transition_seconds;
    gather(workout_ref, &exercises, &done);
    for (m, exercise) in exercises.iter().enumerate() {
        let own = workout_ref
            .decision(exercise)
            .map(|d| d.rest_seconds)
            .unwrap_or(0);
        let round_rest = if m + 1 < exercises.len() {
            transition
        } else if req.rest_seconds > 0 {
            req.rest_seconds
        } else {
            own
        };
        for k in 0..workout_ref.proposed_sets.len() {
            let set = &workout_ref.proposed_sets[k];
            if set.exercise != *exercise || done.contains(&set.id) || set.cancelled {
                continue;
            }
            let round_end = set.is_working() && ends_round(&workout_ref.proposed_sets, k);
            let set = &mut workout_ref.proposed_sets[k];
            set.group = id.clone();
            if round_end && !set.rest_fixed {
                set.rest_seconds = round_rest;
            }
        }
    }
    workout_ref.renumber_sets();
    Ok(())
}

/// The given lifts out of their groups: their undone sets back to one lift
/// after another, each round's rest the lift's own again. A group left
/// with one lift is no group: it comes out too.
pub fn apply_ungroup_exercises(
    workout_ref: &mut WorkoutRecord,
    req: &ExercisesUngrouped,
) -> Result<(), WorkoutError> {
    require_open_workout(workout_ref)?;
    let done = done_set_ids(&workout_ref.completed_sets);
    let mut lifts: Vec<String> = Vec::new();
    let mut groups: Vec<String> = Vec::new();
    for set in workout_ref.proposed_sets.iter() {
        if req.exercises.contains(&set.exercise) && !set.group.is_empty() && !done.contains(&set.id)
        {
            if !lifts.contains(&set.exercise) {
                lifts.push(set.exercise.clone());
            }
            if !groups.contains(&set.group) {
                groups.push(set.group.clone());
            }
        }
    }
    // A lift left alone in its group comes out with them.
    for group in &groups {
        let mut rest: Vec<String> = Vec::new();
        for set in workout_ref.proposed_sets.iter() {
            if set.group == *group
                && !lifts.contains(&set.exercise)
                && !rest.contains(&set.exercise)
            {
                rest.push(set.exercise.clone());
            }
        }
        if rest.len() == 1 {
            lifts.extend(rest);
        }
    }
    if lifts.is_empty() {
        return Ok(());
    }
    for k in 0..workout_ref.proposed_sets.len() {
        let set = &workout_ref.proposed_sets[k];
        if !lifts.contains(&set.exercise) || set.group.is_empty() || done.contains(&set.id) {
            continue;
        }
        let round_end = set.is_working() && ends_round(&workout_ref.proposed_sets, k);
        let own = workout_ref.decision(&set.exercise).map(|d| d.rest_seconds);
        let set = &mut workout_ref.proposed_sets[k];
        set.group.clear();
        if let Some(own) = own.filter(|_| round_end && !set.rest_fixed) {
            set.rest_seconds = own;
        }
    }
    // Back in blocks, in the order the lifts come.
    let mut order: Vec<String> = Vec::new();
    for set in workout_ref.proposed_sets.iter() {
        if lifts.contains(&set.exercise)
            && !done.contains(&set.id)
            && !order.contains(&set.exercise)
        {
            order.push(set.exercise.clone());
        }
    }
    gather(workout_ref, &order, &done);
    workout_ref.renumber_sets();
    Ok(())
}

#[cfg(test)]
mod warmup_tests {
    use super::*;

    fn generate_warmup_defs(working_weight_lb: f32, unit: AppWeightUnit) -> Vec<(f32, i32)> {
        super::generate_warmup_defs(&Program::builtin(), working_weight_lb, unit)
    }

    /// Every 2.5 lb from 5 to 600, plus values off that grid: sub-bar loads,
    /// the 45 lb bar boundary, exact 25/45-plate combinations (45, 95, 135,
    /// 185, 225) and the gaps between them where `simplest_loadable_near`
    /// probes a step either side.
    fn working_weights_sweep() -> Vec<f32> {
        let mut weights: Vec<f32> = Vec::new();
        let mut w = 5.0_f32;
        while w <= 600.0 {
            weights.push(w);
            w += 2.5;
        }
        // Values off the 2.5 grid, which users can reach via manual entry.
        weights.extend_from_slice(&[7.5, 13.0, 33.3, 46.0, 47.5, 101.0, 123.4, 178.9, 249.9]);
        weights.sort_by(|a, b| a.partial_cmp(b).unwrap());
        weights.dedup();
        weights
    }

    /// A light working weight warms up on the empty bar once, not four times.
    #[test]
    fn a_light_working_weight_warms_up_on_the_bar_once() {
        let defs = generate_warmup_defs(60.0, AppWeightUnit::Lb);
        assert_eq!(defs, vec![(45.0, 5)]);
        // A heavy one still gets the full ladder.
        assert_eq!(generate_warmup_defs(225.0, AppWeightUnit::Lb).len(), 4);
    }

    /// Properties the app relies on regardless of the exact numbers — in BOTH units.
    #[test]
    fn warmup_defs_are_non_decreasing_and_below_the_working_weight() {
        for unit in [AppWeightUnit::Lb, AppWeightUnit::Kg] {
            for w in working_weights_sweep() {
                let defs = generate_warmup_defs(w, unit);
                assert!(
                    (1..=4).contains(&defs.len()),
                    "expected 1 to 4 warmups for {w} ({unit:?}), got {}",
                    defs.len()
                );

                let mut prev = 0.0_f32;
                for (weight_lb, reps) in defs {
                    assert!(
                        weight_lb > prev,
                        "warmups must strictly increase at {w} ({unit:?})"
                    );
                    assert!(
                        weight_lb < w + 1e-3,
                        "warmup {weight_lb} must be under {w} ({unit:?})"
                    );
                    assert!(reps > 0, "warmup reps must be positive at {w} ({unit:?})");
                    prev = weight_lb;
                }
            }
        }
    }

    /// The whole point: every warmup is a weight you can actually load in the
    /// caller's unit (no junk decimals after the kg conversion).
    #[test]
    fn warmups_are_exactly_loadable_in_their_unit() {
        use crate::weight_units::plate_count_per_side;
        let program = Program::builtin();
        for unit in [AppWeightUnit::Lb, AppWeightUnit::Kg] {
            let (bar, pl) = (
                program.equipment.plates.bar(unit),
                program.equipment.plates.plates(unit),
            );
            for w in working_weights_sweep() {
                for (weight_lb, _) in generate_warmup_defs(w, unit) {
                    let display = unit.from_lb(weight_lb);
                    // Sub-bar warmups (very light working weights) fall on the
                    // smallest-plate grid rather than a barbell load; skip those.
                    if display < bar {
                        continue;
                    }
                    assert!(
                        plate_count_per_side(display, bar, pl).is_finite(),
                        "warmup {display} ({unit:?}) from working {w} isn't loadable"
                    );
                }
            }
        }
    }
}

#[cfg(test)]
mod plan_op_tests {
    use super::*;
    use crate::pb::Workout;

    const SQUAT: &str = "squat";
    const BENCH: &str = "bench_press";
    const DEADLIFT: &str = "deadlift";

    fn builtin() -> crate::program::ProgramRef {
        Program::builtin()
    }

    fn calibration_set(workout_id: &str, exercise: &str, weight: f32) -> ProposedSet {
        super::calibration_set(&builtin(), workout_id, exercise, weight)
    }

    fn next_calibration_weight(exercise: &str, weight: f32, unit: AppWeightUnit) -> f32 {
        super::next_calibration_weight(&builtin(), exercise, weight, unit)
    }

    fn working_sets_after_calibration(
        workout_id: &str,
        decision: &ExerciseDecision,
        max: f32,
        unit: AppWeightUnit,
    ) -> Vec<ProposedSet> {
        super::working_sets_after_calibration(&builtin(), workout_id, decision, max, unit)
    }

    fn plan(exercise: &str, weight: f32, warmup: bool) -> ExerciseDecision {
        ExerciseDecision {
            exercise: exercise.to_string(),
            weight,
            sets: 3,
            reps: 6,
            rep_low: 5,
            rep_high: 8,
            rest_seconds: 180,
            warmups: warmup,
            ..Default::default()
        }
    }

    fn empty_workout() -> WorkoutRecord {
        WorkoutRecord::new(
            Workout {
                id: "w1".to_string(),
                name: "T".to_string(),
                started_at_ms: 1,
                ..Default::default()
            },
            vec![],
            vec![],
        )
    }

    fn test_ids() -> Ids {
        Ids::new(&uuid::Uuid::new_v4().to_string())
    }

    fn workout_with(plans: &[ExerciseDecision]) -> WorkoutRecord {
        let mut active = empty_workout();
        apply_add_exercises(&mut active, plans, AppWeightUnit::Lb, &mut test_ids()).unwrap();
        active
    }

    fn complete(active: &mut WorkoutRecord, proposed_id: &str) {
        active.completed_sets.push(CompletedSet {
            id: format!("c_{proposed_id}"),
            workout_id: "w1".to_string(),
            proposed_set_id: proposed_id.to_string(),
            actual_reps: 5,
            actual_weight: 0.0,
            ended_at_ms: 200,
            rest_until_ms: 0,
            ..Default::default()
        });
    }

    fn visible(active: &WorkoutRecord) -> Vec<&ProposedSet> {
        active
            .proposed_sets
            .iter()
            .filter(|s| !s.cancelled)
            .collect()
    }

    fn working<'a>(active: &'a WorkoutRecord, exercise: &str) -> Vec<&'a ProposedSet> {
        active
            .proposed_sets
            .iter()
            .filter(|s| s.exercise == exercise && s.is_working() && !s.cancelled)
            .collect()
    }

    fn set_count(active: &mut WorkoutRecord, sets: i32, reps: i32) {
        apply_adjust_exercise_weight(
            active,
            &ExerciseAdjusted {
                workout_id: "w1".to_string(),
                exercise: SQUAT.to_string(),
                working_weight: 200.0,
                target_reps: reps,
                sets,
            },
            AppWeightUnit::Lb,
            &mut test_ids(),
            500,
        )
        .unwrap();
    }

    #[test]
    fn more_sets_are_copies_after_the_last() {
        let mut active = workout_with(&[plan(SQUAT, 200.0, false), plan(BENCH, 135.0, false)]);
        set_count(&mut active, 5, 0);
        let sets = working(&active, SQUAT);
        assert_eq!(sets.len(), 5);
        assert!(sets
            .iter()
            .all(|s| s.target_weight == 200.0 && s.target_reps == 6));
        let ids: std::collections::HashSet<&str> = sets.iter().map(|s| s.id.as_str()).collect();
        assert_eq!(ids.len(), 5, "each new set has its own id");
        // Still one block: the squats come before the bench.
        let order: Vec<&str> = visible(&active)
            .iter()
            .map(|s| s.exercise.as_str())
            .collect();
        assert_eq!(
            order,
            [SQUAT, SQUAT, SQUAT, SQUAT, SQUAT, BENCH, BENCH, BENCH]
        );
        assert!(visible(&active)
            .iter()
            .enumerate()
            .all(|(i, s)| s.workout_order == i as i32));
    }

    #[test]
    fn fewer_sets_cancels_the_last_undone_and_keeps_the_done() {
        let mut active = workout_with(&[plan(SQUAT, 200.0, false)]);
        let first = working(&active, SQUAT)[0].id.clone();
        let second = working(&active, SQUAT)[1].id.clone();
        complete(&mut active, &first);
        complete(&mut active, &second);
        set_count(&mut active, 1, 0);
        let left: Vec<String> = working(&active, SQUAT)
            .iter()
            .map(|s| s.id.clone())
            .collect();
        assert_eq!(
            left,
            [first, second],
            "a set already done is never taken away"
        );

        // Back up again: new sets, at the reps given with it.
        set_count(&mut active, 4, 8);
        let sets = working(&active, SQUAT);
        assert_eq!(sets.len(), 4);
        assert_eq!(sets[3].target_reps, 8);
    }

    #[test]
    fn no_set_count_leaves_the_sets() {
        let mut active = workout_with(&[plan(SQUAT, 200.0, true)]);
        let before: Vec<String> = visible(&active).iter().map(|s| s.id.clone()).collect();
        set_count(&mut active, 0, 0);
        let after: Vec<String> = visible(&active).iter().map(|s| s.id.clone()).collect();
        assert_eq!(before.len(), after.len());
        assert_eq!(working(&active, SQUAT).len(), 3);
    }

    fn pending_warmup_weights(active: &WorkoutRecord, exercise: &str) -> Vec<f32> {
        let done = done_set_ids(&active.completed_sets);
        active
            .proposed_sets
            .iter()
            .filter(|s| s.exercise == exercise && s.warmup && !s.cancelled && !done.contains(&s.id))
            .map(|s| s.target_weight)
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
            &mut test_ids(),
            5_000,
        )
        .unwrap();
    }

    #[test]
    fn adjust_with_reps_sets_the_remaining_working_sets() {
        let mut active = workout_with(&[plan(SQUAT, 200.0, true)]);
        let first_working = visible(&active)
            .iter()
            .find(|s| !s.warmup)
            .unwrap()
            .id
            .clone();
        active.completed_sets.push(CompletedSet {
            id: "c1".to_string(),
            workout_id: "w1".to_string(),
            proposed_set_id: first_working.clone(),
            actual_reps: 6,
            actual_weight: 200.0,
            ended_at_ms: 2_000,
            ..Default::default()
        });
        apply_adjust_exercise_weight(
            &mut active,
            &ExerciseAdjusted {
                workout_id: "w1".to_string(),
                exercise: SQUAT.to_string(),
                working_weight: 210.0,
                target_reps: 4,
                sets: 0,
            },
            AppWeightUnit::Lb,
            &mut test_ids(),
            0,
        )
        .unwrap();
        let sets = visible(&active);
        for s in sets.iter().filter(|s| !s.warmup) {
            if s.id == first_working {
                assert_eq!(s.target_reps, 6, "a done set keeps its reps");
            } else {
                assert_eq!(s.target_reps, 4);
                assert!((s.target_weight - 210.0).abs() < 1e-3);
            }
        }
        assert!(
            sets.iter().filter(|s| s.warmup).all(|s| s.target_reps != 4),
            "warmups keep their ladder reps"
        );
    }

    // ── AddExercises ────────────────────────────────────────────────────────

    #[test]
    fn add_builds_a_block_with_warmups_first() {
        let active = workout_with(&[plan(SQUAT, 200.0, true)]);
        let sets = visible(&active);
        assert_eq!(sets.len(), 7, "4 warmups + 3 working");
        assert!(sets.iter().take(4).all(|s| s.warmup));
        assert!(sets.iter().skip(4).all(|s| !s.warmup));
        assert!(sets
            .iter()
            .filter(|s| !s.warmup)
            .all(|s| { (s.target_weight - 200.0).abs() < 1e-3 && s.target_reps == 6 }));
        // Warmups climb and stay under the working weight.
        let warmups: Vec<f32> = sets
            .iter()
            .filter(|s| s.warmup)
            .map(|s| s.target_weight)
            .collect();
        assert!(warmups.windows(2).all(|w| w[0] <= w[1]));
        assert!(warmups.iter().all(|&w| w < 200.0));
        // The last warmup rolls into the working set: working rest.
        let last_warmup = sets.iter().rfind(|s| s.warmup).unwrap();
        assert_eq!(last_warmup.rest_seconds, 180);
        assert_eq!(sets[0].rest_seconds, builtin().warmups.rest_seconds);
        // Orders are sequential.
        assert!(sets
            .iter()
            .enumerate()
            .all(|(i, s)| s.workout_order == i as i32));
    }

    #[test]
    fn a_calibration_plan_is_one_rung() {
        let mut calibration = plan(SQUAT, 110.0, true);
        calibration.calibration = true;
        let active = workout_with(&[calibration, plan(BENCH, 100.0, false)]);
        let squat: Vec<&ProposedSet> = active
            .proposed_sets
            .iter()
            .filter(|s| s.exercise == SQUAT)
            .collect();
        assert_eq!(
            squat.len(),
            1,
            "no ladder, no working sets: the ramp is the warmup"
        );
        let rung = squat[0];
        assert!(rung.calibration);
        assert!(!rung.warmup);
        assert_eq!(rung.target_reps, builtin().calibration.reps);
        assert_eq!(rung.target_weight, 110.0);
        assert_eq!(rung.rest_seconds, builtin().calibration.rest_seconds);
        assert_eq!(
            active.proposed_sets.len(),
            4,
            "the bench block is untouched"
        );
    }

    #[test]
    fn the_next_rung_is_a_step_or_ten_percent_whichever_is_more() {
        let unit = AppWeightUnit::Lb;
        assert_eq!(
            next_calibration_weight(SQUAT, 45.0, unit),
            50.0,
            "a bar step"
        );
        assert_eq!(next_calibration_weight(SQUAT, 200.0, unit), 220.0, "10%");
        let raise = "lateral_raise";
        assert_eq!(
            next_calibration_weight(raise, 10.0, unit),
            12.5,
            "a dumbbell step"
        );
    }

    #[test]
    fn working_sets_after_calibration_follow_the_decision_and_the_max() {
        let decision = plan(SQUAT, 45.0, true);
        let max = builtin().estimate.max_needed(95.0, 5, 3, false);
        let sets = working_sets_after_calibration("w1", &decision, max, AppWeightUnit::Lb);
        assert_eq!(sets.len(), 3, "the decision's sets");
        for set in &sets {
            assert_eq!((set.target_weight, set.target_reps), (95.0, 5));
            assert_eq!(set.rest_seconds, 180);
            assert!(set.is_working());
        }
    }

    /// Every block starts its lift's weight log with the decision.
    #[test]
    fn add_logs_each_decision() {
        let active = workout_with(&[plan(SQUAT, 200.0, true), plan(BENCH, 100.0, false)]);
        assert_eq!(active.exercise_logs.len(), 2);
        assert_eq!(active.decision(BENCH).unwrap().weight, 100.0);
        assert_eq!(active.planned_weight(SQUAT), 200.0);
    }

    #[test]
    fn insert_sets_after_splices_ahead_of_the_following_block() {
        let mut active = workout_with(&[plan(SQUAT, 200.0, false), plan(BENCH, 100.0, false)]);
        let anchor = active.proposed_sets[0].id.clone();
        insert_sets_after(
            &mut active,
            &anchor,
            vec![calibration_set("w1", SQUAT, 50.0)],
        );
        assert_eq!(active.proposed_sets.len(), 7);
        assert!(active.proposed_sets[1].calibration);
        assert_eq!(active.proposed_sets[1].workout_order, 1);
        assert!(active.proposed_sets[4..]
            .iter()
            .all(|s| s.exercise == BENCH));
        assert!(active
            .proposed_sets
            .iter()
            .enumerate()
            .all(|(i, s)| s.workout_order == i as i32));

        // A missing anchor appends at the end rather than losing the sets.
        insert_sets_after(
            &mut active,
            "missing",
            vec![calibration_set("w1", SQUAT, 55.0)],
        );
        assert_eq!(active.proposed_sets.len(), 8);
        assert_eq!(active.proposed_sets[7].target_weight, 55.0);
    }

    #[test]
    fn add_without_warmups_gets_none() {
        let active = workout_with(&[plan(SQUAT, 200.0, false)]);
        assert!(active.proposed_sets.iter().all(|s| !s.warmup));
        assert_eq!(active.proposed_sets.len(), 3);
    }

    #[test]
    fn add_appends_after_the_existing_plan() {
        let mut active = workout_with(&[plan(SQUAT, 200.0, false)]);
        apply_add_exercises(
            &mut active,
            &[plan(BENCH, 135.0, false)],
            AppWeightUnit::Lb,
            &mut test_ids(),
        )
        .unwrap();
        let exercises: Vec<&str> = active
            .proposed_sets
            .iter()
            .map(|s| s.exercise.as_str())
            .collect();
        assert_eq!(exercises, vec![SQUAT, SQUAT, SQUAT, BENCH, BENCH, BENCH]);
    }

    #[test]
    fn every_op_rejects_a_finished_workout() {
        let mut active = workout_with(&[plan(SQUAT, 200.0, true)]);
        active.workout.ended_at_ms = 9_999;
        assert!(apply_add_exercises(
            &mut active,
            &[plan(BENCH, 135.0, false)],
            AppWeightUnit::Lb,
            &mut test_ids(),
        )
        .is_err());
        assert!(apply_adjust_exercise_weight(
            &mut active,
            &ExerciseAdjusted {
                workout_id: "w1".to_string(),
                exercise: SQUAT.to_string(),
                working_weight: 100.0,
                target_reps: 0,
                sets: 0,
            },
            AppWeightUnit::Lb,
            &mut test_ids(),
            0,
        )
        .is_err());
        assert!(apply_remove_exercise(
            &mut active,
            &ExerciseRemoved {
                workout_id: "w1".to_string(),
                exercise: SQUAT.to_string(),
            },
        )
        .is_err());
        assert!(apply_reorder_exercises(
            &mut active,
            &ExercisesReordered {
                workout_id: "w1".to_string(),
                exercises: vec![SQUAT.to_string()],
            },
        )
        .is_err());
    }

    // ── AdjustExerciseWeight ────────────────────────────────────────────────

    #[test]
    fn adjust_moves_pending_working_sets_and_recalculates_warmups() {
        let mut active = workout_with(&[plan(SQUAT, 200.0, true)]);
        let before = pending_warmup_weights(&active, SQUAT);
        adjust(&mut active, SQUAT, 300.0);

        assert!(active
            .proposed_sets
            .iter()
            .filter(|s| !s.warmup)
            .all(|s| (s.target_weight - 300.0).abs() < 1e-3));
        let warmups = pending_warmup_weights(&active, SQUAT);
        assert_eq!(warmups.len(), 4, "a fresh ladder is 4 warmups");
        assert_ne!(warmups, before, "warmups follow the new weight");
        assert!(warmups.iter().all(|&w| w < 300.0));
        // Warmups still precede working sets, orders sequential.
        let sets = visible(&active);
        assert!(sets.iter().take(4).all(|s| s.warmup));
        assert!(sets
            .iter()
            .enumerate()
            .all(|(i, s)| s.workout_order == i as i32));
    }

    #[test]
    fn adjust_keeps_completed_sets_and_recalculates_the_remaining_warmups() {
        let mut active = workout_with(&[plan(SQUAT, 200.0, true)]);
        let (wu1, wu2) = {
            let warmups: Vec<&ProposedSet> =
                active.proposed_sets.iter().filter(|s| s.warmup).collect();
            (warmups[0].id.clone(), warmups[1].id.clone())
        };
        complete(&mut active, &wu1);
        complete(&mut active, &wu2);
        adjust(&mut active, SQUAT, 300.0);

        // 2 done + 2 recalculated = 4, never doubled.
        let all_warmups: Vec<&ProposedSet> = active
            .proposed_sets
            .iter()
            .filter(|s| s.warmup && !s.cancelled)
            .collect();
        assert_eq!(all_warmups.len(), 4);
        let pending = pending_warmup_weights(&active, SQUAT);
        assert_eq!(pending.len(), 2, "the top two rungs were recalculated");
        assert!(pending.iter().all(|&w| w < 300.0));
        // The done rows are untouched.
        assert!(all_warmups.iter().any(|s| s.id == wu1));
        assert!(all_warmups.iter().any(|s| s.id == wu2));
    }

    #[test]
    fn a_large_downward_adjust_drops_warmups_youve_passed() {
        let mut active = workout_with(&[plan(SQUAT, 200.0, true)]);
        let done_ids: Vec<String> = active
            .proposed_sets
            .iter()
            .filter(|s| s.warmup)
            .take(3)
            .map(|s| s.id.clone())
            .collect();
        let heaviest_done = active
            .proposed_sets
            .iter()
            .filter(|s| s.warmup)
            .take(3)
            .map(|s| s.target_weight)
            .fold(f32::MIN, f32::max);
        for id in &done_ids {
            complete(&mut active, id);
        }
        adjust(&mut active, SQUAT, 100.0);

        let pending = pending_warmup_weights(&active, SQUAT);
        assert!(
            pending.iter().all(|&w| w > heaviest_done),
            "no recalculated rung at/below one already done: {pending:?}"
        );
    }

    /// Complete a whole ladder, remove the exercise, add it again, then
    /// adjust the weight. The earlier block's completed warmups must not
    /// consume the fresh block's rungs — that would delete the new ladder
    /// outright (the skip is derived from the pending count, not the
    /// completed count).
    #[test]
    fn adjust_after_remove_and_re_add_keeps_the_fresh_ladder() {
        let mut active = workout_with(&[plan(SQUAT, 200.0, true)]);
        let (first_warmups, max_done): (Vec<String>, f32) = {
            let warmups: Vec<&ProposedSet> =
                active.proposed_sets.iter().filter(|s| s.warmup).collect();
            (
                warmups.iter().map(|s| s.id.clone()).collect(),
                warmups
                    .iter()
                    .map(|s| s.target_weight)
                    .fold(f32::MIN, f32::max),
            )
        };
        for id in &first_warmups {
            complete(&mut active, id);
        }
        apply_remove_exercise(
            &mut active,
            &ExerciseRemoved {
                workout_id: "w1".to_string(),
                exercise: SQUAT.to_string(),
            },
        )
        .unwrap();
        apply_add_exercises(
            &mut active,
            &[plan(SQUAT, 200.0, true)],
            AppWeightUnit::Lb,
            &mut test_ids(),
        )
        .unwrap();
        adjust(&mut active, SQUAT, 400.0);

        let pending = pending_warmup_weights(&active, SQUAT);
        assert!(
            !pending.is_empty(),
            "the re-added block keeps a recalculated ladder"
        );
        assert!(
            pending.iter().all(|&w| w > max_done),
            "the surpassed-weight guard still applies: {pending:?}"
        );
    }

    #[test]
    fn adjust_past_the_warmups_leaves_them_alone() {
        let mut active = workout_with(&[plan(SQUAT, 200.0, true)]);
        let warmup_ids: Vec<String> = active
            .proposed_sets
            .iter()
            .filter(|s| s.warmup)
            .map(|s| s.id.clone())
            .collect();
        for id in &warmup_ids {
            complete(&mut active, id);
        }
        let count_before = active.proposed_sets.len();
        adjust(&mut active, SQUAT, 250.0);

        assert_eq!(
            active.proposed_sets.len(),
            count_before,
            "no new rungs mid-lift"
        );
        assert!(active
            .proposed_sets
            .iter()
            .filter(|s| !s.warmup)
            .all(|s| (s.target_weight - 250.0).abs() < 1e-3));
    }

    #[test]
    fn adjust_leaves_completed_working_sets_at_their_lifted_weight() {
        let mut active = workout_with(&[plan(SQUAT, 200.0, false)]);
        let first_working = active.proposed_sets[0].id.clone();
        complete(&mut active, &first_working);
        adjust(&mut active, SQUAT, 250.0);

        let done_set = active
            .proposed_sets
            .iter()
            .find(|s| s.id == first_working)
            .unwrap();
        assert!(
            (done_set.target_weight - 200.0).abs() < 1e-3,
            "history is history"
        );
        assert!(active
            .proposed_sets
            .iter()
            .filter(|s| s.id != first_working)
            .all(|s| (s.target_weight - 250.0).abs() < 1e-3));
    }

    #[test]
    fn adjust_only_touches_its_own_exercise() {
        let mut active = workout_with(&[plan(SQUAT, 200.0, false), plan(BENCH, 135.0, false)]);
        adjust(&mut active, SQUAT, 250.0);
        assert!(active
            .proposed_sets
            .iter()
            .filter(|s| s.exercise == BENCH)
            .all(|s| (s.target_weight - 135.0).abs() < 1e-3));
    }

    // ── RemoveExercise ──────────────────────────────────────────────────────

    #[test]
    fn remove_cancels_pending_sets_and_keeps_completed_ones() {
        let mut active = workout_with(&[plan(SQUAT, 200.0, false), plan(BENCH, 135.0, false)]);
        let first_squat = active.proposed_sets[0].id.clone();
        complete(&mut active, &first_squat);
        apply_remove_exercise(
            &mut active,
            &ExerciseRemoved {
                workout_id: "w1".to_string(),
                exercise: SQUAT.to_string(),
            },
        )
        .unwrap();

        let squat_sets: Vec<&ProposedSet> = active
            .proposed_sets
            .iter()
            .filter(|s| s.exercise == SQUAT)
            .collect();
        assert!(squat_sets
            .iter()
            .filter(|s| s.id != first_squat)
            .all(|s| s.cancelled));
        assert!(
            !squat_sets
                .iter()
                .find(|s| s.id == first_squat)
                .unwrap()
                .cancelled
        );
        assert!(active
            .proposed_sets
            .iter()
            .filter(|s| s.exercise == BENCH)
            .all(|s| !s.cancelled));
    }

    // ── ReorderExercises ────────────────────────────────────────────────────

    #[test]
    fn reorder_moves_whole_blocks_and_renumbers() {
        let mut active = workout_with(&[plan(SQUAT, 200.0, false), plan(BENCH, 135.0, false)]);
        apply_reorder_exercises(
            &mut active,
            &ExercisesReordered {
                workout_id: "w1".to_string(),
                exercises: vec![BENCH.to_string(), SQUAT.to_string()],
            },
        )
        .unwrap();
        let exercises: Vec<&str> = active
            .proposed_sets
            .iter()
            .map(|s| s.exercise.as_str())
            .collect();
        assert_eq!(exercises, vec![BENCH, BENCH, BENCH, SQUAT, SQUAT, SQUAT]);
        assert!(active
            .proposed_sets
            .iter()
            .enumerate()
            .all(|(i, s)| s.workout_order == i as i32));
    }

    #[test]
    fn reorder_leaves_unlisted_exercises_after_the_listed_ones() {
        let mut active = workout_with(&[
            plan(SQUAT, 200.0, false),
            plan(BENCH, 135.0, false),
            plan(DEADLIFT, 100.0, false),
        ]);
        apply_reorder_exercises(
            &mut active,
            &ExercisesReordered {
                workout_id: "w1".to_string(),
                exercises: vec![DEADLIFT.to_string()],
            },
        )
        .unwrap();
        let exercises: Vec<&str> = active
            .proposed_sets
            .iter()
            .map(|s| s.exercise.as_str())
            .collect();
        assert_eq!(
            exercises,
            vec![DEADLIFT, DEADLIFT, DEADLIFT, SQUAT, SQUAT, SQUAT, BENCH, BENCH, BENCH]
        );
    }
}
