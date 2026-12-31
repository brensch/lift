//! What a change says it does, a line each.

use super::*;

/// A weight change to a lift part done says what it is now and from
/// which set, and names the lift it changes.
#[test]
fn a_weight_change_mid_lift_says_from_which_set() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - 86_400_000);
    let started = start(&mut app, &["squat"]);
    let sets = working(&started.proposed_sets, "squat");
    assert!(sets.len() >= 3, "{sets:?}");
    let now = sets[0].target_weight;
    for set in &sets[..2] {
        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![mutation(Mutation::CompleteSet(CompleteSetRequest {
                    workout_id: started.id.clone(),
                    proposed_set_id: set.id.clone(),
                    actual_reps: 5,
                    actual_weight: set.target_weight,
                    completed_at_ms: NOW,
                }))],
            })
            .unwrap();
    }
    let heavier = ChangeOp::Workout {
        workout_id: started.id.clone(),
        mutations: vec![mutation(Mutation::AdjustExerciseWeight(
            AdjustExerciseWeightRequest {
                workout_id: started.id.clone(),
                exercise: "squat".into(),
                working_weight: now + 20.0,
                target_reps: 5,
                sets: 0,
            },
        ))],
    };
    from(&mut app, "Sam", vec![heavier]).unwrap();
    let step = &app.view().changes()[0].steps[0];
    assert_eq!(
        step.lines,
        [format!(
            "Squat: {} → {} lb, 5 reps from set 3",
            now,
            now + 20.0
        )]
    );
}

/// What the app's card says of a change of [`mutations`] to the
/// workout under way, sent and then declined.
fn lines_of(app: &mut App, workout_id: &str, mutations: Vec<Mutation>) -> Vec<String> {
    let op = ChangeOp::Workout {
        workout_id: workout_id.into(),
        mutations: mutations.into_iter().map(mutation).collect(),
    };
    let id = from(app, "Sam", vec![op]).unwrap();
    let lines = app.view().changes()[0].steps[0].lines.clone();
    answer(app, &id, false);
    lines
}

/// A workout of squat, bench and deadlift, each done before (so laid
/// out in full), its first squat set done at 200 lb.
fn part_done(app: &mut App) -> StartWorkoutResponse {
    for lift in ["squat", "bench_press", "deadlift"] {
        import_session(app, lift, 200.0, 5, &[5, 5, 5], NOW - DAY);
    }
    let started = start(app, &["squat", "bench_press", "deadlift"]);
    let first = working(&started.proposed_sets, "squat")[0].clone();
    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![mutation(Mutation::CompleteSet(CompleteSetRequest {
                workout_id: started.id.clone(),
                proposed_set_id: first.id,
                actual_reps: 5,
                actual_weight: 200.0,
                completed_at_ms: NOW,
            }))],
        })
        .unwrap();
    started
}

/// A weight change says the weight now and the new one, and the sets
/// and reps only where they change.
#[test]
fn a_weight_change_says_only_what_it_changes() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = part_done(&mut app);
    let id = started.id.as_str();
    let now = working(&started.proposed_sets, "bench_press")[0].target_weight;
    let mut adjusted = |weight: f32, sets: i32, reps: i32| {
        let change = Mutation::AdjustExerciseWeight(AdjustExerciseWeightRequest {
            workout_id: id.into(),
            exercise: "bench_press".into(),
            working_weight: weight,
            target_reps: reps,
            sets,
        });
        lines_of(&mut app, id, vec![change])
    };
    let name = "Bench Press";
    let heavier = now + 10.0;
    assert_eq!(
        adjusted(heavier, 0, 0),
        [format!("{name}: {now} → {heavier} lb")]
    );
    assert_eq!(
        adjusted(heavier, 0, 3),
        [format!("{name}: {now} → {heavier} lb, 3 reps")]
    );
    assert_eq!(
        adjusted(heavier, 4, 0),
        [format!("{name}: {now} → {heavier} lb, 4 sets")]
    );
    assert_eq!(
        adjusted(heavier, 4, 3),
        [format!("{name}: {now} → {heavier} lb, 4 × 3")]
    );
    assert_eq!(
        adjusted(now, 4, 3),
        [format!("{name}: 4 × 3")],
        "a weight it stays at isn't said"
    );
}

