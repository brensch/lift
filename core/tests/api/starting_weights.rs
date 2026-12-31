//! Where a lift never done starts: the account's starting weight, else the
//! program's typical one for the person's body figure.

use super::*;

/// Onboarding records no starting weights; the main lifts ramp from 60%
/// of the typical weight for the figure picked ("m" before one is), and
/// a lift with no typical weight from its opener.
#[test]
fn a_lift_never_done_ramps_from_the_figures_typical_weight() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let Fact::Onboarded(recorded) = &app.recorded()[0].fact else {
        panic!("onboarding recorded");
    };
    assert!(recorded.starting_weights.is_empty());

    let squat = plan(&app, "squat");
    assert!(squat.calibration);
    assert_eq!(squat.reasons[0].before, 135.0, "m until a figure is picked");
    assert_eq!(squat.weight, 80.0, "60% of 135, loadable");
    assert_eq!(plan(&app, "deadlift").weight, 95.0, "60% of 155");

    set_figure(&mut app, "f");
    let squat = plan(&app, "squat");
    assert_eq!(squat.reasons[0].before, 75.0);
    assert_eq!(squat.weight, 45.0, "60% of 75, never under the bar");
    assert_eq!(plan(&app, "deadlift").weight, 55.0, "60% of 95");

    let curl = plan(&app, "barbell_curl");
    assert!(curl.calibration);
    assert_eq!(curl.reasons[0].before, 0.0, "no typical weight: the opener");

    // A kilogram user's ramp opens on the kilogram grid.
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Kg);
    let kg = schlift_core::weight_units::pounds_to_kg(plan(&app, "squat").weight);
    let on_grid = ((kg - 20.0) / 2.5 - ((kg - 20.0) / 2.5).round()).abs() < 0.01;
    assert!(on_grid, "the ramp opens at a loadable kg value: {kg} kg");
}

/// A starting weight the account has (an older onboarding's, an import's)
/// still beats the typical one.
#[test]
fn a_starting_weight_beats_the_typical_one() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    app.call()
        .import_history(ImportHistory {
            workouts: Vec::new(),
            starting_weights: vec![ExerciseWeight {
                exercise: "squat".into(),
                weight_lb: 180.0,
            }],
        })
        .unwrap();
    let squat = plan(&app, "squat");
    assert_eq!(squat.reasons[0].before, 180.0);
    assert_eq!(squat.weight, 110.0, "60% of 180, loadable");
}

/// A program's own typical weights are the ones it starts from.
#[test]
fn the_program_says_the_typical_weights() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let mut program = (*app.account.program).clone();
    program
        .calibration
        .typical_start_lb
        .get_mut("m")
        .unwrap()
        .insert("squat".into(), 225.0);
    let set = app
        .call()
        .set_program(SetProgramRequest {
            program_json: program.to_json(),
            note: "stronger".into(),
            author: "mcp:test".into(),
            ..Default::default()
        })
        .unwrap();
    assert!(set.problems.iter().all(|p| !p.error), "{:?}", set.problems);
    assert_eq!(plan(&app, "squat").weight, 135.0, "60% of 225");
}

/// A lift never done that is set by hand skips the ramp: the next session
/// is the weight and reps set, as working sets.
#[test]
fn a_weight_set_skips_the_ramp() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    assert!(plan(&app, "bench_press").calibration);
    app.call()
        .set_override(SetOverrideRequest {
            exercise: "bench_press".into(),
            weight: 185.0,
            reps: 5,
            sets: None,
        })
        .unwrap();
    let bench = plan(&app, "bench_press");
    assert!(!bench.calibration, "no ramp once it's set by hand");
    assert_eq!(bench.weight, 185.0);
    assert_eq!(bench.reps, 5);
}
