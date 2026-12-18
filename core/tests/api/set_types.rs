//! Every set type end to end (docs/plans/set-types.md): a program's scheme
//! lays out the sets, a workout's groups alternate them, and what's done
//! feeds back as each kind should.

use super::*;
use schlift_core::program::{GroupDef, Measure, Program, WorkoutDef};

fn current(app: &App) -> Program {
    (*app.account.program).clone()
}

fn set_program(app: &mut App, program: &Program) {
    let set = app
        .call()
        .set_program(SetProgramRequest {
            program_json: program.to_json(),
            note: "set types".into(),
            author: "test".into(),
            ..Default::default()
        })
        .unwrap();
    let errors: Vec<_> = set.problems.iter().filter(|p| p.error).collect();
    assert!(errors.is_empty(), "{errors:?}");
}

/// An onboarded account whose `lifts` each have a finished session, so
/// they're planned from a max rather than ramped.
fn trained(lifts: &[(&str, f32)]) -> App {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    for (lift, weight) in lifts {
        import_session(&mut app, lift, *weight, 5, &[5, 5, 5], NOW - 2 * DAY);
    }
    app
}

fn scheme_on(app: &mut App, lift: &str, scheme: &str) {
    let mut p = current(app);
    for e in p.exercises.iter_mut().filter(|e| e.key == lift) {
        e.settings.scheme = Some(scheme.into());
    }
    set_program(app, &p);
}

fn role(s: &ProposedSet) -> SetRole {
    SetRole::try_from(s.role).unwrap()
}

#[test]
fn a_top_set_then_back_offs_at_their_share() {
    let mut app = trained(&[("squat", 200.0)]);
    scheme_on(&mut app, "squat", "top_backoff");
    let started = start(&mut app, &["squat"]);
    let sets = working(&started.proposed_sets, "squat");
    let d = decision(&started, "squat");
    assert_eq!(d.scheme, "top_backoff");
    assert_eq!(d.sets as usize, sets.len(), "every set is a main set");
    assert_eq!(role(&sets[0]), SetRole::Top);
    let top = sets[0].target_weight;
    assert_eq!(top, d.weight);
    for back in &sets[1..] {
        assert_eq!(role(back), SetRole::Backoff);
        assert_eq!(back.target_reps, 8);
        assert!((back.fraction - 0.85).abs() < 1e-6);
        assert!(
            back.target_weight < top && back.target_weight % 5.0 == 0.0,
            "{back:?}"
        );
    }
}

/// Squat on a scheme whose working sets say what a miss does.
fn on_miss(on_miss: serde_json::Value) -> App {
    let mut app = trained(&[("squat", 200.0)]);
    let mut doc = serde_json::to_value(current(&app)).unwrap();
    doc["schemes"]["careful"] = serde_json::json!({ "steps": [
        { "role": "working", "count": "rest", "on_miss": on_miss }
    ]});
    set_program(&mut app, &Program::parse(&doc.to_string()).unwrap());
    scheme_on(&mut app, "squat", "careful");
    app
}

fn edit(set: &CompletedSet, reps: i32) -> WorkoutMutation {
    mutation(Mutation::EditCompletedSet(EditCompletedSetRequest {
        workout_id: set.workout_id.clone(),
        completed_set_id: set.id.clone(),
        actual_reps: reps,
        actual_weight: set.actual_weight,
    }))
}

