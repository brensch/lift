//! Progressions, and a formula's expressions: that they parse, name only
//! what there is, and answer sanely on a spread of histories.

use super::*;
use crate::program::formula::{self, Evaluator, Scope, VARIABLES};

/// One rule's numbers in range and its formula sound, named from `at`.
pub(super) fn check_progression(at: &str, rule: &Progression, c: &mut Checker) {
    match rule {
        Progression::EstimatedMax => {}
        Progression::Fixed { weight_lb } => {
            c.num(&format!("{at}.weight_lb"), *weight_lb, 0.0, 2000.0);
        }
        Progression::Linear {
            increment_lb,
            deload_after_fails,
            deload_factor,
        } => {
            c.num(&format!("{at}.increment_lb"), *increment_lb, 0.0, 100.0);
            c.int(
                &format!("{at}.deload_after_fails"),
                (*deload_after_fails).into(),
                0,
                20,
            );
            c.above(&format!("{at}.deload_factor"), *deload_factor, 0.0, 1.0);
        }
        Progression::Double {
            increment_lb,
            rep_step,
        } => {
            c.num(&format!("{at}.increment_lb"), *increment_lb, 0.0, 100.0);
            c.int(&format!("{at}.rep_step"), (*rep_step).into(), 1, 60);
        }
        Progression::Cycle { steps } => {
            if steps.is_empty() || steps.len() > 52 {
                c.err(format!("{at}.steps"), "1 to 52 steps");
            }
            for (i, step) in steps.iter().enumerate() {
                let s = format!("{at}.steps[{i}]");
                c.int(&format!("{s}.sets"), step.sets.into(), 1, 20);
                c.int(&format!("{s}.reps"), step.reps.into(), 1, 100);
                c.above(&format!("{s}.fraction"), step.fraction, 0.0, 1.5);
            }
        }
        Progression::Formula(f) => check_formula(at, f, c),
        Progression::PercentOfMax { fraction } => {
            c.above(&format!("{at}.fraction"), *fraction, 0.0, 1.0);
        }
    }
}

/// A formula: every expression parses and reads only names it has, and on
/// each sample history gives numbers a plan can be made from.
fn check_formula(at: &str, f: &Formula, c: &mut Checker) {
    if f.note.chars().count() > 300 {
        c.err(format!("{at}.note"), "at most 300 characters");
    }
    let sample = Sample::default();
    let evaluator = match Evaluator::new(&f.lets, &sample) {
        Ok(e) => e,
        Err(e) => {
            c.err(format!("{at}.let"), e);
            return;
        }
    };
    let mut parsed = Vec::new();
    for (field, src) in formula_fields(f) {
        match formula::parse(src) {
            Ok(e) => {
                let unknown = evaluator.unknown_names(&e);
                if unknown.is_empty() {
                    parsed.push((field, e));
                } else {
                    c.err(
                        format!("{at}.{field}"),
                        format!(
                            "no variable {}: the variables are {}",
                            unknown.join(", "),
                            VARIABLES
                                .iter()
                                .map(|(v, _)| *v)
                                .collect::<Vec<_>>()
                                .join(", ")
                        ),
                    );
                }
            }
            Err(e) => c.err(format!("{at}.{field}"), e),
        }
    }
    for (name, e) in evaluator.lets() {
        let unknown = evaluator.unknown_names(e);
        if !unknown.is_empty() {
            c.err(
                format!("{at}.let.{name}"),
                format!("no variable {}", unknown.join(", ")),
            );
            return;
        }
    }
    if c.out.iter().any(|p| p.error && p.path.starts_with(at)) {
        return;
    }
    for sample in Sample::all() {
        let Ok(evaluator) = Evaluator::new(&f.lets, &sample) else {
            return;
        };
        for (field, e) in &parsed {
            match evaluator.eval(e) {
                Ok(v) => {
                    let (lo, hi) = match *field {
                        "sets" => (1.0, 20.0),
                        "reps" => (1.0, 100.0),
                        "weight" => (0.0, 2000.0),
                        _ => (0.0, 1800.0),
                    };
                    if v < lo || v > hi {
                        c.err(
                            format!("{at}.{field}"),
                            format!("{v} on {}: outside {lo}..={hi}", sample.label),
                        );
                        return;
                    }
                }
                Err(e) => {
                    c.err(format!("{at}.{field}"), format!("{e} on {}", sample.label));
                    return;
                }
            }
        }
    }
}

