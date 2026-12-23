//! Changing the workout under way, and keeping it from now on
//! (docs/plans/live-edits.md).

use super::*;
use live_edit::Kind;
use schlift_core::program::{
    GroupDef, Phase, Program, Progression, Reps, Role, Settings, WorkoutDef,
};

fn current(app: &App) -> Program {
    (*app.account.program).clone()
}

fn set_program(app: &mut App, program: &Program) {
    let set = app
        .call()
        .set_program(SetProgramRequest {
            program_json: program.to_json(),
            author: "test".into(),
            ..Default::default()
        })
        .unwrap();
    let errors: Vec<_> = set.problems.iter().filter(|p| p.error).collect();
    assert!(errors.is_empty(), "{errors:?}");
}

/// A programme of one workout, `legs`, of these lifts, each trained.
fn app_with(lifts: &[(&str, f32)], change: impl FnOnce(&mut Program)) -> App {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    for (lift, weight) in lifts {
        import_session(&mut app, lift, *weight, 5, &[5, 5, 5], NOW - 2 * DAY);
    }
    let mut p = current(&app);
    p.workouts = vec![WorkoutDef {
        id: "legs".into(),
        name: "Legs".into(),
        exercises: lifts.iter().map(|(l, _)| l.to_string()).collect(),
        rotation: true,
        notes: String::new(),
        groups: Vec::new(),
        lifts: Default::default(),
        settings: Default::default(),
    }];
    change(&mut p);
    set_program(&mut app, &p);
    app
}

fn begin(app: &mut App) -> StartWorkoutResponse {
    let exercises = app.account.program.workouts[0].exercises.clone();
    app.call()
        .start_workout(StartWorkoutRequest {
            template_id: "legs".into(),
            exercises,
            ..Default::default()
        })
        .unwrap()
}

fn progression(p: &mut Program, lift: &str, to: Progression) {
    p.exercises
        .update(lift, |e| e.settings.progression = Some(to));
}

fn double() -> Progression {
    Progression::Double {
        increment_lb: 0.0,
        rep_step: 1,
    }
}

fn linear() -> Progression {
    Progression::Linear {
        increment_lb: 5.0,
        deload_after_fails: 0,
        deload_factor: 0.9,
    }
}

fn adjust(exercise: &str, all: SetAsk) -> Kind {
    Kind::Adjust(LiftAsk {
        exercise: exercise.into(),
        all: Some(all),
        ..Default::default()
    })
}

fn each(exercise: &str, each: Vec<SetAsk>) -> Kind {
    Kind::Adjust(LiftAsk {
        exercise: exercise.into(),
        each,
        ..Default::default()
    })
}

fn counted(exercise: &str, sets: i32) -> Kind {
    Kind::Adjust(LiftAsk {
        exercise: exercise.into(),
        sets: Some(sets),
        ..Default::default()
    })
}

fn edit(app: &mut App, keep: bool, kind: Kind) -> Result<EditLiveResponse, CoreError> {
    let workout_id = app.account.active_workout_id.clone();
    app.call().edit_live(EditLiveRequest {
        workout_id,
        edits: vec![LiveEdit {
            kind: Some(kind),
            keep: None,
        }],
        keep,
        check: false,
    })
}

fn sets_now(app: &App, exercise: &str) -> Vec<ProposedSet> {
    working(
        &app.account.active_workout().unwrap().proposed_sets,
        exercise,
    )
}

fn here<'a>(app: &'a App, lift: &str) -> Option<&'a Settings> {
    app.account.program.workouts[0].lifts.get(lift)
}

fn state(response: &EditLiveResponse, field: &str) -> KeptState {
    response
        .fields
        .iter()
        .find(|f| f.field == field)
        .unwrap_or_else(|| panic!("{field} in {:?}", response.fields))
        .state()
}

fn amrap() -> SetAsk {
    SetAsk {
        amrap: Some(true),
        ..Default::default()
    }
}