/// A miss on a set that says so rests longer and lightens the sets
/// still to do; put back to every rep, they're as they were.
#[test]
fn a_miss_rests_longer_and_lightens_what_is_left_until_it_is_put_back() {
    let mut app = on_miss(serde_json::json!({ "rest_seconds": 240, "fraction": 0.9 }));
    let started = start(&mut app, &["squat"]);
    let sets = working(&started.proposed_sets, "squat");
    assert!(sets.len() >= 3);
    let planned = sets[1].target_weight;
    let at = NOW + 60_000;
    let state = batch(
        &mut app,
        vec![complete_set(&sets[0], 3, sets[0].target_weight, at)],
    )
    .workout_state
    .unwrap();
    let done = state.completed_sets[0].clone();
    assert_eq!(done.rest_until_ms, at + 240_000, "the miss's rest");
    let later = working(&state.proposed_sets, "squat");
    assert!(later[1].target_weight < planned, "lighter: {later:?}");
    assert!(later[1].target_weight >= planned * 0.85);
    assert!(later[1..].iter().all(|s| s.miss_from == sets[0].id));

    let state = batch(&mut app, vec![edit(&done, sets[0].target_reps)])
        .workout_state
        .unwrap();
    let back = working(&state.proposed_sets, "squat");
    assert_eq!(back[1].target_weight, planned, "put back: as planned");
    assert!(back.iter().all(|s| s.miss_from.is_empty()));
    assert_ne!(state.completed_sets[0].rest_until_ms, at + 240_000);
}

/// Marked a miss a minute after it was done, the rest still runs from
/// when the set ended: a minute of the miss's rest is already gone.
#[test]
fn a_miss_marked_later_rests_from_the_end_of_the_set() {
    let mut app = on_miss(serde_json::json!({ "rest_seconds": 300 }));
    let started = start(&mut app, &["squat"]);
    let sets = working(&started.proposed_sets, "squat");
    let ended = app.now_ms + 60_000;
    let state = batch(
        &mut app,
        vec![complete_set(
            &sets[0],
            sets[0].target_reps,
            sets[0].target_weight,
            ended,
        )],
    )
    .workout_state
    .unwrap();
    let done = state.completed_sets[0].clone();
    app.now_ms = ended + 60_000;
    let state = batch(&mut app, vec![edit(&done, sets[0].target_reps - 1)])
        .workout_state
        .unwrap();
    assert_eq!(state.completed_sets[0].rest_until_ms, ended + 300_000);
    let snap = state.state_snapshot.unwrap();
    assert_eq!(snap.rest_until_ms, ended + 300_000, "4:00 left, not 5:00");
}

/// A miss rest under the set's usual one never shortens it.
#[test]
fn a_miss_rest_never_shortens_the_usual_rest() {
    let mut app = on_miss(serde_json::json!({ "rest_seconds": 30 }));
    let started = start(&mut app, &["squat"]);
    let sets = working(&started.proposed_sets, "squat");
    let at = NOW + 60_000;
    let state = batch(
        &mut app,
        vec![complete_set(&sets[0], 3, sets[0].target_weight, at)],
    )
    .workout_state
    .unwrap();
    assert_eq!(
        state.completed_sets[0].rest_until_ms,
        at + sets[0].rest_seconds as i64 * 1000,
        "the usual rest, not 30 s"
    );
}

/// Stop drops the lift's sets still to do; the miss undone brings them
/// back.
#[test]
fn a_miss_that_stops_drops_the_rest_until_undone() {
    let mut app = on_miss(serde_json::json!({ "stop": true }));
    let started = start(&mut app, &["squat"]);
    let sets = working(&started.proposed_sets, "squat");
    let state = batch(
        &mut app,
        vec![complete_set(
            &sets[0],
            2,
            sets[0].target_weight,
            NOW + 60_000,
        )],
    )
    .workout_state
    .unwrap();
    assert_eq!(
        working(&state.proposed_sets, "squat").len(),
        1,
        "the rest dropped"
    );
    let done = state.completed_sets[0].clone();
    let state = batch(
        &mut app,
        vec![mutation(Mutation::DeleteCompletedSet(
            DeleteCompletedSetRequest {
                workout_id: done.workout_id.clone(),
                completed_set_id: done.id.clone(),
            },
        ))],
    )
    .workout_state
    .unwrap();
    assert_eq!(working(&state.proposed_sets, "squat").len(), sets.len());
}

