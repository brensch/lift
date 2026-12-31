//! The program set, checked, reset and read.

use super::*;
use schlift_core::program::{ExerciseDef, Program, Progression, Reps, Settings};

/// The account's program as a document to edit.
fn current(app: &App) -> Program {
    (*app.account.program).clone()
}

fn set(app: &mut App, program: &Program, author: &str) -> SetProgramResponse {
    app.call()
        .set_program(SetProgramRequest {
            program_json: program.to_json(),
            note: "a test".into(),
            author: author.into(),
            ..Default::default()
        })
        .unwrap()
}

fn errors(problems: &[ProgramProblem]) -> Vec<String> {
    problems
        .iter()
        .filter(|p| p.error)
        .map(|p| format!("{}: {}", p.path, p.message))
        .collect()
}

fn jefferson() -> ExerciseDef {
    let small = Program::builtin().small();
    let of = |muscles: &[(&str, f32)]| muscles.iter().map(|(m, n)| (m.to_string(), *n)).collect();
    ExerciseDef {
        builtin: false,
        trains: of(if small {
            &[("rectus_femoris", 1.0), ("gluteus_maximus", 0.5)]
        } else {
            &[]
        }),
        key: "jefferson_squat".into(),
        name: "Jefferson Squat".into(),
        short_name: "Jefferson".into(),
        equipment: schlift_core::program::EquipmentStyle::Barbell,
        held: Default::default(),
        one_dumbbell: false,
        weights: of(if small {
            &[]
        } else {
            &[("quads", 1.0), ("glutes", 0.5)]
        }),
        // Heavy: warmups, a long rest, and linear.
        settings: Settings {
            rest_seconds: Some(180),
            warmups: Some(true),
            ..linear()
        },
        description: "The bar between the legs.".into(),
        form: String::new(),
        measure: Default::default(),
        per_side: false,
        tempo: String::new(),
        unsorted: false,
        also_called: Vec::new(),
        easier: String::new(),
        harder: String::new(),
    }
}

/// Three sets of five, a step a session.
fn linear() -> Settings {
    Settings {
        sets: Some(3),
        reps: Some(Reps::One(5)),
        progression: Some(Progression::Linear {
            increment_lb: 0.0,
            deload_after_fails: 3,
            deload_factor: 0.9,
        }),
        ..Default::default()
    }
}

/// `p` with `lift` on [linear].
fn with_linear(mut p: Program, lift: &str) -> Program {
    p.change_exercise(lift, |e| {
        e.settings = linear();
    });
    p
}

/// A program set whole is the one that plans, is in the history with
/// who set it and why, and reads back through GetProgram.
#[test]
fn a_program_set_plans_and_is_kept() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let mut p = with_linear(current(&app), "squat");
    p.name = "Linear".into();
    let response = set(&mut app, &p, "mcp:test");
    assert_eq!(errors(&response.problems), Vec::<String>::new());
    let summary = response.summary.unwrap();
    assert_eq!(
        (summary.name.as_str(), summary.author.as_str()),
        ("Linear", "mcp:test")
    );
    assert_eq!(summary.note, "a test");

    let squat = plan(&app, "squat");
    assert_eq!(squat.progression_kind, "linear");
    assert_eq!(squat.sets, 3, "the lift's sets");

    let got = app.view().get_program();
    // The exercises are a list with no order of its own.
    let by_key = |mut p: Program| {
        p.exercises.edit(|list| {
            list.retain(|e| Program::builtin().exercise(&e.key) != Some(e));
            list.sort_by(|a, b| a.key.cmp(&b.key));
        });
        p
    };
    let kept = Program::parse(&got.program_json).unwrap();
    assert_eq!(by_key(kept), by_key(p.clone()));
    assert!(got.guide.contains("# Writing a Schlift program"));
    assert_eq!(got.summary.unwrap().name, "Linear");
    let version = app
        .view()
        .get_program_version(GetProgramVersionRequest { id: summary.id })
        .unwrap();
    let kept = Program::parse(&version.program_json).unwrap();
    assert_eq!(by_key(kept), by_key(p));
}

