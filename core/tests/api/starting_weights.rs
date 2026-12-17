//! Setup's starting weights.

use super::*;

/// What the setup slider shows at a step is exactly what onboarding at
/// that strength records.
#[test]
fn the_slider_shows_what_onboarding_records() {
    for (unit, step) in [
        (WeightUnit::Lb, 0),
        (WeightUnit::Kg, 37),
        (WeightUnit::Lb, 100),
    ] {
        let mut app = App::new();
        let shown = app
            .view()
            .get_starting_weights(GetStartingWeightsRequest { unit: unit as i32 })
            .unwrap()
            .steps;
        assert_eq!(shown.len(), 101);
        app.call()
            .complete_onboarding(CompleteOnboardingRequest {
                unit: unit as i32,
                strength: Some(step as f32 / 100.0),
                ..Default::default()
            })
            .unwrap();
        for w in &shown[step].weights {
            assert_eq!(
                app.account.starting_weights.get(&w.exercise),
                Some(&w.weight_lb),
                "{:?} at {step}",
                w.exercise
            );
        }
    }
}