#[test]
fn an_on_miss_must_say_one_thing_that_fits() {
    let app = trained(&[("squat", 200.0)]);
    for bad in [
        serde_json::json!({}),
        serde_json::json!({ "stop": true, "fraction": 0.9 }),
        serde_json::json!({ "fraction": 1.2 }),
    ] {
        let mut doc = serde_json::to_value(current(&app)).unwrap();
        doc["schemes"]["careful"] = serde_json::json!({ "steps": [
            { "role": "working", "count": "rest", "on_miss": bad }
        ]});
        let (_, problems) = schlift_core::program::validate(&doc.to_string());
        assert!(
            problems
                .iter()
                .any(|p| p.error && p.path.contains("on_miss")),
            "{bad}: {problems:?}"
        );
    }
}

/// Drops chain off the set before them with no rest between; minis
/// follow a short pause; after the last, the lift's usual rest.
#[test]
fn drops_chain_and_minis_pause() {
    let mut app = trained(&[("bench_press", 150.0), ("lateral_raise", 20.0)]);
    scheme_on(&mut app, "bench_press", "drop_finish");
    scheme_on(&mut app, "lateral_raise", "myo");
    let started = start(&mut app, &["bench_press", "lateral_raise"]);
    let bench = working(&started.proposed_sets, "bench_press");
    let drops: Vec<_> = bench.iter().filter(|s| role(s) == SetRole::Drop).collect();
    assert_eq!(drops.len(), 2);
    let last_main = bench
        .iter()
        .rev()
        .find(|s| role(s) == SetRole::Unspecified)
        .unwrap();
    assert_eq!(last_main.rest_seconds, 0, "straight into the drop");
    assert!((drops[0].fraction - 0.8).abs() < 1e-6 && (drops[1].fraction - 0.64).abs() < 1e-6);
    assert!(drops[0].target_weight < last_main.target_weight);
    assert!(drops[1].target_weight < drops[0].target_weight);
    let class_rest = decision(&started, "bench_press").rest_seconds;
    assert_eq!(drops[1].rest_seconds, class_rest);

    let raise = working(&started.proposed_sets, "lateral_raise");
    assert_eq!(role(&raise[0]), SetRole::Unspecified);
    assert_eq!(
        raise[0].rest_seconds, 15,
        "a short pause before the first mini"
    );
    let minis: Vec<_> = raise.iter().filter(|s| role(s) == SetRole::Mini).collect();
    assert_eq!(minis.len(), 4);
    assert!(minis.iter().all(|m| m.target_reps == 4));
}

