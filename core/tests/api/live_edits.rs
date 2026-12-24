//! Changing the workout under way, and keeping it from now on
//! (docs/plans/live-edits.md).

use super::*;
use live_edit::Kind;
use schlift_core::events::{ChangeOp, ChangeProposed};
use schlift_core::program::{
    GroupDef, Phase, Program, Progression, Reps, Role, Settings, WorkoutDef,
};
use serde_json::json;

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
    begin_in(app, "legs")
}

fn begin_in(app: &mut App, workout: &str) -> StartWorkoutResponse {
    let program = &app.account.program;
    let exercises = program
        .workout(workout)
        .unwrap_or(&program.workouts[0])
        .exercises
        .clone();
    app.call()
        .start_workout(StartWorkoutRequest {
            template_id: workout.into(),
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

/// What `said` answered for, taken back.
fn revert(app: &mut App, said: &EditLiveResponse) -> Result<RevertChangeResponse, CoreError> {
    let workout_id = app.account.active_workout_id.clone();
    app.call().revert_change(RevertChangeRequest {
        program_id: String::new(),
        workout_id,
        event_ids: said.event_ids.clone(),
        kept: said.kept.clone(),
    })
}

fn sets_now(app: &App, exercise: &str) -> Vec<ProposedSet> {
    working(
        &app.account.active_workout().unwrap().proposed_sets,
        exercise,
    )
}

/// The set a lift is finding its weight with.
fn test_set(app: &App, exercise: &str) -> ProposedSet {
    let sets = &app.account.active_workout().unwrap().proposed_sets;
    let mut its = sets.iter().filter(|s| s.exercise == exercise);
    its.find(|s| s.calibration && !s.cancelled).unwrap().clone()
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
    finish(app, 0);
    begin(app)
}

/// Every set left done, each `short` of its reps, and the workout ended.
fn finish(app: &mut App, short: i32) {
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
            actual_reps: set.target_reps - short,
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
    revert(&mut app, &said).unwrap();
    assert_eq!(app.account.overrides["squat"].sets, Some(2));
    assert!(here(&app, "squat").is_none());
    assert_eq!(sets_now(&app, "squat").len(), 2, "and today is as it was");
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
    revert(&mut app, &removed).unwrap();
    assert_eq!(
        app.account.program.workouts[0].exercises,
        before.workouts[0].exercises
    );
    assert_eq!(here(&app, "leg_curl").unwrap().rest_seconds, Some(45));
    assert_eq!(here(&app, "squat").unwrap().rep_seconds, Some(3.5));
    revert(&mut app, &paced).unwrap();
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

fn weighing(weight: f32) -> SetAsk {
    SetAsk {
        weight: Some(weight),
        ..Default::default()
    }
}

fn reps(reps: i32) -> SetAsk {
    SetAsk {
        reps: Some(reps),
        ..Default::default()
    }
}

fn range(p: &mut Program, lift: &str, low: i32, high: i32) {
    p.exercises
        .update(lift, |e| e.settings.reps = Some(Reps::Range(low, high)));
}

/// The `at`th working set of a lift, asked to be something.
fn nth(app: &App, lift: &str, at: usize, ask: SetAsk) -> Kind {
    Kind::Set(SetAskOne {
        proposed_set_id: sets_now(app, lift)[at].id.clone(),
        ask: Some(ask),
    })
}

/// A lift's sets as weight × reps.
fn laid(app: &App, lift: &str) -> Vec<(f32, i32)> {
    let sets = sets_now(app, lift);
    sets.iter()
        .map(|s| (s.target_weight, s.target_reps))
        .collect()
}

/// The next `n` sessions, every rep hit in each.
fn sessions(app: &mut App, lift: &str, n: usize) -> Vec<Vec<(f32, i32)>> {
    (0..n)
        .map(|_| {
            finish_and_plan(app);
            laid(app, lift)
        })
        .collect()
}

/// A set kept at a weight of its own goes up with the lift, a step a
/// session, however the lift moves.
#[test]
fn a_sets_own_weight_kept_climbs_with_the_lift() {
    let mut app = app_with(&[("squat", 200.0)], |p| progression(p, "squat", linear()));
    begin(&mut app);
    assert_eq!(laid(&app, "squat"), [(205.0, 5); 3]);
    let heavier = nth(&app, "squat", 2, weighing(225.0));
    edit(&mut app, true, heavier).unwrap();
    for (i, sets) in sessions(&mut app, "squat", 5).iter().enumerate() {
        let up = 5.0 * (i as f32 + 1.0);
        assert!((sets[2].0 - 225.0 - up).abs() <= 5.0, "its share: {sets:?}");
        assert_eq!(sets[0], (205.0 + up, 5));
    }

    let mut app = app_with(&[("squat", 200.0)], |p| progression(p, "squat", linear()));
    begin(&mut app);
    edit(&mut app, true, each("squat", vec![weighing(180.0); 3])).unwrap();
    assert_eq!(
        sessions(&mut app, "squat", 3),
        [[(185.0, 5); 3], [(190.0, 5); 3], [(195.0, 5); 3]]
    );
}

/// A scheme's own set over the lift's weight is read back as its share.
#[test]
fn a_scheme_over_the_lifts_weight_doesnt_climb_on_itself() {
    let mut app = app_with(&[("squat", 200.0)], |p| {
        progression(p, "squat", linear());
        let step =
            |count, fraction| json!({"role": "working", "count": count, "fraction": fraction});
        let steps = json!({"steps": [step(json!("rest"), 1.0), step(json!(1), 1.1)]});
        p.schemes
            .insert("over".into(), serde_json::from_value(steps).unwrap());
        p.exercises
            .update("squat", |e| e.settings.scheme = Some("over".into()));
    });
    begin(&mut app);
    let first = laid(&app, "squat")[0].0;
    let after = sessions(&mut app, "squat", 4);
    assert_eq!(after[3][0].0, first + 20.0, "{after:?}");
}

#[test]
fn a_sets_own_reps_kept_dont_hold_or_drive_the_others() {
    for own in [8, 15] {
        let mut app = app_with(&[("squat", 135.0)], |p| {
            progression(p, "squat", double());
            range(p, "squat", 8, 12);
        });
        begin(&mut app);
        finish_and_plan(&mut app);
        assert_eq!(laid(&app, "squat"), [(125.0, 10); 3]);
        let first = nth(&app, "squat", 0, reps(own));
        edit(&mut app, true, first).unwrap();
        let after = sessions(&mut app, "squat", 4);
        let others: Vec<_> = after.iter().map(|s| s[1]).collect();
        assert_eq!(others, [(125.0, 11), (125.0, 12), (130.0, 8), (130.0, 9)]);
        assert!(after.iter().all(|s| s[0].1 == own));
    }
    // Every set given the same is the lift's own reps, and they climb.
    let mut app = app_with(&[("squat", 135.0)], |p| {
        progression(p, "squat", double());
        range(p, "squat", 8, 12);
    });
    begin(&mut app);
    edit(&mut app, true, each("squat", vec![reps(10); 3])).unwrap();
    assert!(here(&app, "squat").is_none_or(|s| s.scheme.is_none()));
    let after = sessions(&mut app, "squat", 3);
    assert_eq!(after[2], [(130.0, 8); 3]);
}

#[test]
fn a_lift_given_reps_is_given_a_weight_for_them() {
    for keep in [false, true] {
        let mut app = app_with(&[("leg_press", 300.0), ("squat", 225.0)], |p| {
            range(p, "leg_press", 12, 15);
            range(p, "squat", 5, 5);
            p.workouts[0].exercises = vec!["leg_press".into()];
        });
        assert_eq!(plan(&app, "squat").weight, 230.0);
        begin(&mut app);
        let to = LiveSwap {
            exercise: "leg_press".into(),
            lift: Some(LiftAsk {
                exercise: "squat".into(),
                ..Default::default()
            }),
        };
        edit(&mut app, keep, Kind::Swap(to)).unwrap();
        assert_eq!(laid(&app, "squat"), [(190.0, 12); 3], "kept: {keep}");
    }
    // In a list, with sets of their own.
    let mut app = app_with(&[("leg_press", 300.0), ("squat", 225.0)], |p| {
        range(p, "squat", 5, 5);
        p.workouts[0].exercises = vec!["leg_press".into()];
    });
    begin(&mut app);
    let squat = LiftAsk {
        exercise: "squat".into(),
        each: vec![reps(12), reps(12), reps(10)],
        ..Default::default()
    };
    let add = LiveAdd {
        lift: Some(squat),
        ..Default::default()
    };
    edit(&mut app, false, Kind::Add(add)).unwrap();
    assert_eq!(laid(&app, "squat"), [(190.0, 12), (190.0, 12), (190.0, 10)]);
}

/// A session done at reps its plan doesn't have counts for the way that
/// has them: today's alone doesn't, and one kept does.
#[test]
fn a_session_counts_for_the_way_it_was_done() {
    let heavy = SetAsk {
        weight: Some(255.0),
        ..reps(2)
    };
    let light = SetAsk {
        weight: Some(155.0),
        ..reps(10)
    };
    for (keep, ask, next) in [(false, heavy, (240.0, 5)), (true, light, (160.0, 10))] {
        let mut app = app_with(&[("squat", 225.0)], |p| progression(p, "squat", linear()));
        begin(&mut app);
        finish_and_plan(&mut app);
        assert_eq!(laid(&app, "squat"), [(235.0, 5); 3]);
        edit(&mut app, keep, adjust("squat", ask)).unwrap();
        assert_eq!(sessions(&mut app, "squat", 1), [[next; 3]]);
    }
}

#[test]
fn what_the_workout_says_already_is_what_changes_in_a_phase() {
    let phase = |id: &str, sets| Phase {
        id: id.into(),
        name: id.into(),
        weeks: 4,
        scale: 1.0,
        settings: Settings {
            sets,
            ..Default::default()
        },
        lifts: Default::default(),
    };
    let mut app = app_with(&[("squat", 200.0)], |p| {
        p.phases = vec![phase("volume", None), phase("strength", Some(3))];
        p.workouts[0].lifts.insert(
            "squat".into(),
            Settings {
                sets: Some(5),
                ..Default::default()
            },
        );
    });
    begin(&mut app);
    let said = edit(&mut app, true, counted("squat", 4)).unwrap();
    assert!(said.lines.is_empty(), "{:?}", said.lines);
    finish_and_plan(&mut app);
    assert_eq!(sets_now(&app, "squat").len(), 4);
}

#[test]
fn timed_then_back_to_reps_climbs_again() {
    let mut app = app_with(&[("squat", 200.0)], |p| progression(p, "squat", linear()));
    begin(&mut app);
    let timed = SetAsk {
        measure: Some(Measure::Seconds as i32),
        weight: Some(95.0),
        ..reps(30)
    };
    edit(&mut app, true, adjust("squat", timed)).unwrap();
    finish_and_plan(&mut app);
    assert_eq!(laid(&app, "squat"), [(95.0, 30); 3]);
    let back = SetAsk {
        measure: Some(Measure::Unspecified as i32),
        ..reps(5)
    };
    let said = edit(&mut app, true, adjust("squat", back)).unwrap();
    assert_eq!(
        said.lines,
        ["From now on its weight goes up with you again."]
    );
    let after = sessions(&mut app, "squat", 2);
    assert_eq!(after[1][0].0, after[0][0].0 + 5.0);
}

/// A cut after misses isn't a deload week: the weight made timed is the cut
/// one.
#[test]
fn a_lift_cut_after_misses_is_kept_at_what_it_was_cut_to() {
    let mut app = app_with(&[("squat", 200.0)], |p| {
        let cut = Progression::Linear {
            increment_lb: 5.0,
            deload_after_fails: 1,
            deload_factor: 0.8,
        };
        progression(p, "squat", cut);
    });
    import_session(&mut app, "squat", 200.0, 5, &[5, 5, 3], NOW - DAY);
    begin(&mut app);
    let timed = SetAsk {
        measure: Some(Measure::Seconds as i32),
        ..reps(30)
    };
    edit(&mut app, true, adjust("squat", timed)).unwrap();
    finish_and_plan(&mut app);
    assert_eq!(laid(&app, "squat"), [(160.0, 30); 3]);
}

/// A way of doing a lift taken up again is cut for the time since it was
/// last done, though the lift was done lately another way.
#[test]
fn a_way_taken_up_again_is_cut_for_its_time_off() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "squat", 300.0, 5, &[5, 5, 5], NOW - 120 * DAY);
    for days in [90, 60, 50, 30, 20, 2] {
        import_session(&mut app, "squat", 135.0, 10, &[10, 10, 7], NOW - days * DAY);
    }
    let mut p = current(&app);
    progression(&mut p, "squat", linear());
    range(&mut p, "squat", 5, 5);
    set_program(&mut app, &p);
    let weight = plan(&app, "squat").weight;
    assert!((200.0..300.0).contains(&weight), "{weight}");
}

#[test]
fn reps_of_a_cycle_leave_its_scheme_alone() {
    let mut app = app_with(&[("squat", 200.0)], |p| {
        let steps = vec![schlift_core::program::CycleStep {
            sets: 4,
            reps: 5,
            fraction: 0.7,
        }];
        progression(p, "squat", Progression::Cycle { steps });
        p.exercises.update("squat", |e| {
            e.settings.scheme = Some("top_backoff".into());
        });
    });
    begin(&mut app);
    let before = laid(&app, "squat");
    edit(&mut app, true, adjust("squat", reps(3))).unwrap();
    assert_eq!(sessions(&mut app, "squat", 1), [before]);
}

#[test]
fn a_lift_finding_its_weight_takes_what_its_sets_will_be() {
    let mut app = App::new();
    let mut p = (*Program::builtin()).clone();
    p.workouts = vec![serde_json::from_value(json!({
        "id": "a", "name": "A", "exercises": ["squat"], "rotation": true, "notes": "",
        "groups": [], "lifts": {}, "settings": {}
    }))
    .unwrap()];
    onboard(&mut app, WeightUnit::Lb);
    set_program(&mut app, &p);
    begin(&mut app);
    let rests = |app: &App| -> Vec<i32> {
        let record = app.account.workout(&app.account.active_workout_id).unwrap();
        let sets = record.proposed_sets.iter();
        let tests = sets.filter(|s| s.calibration && !s.cancelled);
        tests.map(|s| s.rest_seconds).collect()
    };
    let before = rests(&app);
    assert_eq!(before.len(), 1);
    let rest = SetAsk {
        rest_seconds: Some(210),
        ..Default::default()
    };
    // Its test is as it was; the sets after it are as asked.
    let asked = SetAsk {
        reps: Some(3),
        ..rest
    };
    edit(&mut app, false, adjust("squat", asked)).unwrap();
    assert_eq!(rests(&app), before);
    let heavier = SetAsk {
        weight: Some(95.0),
        ..Default::default()
    };
    edit(&mut app, false, adjust("squat", heavier)).unwrap();
}

#[test]
fn the_last_warmup_rests_as_the_sets_after_it_do() {
    let mut app = app_with(&[("squat", 200.0)], |_| {});
    begin(&mut app);
    let warmups = |app: &App| -> Vec<i32> {
        let record = app.account.workout(&app.account.active_workout_id).unwrap();
        let sets = record.proposed_sets.iter().filter(|s| s.warmup);
        sets.map(|s| s.rest_seconds).collect()
    };
    let before = warmups(&app);
    let rest = SetAsk {
        rest_seconds: Some(235),
        ..Default::default()
    };
    edit(&mut app, false, adjust("squat", rest)).unwrap();
    let after = warmups(&app);
    assert_eq!(after.last(), Some(&235));
    assert_eq!(after[..after.len() - 1], before[..before.len() - 1]);
}

/// A by-hand number's place in the history stays when its sets come back.
#[test]
fn a_by_hand_number_of_sets_comes_back_with_its_date() {
    let mut app = app_with(&[("squat", 135.0)], |p| progression(p, "squat", linear()));
    app.call()
        .set_override(SetOverrideRequest {
            exercise: "squat".into(),
            weight: 135.0,
            reps: 5,
            sets: Some(3),
        })
        .unwrap();
    begin(&mut app);
    sessions(&mut app, "squat", 4);
    let before = plan(&app, "squat").weight;
    assert!(before > 150.0, "{before}");
    let over = app.account.overrides["squat"].clone();
    // One call's second change goes on from the first.
    let workout_id = app.account.active_workout_id.clone();
    let last = nth(&app, "squat", 1, amrap());
    let edits = [counted("squat", 5), last]
        .map(|kind| LiveEdit {
            kind: Some(kind),
            keep: None,
        })
        .to_vec();
    let said = app
        .call()
        .edit_live(EditLiveRequest {
            workout_id,
            edits,
            keep: true,
            check: false,
        })
        .unwrap();
    assert_eq!(here(&app, "squat").unwrap().sets, Some(5));
    revert(&mut app, &said).unwrap();
    assert_eq!(app.account.overrides["squat"], over);
    assert_eq!(plan(&app, "squat").weight, before);
}

/// A second way of laying its sets out taken back is the first again, made
/// though no session was done with it.
#[test]
fn a_layout_replaced_comes_back() {
    let mut app = app_with(&[("squat", 200.0)], |_| {});
    begin(&mut app);
    let set = nth(&app, "squat", 2, amrap());
    edit(&mut app, true, set).unwrap();
    let first = current(&app);
    let set = nth(&app, "squat", 1, amrap());
    let second = edit(&mut app, true, set).unwrap();
    revert(&mut app, &second).unwrap();
    let now = current(&app);
    assert_eq!(now.workouts, first.workouts);
    let made = first.schemes.iter().filter(|(_, s)| !s.like.is_empty());
    for (name, scheme) in made {
        assert_eq!(now.schemes.get(name), Some(scheme));
    }
}

#[test]
fn a_formula_reads_the_new_variables_once_every_app_does() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let mut p = current(&app);
    let formula = |own: &str, weight: &str| -> Progression {
        let lets = if own.is_empty() {
            json!({})
        } else {
            json!({"max_now": own})
        };
        let f = json!({"kind": "formula", "let": lets, "reps": "5", "weight": weight, "note": ""});
        serde_json::from_value(f).unwrap()
    };
    progression(&mut p, "squat", formula("", "max_now * 0.8"));
    let mut set = |set_options: bool| {
        let mut call = app.call();
        call.set_options = set_options;
        call.set_program(SetProgramRequest {
            program_json: p.to_json(),
            ..Default::default()
        })
    };
    let error = set(false).unwrap_err().to_string();
    assert!(error.contains("max_now"), "{error}");
    set(true).unwrap();
    // A programme from before may have named one of its own so.
    progression(&mut p, "squat", formula("100", "max_now"));
    let (_, problems) = schlift_core::program::validate(&p.to_json());
    assert!(problems.iter().all(|p| !p.error), "{problems:?}");
}

/// The default progression goes on up whichever set is the heavy one.
#[test]
fn a_lift_with_one_set_lighter_or_heavier_still_climbs() {
    for (set, change) in [(2, 0.9), (0, 1.1)] {
        let mut app = app_with(&[("squat", 225.0)], |p| range(p, "squat", 8, 12));
        begin(&mut app);
        let now = laid(&app, "squat")[0].0;
        let to = (now * change / 5.0).round() * 5.0;
        let one = nth(&app, "squat", set, weighing(to));
        edit(&mut app, true, one).unwrap();
        let after = sessions(&mut app, "squat", 10);
        let main = |sets: &Vec<(f32, i32)>| sets[1];
        let work = |(w, r): (f32, i32)| w * (1.0 + r as f32 / 30.0);
        assert!(
            work(main(&after[9])) > work(main(&after[0])) * 1.03,
            "set {set}: {after:?}"
        );
        let share = after[9][set].0 / main(&after[9]).0;
        assert!((share - change).abs() < 0.05, "set {set}: {after:?}");
    }
}

/// One set kept heavier in one workout leaves the lift's weight in another.
#[test]
fn a_heavier_set_kept_here_stays_out_of_other_workouts() {
    let mut app = app_with(&[("squat", 200.0)], |p| {
        progression(p, "squat", linear());
        let mut b = p.workouts[0].clone();
        b.id = "b".into();
        b.name = "B".into();
        p.workouts.push(b);
    });
    begin(&mut app);
    let heavier = nth(&app, "squat", 2, weighing(235.0));
    edit(&mut app, true, heavier).unwrap();
    finish(&mut app, 0);
    begin_in(&mut app, "b");
    assert_eq!(laid(&app, "squat"), [(210.0, 5); 3]);
}

/// One set's weight for today isn't what the lift goes on from.
#[test]
fn one_sets_weight_for_today_leaves_the_next_plan() {
    let mut app = app_with(&[("squat", 200.0)], |p| progression(p, "squat", linear()));
    begin(&mut app);
    let heavier = nth(&app, "squat", 0, weighing(240.0));
    edit(&mut app, false, heavier).unwrap();
    assert_eq!(sessions(&mut app, "squat", 1), [[(210.0, 5); 3]]);
}

/// Reps kept that were too many for today's weight: the next plan is the
/// weight for them, not the same miss again.
#[test]
fn reps_kept_and_missed_take_their_own_weight() {
    let mut app = app_with(&[("squat", 210.0)], |p| progression(p, "squat", linear()));
    begin(&mut app);
    let ten = LiftAsk {
        exercise: "squat".into(),
        all: Some(reps(10)),
        ..Default::default()
    };
    edit(&mut app, true, Kind::Adjust(ten)).unwrap();
    assert_eq!(laid(&app, "squat"), [(215.0, 10); 3]);
    finish(&mut app, 3);
    begin(&mut app);
    let next = laid(&app, "squat");
    assert!(next.iter().all(|(w, r)| *w < 205.0 && *r == 10), "{next:?}");
}

/// A push-up put in a squat's place is done at its own reps: there is no
/// weight to make up for the squat's.
#[test]
fn a_bodyweight_lift_swapped_in_keeps_its_own_reps() {
    let mut app = app_with(&[("squat", 200.0)], |p| {
        progression(p, "squat", linear());
        range(p, "push_up", 10, 15);
    });
    begin(&mut app);
    let to = LiveSwap {
        exercise: "squat".into(),
        lift: Some(LiftAsk {
            exercise: "push_up".into(),
            ..Default::default()
        }),
    };
    edit(&mut app, true, Kind::Swap(to)).unwrap();
    let sets = laid(&app, "push_up");
    assert!(
        sets.len() == 3 && sets.iter().all(|(_, r)| *r >= 10),
        "{sets:?}"
    );
}

/// One set's weight in a lighter week is a share of a cut weight: it is for
/// today, and the weeks after go on as they were.
#[test]
fn one_sets_weight_in_a_lighter_week_is_for_today() {
    let mut app = app_with(&[("squat", 200.0)], |p| {
        progression(p, "squat", linear());
        p.phases = vec![Phase {
            id: "easy".into(),
            name: "Easy".into(),
            weeks: 1,
            scale: 0.6,
            settings: Settings::default(),
            lifts: Default::default(),
        }];
    });
    begin(&mut app);
    assert!(laid(&app, "squat")[0].0 < 150.0);
    let one = nth(&app, "squat", 2, weighing(150.0));
    let said = edit(&mut app, true, one).unwrap();
    assert_eq!(
        said.lines,
        ["This is a lighter week, so the weight is just for today."]
    );
    assert_eq!(laid(&app, "squat")[2].0, 150.0);
    assert!(here(&app, "squat").is_none(), "nothing kept");
}

/// Whatever weight one set is kept at, taking it back takes it back.
#[test]
fn any_weight_kept_is_taken_back() {
    for step in 0..40 {
        let mut app = app_with(&[("squat", 200.0)], |p| progression(p, "squat", linear()));
        begin(&mut app);
        let before = app.account.program.clone();
        let one = nth(&app, "squat", 2, weighing(120.0 + 5.0 * step as f32));
        let said = edit(&mut app, true, one).unwrap();
        if said.kept.is_empty() {
            continue;
        }
        assert_ne!(app.account.program, before);
        revert(&mut app, &said).unwrap();
        let (now, was) = (here(&app, "squat"), before.workouts[0].lifts.get("squat"));
        assert_eq!(
            now.and_then(|s| s.scheme.clone()),
            was.and_then(|s| s.scheme.clone()),
            "{step}"
        );
    }
}

/// The top set of each scheme that has one, for today: the lift goes on as
/// if it hadn't been. Kept, the others go on as they were too.
#[test]
fn a_top_sets_weight_leaves_the_other_sets_where_they_were() {
    let progressions = [linear(), double(), Progression::EstimatedMax];
    for scheme in ["top_backoff", "pyramid", "plus_set"] {
        for by in &progressions {
            for (keep, change) in [(false, 1.1), (false, 0.9), (true, 1.1), (true, 0.9)] {
                let case = format!("{scheme} {by:?} kept {keep} at {change}");
                let start = || {
                    let mut app = app_with(&[("squat", 200.0)], |p| {
                        progression(p, "squat", by.clone());
                        range(p, "squat", 5, 8);
                        p.exercises
                            .update("squat", |e| e.settings.scheme = Some(scheme.into()));
                    });
                    begin(&mut app);
                    finish_and_plan(&mut app);
                    app
                };
                let mut plain = start();
                let expected = sessions(&mut plain, "squat", 3);
                let mut app = start();
                let now = laid(&app, "squat");
                let top = (0..now.len())
                    .max_by(|a, b| now[*a].0.total_cmp(&now[*b].0))
                    .unwrap();
                let to = (now[top].0 * change / 5.0).round() * 5.0;
                let one = nth(&app, "squat", top, weighing(to));
                edit(&mut app, keep, one).unwrap();
                for (got, want) in sessions(&mut app, "squat", 3).iter().zip(&expected) {
                    for (i, (g, w)) in got.iter().zip(want).enumerate() {
                        let own = keep && i == top;
                        let target = if own { w.0 * change } else { w.0 };
                        // A heavy set done shows a stronger lifter.
                        let shown = matches!(by, Progression::EstimatedMax) && change > 1.0;
                        let (down, up) = (7.6, if shown { 20.0 } else { 7.6 });
                        assert!(
                            g.0 >= target - down && g.0 <= target + up,
                            "{case}: {got:?}, not {want:?}"
                        );
                    }
                }
            }
        }
    }
}

/// Every set moved, in one go or one after another, moves the lift: up a
/// step a session from there, not twice.
#[test]
fn every_set_moved_moves_the_lift_once() {
    let cases: [[f32; 3]; 5] = [
        [230.0; 3],
        [180.0; 3],
        [240.0, 230.0, 220.0],
        [190.0, 185.0, 180.0],
        [220.0, 190.0, 180.0],
    ];
    for to in cases {
        for at_once in [true, false] {
            let mut app = app_with(&[("squat", 200.0)], |p| progression(p, "squat", linear()));
            begin(&mut app);
            if at_once {
                edit(&mut app, true, each("squat", to.map(weighing).to_vec())).unwrap();
            } else {
                for (i, w) in to.iter().enumerate() {
                    let one = nth(&app, "squat", i, weighing(*w));
                    edit(&mut app, true, one).unwrap();
                }
            }
            for (n, sets) in sessions(&mut app, "squat", 4).iter().enumerate() {
                for (set, was) in sets.iter().zip(to) {
                    let up = set.0 - was - 5.0 * (n as f32 + 1.0);
                    assert!(up.abs() <= 5.0, "{to:?} at once {at_once}: {sets:?}");
                }
            }
        }
    }
}

/// Sets changed for today and sets kept, in any order: only the kept ones
/// are there next time, and only once.
#[test]
fn todays_sets_and_kept_ones_in_one_workout_dont_mix() {
    // (the sets as changed, whether each is kept, the next session)
    let cases = [
        (
            [230.0, 230.0, 230.0],
            [false, false, true],
            [215.0, 215.0, 235.0],
        ),
        (
            [230.0, 230.0, 230.0],
            [true, false, false],
            [235.0, 215.0, 215.0],
        ),
        (
            [170.0, 170.0, 190.0],
            [false, false, true],
            [215.0, 215.0, 195.0],
        ),
        (
            [230.0, 230.0, 230.0],
            [false, false, false],
            [235.0, 235.0, 235.0],
        ),
    ];
    for (to, keep, next) in cases {
        for order in [[0, 1, 2], [2, 1, 0], [1, 2, 0]] {
            let mut app = app_with(&[("squat", 205.0)], |p| progression(p, "squat", linear()));
            begin(&mut app);
            assert_eq!(laid(&app, "squat"), [(210.0, 5); 3]);
            for i in order {
                let one = nth(&app, "squat", i, weighing(to[i]));
                edit(&mut app, keep[i], one).unwrap();
            }
            let sets = &sessions(&mut app, "squat", 1)[0];
            for (set, want) in sets.iter().zip(next) {
                let off = (set.0 - want).abs();
                assert!(off <= 5.0, "{to:?} {keep:?} {order:?}: {sets:?}");
            }
        }
    }
}

fn schemed(scheme: &str, by: Progression) -> App {
    app_with(&[("squat", 205.0)], |p| {
        progression(p, "squat", by);
        range(p, "squat", 5, 8);
        p.exercises
            .update("squat", |e| e.settings.scheme = Some(scheme.into()));
    })
}

/// The whole lift moved, then its top set put back, kept: the lift stays
/// where it was moved to.
#[test]
fn the_top_set_put_back_leaves_the_lift_where_it_was_moved() {
    let mut app = schemed("top_backoff", linear());
    begin(&mut app);
    let was = laid(&app, "squat");
    edit(&mut app, false, adjust("squat", weighing(was[0].0 + 20.0))).unwrap();
    let back = nth(&app, "squat", 0, weighing(was[0].0));
    edit(&mut app, true, back).unwrap();
    let moved = laid(&app, "squat");
    let next = &sessions(&mut app, "squat", 1)[0];
    for (now, then) in next.iter().zip(&moved) {
        assert!(
            (now.0 - then.0 - 5.0).abs() <= 5.0,
            "{moved:?} then {next:?}"
        );
    }
}

/// One more set goes on the back-offs, not the top set.
#[test]
fn a_set_added_after_a_back_off_was_changed_is_a_back_off() {
    let mut app = schemed("top_backoff", linear());
    begin(&mut app);
    let was = laid(&app, "squat");
    let third = nth(&app, "squat", 2, weighing(was[2].0 + 20.0));
    edit(&mut app, true, third).unwrap();
    edit(&mut app, true, counted("squat", 4)).unwrap();
    let next = &sessions(&mut app, "squat", 1)[0];
    assert_eq!(next.len(), 4);
    assert!(next[1..].iter().all(|s| s.0 < next[0].0 - 5.0), "{next:?}");
}

/// A lighter top set kept leaves every set a share of the lift's weight:
/// the default progression still goes up.
#[test]
fn a_lighter_top_set_still_climbs() {
    for scheme in ["top_backoff", "pyramid", "plus_set"] {
        let mut app = schemed(scheme, Progression::EstimatedMax);
        begin(&mut app);
        let now = laid(&app, "squat");
        let top = (0..now.len())
            .max_by(|a, b| now[*a].0.total_cmp(&now[*b].0))
            .unwrap();
        let lighter = nth(&app, "squat", top, weighing(now[top].0 - 20.0));
        edit(&mut app, true, lighter).unwrap();
        let after = sessions(&mut app, "squat", 8);
        let work = |sets: &Vec<(f32, i32)>| sets[top].0 * (1.0 + sets[top].1 as f32 / 30.0);
        assert!(
            work(&after[7]) > work(&after[0]) * 1.03,
            "{scheme}: {after:?}"
        );
        assert!(
            work(&after[7]) < work(&after[0]) * 1.3,
            "{scheme}: {after:?}"
        );
    }
}

/// A heavier set and the others, all nudged up: the lift goes on from there.
#[test]
fn every_set_nudged_up_again_goes_on_up() {
    for by in [linear(), double(), Progression::EstimatedMax] {
        let mut app = app_with(&[("squat", 205.0)], |p| {
            progression(p, "squat", by.clone());
            range(p, "squat", 5, 8);
        });
        begin(&mut app);
        let heavier = nth(&app, "squat", 2, weighing(250.0));
        edit(&mut app, true, heavier).unwrap();
        finish_and_plan(&mut app);
        let up: Vec<SetAsk> = laid(&app, "squat")
            .iter()
            .map(|s| weighing(s.0 + 10.0))
            .collect();
        edit(&mut app, true, each("squat", up)).unwrap();
        let now = laid(&app, "squat");
        let next = &sessions(&mut app, "squat", 1)[0];
        for (then, was) in next.iter().zip(&now) {
            assert!(then.0 >= was.0 - 2.6, "{by:?}: {now:?} then {next:?}");
            assert!(then.0 <= was.0 + 20.0, "{by:?}: {now:?} then {next:?}");
        }
    }
}

/// On light dumbbells a set one step up is still one set's own weight.
#[test]
fn a_light_dumbbell_set_for_today_is_only_for_today() {
    let mut app = app_with(&[("lateral_raise", 15.0)], |p| {
        progression(p, "lateral_raise", linear())
    });
    begin(&mut app);
    let now = laid(&app, "lateral_raise")[0].0;
    let mut plain = app_with(&[("lateral_raise", 15.0)], |p| {
        progression(p, "lateral_raise", linear())
    });
    begin(&mut plain);
    let one = nth(&app, "lateral_raise", 0, weighing(now + 2.5));
    edit(&mut app, false, one).unwrap();
    assert_eq!(
        sessions(&mut app, "lateral_raise", 2),
        sessions(&mut plain, "lateral_raise", 2)
    );
}

/// A lift with a heavier set kept can be taken out and put back some other
/// way than its own.
#[test]
fn a_lift_with_a_heavier_set_goes_back_in() {
    let mut app = app_with(&[("squat", 200.0), ("bench_press", 150.0)], |p| {
        progression(p, "squat", linear())
    });
    begin(&mut app);
    let heavier = nth(&app, "squat", 0, weighing(235.0));
    edit(&mut app, true, heavier).unwrap();
    finish_and_plan(&mut app);
    edit(&mut app, false, Kind::Remove("squat".into())).unwrap();
    let every = SetAsk {
        every_seconds: Some(60),
        ..Default::default()
    };
    let add = LiveAdd {
        lift: Some(LiftAsk {
            exercise: "squat".into(),
            all: Some(every),
            ..Default::default()
        }),
        ..Default::default()
    };
    edit(&mut app, false, Kind::Add(add)).unwrap();
    assert!(laid(&app, "squat")[0].0 > laid(&app, "squat")[1].0);
}

/// One set kept heavier, then another corrected to a lighter weight: the set
/// done as planned still says what the lift goes on from.
#[test]
fn a_corrected_set_doesnt_drag_the_lift_down_after_a_kept_change() {
    // (which sets are corrected, to what, the next session)
    let cases: [(&[usize], f32, [f32; 3]); 4] = [
        (&[1], 190.0, [215.0, 215.0, 225.0]),
        (&[0], 190.0, [215.0, 215.0, 225.0]),
        (&[0, 1], 190.0, [195.0, 195.0, 205.0]),
        (&[1], 230.0, [235.0, 235.0, 245.0]),
    ];
    for (corrected, to, next) in cases {
        let mut app = app_with(&[("squat", 205.0)], |p| progression(p, "squat", linear()));
        begin(&mut app);
        let heavier = nth(&app, "squat", 2, weighing(220.0));
        edit(&mut app, true, heavier).unwrap();
        for i in corrected {
            let active = app.account.active_workout().unwrap().clone();
            let sets: Vec<_> = active
                .proposed_sets
                .iter()
                .filter(|s| s.is_working() && s.exercise == "squat")
                .collect();
            let done = mutation(Mutation::CompleteSet(CompleteSetRequest {
                workout_id: active.workout.id.clone(),
                proposed_set_id: sets[*i].id.clone(),
                actual_reps: sets[*i].target_reps,
                actual_weight: to,
                completed_at_ms: app.now_ms + 1000 * (*i as i64 + 1),
            }));
            app.call()
                .append_workout_mutations(AppendWorkoutMutationsRequest {
                    mutations: vec![done],
                })
                .unwrap();
        }
        let sets = &sessions(&mut app, "squat", 1)[0];
        let weights: Vec<f32> = sets.iter().map(|s| s.0).collect();
        assert_eq!(weights, next, "{corrected:?} to {to}");
    }
}

/// Every set kept at a weight of its own, then lifted at another: the lift
/// goes on from what was lifted.
#[test]
fn what_is_lifted_after_every_set_is_kept_is_what_counts() {
    for (kept, lifted, next) in [
        (225.0, 225.0, 230.0),
        (225.0, 205.0, 210.0),
        (225.0, 245.0, 250.0),
        (180.0, 160.0, 165.0),
    ] {
        let mut app = app_with(&[("squat", 200.0)], |p| progression(p, "squat", linear()));
        begin(&mut app);
        for i in 0..3 {
            let one = nth(&app, "squat", i, weighing(kept));
            edit(&mut app, true, one).unwrap();
        }
        let active = app.account.active_workout().unwrap().clone();
        let sets = active.proposed_sets.iter().filter(|s| s.is_working());
        let mutations = sets
            .enumerate()
            .map(|(i, set)| {
                mutation(Mutation::CompleteSet(CompleteSetRequest {
                    workout_id: active.workout.id.clone(),
                    proposed_set_id: set.id.clone(),
                    actual_reps: set.target_reps,
                    actual_weight: lifted,
                    completed_at_ms: app.now_ms + 200_000 * (i as i64 + 1),
                }))
            })
            .collect();
        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest { mutations })
            .unwrap();
        assert_eq!(sessions(&mut app, "squat", 1)[0], [(next, 5); 3]);
    }
}

