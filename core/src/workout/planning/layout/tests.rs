//! The warmup ladder over every working weight.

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