/// A superset alternates its two lifts round by round, rests the short
/// transition between them and its own rest after a round, and isn't
/// over until both are.
#[test]
fn a_superset_alternates() {
    let mut app = trained(&[("bench_press", 150.0), ("barbell_row", 135.0)]);
    let mut p = current(&app);
    p.workouts.push(WorkoutDef {
        id: "ss".into(),
        name: "Superset".into(),
        exercises: vec!["bench_press".into(), "barbell_row".into()],
        rotation: true,
        notes: String::new(),
        groups: vec![GroupDef {
            exercises: vec!["bench_press".into(), "barbell_row".into()],
            rest_seconds: Some(90),
        }],
        lifts: Default::default(),
    });
    set_program(&mut app, &p);
    let started = app
        .call()
        .start_workout(StartWorkoutRequest {
            template_id: "ss".into(),
            ..Default::default()
        })
        .unwrap();
    let order: Vec<&ProposedSet> = started
        .proposed_sets
        .iter()
        .filter(|s| !s.warmup && !s.calibration)
        .collect();
    let lifts: Vec<&str> = order.iter().map(|s| s.exercise.as_str()).collect();
    assert!(lifts.len() >= 4, "{lifts:?}");
    for (i, lift) in lifts.iter().enumerate() {
        assert_eq!(
            *lift,
            if i % 2 == 0 {
                "bench_press"
            } else {
                "barbell_row"
            },
            "{lifts:?}"
        );
    }
    assert!(order.iter().all(|s| s.group == "g1"));
    assert!(order
        .iter()
        .filter(|s| s.exercise == "bench_press")
        .all(|s| s.rest_seconds == 15));
    assert!(order
        .iter()
        .filter(|s| s.exercise == "barbell_row")
        .all(|s| s.rest_seconds == 90));
    // Warmups lead, ahead of the first round.
    let first_working = started
        .proposed_sets
        .iter()
        .position(|s| !s.warmup)
        .unwrap();
    assert!(started.proposed_sets[..first_working]
        .iter()
        .all(|s| s.warmup));

    // Bench's last set with a row still to go rests the transition, not
    // the end-of-lift rest.
    let mut t = NOW;
    let n = order.len();
    let mut done = Vec::new();
    for set in &order[..n - 2] {
        done.push(complete_set(set, set.target_reps, set.target_weight, t));
        t += 60_000;
    }
    let bench_last = order[n - 2];
    done.push(complete_set(
        bench_last,
        bench_last.target_reps,
        bench_last.target_weight,
        t,
    ));
    batch(&mut app, done);
    let record = app.account.workout(&started.id).unwrap();
    let last = record
        .completed_sets
        .iter()
        .find(|c| c.proposed_set_id == bench_last.id)
        .unwrap();
    assert_eq!(last.rest_until_ms, t + 15_000);
}

/// EMOM: each set starts its interval after the last one started.
#[test]
fn emom_rests_until_the_next_start() {
    let mut app = trained(&[("squat", 200.0)]);
    scheme_on(&mut app, "squat", "emom");
    let started = start(&mut app, &["squat"]);
    let sets = working(&started.proposed_sets, "squat");
    assert!(sets.iter().all(|s| s.every_seconds == 60));
    batch(
        &mut app,
        vec![mutation(Mutation::StartSet(StartSetRequest {
            workout_id: started.id.clone(),
            proposed_set_id: sets[0].id.clone(),
            started_at_ms: NOW,
        }))],
    );
    batch(
        &mut app,
        vec![complete_set(
            &sets[0],
            sets[0].target_reps,
            sets[0].target_weight,
            NOW + 20_000,
        )],
    );
    let record = app.account.workout(&started.id).unwrap();
    assert_eq!(record.completed_sets[0].rest_until_ms, NOW + 60_000);
}