/// Finish the workout under way with every rep hit, and plan the next one
/// a day on.
fn finish_and_plan(app: &mut App) -> StartWorkoutResponse {
    let active = app.account.active_workout().unwrap().clone();
    let id = active.workout.id.clone();
    let mut at = app.now_ms;
    let mut all: Vec<WorkoutMutation> = Vec::new();
    for set in active
        .proposed_sets
        .iter()
        .filter(|s| s.is_working() && !s.cancelled)
    {
        if active
            .completed_sets
            .iter()
            .any(|c| c.proposed_set_id == set.id)
        {
            continue;
        }
        at += 200_000;
        all.push(mutation(Mutation::CompleteSet(CompleteSetRequest {
            workout_id: id.clone(),
            proposed_set_id: set.id.clone(),
            actual_reps: set.target_reps,
            actual_weight: set.target_weight,
            completed_at_ms: at,
        })));
    }
    all.push(mutation(Mutation::EndWorkout(EndWorkoutRequest {
        workout_id: id,
        ended_at_ms: at + 1000,
        rating: None,
    })));
    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest { mutations: all })
        .unwrap();
    app.now_ms = at + DAY;
    begin(app)
}

fn complete(app: &mut App, set: &ProposedSet, after_ms: i64) {
    let at = app.now_ms + after_ms;
    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![mutation(Mutation::CompleteSet(CompleteSetRequest {
                workout_id: set.workout_id.clone(),
                proposed_set_id: set.id.clone(),
                actual_reps: set.target_reps,
                actual_weight: set.target_weight,
                completed_at_ms: at,
            }))],
        })
        .unwrap();
}

#[test]
fn just_today_leaves_the_programme_alone() {
    let mut app = app_with(&[("squat", 200.0)], |p| progression(p, "squat", linear()));
    begin(&mut app);
    let before = current(&app);
    let ask = SetAsk {
        reps: Some(8),
        rep_ms: Some(4000),
        rest_seconds: Some(60),
        ..Default::default()
    };
    edit(&mut app, false, adjust("squat", ask)).unwrap();
    for set in sets_now(&app, "squat") {
        assert_eq!(
            (set.target_reps, set.rep_ms, set.rest_seconds),
            (8, 4000, 60)
        );
    }
    assert_eq!(current(&app), before);
}

#[test]
fn five_sets_on_a_pace_from_now_on_come_back_next_time() {
    let mut app = app_with(&[("squat", 200.0)], |p| progression(p, "squat", linear()));
    let first = begin(&mut app);
    let weight = working(&first.proposed_sets, "squat")[0].target_weight;
    let kind = Kind::Adjust(LiftAsk {
        exercise: "squat".into(),
        sets: Some(5),
        all: Some(SetAsk {
            rep_ms: Some(4000),
            ..Default::default()
        }),
        ..Default::default()
    });
    let said = edit(&mut app, true, kind).unwrap();
    assert_eq!(state(&said, "sets"), KeptState::Kept);
    assert_eq!(state(&said, "rep_seconds"), KeptState::Kept);
    assert_eq!(sets_now(&app, "squat").len(), 5);
    let next = finish_and_plan(&mut app);
    let sets = working(&next.proposed_sets, "squat");
    assert_eq!(sets.len(), 5);
    assert!(sets.iter().all(|s| s.rep_ms == 4000));
    assert_eq!(sets[0].target_weight, weight + 5.0, "and linear goes on");
}

#[test]
fn a_last_set_as_many_as_they_can_is_a_scheme_that_carries_the_progression_on() {
    let mut app = app_with(&[("squat", 200.0)], |p| progression(p, "squat", linear()));
    let first = begin(&mut app);
    let n = working(&first.proposed_sets, "squat").len();
    let weight = working(&first.proposed_sets, "squat")[0].target_weight;
    let mut asks = vec![SetAsk::default(); n];
    asks[n - 1] = amrap();
    edit(&mut app, true, each("squat", asks.clone())).unwrap();
    let name = here(&app, "squat").unwrap().scheme.clone().unwrap();
    let scheme = app.account.program.scheme(&name).unwrap().clone();
    assert_eq!(scheme.like, "straight");
    assert_eq!(scheme.steps.len(), 2);
    assert!(scheme.steps[0].count.is_rest());
    assert_eq!(scheme.steps[1].role, Role::Amrap);
    assert_eq!(scheme.steps[1].reps, None, "the rule's");

    let next = finish_and_plan(&mut app);
    let sets = working(&next.proposed_sets, "squat");
    assert_eq!(sets.last().unwrap().role(), SetRole::Amrap);
    assert_eq!(
        sets[0].target_weight,
        weight + 5.0,
        "one way of doing the lift"
    );

    // Off again: back on the scheme it came from, the sessions between
    // still counting.
    let mut off = vec![SetAsk::default(); n];
    off[n - 1].amrap = Some(false);
    edit(&mut app, true, each("squat", off)).unwrap();
    assert_eq!(
        here(&app, "squat").unwrap().scheme.as_deref(),
        Some("straight")
    );
    assert!(app.account.program.scheme(&name).is_some(), "still there");
    let next = finish_and_plan(&mut app);
    let sets = working(&next.proposed_sets, "squat");
    assert_eq!(sets[0].target_weight, weight + 10.0);

    // The same again reuses the scheme.
    edit(&mut app, true, each("squat", asks)).unwrap();
    assert_eq!(
        here(&app, "squat").unwrap().scheme.as_deref(),
        Some(name.as_str())
    );
    assert_eq!(
        app.account
            .program
            .schemes
            .values()
            .filter(|s| !s.like.is_empty())
            .count(),
        1
    );
}

