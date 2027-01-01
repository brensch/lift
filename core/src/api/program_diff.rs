//! What differs between two programmes: the week, the workouts, each lift's
//! rule and the numbers.

use super::*;
use crate::program::Context;

/// What a programme change does, `before` to `after`: what the week
/// becomes, each trained lift's rule where it changes, and the other
/// numbers it changes.
pub(super) fn program_diff(before: &Program, after: &Program) -> ProgramDiff {
    let rotation = |p: &Program| -> Vec<String> {
        p.workouts
            .iter()
            .filter(|w| w.rotation)
            .map(|w| w.name.clone())
            .collect()
    };
    let lift_names = |p: &Program, keys: &[String]| -> Vec<String> {
        keys.iter()
            .map(|k| p.exercise(k).map_or_else(|| k.clone(), |e| e.name.clone()))
            .collect()
    };
    // Workouts added, changed (lifts, groups or rotation) or removed.
    let mut workouts = Vec::new();
    for w in &after.workouts {
        match before.workout(&w.id) {
            None => workouts.push(WorkoutChange {
                verb: ChangeVerb::Add as i32,
                name: w.name.clone(),
                exercises_done: w.exercises.iter().map(|k| in_sets(after, w, k)).collect(),
                exercises: lift_names(after, &w.exercises),
            }),
            Some(was) if !same_shape(was, w) => workouts.push(WorkoutChange {
                verb: ChangeVerb::Change as i32,
                name: w.name.clone(),
                exercises: lift_names(after, &w.exercises),
                ..Default::default()
            }),
            Some(_) => {}
        }
    }
    for w in &before.workouts {
        if after.workout(&w.id).is_none() {
            workouts.push(WorkoutChange {
                verb: ChangeVerb::Remove as i32,
                name: w.name.clone(),
                ..Default::default()
            });
        }
    }
    // The lifts trained, with the change and without: their rules.
    let mut keys: Vec<String> = Vec::new();
    for w in after.workouts.iter().chain(&before.workouts) {
        for k in &w.exercises {
            if !keys.contains(k) {
                keys.push(k.clone());
            }
        }
    }
    let lifts: Vec<LiftRuleChange> = keys
        .iter()
        .filter(|k| after.knows(k))
        .filter_map(|k| {
            let was = rule_summary(before, k);
            let now = rule_summary(after, k);
            // A rest that changed only because the programme's own did is
            // said once, among the numbers; a lift is listed for its rule,
            // or for a rest of its own.
            let own_rest = |p: &Program| p.exercise(k).and_then(|e| e.settings.rest_seconds);
            let rule_moved = RuleSummary {
                rest_seconds: now.rest_seconds,
                ..was.clone()
            } != now;
            (rule_moved || own_rest(before) != own_rest(after)).then(|| LiftRuleChange {
                exercise: k.clone(),
                name: after
                    .exercise(k)
                    .map(|e| e.name.clone())
                    .unwrap_or_default(),
                before: before.knows(k).then_some(was),
                after: Some(now),
            })
        })
        .collect();
    ProgramDiff {
        rotation_before: rotation(before),
        rotation_after: rotation(after),
        workouts,
        lifts,
        numbers: number_changes(before, after),
    }
}

/// A lift with its sets in `workout`: "Lat Pulldown 3 × 8–12".
fn in_sets(program: &Program, workout: &WorkoutDef, key: &str) -> String {
    let context = Context {
        workout: Some(&workout.id),
        phase: None,
    };
    let settings = program.resolve(key, context);
    let words = super::set_words::settings_words(program, key, &settings);
    let name = &program.exercise_or_unknown(key).name;
    format!("{name} {}", words.join(", "))
}

/// Whether two versions of a workout have the same lifts, groups, name and
/// place in the rotation: how each lift is done in it is said on its own
/// (`kept_lines`).
fn same_shape(a: &WorkoutDef, b: &WorkoutDef) -> bool {
    a.name == b.name
        && a.exercises == b.exercises
        && a.groups == b.groups
        && a.rotation == b.rotation
        && a.notes == b.notes
}

/// A lift's usual settings as numbers: how it progresses, its sets, reps
/// and rest, and the scheme that lays out its sets.
fn rule_summary(p: &Program, key: &str) -> RuleSummary {
    use crate::program::Progression as P;
    let s = p.resolve(key, Default::default());
    let mut r = RuleSummary {
        kind: s.progression.kind().to_string(),
        scheme: s.scheme.clone(),
        sets: s.sets,
        reps: s.rep_low,
        rep_low: s.rep_low,
        rep_high: s.rep_high,
        rest_seconds: s.rest_seconds,
        answers: s.answers.map(|a| a.to_proto()),
        hint: s.hint.clone(),
        ..Default::default()
    };
    match &s.progression {
        P::EstimatedMax => {}
        P::Fixed { weight_lb } => r.weight_lb = *weight_lb,
        P::Linear {
            increment_lb,
            deload_after_fails,
            deload_factor,
        } => {
            r.increment_lb = *increment_lb;
            r.deload_after_fails = *deload_after_fails;
            r.deload_factor = *deload_factor;
        }
        P::Double {
            increment_lb,
            rep_step,
        } => {
            r.increment_lb = *increment_lb;
            r.rep_step = *rep_step;
        }
        P::Cycle { steps } => r.cycle_steps = steps.len() as i32,
        P::Formula(f) => r.note = f.note.clone(),
        P::PercentOfMax { fraction } => r.fraction = *fraction,
    }
    r
}

/// The numbers two programs differ in, outside what is said elsewhere
/// (exercises, workouts, phases, schemes, the name and notes): each
/// by its path. At most 20.
fn number_changes(before: &Program, after: &Program) -> Vec<NumberChange> {
    fn walk(path: &str, a: &serde_json::Value, b: &serde_json::Value, out: &mut Vec<NumberChange>) {
        use serde_json::Value as V;
        match (a, b) {
            (V::Object(x), V::Object(y)) => {
                for (k, bv) in y {
                    let at = if path.is_empty() {
                        k.clone()
                    } else {
                        format!("{path}.{k}")
                    };
                    if let Some(av) = x.get(k) {
                        walk(&at, av, bv, out);
                    }
                }
            }
            (V::Array(x), V::Array(y)) if x.len() == y.len() => {
                for (i, (av, bv)) in x.iter().zip(y).enumerate() {
                    walk(&format!("{path}[{i}]"), av, bv, out);
                }
            }
            (V::Number(x), V::Number(y)) if x != y => out.push(NumberChange {
                path: path.to_string(),
                before: x.as_f64().unwrap_or(0.0),
                after: y.as_f64().unwrap_or(0.0),
            }),
            (V::Bool(x), V::Bool(y)) if x != y => out.push(NumberChange {
                path: path.to_string(),
                before: f64::from(u8::from(*x)),
                after: f64::from(u8::from(*y)),
            }),
            _ => {}
        }
    }
    let strip = |p: &Program| {
        let mut v = crate::with_defaults(|| serde_json::to_value(p)).expect("a program serialises");
        if let serde_json::Value::Object(map) = &mut v {
            for k in [
                "exercises",
                "workouts",
                "phases",
                "schemes",
                "name",
                "notes",
            ] {
                map.remove(k);
            }
        }
        v
    };
    let mut out = Vec::new();
    walk("", &strip(before), &strip(after), &mut out);
    out.truncate(20);
    out
}