/// A lift added with sets of its own keeps one's weight as any other does.
#[test]
fn a_set_of_a_lift_just_added_keeps_its_weight() {
    let mut app = app_with(&[("squat", 200.0), ("bench_press", 150.0)], |p| {
        progression(p, "bench_press", linear())
    });
    begin(&mut app);
    edit(&mut app, false, Kind::Remove("bench_press".into())).unwrap();
    let add = LiveAdd {
        lift: Some(LiftAsk {
            exercise: "bench_press".into(),
            all: Some(SetAsk {
                every_seconds: Some(60),
                ..Default::default()
            }),
            ..Default::default()
        }),
        ..Default::default()
    };
    edit(&mut app, true, Kind::Add(add)).unwrap();
    let was = laid(&app, "bench_press")[0].0;
    let one = nth(&app, "bench_press", 0, weighing(was + 15.0));
    edit(&mut app, true, one).unwrap();
    let next = &sessions(&mut app, "bench_press", 1)[0];
    assert!(next[0].0 >= next[1].0 + 10.0, "{next:?}");
}

/// Backed off the top set for the day: the next workout is no heavier than
/// the one it was too heavy in.
#[test]
fn a_top_set_backed_off_doesnt_send_the_lift_up() {
    for scheme in ["top_backoff", "pyramid", "plus_set"] {
        let mut app = schemed(scheme, linear());
        begin(&mut app);
        let was = laid(&app, "squat");
        let top = (0..was.len())
            .max_by(|a, b| was[*a].0.total_cmp(&was[*b].0))
            .unwrap();
        let lighter = nth(&app, "squat", top, weighing(was[top].0 - 20.0));
        edit(&mut app, false, lighter).unwrap();
        assert_eq!(sessions(&mut app, "squat", 1)[0], was, "{scheme}");
    }
}