/// In the person's own unit, both weights.
#[test]
fn a_weight_change_is_said_in_kilos_to_who_lifts_in_them() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Kg);
    let started = part_done(&mut app);
    let lines = lines_of(
        &mut app,
        &started.id,
        vec![Mutation::AdjustExerciseWeight(
            AdjustExerciseWeightRequest {
                workout_id: started.id.clone(),
                exercise: "bench_press".into(),
                working_weight: 264.554_7,
                target_reps: 5,
                sets: 3,
            },
        )],
    );
    let line = lines[0].as_str();
    assert!(line.starts_with("Bench Press: "), "{line}");
    assert!(line.ends_with(" → 120 kg, 3 × 5"), "{line}");
    assert_eq!(line.matches("kg").count(), 1, "{line}");
}

/// Lifts put in, taken out, moved, joined and parted, and warm-ups
/// left out: what it's about, then what becomes of it.
#[test]
fn a_change_to_the_lifts_says_what_becomes_of_each() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = part_done(&mut app);
    let id = started.id.clone();
    let keys = |names: &[&str]| names.iter().map(|n| n.to_string()).collect::<Vec<_>>();
    let warmup = started
        .proposed_sets
        .iter()
        .find(|s| s.exercise == "deadlift" && s.warmup)
        .unwrap()
        .id
        .clone();
    let group = |names: &[&str]| {
        Mutation::GroupExercises(GroupExercisesRequest {
            workout_id: id.clone(),
            exercises: keys(names),
            rest_seconds: 60,
        })
    };
    let cases: Vec<(Mutation, &[&str])> = vec![
        (
            Mutation::AddExercises(AddExercisesRequest {
                workout_id: id.clone(),
                exercises: keys(&["overhead_press", "barbell_row"]),
                lifts: Vec::new(),
            }),
            &[
                "Overhead Press: Added, finds your weight first, then 3 × 5",
                "Barbell Row: Added, finds your weight first, then 3 × 5",
            ],
        ),
        (
            Mutation::RemoveExercise(RemoveExerciseRequest {
                workout_id: id.clone(),
                exercise: "bench_press".into(),
            }),
            &["Bench Press: Removed"],
        ),
        (
            Mutation::ReorderExercises(ReorderExercisesRequest {
                workout_id: id.clone(),
                exercises: keys(&["deadlift", "bench_press"]),
            }),
            &["Order: Deadlift, Bench Press"],
        ),
        (
            group(&["bench_press", "deadlift"]),
            &["Superset: Bench Press + Deadlift, 15 s between, 60 s after each round"],
        ),
        (
            group(&["squat", "bench_press", "deadlift"]),
            &["Circuit: Squat + Bench Press + Deadlift, 15 s between, 60 s after each round"],
        ),
        (
            Mutation::SkipWarmups(SkipWarmupsRequest {
                workout_id: id.clone(),
                exercise: "deadlift".into(),
                proposed_set_id: String::new(),
            }),
            &["Deadlift: No warm-ups"],
        ),
        (
            Mutation::SkipWarmups(SkipWarmupsRequest {
                workout_id: id.clone(),
                exercise: "deadlift".into(),
                proposed_set_id: warmup,
            }),
            &["Deadlift warm-up: Skip"],
        ),
    ];
    for (change, said) in cases {
        assert_eq!(lines_of(&mut app, &id, vec![change]), said);
    }
    // Parted once joined.
    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![mutation(group(&["bench_press", "deadlift"]))],
        })
        .unwrap();
    let parted = Mutation::UngroupExercises(UngroupExercisesRequest {
        workout_id: id.clone(),
        exercises: keys(&["bench_press", "deadlift"]),
    });
    assert_eq!(
        lines_of(&mut app, &id, vec![parted]),
        ["Ungroup: Bench Press, Deadlift"]
    );
}