#[test]
fn reps_inside_a_range_carry_on_and_outside_move_it() {
    let mut app = app_with(&[("squat", 200.0)], |p| {
        progression(p, "squat", double());
        p.exercises
            .update("squat", |e| e.settings.reps = Some(Reps::Range(8, 12)));
    });
    begin(&mut app);
    let before = current(&app);
    let reps = |n| SetAsk {
        reps: Some(n),
        ..Default::default()
    };
    let said = edit(&mut app, true, adjust("squat", reps(10))).unwrap();
    assert_eq!(state(&said, "reps"), KeptState::CarriesOn);
    assert_eq!(said.lines, ["Reps keep climbing from 10, up to 12."]);
    assert_eq!(current(&app), before);
    let said = edit(&mut app, true, adjust("squat", reps(5))).unwrap();
    assert_eq!(said.lines, ["From now on: 5 to 9 reps."]);
    assert_eq!(here(&app, "squat").unwrap().reps, Some(Reps::Range(5, 9)));
}

#[test]
fn a_weight_is_kept_only_where_the_programme_names_one() {
    let weight = SetAsk {
        weight: Some(185.0),
        ..Default::default()
    };
    let mut app = app_with(&[("squat", 200.0)], |p| progression(p, "squat", linear()));
    begin(&mut app);
    let said = edit(&mut app, true, adjust("squat", weight)).unwrap();
    assert_eq!(state(&said, "weight_lb"), KeptState::CarriesOn);
    assert!(here(&app, "squat").is_none());

    let mut app = app_with(&[("squat", 200.0)], |p| {
        progression(p, "squat", Progression::Fixed { weight_lb: 200.0 });
    });
    begin(&mut app);
    edit(&mut app, true, adjust("squat", weight)).unwrap();
    assert_eq!(
        here(&app, "squat").unwrap().progression,
        Some(Progression::Fixed { weight_lb: 185.0 })
    );

    let mut app = app_with(&[("squat", 200.0)], |p| {
        progression(p, "squat", Progression::PercentOfMax { fraction: 0.7 });
    });
    begin(&mut app);
    let said = edit(&mut app, true, adjust("squat", weight)).unwrap();
    assert_eq!(state(&said, "weight_lb"), KeptState::JustToday);
    assert_eq!(
        said.lines,
        ["Next time's weight comes from your programme."]
    );
}

#[test]
fn a_change_asked_to_be_kept_that_cant_be_is_refused_whole() {
    let mut app = app_with(&[("squat", 200.0)], |p| {
        progression(p, "squat", Progression::PercentOfMax { fraction: 0.7 });
    });
    begin(&mut app);
    let before = app.account.clone();
    let workout_id = app.account.active_workout_id.clone();
    let refused = app.call().edit_live(EditLiveRequest {
        workout_id,
        edits: vec![LiveEdit {
            keep: Some(true),
            kind: Some(adjust(
                "squat",
                SetAsk {
                    weight: Some(150.0),
                    ..Default::default()
                },
            )),
        }],
        ..Default::default()
    });
    assert!(refused.unwrap_err().to_string().contains("weight_lb"));
    assert_eq!(app.account, before);
}

#[test]
fn cycles_and_formulas_keep_their_own_sets() {
    let mut app = app_with(&[("squat", 200.0)], |p| {
        progression(
            p,
            "squat",
            Progression::Cycle {
                steps: vec![schlift_core::program::CycleStep {
                    sets: 4,
                    reps: 6,
                    fraction: 0.7,
                }],
            },
        );
    });
    begin(&mut app);
    let said = edit(&mut app, true, counted("squat", 5)).unwrap();
    assert_eq!(state(&said, "sets"), KeptState::JustToday);
    assert!(here(&app, "squat").is_none());
    assert_eq!(sets_now(&app, "squat").len(), 5, "today it is");
    // Every set as many as they can is still the cycle's sets.
    edit(&mut app, true, adjust("squat", amrap())).unwrap();
    let next = finish_and_plan(&mut app);
    let sets = working(&next.proposed_sets, "squat");
    assert_eq!(sets.len(), 4);
    assert!(sets.iter().all(|s| s.role() == SetRole::Amrap));
}