fn lift(exercise: &str) -> LiftAsk {
    LiftAsk {
        exercise: exercise.into(),
        ..Default::default()
    }
}

fn names(lifts: &[&str]) -> LiftNames {
    LiftNames {
        exercises: lifts.iter().map(|l| l.to_string()).collect(),
    }
}

fn three_lifts() -> App {
    let mut app = app_with(
        &[("squat", 200.0), ("leg_curl", 80.0), ("calf_raise", 90.0)],
        |_| {},
    );
    import_session(&mut app, "bench_press", 120.0, 5, &[5, 5, 5], NOW - 2 * DAY);
    begin(&mut app);
    app
}

/// The first set of `exercise` still to do, done as planned.
fn do_next(app: &mut App, exercise: &str) {
    let record = app.account.active_workout().unwrap();
    let set = record
        .proposed_sets
        .iter()
        .find(|s| {
            s.exercise == exercise
                && !s.cancelled
                && !record
                    .completed_sets
                    .iter()
                    .any(|c| c.proposed_set_id == s.id)
        })
        .unwrap()
        .clone();
    app.now_ms += 60_000;
    let done = complete_set(&set, set.target_reps, set.target_weight, app.now_ms);
    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![done],
        })
        .unwrap();
}

/// Every kind of change, for today and from now on, taken back with sets
/// done before it and after: the workout is as the log without it makes it,
/// and the programme as it was.
#[test]
fn any_change_taken_back_is_as_if_it_was_never_made() {
    let kinds = |app: &App| -> Vec<Kind> {
        let paced = SetAsk {
            weight: Some(150.0),
            reps: Some(8),
            rest_seconds: Some(200),
            rep_ms: Some(4000),
            ..Default::default()
        };
        vec![
            adjust("leg_curl", paced),
            counted("leg_curl", 6),
            counted("leg_curl", 1),
            nth(app, "leg_curl", 2, amrap()),
            Kind::Add(LiveAdd {
                lift: Some(lift("bench_press")),
                before: "leg_curl".into(),
            }),
            Kind::Swap(LiveSwap {
                exercise: "leg_curl".into(),
                lift: Some(lift("bench_press")),
            }),
            Kind::Remove("leg_curl".into()),
            Kind::Order(names(&["calf_raise", "leg_curl", "squat"])),
            Kind::Group(LiveGroup {
                between_seconds: None,
                exercises: vec!["leg_curl".into(), "calf_raise".into()],
                rest_seconds: 75,
            }),
            Kind::WarmupsOff("squat".into()),
        ]
    };
    for at in 0..kinds(&three_lifts()).len() {
        for keep in [false, true] {
            let mut app = three_lifts();
            do_next(&mut app, "squat");
            let kind = kinds(&app).remove(at);
            let told = format!("{kind:?}, keep {keep}");
            let program = app.account.program.clone();
            let before = app.account.active_workout().unwrap().clone();
            let said = edit(&mut app, keep, kind).unwrap();
            assert_ne!(*app.account.active_workout().unwrap(), before, "{told}");
            do_next(&mut app, "calf_raise");
            revert(&mut app, &said).unwrap_or_else(|e| panic!("{told}: {e}"));
            let without: Vec<Event> = app
                .log
                .iter()
                .filter(|e| !said.event_ids.contains(&e.id))
                .filter(|e| !matches!(e.fact, Fact::ChangeReverted(_)))
                .cloned()
                .collect();
            let never = Account::fold(&without);
            assert_eq!(
                app.account.active_workout(),
                never.active_workout(),
                "{told}"
            );
            assert_eq!(
                serde_json::from_str::<serde_json::Value>(&app.account.program.to_json()).unwrap(),
                serde_json::from_str::<serde_json::Value>(&program.to_json()).unwrap(),
                "{told}"
            );
            assert_eq!(
                app.account.active_workout().unwrap().completed_sets.len(),
                2
            );
            assert!(revert(&mut app, &said).is_err(), "{told}: once");
        }
    }
}

