//! The estimate: a max read from sets, the weight a max calls for, what time off
//! takes from it, and the sets and reps it plans.

use super::*;

impl Estimate {
    /// What one set shows (see `crate::plan`'s docs): an estimated max, or for a
    /// bodyweight lift a rep max.
    pub fn shown_max(
        &self,
        weight: f32,
        reps: i32,
        reserve: f32,
        set_number: usize,
        bodyweight: bool,
    ) -> f32 {
        let reps =
            reps as f32 + reserve + self.fatigue_per_set * set_number.saturating_sub(1) as f32;
        if bodyweight {
            reps
        } else {
            weight * (1.0 + reps / self.divisor)
        }
    }

    /// The max that `sets` × `reps` @ `weight` takes: the last set's, with
    /// the reserve a hit counts.
    pub fn max_needed(&self, weight: f32, reps: i32, sets: i32, bodyweight: bool) -> f32 {
        self.shown_max(
            weight,
            reps,
            self.reserve_when_hit,
            sets.max(1) as usize,
            bodyweight,
        )
    }

    /// The reps in reserve the last of `sets` sets keeps.
    pub fn reserve(&self, sets: i32) -> f32 {
        self.reserve_when_hit + self.fatigue_per_set * (sets.max(1) - 1) as f32
    }

    /// The weight `max` takes for `sets` × `reps`: the inverse of
    /// [Estimate::max_needed].
    pub fn weight_for(&self, max: f32, reps: i32, sets: i32) -> f32 {
        max / (1.0 + (reps as f32 + self.reserve(sets)) / self.divisor)
    }

    /// The most reps the max covers at `weight` across `sets` (may be below
    /// zero when it covers none).
    pub fn reps_covered(&self, max: f32, weight: f32, sets: i32, bodyweight: bool) -> i32 {
        let reserve = self.reserve(sets);
        let reps = if bodyweight || weight <= 0.0 {
            max - reserve
        } else {
            (max / weight - 1.0) * self.divisor - reserve
        };
        (reps + 1e-3).floor() as i32
    }
}

/// The metres or seconds found by a ramp are rounded down to.
const ROUND_TO: i32 = 5;

impl Calibration {
    /// Whether a rung of `target` stopped at `reps` was too heavy to say
    /// anything: under `too_heavy_reps`, or that share of a longer rung (the
    /// metres of a carry, the seconds of a hold).
    pub fn too_heavy(&self, reps: i32, target: i32, longer: bool) -> bool {
        if longer {
            reps.saturating_mul(self.reps.max(1)) < target.saturating_mul(self.too_heavy_reps)
        } else {
            reps < self.too_heavy_reps
        }
    }

    /// The reps in reserve a ramp rung's answer to "how many more could you
    /// have done?" counts (`RepsLeft`). None when unanswered, answered
    /// with a specific jump, or just right: a set then counts the usual
    /// reserve.
    pub fn answered_reserve(&self, reps_left: i32) -> Option<f32> {
        match RepsLeft::try_from(reps_left).ok()? {
            RepsLeft::ZeroToOne => Some(self.reserve_zero_to_one),
            RepsLeft::TwoToFour => Some(self.reserve_two_to_four),
            RepsLeft::FivePlus => Some(self.reserve_five_plus),
            RepsLeft::JustRight | RepsLeft::Unspecified => None,
        }
    }
}

impl Program {
    /// The max cut for `days` away: the factor of the longest `time_off`
    /// entry reached, or none.
    pub fn time_off_factor(&self, days: i64) -> f32 {
        self.time_off
            .iter()
            .filter(|t| days >= t.days)
            .max_by_key(|t| t.days)
            .map_or(1.0, |t| t.factor)
    }

    /// The weight and reps a ramp's `max` starts `d` at: [`Program::choose`]
    /// with no last weight, a carry's distance or a hold's time rounded down
    /// to one a person
    /// would measure.
    pub fn start_from(&self, d: &ExerciseDecision, max: f32, unit: AppWeightUnit) -> (f32, i32) {
        let (weight, reps) = self.choose(&d.exercise, max, None, Shape::of(d), unit);
        if !self.goes_further(&d.exercise, &d.progression_kind) {
            return (weight, reps);
        }
        let round = reps / ROUND_TO * ROUND_TO;
        (weight, round.max(d.rep_low))
    }

    /// The weight and reps a max gives, in order:
    ///
    /// 1. the last weight, for as many reps as the max covers there;
    /// 2. past the top of the range: one step up, for as many reps as the
    ///    max covers there (capped at the top) — or, when the step covers
    ///    less than the bottom (a big jump between dumbbells), the last
    ///    weight for every rep the max covers, past the top, until the step
    ///    fits;
    /// 3. short of the bottom, or 4. no last weight: the heaviest loadable
    ///    weight the max covers at the bottom, for as many reps as it
    ///    covers.
    ///
    /// Bodyweight lifts keep their weight and take the reps.
    pub fn choose(
        &self,
        ex: &str,
        max: f32,
        last_weight: Option<f32>,
        shape: Shape,
        unit: AppWeightUnit,
    ) -> (f32, i32) {
        let Shape {
            sets,
            rep_low,
            rep_high,
        } = shape;
        let e = &self.estimate;
        if self.is_bodyweight(ex) {
            let weight = last_weight.unwrap_or(0.0);
            return (
                weight,
                e.reps_covered(max, weight, sets, true)
                    .clamp(rep_low, rep_high),
            );
        }
        if let Some(last) = last_weight.filter(|w| *w > 0.0) {
            let last = self.snap_lb(ex, last, unit);
            let reps = e.reps_covered(max, last, sets, false);
            if reps > rep_high {
                let up = self.snap_lb(ex, last + self.step_lb(ex, unit), unit);
                let up_reps = e.reps_covered(max, up, sets, false);
                return if up_reps >= rep_low {
                    (up, up_reps.min(rep_high))
                } else {
                    (last, reps)
                };
            }
            if reps >= rep_low {
                return (last, reps);
            }
        }
        let weight = self.snap_down_lb(ex, e.weight_for(max, rep_low, sets), unit);
        (
            weight,
            e.reps_covered(max, weight, sets, false)
                .clamp(rep_low, rep_high),
        )
    }
}
