//! A lift's numbers by hand.

use super::*;

fn set(app: &mut App, exercise: &str, weight: f32, reps: i32, sets: Option<i32>) -> bool {
    app.call()
        .set_override(SetOverrideRequest {
            exercise: exercise.to_string(),
            weight,
            reps,
            sets,
        })
        .map_err(|e| assert!(matches!(e, CoreError::InvalidArgument(_)), "{e:?}"))
        .is_ok()
}

/// The bounds an override must be within, which decide which stored
/// overrides fold.
#[test]
fn override_limits() {
    let squat = "squat";
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    for (weight, reps, sets) in [
        (0.0, 5, None),
        (2000.0, 5, None),
        (100.0, 100, Some(1)),
        (100.0, 5, Some(20)),
    ] {
        assert!(
            set(&mut app, squat, weight, reps, sets),
            "{weight} {reps} {sets:?}"
        );
    }
    let held = app.account.overrides.clone();
    let logged = app.log.len();
    for (exercise, weight, reps, sets) in [
        (squat, 2000.5, 5, None),
        (squat, -1.0, 5, None),
        (squat, f32::NAN, 5, None),
        (squat, 100.0, 101, None),
        (squat, 100.0, 5, Some(0)),
        (squat, 100.0, 5, Some(21)),
        ("", 100.0, 5, None),
        ("not_a_lift", 100.0, 5, None),
    ] {
        assert!(
            !set(&mut app, exercise, weight, reps, sets),
            "{exercise} {weight} {reps} {sets:?}"
        );
        assert_eq!(app.account.overrides, held);
        assert_eq!(app.log.len(), logged);
    }
    // Reps of 0 or less remove it, whatever the weight.
    assert!(set(&mut app, squat, 99999.0, -1, None));
    assert!(!app.account.overrides.contains_key(squat));
}
