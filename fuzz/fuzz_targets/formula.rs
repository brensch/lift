//! A formula from a programme: it reads or is refused, and evaluates within
//! its step limit.
#![no_main]

use libfuzzer_sys::fuzz_target;
use schlift_core::program::formula::{parse, Evaluator, Scope};

struct Lifter;

impl Scope for Lifter {
    fn var(&self, name: &str) -> Option<f64> {
        Some(name.len() as f64)
    }

    fn snap(&self, weight_lb: f64) -> f64 {
        (weight_lb / 5.0).round() * 5.0
    }
}

fuzz_target!(|source: &str| {
    let Ok(expression) = parse(source) else {
        return;
    };
    let _ = expression.names();
    let formula = Evaluator::new(&Default::default(), &Lifter).expect("no lets");
    let _ = formula.eval(&expression);
});
