//! Setup, and Home after it.

use super::*;

/// Setup is over once finished, or once anything is trained or
/// imported, however long ago; workouts an assistant saved don't end it.
#[test]
fn setup_is_done_by_finishing_it_or_by_training() {
    let mut app = App::new();
    assert!(!home(&mut app).setup_done);
    app.call()
        .add_library_templates(AddLibraryTemplatesRequest {
            library_ids: vec!["stronglifts_a".into()],
            ..Default::default()
        })
        .unwrap();
    let saved = home(&mut app);
    assert!(saved.onboarded && !saved.setup_done);
    assert!(onboard(&mut app, WeightUnit::Lb).setup_done);

    let mut imported = App::new();
    let long_ago = NOW - 400 * DAY;
    import_session(&mut imported, "squat", 200.0, 5, &[5, 5, 5], long_ago);
    assert!(home(&mut imported).setup_done);
}

/// A brand-new user gets a complete home: a plan for every exercise,
/// ten volume rows, ten recovery rows, and
/// onboarded = false so the app can route to setup.
#[test]
fn a_fresh_user_gets_a_full_home() {
    let mut app = App::new();
    let response = home(&mut app);

    assert!(!response.onboarded);
    assert!(response.templates.is_empty());
    // A row for every tracked muscle; recovery for every one.
    assert_eq!(response.volume.len(), 13);
    assert_eq!(response.recovery.len(), 14);
    assert_eq!(
        response.plans.len(),
        schlift_core::program::Program::builtin().exercises.len()
    );

    let squat = plan(&app, "squat");
    assert!(squat.calibration, "never done: a ramp");
    assert_eq!(squat.weight, 45.0, "from the empty bar");
    assert_eq!((squat.rep_low, squat.rep_high), (5, 8));
    assert!(squat.warmups);
    assert_eq!(kinds(&squat), vec![PlanReasonKind::FirstTime]);

    let raise = response
        .plans
        .iter()
        .find(|p| p.decision.as_ref().unwrap().exercise == "lateral_raise")
        .unwrap();
    assert_eq!(raise.decision.as_ref().unwrap().weight, 20.0);
    assert_eq!(
        raise.equipment,
        EquipmentKind::Dumbbell as i32,
        "the picker's filter runs off this"
    );
    assert_eq!(raise.last_performed_at_ms, 0);
}

/// A lift's first StrongLifts session: the ramp answered Hard settles
/// the working weight, every rep of the 5×5 there is hit, and the next
/// session is that weight a step heavier, never back under it.
#[test]
fn stronglifts_after_the_ramp_steps_up_from_the_working_sets() {
    let mut app = App::new();
    app.call()
        .complete_onboarding(CompleteOnboardingRequest {
            unit: WeightUnit::Lb as i32,
            strength: Some(0.5),
            ..Default::default()
        })
        .unwrap();
    let started = start(&mut app, &["squat", "overhead_press", "deadlift"]);
    let wid = started.id.clone();
    // As the phone does it: the next set not done, done in full; a rung
    // that asks is answered Hard.
    let mut at = NOW;
    let mut heaviest = 0.0f32;
    let mut proposed = started.proposed_sets.clone();
    let mut done: Vec<String> = Vec::new();
    for _ in 0..60 {
        let Some(set) = proposed
            .iter()
            .find(|p| !p.warmup && !p.cancelled && !done.contains(&p.id))
            .cloned()
        else {
            break;
        };
        done.push(set.id.clone());
        at += 120_000;
        let state = app
            .call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![mutation(Mutation::CompleteSet(CompleteSetRequest {
                    workout_id: wid.clone(),
                    proposed_set_id: set.id.clone(),
                    actual_reps: set.target_reps,
                    actual_weight: set.target_weight,
                    completed_at_ms: at,
                }))],
            })
            .unwrap()
            .workout_state
            .unwrap();
        if set.exercise == "squat" && !set.calibration {
            heaviest = heaviest.max(set.target_weight);
        }
        proposed = state.proposed_sets.clone();
        if state.rung_question_set_id == set.id {
            proposed = app
                .call()
                .append_workout_mutations(AppendWorkoutMutationsRequest {
                    mutations: vec![mutation(Mutation::AnswerRung(AnswerRungRequest {
                        workout_id: wid.clone(),
                        proposed_set_id: set.id.clone(),
                        reps_left: RepsLeft::ZeroToOne as i32,
                        jump_lb: 0.0,
                    }))],
                })
                .unwrap()
                .workout_state
                .unwrap()
                .proposed_sets;
        }
    }
    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![mutation(Mutation::EndWorkout(EndWorkoutRequest {
                workout_id: wid.clone(),
                ended_at_ms: at + 60_000,
                rating: None,
            }))],
        })
        .unwrap();
    assert!(heaviest > 0.0, "working sets were done");
    let next = plan(&app, "squat");
    assert!(!next.calibration);
    assert_eq!(next.weight, heaviest + 5.0, "{next:?}");
}

