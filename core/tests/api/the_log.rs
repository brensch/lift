//! The event log, and calls by name.

use super::*;
use prost::Message;

/// A write that fails records nothing and changes nothing.
#[test]
fn a_refused_write_leaves_no_trace() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Kg);
    let before = app.account.clone();
    let err = app
        .call()
        .add_library_templates(AddLibraryTemplatesRequest {
            library_ids: vec!["butt_stuff".into(), "nope".into()],
            ..Default::default()
        })
        .unwrap_err();
    assert!(matches!(err, CoreError::InvalidArgument(_)));
    assert_eq!(app.account, before, "not even the valid half");
    assert_eq!(
        app.log.len(),
        3,
        "only the onboarding (with its rules, then the built-in ones)"
    );
}

/// The app's way in: method name and proto bytes, both ways.
#[test]
fn calls_by_name_with_proto_bytes() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let template_id = app.account.program.workouts[0].id.clone();
    let mut call = app.call();
    let bytes = schlift_core::api::call(
        &mut call,
        "StartWorkout",
        &StartWorkoutRequest {
            template_id,
            ..Default::default()
        }
        .encode_to_vec(),
    )
    .unwrap();
    let started = StartWorkoutResponse::decode(bytes.as_slice()).unwrap();
    assert_eq!(
        started.workout.unwrap().id,
        call.events[0].id,
        "the event's id"
    );
    assert_eq!(call.events.len(), 1);

    let home = GetHomeResponse::decode(
        schlift_core::api::call(&mut call, "GetHome", &[])
            .unwrap()
            .as_slice(),
    )
    .unwrap();
    assert_eq!(home.active_workout_id, started.id);
    assert_eq!(call.events.len(), 1, "reads record nothing");

    assert!(matches!(
        schlift_core::api::call(&mut call, "Nope", &[]),
        Err(CoreError::InvalidArgument(_))
    ));
}

/// Ending a workout clears the active one and is recorded once.
#[test]
fn ending_clears_the_active_workout() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = app
        .call()
        .start_workout(StartWorkoutRequest {
            exercises: vec!["pull_up".to_string()],
            ..Default::default()
        })
        .unwrap();
    assert_eq!(
        app.view().get_active_workout().workout.unwrap().id,
        started.id
    );
    app.call()
        .end_workout(EndWorkoutRequest {
            workout_id: started.id.clone(),
            ended_at_ms: 0,
            rating: None,
        })
        .unwrap();
    assert!(app.view().get_active_workout().workout.is_none());
    let finished = app.view().list_workout_summaries().workouts;
    assert_eq!(finished.len(), 1);
    assert_eq!(
        finished[0].workout.as_ref().unwrap().ended_at_ms,
        NOW,
        "ended at the event's time"
    );
}
