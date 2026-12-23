//! The Time page's three numbers: what the workout was planned to take,
//! what is left of it, and the two together with the time so far.

use super::*;

fn state(app: &App, id: &str) -> GetWorkoutResponse {
    app.view()
        .get_workout(GetWorkoutRequest {
            workout_id: id.to_string(),
        })
        .unwrap()
}

fn left(state: &GetWorkoutResponse) -> WorkoutLeft {
    state.left.expect("a workout under way has time left")
}

/// Squat and bench done before, so neither starts on a ramp.
fn started(app: &mut App) -> StartWorkoutResponse {
    onboard(app, WeightUnit::Lb);
    import_session(app, "squat", 185.0, 5, &[5, 5, 5], NOW - 2 * DAY);
    import_session(app, "bench_press", 135.0, 5, &[5, 5, 5], NOW - 2 * DAY);
    start(app, &["squat", "bench_press"])
}

/// Fresh, what is left is what it was planned to take: its lifts'
/// estimates summed, kept on the workout.
#[test]
fn a_fresh_workout_has_its_plan_left() {
    let mut app = App::new();
    let started = started(&mut app);
    let planned: i32 = started
        .exercise_logs
        .iter()
        .map(|l| l.decision.as_ref().unwrap().estimated_seconds)
        .sum();
    assert!(planned > 0);
    let state = state(&app, &started.id);
    assert_eq!(state.workout.as_ref().unwrap().planned_seconds, planned);
    let left = left(&state);
    // Each lift's estimate is whole seconds, rounded down.
    assert!(
        (left.seconds - planned).abs() <= 2,
        "{} left of {planned}",
        left.seconds
    );
    assert_eq!(left.gap_seconds, 0);
    assert_eq!(left.last_ended_at_ms, 0);
}

/// A lift never done starts on its ramp, its working sets not laid
/// out yet: what is left still counts the sets it was planned.
#[test]
fn a_ramp_counts_the_sets_it_will_lead_to() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["squat"]);
    let planned = started.workout.as_ref().unwrap().planned_seconds;
    assert!(planned > 0);
    let left = left(&state(&app, &started.id)).seconds;
    assert!((left - planned).abs() <= 1, "{left} left of {planned}");
}

/// Each set done takes its share off what is left, and the rest after
/// it is the gap before the next; the plan stays as it was.
#[test]
fn sets_done_shrink_what_is_left() {
    let mut app = App::new();
    let started = started(&mut app);
    let fresh = left(&state(&app, &started.id)).seconds;
    let squat = working(&started.proposed_sets, "squat");
    let done = NOW + 600_000;
    batch(
        &mut app,
        vec![complete_set(&squat[0], 5, squat[0].target_weight, done)],
    );
    let after = state(&app, &started.id);
    let one = left(&after);
    assert!(one.seconds < fresh, "{} then {fresh}", one.seconds);
    assert_eq!(one.last_ended_at_ms, done);
    assert!(one.gap_seconds > 0, "the rest before the next squat");
    batch(
        &mut app,
        vec![complete_set(
            &squat[1],
            5,
            squat[1].target_weight,
            done + 200_000,
        )],
    );
    let two = left(&state(&app, &started.id));
    assert!(two.seconds < one.seconds);
    assert_eq!(
        after.workout.unwrap().planned_seconds,
        state(&app, &started.id).workout.unwrap().planned_seconds
    );
}

/// A lift added grows what is left by about its own estimate; the
/// plan stays what it was at the start.
#[test]
fn a_lift_added_grows_what_is_left() {
    let mut app = App::new();
    let started = started(&mut app);
    let before = state(&app, &started.id);
    let added = batch(
        &mut app,
        vec![mutation(Mutation::AddExercises(AddExercisesRequest {
            workout_id: started.id.clone(),
            exercises: vec!["barbell_row".to_string()],
            lifts: Vec::new(),
        }))],
    )
    .workout_state
    .unwrap();
    assert!(left(&added).seconds > left(&before).seconds);
    assert_eq!(
        added.workout.as_ref().unwrap().planned_seconds,
        before.workout.as_ref().unwrap().planned_seconds
    );
}

fn set_program(app: &mut App, program: &schlift_core::program::Program) {
    let set = app
        .call()
        .set_program(SetProgramRequest {
            program_json: program.to_json(),
            note: "time left".into(),
            author: "test".into(),
            ..Default::default()
        })
        .unwrap();
    assert!(set.problems.iter().all(|p| !p.error), "{:?}", set.problems);
}

fn program(app: &App) -> schlift_core::program::Program {
    (*app.account.program).clone()
}

fn planned_of(started: &StartWorkoutResponse) -> i32 {
    started.workout.as_ref().unwrap().planned_seconds
}