#[test]
fn every_set_timed_stays_at_its_weight_and_one_says_nothing_of_strength() {
    let timed = SetAsk {
        measure: Some(Measure::Seconds as i32),
        reps: Some(30),
        ..Default::default()
    };
    let mut app = app_with(&[("squat", 200.0)], |p| progression(p, "squat", linear()));
    let first = begin(&mut app);
    let sets = working(&first.proposed_sets, "squat");
    let weight = sets[0].target_weight;
    let max = plan(&app, "squat").max;
    let said = edit(&mut app, true, adjust("squat", timed)).unwrap();
    assert_eq!(
        said.lines,
        [format!(
            "From now on the weight stays at {weight} lb until you change it."
        )]
    );
    assert!(sets_now(&app, "squat").iter().all(|s| s.off_measure));
    let next = finish_and_plan(&mut app);
    let sets = working(&next.proposed_sets, "squat");
    assert!(sets
        .iter()
        .all(|s| s.measure() == Measure::Seconds && s.target_reps == 30));
    assert_eq!(sets[0].target_weight, weight);
    assert_eq!(
        plan(&app, "squat").max,
        max,
        "thirty seconds aren't thirty reps"
    );

    let mut app = app_with(&[("squat", 200.0)], |p| progression(p, "squat", linear()));
    let n = working(&begin(&mut app).proposed_sets, "squat").len();
    let mut asks = vec![SetAsk::default(); n];
    asks[n - 1] = timed;
    edit(&mut app, true, each("squat", asks)).unwrap();
    let next = finish_and_plan(&mut app);
    let sets = working(&next.proposed_sets, "squat");
    assert_eq!(sets.last().unwrap().measure(), Measure::Seconds);
    assert_eq!(sets[0].target_weight, weight + 5.0);
}

#[test]
fn a_lift_added_from_now_on_is_there_next_time_as_asked() {
    let mut app = app_with(&[("squat", 200.0), ("leg_curl", 80.0)], |_| {});
    begin(&mut app);
    let kind = Kind::Add(LiveAdd {
        before: "leg_curl".into(),
        lift: Some(LiftAsk {
            exercise: "push_up".into(),
            sets: Some(1),
            all: Some(SetAsk {
                reps: Some(10),
                amrap: Some(true),
                ..Default::default()
            }),
            ..Default::default()
        }),
    });
    edit(&mut app, true, kind).unwrap();
    let sets = sets_now(&app, "push_up");
    assert_eq!(sets.len(), 1);
    assert_eq!((sets[0].role(), sets[0].target_reps), (SetRole::Amrap, 10));
    assert_eq!(
        app.account.program.workouts[0].exercises,
        ["squat", "push_up", "leg_curl"]
    );
    let next = finish_and_plan(&mut app);
    let sets = working(&next.proposed_sets, "push_up");
    assert_eq!(sets.len(), 1);
    assert_eq!(sets[0].role(), SetRole::Amrap);
}

#[test]
fn a_swap_takes_the_old_lifts_place_group_and_the_sets_left() {
    let mut app = app_with(
        &[("squat", 200.0), ("barbell_row", 120.0), ("leg_curl", 80.0)],
        |p| {
            p.workouts[0].groups = vec![GroupDef {
                exercises: vec!["barbell_row".into(), "leg_curl".into()],
                rest_seconds: Some(90),
            }];
            p.workouts[0].lifts.insert(
                "barbell_row".into(),
                Settings {
                    sets: Some(5),
                    ..Default::default()
                },
            );
        },
    );
    let first = begin(&mut app);
    let rows = working(&first.proposed_sets, "barbell_row");
    assert_eq!(rows.len(), 5);
    complete(&mut app, &rows[0], 100_000);
    complete(&mut app, &rows[1], 200_000);
    let kind = Kind::Swap(LiveSwap {
        exercise: "barbell_row".into(),
        lift: Some(LiftAsk {
            exercise: "seated_cable_row".into(),
            all: Some(SetAsk {
                weight: Some(100.0),
                ..Default::default()
            }),
            ..Default::default()
        }),
    });
    edit(&mut app, true, kind).unwrap();
    assert_eq!(
        sets_now(&app, "seated_cable_row").len(),
        3,
        "today, what's left"
    );
    assert_eq!(sets_now(&app, "barbell_row").len(), 2, "done stays done");
    let workout = &app.account.program.workouts[0];
    assert_eq!(workout.exercises, ["squat", "seated_cable_row", "leg_curl"]);
    assert_eq!(
        workout.groups[0].exercises,
        ["seated_cable_row", "leg_curl"]
    );
    assert_eq!(workout.lifts["seated_cable_row"].sets, Some(5));
    assert!(!workout.lifts.contains_key("barbell_row"));
}

