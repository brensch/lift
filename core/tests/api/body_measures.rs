//! Body measurements.

use super::*;

fn add(app: &mut App, name: &str, unit: &str) -> Result<String, CoreError> {
    app.call()
        .add_body_measure(AddBodyMeasureRequest {
            name: name.into(),
            unit: unit.into(),
        })
        .map(|r| r.id)
}

fn measure(
    app: &mut App,
    weight_kg: f32,
    values: &[(&str, f32)],
) -> Result<RecordMeasurementsResponse, CoreError> {
    app.call().record_measurements(RecordMeasurementsRequest {
        measured_at_ms: 0,
        weight_kg,
        values: values
            .iter()
            .map(|(id, value)| BodyMeasureValue {
                id: id.to_string(),
                value: *value,
            })
            .collect(),
    })
}

/// A measure as seen: its name, its unit and its readings (when, value).
type Seen = (String, String, Vec<(i64, f32)>);

fn measures(app: &App) -> Vec<Seen> {
    app.view()
        .get_body_measures()
        .measures
        .into_iter()
        .map(|m| {
            let readings = m
                .readings
                .iter()
                .map(|r| (r.measured_at_ms, r.value))
                .collect();
            (m.name, m.unit, readings)
        })
        .collect()
}

/// Measures are the person's own: added by name and unit (trimmed),
/// renamed, measured together with the weight at one time, and taken
/// away; the account folds the same from its events, and a snapshot
/// keeps them.
#[test]
fn measures_are_added_measured_renamed_and_removed() {
    let mut app = App::new();
    let waist = add(&mut app, " Waist ", " cm").unwrap();
    let arm = add(&mut app, "Arm", "cm").unwrap();
    measure(&mut app, 80.0, &[(&waist, 84.5), (&arm, 37.0)]).unwrap();
    app.now_ms = NOW + DAY;
    measure(&mut app, 0.0, &[(&waist, 83.0)]).unwrap();
    app.call()
        .edit_body_measure(EditBodyMeasureRequest {
            id: arm.clone(),
            name: "Left arm".into(),
            unit: "in".into(),
        })
        .unwrap();
    assert_eq!(
        measures(&app),
        vec![
            (
                "Waist".into(),
                "cm".into(),
                vec![(NOW, 84.5), (NOW + DAY, 83.0)]
            ),
            ("Left arm".into(), "in".into(), vec![(NOW, 37.0)]),
        ]
    );
    // The weight went in with them, as one entered.
    let weights = app.view().get_body_weight().readings;
    assert_eq!(weights.len(), 1);
    assert_eq!(
        (weights[0].weight_kg, weights[0].measured_at_ms),
        (80.0, NOW)
    );
    assert!(!weights[0].from_health);

    app.call()
        .remove_body_measure(RemoveBodyMeasureRequest { id: arm })
        .unwrap();
    assert_eq!(measures(&app).len(), 1);
    assert_eq!(Account::fold(&app.log), app.account);
    let written = schlift_core::snapshot::snapshot(&app.account, 9);
    let (restored, _) = schlift_core::snapshot::restore(&written).unwrap();
    assert_eq!(restored, app.account);
    // None of it goes to whoever they train with.
    assert!(app
        .log
        .iter()
        .all(|e| !schlift_core::session::shared_with_partners(&e.fact)));
}

#[test]
fn a_name_is_needed_and_used_once() {
    let mut app = App::new();
    assert!(add(&mut app, "  ", "cm").is_err());
    assert!(add(&mut app, &"x".repeat(41), "").is_err());
    assert!(add(&mut app, "Waist", &"u".repeat(13)).is_err());
    let waist = add(&mut app, "Waist", "cm").unwrap();
    assert!(add(&mut app, "waist", "in").is_err(), "in any case");
    let hips = add(&mut app, "Hips", "").unwrap();
    let rename = |app: &mut App, id: &str, name: &str| {
        app.call().edit_body_measure(EditBodyMeasureRequest {
            id: id.into(),
            name: name.into(),
            unit: "cm".into(),
        })
    };
    assert!(rename(&mut app, &hips, "WAIST").is_err());
    assert!(rename(&mut app, &waist, "WAIST").is_ok(), "its own name");
    assert!(rename(&mut app, "nope", "Neck").is_err());
    assert_eq!(app.recorded().len(), 3);
}

/// A measurement is all or nothing: one bad value records none of it,
/// the weight included.
#[test]
fn a_bad_measurement_records_nothing() {
    let mut app = App::new();
    let waist = add(&mut app, "Waist", "cm").unwrap();
    let logged = app.log.len();
    assert!(measure(&mut app, 0.0, &[]).is_err(), "nothing measured");
    assert!(measure(&mut app, 80.0, &[(&waist, f32::NAN)]).is_err());
    assert!(measure(&mut app, 80.0, &[("nope", 1.0)]).is_err());
    assert!(measure(&mut app, 80.0, &[(&waist, 1.0), (&waist, 2.0)]).is_err());
    assert!(measure(&mut app, 700.0, &[(&waist, 1.0)]).is_err());
    assert_eq!(app.log.len(), logged);
    // The weight alone is enough.
    measure(&mut app, 80.0, &[]).unwrap();
    assert_eq!(app.log.len(), logged + 1);
}
