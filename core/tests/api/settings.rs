//! Settings.

use super::*;
use schlift_core::weight_units::AppWeightUnit;

fn snap_loadable_lb(weight_lb: f32, unit: AppWeightUnit) -> f32 {
    super::builds::builtin().snap_on_bar_lb(weight_lb, unit)
}

fn set(app: &mut App, setting: user_setting::Setting) {
    app.call()
        .update_setting(UpdateSettingRequest {
            setting: Some(UserSetting {
                setting: Some(setting),
            }),
        })
        .unwrap();
}

fn unit(unit: WeightUnit) -> user_setting::Setting {
    user_setting::Setting::WeightUnit(WeightUnitConfig { unit: unit as i32 })
}

fn plates(n: usize) -> user_setting::Setting {
    user_setting::Setting::PlateColors(PlateColorsConfig {
        plates: vec![PlateColor::default(); n],
    })
}

/// One setting of each kind: a new one replaces only its own kind.
#[test]
fn a_setting_replaces_only_its_own_kind() {
    let mut app = App::new();
    set(&mut app, plates(1));
    set(&mut app, unit(WeightUnit::Kg));
    set(&mut app, plates(2));
    let settings = app.view().get_settings().settings;
    assert_eq!(settings.len(), 3, "and the barbell, always");
    assert!(settings.contains(&UserSetting {
        setting: Some(plates(2))
    }));
    assert!(settings.contains(&UserSetting {
        setting: Some(unit(WeightUnit::Kg))
    }));
}

fn food(key: &str) -> user_setting::Setting {
    user_setting::Setting::FoodUnit(FoodUnitConfig { key: key.into() })
}

/// The food totals are counted in starts as burgers; a pick replaces
/// the last pick and nothing else, and folds the same from the log and
/// through a snapshot.
#[test]
fn a_food_is_kept_by_its_key_beside_the_other_settings() {
    let mut app = App::new();
    assert_eq!(app.account.food().key, "burger");
    set(&mut app, unit(WeightUnit::Kg));
    set(&mut app, food("pickle"));
    set(&mut app, food("octopus"));
    assert_eq!(app.account.food().key, "octopus");
    let settings = app.view().get_settings().settings;
    assert_eq!(settings.len(), 3, "{settings:?}");
    assert!(settings.contains(&UserSetting {
        setting: Some(food("octopus"))
    }));
    assert!(settings.contains(&UserSetting {
        setting: Some(unit(WeightUnit::Kg))
    }));

    let folded = Account::fold(&app.log);
    assert_eq!(folded.food().key, "octopus");
    assert_eq!(folded.settings, app.account.settings);
    let (restored, _) = schlift_core::snapshot::restore(&schlift_core::snapshot::snapshot(
        &app.account,
        app.log.len() as i64,
    ))
    .unwrap();
    assert_eq!(restored.food().key, "octopus");
}

/// Only a food the core has is recorded; one a newer app recorded (a
/// food this version doesn't have) still folds, and counts in burgers.
#[test]
fn an_unknown_food_is_refused_but_folds_as_the_default() {
    let mut app = App::new();
    for key in ["", "space_icecream"] {
        let refused = app
            .call()
            .update_setting(UpdateSettingRequest {
                setting: Some(UserSetting {
                    setting: Some(food(key)),
                }),
            })
            .unwrap_err();
        assert!(matches!(refused, CoreError::InvalidArgument(_)), "{key}");
    }
    assert!(app.recorded().is_empty());

    let event = Event {
        seq: 1,
        id: "e1".into(),
        at_ms: 1,
        fact: Fact::SettingUpdated(SettingUpdated {
            setting: Some(UserSetting {
                setting: Some(food("space_icecream")),
            }),
        }),
    };
    let account = Account::fold([&event]);
    assert_eq!(account.settings.len(), 1, "kept as chosen");
    assert_eq!(account.food().key, "burger");
}

/// The foods, the default first, each with its kcal: what the app
/// lists and divides by.
#[test]
fn every_food_is_listed() {
    let mut app = App::new();
    let listed = app.view().list_foods();
    assert_eq!(listed.current.unwrap().key, "burger", "until one is picked");
    set(&mut app, food("pickle"));
    assert_eq!(
        app.view().list_foods().current,
        Some(Food {
            key: "pickle".into(),
            kcal: 4
        })
    );
    let foods = listed.foods;
    assert_eq!(foods[0].key, "burger");
    assert_eq!(foods[0].kcal, 500);
    assert!(foods.len() >= 10);
    assert!(foods.iter().any(|f| f.key == "pickle" && f.kcal == 4));
}

/// A setting with nothing in it is refused and records nothing.
#[test]
fn an_empty_setting_is_refused() {
    let mut app = App::new();
    for setting in [None, Some(UserSetting { setting: None })] {
        let refused = app
            .call()
            .update_setting(UpdateSettingRequest { setting })
            .unwrap_err();
        assert!(matches!(refused, CoreError::InvalidArgument(_)));
    }
    assert!(app.recorded().is_empty());
    assert!(app.account.settings.is_empty());
}