#[test]
fn a_phase_that_sets_it_is_changed_too_or_alone() {
    let phase = |id: &str, name: &str, sets: Option<i32>| Phase {
        id: id.into(),
        name: name.into(),
        weeks: 4,
        scale: 1.0,
        settings: Settings {
            sets,
            ..Default::default()
        },
        lifts: Default::default(),
    };
    let run = |other: Option<i32>| {
        let mut app = app_with(&[("squat", 200.0)], |p| {
            p.phases = vec![
                phase("volume", "Volume", Some(4)),
                phase("strength", "Strength", other),
            ];
        });
        begin(&mut app);
        let said = edit(&mut app, true, counted("squat", 6)).unwrap();
        (app, said)
    };
    let (app, said) = run(None);
    assert_eq!(app.account.program.phases[0].lifts["squat"].sets, Some(6));
    assert_eq!(here(&app, "squat").unwrap().sets, Some(6));
    assert_eq!(
        said.lines,
        ["You're in Volume, so this changes Squat in every workout until it ends, then stays in Legs."]
    );
    let (app, said) = run(Some(3));
    assert_eq!(app.account.program.phases[0].lifts["squat"].sets, Some(6));
    assert!(here(&app, "squat").is_none(), "Strength keeps its 3");
    assert!(said.lines[0].ends_with("in every workout until it ends."));
}

#[test]
fn a_by_hand_number_of_sets_gives_way_and_comes_back() {
    let mut app = app_with(&[("squat", 200.0)], |p| progression(p, "squat", linear()));
    app.call()
        .set_override(SetOverrideRequest {
            exercise: "squat".into(),
            weight: 185.0,
            reps: 5,
            sets: Some(2),
        })
        .unwrap();
    begin(&mut app);
    let said = edit(&mut app, true, counted("squat", 4)).unwrap();
    let over = &app.account.overrides["squat"];
    assert_eq!((over.weight, over.sets), (185.0, None));
    assert_eq!(
        said.lines,
        ["From now on changes Squat's sets in every workout."]
    );
    app.call()
        .undo_kept(UndoKeptRequest { kept: said.kept })
        .unwrap();
    assert_eq!(app.account.overrides["squat"].sets, Some(2));
    assert!(here(&app, "squat").is_none());
    assert_eq!(sets_now(&app, "squat").len(), 4, "today stays");
}

#[test]
fn taking_it_back_puts_only_that_back() {
    let mut app = app_with(
        &[("squat", 200.0), ("leg_curl", 80.0), ("calf_raise", 90.0)],
        |p| {
            p.workouts[0].lifts.insert(
                "leg_curl".into(),
                Settings {
                    rest_seconds: Some(45),
                    ..Default::default()
                },
            );
        },
    );
    begin(&mut app);
    let before = current(&app);
    let removed = edit(&mut app, true, Kind::Remove("leg_curl".into())).unwrap();
    let paced = edit(
        &mut app,
        true,
        adjust(
            "squat",
            SetAsk {
                rep_ms: Some(3500),
                ..Default::default()
            },
        ),
    )
    .unwrap();
    app.call()
        .undo_kept(UndoKeptRequest { kept: removed.kept })
        .unwrap();
    assert_eq!(
        app.account.program.workouts[0].exercises,
        before.workouts[0].exercises
    );
    assert_eq!(here(&app, "leg_curl").unwrap().rest_seconds, Some(45));
    assert_eq!(here(&app, "squat").unwrap().rep_seconds, Some(3.5));
    app.call()
        .undo_kept(UndoKeptRequest { kept: paced.kept })
        .unwrap();
    assert_eq!(current(&app), before);
}

