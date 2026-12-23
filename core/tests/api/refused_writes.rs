//! Writes no app makes are refused.

use super::*;

/// An empty mutation (or a kind this build doesn't know) is skipped
/// like any other that can't apply: the rest of the batch still lands.
#[test]
fn an_empty_mutation_is_skipped() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["lateral_raise"]);
    let set = started.proposed_sets[0].clone();
    let state = batch(
        &mut app,
        vec![
            complete_set(&set, 10, 20.0, NOW + 100_000),
            WorkoutMutation { mutation: None },
        ],
    )
    .workout_state
    .unwrap();
    assert_eq!(state.completed_sets.len(), 1);
    assert_eq!(
        app.log.len(),
        5,
        "onboarding (with its rules, then the built-in ones), the start and the set"
    );
}

/// A done set with negative reps or a negative or non-finite weight
/// fails the batch and records nothing. A weight past an edit's 2000
/// is taken: the planner can propose one.
#[test]
fn a_done_set_out_of_range_is_refused() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "lateral_raise", 20.0, 10, &[10, 10], NOW - DAY);
    let started = start(&mut app, &["lateral_raise"]);
    let set = working(&started.proposed_sets, "lateral_raise")[0].clone();
    let logged = app.log.len();
    for (reps, weight) in [(10, f32::NAN), (10, f32::INFINITY), (10, -1.0), (-1, 20.0)] {
        let refused = app
            .call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![complete_set(&set, reps, weight, NOW + 100_000)],
            });
        assert!(refused.is_err(), "{reps} x {weight}");
    }
    assert_eq!(app.log.len(), logged, "nothing recorded");
    // The bounds themselves are fine, and so is a weight past 2000.
    for (n, weight) in [0.0, 3000.0].into_iter().enumerate() {
        let set = working(&started.proposed_sets, "lateral_raise")[n].clone();
        batch(&mut app, vec![complete_set(&set, 0, weight, NOW + 200_000)]);
    }
    assert_eq!(app.log.len(), logged + 2);
}

/// A rung whose append has been lifted is not undone: undone, it would
/// keep that append, and done again append a second time.
#[test]
fn a_rung_whose_append_was_lifted_is_not_undone() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["squat"]);
    let rung1 = started.proposed_sets[0].clone();
    let state = batch(
        &mut app,
        vec![
            complete_set(&rung1, 5, rung1.target_weight, NOW + 100_000),
            mutation(Mutation::AnswerRung(AnswerRungRequest {
                workout_id: started.id.clone(),
                proposed_set_id: rung1.id.clone(),
                reps_left: RepsLeft::FivePlus as i32,
                jump_lb: 0.0,
            })),
        ],
    )
    .workout_state
    .unwrap();
    let rung2 = state.proposed_sets[1].clone();
    assert!(rung2.calibration);
    let state = batch(
        &mut app,
        vec![complete_set(&rung2, 3, rung2.target_weight, NOW + 300_000)],
    )
    .workout_state
    .unwrap();
    let done_id = |state: &GetWorkoutResponse, set: &ProposedSet| {
        state
            .completed_sets
            .iter()
            .find(|c| c.proposed_set_id == set.id)
            .unwrap()
            .id
            .clone()
    };
    let rung2_done = done_id(&state, &rung2);
    let undo = |id: &str| {
        mutation(Mutation::DeleteCompletedSet(DeleteCompletedSetRequest {
            workout_id: started.id.clone(),
            completed_set_id: id.to_string(),
        }))
    };

    // Before any of its append is lifted, the rung can be undone (and
    // takes the append back); done again, it appends once.
    let undone = batch(&mut app, vec![undo(&rung2_done)])
        .workout_state
        .unwrap();
    assert!(working(&undone.proposed_sets, "squat").is_empty());
    let state = batch(
        &mut app,
        vec![complete_set(&rung2, 3, rung2.target_weight, NOW + 400_000)],
    )
    .workout_state
    .unwrap();
    let rung2_done = done_id(&state, &rung2);
    let sets = working(&state.proposed_sets, "squat");
    assert!(!sets.is_empty());

    let lifted = batch(
        &mut app,
        vec![complete_set(
            &sets[0],
            5,
            sets[0].target_weight,
            NOW + 600_000,
        )],
    )
    .workout_state
    .unwrap();
    let logged = app.log.len();
    let rung1_done = done_id(&lifted, &rung1);
    for id in [&rung2_done, &rung1_done] {
        let refused = app
            .call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![undo(id)],
            });
        assert!(refused.is_err(), "the undo fails the call");
    }
    assert_eq!(app.log.len(), logged, "both refused");
    let after = app
        .view()
        .get_workout(GetWorkoutRequest {
            workout_id: started.id.clone(),
        })
        .unwrap();
    assert_eq!(after.proposed_sets, lifted.proposed_sets);
    assert_eq!(after.completed_sets, lifted.completed_sets);
}