/// A workout keeps rounding in the unit it started in when the unit
/// changes while it runs; the next one starts in the new unit, and
/// history imported after the change reads in it.
#[test]
fn a_unit_change_mid_workout_keeps_the_workouts_unit() {
    // A squat started in `started_in`, moved to 137 lb (its warmups
    // laid out again), with the unit changed first or not.
    let moved = |started_in: WeightUnit, change: Option<WeightUnit>| {
        let mut app = App::new();
        onboard(&mut app, started_in);
        import_session(&mut app, "squat", 135.0, 5, &[5, 5, 5], NOW - DAY);
        let started = start(&mut app, &["squat"]);
        if let Some(change) = change {
            set(&mut app, unit(change));
        }
        let state = batch(
            &mut app,
            vec![mutation(Mutation::AdjustExerciseWeight(
                AdjustExerciseWeightRequest {
                    workout_id: started.id.clone(),
                    exercise: "squat".to_string(),
                    working_weight: 137.0,
                    target_reps: 0,
                    ..Default::default()
                },
            ))],
        )
        .workout_state
        .unwrap();
        let weights: Vec<f32> = state
            .proposed_sets
            .iter()
            .map(|s| s.target_weight)
            .collect();
        (app, started, weights)
    };
    let (_, _, in_lb) = moved(WeightUnit::Lb, None);
    let (_, _, in_kg) = moved(WeightUnit::Kg, None);
    assert_ne!(in_lb, in_kg, "the warmups round differently in kg");
    let (mut app, started, changed) = moved(WeightUnit::Lb, Some(WeightUnit::Kg));
    assert_eq!(changed, in_lb, "still rounds in lb");
    app.call()
        .end_workout(EndWorkoutRequest {
            workout_id: started.id.clone(),
            ended_at_ms: NOW + 200_000,
            rating: None,
        })
        .unwrap();

    app.now_ms = NOW + DAY;
    let next = start(&mut app, &["squat"]);
    assert_eq!(
        app.account.workout(&next.id).unwrap().unit,
        AppWeightUnit::Kg
    );
    for s in &next.proposed_sets {
        let kg = snap_loadable_lb(s.target_weight, AppWeightUnit::Kg);
        assert!((kg - s.target_weight).abs() < 1e-3, "{s:?}");
    }
    import_session(&mut app, "bench_press", 95.0, 5, &[5], NOW - 2 * DAY);
    let imported = app
        .account
        .workouts
        .iter()
        .find(|r| r.workout.ended_at_ms == NOW - 2 * DAY)
        .unwrap();
    assert_eq!(imported.unit, AppWeightUnit::Kg);
    assert_eq!(
        app.account.workout(&started.id).unwrap().unit,
        AppWeightUnit::Lb
    );
}

/// Each answer to the rung question lands in the workout's unit, not
/// the one the settings changed to since.
#[test]
fn a_unit_change_mid_ramp_keeps_each_answer_in_the_workouts_unit() {
    // A fresh squat ramp started in lb, its first rung done, the unit
    // then set to `now_in`, then answered: the next squat set's weight.
    let next_after = |now_in: WeightUnit, reps_left: RepsLeft| {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["squat"]);
        let rung = started.proposed_sets[0].clone();
        batch(
            &mut app,
            vec![complete_set(&rung, 5, rung.target_weight, NOW + 60_000)],
        );
        set(&mut app, unit(now_in));
        let state = batch(
            &mut app,
            vec![mutation(Mutation::AnswerRung(AnswerRungRequest {
                workout_id: started.id.clone(),
                proposed_set_id: rung.id.clone(),
                reps_left: reps_left as i32,
                jump_lb: 0.0,
            }))],
        )
        .workout_state
        .unwrap();
        state
            .proposed_sets
            .iter()
            .find(|s| {
                s.exercise == "squat"
                    && !s.warmup
                    && !s.cancelled
                    && !state
                        .completed_sets
                        .iter()
                        .any(|c| c.proposed_set_id == s.id)
            })
            .map(|s| s.target_weight)
            .unwrap()
    };
    for reps_left in [RepsLeft::ZeroToOne, RepsLeft::FivePlus] {
        assert_eq!(
            next_after(WeightUnit::Kg, reps_left),
            next_after(WeightUnit::Lb, reps_left),
            "{reps_left:?}: still snapped in lb"
        );
    }
}

/// Onboarding again without a unit keeps the one set.
#[test]
fn onboarding_again_without_a_unit_keeps_it() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Kg);
    onboard(&mut app, WeightUnit::Unspecified);
    assert_eq!(app.account.unit(), AppWeightUnit::Kg);
}

