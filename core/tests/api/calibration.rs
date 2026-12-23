//! The ramp to a first working weight.

use super::*;

/// A weight given before the ramp starts ("test me from X"): the
/// ramp's first set moves to X and the ramp goes on from there.
#[test]
fn a_weight_given_up_front_starts_the_ramp_there() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["squat"]);
    let state = app
        .call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![mutation(Mutation::AdjustExerciseWeight(
                AdjustExerciseWeightRequest {
                    workout_id: started.id.clone(),
                    exercise: "squat".to_string(),
                    working_weight: 135.0,
                    ..Default::default()
                },
            ))],
        })
        .unwrap()
        .workout_state
        .unwrap();
    let squat: Vec<&ProposedSet> = state
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == "squat" && !s.cancelled)
        .collect();
    assert_eq!(squat.len(), 1, "still the one rung");
    assert!(squat[0].calibration, "still ramping");
    assert_eq!(squat[0].target_weight, 135.0);
}

/// A never-done lift's ramp asks for a weight until it is started or
/// a rung of it is done; a lift with no ramp never asks.
#[test]
fn a_ramp_asks_for_a_weight_until_it_is_started() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["squat", "pull_up"]);
    let rung1 = started.proposed_sets[0].clone();
    let batch = |app: &mut App, m: Mutation| {
        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![mutation(m)],
            })
            .unwrap()
            .workout_state
            .unwrap()
    };
    let state = app
        .view()
        .get_workout(GetWorkoutRequest {
            workout_id: started.id.clone(),
        })
        .unwrap();
    assert_eq!(state.first_time_set_ids, vec![rung1.id.clone()]);
    let state = batch(
        &mut app,
        Mutation::StartSet(StartSetRequest {
            workout_id: started.id.clone(),
            proposed_set_id: rung1.id.clone(),
            started_at_ms: NOW + 10_000,
        }),
    );
    assert!(state.first_time_set_ids.is_empty(), "started: tested");
    let state = batch(
        &mut app,
        Mutation::CompleteSet(CompleteSetRequest {
            workout_id: started.id.clone(),
            proposed_set_id: rung1.id.clone(),
            actual_reps: 5,
            actual_weight: rung1.target_weight,
            completed_at_ms: NOW + 60_000,
        }),
    );
    assert!(state.first_time_set_ids.is_empty(), "a rung done");
}

#[test]
fn bodyweight_never_calibrates() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["pull_up"]);
    let d = decision(&started, "pull_up");
    assert_eq!(started.proposed_sets.len(), d.sets as usize);
    assert!(started.proposed_sets.iter().all(|s| !s.calibration));
    assert_eq!(d.reps, 5, "the bottom of the range");
}

/// The whole ramp through the real calls: a full rung climbs, a miss
/// gives the max and the working sets follow from it, and once ended
/// the lift's next plan carries on from that max.
#[test]
fn the_ramp_finds_a_max_and_the_next_plan_follows() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    set_figure(&mut app, "f");
    let started = {
        let mut call = app.call();
        call.set_options = false;
        call.start_workout(StartWorkoutRequest {
            exercises: vec!["squat".into(), "crunch".into()],
            ..Default::default()
        })
        .unwrap()
    };
    let rung1 = started.proposed_sets[0].clone();
    assert_eq!(rung1.target_weight, 45.0, "60% of a typical 75: the bar");
    let complete = |set: &ProposedSet, at: i64, reps: i32| {
        mutation(Mutation::CompleteSet(CompleteSetRequest {
            workout_id: set.workout_id.clone(),
            proposed_set_id: set.id.clone(),
            actual_reps: reps,
            actual_weight: set.target_weight,
            completed_at_ms: at,
        }))
    };
    let state = app
        .call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![
                complete(&rung1, NOW + 100_000, 5),
                mutation(Mutation::AnswerRung(AnswerRungRequest {
                    workout_id: rung1.workout_id.clone(),
                    proposed_set_id: rung1.id.clone(),
                    reps_left: RepsLeft::FivePlus as i32,
                    jump_lb: 0.0,
                })),
            ],
        })
        .unwrap()
        .workout_state
        .unwrap();
    assert_eq!(
        state.completed_sets[0].rest_until_ms,
        NOW + 130_000,
        "easy rests 30 s"
    );
    let rung2 = state.proposed_sets[1].clone();
    assert!(rung2.calibration);
    assert_eq!(rung2.target_weight, 50.0);
    assert_eq!(state.proposed_sets[2].exercise, "crunch".to_string());

    let state = app
        .call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![complete(&rung2, NOW + 300_000, 3)],
        })
        .unwrap()
        .workout_state
        .unwrap();
    let squat = working(&state.proposed_sets, "squat");
    assert_eq!(squat.len(), decision(&started, "squat").sets as usize);
    let mut done: Vec<WorkoutMutation> = squat
        .iter()
        .enumerate()
        .map(|(n, s)| complete(s, NOW + 600_000 + 200_000 * n as i64, s.target_reps))
        .collect();
    done.push(mutation(Mutation::EndWorkout(EndWorkoutRequest {
        workout_id: started.id.clone(),
        ended_at_ms: NOW + 2_500_000,
        rating: None,
    })));
    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest { mutations: done })
        .unwrap();

    app.now_ms = NOW + DAY;
    let next = plan(&app, "squat");
    assert!(!next.calibration, "found: no more ramps");
    // 50 × 3 shows a max of 55: its working sets are on a 40 lb fixed
    // barbell, and all their reps done climb in reps from there.
    assert_eq!(squat[0].target_weight, 40.0);
    assert!(kinds(&next).contains(&PlanReasonKind::RepsUp));
    assert!(
        next.max >= 50.0 * (1.0 + 3.0 / 30.0) - 0.01,
        "what the rung showed"
    );
    let shown = app.view().exercise_plan("squat");
    assert_eq!(shown.last_performed_at_ms, NOW + 2_500_000);
}