/// Setup's default is StrongLifts, and StrongLifts as written: 5×5,
/// deadlift 1×5, a step heavier each session. Other picks keep the
/// program's rules.
#[test]
fn onboarding_stronglifts_is_five_by_five() {
    let mut app = App::new();
    app.call()
        .complete_onboarding(CompleteOnboardingRequest {
            unit: WeightUnit::Lb as i32,
            ..Default::default()
        })
        .unwrap();
    for (lift, sets) in [("squat", 5), ("barbell_row", 5), ("deadlift", 1)] {
        let d = plan(&app, lift);
        assert_eq!(
            (d.sets, d.reps, d.progression_kind.as_str()),
            (sets, 5, "linear"),
            "{lift}"
        );
    }
    let mut other = App::new();
    other
        .call()
        .complete_onboarding(CompleteOnboardingRequest {
            unit: WeightUnit::Lb as i32,
            library_ids: vec!["stronglifts_a".into(), "butt_stuff".into()],
            ..Default::default()
        })
        .unwrap();
    assert_eq!(plan(&other, "squat").progression_kind, "estimated_max");
}

#[test]
fn onboarding_copies_the_chosen_library_entries() {
    let mut app = App::new();
    app.call()
        .complete_onboarding(CompleteOnboardingRequest {
            unit: WeightUnit::Lb as i32,
            library_ids: vec!["stronglifts_a".into(), "butt_stuff".into()],
            ..Default::default()
        })
        .unwrap();
    let home = app.view().home();
    assert!(home.onboarded);
    let names: Vec<&str> = home.templates.iter().map(|t| t.name.as_str()).collect();
    assert_eq!(names, vec!["StrongLifts A", "Butt Stuff"]);
    assert_eq!(home.template_plans.len(), 2, "each template previewed");

    // An unknown id is refused outright.
    let mut app2 = App::new();
    let err = app2
        .call()
        .complete_onboarding(CompleteOnboardingRequest {
            unit: WeightUnit::Lb as i32,
            library_ids: vec!["nope".into()],
            ..Default::default()
        })
        .unwrap_err();
    assert!(matches!(err, CoreError::InvalidArgument(_)), "{err:?}");
}

#[test]
fn library_lists_and_adds_without_duplicating() {
    let mut app = App::new();
    let library = schlift_core::template_library::load().unwrap();

    // Public listing mirrors the file, in order.
    let listed = app.view().list_template_library().templates;
    assert_eq!(listed.len(), library.len());
    assert_eq!(listed[0].id, library[0].id);
    assert!(listed.iter().any(|t| t.name == "Butt Stuff"));

    let home = onboard(&mut app, WeightUnit::Lb);
    let before = home.templates.len();

    // Adding one new and one already present adds exactly one.
    let already = library
        .iter()
        .find(|e| e.name == home.templates[0].name)
        .unwrap()
        .id
        .clone();
    app.call()
        .add_library_templates(AddLibraryTemplatesRequest {
            library_ids: vec!["butt_stuff".into(), already.clone()],
            ..Default::default()
        })
        .unwrap();
    let home = app.view().home();
    assert_eq!(home.templates.len(), before + 1);
    let added = home.templates.last().unwrap();
    assert_eq!(added.name, "Butt Stuff");

    // A copy is the user's own: saved unchanged it records nothing.
    // A workout is the entry of its name, so the entry is not added
    // again beside it; renamed, it is the user's own, and the entry
    // can be added again.
    let events = app.log.len();
    app.call()
        .save_template(SaveTemplateRequest {
            template: Some(added.clone()),
        })
        .unwrap();
    assert_eq!(app.log.len(), events, "nothing changed");
    app.call()
        .add_library_templates(AddLibraryTemplatesRequest {
            library_ids: vec!["butt_stuff".into()],
            ..Default::default()
        })
        .unwrap();
    assert_eq!(app.log.len(), events, "it has one of that name");
    let mut mine = added.clone();
    mine.name = "Cake Day".into();
    app.call()
        .save_template(SaveTemplateRequest {
            template: Some(mine),
        })
        .unwrap();
    let home = self::home(&mut app);
    let renamed = home.templates.iter().find(|t| t.id == added.id).unwrap();
    assert_eq!(renamed.name, "Cake Day");
    app.call()
        .add_library_templates(AddLibraryTemplatesRequest {
            library_ids: vec!["butt_stuff".into()],
            ..Default::default()
        })
        .unwrap();
    let home = self::home(&mut app);
    assert_eq!(home.templates.len(), before + 2, "added beside Cake Day");

    // Two workouts never share a name (case and spaces aside): saving
    // one under another's is refused, and a new one too.
    let mut clash = renamed.clone();
    clash.name = " BUTT stuff ".into();
    assert!(app
        .call()
        .save_template(SaveTemplateRequest {
            template: Some(clash),
        })
        .is_err());
    let mut fresh = renamed.clone();
    fresh.id = String::new();
    assert!(
        app.call()
            .save_template(SaveTemplateRequest {
                template: Some(fresh.clone()),
            })
            .is_err(),
        "a copy needs a name of its own"
    );
    fresh.name = "Cake Day 2".into();
    app.call()
        .save_template(SaveTemplateRequest {
            template: Some(fresh),
        })
        .unwrap();
    assert_eq!(self::home(&mut app).templates.len(), before + 3);

    // Deletion of the copy leaves the library untouched.
    app.call()
        .delete_template(DeleteTemplateRequest {
            template_id: renamed.id.clone(),
        })
        .unwrap();
    let listed = app.view().list_template_library().templates;
    assert_eq!(listed.len(), library.len());
}