/// A lift with effort targets asks once, after its last set with one;
/// the answer is kept; a set without one never asks.
#[test]
fn an_effort_target_asks_once() {
    let mut app = trained(&[("squat", 200.0)]);
    let mut p = current(&app);
    p.schemes.get_mut("top_backoff").unwrap().steps[1].rir = Some(2);
    for e in p.exercises.iter_mut().filter(|e| e.key == "squat") {
        e.settings.scheme = Some("top_backoff".into());
    }
    set_program(&mut app, &p);
    let started = start(&mut app, &["squat"]);
    let sets = working(&started.proposed_sets, "squat");
    assert_eq!(sets[0].target_rir, None);
    assert_eq!(sets[1].target_rir, Some(2));
    let response = batch(
        &mut app,
        vec![complete_set(&sets[0], 5, sets[0].target_weight, NOW)],
    );
    let open = response
        .workout_state
        .as_ref()
        .map(|w| w.effort_question_set_id.clone());
    assert_eq!(open.as_deref(), Some(""), "the top set has no target");
    // Back-offs before the last don't ask.
    let mut t = NOW + 200_000;
    for set in &sets[1..sets.len() - 1] {
        let response = batch(&mut app, vec![complete_set(set, 8, set.target_weight, t)]);
        assert_eq!(
            response
                .workout_state
                .as_ref()
                .map(|w| w.effort_question_set_id.as_str()),
            Some(""),
            "only the lift's last set with a target asks"
        );
        t += 200_000;
    }
    let last = sets.last().unwrap().clone();
    let response = batch(
        &mut app,
        vec![complete_set(&last, 8, last.target_weight, t)],
    );
    assert_eq!(
        response
            .workout_state
            .as_ref()
            .map(|w| w.effort_question_set_id.clone()),
        Some(last.id.clone())
    );
    let answer = |id: &str| {
        mutation(Mutation::AnswerEffort(AnswerEffortRequest {
            workout_id: started.id.clone(),
            proposed_set_id: id.to_string(),
            reps_left: RepsLeft::TwoToFour as i32,
        }))
    };
    batch(&mut app, vec![answer(&sets[0].id)]);
    let record = app.account.workout(&started.id).unwrap();
    assert!(
        record.completed_sets.iter().all(|c| c.reps_left == 0),
        "not its question"
    );
    let response = batch(&mut app, vec![answer(&last.id)]);
    assert_eq!(
        response
            .workout_state
            .as_ref()
            .map(|w| w.effort_question_set_id.as_str()),
        Some("")
    );
    let record = app.account.workout(&started.id).unwrap();
    let kept = record
        .completed_sets
        .iter()
        .find(|c| c.proposed_set_id == last.id)
        .unwrap();
    assert_eq!(kept.reps_left, RepsLeft::TwoToFour as i32);
}

/// A new working weight moves each set to its own share of it.
#[test]
fn a_new_weight_keeps_each_share() {
    let mut app = trained(&[("squat", 200.0)]);
    scheme_on(&mut app, "squat", "top_backoff");
    let started = start(&mut app, &["squat"]);
    batch(
        &mut app,
        vec![mutation(Mutation::AdjustExerciseWeight(
            AdjustExerciseWeightRequest {
                workout_id: started.id.clone(),
                exercise: "squat".into(),
                working_weight: 300.0,
                ..Default::default()
            },
        ))],
    );
    let record = app.account.workout(&started.id).unwrap();
    let sets = working(&record.proposed_sets, "squat");
    assert_eq!(sets[0].target_weight, 300.0);
    assert!(
        sets[1..].iter().all(|s| s.target_weight == 255.0),
        "{sets:?}"
    );
}

/// A lift counted in seconds, on each side, with a tempo: every set
/// says so.
#[test]
fn a_timed_lift_says_what_it_counts() {
    let mut app = trained(&[]);
    let mut p = current(&app);
    for e in p.exercises.iter_mut().filter(|e| e.key == "plank") {
        e.measure = Measure::Seconds;
        e.per_side = true;
        e.tempo = "hold".into();
    }
    set_program(&mut app, &p);
    let started = start(&mut app, &["plank"]);
    let d = decision(&started, "plank");
    assert_eq!(d.measure, schlift_core::pb::Measure::Seconds as i32);
    for set in started
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == "plank")
    {
        assert_eq!(set.measure, schlift_core::pb::Measure::Seconds as i32);
        assert!(set.per_side && set.tempo == "hold");
    }
}

/// Drops don't judge the session: a drop with one rep still leaves a
/// session where every main set was hit, and they count half a set
/// toward the week.
#[test]
fn drops_count_half_and_judge_nothing() {
    let mut app = trained(&[("bench_press", 150.0)]);
    scheme_on(&mut app, "bench_press", "drop_finish");
    let before = home(&mut app)
        .volume
        .iter()
        .find(|v| v.key == "chest")
        .map_or(0.0, |v| v.completed_sets_7d);
    let started = start(&mut app, &["bench_press"]);
    let mains = working(&started.proposed_sets, "bench_press")
        .iter()
        .filter(|s| role(s) == SetRole::Unspecified)
        .count() as f32;
    finish(
        &mut app,
        &started,
        |s| {
            if role(s) == SetRole::Drop {
                1
            } else {
                s.target_reps
            }
        },
        NOW,
    );
    let after = home(&mut app)
        .volume
        .iter()
        .find(|v| v.key == "chest")
        .map_or(0.0, |v| v.completed_sets_7d);
    assert!(
        (after - before - (mains + 2.0 * 0.5)).abs() < 1e-3,
        "{before} → {after}"
    );
    let record = app.account.workout(&started.id).unwrap();
    let outcome = &schlift_core::exercise_progress::session_outcomes(record)["bench_press"];
    assert!(outcome.all_hit(), "{outcome:?}");
}