/// The ramp's question through the batch, as the phone and the watch
/// send it: answered 0–1 the ramp ends there, the working sets follow
/// from the max with the answer's reserve, an answer to it again is
/// ignored, and the walk afterwards reads the same max. The replay
/// (App's drop) rebuilds it all.
#[test]
fn an_answer_settles_the_ramp_and_the_walk_reads_it() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["squat"]);
    let rung1 = started.proposed_sets[0].clone();
    let batch = |app: &mut App, m: Mutation| {
        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![mutation(m)],
            })
            .unwrap()
            .workout_state
            .unwrap()
    };
    let done = |set: &ProposedSet, reps: i32| {
        Mutation::CompleteSet(CompleteSetRequest {
            workout_id: set.workout_id.clone(),
            proposed_set_id: set.id.clone(),
            actual_reps: reps,
            actual_weight: set.target_weight,
            completed_at_ms: 0,
        })
    };
    let answer = |set: &ProposedSet, reps_left: RepsLeft| {
        Mutation::AnswerRung(AnswerRungRequest {
            workout_id: set.workout_id.clone(),
            proposed_set_id: set.id.clone(),
            reps_left: reps_left as i32,
            jump_lb: 0.0,
        })
    };
    let state = batch(&mut app, done(&rung1, 5));
    assert_eq!(state.rung_question_set_id, rung1.id);
    assert_eq!(
        state.proposed_sets.len(),
        1,
        "nothing loads until it is answered"
    );
    // Easy (5+): the answer loads the next rung.
    let state = batch(&mut app, answer(&rung1, RepsLeft::FivePlus));
    let rung2 = state.proposed_sets[1].clone();
    assert!(rung2.calibration, "the next rung loaded");
    assert!(
        state.rung_question_set_id.is_empty(),
        "the question is closed"
    );
    let state = batch(&mut app, done(&rung2, 5));
    assert_eq!(state.rung_question_set_id, rung2.id);
    let state = batch(&mut app, answer(&rung2, RepsLeft::ZeroToOne));
    let squat = working(&state.proposed_sets, "squat");
    assert_eq!(squat.len(), decision(&started, "squat").sets as usize);
    let stale = batch(&mut app, answer(&rung2, RepsLeft::FivePlus));
    assert_eq!(
        working(&stale.proposed_sets, "squat"),
        squat,
        "answered: ignored"
    );
    batch(
        &mut app,
        Mutation::EndWorkout(EndWorkoutRequest {
            workout_id: started.id.clone(),
            ended_at_ms: NOW + 400_000,
            rating: None,
        }),
    );

    // Ended before the working sets: the max holds at what the ramp
    // found, rung 2 with half a rep in reserve.
    let ramp_max = rung2.target_weight * (1.0 + 5.5 / 30.0);
    app.now_ms = NOW + DAY;
    let next = plan(&app, "squat");
    assert!(!next.calibration);
    assert!(
        (next.max - ramp_max).abs() < 1e-3,
        "{} vs {ramp_max}",
        next.max
    );
}