/// The strength slider's starting weights are recorded on the event, and
/// a lift never done ramps from 60% of its own. A second onboarding
/// copies nothing more and keeps them.
#[test]
fn onboarding_records_the_starting_weights_once() {
    let mut app = App::new();
    app.call()
        .complete_onboarding(CompleteOnboardingRequest {
            unit: WeightUnit::Lb as i32,
            strength: Some(0.5),
            ..Default::default()
        })
        .unwrap();
    let Fact::Onboarded(recorded) = &app.log[0].fact else {
        panic!("onboarding recorded");
    };
    assert!(recorded
        .starting_weights
        .iter()
        .any(|w| w.exercise == "squat" && w.weight_lb == 180.0));

    let squat = plan(&app, "squat");
    assert_eq!(squat.weight, 110.0, "60% of 180, loadable");
    assert_eq!(squat.reasons[0].before, 180.0);

    let again = onboard(&mut app, WeightUnit::Lb);
    assert_eq!(again.templates.len(), 2);
    assert_eq!(plan(&app, "squat").weight, 110.0);
}

/// An assistant that sets the program during setup keeps its workouts,
/// and the slider's starting weights are still recorded.
#[test]
fn onboarding_after_an_assistant_set_the_program() {
    let mut app = App::new();
    let mut program = (*app.account.program).clone();
    program.workouts = vec![schlift_core::program::WorkoutDef {
        id: "upper_a".into(),
        name: "Upper A".into(),
        exercises: vec!["bench_press".into(), "overhead_press".into()],
        rotation: true,
        notes: String::new(),
        groups: vec![],
        lifts: Default::default(),
    }];
    let set = app
        .call()
        .set_program(SetProgramRequest {
            program_json: program.to_json(),
            note: "from the bot".into(),
            author: "mcp:test".into(),
            ..Default::default()
        })
        .unwrap();
    assert!(set.problems.iter().all(|p| !p.error), "{:?}", set.problems);

    app.call()
        .complete_onboarding(CompleteOnboardingRequest {
            unit: WeightUnit::Lb as i32,
            strength: Some(0.5),
            library_ids: vec!["stronglifts_a".into()],
        })
        .unwrap();
    let home = app.view().home();
    assert!(home.onboarded);
    let names: Vec<&str> = home.templates.iter().map(|t| t.name.as_str()).collect();
    assert_eq!(names, vec!["Upper A"], "the library pick is not added");
    let Fact::Onboarded(recorded) = &app.log.last().unwrap().fact else {
        panic!("onboarding recorded");
    };
    assert!(recorded
        .starting_weights
        .iter()
        .any(|w| w.exercise == "squat" && w.weight_lb == 180.0));
}

/// A kilogram user's weights land on the kilogram grid.
#[test]
fn a_kg_user_gets_kg_loadable_weights() {
    let mut app = App::new();
    app.call()
        .complete_onboarding(CompleteOnboardingRequest {
            unit: WeightUnit::Kg as i32,
            strength: Some(0.5),
            ..Default::default()
        })
        .unwrap();
    let kg = schlift_core::weight_units::pounds_to_kg(plan(&app, "squat").weight);
    let on_grid = ((kg - 20.0) / 2.5 - ((kg - 20.0) / 2.5).round()).abs() < 0.01;
    assert!(on_grid, "the ramp opens at a loadable kg value: {kg} kg");
}