fn formula_fields(f: &Formula) -> Vec<(&'static str, &str)> {
    let mut out = vec![("reps", f.reps.as_str()), ("weight", f.weight.as_str())];
    if let Some(s) = &f.sets {
        out.push(("sets", s));
    }
    if let Some(r) = &f.rest_seconds {
        out.push(("rest_seconds", r));
    }
    out
}

/// A history a formula is tried on before it is accepted.
struct Sample {
    label: &'static str,
    vars: BTreeMap<&'static str, f64>,
}

impl Default for Sample {
    fn default() -> Self {
        Sample::all().remove(1)
    }
}

impl Sample {
    fn all() -> Vec<Sample> {
        let base = |label, pairs: &[(&'static str, f64)]| {
            let mut vars: BTreeMap<&'static str, f64> =
                VARIABLES.iter().map(|(name, _)| (*name, 0.0)).collect();
            vars.insert("step", 5.0);
            vars.insert("rep_low", 5.0);
            vars.insert("rep_high", 8.0);
            for (k, v) in pairs {
                vars.insert(k, *v);
            }
            Sample { label, vars }
        };
        let done = [
            ("has_last", 1.0),
            ("last.answer", 1.0),
            ("last.steps", 1.0),
            ("last.weight", 135.0),
            ("last.reps", 5.0),
            ("last.sets", 3.0),
            ("last.best_reps", 5.0),
            ("sessions", 6.0),
            ("days_off", 2.0),
            ("max", 160.0),
            ("start", 95.0),
        ];
        let with = |label, extra: &[(&'static str, f64)]| {
            let mut pairs = done.to_vec();
            pairs.extend_from_slice(extra);
            base(label, &pairs)
        };
        vec![
            base("a lift never done", &[]),
            with(
                "a session with every rep hit",
                &[("last.hit", 1.0), ("hits_in_row", 3.0)],
            ),
            with(
                "a session they said was easy",
                &[
                    ("last.hit", 1.0),
                    ("hits_in_row", 3.0),
                    ("last.answer", 2.0),
                    ("last.steps", 2.0),
                    ("easies_in_row", 2.0),
                ],
            ),
            with(
                "a session they said was hard",
                &[
                    ("last.hit", 1.0),
                    ("hits_in_row", 3.0),
                    ("last.answer", 0.0),
                    ("last.steps", 0.0),
                    ("hards_in_row", 2.0),
                ],
            ),
            with(
                "a session with a rep missed",
                &[
                    ("last.missed", 1.0),
                    ("fails_in_row", 1.0),
                    ("last.best_reps", 4.0),
                ],
            ),
            with(
                "three misses in a row",
                &[
                    ("last.missed", 1.0),
                    ("fails_in_row", 3.0),
                    ("last.best_reps", 3.0),
                ],
            ),
            with("a session stopped early", &[("last.stopped_early", 1.0)]),
            with("six weeks off", &[("last.hit", 1.0), ("days_off", 45.0)]),
            with(
                "a heavy lifter in kilograms",
                &[
                    ("last.hit", 1.0),
                    ("kg", 1.0),
                    ("last.weight", 440.0),
                    ("max", 500.0),
                    ("step", 5.51),
                    ("sessions", 120.0),
                ],
            ),
            with(
                "a bodyweight lift",
                &[
                    ("bodyweight", 1.0),
                    ("last.weight", 0.0),
                    ("max", 14.0),
                    ("step", 0.0),
                    ("last.reps", 10.0),
                    ("last.hit", 1.0),
                    ("rep_low", 5.0),
                    ("rep_high", 15.0),
                ],
            ),
        ]
    }
}

impl Scope for Sample {
    fn var(&self, name: &str) -> Option<f64> {
        self.vars.get(name).copied()
    }
    fn snap(&self, weight_lb: f64) -> f64 {
        (weight_lb / 5.0).round().max(0.0) * 5.0
    }
}
