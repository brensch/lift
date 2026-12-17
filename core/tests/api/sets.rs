//! How the sets are laid out.

use super::*;

/// A lift whose rule names no sets does the program's `per_lift`.
#[test]
fn sets_are_the_programs() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let d = app
        .view()
        .template_plan(None, &["squat".to_string(), "bench_press".to_string()]);
    let sets: Vec<i32> = d
        .plans
        .iter()
        .filter_map(|p| p.decision.as_ref())
        .map(|d| d.sets)
        .collect();
    assert_eq!(sets, vec![3, 3]);
}
