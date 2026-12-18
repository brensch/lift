//! Settings.

use super::*;
use schlift_core::weight_units::AppWeightUnit;

fn snap_loadable_lb(weight_lb: f32, unit: AppWeightUnit) -> f32 {
    schlift_core::program::Program::builtin().snap_on_bar_lb(weight_lb, unit)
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
    assert_eq!(settings.len(), 2);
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
    assert_eq!(settings.len(), 2, "{settings:?}");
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
    assert!(app.log.is_empty());

    let newer = r#"{"seq":1,"id":"e1","at_ms":1,"SettingUpdated":{"setting":{"setting":{"FoodUnit":{"key":"space_icecream"}}}}}"#;
    let event: Event = serde_json::from_str(newer).unwrap();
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
    assert!(app.log.is_empty());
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

fn figure(figure: &str) -> user_setting::Setting {
    user_setting::Setting::BodyFigure(BodyFigureConfig {
        figure: figure.into(),
    })
}

/// The body the muscle charts draw is "m" or "f", kept beside the other
/// settings; anything else is refused.
#[test]
fn a_body_figure_is_m_or_f() {
    let mut app = App::new();
    set(&mut app, unit(WeightUnit::Kg));
    set(&mut app, figure("f"));
    set(&mut app, figure("m"));
    let settings = app.view().get_settings().settings;
    assert_eq!(settings.len(), 2, "{settings:?}");
    assert!(settings.contains(&UserSetting {
        setting: Some(figure("m"))
    }));
    for bad in ["", "x", "F"] {
        let refused = app
            .call()
            .update_setting(UpdateSettingRequest {
                setting: Some(UserSetting {
                    setting: Some(figure(bad)),
                }),
            })
            .unwrap_err();
        assert!(matches!(refused, CoreError::InvalidArgument(_)), "{bad:?}");
    }
}

/// A program that still names a built-in muscle as the built-in program
/// once did shows it as it is named now; one the person named keeps its
/// name.
#[test]
fn a_built_in_muscle_shows_its_name_now() {
    use schlift_core::events::{Fact, ProgramSet};
    use schlift_core::program::{Program, ProgramRef};
    let glutes = |p: &Program| {
        let m = p.muscles.iter().find(|m| m.key == "glutes").unwrap();
        (m.name.clone(), m.short_name.clone())
    };
    let with = |name: &str| {
        let mut p = (*Program::builtin()).clone();
        let m = p.muscles.iter_mut().find(|m| m.key == "glutes").unwrap();
        m.name = name.into();
        m.short_name = name.into();
        ProgramRef::new(p)
    };
    for (stored, shown) in [("Glutes", "Ass"), ("Bum", "Bum")] {
        let set = Event {
            seq: 1,
            id: "e1".into(),
            at_ms: NOW,
            fact: Fact::ProgramSet(ProgramSet {
                program: with(stored),
                author: String::new(),
                note: String::new(),
            }),
        };
        let account = Account::fold([&set]);
        assert_eq!(glutes(&account.program), (shown.into(), shown.into()));
    }
}
