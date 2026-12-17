//! Many changes in one call, and one that can't be made among them.

use super::*;

/// Removing a lift mid-session is stopping early: the max holds.
#[test]
fn removing_an_exercise_mid_session_holds_the_max() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(
        &mut app,
        "lateral_raise",
        20.0,
        10,
        &[10, 10, 10],
        NOW - DAY,
    );
    let before = plan(&app, "lateral_raise");
    let started = start(&mut app, &["lateral_raise"]);
    let first = working(&started.proposed_sets, "lateral_raise")[0].clone();
    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![
                mutation(Mutation::CompleteSet(CompleteSetRequest {
                    workout_id: started.id.clone(),
                    proposed_set_id: first.id.clone(),
                    actual_reps: first.target_reps,
                    actual_weight: first.target_weight,
                    completed_at_ms: NOW + 100_000,
                })),
                mutation(Mutation::RemoveExercise(RemoveExerciseRequest {
                    workout_id: started.id.clone(),
                    exercise: "lateral_raise".to_string(),
                })),
            ],
        })
        .unwrap();
    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![mutation(Mutation::EndWorkout(EndWorkoutRequest {
                workout_id: started.id.clone(),
                ended_at_ms: NOW + 200_000,
                rating: None,
            }))],
        })
        .unwrap();
    let after = plan(&app, "lateral_raise");
    assert_eq!(kinds(&after)[1], PlanReasonKind::Held);
    assert_eq!(after.reasons[0].cause, PlanChangeCause::StoppedEarly as i32);
    assert_eq!(after.max, before.max);
}

/// A mutation that can never apply must be consumed, not retried: one
/// poison mutation would otherwise wedge every completion queued
/// behind it, permanently.
#[test]
fn a_poison_mutation_is_skipped_and_the_rest_of_the_batch_applies() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["lateral_raise"]);
    let first_set = started.proposed_sets[0].id.clone();

    let response = app
        .call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![
                // Rejected by the weight range check.
                mutation(Mutation::AdjustExerciseWeight(
                    AdjustExerciseWeightRequest {
                        workout_id: started.id.clone(),
                        exercise: "lateral_raise".to_string(),
                        working_weight: -50.0,
                        target_reps: 0,
                        ..Default::default()
                    },
                )),
                mutation(Mutation::CompleteSet(CompleteSetRequest {
                    workout_id: started.id.clone(),
                    proposed_set_id: first_set.clone(),
                    actual_reps: 10,
                    actual_weight: 20.0,
                    completed_at_ms: 1_100,
                })),
            ],
        })
        .unwrap();

    let state = response.workout_state.unwrap();
    assert_eq!(state.completed_sets.len(), 1);
    assert!(state.proposed_sets.iter().all(|s| s.target_weight >= 0.0));
}
