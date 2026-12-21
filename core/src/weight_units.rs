const LB_TO_KG: f32 = 0.453_592_37;

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum AppWeightUnit {
    #[default]
    Lb,
    Kg,
}

impl AppWeightUnit {
    /// As `crate::pb::WeightUnit`.
    pub fn to_proto(self) -> i32 {
        match self {
            Self::Lb => crate::pb::WeightUnit::Lb as i32,
            Self::Kg => crate::pb::WeightUnit::Kg as i32,
        }
    }

    /// A stored pound weight in this unit.
    pub fn from_lb(self, weight_lb: f32) -> f32 {
        match self {
            Self::Lb => weight_lb,
            Self::Kg => pounds_to_kg(weight_lb),
        }
    }

    /// A weight in this unit, in pounds (storage).
    pub fn to_lb(self, weight: f32) -> f32 {
        match self {
            Self::Lb => weight,
            Self::Kg => kg_to_pounds(weight),
        }
    }

    /// The step fixed barbells come in, in this unit: 5 lb, 2.5 kg.
    pub fn fixed_bar_step(self) -> f32 {
        match self {
            Self::Lb => 5.0,
            Self::Kg => 2.5,
        }
    }

    /// The lightest fixed barbell, in this unit: 10 lb, 5 kg.
    pub fn lightest_fixed_bar(self) -> f32 {
        self.fixed_bar_step() * 2.0
    }
}

/// The unit the user chose in settings (`WeightUnitConfig`). Unset or
/// unknown means pounds.
pub fn unit_from_proto(unit: i32) -> AppWeightUnit {
    match crate::pb::WeightUnit::try_from(unit) {
        Ok(crate::pb::WeightUnit::Kg) => AppWeightUnit::Kg,
        _ => AppWeightUnit::Lb,
    }
}

/// The proto's name for `unit`.
pub fn unit_to_proto(unit: AppWeightUnit) -> crate::pb::WeightUnit {
    match unit {
        AppWeightUnit::Lb => crate::pb::WeightUnit::Lb,
        AppWeightUnit::Kg => crate::pb::WeightUnit::Kg,
    }
}

pub fn pounds_to_kg(lb: f32) -> f32 {
    lb * LB_TO_KG
}

pub fn kg_to_pounds(kg: f32) -> f32 {
    kg / LB_TO_KG
}

/// `weight_lb` rounded to the nearest multiple of `step` in `unit`'s own
/// scale, in pounds.
pub fn round_to_unit_increment(weight_lb: f32, unit: AppWeightUnit, step: f32) -> f32 {
    unit.to_lb((unit.from_lb(weight_lb) / step).round() * step)
}

// ─────────────────────────────────────────────────────────────────────────────
// Generic plate math.
//
// Everything below is generic over a bar + plate *profile* expressed in a unit's
// own scale: the program's (`program.equipment.plates`). Weights are stored
// canonically in pounds; callers convert to the display unit
// (`AppWeightUnit::from_lb`) before snapping so the result is a weight you can
// actually load in that unit, then convert back.
// ─────────────────────────────────────────────────────────────────────────────

/// The finest total weight you can add to the bar: two of the smallest plate
/// (one per side). Loadable weights are exactly `bar + step * n`.
pub fn loadable_step(plates: &[f32]) -> f32 {
    plates.last().copied().unwrap_or(2.5) * 2.0
}

/// The plates for one side to reach `weight` on `bar`, heaviest first, each
/// handed to `plate`, and what is left that can't be plated. `weight`, `bar`
/// and `plates` share a unit. Mirrors `calcPlatesPerSide` in Dart. A load so
/// heavy that taking a plate off leaves it unchanged
/// (past about 2^30 in f32, or infinite) is never plated: it is all
/// remainder, so it is not loadable, where the loop would never end.
fn load_side(weight: f32, bar: f32, plates: &[f32], mut plate: impl FnMut(f32)) -> f32 {
    if weight <= bar {
        return 0.0;
    }
    let mut remaining = (weight - bar) / 2.0;
    for &p in plates {
        if remaining - p == remaining {
            return remaining;
        }
        while remaining + 1e-4 >= p {
            plate(p);
            remaining -= p;
        }
    }
    remaining.max(0.0)
}