/// Home's card for a workout plans it as starting it would: a superset's
/// lifts carry its group there too, so the card can join them.
#[test]
fn home_previews_a_superset_as_it_starts() {
    let mut app = trained(&[
        ("bench_press", 150.0),
        ("barbell_row", 135.0),
        ("squat", 200.0),
    ]);
    let mut p = current(&app);
    p.workouts.push(WorkoutDef {
        id: "ss".into(),
        name: "Superset".into(),
        exercises: vec!["bench_press".into(), "barbell_row".into(), "squat".into()],
        rotation: true,
        notes: String::new(),
        groups: vec![GroupDef {
            exercises: vec!["bench_press".into(), "barbell_row".into()],
            rest_seconds: Some(90),
        }],
        lifts: Default::default(),
    });
    set_program(&mut app, &p);
    let home = home(&mut app);
    let plan = home
        .template_plans
        .iter()
        .find(|t| t.template_id == "ss")
        .unwrap();
    let groups: Vec<(&str, &str)> = plan
        .plans
        .iter()
        .map(|p| {
            let d = p.decision.as_ref().unwrap();
            (d.exercise.as_str(), d.group.as_str())
        })
        .collect();
    assert_eq!(
        groups,
        [("bench_press", "g1"), ("barbell_row", "g1"), ("squat", "")]
    );
    let started = app
        .call()
        .start_workout(StartWorkoutRequest {
            template_id: "ss".into(),
            ..Default::default()
        })
        .unwrap();
    // The same groups as the workout started from it.
    for set in &started.proposed_sets {
        let shown = groups.iter().find(|(ex, _)| *ex == set.exercise).unwrap().1;
        assert_eq!(set.group, shown, "{}", set.exercise);
    }
}

/// A workout of `lifts`, in one superset with `grouped`, started.
fn started_with(app: &mut App, lifts: &[&str], grouped: bool) -> StartWorkoutResponse {
    let mut p = current(app);
    let exercises: Vec<String> = lifts.iter().map(|l| l.to_string()).collect();
    p.workouts.push(WorkoutDef {
        id: "w".into(),
        name: "W".into(),
        exercises: exercises.clone(),
        rotation: true,
        notes: String::new(),
        groups: if grouped {
            vec![GroupDef {
                exercises,
                rest_seconds: Some(90),
            }]
        } else {
            Vec::new()
        },
        lifts: Default::default(),
    });
    set_program(app, &p);
    app.call()
        .start_workout(StartWorkoutRequest {
            template_id: "w".into(),
            ..Default::default()
        })
        .unwrap()
}

/// The rest after `set`, as the workout holds it now.
fn rest_after(app: &App, workout_id: &str, set: &ProposedSet) -> i64 {
    let record = app.account.workout(workout_id).unwrap();
    record
        .completed_sets
        .iter()
        .find(|c| c.proposed_set_id == set.id)
        .unwrap()
        .rest_until_ms
}