/// One set changed is named by its lift and number, with each thing
/// that changes about it.
#[test]
fn a_change_to_one_set_names_it_and_all_that_changes() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = part_done(&mut app);
    let id = started.id.clone();
    let second = working(&started.proposed_sets, "squat")[1].id.clone();
    let bare = SetPlan {
        proposed_set_id: second,
        ..Default::default()
    };
    let cases = [
        (
            SetPlan {
                target_weight: Some(185.0),
                target_reps: Some(8),
                ..bare.clone()
            },
            "185 lb × 8",
        ),
        (
            SetPlan {
                target_weight: Some(185.0),
                ..bare.clone()
            },
            "185 lb",
        ),
        (
            SetPlan {
                target_reps: Some(9),
                ..bare.clone()
            },
            "9 reps",
        ),
        (
            SetPlan {
                rest_seconds: Some(90),
                amrap: Some(true),
                tempo: Some("3-1-1".into()),
                ..bare.clone()
            },
            "rest 90 s, as many as you can, tempo 3-1-1",
        ),
        (
            SetPlan {
                target_reps: Some(7),
                amrap: Some(false),
                ..bare.clone()
            },
            "7 reps, a plain set",
        ),
        (
            SetPlan {
                skipped: Some(true),
                ..bare.clone()
            },
            "skipped",
        ),
        (
            SetPlan {
                cancelled: Some(true),
                ..bare.clone()
            },
            "taken out",
        ),
    ];
    let plan = |set: SetPlan| {
        Mutation::PlanSets(PlanSetsRequest {
            lifts: Vec::new(),
            workout_id: id.clone(),
            sets: vec![set],
        })
    };
    for (set, said) in cases {
        assert_eq!(
            lines_of(&mut app, &id, vec![plan(set)]),
            [format!("Squat set 2: {said}")]
        );
    }
    // Put back once skipped.
    let skipped = |skipped: bool| SetPlan {
        skipped: Some(skipped),
        ..bare.clone()
    };
    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![mutation(plan(skipped(true)))],
        })
        .unwrap();
    assert_eq!(
        lines_of(&mut app, &id, vec![plan(skipped(false))]),
        ["Squat set 2: put back"]
    );
}

/// A done set corrected says which, and several things at once are a
/// line each, in the order they were sent.
#[test]
fn a_done_set_corrected_and_several_changes_at_once() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = part_done(&mut app);
    let id = started.id.clone();
    let done = app.account.workout(&id).unwrap().completed_sets[0]
        .id
        .clone();
    let corrected = Mutation::EditCompletedSet(EditCompletedSetRequest {
        workout_id: id.clone(),
        completed_set_id: done,
        actual_reps: 4,
        actual_weight: 195.0,
    });
    let removed = Mutation::RemoveExercise(RemoveExerciseRequest {
        workout_id: id.clone(),
        exercise: "bench_press".into(),
    });
    assert_eq!(
        lines_of(&mut app, &id, vec![corrected, removed]),
        [
            "Squat set 1: Corrected to 195 lb × 4",
            "Bench Press: Removed"
        ]
    );
}

#[test]
fn a_change_says_what_it_does() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let mut program = renamed(&app, "Sam's plan");
    program.transition_seconds = 45;
    from(
        &mut app,
        "Sam",
        vec![
            by_hand("squat", 225.0, 5),
            ChangeOp::BodyWeight {
                weight_kg: 80.0,
                measured_at_ms: 0,
            },
            ChangeOp::SetProgram {
                program: ProgramRef::new(program),
                edits: Vec::new(),
                note: String::new(),
            },
        ],
    )
    .unwrap();
    let shown = &app.view().changes()[0];
    assert_eq!(
        (
            shown.from_name.as_str(),
            shown.via.as_str(),
            shown.program_moved
        ),
        ("Sam", "Claude", false)
    );
    assert_eq!(shown.steps[0].lines, ["Squat: 225 lb × 5 next"]);
    assert_eq!(shown.steps[1].lines, ["Body weight: 176.4 lb"]);
    assert_eq!(shown.steps[1].measured_at_ms, NOW, "filled in when sent");
    let diff = shown.steps[2].diff.as_ref().unwrap();
    assert!(diff
        .numbers
        .iter()
        .any(|n| n.path == "transition_seconds" && n.after == 45.0));
    // The programme moved since: the app says so first.
    let program_json = renamed(&app, "Mine").to_json();
    app.call()
        .set_program(SetProgramRequest {
            program_json,
            ..Default::default()
        })
        .unwrap();
    assert!(app.view().changes()[0].program_moved);
}