/// "Simplicity" score for a load: plates per side (fewer = bigger plates = the
/// step-up the user asked for). A weight that can't be loaded exactly scores
/// `INFINITY`, so it's never chosen as simplest.
pub fn plate_count_per_side(weight: f32, bar: f32, plates: &[f32]) -> f32 {
    let mut used = 0_u64;
    let remainder = load_side(weight, bar, plates, |_| used += 1);
    if remainder > 1e-3 {
        f32::INFINITY
    } else {
        used as f32
    }
}

/// Nearest weight to `target` that is exactly loadable on `bar` from `plates`.
/// Loadable weights are `bar + step * n`; below the bar we fall back to the
/// smallest-plate grid so very light warmups still land on real values.
pub fn snap_loadable(target: f32, bar: f32, plates: &[f32]) -> f32 {
    let step = loadable_step(plates);
    if target < bar {
        let grid = plates.last().copied().unwrap_or(2.5);
        return ((target / grid).round() * grid).max(0.0);
    }
    bar + ((target - bar) / step).round() * step
}

/// Nearest barbell weight to `target`, in `unit`: at or over the bar, the
/// bar and plates (`snap_loadable`); under it, a fixed barbell, one every
/// `fixed_bar_step` from the lightest (10, 15 … 40 lb; 5, 7.5 … 17.5 kg).
pub fn snap_barbell(target: f32, bar: f32, plates: &[f32], unit: AppWeightUnit) -> f32 {
    if target >= bar {
        return snap_loadable(target, bar, plates);
    }
    let step = unit.fixed_bar_step();
    let fixed = ((target / step).round() * step).max(unit.lightest_fixed_bar());
    // Rounded up to the bar or past it: the bar is the nearest.
    if fixed >= bar - 1e-4 {
        bar
    } else {
        fixed
    }
}

/// Lexicographic "is a strictly better warmup candidate": fewer plates, then
/// closer to the ideal target, then lighter. Kept explicit because f32 isn't
/// `Ord`.
fn candidate_is_better(a: (f32, f32, f32), b: (f32, f32, f32)) -> bool {
    if a.0 != b.0 {
        return a.0 < b.0;
    }
    if (a.1 - b.1).abs() > 1e-6 {
        return a.1 < b.1;
    }
    a.2 < b.2
}

/// A loadable weight near `target` (within one loadable step) that uses the
/// fewest plates per side — i.e. opts for one big plate over several small ones.
/// Clamped to `[min, max]`. This is the generic "simplest step up in plates".
pub fn simplest_loadable_near(target: f32, bar: f32, plates: &[f32], min: f32, max: f32) -> f32 {
    let step = loadable_step(plates);
    let base = snap_loadable(target, bar, plates).clamp(min, max);
    let mut best = base;
    let mut best_key = (
        plate_count_per_side(base, bar, plates),
        (base - target).abs(),
        base,
    );
    for delta in [-step, step] {
        let cand = base + delta;
        if cand < min - 1e-4 || cand > max + 1e-4 {
            continue;
        }
        let cand = cand.clamp(min, max);
        let key = (
            plate_count_per_side(cand, bar, plates),
            (cand - target).abs(),
            cand,
        );
        if candidate_is_better(key, best_key) {
            best = cand;
            best_key = key;
        }
    }
    best
}

#[cfg(test)]
mod plate_math_tests {
    use super::*;
    use crate::program::Program;

    fn bar_weight(unit: AppWeightUnit) -> f32 {
        Program::builtin().equipment.plates.bar(unit)
    }

