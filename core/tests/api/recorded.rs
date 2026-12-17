//! What a start records.

use super::*;

/// Folding a start lays out the decision recorded on it, whatever the
/// plan would say now: a change to the rules never changes a workout
/// already started.
#[test]
fn a_started_workout_follows_its_recorded_decision() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let recorded = ExerciseDecision {
        exercise: "squat".to_string(),
        sets: 2,
        reps: 7,
        weight: 123.0,
        rest_seconds: 100,
        warmups: false,
        rep_low: 5,
        rep_high: 8,
        max: 170.0,
        ..Default::default()
    };
    assert_ne!(plan(&app, "squat"), recorded);
    let event = Event {
        seq: 0,
        id: Uuid::new_v4().to_string(),
        at_ms: NOW,
        fact: Fact::WorkoutStarted(WorkoutStarted {
            started_at_ms: NOW,
            decisions: vec![recorded.clone()],
            ..Default::default()
        }),
    };
    app.account.apply(&event).unwrap();
    app.log.push(event.clone());

    let state = app
        .view()
        .get_workout(GetWorkoutRequest {
            workout_id: event.id.clone(),
        })
        .unwrap();
    let sets: Vec<(f32, i32, i32)> = state
        .proposed_sets
        .iter()
        .map(|s| (s.target_weight, s.target_reps, s.rest_seconds))
        .collect();
    assert_eq!(sets, vec![(123.0, 7, 100); 2]);
    assert_eq!(state.exercise_logs[0].decision, Some(recorded));
}