/// A draft with an error is refused and nothing is recorded: its
/// problems come back, each with its path.
#[test]
fn a_bad_program_is_refused() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let events = app.log.len();
    let mut p = current(&app);
    p.defaults.sets = 0;
    let response = set(&mut app, &p, "mcp:test");
    assert!(response.summary.is_none());
    assert!(errors(&response.problems)
        .iter()
        .any(|e| e.starts_with("defaults.sets")));
    let not_json = app
        .call()
        .set_program(SetProgramRequest {
            program_json: "{".into(),
            ..Default::default()
        })
        .unwrap();
    assert!(!errors(&not_json.problems).is_empty());
    assert_eq!(app.log.len(), events, "nothing recorded");
    let checked = app
        .view()
        .validate_program(ValidateProgramRequest {
            program_json: p.to_json(),
        })
        .unwrap();
    assert_eq!(checked.problems, response.problems);
}

/// Two workouts of one name are refused as validating it says first,
/// so a clean check means it sets.
#[test]
fn a_doubled_workout_name_is_said_before_it_is_set() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let mut p = current(&app);
    let other = p.workouts[1].name.clone();
    p.workouts[0].name = other;
    let checked = app
        .view()
        .validate_program(ValidateProgramRequest {
            program_json: p.to_json(),
        })
        .unwrap();
    assert!(
        !errors(&checked.problems).is_empty(),
        "{:?}",
        checked.problems
    );
    let response = set(&mut app, &p, "mcp:test");
    assert!(response.summary.is_none());
    assert_eq!(checked.problems, response.problems);
}

/// A program the account has history against can't drop the lifts in
/// it.
#[test]
fn a_program_keeps_the_lifts_the_account_has_done() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - DAY);
    let mut p = current(&app);
    p.exercises.edit(|list| list.retain(|e| e.key != "squat"));
    for w in &mut p.workouts {
        w.exercises.retain(|e| e != "squat");
    }
    let response = set(&mut app, &p, "mcp:test");
    if p.small() {
        // One of the app's is only as the app has it again.
        assert_eq!(errors(&response.problems), Vec::<String>::new());
        assert!(app.account.program.knows("squat"));
        return;
    }
    assert!(errors(&response.problems)
        .iter()
        .any(|e| e.contains("\"squat\" has history")));
}

/// An exercise the program adds is planned, ramped, laid out, lifted
/// and progressed like any other, and the app can list it.
#[test]
fn a_custom_exercise_trains_end_to_end() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let mut p = current(&app);
    p.exercises.push(jefferson());
    p.workouts.push(schlift_core::program::WorkoutDef {
        id: "z".into(),
        name: "Jefferson day".into(),
        exercises: vec!["jefferson_squat".into(), "pull_up".into()],
        rotation: true,
        notes: String::new(),
        groups: Vec::new(),
        lifts: Default::default(),
        settings: Default::default(),
    });
    assert_eq!(
        errors(&set(&mut app, &p, "mcp:test").problems),
        Vec::<String>::new()
    );
    let listed = app.view().list_exercises();
    let info = listed
        .exercises
        .iter()
        .find(|e| e.key == "jefferson_squat")
        .expect("listed");
    assert_eq!(info.name, "Jefferson Squat");
    assert_eq!(listed.lb.unwrap().bar, 45.0);

    // Never done: it ramps.
    let first = app
        .call()
        .start_workout(StartWorkoutRequest {
            template_id: "z".into(),
            ..Default::default()
        })
        .unwrap();
    let d = decision(&first, "jefferson_squat");
    assert!(d.calibration);
    assert_eq!((d.rep_low, d.rep_high), (5, 5));
    app.call()
        .discard_workout(DiscardWorkoutRequest {
            workout_id: first.id,
        })
        .unwrap();

    // With a session behind it: linear, five more pounds.
    import_session(&mut app, "jefferson_squat", 135.0, 5, &[5, 5, 5], NOW - DAY);
    let next = plan(&app, "jefferson_squat");
    assert_eq!((next.weight, next.reps, next.sets), (140.0, 5, 3));
    let started = app
        .call()
        .start_workout(StartWorkoutRequest {
            template_id: "z".into(),
            ..Default::default()
        })
        .unwrap();
    assert_eq!(working(&started.proposed_sets, "jefferson_squat").len(), 3);
    assert!(
        started
            .proposed_sets
            .iter()
            .any(|s| s.exercise == "jefferson_squat" && s.warmup),
        "heavy: a warmup ladder"
    );
}