/// A longer rest for the whole programme is one number, not every lift
/// listed again unchanged; a lift's own rest lists that lift.
#[test]
fn a_rest_for_every_lift_is_said_once() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let diff = |app: &mut App, who: &str, edits| {
        let op = edited(app, edits);
        let id = from(app, who, vec![op]).unwrap();
        let shown = app.view().changes().into_iter().find(|c| c.id == id);
        shown.unwrap().steps[0].diff.clone().unwrap()
    };
    let all = diff(
        &mut app,
        "Sam",
        json!([{ "set": "defaults.rest_seconds", "value": 150 }]),
    );
    assert!(
        all.lifts.is_empty(),
        "no lift's rule moved: {:?}",
        all.lifts
    );
    assert!(all
        .numbers
        .iter()
        .any(|n| n.path == "defaults.rest_seconds"));
    let one = diff(
        &mut app,
        "Alex",
        json!([{ "set": "exercises[squat].settings.rest_seconds", "value": 240 }]),
    );
    let lifts: Vec<_> = one.lifts.iter().map(|l| l.exercise.as_str()).collect();
    assert_eq!(lifts, ["squat"]);
}

/// Phases are said, a line each; a change the rest of the words leave out
/// still says something moves.
#[test]
fn a_programme_change_says_its_phases() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let lines = |app: &mut App, edits: serde_json::Value, yes: bool| {
        let op = edited(app, edits);
        let id = from(app, "Sam", vec![op]).unwrap();
        let shown = app.view().changes().into_iter().find(|c| c.id == id);
        answer(app, &id, yes);
        shown.unwrap().steps[0].lines.clone()
    };
    let added = json!([
        { "set": "phases[strength]", "value": { "name": "Strength", "weeks": 3, "settings": { "sets": 5 } } },
        { "set": "phases[deload]", "value": { "name": "Deload", "weeks": 1, "scale": 0.6 } }
    ]);
    assert_eq!(
        lines(&mut app, added, true),
        [
            "Strength phase: 3 weeks, its own settings",
            "Deload phase: 1 week, weights at 60%"
        ]
    );
    assert_eq!(
        lines(&mut app, json!([{ "remove": "phases[deload]" }]), false),
        ["Deload phase: Removed"]
    );
    assert_eq!(
        lines(
            &mut app,
            json!([{ "set": "notes", "value": "Slower" }]),
            false
        ),
        ["Programme: Other details changed"]
    );
    // A lift in no workout is named all the same.
    let curls = json!([
        { "set": "exercises[hammer_curl].settings.reps", "value": 12 },
        { "set": "exercises[squat].form", "value": "Chest up." }
    ]);
    let small = app.account.program.small();
    let curls = lines(&mut app, curls, false);
    if small {
        // What an exercise is changes as a step of its own.
        assert_eq!(curls, ["Hammer Curl: 3 × 12"]);
        return;
    }
    assert_eq!(curls.len(), 2, "{curls:?}");
    assert!(
        curls
            .iter()
            .any(|l| l.starts_with("Hammer Curl: ") && l.contains("12")),
        "{curls:?}"
    );
    assert!(
        curls.contains(&"Squat: its form cues".to_string()),
        "{curls:?}"
    );
}

/// Several changes to one lift are said as what they come to; one added and
/// taken out again isn't said at all.
#[test]
fn changes_on_changes_are_said_as_they_end_up() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = part_done(&mut app);
    let id = started.id.clone();
    let add = |lift: &str, sets, reps| {
        Mutation::AddExercises(AddExercisesRequest {
            workout_id: id.clone(),
            exercises: vec![lift.into()],
            lifts: vec![LiftPlan {
                exercise: lift.into(),
                sets: Some(sets),
                reps: Some(reps),
                ..Default::default()
            }],
        })
    };
    let remove = |lift: &str| {
        Mutation::RemoveExercise(RemoveExerciseRequest {
            workout_id: id.clone(),
            exercise: lift.into(),
        })
    };
    let adjust = |lift: &str, weight, sets| {
        Mutation::AdjustExerciseWeight(AdjustExerciseWeightRequest {
            workout_id: id.clone(),
            exercise: lift.into(),
            working_weight: weight,
            target_reps: 0,
            sets,
        })
    };
    let amrap = |set: &str| {
        Mutation::PlanSets(PlanSetsRequest {
            workout_id: id.clone(),
            sets: vec![SetPlan {
                proposed_set_id: set.into(),
                amrap: Some(true),
                ..Default::default()
            }],
            lifts: Vec::new(),
        })
    };
    let group = Mutation::GroupExercises(GroupExercisesRequest {
        workout_id: id.clone(),
        exercises: vec!["deadlift".into(), "push_up".into()],
        ..Default::default()
    });
    let mut said = |changes| lines_of(&mut app, &id, changes);
    assert_eq!(
        said(vec![add("push_up", 3, 10), amrap("new.0.w2")]),
        ["Push-Up: Added, 2 × 10, 1 × 10+"]
    );
    assert_eq!(
        said(vec![
            add("plank", 2, 20),
            add("push_up", 3, 10),
            group,
            remove("push_up")
        ]),
        ["Plank: Added, 2 × 20 s"]
    );
    assert_eq!(
        said(vec![
            adjust("bench_press", 150.0, 3),
            adjust("bench_press", 150.0, 4)
        ]),
        ["Bench Press: 200 → 150 lb, 4 × 6"]
    );
    // Added, then swapped for another: they never had the first.
    let order = Mutation::ReorderExercises(ReorderExercisesRequest {
        workout_id: id.clone(),
        exercises: ["squat", "bench_press", "deadlift", "plank", "push_up"]
            .map(String::from)
            .to_vec(),
    });
    assert_eq!(
        said(vec![
            add("plank", 2, 20),
            add("push_up", 3, 10),
            order,
            remove("plank")
        ]),
        ["Push-Up: Added, 3 × 10"]
    );
    assert_eq!(
        said(vec![adjust("deadlift", 150.0, 3), remove("deadlift")]),
        ["Deadlift: Removed"]
    );
}

