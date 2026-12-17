//! The set being lifted.

use super::*;

/// A fresh read of the workout.
fn read(app: &mut App, workout_id: &str) -> GetWorkoutResponse {
    app.view()
        .get_workout(GetWorkoutRequest {
            workout_id: workout_id.to_string(),
        })
        .unwrap()
}

/// Start → LIFTING survives a round trip through the database, and the
/// Done that ends it keeps the start.
#[test]
fn a_started_set_is_lifting_and_its_done_keeps_the_start() {
    let mut app = App::new();
    let started = app
        .call()
        .start_workout(StartWorkoutRequest {
            name: "Lift".to_string(),
            started_at_ms: 1_000,
            exercises: vec!["squat".to_string()],
            ..Default::default()
        })
        .unwrap();
    let workout_id = started.workout.as_ref().unwrap().id.clone();
    let set = started
        .proposed_sets
        .iter()
        .find(|s| !s.warmup && !s.cancelled)
        .or_else(|| started.proposed_sets.first())
        .unwrap()
        .clone();

    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![mutation(workout_mutation::Mutation::StartSet(
                StartSetRequest {
                    workout_id: workout_id.clone(),
                    proposed_set_id: set.id.clone(),
                    started_at_ms: 1_100,
                },
            ))],
        })
        .unwrap();

    let lifting = read(&mut app, &workout_id);
    let snap = lifting.state_snapshot.unwrap();
    assert_eq!(
        snap.state,
        WorkoutState::Lifting as i32,
        "persisted and reloaded"
    );
    assert_eq!(snap.display_set.unwrap().id, set.id);
    assert_eq!(snap.lifting_started_at_ms, 1_100);

    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![mutation(workout_mutation::Mutation::CompleteSet(
                CompleteSetRequest {
                    workout_id: workout_id.clone(),
                    proposed_set_id: set.id.clone(),
                    actual_reps: set.target_reps,
                    actual_weight: set.target_weight,
                    completed_at_ms: 1_140,
                },
            ))],
        })
        .unwrap();

    let done = read(&mut app, &workout_id);
    let row = done
        .completed_sets
        .iter()
        .find(|c| c.proposed_set_id == set.id)
        .expect("done");
    assert_eq!(
        row.started_at_ms, 1_100,
        "the start is kept on the done set"
    );
    assert_ne!(
        done.state_snapshot.unwrap().state,
        WorkoutState::Lifting as i32,
        "Done ends the lifting"
    );
    assert!(done.workout.unwrap().lifting_set_id.is_empty());
}

/// The heart rate gathered so far stays with the workout through the
/// set changes after it, and through one that is refused.
#[test]
fn heart_rate_stays_through_set_changes() {
    let mut app = App::new();
    let started = start(&mut app, &["squat"]);
    let start_ms = started.workout.as_ref().unwrap().started_at_ms;
    let samples: Vec<WorkoutHeartRatePoint> = (0..3)
        .map(|i| WorkoutHeartRatePoint {
            sampled_at_ms: start_ms + 1_000 + i,
            bpm: 120.0,
        })
        .collect();
    app.call().record_heart_rate(&started.id, &samples).unwrap();
    // A set that does not exist: the change is dropped.
    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![mutation(Mutation::CompleteSet(CompleteSetRequest {
                workout_id: started.id.clone(),
                proposed_set_id: "no such set".into(),
                actual_reps: 5,
                ..Default::default()
            }))],
        })
        .unwrap();
    finish(&mut app, &started, |s| s.target_reps, NOW);
    let kept = app
        .view()
        .get_workout_heart_rate(GetWorkoutHeartRateRequest {
            workout_id: started.id.clone(),
        })
        .unwrap()
        .samples;
    assert_eq!(kept, samples);
}