/// Started far too heavy ("test me from X" past the lifter's max): a
/// rung of 0 reps steps the ramp down a fifth with no question, a 3-rep
/// rung there settles it, and the walk's max is that rung's, never the
/// too-heavy one's. The log says it stepped down. The replay (App's
/// drop) rebuilds it.
#[test]
fn an_overshot_ramp_steps_down_and_the_walk_ignores_the_heavy_rung() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["squat"]);
    let batch = |app: &mut App, m: Mutation| {
        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![mutation(m)],
            })
            .unwrap()
            .workout_state
            .unwrap()
    };
    let done = |set: &ProposedSet, reps: i32| {
        Mutation::CompleteSet(CompleteSetRequest {
            workout_id: set.workout_id.clone(),
            proposed_set_id: set.id.clone(),
            actual_reps: reps,
            actual_weight: set.target_weight,
            completed_at_ms: 0,
        })
    };
    let state = batch(
        &mut app,
        Mutation::AdjustExerciseWeight(AdjustExerciseWeightRequest {
            workout_id: started.id.clone(),
            exercise: "squat".to_string(),
            working_weight: 200.0,
            ..Default::default()
        }),
    );
    let rung1 = state.proposed_sets[0].clone();
    assert_eq!(rung1.target_weight, 200.0);
    let state = batch(&mut app, done(&rung1, 0));
    assert!(state.rung_question_set_id.is_empty(), "a miss: no question");
    let rung2 = state.proposed_sets[1].clone();
    assert!(rung2.calibration, "the ramp goes on");
    assert_eq!(rung2.target_weight, 160.0, "a fifth lighter");
    let state = batch(&mut app, done(&rung2, 3));
    let squat = working(&state.proposed_sets, "squat");
    assert_eq!(squat.len(), decision(&started, "squat").sets as usize);
    let changes: Vec<(i32, f32, f32)> = state
        .exercise_logs
        .iter()
        .flat_map(|l| l.changes.iter())
        .filter(|c| c.cause != WeightChangeCause::UserAdjust as i32)
        .map(|c| (c.cause, c.before, c.after))
        .collect();
    assert_eq!(
        changes[0],
        (WeightChangeCause::CalibrationStep as i32, 200.0, 160.0),
        "a step down: after under before"
    );
    batch(
        &mut app,
        Mutation::EndWorkout(EndWorkoutRequest {
            workout_id: started.id.clone(),
            ended_at_ms: NOW + 400_000,
            rating: None,
        }),
    );
    let ramp_max = 160.0 * (1.0 + 3.0 / 30.0);
    app.now_ms = NOW + DAY;
    let next = plan(&app, "squat");
    assert!(!next.calibration);
    assert!(
        (next.max - ramp_max).abs() < 1e-3,
        "{} vs {ramp_max}",
        next.max
    );
}

/// A specific jump through the batch: the next rung is the rung plus
/// it, the ramp goes on, a second answer is ignored, and the walk
/// counts the jumped rung's max with the usual rep in reserve. The
/// replay (App's drop) rebuilds it.
#[test]
fn a_jump_climbs_the_ramp_and_the_walk_reads_it() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["squat"]);
    let rung1 = started.proposed_sets[0].clone();
    let batch = |app: &mut App, m: Mutation| {
        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![mutation(m)],
            })
            .unwrap()
            .workout_state
            .unwrap()
    };
    let jump = |set: &ProposedSet, reps_left: RepsLeft, jump_lb: f32| {
        Mutation::AnswerRung(AnswerRungRequest {
            workout_id: set.workout_id.clone(),
            proposed_set_id: set.id.clone(),
            reps_left: reps_left as i32,
            jump_lb,
        })
    };
    let state = batch(
        &mut app,
        Mutation::CompleteSet(CompleteSetRequest {
            workout_id: rung1.workout_id.clone(),
            proposed_set_id: rung1.id.clone(),
            actual_reps: rung1.target_reps,
            actual_weight: rung1.target_weight,
            completed_at_ms: 0,
        }),
    );
    assert_eq!(state.rung_question_set_id, rung1.id);
    let both = batch(&mut app, jump(&rung1, RepsLeft::FivePlus, 50.0));
    assert_eq!(both.rung_question_set_id, rung1.id, "both: ignored");
    let state = batch(&mut app, jump(&rung1, RepsLeft::Unspecified, 50.0));
    assert!(state.rung_question_set_id.is_empty());
    let rung2 = &state.proposed_sets[1];
    assert!(rung2.calibration, "the ramp goes on");
    assert_eq!(rung2.target_weight, rung1.target_weight + 50.0);
    let stale = batch(&mut app, jump(&rung1, RepsLeft::Unspecified, 20.0));
    assert_eq!(
        stale.proposed_sets, state.proposed_sets,
        "answered: ignored"
    );
    batch(
        &mut app,
        Mutation::EndWorkout(EndWorkoutRequest {
            workout_id: started.id.clone(),
            ended_at_ms: NOW + 400_000,
            rating: None,
        }),
    );

    // Ended after the jumped rung: its max, one rep in reserve.
    let ramp_max = rung1.target_weight * (1.0 + 6.0 / 30.0);
    app.now_ms = NOW + DAY;
    let next = plan(&app, "squat");
    assert!(
        (next.max - ramp_max).abs() < 1e-3,
        "{} vs {ramp_max}",
        next.max
    );
}

