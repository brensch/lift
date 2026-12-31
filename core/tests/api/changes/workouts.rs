//! Changes to a workout: made on a yes, whole, and only while there is time.

use super::*;

/// A change to the workout under way lapses when it ends: shown with
/// why, and it can't be accepted, only dismissed.
#[test]
fn a_change_to_a_workout_lapses_when_it_ends() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["squat", "bench_press"]);
    let heavier = ChangeOp::Workout {
        workout_id: started.id.clone(),
        mutations: vec![mutation(Mutation::AdjustExerciseWeight(
            AdjustExerciseWeightRequest {
                workout_id: started.id.clone(),
                exercise: "squat".into(),
                working_weight: 225.0,
                target_reps: 5,
                sets: 0,
            },
        ))],
    };
    let id = from(&mut app, "Sam", vec![heavier]).unwrap();
    let shown = &app.view().changes()[0];
    assert_eq!((shown.problem.as_str(), shown.lapsed), ("", false));
    assert_eq!(shown.steps[0].lines, ["Squat: 225 lb, 5 reps"]);
    app.call()
        .end_workout(EndWorkoutRequest {
            workout_id: started.id.clone(),
            ended_at_ms: NOW + 60_000,
            rating: None,
        })
        .unwrap();
    let shown = &app.view().changes()[0];
    assert!(shown.lapsed && !shown.problem.is_empty());
    let logged = app.log.len();
    assert!(!answer(&mut app, &id, true).problem.is_empty());
    assert_eq!(app.log.len(), logged);
    answer(&mut app, &id, false);
    assert_eq!(app.view().get_changes().pending, 0);
    // Their next one takes it away.
    from(&mut app, "Sam", vec![by_hand("squat", 100.0, 5)]).unwrap();
    let waiting: Vec<_> = app
        .view()
        .changes()
        .into_iter()
        .filter(|c| c.state == ChangeState::Unspecified as i32)
        .collect();
    assert_eq!(waiting.len(), 1);
    assert_ne!(waiting[0].id, id);
}

#[test]
fn a_change_to_the_workout_under_way_accepted_changes_it() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["squat", "bench_press"]);
    let ops = vec![ChangeOp::Workout {
        workout_id: started.id.clone(),
        mutations: vec![
            mutation(Mutation::RemoveExercise(RemoveExerciseRequest {
                workout_id: started.id.clone(),
                exercise: "bench_press".into(),
            })),
            mutation(Mutation::AdjustExerciseWeight(
                AdjustExerciseWeightRequest {
                    workout_id: started.id.clone(),
                    exercise: "squat".into(),
                    working_weight: 225.0,
                    target_reps: 5,
                    sets: 0,
                },
            )),
        ],
    }];
    let id = from(&mut app, "Sam", ops).unwrap();
    assert_eq!(answer(&mut app, &id, true).problem, "");
    let workout = app
        .view()
        .get_workout(GetWorkoutRequest {
            workout_id: started.id.clone(),
        })
        .unwrap();
    let squat = working(&workout.proposed_sets, "squat");
    assert!(squat.iter().all(|s| s.target_weight == 225.0));
    assert!(working(&workout.proposed_sets, "bench_press").is_empty());
}

/// Every workout change must record something; one that can't apply
/// records nothing of them all.
#[test]
fn strict_workout_changes_are_all_or_none() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["squat"]);
    let before = app.account.clone();
    let logged = app.log.len();
    let refused = app.call().apply_workout_changes(vec![
        mutation(Mutation::AdjustExerciseWeight(
            AdjustExerciseWeightRequest {
                workout_id: started.id.clone(),
                exercise: "squat".into(),
                working_weight: 225.0,
                target_reps: 5,
                sets: 0,
            },
        )),
        // No such workout.
        mutation(Mutation::RemoveExercise(RemoveExerciseRequest {
            workout_id: "none".into(),
            exercise: "squat".into(),
        })),
    ]);
    assert!(
        matches!(&refused, Err(CoreError::FailedPrecondition(m)) if m.starts_with("changes[1]")),
        "{refused:?}"
    );
    assert_eq!(app.log.len(), logged);
    assert_eq!(app.account, before);
    app.call()
        .apply_workout_changes(vec![mutation(Mutation::RemoveExercise(
            RemoveExerciseRequest {
                workout_id: started.id.clone(),
                exercise: "squat".into(),
            },
        ))])
        .unwrap();
    assert_eq!(app.log.len(), logged + 1);
}