/// What was done or changed since on what the change made: it isn't taken
/// back, and nothing of it is.
#[test]
fn a_change_something_rests_on_is_not_taken_back() {
    type Then = fn(&mut App);
    let since: [Then; 5] = [
        |app| do_next(app, "bench_press"),
        |app| {
            let set = sets_now(app, "bench_press")[0].clone();
            let start = mutation(Mutation::StartSet(StartSetRequest {
                workout_id: set.workout_id,
                proposed_set_id: set.id,
                ..Default::default()
            }));
            app.call()
                .append_workout_mutations(AppendWorkoutMutationsRequest {
                    mutations: vec![start],
                })
                .unwrap();
        },
        |app| {
            edit(app, false, adjust("bench_press", weighing(95.0))).unwrap();
        },
        |app| {
            edit(app, false, Kind::Remove("bench_press".into())).unwrap();
        },
        |app| {
            let rest = SetAsk {
                rest_seconds: Some(45),
                ..Default::default()
            };
            edit(app, false, adjust("bench_press", rest)).unwrap();
        },
    ];
    for (i, then) in since.into_iter().enumerate() {
        for keep in [false, true] {
            let mut app = three_lifts();
            let add = Kind::Add(LiveAdd {
                lift: Some(lift("bench_press")),
                before: String::new(),
            });
            let said = edit(&mut app, keep, add).unwrap();
            then(&mut app);
            let before = app.account.clone();
            assert!(revert(&mut app, &said).is_err(), "{i}, keep {keep}");
            assert_eq!(app.account, before, "{i}, keep {keep}: nothing changed");
        }
    }
}