/// An app edit made offline lands on a program set meanwhile instead
/// of undoing it.
#[test]
fn an_edit_rebases_onto_a_program_set_meanwhile() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let synced = app.log.clone();
    let workout = app.account.program.workouts[0].clone();
    // The phone, offline: renames a workout.
    let mut phone = Account::fold(&synced);
    let mut call = Call::new(&mut phone, NOW + 10_000, "phone");
    let mut renamed = schlift_core::api::template_of(&workout);
    renamed.name = "Mine".into();
    call.save_template(SaveTemplateRequest {
        template: Some(renamed),
    })
    .unwrap();
    let edit = call.events.clone();
    // The assistant, meanwhile: a new rule for squat.
    let mut p = with_linear(current(&app), "squat");
    p.name = "Assistant".into();
    let mut server = Account::fold(&synced);
    let mut call = Call::new(&mut server, NOW + 5_000, "assistant");
    call.set_program(SetProgramRequest {
        program_json: p.to_json(),
        author: "mcp:test".into(),
        ..Default::default()
    })
    .unwrap();
    let program = call.events.clone();
    // Placed: the assistant's program, then the phone's edit.
    let log: Vec<Event> = synced
        .iter()
        .chain(&program)
        .chain(&edit)
        .cloned()
        .collect();
    let account = Account::fold(&log);
    assert_eq!(account.program.name, "Assistant", "kept");
    assert_eq!(
        account.program.exercise("squat").unwrap().settings,
        linear()
    );
    assert_eq!(account.program.workout(&workout.id).unwrap().name, "Mine");
}

/// A workout keeps the rules it was planned under: a program set while
/// it runs changes none of its sets, here or on a partner's phone.
#[test]
fn a_workout_keeps_its_rules() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - DAY);
    let mut p = current(&app);
    p.warmups.ladder.truncate(2);
    p.warmups.rest_seconds = 45;
    set(&mut app, &p, "mcp:test");
    let started = start(&mut app, &["squat"]);
    let warmups = |sets: &[ProposedSet]| {
        sets.iter()
            .filter(|s| s.warmup)
            .map(|s| (s.target_weight, s.rest_seconds))
            .collect::<Vec<_>>()
    };
    let before = warmups(&started.proposed_sets);
    assert_eq!(before.len(), 2);
    assert_eq!(before[0].1, 45);
    // Back to the built-in rules mid-workout.
    app.call()
        .reset_program(ResetProgramRequest::default())
        .unwrap();
    let after = app
        .view()
        .get_workout(GetWorkoutRequest {
            workout_id: started.id.clone(),
        })
        .unwrap();
    assert_eq!(warmups(&after.proposed_sets), before);
    // A partner folds the same sets from the workout's events alone.
    let shared: Vec<Event> = app
        .log
        .iter()
        .filter(|e| schlift_core::session::shared_with_partners(&e.fact))
        .filter(|e| e.workout_id() == Some(started.id.as_str()))
        .cloned()
        .collect();
    let seen = schlift_core::session::partner_status(&shared, NOW - 60_000, 0, NOW).unwrap();
    assert_eq!(seen.proposed_sets, after.proposed_sets);
}

/// Back to the built-in rules: the workouts stay, and so does a lift
/// of the program's own that they or the history name.
#[test]
fn a_reset_keeps_the_workouts_and_custom_lifts() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let mut p = current(&app);
    p.exercises.push(jefferson());
    set(&mut app, &p, "mcp:test");
    import_session(&mut app, "jefferson_squat", 135.0, 5, &[5, 5, 5], NOW - DAY);
    let workouts = app.account.program.workouts.clone();
    assert!(!app.view().program_summary().builtin_rules);
    let summary = app
        .call()
        .reset_program(ResetProgramRequest::default())
        .unwrap()
        .summary
        .unwrap();
    assert_eq!(summary.author, "app");
    assert!(summary.builtin_rules, "nothing left to reset");
    let program = &app.account.program;
    assert_eq!(program.workouts, workouts);
    let kept = program.exercise("jefferson_squat").expect("kept");
    assert!(kept.settings.is_empty(), "by the built-in rules again");
    assert_eq!(
        plan(&app, "jefferson_squat").progression_kind,
        "estimated_max"
    );
}