#[test]
fn a_check_says_what_would_happen_and_does_nothing() {
    let mut app = app_with(&[("squat", 200.0)], |_| {});
    begin(&mut app);
    let before = app.account.clone();
    let workout_id = app.account.active_workout_id.clone();
    let said = app
        .call()
        .edit_live(EditLiveRequest {
            workout_id,
            edits: vec![LiveEdit {
                kind: Some(counted("squat", 6)),
                keep: None,
            }],
            keep: true,
            check: true,
        })
        .unwrap();
    assert!(said.can_keep);
    let shown = said.workout_state.unwrap().proposed_sets;
    assert_eq!(working(&shown, "squat").len(), 6);
    assert_eq!(app.account, before);
}

#[test]
fn what_makes_no_sense_is_refused() {
    let mut app = app_with(&[("squat", 200.0)], |_| {});
    let first = begin(&mut app);
    let set = working(&first.proposed_sets, "squat")[0].clone();
    complete(&mut app, &set, 100_000);
    let mut refuses = |kind: Kind, why: &str| {
        let error = edit(&mut app, false, kind).unwrap_err().to_string();
        assert!(error.contains(why), "{error}");
    };
    refuses(counted("squat", 21), "1 to 20");
    refuses(
        adjust(
            "squat",
            SetAsk {
                rest_seconds: Some(60),
                every_seconds: Some(60),
                ..Default::default()
            },
        ),
        "give one",
    );
    refuses(
        adjust(
            "squat",
            SetAsk {
                reps: Some(10),
                rep_ms: Some(10_000),
                every_seconds: Some(60),
                ..Default::default()
            },
        ),
        "longer than",
    );
    refuses(
        Kind::Set(SetAskOne {
            proposed_set_id: set.id.clone(),
            ask: Some(amrap()),
        }),
        "done",
    );
    refuses(adjust("curl", amrap()), "isn't in this workout");
}

#[test]
fn nothing_new_is_written_before_every_app_reads_it() {
    let mut app = app_with(&[("squat", 200.0)], |_| {});
    begin(&mut app);
    let workout_id = app.account.active_workout_id.clone();
    let mut ask = |keep: bool, kind: Kind| {
        let mut call = app.call();
        call.set_options = false;
        call.edit_live(EditLiveRequest {
            workout_id: workout_id.clone(),
            edits: vec![LiveEdit {
                kind: Some(kind),
                keep: None,
            }],
            keep,
            check: false,
        })
    };
    let paced = SetAsk {
        rep_ms: Some(4000),
        ..Default::default()
    };
    let error = ask(false, adjust("squat", paced)).unwrap_err().to_string();
    assert!(error.contains("isn't available yet"), "{error}");
    assert!(ask(true, counted("squat", 4)).is_err());
    ask(false, counted("squat", 4)).unwrap();
}

/// An app that doesn't know a set's new fields lays out the same sets, so
/// every id a later event names is one it has.
#[test]
fn an_app_without_the_new_fields_has_the_same_sets() {
    let mut app = app_with(&[("squat", 200.0), ("leg_curl", 80.0)], |_| {});
    begin(&mut app);
    let paced = SetAsk {
        rep_ms: Some(4000),
        ..Default::default()
    };
    let timed = SetAsk {
        measure: Some(Measure::Seconds as i32),
        reps: Some(30),
        ..Default::default()
    };
    let add = Kind::Add(LiveAdd {
        lift: Some(LiftAsk {
            exercise: "push_up".into(),
            each: vec![amrap(), timed, SetAsk::default()],
            ..Default::default()
        }),
        before: "leg_curl".into(),
    });
    for kind in [
        adjust("squat", paced),
        add,
        counted("push_up", 5),
        each("leg_curl", vec![paced, timed]),
    ] {
        edit(&mut app, true, kind).unwrap();
    }
    let old: Vec<Event> = app
        .log
        .iter()
        .cloned()
        .map(|mut e| {
            match &mut e.fact {
                Fact::SetsPlanned(planned) => {
                    for s in &mut planned.sets {
                        (s.measure, s.every_seconds, s.rep_ms, s.style) = (None, None, None, None);
                    }
                }
                Fact::ExercisesAdded(added) => {
                    for d in &mut added.decisions {
                        d.rep_ms = 0;
                        for s in &mut d.scheme_sets {
                            (s.measure, s.rep_ms, s.style, s.weight) = (None, None, 0, 0.0);
                        }
                    }
                }
                _ => {}
            }
            e
        })
        .collect();
    let ids = |account: &Account| -> Vec<(String, bool)> {
        let workout = account.active_workout().unwrap();
        let sets = workout.proposed_sets.iter();
        sets.map(|s| (s.id.clone(), s.cancelled)).collect()
    };
    assert_eq!(ids(&Account::fold(&old)), ids(&app.account));
}