/// Everything a person does mid-workout, sent instead: logged, undone,
/// started, noted and ended, each in words, each done on a yes.
#[test]
fn a_whole_workout_goes_by_changes() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - DAY);
    let started = start(&mut app, &["squat"]);
    let id = started.id.clone();
    let sets = working(&started.proposed_sets, "squat");
    let yes = |app: &mut App, m: Mutation| -> String {
        let change = from(app, "me", vec![to_workout(&id, m)]).unwrap();
        let line = app.view().changes()[0].steps[0].lines.join("; ");
        app.now_ms += 30_000;
        assert_eq!(answer(app, &change, true).problem, "", "{line}");
        line
    };
    let log = |set: &ProposedSet| {
        Mutation::CompleteSet(CompleteSetRequest {
            workout_id: id.clone(),
            proposed_set_id: set.id.clone(),
            actual_reps: 5,
            actual_weight: 200.0,
            completed_at_ms: 0,
        })
    };
    let start_set = Mutation::StartSet(StartSetRequest {
        workout_id: id.clone(),
        proposed_set_id: sets[0].id.clone(),
        started_at_ms: 0,
    });
    assert_eq!(yes(&mut app, start_set), "Squat set 1: Start now");
    let lifting = app.account.active_workout().unwrap().workout.clone();
    assert_eq!(lifting.lifting_started_at_ms, app.now_ms, "as they say yes");
    let sent = app.now_ms;
    assert_eq!(
        yes(&mut app, log(&sets[0])),
        "Squat set 1: Done, 200 lb × 5"
    );
    let done = app.account.active_workout().unwrap().completed_sets[0].clone();
    assert_eq!(done.ended_at_ms, sent, "done when it was logged");
    let undo = Mutation::DeleteCompletedSet(DeleteCompletedSetRequest {
        workout_id: id.clone(),
        completed_set_id: done.id,
    });
    assert_eq!(yes(&mut app, undo), "Squat set 1: Not done");
    let note = Mutation::WriteNote(WriteWorkoutNoteRequest {
        workout_id: id.clone(),
        text: "Deeper".into(),
        ..Default::default()
    });
    assert_eq!(yes(&mut app, note), "Note: Deeper");
    // An end sent before a set done since ends after it.
    let end = Mutation::EndWorkout(EndWorkoutRequest {
        workout_id: id.clone(),
        ended_at_ms: 0,
        rating: None,
    });
    let change = from(&mut app, "me", vec![to_workout(&id, end)]).unwrap();
    app.now_ms += 60_000;
    let last = app.now_ms;
    batch(&mut app, vec![mutation(log(&sets[0]))]);
    app.now_ms += 60_000;
    assert_eq!(answer(&mut app, &change, true).problem, "");
    let ended = app.account.workout(&id).unwrap().workout.ended_at_ms;
    assert_eq!(ended, last);
    assert!(app.account.active_workout().is_none());
}

/// A change whose moment has passed says so, changes nothing, and never
/// lands on another set.
#[test]
fn a_change_too_late_says_so() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - DAY);
    let started = start(&mut app, &["squat", "bench_press"]);
    let id = started.id.clone();
    let squat = working(&started.proposed_sets, "squat");
    let done = |set: &ProposedSet, reps: i32| {
        Mutation::CompleteSet(CompleteSetRequest {
            workout_id: id.clone(),
            proposed_set_id: set.id.clone(),
            actual_reps: reps,
            actual_weight: 200.0,
            completed_at_ms: 0,
        })
    };
    let plan = |set: &ProposedSet, f: &dyn Fn(&mut SetPlan)| {
        let mut plan = SetPlan {
            proposed_set_id: set.id.clone(),
            ..Default::default()
        };
        f(&mut plan);
        Mutation::PlanSets(PlanSetsRequest {
            lifts: Vec::new(),
            workout_id: id.clone(),
            sets: vec![plan],
        })
    };
    let heavier = Mutation::AdjustExerciseWeight(AdjustExerciseWeightRequest {
        workout_id: id.clone(),
        exercise: "squat".into(),
        working_weight: 225.0,
        target_reps: 5,
        sets: 0,
    });
    // Each waits on its own, as before `set_options`.
    let send = |app: &mut App, m: Mutation| {
        let mut call = app.call();
        call.set_options = false;
        call.propose_change(
            ChangeProposed {
                ops: vec![to_workout(&id, m)],
                from: "person:me".into(),
                from_name: "me".into(),
                via: "Claude".into(),
                ..Default::default()
            },
            "",
        )
        .unwrap()
    };
    let problem = |app: &App, change: &str| {
        let changes = app.view().changes();
        let c = changes.iter().find(|c| c.id == change).unwrap();
        assert_eq!(c.lapsed, !c.problem.is_empty());
        c.problem.clone()
    };
    let logged = send(&mut app, done(&squat[0], 3));
    let lighter = send(
        &mut app,
        plan(&squat[0], &|p| p.target_weight = Some(185.0)),
    );
    batch(&mut app, vec![mutation(done(&squat[0], 5))]);
    assert_eq!(problem(&app, &logged), "Squat set 1 is already done");
    assert_eq!(problem(&app, &lighter), "Squat set 1 is already done");
    let before = app.account.active_workout().unwrap().clone();
    assert!(!answer(&mut app, &logged, true).problem.is_empty());
    assert_eq!(app.account.active_workout().unwrap(), &before);

    // The rest running now, once the next set is done.
    let rest = send(&mut app, plan(&squat[0], &|p| p.rest_seconds = Some(60)));
    assert_eq!(problem(&app, &rest), "");
    app.now_ms += 60_000;
    batch(&mut app, vec![mutation(done(&squat[1], 5))]);
    assert_eq!(problem(&app, &rest), "That rest is over");

    let adjust = send(&mut app, heavier);
    app.now_ms += 60_000;
    for set in &squat[2..] {
        batch(&mut app, vec![mutation(done(set, 5))]);
    }
    assert_eq!(problem(&app, &adjust), "Squat is already done");
    let undone = app.account.active_workout().unwrap().completed_sets[0]
        .id
        .clone();
    let undo = Mutation::DeleteCompletedSet(DeleteCompletedSetRequest {
        workout_id: id.clone(),
        completed_set_id: undone,
    });
    let again = send(&mut app, undo.clone());
    batch(&mut app, vec![mutation(undo)]);
    assert_eq!(problem(&app, &again), "That set isn't done any more");
    let bench = send(
        &mut app,
        Mutation::RemoveExercise(RemoveExerciseRequest {
            workout_id: id.clone(),
            exercise: "bench_press".into(),
        }),
    );
    assert_eq!(answer(&mut app, &bench, true).problem, "");
}

