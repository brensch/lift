//! Body weight.

use super::*;

fn record(
    app: &mut App,
    weight_kg: f32,
    measured_at_ms: i64,
    from_health: bool,
) -> Result<bool, CoreError> {
    app.call()
        .record_body_weight(RecordBodyWeightRequest {
            weight_kg,
            measured_at_ms,
            from_health,
            if_newer: from_health,
        })
        .map(|r| r.recorded)
}

fn readings(app: &App) -> Vec<(f32, i64, bool)> {
    app.view()
        .get_body_weight()
        .readings
        .iter()
        .map(|r| (r.weight_kg, r.measured_at_ms, r.from_health))
        .collect()
}

/// Every weight is kept, by when it was measured; the last is the
/// person's weight, and the account folds the same from its events.
#[test]
fn every_weight_is_kept_by_when_it_was_measured() {
    let mut app = App::new();
    assert!(readings(&app).is_empty());
    assert_eq!(record(&mut app, 82.0, NOW - DAY, false), Ok(true));
    assert_eq!(record(&mut app, 81.5, NOW, true), Ok(true));
    // Entered for a time before the latest: it goes in its place.
    assert_eq!(record(&mut app, 83.0, NOW - 2 * DAY, false), Ok(true));
    assert_eq!(
        readings(&app),
        vec![
            (83.0, NOW - 2 * DAY, false),
            (82.0, NOW - DAY, false),
            (81.5, NOW, true),
        ]
    );
    // No time given: now.
    app.now_ms = NOW + DAY;
    assert_eq!(record(&mut app, 81.0, 0, false), Ok(true));
    assert_eq!(readings(&app).last(), Some(&(81.0, NOW + DAY, false)));
    // A snapshot keeps them.
    let written = schlift_core::snapshot::snapshot(&app.account, 4);
    let (restored, _) = schlift_core::snapshot::restore(&written).unwrap();
    assert_eq!(restored, app.account);
}

/// Health's weight, read on every open and at every workout's start, is
/// recorded only when it was measured after the latest one.
#[test]
fn healths_weight_is_recorded_only_when_newer() {
    let mut app = App::new();
    assert_eq!(record(&mut app, 80.0, NOW - DAY, true), Ok(true));
    assert_eq!(record(&mut app, 80.0, NOW - DAY, true), Ok(false), "again");
    let logged = app.log.len();
    // The person entered one since: Health's older one doesn't count.
    assert_eq!(record(&mut app, 79.0, NOW, false), Ok(true));
    assert_eq!(record(&mut app, 80.5, NOW - DAY / 2, true), Ok(false));
    assert_eq!(app.log.len(), logged + 1, "only the one entered");
    assert_eq!(record(&mut app, 78.5, NOW + 1, true), Ok(true));
    assert_eq!(readings(&app).last(), Some(&(78.5, NOW + 1, true)));
}

/// The same weight at the same time is kept once, from this phone or
/// (folded) from two.
#[test]
fn the_same_reading_is_kept_once() {
    let mut app = App::new();
    assert_eq!(record(&mut app, 90.0, NOW, false), Ok(true));
    assert_eq!(record(&mut app, 90.0, NOW, false), Ok(false));
    let one = app.recorded()[0].clone();
    let twice: Vec<Event> = [one.clone(), one]
        .into_iter()
        .enumerate()
        .map(|(n, mut e)| {
            e.id = format!("phone-{n}");
            e
        })
        .collect();
    assert_eq!(Account::fold(&twice).body_weights.len(), 1);
}

#[test]
fn a_weight_out_of_range_is_refused() {
    let mut app = App::new();
    for kg in [0.0, -70.0, 651.0, f32::NAN, f32::INFINITY] {
        assert!(record(&mut app, kg, NOW, false).is_err(), "{kg}");
    }
    assert!(app.recorded().is_empty());
}

/// A weight is the person's own: never sent to whoever they train with.
#[test]
fn a_weight_is_not_shared_with_partners() {
    let mut app = App::new();
    record(&mut app, 75.0, NOW, false).unwrap();
    let recorded = app.recorded()[0];
    assert!(matches!(recorded.fact, Fact::BodyWeightMeasured(_)));
    assert!(!schlift_core::session::shared_with_partners(&recorded.fact));
}