/// One rung of a squat's ramp done at `reps`, and said to leave five or
/// more when every rep of it was: what comes next.
fn rung(app: &mut App, reps: i32, at: i64) -> Vec<ProposedSet> {
    let record = app.account.active_workout().unwrap().clone();
    let set = record
        .proposed_sets
        .iter()
        .find(|s| {
            s.exercise == "squat"
                && s.calibration
                && !s.cancelled
                && record
                    .completed_sets
                    .iter()
                    .all(|c| c.proposed_set_id != s.id)
        })
        .unwrap()
        .clone();
    let mut mutations = vec![mutation(Mutation::CompleteSet(CompleteSetRequest {
        workout_id: set.workout_id.clone(),
        proposed_set_id: set.id.clone(),
        actual_reps: reps,
        actual_weight: set.target_weight,
        completed_at_ms: at,
    }))];
    if reps >= set.target_reps {
        mutations.push(mutation(Mutation::AnswerRung(AnswerRungRequest {
            workout_id: set.workout_id.clone(),
            proposed_set_id: set.id.clone(),
            reps_left: RepsLeft::FivePlus as i32,
            jump_lb: 0.0,
        })));
    }
    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest { mutations })
        .unwrap();
    app.account.active_workout().unwrap().proposed_sets.clone()
}

fn rungs(sets: &[ProposedSet]) -> Vec<f32> {
    sets.iter()
        .filter(|s| s.exercise == "squat" && s.calibration && !s.cancelled)
        .map(|s| s.target_weight)
        .collect()
}

/// Someone strong gets there: each "five or more" is at least 1.35 times
/// the last, for eight rungs.
#[test]
fn a_strong_lifters_ramp_takes_longer_steps() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    set_figure(&mut app, "m");
    start(&mut app, &["squat"]);
    let mut sets = Vec::new();
    for n in 0..7 {
        sets = rung(&mut app, 5, NOW + (n + 1) * 100_000);
    }
    let weights = rungs(&sets);
    assert_eq!(weights.len(), 8, "{weights:?}");
    assert!(
        weights.windows(2).all(|w| w[1] >= w[0] * 1.35 - 5.0),
        "{weights:?}"
    );
    assert!(weights[7] > 450.0, "{weights:?}");
    let after = rung(&mut app, 5, NOW + 900_000);
    assert_eq!(rungs(&after).len(), 8, "no more than eight");
    assert!(!working(&after, "squat").is_empty(), "it settles");
}

/// Once a rung falls short, no later one climbs back to its weight.
#[test]
fn a_ramp_stays_under_what_was_missed() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    set_figure(&mut app, "m");
    start(&mut app, &["squat"]);
    let mut short = f32::MAX;
    for (n, reps) in [5, 5, 0, 5, 5, 5, 5].into_iter().enumerate() {
        let before = rungs(&app.account.active_workout().unwrap().proposed_sets);
        let doing = *before.last().unwrap();
        assert!(doing < short, "{before:?}");
        if reps == 0 {
            short = doing;
        }
        let sets = rung(&mut app, reps, NOW + (n as i64 + 1) * 100_000);
        if !working(&sets, "squat").is_empty() {
            return;
        }
    }
    panic!("it never settled");
}
