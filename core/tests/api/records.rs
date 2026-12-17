//! Personal records.

use super::*;

const DAY: i64 = 86_400_000;

fn records(app: &App, workout_id: &str) -> Vec<(RecordKind, String, f64, f64)> {
    app.view()
        .get_workout(GetWorkoutRequest {
            workout_id: workout_id.to_string(),
        })
        .unwrap()
        .records
        .into_iter()
        .map(|r| (r.kind(), r.exercise, r.value, r.previous))
        .collect()
}

fn heaviest(app: &App, workout_id: &str) -> Option<(f64, f64)> {
    records(app, workout_id)
        .into_iter()
        .find(|r| r.0 == RecordKind::Heaviest)
        .map(|r| (r.2, r.3))
}

/// A workout's records are against the workouts before it: a best
/// beaten later is still a record of the workout that set it, a lift's
/// first session sets none, and one below an earlier best sets no
/// heaviest.
#[test]
fn a_record_stays_one_after_it_is_beaten() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let start = 1_700_000_000_000;
    let first = import_session(&mut app, "squat", 100.0, 5, &[5, 5, 5], start);
    let pr = import_session(&mut app, "squat", 120.0, 5, &[5, 5, 5], start + DAY);
    let lower = import_session(&mut app, "squat", 110.0, 5, &[5, 5, 5], start + 2 * DAY);

    assert!(records(&app, &first).is_empty());
    assert_eq!(heaviest(&app, &pr), Some((120.0, 100.0)));
    assert_eq!(heaviest(&app, &lower), None);
    let kinds: Vec<RecordKind> = records(&app, &pr).iter().map(|r| r.0).collect();
    assert!(kinds.contains(&RecordKind::LiftVolume));
    assert!(kinds.contains(&RecordKind::WorkoutVolume));

    let later = import_session(&mut app, "squat", 130.0, 5, &[5, 5, 5], start + 3 * DAY);
    assert_eq!(heaviest(&app, &later), Some((130.0, 120.0)));
    assert_eq!(heaviest(&app, &pr), Some((120.0, 100.0)));
}

/// More reps at a weight as heavy as any before is a reps record.
#[test]
fn more_reps_at_the_same_weight_is_a_record() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let start = 1_700_000_000_000;
    import_session(&mut app, "squat", 100.0, 5, &[5, 5, 5], start);
    let more = import_session(&mut app, "squat", 100.0, 8, &[8, 5, 5], start + DAY);
    let reps = records(&app, &more)
        .into_iter()
        .find(|r| r.0 == RecordKind::Reps)
        .map(|r| (r.2, r.3));
    assert_eq!(reps, Some((8.0, 5.0)));
}