    fn plates(unit: AppWeightUnit) -> Vec<f32> {
        Program::builtin().equipment.plates.plates(unit).to_vec()
    }

    fn snap_loadable_lb(weight_lb: f32, unit: AppWeightUnit) -> f32 {
        Program::builtin().snap_on_bar_lb(weight_lb, unit)
    }

    const UNITS: [AppWeightUnit; 2] = [AppWeightUnit::Lb, AppWeightUnit::Kg];

    /// Display-unit sweep from the bar up to a heavy load, on the loadable grid.
    fn loadable_sweep(unit: AppWeightUnit) -> Vec<f32> {
        let bar = bar_weight(unit);
        let step = loadable_step(&plates(unit));
        let mut out = Vec::new();
        let mut w = bar;
        while w <= bar + 300.0 {
            out.push(w);
            w += step;
        }
        out
    }

    #[test]
    fn loadable_step_is_two_smallest_plates() {
        assert_eq!(loadable_step(&plates(AppWeightUnit::Lb)), 5.0);
        assert_eq!(loadable_step(&plates(AppWeightUnit::Kg)), 2.5);
    }

    #[test]
    fn snap_lands_on_exactly_loadable_weights_in_both_units() {
        for unit in UNITS {
            let (bar, pl) = (bar_weight(unit), &plates(unit)[..]);
            let step = loadable_step(pl);
            // Sweep off-grid targets; every snap must be exactly loadable.
            let mut t = bar;
            while t <= bar + 250.0 {
                for off in [0.0, step * 0.1, step * 0.49, step * 0.5, step * 0.9] {
                    let snapped = snap_loadable(t + off, bar, pl);
                    assert!(
                        plate_count_per_side(snapped, bar, pl).is_finite(),
                        "unit={unit:?} target={} snapped={snapped} is not loadable",
                        t + off
                    );
                }
                t += step;
            }
        }
    }

    #[test]
    fn plates_reconstruct_the_weight_minus_remainder() {
        for unit in UNITS {
            let (bar, pl) = (bar_weight(unit), &plates(unit)[..]);
            for &w in &loadable_sweep(unit) {
                let mut side = 0.0;
                let rem = load_side(w, bar, pl, |p| side += p);
                let loaded = bar + side * 2.0;
                assert!(
                    (loaded + rem * 2.0 - w).abs() < 1e-3,
                    "unit={unit:?} w={w} loaded={loaded} rem={rem}"
                );
                assert!(
                    rem < 1e-3,
                    "loadable weight {w} left a remainder ({unit:?})"
                );
            }
        }
    }

    #[test]
    fn snap_loadable_lb_round_trips_and_is_idempotent() {
        for unit in UNITS {
            for &lb in &[37.0, 100.0, 133.0, 183.5, 218.0, 271.0, 315.0] {
                let once = snap_loadable_lb(lb, unit);
                // Displaying the snapped pound value gives a clean loadable number.
                let display = unit.from_lb(once);
                assert!(
                    plate_count_per_side(display, bar_weight(unit), &plates(unit)).is_finite(),
                    "unit={unit:?} lb={lb} -> {once} lb displays as un-loadable {display}"
                );
                // Idempotent: snapping an already-snapped value is a no-op.
                let twice = snap_loadable_lb(once, unit);
                assert!(
                    (twice - once).abs() < 1e-2,
                    "unit={unit:?} not idempotent: {once} -> {twice}"
                );
            }
        }
    }

