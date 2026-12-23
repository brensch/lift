//! The log of a lift's weight changes, and why each.

use super::*;

/// A preview answers with the workout as the adjust would leave it, and
/// leaves the workout as it is: nothing recorded, nothing moved.
#[test]
fn previewing_an_adjust_changes_nothing() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["squat"]);
    let before = app.view().workout_response(&started.id).unwrap();
    let events = app.log.len();
    let request = AdjustExerciseWeightRequest {
        workout_id: started.id.clone(),
        exercise: "squat".to_string(),
        working_weight: 200.0,
        ..Default::default()
    };

    let preview = app.view().preview_adjust_exercise(request.clone()).unwrap();
    assert_eq!(app.log.len(), events, "nothing is recorded");
    assert_eq!(
        app.view().workout_response(&started.id).unwrap(),
        before,
        "the workout is as it was"
    );

    // It is what the adjust itself gives, set for set (the ids of sets
    // made new differ: a preview has no event to name them after).
    let after = apply(&mut app, Mutation::AdjustExerciseWeight(request));
    let weights = |r: &GetWorkoutResponse| -> Vec<(bool, f32, i32)> {
        r.proposed_sets
            .iter()
            .map(|s| (s.warmup, s.target_weight, s.target_reps))
            .collect()
    };
    assert_eq!(weights(&preview), weights(&after));
    assert_ne!(weights(&preview), weights(&before));
}

fn apply(app: &mut App, m: Mutation) -> GetWorkoutResponse {
    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![mutation(m)],
        })
        .unwrap()
        .workout_state
        .unwrap()
}

fn complete(set: &ProposedSet, reps: i32, t: i64) -> Mutation {
    Mutation::CompleteSet(CompleteSetRequest {
        workout_id: set.workout_id.clone(),
        proposed_set_id: set.id.clone(),
        actual_reps: reps,
        actual_weight: set.target_weight,
        completed_at_ms: t,
    })
}

/// Fewer reps on a ramp set never plan heavier, whatever was answered
/// before it: a set short of its reps caps the max an answer implied.
#[test]
fn fewer_reps_on_a_rung_never_plan_heavier() {
    // Every way to answer a full rung (a bare completion no longer climbs
    // on its own — the rung waits for one of these).
    let answers = [
        (RepsLeft::TwoToFour, 0.0),
        (RepsLeft::FivePlus, 0.0),
        (RepsLeft::Unspecified, 40.0),
    ];
    for (reps_left, jump_lb) in answers {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        // The ramp opens at the bar (60% of a typical 75).
        set_figure(&mut app, "f");
        let started = start(&mut app, &["squat"]);
        let rung1 = started.proposed_sets[0].clone();
        let state = apply(&mut app, complete(&rung1, 5, NOW + 100_000));
        if reps_left != RepsLeft::Unspecified || jump_lb > 0.0 {
            apply(
                &mut app,
                Mutation::AnswerRung(AnswerRungRequest {
                    workout_id: started.id.clone(),
                    proposed_set_id: rung1.id.clone(),
                    reps_left: reps_left as i32,
                    jump_lb,
                }),
            );
        }
        let state = app.view().workout_response(&started.id).unwrap_or(state);
        let rung2 = state
            .proposed_sets
            .iter()
            .find(|s| s.calibration && s.id != rung1.id)
            .unwrap()
            .clone();
        let state = apply(&mut app, complete(&rung2, 5, NOW + 300_000));
        let done = state
            .completed_sets
            .iter()
            .find(|c| c.proposed_set_id == rung2.id)
            .unwrap()
            .clone();
        let mut last = f32::INFINITY;
        for reps in (0..5).rev() {
            let state = apply(
                &mut app,
                Mutation::EditCompletedSet(EditCompletedSetRequest {
                    workout_id: started.id.clone(),
                    completed_set_id: done.id.clone(),
                    actual_reps: reps,
                    actual_weight: done.actual_weight,
                }),
            );
            let done_ids: Vec<&str> = state
                .completed_sets
                .iter()
                .map(|c| c.proposed_set_id.as_str())
                .collect();
            let next = state
                .proposed_sets
                .iter()
                .find(|s| s.exercise == "squat" && !s.warmup && !done_ids.contains(&s.id.as_str()))
                .unwrap()
                .target_weight;
            assert!(
                next <= last,
                "{reps_left:?} +{jump_lb}: {reps} reps plans {next}, more than {last}"
            );
            last = next;
        }
    }
}