/// Drops and myo-rep minis, fresh: what is left is the plan, the rest
/// after each lift's last set (its last drop or mini) left out of both.
#[test]
fn drops_and_minis_left_fresh_are_the_plan() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "bench_press", 150.0, 5, &[5, 5, 5], NOW - 2 * DAY);
    import_session(
        &mut app,
        "lateral_raise",
        20.0,
        10,
        &[10, 10, 10],
        NOW - 2 * DAY,
    );
    let mut p = program(&app);
    p.exercises.edit(|list| {
        for e in list.iter_mut() {
            match e.key.as_str() {
                "bench_press" => e.settings.scheme = Some("drop_finish".into()),
                "lateral_raise" => e.settings.scheme = Some("myo".into()),
                _ => {}
            }
        }
    });
    set_program(&mut app, &p);
    for lifts in [
        &["bench_press"][..],
        &["lateral_raise"],
        &["bench_press", "lateral_raise"],
    ] {
        let started = start(&mut app, lifts);
        assert!(
            started
                .proposed_sets
                .iter()
                .any(|s| s.role == SetRole::Drop as i32 || s.role == SetRole::Mini as i32),
            "{lifts:?} has drops or minis"
        );
        let planned = planned_of(&started);
        let left = left(&state(&app, &started.id)).seconds;
        assert!(
            (left - planned).abs() <= lifts.len() as i32,
            "{lifts:?}: {left} left of {planned}"
        );
        end(&mut app, &started.id, NOW + 60_000);
    }
}

/// A superset: after a set of the first lift the gap is the round's
/// short move to the second, not the move between two lifts, and the
/// second lift is no move away either.
#[test]
fn a_superset_rests_its_rounds() {
    use schlift_core::program::{GroupDef, WorkoutDef};
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "bench_press", 150.0, 5, &[5, 5, 5], NOW - 2 * DAY);
    import_session(&mut app, "barbell_row", 135.0, 5, &[5, 5, 5], NOW - 2 * DAY);
    let mut p = program(&app);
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
        settings: Default::default(),
    });
    let transition = p.transition_seconds;
    let between = p.costs.between_seconds;
    set_program(&mut app, &p);
    let started = app
        .call()
        .start_workout(StartWorkoutRequest {
            template_id: "ss".into(),
            ..Default::default()
        })
        .unwrap();
    let fresh = left(&state(&app, &started.id)).seconds;
    // Each lift's sets and the rounds' rests between them: no move to
    // the second lift on top.
    let bench = working(&started.proposed_sets, "bench_press");
    let row = working(&started.proposed_sets, "barbell_row");
    assert!(bench.iter().all(|s| s.rest_seconds == transition));
    let set = app.account.program.costs.set_seconds;
    let rests: i32 = bench[..bench.len() - 1]
        .iter()
        .chain(&row[..row.len() - 1])
        .map(|s| s.rest_seconds)
        .sum();
    let lifts_and_rests = (bench.len() + row.len()) as f32 * set + rests as f32;
    let warmed = ["bench_press", "barbell_row"]
        .iter()
        .filter(|ex| {
            started
                .proposed_sets
                .iter()
                .any(|s| s.exercise == **ex && s.warmup)
        })
        .count() as f32;
    let expected = lifts_and_rests + warmed * app.account.program.costs.warmup_seconds;
    assert!(
        (fresh as f32 - expected).abs() <= 1.0,
        "{fresh} left, {expected} without a move ({between}) to the row"
    );
    batch(
        &mut app,
        vec![complete_set(
            &bench[0],
            5,
            bench[0].target_weight,
            NOW + 600_000,
        )],
    );
    let after = left(&state(&app, &started.id));
    assert_eq!(after.gap_seconds, transition, "the round's move to the row");
    assert!(after.seconds < fresh);
}

/// A rest changed mid-workout counts as changed: what is left reads
/// each set's own rest, not the one the lift was planned with.
#[test]
fn a_rest_changed_mid_workout_counts() {
    let mut app = App::new();
    let started = started(&mut app);
    let before = left(&state(&app, &started.id)).seconds;
    let squat = working(&started.proposed_sets, "squat");
    let longer: Vec<SetPlan> = squat
        .iter()
        .map(|s| SetPlan {
            proposed_set_id: s.id.clone(),
            rest_seconds: Some(s.rest_seconds + 60),
            ..Default::default()
        })
        .collect();
    batch(
        &mut app,
        vec![mutation(Mutation::PlanSets(PlanSetsRequest {
            lifts: Vec::new(),
            workout_id: started.id.clone(),
            sets: longer,
        }))],
    );
    let after = left(&state(&app, &started.id)).seconds;
    // A minute more after each squat but the last.
    assert_eq!(after - before, 60 * (squat.len() as i32 - 1));
}

/// The program's costs changed mid-workout leave it as it was planned:
/// fresh, what is left is still the plan.
#[test]
fn a_program_changed_mid_workout_leaves_the_plan() {
    let mut app = App::new();
    let started = started(&mut app);
    let planned = planned_of(&started);
    let mut p = program(&app);
    p.costs.set_seconds *= 3.0;
    p.costs.between_seconds *= 3.0;
    app.now_ms += 60_000;
    set_program(&mut app, &p);
    let left = left(&state(&app, &started.id)).seconds;
    assert!((left - planned).abs() <= 2, "{left} left of {planned}");
}

/// Ended, nothing is left to count.
#[test]
fn an_ended_workout_has_none_left() {
    let mut app = App::new();
    let started = started(&mut app);
    end(&mut app, &started.id, NOW + 3_600_000);
    assert!(state(&app, &started.id).left.is_none());
}