/// A new order names every lift: one the change added is left out of it.
#[test]
fn lifts_moved_since_stay_moved() {
    let mut app = three_lifts();
    let add = Kind::Add(LiveAdd {
        lift: Some(lift("bench_press")),
        before: String::new(),
    });
    let said = edit(&mut app, false, add).unwrap();
    let order = names(&["calf_raise", "squat", "bench_press", "leg_curl"]);
    edit(&mut app, false, Kind::Order(order)).unwrap();
    revert(&mut app, &said).unwrap();
    let mut lifts: Vec<String> = Vec::new();
    for set in &app.account.active_workout().unwrap().proposed_sets {
        if !lifts.contains(&set.exercise) {
            lifts.push(set.exercise.clone());
        }
    }
    assert_eq!(lifts, ["calf_raise", "squat", "leg_curl"]);
}

/// A value kept and then changed again is the newer change's: the older one
/// isn't taken back, in the workout either.
#[test]
fn a_kept_value_changed_again_is_not_put_back() {
    let mut app = three_lifts();
    let first = edit(&mut app, true, counted("squat", 4)).unwrap();
    edit(&mut app, true, counted("squat", 5)).unwrap();
    let before = app.account.clone();
    assert!(revert(&mut app, &first).is_err());
    assert_eq!(app.account, before);
}