/// With no workout saved, a forward run repeats the last workout's
/// lifts; or does the lifts asked for.
#[test]
fn a_forward_run_needs_no_saved_workout() {
    // History imported, never onboarded: no workouts in the program.
    let mut app = App::new();
    import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - 2 * DAY);
    let p = with_linear(current(&app), "squat");
    let run = |exercises: Vec<String>| {
        app.view()
            .simulate_program(SimulateProgramRequest {
                program_json: p.to_json(),
                sessions: 3,
                exercises,
                ..Default::default()
            })
            .unwrap()
    };
    let last = run(Vec::new());
    assert_eq!(last.workouts.len(), 3);
    assert!(last
        .workouts
        .iter()
        .all(|w| !w.past && w.lifts.iter().map(|l| l.exercise.as_str()).eq(["squat"])));
    let asked = run(vec!["bench_press".into(), "squat".into()]);
    assert!(asked.workouts.iter().all(|w| w
        .lifts
        .iter()
        .map(|l| l.exercise.as_str())
        .eq(["bench_press", "squat"])));
}

/// Back to an earlier program: its rules, today's workouts.
#[test]
fn going_back_to_an_earlier_program_keeps_todays_workouts() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let mut earlier_program = with_linear(current(&app), "squat");
    earlier_program.name = "Linear".into();
    set(&mut app, &earlier_program, "mcp:test");
    let earlier = app.view().program_summary().id;
    let mut later = current(&app);
    later.exercises.edit(|list| {
        list.iter_mut()
            .for_each(|e| e.settings = Default::default())
    });
    later.warmups.rest_seconds = 45;
    set(&mut app, &later, "mcp:test");
    let workouts = app.account.program.workouts.clone();
    let summary = app
        .call()
        .reset_program(ResetProgramRequest {
            to: earlier.clone(),
        })
        .unwrap()
        .summary
        .unwrap();
    assert_eq!(summary.author, "app");
    assert_eq!(summary.note, "Back to Linear");
    assert!(!summary.builtin_rules);
    let program = &app.account.program;
    assert_eq!(program.workouts, workouts);
    assert_eq!(program.exercise("squat").unwrap().settings, linear());
    assert_ne!(program.warmups.rest_seconds, 45);
    assert!(matches!(
        app.call()
            .reset_program(ResetProgramRequest { to: "nope".into() }),
        Err(CoreError::NotFound(_))
    ));
}

/// The simulator: forward under linear, a step a session while every
/// rep is hit; held when the last set falls short; and the history
/// planned again by a draft beside what was recorded.
#[test]
fn a_draft_can_be_simulated() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - 3 * DAY);
    import_session(&mut app, "squat", 205.0, 5, &[5, 5, 4], NOW - DAY);
    let p = with_linear(current(&app), "squat");
    let squats = |effort: SimulatedEffort, sessions: i32| {
        app.view()
            .simulate_program(SimulateProgramRequest {
                program_json: p.to_json(),
                sessions,
                every_days: 2,
                effort: effort as i32,
                template_id: app.account.program.workouts[0].id.clone(),
                history: 2,
                ..Default::default()
            })
            .unwrap()
    };
    let run = squats(SimulatedEffort::AllHit, 3);
    assert!(run.problems.iter().all(|p| !p.error));
    let (past, ahead): (Vec<_>, Vec<_>) = run.workouts.iter().partition(|w| w.past);
    assert_eq!(past.len(), 2);
    let recorded_then = |w: &SimulatedWorkout| {
        w.lifts
            .iter()
            .find(|l| l.exercise == "squat")
            .map(|l| (l.decision.as_ref().unwrap().weight, l.done_weight, l.hit))
    };
    // The second past session: the draft would have said 205 after 200
    // × 5 × 3; 205 was lifted, a rep short.
    assert_eq!(recorded_then(past[1]), Some((205.0, 205.0, false)));
    let weights: Vec<f32> = ahead.iter().map(|w| recorded_then(w).unwrap().0).collect();
    assert_eq!(
        weights,
        vec![205.0, 210.0, 215.0],
        "a miss holds, then a step a session"
    );
    let held = squats(SimulatedEffort::LastSetShort, 3);
    let weights: Vec<f32> = held
        .workouts
        .iter()
        .filter(|w| !w.past)
        .map(|w| recorded_then(w).unwrap().0)
        .collect();
    assert_eq!(
        weights,
        vec![205.0, 205.0, 180.0],
        "three misses: 90%, snapped down"
    );
    // Nothing of either is recorded.
    assert_eq!(Account::fold(&app.log), app.account);
}
