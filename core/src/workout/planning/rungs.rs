//! The weight of the calibration ramp's next rung: up, down after one too
//! heavy, by an answer, or by a jump asked for.

use super::*;
use crate::program::EquipmentStyle;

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
/// the rung. Never under the lightest load (a barbell's empty bar, or one
/// step),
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
    // A barbell's ramp never tries under the bar: it opens there, and a
    // stored ramp folds as it always has. Its working sets may still land
    // on a fixed barbell.
    if program.equipment_of(exercise) == EquipmentStyle::Barbell {
        down = down.max(program.opener_lb(exercise, unit));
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