/// No change is taken back until every app reads that, or once the workout
/// is over.
#[test]
fn a_change_is_taken_back_only_when_it_can_be() {
    let mut app = three_lifts();
    let said = edit(&mut app, false, counted("squat", 4)).unwrap();
    let request = RevertChangeRequest {
        program_id: String::new(),
        workout_id: app.account.active_workout_id.clone(),
        event_ids: said.event_ids.clone(),
        kept: Vec::new(),
    };
    {
        let mut call = app.call();
        call.revert_changes = false;
        assert!(call.revert_change(request.clone()).is_err());
    }
    finish(&mut app, 0);
    assert!(app.account.under_way.is_none());
    assert!(app.call().revert_change(request).is_err());
}

/// A snapshot holds what a change is taken back from.
#[test]
fn a_change_is_taken_back_after_a_snapshot() {
    let mut app = three_lifts();
    let said = edit(&mut app, false, counted("squat", 5)).unwrap();
    let bytes = schlift_core::snapshot::snapshot(&app.account, 9);
    let (mut restored, _) = schlift_core::snapshot::restore(&bytes).unwrap();
    assert_eq!(restored, app.account);
    revert(&mut app, &said).unwrap();
    restored.replay(app.log.last().unwrap());
    assert_eq!(restored, app.account);
}

fn last(app: &App) -> Option<LastChange> {
    let id = &app.account.active_workout_id;
    app.view().workout_response(id).unwrap().last_change
}

/// The last change is offered back while nothing rests on it, then the one
/// before it; what isn't a change is passed over.
#[test]
fn the_last_change_is_offered_while_it_can_be_taken_back() {
    let mut app = three_lifts();
    assert_eq!(last(&app), None);
    let swap = |from: &str, to: &str| {
        Kind::Swap(LiveSwap {
            exercise: from.into(),
            lift: Some(lift(to)),
        })
    };
    edit(&mut app, false, counted("squat", 5)).unwrap();
    edit(&mut app, false, swap("leg_curl", "bench_press")).unwrap();
    let swapped = last(&app).unwrap();
    assert_eq!(swapped.kind(), LastChangeKind::Swapped);
    assert_eq!(
        (swapped.exercise.as_str(), swapped.instead_of.as_str()),
        ("bench_press", "leg_curl")
    );
    // A set done elsewhere, and the rest after it made longer, change
    // nothing of that.
    do_next(&mut app, "calf_raise");
    let done = app.account.active_workout().unwrap().completed_sets[0].clone();
    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![mutation(Mutation::PlanSets(PlanSetsRequest {
                workout_id: done.workout_id.clone(),
                sets: vec![SetPlan {
                    proposed_set_id: done.proposed_set_id.clone(),
                    rest_seconds: Some(300),
                    ..Default::default()
                }],
                lifts: Vec::new(),
            }))],
        })
        .unwrap();
    assert_eq!(last(&app), Some(swapped.clone()));
    // Taken back, the one before it is next.
    let workout_id = app.account.active_workout_id.clone();
    app.call()
        .revert_change(RevertChangeRequest {
            program_id: String::new(),
            workout_id,
            event_ids: swapped.event_ids,
            kept: Vec::new(),
        })
        .unwrap();
    let sets = last(&app).unwrap();
    assert_eq!(sets.kind(), LastChangeKind::Sets);
    assert_eq!(
        (sets.exercise.as_str(), sets.fields),
        ("squat", vec!["sets".to_string()])
    );
    // A set of the lift swapped in done, it can't be.
    edit(&mut app, false, swap("leg_curl", "bench_press")).unwrap();
    do_next(&mut app, "bench_press");
    assert_eq!(last(&app), None);
    finish(&mut app, 0);
    let id = app.account.workouts.last().unwrap().workout.id.clone();
    assert_eq!(app.view().workout_response(&id).unwrap().last_change, None);
}

/// A change of `ops` sent and accepted.
fn accept(app: &mut App, ops: Vec<ChangeOp>) {
    let proposed = ChangeProposed {
        ops,
        from: "person:Sam".into(),
        from_name: "Sam".into(),
        via: "Claude".into(),
        ..Default::default()
    };
    let change_id = app.call().propose_change(proposed, "").unwrap();
    app.call()
        .answer_change(AnswerChangeRequest {
            change_id,
            accept: true,
            ..Default::default()
        })
        .unwrap();
}

/// All a change they accepted did is taken back at once, whatever it did; one
/// that set the programme too isn't offered, as only half of it would go.
#[test]
fn an_accepted_change_is_taken_back_whole() {
    let mut app = three_lifts();
    app.now_ms += 1000;
    let id = app.account.active_workout_id.clone();
    let before = app.account.active_workout().unwrap().proposed_sets.clone();
    let remove = |lift: &str| {
        mutation(Mutation::RemoveExercise(RemoveExerciseRequest {
            workout_id: id.clone(),
            exercise: lift.into(),
        }))
    };
    let today = ChangeOp::Workout {
        workout_id: id.clone(),
        mutations: vec![remove("leg_curl"), remove("calf_raise")],
    };
    accept(&mut app, vec![today.clone()]);
    let said = last(&app).unwrap();
    assert_eq!(said.kind(), LastChangeKind::Accepted);
    assert_eq!(said.event_ids.len(), 2);
    let taken_back = RevertChangeRequest {
        program_id: String::new(),
        workout_id: id.clone(),
        event_ids: said.event_ids,
        kept: Vec::new(),
    };
    app.call().revert_change(taken_back).unwrap();
    let after = &app.account.active_workout().unwrap().proposed_sets;
    assert_eq!(*after, before);
    app.now_ms += 1000;
    let weight = ChangeOp::SetWeight(OverrideSet {
        exercise: "squat".into(),
        weight: 100.0,
        reps: 5,
        ..Default::default()
    });
    let programme = |app: &App, sets| {
        let mut p = current(app);
        p.defaults.sets = sets;
        ChangeOp::SetProgram {
            program: schlift_core::program::ProgramRef::new(p),
            edits: Vec::new(),
            note: String::new(),
        }
    };
    // The programme it set goes back with it, unless another was set since.
    let was = current(&app);
    let both = vec![programme(&app, 7), today.clone()];
    accept(&mut app, both);
    assert_eq!(current(&app).defaults.sets, 7);
    let said = last(&app).unwrap();
    assert_ne!(said.program_id, "");
    let taken_back = RevertChangeRequest {
        program_id: said.program_id,
        workout_id: id.clone(),
        event_ids: said.event_ids,
        kept: Vec::new(),
    };
    app.now_ms += 1000;
    app.call().revert_change(taken_back.clone()).unwrap();
    assert_eq!(current(&app), was);
    assert_eq!(app.account.active_workout().unwrap().proposed_sets, before);
    assert!(app.call().revert_change(taken_back).is_err());
    app.now_ms += 1000;
    let both = vec![programme(&app, 8), today.clone()];
    accept(&mut app, both);
    app.now_ms += 1000;
    let mut p = current(&app);
    p.defaults.sets = 4;
    set_program(&mut app, &p);
    assert_eq!(last(&app), None);
    app.now_ms += 1000;
    accept(&mut app, vec![weight]);
    assert_eq!(last(&app), None);
}

/// Told its weight and its sets, a lift has nothing left to find.
#[test]
fn a_lift_finding_its_weight_takes_its_sets_with_a_weight() {
    let mut app = three_lifts();
    let sets = |weight| {
        Kind::Adjust(LiftAsk {
            exercise: "romanian_deadlift".into(),
            sets: Some(3),
            all: Some(SetAsk {
                weight,
                reps: Some(8),
                ..Default::default()
            }),
            ..Default::default()
        })
    };
    let add = Kind::Add(LiveAdd {
        lift: Some(lift("romanian_deadlift")),
        before: "leg_curl".into(),
    });
    edit(&mut app, false, add).unwrap();
    let order = |app: &App| {
        let mut lifts: Vec<String> = Vec::new();
        for s in &app.account.active_workout().unwrap().proposed_sets {
            if !s.cancelled && !lifts.contains(&s.exercise) {
                lifts.push(s.exercise.clone());
            }
        }
        lifts
    };
    let was = order(&app);
    edit(&mut app, false, sets(None)).unwrap();
    test_set(&app, "romanian_deadlift");
    edit(&mut app, false, sets(Some(95.0))).unwrap();
    let record = app.account.active_workout().unwrap();
    let laid: Vec<_> = record
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == "romanian_deadlift" && s.is_working() && !s.cancelled)
        .map(|s| (s.target_weight, s.target_reps))
        .collect();
    assert_eq!(laid, [(95.0, 8); 3]);
    assert_eq!(order(&app), was);
}