/// A lift's own sets and rest, while a phase that sets them runs, change
/// no workout to come: it says so, and which phase.
#[test]
fn a_change_a_phase_wins_over_says_so() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let rest = |app: &App| {
        let lift = app.account.program.workouts[0].exercises[0].clone();
        json!([{ "set": format!("exercises[{lift}].settings.rest_seconds"), "value": 47 }])
    };
    let told = |app: &mut App, edits: serde_json::Value| {
        let op = edited(app, edits);
        let id = from(app, "Sam", vec![op]).unwrap();
        let shown = app.view().changes().into_iter().find(|c| c.id == id);
        let shown = shown.unwrap();
        answer(app, &id, false);
        (shown.nothing_new, shown.held_by_phase)
    };
    let edits = rest(&app);
    assert_eq!(told(&mut app, edits.clone()), (false, String::new()));
    let phased = schlift_core::program::edit::apply(
        &app.account.program,
        json!([{ "set": "phases", "value": [{ "id": "block", "name": "Strength block",
            "weeks": 4, "settings": { "rest_seconds": 120 } }] }])
        .as_array()
        .unwrap(),
    )
    .unwrap();
    app.call()
        .set_program(SetProgramRequest {
            program_json: phased.to_string(),
            ..Default::default()
        })
        .unwrap();
    assert_eq!(told(&mut app, edits), (true, "Strength block".into()));
    // The phase's own setting tells; so does how much a lift goes up by,
    // before any number moves.
    let phase = json!([{ "set": "phases[block].settings.rest_seconds", "value": 47 }]);
    assert!(!told(&mut app, phase).0);
    let note = json!([{ "set": "notes", "value": "Four weeks" }]);
    assert_eq!(told(&mut app, note), (true, String::new()));
}

/// The whole change laid out: the lift whose rule moves, before and
/// after, and a new workout in the week.
#[test]
fn a_programme_change_is_laid_out() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - 2 * DAY);
    let op = edited(
        &app,
        json!([
            { "set": "exercises[squat].settings", "value": {
                "sets": 3, "reps": 5, "progression": { "kind": "linear", "increment_lb": 5.0,
                "deload_after_fails": 3, "deload_factor": 0.9 } } },
            { "set": "workouts[arms]", "value": {
                "name": "Arms", "exercises": ["barbell_curl", "skull_crusher"] } }
        ]),
    );
    from(&mut app, "Sam", vec![op]).unwrap();
    let diff = app.view().changes()[0].steps[0].diff.clone().unwrap();
    let squat = diff.lifts.iter().find(|l| l.exercise == "squat").unwrap();
    assert_eq!(squat.after.as_ref().unwrap().kind, "linear");
    assert_ne!(squat.before.as_ref().unwrap().kind, "linear");
    assert!(diff
        .lifts
        .iter()
        .all(|l| l.exercise == "squat" || l.before.is_none()));
    assert!(diff.rotation_after.contains(&"Arms".to_string()));
    assert!(!diff.rotation_before.contains(&"Arms".to_string()));
}