/// A set added after what was a lift's last, during the short rest that
/// last set got: the rest is the lift's own again, to the set added.
#[test]
fn a_set_added_while_resting_after_the_last_rests_for_it() {
    let mut app = trained(&[("bench_press", 150.0)]);
    let started = started_with(&mut app, &["bench_press"], false);
    let sets = started.proposed_sets.clone();
    let mut t = NOW;
    let mut done = Vec::new();
    for set in &sets {
        done.push(complete_set(set, set.target_reps, set.target_weight, t));
        t += 60_000;
    }
    let last = sets.last().unwrap();
    let ended = t - 60_000;
    batch(&mut app, done);
    let short = app.account.program.end_of_exercise_rest_seconds;
    assert_ne!(i64::from(last.rest_seconds), short);
    assert_eq!(rest_after(&app, &started.id, last), ended + short * 1000);

    app.now_ms = ended + 5_000;
    let working = sets.iter().filter(|s| !s.warmup).count() as i32;
    batch(
        &mut app,
        vec![mutation(Mutation::AdjustExerciseWeight(
            AdjustExerciseWeightRequest {
                workout_id: started.id.clone(),
                exercise: "bench_press".into(),
                working_weight: last.target_weight,
                target_reps: 0,
                sets: working + 1,
            },
        ))],
    );
    assert_eq!(
        rest_after(&app, &started.id, last),
        ended + i64::from(last.rest_seconds) * 1000
    );
}

/// A superset split while resting between its lifts: the rest is the
/// lift's own, as if it had never been grouped.
#[test]
fn a_superset_split_while_resting_rests_the_lift_its_own() {
    let mut app = trained(&[("bench_press", 150.0), ("barbell_row", 135.0)]);
    let started = started_with(&mut app, &["bench_press", "barbell_row"], true);
    let bench = started
        .proposed_sets
        .iter()
        .find(|s| s.exercise == "bench_press" && !s.warmup)
        .unwrap()
        .clone();
    let mut done: Vec<WorkoutMutation> = started
        .proposed_sets
        .iter()
        .filter(|s| s.warmup)
        .map(|s| complete_set(s, s.target_reps, s.target_weight, NOW - 600_000))
        .collect();
    done.push(complete_set(
        &bench,
        bench.target_reps,
        bench.target_weight,
        NOW,
    ));
    batch(&mut app, done);
    assert_eq!(rest_after(&app, &started.id, &bench), NOW + 15_000);

    app.now_ms = NOW + 5_000;
    batch(
        &mut app,
        vec![mutation(Mutation::UngroupExercises(
            UngroupExercisesRequest {
                workout_id: started.id.clone(),
                exercises: vec!["bench_press".into(), "barbell_row".into()],
            },
        ))],
    );
    let own = app
        .account
        .workout(&started.id)
        .unwrap()
        .proposed_sets
        .iter()
        .find(|s| s.id == bench.id)
        .unwrap()
        .rest_seconds;
    assert!(own > 15, "{own}");
    assert_eq!(
        rest_after(&app, &started.id, &bench),
        NOW + i64::from(own) * 1000
    );
}

/// A rest that ended stays as it was, whatever the plan does after.
#[test]
fn a_rest_that_ended_is_not_moved() {
    let mut app = trained(&[("bench_press", 150.0)]);
    let started = started_with(&mut app, &["bench_press"], false);
    let sets = started.proposed_sets.clone();
    let done: Vec<WorkoutMutation> = sets
        .iter()
        .enumerate()
        .map(|(i, s)| complete_set(s, s.target_reps, s.target_weight, NOW + i as i64 * 60_000))
        .collect();
    batch(&mut app, done);
    let last = sets.last().unwrap();
    let before = rest_after(&app, &started.id, last);
    app.now_ms = before + 1;
    let working = sets.iter().filter(|s| !s.warmup).count() as i32;
    batch(
        &mut app,
        vec![mutation(Mutation::AdjustExerciseWeight(
            AdjustExerciseWeightRequest {
                workout_id: started.id.clone(),
                exercise: "bench_press".into(),
                working_weight: last.target_weight,
                target_reps: 0,
                sets: working + 1,
            },
        ))],
    );
    assert_eq!(rest_after(&app, &started.id, last), before);
}