fn body(mix: f32) -> user_setting::Setting {
    user_setting::Setting::BodyFigure(BodyFigureConfig {
        mix,
        ..Default::default()
    })
}

/// A body is anywhere from F to M, kept beside the other settings;
/// anything else is refused, and so is a letter.
#[test]
fn a_body_is_from_0_to_1() {
    let mut app = App::new();
    set(&mut app, unit(WeightUnit::Kg));
    set(&mut app, body(1.0));
    set(&mut app, body(0.35));
    let settings = app.view().get_settings().settings;
    assert_eq!(settings.len(), 3, "{settings:?}");
    // Until the account is switched, the nearest letter is beside it, for a
    // device whose app knows no other.
    let kept = |mix: f32, letter: &str| UserSetting {
        setting: Some(user_setting::Setting::BodyFigure(BodyFigureConfig {
            figure: if builds::this() { "" } else { letter }.into(),
            mix,
            ..Default::default()
        })),
    };
    assert!(settings.contains(&kept(0.35, "f")), "{settings:?}");
    set(&mut app, body(0.6));
    assert!(app.view().get_settings().settings.contains(&kept(0.6, "m")));
    let letter = user_setting::Setting::BodyFigure(BodyFigureConfig {
        figure: "f".into(),
        ..Default::default()
    });
    let cake = |cake| {
        user_setting::Setting::BodyFigure(BodyFigureConfig {
            cake,
            ..Default::default()
        })
    };
    set(&mut app, cake(-1.0));
    set(&mut app, cake(1.0));
    for bad in [body(-0.1), body(1.1), body(f32::NAN), cake(1.5), letter] {
        let refused = app
            .call()
            .update_setting(UpdateSettingRequest {
                setting: Some(UserSetting {
                    setting: Some(bad.clone()),
                }),
            })
            .unwrap_err();
        assert!(matches!(refused, CoreError::InvalidArgument(_)), "{bad:?}");
    }
}

/// A built-in muscle stored without names reads with the built-in
/// program's; one named by the person keeps theirs.
#[test]
fn a_built_in_muscle_without_names_reads_with_the_built_in_ones() {
    use schlift_core::program::Program;
    let builtin = Program::builtin_before();
    let mut doc = serde_json::to_value(&*builtin).unwrap();
    for muscle in doc["muscles"].as_array_mut().unwrap() {
        let map = muscle.as_object_mut().unwrap();
        if map["key"] == "glutes" {
            map.remove("name");
            map.remove("short_name");
        } else if map["key"] == "chest" {
            map.insert("name".into(), "Pecs".into());
        }
    }
    let read = Program::parse(&doc.to_string()).unwrap();
    let glutes = read.muscle("glutes").unwrap();
    assert_eq!(glutes, builtin.muscle("glutes").unwrap());
    assert_eq!(read.muscle("chest").unwrap().name, "Pecs");
}

fn barbell(lb: f32, kg: f32) -> user_setting::Setting {
    user_setting::Setting::Barbell(BarbellConfig { lb, kg })
}

/// The barbell is 45 lb and 20 kg until it's set. Set, warmups and weights
/// load on it, it stays through a new programme, and it folds the same.
#[test]
fn a_barbell_of_their_own_is_what_every_programme_loads() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let read = |app: &App| app.view().get_settings().settings.last().cloned();
    assert_eq!(read(&app).unwrap().setting, Some(barbell(45.0, 20.0)));

    set(&mut app, barbell(33.0, 15.0));
    assert_eq!(read(&app).unwrap().setting, Some(barbell(33.0, 15.0)));
    let loads = |app: &App| {
        let p = &app.account.program;
        assert_eq!(p.snap_lb("squat", 34.0, AppWeightUnit::Lb), 33.0);
        assert_eq!(p.snap_lb("squat", 122.0, AppWeightUnit::Lb), 123.0);
        assert_eq!(p.snap_lb("squat", 21.0, AppWeightUnit::Lb), 20.0, "fixed");
        assert_eq!(p.opener_lb("squat", AppWeightUnit::Lb), 33.0);
    };
    loads(&app);
    app.call()
        .apply_library_plan(ApplyLibraryPlanRequest {
            plan_id: schlift_core::template_library::plans()[0].id.clone(),
        })
        .unwrap();
    loads(&app);
    let folded = Account::fold(&app.log);
    assert_eq!(folded.program, app.account.program);
}

/// No barbell weighs nothing, or not a number.
#[test]
fn a_barbell_out_of_range_is_refused() {
    let mut app = App::new();
    for (lb, kg) in [(0.0, 20.0), (45.0, 0.0), (500.0, 20.0), (f32::NAN, 20.0)] {
        app.call()
            .update_setting(UpdateSettingRequest {
                setting: Some(UserSetting {
                    setting: Some(barbell(lb, kg)),
                }),
            })
            .unwrap_err();
    }
    assert!(app.recorded().is_empty());
}