/// Lifts grouped from now on are in the programme in the order they are done
/// in, so saving the workout has nothing left to ask.
#[test]
fn a_group_kept_leaves_nothing_to_match() {
    let mut app = three_lifts();
    let group = Kind::Group(LiveGroup {
        between_seconds: None,
        exercises: vec!["calf_raise".into(), "leg_curl".into()],
        ..Default::default()
    });
    edit(&mut app, true, group).unwrap();
    let today = app.account.active_workout().unwrap();
    let mut order: Vec<&str> = Vec::new();
    for s in &today.proposed_sets {
        if !s.cancelled && !order.contains(&s.exercise.as_str()) {
            order.push(&s.exercise);
        }
    }
    assert_eq!(app.account.program.workouts[0].exercises, order);
    let workout_id = app.account.active_workout_id.clone();
    let asked = app
        .call()
        .match_program(MatchProgramRequest {
            workout_id,
            apply: false,
        })
        .unwrap();
    assert_eq!(asked.step, None);
}

/// It is worked out after every tap: a long workout's is quick.
#[test]
fn the_last_change_of_a_long_workout_is_quick() {
    let mut app = three_lifts();
    edit(&mut app, false, counted("squat", 20)).unwrap();
    for _ in 0..20 {
        do_next(&mut app, "squat");
    }
    for reps in 1..=60 {
        let ask = SetAsk {
            reps: Some(reps % 7 + 3),
            ..Default::default()
        };
        edit(&mut app, false, adjust("leg_curl", ask)).unwrap();
    }
    let began = std::time::Instant::now();
    for _ in 0..20 {
        assert!(last(&app).is_some());
    }
    let each = began.elapsed() / 20;
    println!(
        "{each:?} each, {} events",
        app.account.under_way.as_ref().unwrap().since.len()
    );
    assert!(each.as_millis() < 100, "{each:?}");
}

fn matching(app: &mut App, apply: bool) -> MatchProgramResponse {
    let workout_id = app.account.active_workout_id.clone();
    app.call()
        .match_program(MatchProgramRequest { workout_id, apply })
        .unwrap()
}

/// The programme's workout this one came from.
fn planned(app: &App) -> serde_json::Value {
    let id = &app.account.active_workout().unwrap().workout.template_id;
    serde_json::to_value(app.account.program.workout(id).unwrap()).unwrap()
}

/// Every working set left done as planned, the workout still under way.
fn do_all(app: &mut App) {
    loop {
        let record = app.account.active_workout().unwrap();
        let done: Vec<&str> = record
            .completed_sets
            .iter()
            .map(|c| c.proposed_set_id.as_str())
            .collect();
        let next = record
            .proposed_sets
            .iter()
            .find(|s| !s.cancelled && !done.contains(&s.id.as_str()))
            .map(|s| s.exercise.clone());
        match next {
            Some(lift) => do_next(app, &lift),
            None => return,
        }
    }
}

/// Nothing changed by the person, there is nothing to match: not a set left
/// undone, a skipped rest nor a weight that goes on by itself.
#[test]
fn a_workout_done_as_planned_has_nothing_to_match() {
    let mut app = three_lifts();
    do_next(&mut app, "squat");
    assert_eq!(matching(&mut app, false), MatchProgramResponse::default());
    edit(
        &mut app,
        false,
        adjust(
            "squat",
            SetAsk {
                weight: Some(150.0),
                ..Default::default()
            },
        ),
    )
    .unwrap();
    do_next(&mut app, "squat");
    assert_eq!(matching(&mut app, true), MatchProgramResponse::default());
}

/// Matched at the end, the programme is what keeping each change as it was
/// made would have left it.
#[test]
fn matched_at_the_end_is_as_if_each_change_was_kept() {
    let one = |app: &App, lift: &str, at: usize, ask: SetAsk| {
        let set = &sets_now(app, lift)[at];
        Kind::Set(SetAskOne {
            proposed_set_id: set.id.clone(),
            ask: Some(ask),
        })
    };
    let pace = SetAsk {
        rep_ms: Some(4000),
        ..Default::default()
    };
    let rest = SetAsk {
        rest_seconds: Some(200),
        ..Default::default()
    };
    let amrap = SetAsk {
        amrap: Some(true),
        ..Default::default()
    };
    let reps = |n| SetAsk {
        reps: Some(n),
        ..Default::default()
    };
    type Edits<'a> = Vec<(&'a str, Box<dyn Fn(&App) -> Kind + 'a>)>;
    let cases: Vec<Edits> = vec![
        vec![("a pace", Box::new(|_| adjust("squat", pace)))],
        vec![("a rest", Box::new(|_| adjust("squat", rest)))],
        vec![("reps", Box::new(|_| adjust("leg_curl", reps(12))))],
        vec![(
            "reps past its range",
            Box::new(|_| adjust("leg_curl", reps(20))),
        )],
        vec![("a set more", Box::new(|_| counted("squat", 5)))],
        vec![("a set fewer", Box::new(|_| counted("squat", 2)))],
        vec![("the last set", Box::new(|app| one(app, "squat", 2, amrap)))],
        vec![(
            "the first set",
            Box::new(|app| one(app, "squat", 0, reps(9))),
        )],
        vec![("taken out", Box::new(|_| Kind::Remove("leg_curl".into())))],
        vec![(
            "added",
            Box::new(|_| {
                Kind::Add(LiveAdd {
                    lift: Some(lift("bench_press")),
                    before: String::new(),
                })
            }),
        )],
        vec![(
            "swapped",
            Box::new(|_| {
                Kind::Swap(LiveSwap {
                    exercise: "leg_curl".into(),
                    lift: Some(lift("bench_press")),
                })
            }),
        )],
        vec![(
            "order",
            Box::new(|_| Kind::Order(names(&["calf_raise", "squat", "leg_curl"]))),
        )],
        vec![(
            "a superset",
            Box::new(|_| {
                Kind::Group(LiveGroup {
                    between_seconds: None,
                    exercises: vec!["leg_curl".into(), "calf_raise".into()],
                    rest_seconds: 90,
                })
            }),
        )],
        vec![
            ("a set more", Box::new(|_| counted("squat", 5))),
            ("then a pace", Box::new(|_| adjust("squat", pace))),
            ("then its last", Box::new(|app| one(app, "squat", 4, amrap))),
        ],
    ];
    for edits in cases {
        let what: Vec<&str> = edits.iter().map(|(what, _)| *what).collect();
        let (mut kept, mut matched) = (three_lifts(), three_lifts());
        for (_, kind) in &edits {
            let k = kind(&kept);
            edit(&mut kept, true, k).unwrap();
            let k = kind(&matched);
            edit(&mut matched, false, k).unwrap();
        }
        do_all(&mut matched);
        let before = planned(&matched);
        let offer = matching(&mut matched, false);
        // Reps in the lift's own range climb from there by themselves.
        assert_eq!(offer.step.is_some(), planned(&kept) != before, "{what:?}");
        assert_eq!(planned(&matched), before, "{what:?}: only asked");
        assert_eq!(matching(&mut matched, true), offer, "{what:?}");
        assert_eq!(planned(&matched), planned(&kept), "{what:?}");
        // It matches now: nothing more to ask.
        assert_eq!(matching(&mut matched, false).step, None, "{what:?}");
    }
}

/// A change taken back, one put back by hand, a lift added and not done, and
/// what the planner changed by itself are none of them asked about.
#[test]
fn what_came_to_nothing_is_not_matched() {
    let mut app = three_lifts();
    let made = edit(&mut app, false, counted("squat", 5)).unwrap();
    revert(&mut app, &made).unwrap();
    let was = sets_now(&app, "leg_curl")[0].rest_seconds;
    for rest in [was + 60, was] {
        let ask = SetAsk {
            rest_seconds: Some(rest),
            ..Default::default()
        };
        edit(&mut app, false, adjust("leg_curl", ask)).unwrap();
    }
    do_all(&mut app);
    edit(
        &mut app,
        false,
        Kind::Add(LiveAdd {
            lift: Some(lift("bench_press")),
            before: String::new(),
        }),
    )
    .unwrap();
    assert_eq!(matching(&mut app, false), MatchProgramResponse::default());
}

/// A pace given halfway through a lift is the lift's, sets done before it or
/// not; and a lift swapped after a set of it has all its sets.
#[test]
fn a_change_halfway_through_a_lift_is_the_lifts() {
    let mut app = three_lifts();
    while !app
        .account
        .active_workout()
        .unwrap()
        .completed_sets
        .iter()
        .any(|c| sets_now(&app, "squat")[0].id == c.proposed_set_id)
    {
        do_next(&mut app, "squat");
    }
    let pace = SetAsk {
        rep_ms: Some(4000),
        ..Default::default()
    };
    edit(&mut app, false, adjust("squat", pace)).unwrap();
    do_all(&mut app);
    matching(&mut app, true);
    let workout = planned(&app);
    assert_eq!(workout["lifts"]["squat"]["rep_seconds"], 4.0);
    assert!(
        workout["lifts"]["squat"].get("scheme").is_none(),
        "{workout}"
    );

    // Swapped after a set of it, the new one has all its sets.
    let (mut kept, mut matched) = (three_lifts(), three_lifts());
    for (app, keep) in [(&mut kept, true), (&mut matched, false)] {
        for lift in ["squat", "leg_curl"] {
            let first = sets_now(app, lift)[0].id.clone();
            let done = |app: &App| {
                let record = app.account.active_workout().unwrap();
                record
                    .completed_sets
                    .iter()
                    .any(|c| c.proposed_set_id == first)
            };
            while !done(app) {
                do_next(app, lift);
            }
        }
        let swap = LiveSwap {
            exercise: "leg_curl".into(),
            lift: Some(lift("bench_press")),
        };
        edit(app, keep, Kind::Swap(swap)).unwrap();
        do_all(app);
    }
    matching(&mut matched, true);
    assert_eq!(planned(&matched), planned(&kept));
}

