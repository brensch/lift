//! What an exercise loads like, from the program: the weight a lift never
//! done opens at, the step its weights snap to and climb by, and real plate
//! maths for barbells on the program's bar and plates. Weights are pounds
//! in and out; each is rounded in the user's unit, so it reads as a clean
//! loadable number in that unit.

use super::{amounts, catalogue, ordered_weights, EquipmentStyle, Measure, Program};
use crate::weight_units::{round_to_unit_increment, snap_barbell, snap_loadable, AppWeightUnit};

impl Program {
    pub fn equipment_of(&self, key: &str) -> EquipmentStyle {
        self.exercise_or_unknown(key).equipment
    }

    /// Done with one dumbbell, not a pair (see `ExerciseDef::one_dumbbell`).
    pub fn one_dumbbell(&self, key: &str) -> bool {
        let def = self.exercise_or_unknown(key);
        def.equipment == EquipmentStyle::Dumbbell && def.one_dumbbell
    }

    /// Whether its number is reps, not seconds or metres.
    pub fn counts_reps(&self, key: &str) -> bool {
        self.exercise_or_unknown(key).measure == Measure::Reps
    }

    /// Whether a lift planned by `rule` is carried further or held longer and
    /// then heavier: metres or seconds with a weight, climbing by a double
    /// progression. Its ramp tries the distance or time the lift starts at,
    /// those it is given are round, and one missed again and again gets
    /// lighter. Only since small muscles.
    pub fn goes_further(&self, key: &str, rule: &str) -> bool {
        self.small() && rule == "double" && !self.counts_reps(key) && !self.is_bodyweight(key)
    }

    pub fn is_bodyweight(&self, key: &str) -> bool {
        matches!(
            self.equipment_of(key),
            EquipmentStyle::Bodyweight | EquipmentStyle::Band
        )
    }

    /// What one working set of it counts for each muscle it trains (small
    /// ones by id; of the schema before, groups by key), most first. An
    /// exercise the program doesn't know trains nothing.
    pub fn weights(&self, key: &str) -> Vec<(String, f32)> {
        if self.small() {
            return amounts(&self.exercise_or_unknown(key).trains);
        }
        ordered_weights(&self.exercise_or_unknown(key).weights, &self.muscles)
    }

    /// The muscles it is mainly for: those a set of it is a whole set for,
    /// or, for one that is none for any, those it trains most.
    pub fn main_muscles(&self, key: &str) -> Vec<String> {
        let weights = self.weights(key);
        let most = weights.first().map_or(1.0, |(_, amount)| *amount).min(1.0);
        let main = weights.into_iter().filter(|(_, amount)| *amount >= most);
        main.map(|(m, _)| m).collect()
    }

    /// The muscle it trains most.
    pub fn primary_muscle(&self, key: &str) -> Option<String> {
        self.weights(key).into_iter().next().map(|(m, _)| m)
    }

    /// Whether `weight_lb` on this lift is a fixed barbell: a barbell lift
    /// under the empty bar. It has no warmups; it is lighter than the bar.
    pub fn on_fixed_bar(&self, key: &str, weight_lb: f32, unit: AppWeightUnit) -> bool {
        self.equipment_of(key) == EquipmentStyle::Barbell
            && weight_lb > 0.0
            && unit.from_lb(weight_lb) < self.equipment.plates.bar(unit) - 1e-3
    }

    /// The weight a lift never done opens at: the empty bar (or the
    /// barbell's opener, never under the bar), the equipment's opener, or
    /// nothing for bodyweight.
    pub fn opener_lb(&self, key: &str, unit: AppWeightUnit) -> f32 {
        let style = self.equipment_of(key);
        let loading = self.loading(style);
        let own = catalogue::opener_lb(key).filter(|_| self.small());
        if let Some(lb) = own.filter(|_| loading.opener.is_some()) {
            return self.snap_lb(key, lb, unit);
        }
        match style {
            EquipmentStyle::Barbell => {
                let bar = self.equipment.plates.bar(unit);
                unit.to_lb(loading.opener.map_or(bar, |o| o.get(unit).max(bar)))
            }
            EquipmentStyle::Bodyweight | EquipmentStyle::Band => 0.0,
            _ => loading.opener.map_or(0.0, |o| unit.to_lb(o.get(unit))),
        }
    }

    /// The equipment's step in `unit`'s own scale.
    fn step_in_unit(&self, key: &str, unit: AppWeightUnit) -> f32 {
        self.loading(self.equipment_of(key)).step.get(unit)
    }

    /// One step of weight (lb): what a lift goes up by. 0 for bodyweight,
    /// which goes up in reps.
    pub fn step_lb(&self, key: &str, unit: AppWeightUnit) -> f32 {
        match self.equipment_of(key) {
            EquipmentStyle::Bodyweight | EquipmentStyle::Band => 0.0,
            _ => unit.to_lb(self.step_in_unit(key, unit)),
        }
    }

    /// The nearest weight the lift can load: for barbells plate maths on
    /// the bar, or under it a fixed barbell (only set by hand or lowered
    /// by the planner: a lift never done opens at the bar, `opener_lb`);
    /// the equipment's step for the rest; bodyweight's added weight as
    /// given.
    pub fn snap_lb(&self, key: &str, weight_lb: f32, unit: AppWeightUnit) -> f32 {
        if weight_lb <= 0.0 {
            return 0.0;
        }
        match self.equipment_of(key) {
            EquipmentStyle::Barbell => {
                let plates = &self.equipment.plates;
                unit.to_lb(snap_barbell(
                    unit.from_lb(weight_lb),
                    plates.bar(unit),
                    plates.plates(unit),
                    unit,
                ))
            }
            EquipmentStyle::Bodyweight | EquipmentStyle::Band => weight_lb,
            _ => round_to_unit_increment(weight_lb, unit, self.step_in_unit(key, unit)),
        }
    }

    /// The heaviest weight at or under `weight_lb` the lift can load (never
    /// under one step, or for a barbell the lightest fixed barbell).
    pub fn snap_down_lb(&self, key: &str, weight_lb: f32, unit: AppWeightUnit) -> f32 {
        let step = self.step_lb(key, unit);
        let snapped = self.snap_lb(key, weight_lb, unit);
        if step <= 0.0 {
            return snapped;
        }
        let down = if snapped <= weight_lb + 1e-3 {
            snapped
        } else {
            self.snap_lb(key, snapped - step, unit)
        };
        down.max(self.snap_lb(key, step, unit))
    }

    /// The nearest weight exactly loadable on the bar from the plates, in
    /// pounds.
    pub fn snap_on_bar_lb(&self, weight_lb: f32, unit: AppWeightUnit) -> f32 {
        let plates = &self.equipment.plates;
        unit.to_lb(snap_loadable(
            unit.from_lb(weight_lb),
            plates.bar(unit),
            plates.plates(unit),
        ))
    }
}