/// A lift removed before any set and added again is planned around
/// once, by its latest decision: its first log is not counted again.
#[test]
fn a_lift_added_back_is_planned_around_once() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    for exercise in ["squat", "barbell_row", "bench_press"] {
        import_session(&mut app, exercise, 95.0, 5, &[5, 5, 5], NOW - DAY);
    }
    let started = app
        .call()
        .start_workout(StartWorkoutRequest {
            exercises: vec!["squat".to_string(), "barbell_row".to_string()],
            ..Default::default()
        })
        .unwrap();
    let add = |exercise: &str| {
        mutation(Mutation::AddExercises(AddExercisesRequest {
            workout_id: started.id.clone(),
            exercises: vec![exercise.to_string()],
            lifts: Vec::new(),
        }))
    };
    batch(
        &mut app,
        vec![
            mutation(Mutation::RemoveExercise(RemoveExerciseRequest {
                workout_id: started.id.clone(),
                exercise: "squat".to_string(),
            })),
            add("squat"),
        ],
    );
    let record = app.account.workout(&started.id).unwrap();
    assert_eq!(record.exercise_logs.len(), 3, "squat has two logs");
    let planned: Vec<ExerciseDecision> = ["barbell_row", "squat"]
        .iter()
        .map(|ex| record.decision(ex).cloned().unwrap())
        .collect();
    let expected = schlift_core::plan::Planner::new(&app.account, app.now_ms)
        .workout(None, &["bench_press".to_string()], &planned)
        .pop()
        .unwrap();
    batch(&mut app, vec![add("bench_press")]);
    let bench = app
        .account
        .workout(&started.id)
        .unwrap()
        .decision("bench_press")
        .cloned()
        .unwrap();
    assert_eq!(bench, expected);
}

/// A non-finite number would be stored as `null` and never read again
/// (on the phone, the server, or a partner's phone): an import or a
/// plate colour holding one is refused and records nothing. Finite
/// ones, even absurd, are taken.
#[test]
fn a_number_that_cant_be_stored_is_refused() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let logged = app.log.len();
    let before = app.account.clone();
    let import = |weight_lb| ImportHistory {
        starting_weights: vec![ExerciseWeight {
            exercise: "squat".to_string(),
            weight_lb,
        }],
        ..Default::default()
    };
    let plates = |weight| UpdateSettingRequest {
        setting: Some(UserSetting {
            setting: Some(user_setting::Setting::PlateColors(PlateColorsConfig {
                plates: vec![PlateColor {
                    weight,
                    hex_color: "#fff".into(),
                }],
            })),
        }),
    };
    for x in [f32::NAN, f32::INFINITY, f32::NEG_INFINITY] {
        let refused = app.call().import_history(import(x)).unwrap_err();
        assert!(matches!(refused, CoreError::InvalidArgument(_)), "{x}");
        let refused = app.call().update_setting(plates(x)).unwrap_err();
        assert!(matches!(refused, CoreError::InvalidArgument(_)), "{x}");
    }
    assert_eq!(app.log.len(), logged, "nothing recorded");
    assert_eq!(app.account, before, "nor applied");
    app.call().import_history(import(1e30)).unwrap();
    app.call().update_setting(plates(-5.0)).unwrap();
    assert_eq!(app.log.len(), logged + 2);
    for event in &app.log {
        assert!(event.reads_back());
        let bytes = schlift_core::events::wire::encode(event);
        assert_eq!(&schlift_core::events::wire::decode(&bytes).unwrap(), event);
    }
}
