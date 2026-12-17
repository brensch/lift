//! History imported.

use super::*;

fn imported(id: &str, end: i64, exercise: &str, weight: f32) -> ImportedWorkout {
    let set_id = format!("{id}:0");
    ImportedWorkout {
        workout: Some(Workout {
            id: id.to_string(),
            name: "Imported".into(),
            started_at_ms: end - 3_600_000,
            ended_at_ms: end,
            ..Default::default()
        }),
        proposed_sets: vec![ProposedSet {
            id: set_id.clone(),
            workout_id: id.to_string(),
            exercise: exercise.to_string(),
            target_reps: 5,
            target_weight: weight,
            ..Default::default()
        }],
        completed_sets: vec![CompletedSet {
            id: format!("{set_id}:done"),
            workout_id: id.to_string(),
            proposed_set_id: set_id,
            actual_reps: 5,
            actual_weight: weight,
            ended_at_ms: end - 600_000,
            ..Default::default()
        }],
        ..Default::default()
    }
}

fn import(app: &mut App, workouts: Vec<ImportedWorkout>, starting: Vec<ExerciseWeight>) {
    app.call()
        .import_history(ImportHistory {
            workouts,
            starting_weights: starting,
        })
        .unwrap();
}

/// An import lands in time order among the workouts already held, once
/// (a workout id already held is not imported again), with its heart
/// rate and the starting weights it brings.
#[test]
fn an_import_is_folded_once_and_in_time_order() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let first = start(&mut app, &["lateral_raise"]);
    finish(&mut app, &first, |s| s.target_reps, NOW + 60_000);
    let running = start(&mut app, &["lateral_raise"]);

    let mut w1 = imported("W1", NOW - 10 * DAY, "squat", 135.0);
    w1.heart_rate = vec![WorkoutHeartRatePoint {
        sampled_at_ms: NOW - 10 * DAY - 1_800_000,
        bpm: 120.0,
    }];
    let w0 = imported("W0", NOW - 20 * DAY, "squat", 125.0);
    import(
        &mut app,
        vec![w1, w0, ImportedWorkout::default()],
        vec![ExerciseWeight {
            exercise: "squat".to_string(),
            weight_lb: 155.0,
        }],
    );
    let starts: Vec<i64> = app
        .account
        .workouts
        .iter()
        .map(|r| r.workout.started_at_ms)
        .collect();
    assert!(starts.windows(2).all(|w| w[0] <= w[1]), "{starts:?}");
    assert_eq!(
        app.account.workouts.len(),
        4,
        "an entry with no workout adds nothing"
    );
    assert_eq!(app.view().list_workout_summaries().workouts.len(), 3);
    assert_eq!(app.account.starting_weights[&("squat".to_string())], 155.0);
    assert_eq!(app.account.active_workout_id, running.id);
    let samples = app
        .view()
        .get_workout_heart_rate(GetWorkoutHeartRateRequest {
            workout_id: "W1".into(),
        })
        .unwrap()
        .samples;
    assert_eq!(samples.len(), 1);

    // Sent again, changed: the one held stays as it was.
    let before = app.account.workout("W1").unwrap().clone();
    import(
        &mut app,
        vec![imported("W1", NOW - 5 * DAY, "bench_press", 95.0)],
        vec![],
    );
    assert_eq!(app.account.workout("W1").unwrap(), &before);
    assert_eq!(app.account.workouts.len(), 4);
    assert_eq!(
        app.account.active_workout().map(|r| r.workout.id.clone()),
        Some(running.id.clone())
    );
}