/// A drop set of a lift never done needs no weight beside its sets' own.
#[test]
fn sets_with_their_own_weights_need_no_other() {
    let mut app = three_lifts();
    let set = |weight, reps| SetAsk {
        weight: Some(weight),
        reps: Some(reps),
        amrap: Some(true),
        rest_seconds: Some(0),
        ..Default::default()
    };
    let add = Kind::Add(LiveAdd {
        lift: Some(LiftAsk {
            each: vec![set(50.0, 10), set(40.0, 6), set(30.0, 6)],
            ..lift("romanian_deadlift")
        }),
        before: String::new(),
    });
    edit(&mut app, false, add).unwrap();
    let laid: Vec<f32> = sets_now(&app, "romanian_deadlift")
        .iter()
        .filter(|s| s.is_working() && !s.cancelled)
        .map(|s| s.target_weight)
        .collect();
    assert_eq!(laid, [50.0, 40.0, 30.0]);
}

/// A lift in none of the programme's workouts, done today, has no next time.
#[test]
fn a_lift_just_for_today_has_no_next_time() {
    let mut app = three_lifts();
    let add = Kind::Add(LiveAdd {
        lift: Some(LiftAsk {
            all: Some(weighing(95.0)),
            sets: Some(1),
            ..lift("romanian_deadlift")
        }),
        before: String::new(),
    });
    edit(&mut app, false, add).unwrap();
    let next = |app: &mut App, lift: &str| {
        for set in sets_now(app, lift).iter().filter(|s| !s.cancelled) {
            complete(app, set, 200_000);
        }
        let id = app.account.active_workout_id.clone();
        let state = app
            .view()
            .get_workout(GetWorkoutRequest { workout_id: id })
            .unwrap();
        state.next_times.iter().any(|n| n.exercise == lift)
    };
    assert!(!next(&mut app, "romanian_deadlift"));
    assert!(next(&mut app, "leg_curl"));
}

/// Sets asked for before a weight is found are what follows the test.
#[test]
fn a_test_leads_to_the_sets_asked_for() {
    let mut app = three_lifts();
    let add = Kind::Add(LiveAdd {
        lift: Some(lift("romanian_deadlift")),
        before: "squat".into(),
    });
    edit(&mut app, false, add).unwrap();
    let asked = Kind::Adjust(LiftAsk {
        sets: Some(2),
        all: Some(SetAsk {
            reps: Some(3),
            rest_seconds: Some(210),
            ..Default::default()
        }),
        ..lift("romanian_deadlift")
    });
    edit(&mut app, false, asked).unwrap();
    let rung = test_set(&app, "romanian_deadlift");
    complete(&mut app, &rung, 60_000);
    let right = mutation(Mutation::AnswerRung(AnswerRungRequest {
        workout_id: rung.workout_id.clone(),
        proposed_set_id: rung.id.clone(),
        reps_left: RepsLeft::JustRight as i32,
        jump_lb: 0.0,
    }));
    batch(&mut app, vec![right]);
    let laid: Vec<_> = sets_now(&app, "romanian_deadlift")
        .iter()
        .filter(|s| s.is_working() && !s.cancelled)
        .map(|s| (s.target_reps, s.rest_seconds))
        .collect();
    assert_eq!(laid, [(3, 210); 2]);
}

/// One accepted change with a swap and another lift added, after a change
/// taken back: each is matched as what it was, and a superset's rests are no
/// lift's own.
#[test]
fn an_accepted_swap_is_matched_as_one() {
    let mut app = three_lifts();
    let taken_back = edit(&mut app, false, counted("squat", 5)).unwrap();
    revert(&mut app, &taken_back).unwrap();
    app.now_ms += 1000;
    let id = app.account.active_workout_id.clone();
    let add = |lift: &str| {
        mutation(Mutation::AddExercises(AddExercisesRequest {
            workout_id: id.clone(),
            exercises: vec![lift.into()],
            lifts: vec![LiftPlan {
                exercise: lift.into(),
                weight: Some(50.0),
                ..Default::default()
            }],
        }))
    };
    let order: Vec<String> = ["squat", "leg_curl", "dumbbell_row", "calf_raise"]
        .map(String::from)
        .to_vec();
    let today = ChangeOp::Workout {
        workout_id: id.clone(),
        mutations: vec![
            add("dumbbell_row"),
            mutation(Mutation::ReorderExercises(ReorderExercisesRequest {
                workout_id: id.clone(),
                exercises: order,
            })),
            mutation(Mutation::RemoveExercise(RemoveExerciseRequest {
                workout_id: id.clone(),
                exercise: "leg_curl".into(),
            })),
            add("hammer_curl"),
        ],
    };
    accept(&mut app, vec![today]);
    app.now_ms += 1000;
    let group = Kind::Group(LiveGroup {
        exercises: vec!["calf_raise".into(), "hammer_curl".into()],
        between_seconds: Some(0),
        rest_seconds: 120,
    });
    edit(&mut app, false, group).unwrap();
    for lift in ["squat", "calf_raise", "dumbbell_row", "hammer_curl"] {
        for set in sets_now(&app, lift) {
            if !set.cancelled {
                complete(&mut app, &set, 200_000);
            }
        }
    }
    let asked = app.call().match_program(MatchProgramRequest {
        workout_id: id,
        apply: false,
    });
    let step = asked.unwrap().step.unwrap();
    let lines = &step.in_workouts[0].lines;
    let of = |lift: &str| -> Vec<&String> {
        let its = format!("{lift}: ");
        lines.iter().filter(|l| l.starts_with(&its)).collect()
    };
    assert!(
        of("Dumbbell Row")[0].contains("In place of Leg Curl"),
        "{lines:?}"
    );
    assert!(of("Hammer Curl")[0].contains("Added"), "{lines:?}");
    assert!(
        of("Calf Raise").iter().all(|l| !l.contains("rest")),
        "{lines:?}"
    );
}

/// A superset with a lift still finding its weight goes on as one once it
/// has: the sets alternate and rest as asked. Ungrouped before that, they
/// don't. An app older than that lays them out as it always did.
#[test]
fn sets_after_a_test_are_in_its_superset() {
    let laid = |knows: bool, ungrouped: bool| {
        let mut app = three_lifts();
        let add = Kind::Add(LiveAdd {
            lift: Some(lift("overhead_press")),
            before: "squat".into(),
        });
        edit(&mut app, false, add).unwrap();
        let workout_id = app.account.active_workout_id.clone();
        let exercises = vec!["overhead_press".to_string(), "leg_curl".to_string()];
        let mut call = app.call();
        call.revert_changes = knows;
        let mut edits = vec![Kind::Group(LiveGroup {
            exercises: exercises.clone(),
            between_seconds: Some(45),
            rest_seconds: 90,
        })];
        if ungrouped {
            edits.push(Kind::Ungroup(LiftNames { exercises }));
        }
        call.edit_live(EditLiveRequest {
            workout_id,
            edits: edits
                .into_iter()
                .map(|kind| LiveEdit {
                    kind: Some(kind),
                    keep: None,
                })
                .collect(),
            keep: false,
            check: false,
        })
        .unwrap();
        drop(call);
        let rung = test_set(&app, "overhead_press");
        complete(&mut app, &rung, 60_000);
        let right = mutation(Mutation::AnswerRung(AnswerRungRequest {
            workout_id: rung.workout_id.clone(),
            proposed_set_id: rung.id.clone(),
            reps_left: RepsLeft::JustRight as i32,
            jump_lb: 0.0,
        }));
        batch(&mut app, vec![right]);
        let record = app.account.active_workout().unwrap();
        record
            .proposed_sets
            .iter()
            .filter(|s| s.is_working() && !s.cancelled)
            .filter(|s| ["overhead_press", "leg_curl"].contains(&s.exercise.as_str()))
            .map(|s| (s.exercise.clone(), s.rest_seconds, !s.group.is_empty()))
            .collect::<Vec<_>>()
    };
    let (press, curl) = ("overhead_press".to_string(), "leg_curl".to_string());
    let round = [(press.clone(), 45, true), (curl.clone(), 90, true)];
    assert_eq!(laid(true, false)[..6], [&round[..]; 3].concat());
    let apart = laid(true, true);
    assert!(apart.iter().all(|s| !s.2), "{apart:?}");
    let curls = |s: &[(String, i32, bool)]| s.iter().filter(|s| s.0 == curl).count();
    assert!([0, 3].contains(&curls(&apart[..3])), "{apart:?}");
    let before = laid(false, false);
    assert!(before.iter().all(|s| s.2 == (s.0 == curl)), "{before:?}");
}
