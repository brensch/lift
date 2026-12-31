//! Laying out one lift's block from its decision: the warmup ladder, then
//! the working sets its scheme says, or the opening rung of a ramp.

use super::*;
use crate::weight_units::simplest_loadable_near;

#[cfg(test)]
mod tests;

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
    if set.is_main() && !set.calibration {
        set.rep_ms = decision.rep_ms;
    }
    set.group = decision.group.clone();
    set
}

/// The warmup ladder up to `working_weight`. The last warmup rolls
/// straight into the first working set, so it rests `rest` like one
/// rather than the short between-warmups rest. A barbell under the empty
/// bar, on a fixed barbell, has none: it is already lighter than the bar.
/// At the bar the ladder is as it always was: a stored workout's sets are
/// laid out again when it folds, and its done sets name them in order.
pub(super) fn warmup_sets(
    program: &Program,
    workout_id: &str,
    exercise: &str,
    working_weight: f32,
    rest: i32,
    unit: AppWeightUnit,
) -> Vec<ProposedSet> {
    if program.on_fixed_bar(exercise, working_weight, unit) {
        return Vec::new();
    }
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

/// [`calibration_set`] as `decision` does the lift: a carry's or a hold's rung is the
/// distance or time it starts at, since five metres say nothing of twenty.
pub fn rung(
    program: &Program,
    workout_id: &str,
    decision: &ExerciseDecision,
    weight: f32,
) -> ProposedSet {
    let mut set = calibration_set(program, workout_id, &decision.exercise, weight);
    if program.goes_further(&decision.exercise, &decision.progression_kind) {
        set.target_reps = decision.rep_low;
    }
    dress(set, decision)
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
    let (weight, reps) = program.start_from(decision, max, unit);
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
                if planned.weight > 0.0 {
                    planned.weight
                } else {
                    scaled(program, &decision.exercise, weight, fraction, unit)
                },
                false,
                planned.rest_seconds,
            );
            set.role = planned.role;
            set.every_seconds = planned.every_seconds;
            set.fraction = fraction;
            let of_lift = scaled(program, &decision.exercise, weight, fraction, unit);
            set.own_weight = (set.target_weight - of_lift).abs() > 0.05;
            set.on_miss = planned.on_miss;
            let mut set = dress(set, decision);
            set.style = planned.style;
            if let Some(measure) = planned.measure {
                set.measure = measure;
            }
            if let Some(rep_ms) = planned.rep_ms {
                set.rep_ms = rep_ms;
            }
            if set.measure() != Measure::Unspecified {
                set.rep_ms = 0;
            }
            set.mark_off_measure(decision.measure);
            set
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

/// One lift's block, laid out from its decision: the warmup ladder (where
/// it has one) then the working sets — or, on a calibration session, the
/// single opening rung. Orders are assigned by the caller's renumbering.
pub(super) fn block_sets(
    program: &Program,
    workout_id: &str,
    decision: &ExerciseDecision,
    unit: AppWeightUnit,
    ids: &mut Ids,
) -> Vec<ProposedSet> {
    let mut sets = if decision.calibration {
        vec![rung(program, workout_id, decision, decision.weight)]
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