    #[test]
    fn simplest_prefers_fewer_plates_and_stays_near_target() {
        for unit in UNITS {
            let (bar, pl) = (bar_weight(unit), &plates(unit)[..]);
            let step = loadable_step(pl);
            let min = pl.last().copied().unwrap();
            let max = bar + 400.0;
            let mut target = bar;
            while target <= bar + 250.0 {
                let naive = snap_loadable(target, bar, pl).clamp(min, max);
                let simple = simplest_loadable_near(target, bar, pl, min, max);
                // Never more plates than the naive snap.
                assert!(
                    plate_count_per_side(simple, bar, pl)
                        <= plate_count_per_side(naive, bar, pl),
                    "unit={unit:?} target={target}: simple {simple} uses more plates than naive {naive}"
                );
                // Stays within one loadable step of the naive snap (doesn't wander).
                assert!(
                    (simple - naive).abs() <= step + 1e-4,
                    "unit={unit:?} target={target}: simple {simple} too far from {naive}"
                );
                // Always exactly loadable.
                assert!(plate_count_per_side(simple, bar, pl).is_finite());
                target += step;
            }
        }
    }

    /// Under the bar a barbell is a fixed barbell: 10 to 40 lb in fives,
    /// 5 to 17.5 kg in 2.5s; at the bar and over, plates as ever.
    #[test]
    fn under_the_bar_a_barbell_snaps_to_fixed_bars() {
        let lb = |t| {
            let unit = AppWeightUnit::Lb;
            snap_barbell(t, bar_weight(unit), &plates(unit), unit)
        };
        assert_eq!(lb(1.0), 10.0);
        assert_eq!(lb(12.0), 10.0);
        assert_eq!(lb(13.0), 15.0);
        assert_eq!(lb(38.0), 40.0);
        assert_eq!(lb(42.0), 40.0);
        assert_eq!(lb(43.0), 45.0);
        assert_eq!(lb(45.0), 45.0);
        assert_eq!(lb(47.0), 45.0);
        assert_eq!(lb(48.0), 50.0);
        assert_eq!(lb(137.0), 135.0);
        let kg = |t| {
            let unit = AppWeightUnit::Kg;
            snap_barbell(t, bar_weight(unit), &plates(unit), unit)
        };
        assert_eq!(kg(1.0), 5.0);
        assert_eq!(kg(6.5), 7.5);
        assert_eq!(kg(17.0), 17.5);
        assert_eq!(kg(19.0), 20.0);
        assert_eq!(kg(21.0), 20.0);
        assert_eq!(kg(22.0), 22.5);
        // A bar off the fixed-bar step: nothing past it is a fixed bar.
        let unit = AppWeightUnit::Lb;
        assert_eq!(snap_barbell(32.9, 33.0, &plates(unit), unit), 33.0);
        assert_eq!(snap_barbell(31.0, 33.0, &plates(unit), unit), 30.0);
    }

    #[test]
    fn simplest_opts_for_one_big_plate_over_many_small() {
        // lb: 135 = bar + one 45/side (1 plate). A target of 137.5 (would snap to
        // 137.5 = 45+25+... no: 137.5-45=92.5/2=46.25 not loadable) — use a case
        // where the ±step neighbour is a single big plate.
        let (bar, pl) = (
            bar_weight(AppWeightUnit::Lb),
            &plates(AppWeightUnit::Lb)[..],
        );
        // 130 -> 45/side is 135 (one plate) vs 130 = 42.5/side (25+10+5+2.5 = 4).
        let simple = simplest_loadable_near(133.0, bar, pl, 5.0, 500.0);
        assert_eq!(simple, 135.0, "should prefer the single-45 load");
        assert_eq!(plate_count_per_side(135.0, bar, pl), 1.0);

        // kg: 22.5 -> one 1.25? no. 25 kg = bar+2.5/side (one 2.5) vs 22.5 = 1.25/side.
        let (kbar, kpl) = (
            bar_weight(AppWeightUnit::Kg),
            &plates(AppWeightUnit::Kg)[..],
        );
        let ks = simplest_loadable_near(24.0, kbar, kpl, 1.25, 300.0);
        assert_eq!(ks, 25.0);
        assert_eq!(plate_count_per_side(25.0, kbar, kpl), 1.0);
    }
}