/// The workout under way thrown away on a yes is that workout's own
/// event, which who they train with hears.
#[test]
fn the_workout_under_way_is_thrown_away_on_a_yes() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["squat"]);
    let op = ChangeOp::Discard {
        workout_id: started.id.clone(),
    };
    let id = from(&mut app, "me", vec![op]).unwrap();
    let logged = app.log.len();
    assert_eq!(answer(&mut app, &id, true).problem, "");
    assert_eq!(
        kinds_since(&app, logged),
        ["ChangeAnswered", "WorkoutDiscarded"]
    );
    assert!(app.account.workouts.is_empty());
    assert!(app.account.active_workout().is_none());
}

/// One change to the workout waits for each assistant: the next takes its
/// place, and an accept of the first made before the phone heard still
/// counts, whole, and takes the second back.
#[test]
fn the_next_change_takes_the_place_of_the_one_waiting() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["squat", "bench_press"]);
    let id = started.id.clone();
    let add = |lift: &str| {
        to_workout(
            &id,
            Mutation::AddExercises(AddExercisesRequest {
                workout_id: id.clone(),
                exercises: vec![lift.into()],
                lifts: Vec::new(),
            }),
        )
    };
    let first = from(&mut app, "me", vec![add("deadlift")]).unwrap();
    // One made without knowing of it is refused.
    let error = from(&mut app, "me", vec![add("barbell_row")]).unwrap_err();
    assert!(error.to_string().contains(&first), "{error}");
    let second = from_over(
        &mut app,
        "me",
        vec![add("deadlift"), add("barbell_row")],
        &first,
    )
    .unwrap();
    let waiting = |app: &App| -> Vec<String> {
        let changes = app.account.changes.iter();
        let waiting = changes.filter(|c| c.answer.is_none());
        waiting.map(|c| c.id.clone()).collect()
    };
    assert_eq!(waiting(&app), std::slice::from_ref(&second));
    let replaced = app.account.changes.iter().find(|c| c.id == first).unwrap();
    assert_eq!(replaced.replaced_by, second);
    // Someone else's waits beside it, and so does a weight.
    from(&mut app, "Sam", vec![add("overhead_press")]).unwrap();
    from(&mut app, "me", vec![by_hand("squat", 200.0, 5)]).unwrap();
    assert_eq!(waiting(&app).len(), 3);

    // Taken back by who sent it, once.
    let mut call = app.call();
    assert!(call.withdraw_change("person:Sam", &second).is_err());
    call.withdraw_change("person:me", &second).unwrap();
    let again = call.withdraw_change("person:me", &second).unwrap_err();
    assert!(again.to_string().contains("withdrawn"), "{again}");
}

/// Accepted on a phone that hadn't heard two others took its place, one
/// after the other: it counts, and the one still waiting goes.
#[test]
fn a_late_accept_counts_however_often_it_was_replaced() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let id = start(&mut app, &["squat"]).id;
    let add = |lift: &str| {
        to_workout(
            &id,
            Mutation::AddExercises(AddExercisesRequest {
                workout_id: id.clone(),
                exercises: vec![lift.into()],
                lifts: Vec::new(),
            }),
        )
    };
    let first = from(&mut app, "me", vec![add("deadlift")]).unwrap();
    let mut phone = App {
        switched: builds::this(),
        written_before: 0,
        account: app.account.clone(),
        now_ms: app.now_ms,
        log: app.log.clone(),
    };
    let heard = app.log.len();
    answer(&mut phone, &first, true);
    let second = from_over(&mut app, "me", vec![add("barbell_row")], &first).unwrap();
    let third = from_over(&mut app, "me", vec![add("leg_curl")], &second).unwrap();
    for event in &phone.log[heard..] {
        app.account.apply(event).unwrap();
        app.log.push(event.clone());
    }
    let answer = |id: &str| {
        let change = app.account.changes.iter().find(|c| c.id == id).unwrap();
        change.answer.map(|(a, _)| a)
    };
    assert_eq!(answer(&first), Some(ChangeAnswer::Accepted));
    assert_eq!(answer(&second), Some(ChangeAnswer::Withdrawn));
    assert_eq!(answer(&third), Some(ChangeAnswer::Withdrawn));
}
