//! How heart rate folds.

use super::*;
use schlift_core::events::HeartRateRecorded;

fn event(id: &str, fact: Fact) -> Event {
    Event {
        seq: 0,
        id: id.to_string(),
        at_ms: NOW,
        fact,
    }
}

/// Heart rate folds as recorded: a second recording replaces the first,
/// gaps that don't match the readings are refused, and a workout not
/// held is not found.
#[test]
fn heart_rate_events_fold_as_recorded() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["lateral_raise"]);
    let start_ms = app
        .account
        .workout(&started.id)
        .unwrap()
        .workout
        .started_at_ms;
    let at = |ms: i64, bpm: f32| WorkoutHeartRatePoint {
        sampled_at_ms: start_ms + ms,
        bpm,
    };
    app.call()
        .record_heart_rate(&started.id, &[at(1_000, 100.0), at(2_000, 110.0)])
        .unwrap();
    app.call()
        .record_heart_rate(&started.id, &[at(3_000, 120.0)])
        .unwrap();
    assert_eq!(
        app.account.workout(&started.id).unwrap().heart_rate,
        vec![at(3_000, 120.0)],
        "the second replaces the first"
    );

    let mut bad = HeartRateRecorded::new(&started.id, &[at(1_000, 100.0)]);
    bad.packed = "not packed readings".to_string();
    let mut account = app.account.clone();
    assert!(matches!(
        account.apply(&event("bad", Fact::HeartRateRecorded(bad))),
        Err(CoreError::InvalidArgument(_))
    ));
    assert_eq!(account, app.account);

    let refused = app
        .call()
        .record_heart_rate("nope", &[at(1_000, 100.0)])
        .unwrap_err();
    assert!(matches!(refused, CoreError::NotFound(_)));
    let unknown = HeartRateRecorded::new("nope", &[at(1_000, 100.0)]);
    assert!(matches!(
        account.apply(&event("unknown", Fact::HeartRateRecorded(unknown))),
        Err(CoreError::NotFound(_))
    ));
}