fn causes(state: &GetWorkoutResponse) -> Vec<WeightChangeCause> {
    state.exercise_logs[0]
        .changes
        .iter()
        .map(|c| WeightChangeCause::try_from(c.cause).unwrap())
        .collect()
}

/// Every cause, through the real calls: the ramp's next rung, its
/// settling, the user's own change and a fixed set.
#[test]
fn every_change_is_logged_with_its_cause() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["squat"]);
    let rung1 = started.proposed_sets[0].clone();
    assert!(rung1.calibration);
    apply(&mut app, complete(&rung1, 5, NOW + 100_000));
    let state = apply(
        &mut app,
        Mutation::AnswerRung(AnswerRungRequest {
            workout_id: started.id.clone(),
            proposed_set_id: rung1.id.clone(),
            reps_left: RepsLeft::FivePlus as i32,
            jump_lb: 0.0,
        }),
    );
    assert_eq!(causes(&state), vec![WeightChangeCause::CalibrationStep]);
    let rung2 = state.proposed_sets[1].clone();
    let state = apply(&mut app, complete(&rung2, 3, NOW + 300_000));
    assert_eq!(
        causes(&state),
        vec![
            WeightChangeCause::CalibrationStep,
            WeightChangeCause::CalibrationSettled
        ]
    );
    let first = working(&state.proposed_sets, "squat")[0].clone();
    apply(&mut app, complete(&first, first.target_reps, NOW + 500_000));
    let state = apply(
        &mut app,
        Mutation::AdjustExerciseWeight(AdjustExerciseWeightRequest {
            workout_id: started.id.clone(),
            exercise: "squat".to_string(),
            working_weight: 30.0,
            target_reps: 0,
            ..Default::default()
        }),
    );
    let done = state
        .completed_sets
        .iter()
        .find(|c| c.proposed_set_id == first.id)
        .unwrap()
        .clone();
    let state = apply(
        &mut app,
        Mutation::EditCompletedSet(EditCompletedSetRequest {
            workout_id: started.id.clone(),
            completed_set_id: done.id.clone(),
            actual_reps: done.actual_reps,
            actual_weight: done.actual_weight - 5.0,
        }),
    );
    assert_eq!(
        causes(&state),
        vec![
            WeightChangeCause::CalibrationStep,
            WeightChangeCause::CalibrationSettled,
            WeightChangeCause::UserAdjust,
            WeightChangeCause::Correction,
        ]
    );
    let changes = &state.exercise_logs[0].changes;
    assert_eq!(changes[2].after, 30.0);
    assert_eq!(changes[2].at_ms, NOW, "the event's time");
    assert_eq!(changes[3].from_set_id, first.id);
}

/// The app adds a lift through the batch, as the watch's intents come:
/// it is planned there and lands in the workout with its decision.
#[test]
fn a_lift_added_through_the_batch_is_planned() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["squat"]);
    let workout_id = started.workout.unwrap().id;
    let state = apply(
        &mut app,
        Mutation::AddExercises(AddExercisesRequest {
            workout_id,
            exercises: vec!["barbell_curl".to_string()],
            lifts: Vec::new(),
        }),
    );
    assert!(state
        .proposed_sets
        .iter()
        .any(|s| s.exercise == "barbell_curl"));
    assert!(state
        .exercise_logs
        .iter()
        .any(|l| l.decision.as_ref().unwrap().exercise == "barbell_curl"));
}
