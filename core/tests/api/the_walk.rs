//! What each session does to what is next.

use super::*;

/// Every rep hit: a rep more at the same weight next time, then past the
/// top of the range a step up — through the real start, sets and end.
#[test]
fn a_hit_climbs_a_rep_then_steps_up() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "squat", 200.0, 6, &[6, 6, 6], NOW - DAY);

    let squat = plan(&app, "squat");
    assert_eq!(squat.weight, 200.0, "the last weight");
    assert_eq!(
        squat.reps,
        schlift_core::program::Program::builtin()
            .estimate
            .reps_covered(squat.max, 200.0, squat.sets, false),
        "as many reps as the max covers over the planned sets"
    );
    assert_eq!(kinds(&squat)[1], PlanReasonKind::MaxUp);
    // The program's three sets, as last time.
    assert_eq!(squat.sets, 3);

    let mut reps = Vec::new();
    for n in 0..3 {
        let started = start(&mut app, &["squat"]);
        let d = decision(&started, "squat");
        assert_eq!(
            working(&started.proposed_sets, "squat").len(),
            d.sets as usize
        );
        reps.push((d.weight, d.reps));
        app.now_ms += 3_600_000;
        let from = app.now_ms - 1_800_000;
        let ended = finish(&mut app, &started, |s| s.target_reps, from);
        assert!(plan(&app, "squat").max > d.max, "session {n}");
        app.now_ms = ended + 2 * DAY;
    }
    assert!(
        reps.windows(2)
            .all(|w| w[1].0 > w[0].0 || (w[1].0 == w[0].0 && w[1].1 == w[0].1 + 1)),
        "a rep a session, then a step: {reps:?}"
    );
}

/// A miss brings the max back to what the user showed.
#[test]
fn a_miss_resets_the_max() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "squat", 200.0, 6, &[6, 6, 6], NOW - 3 * DAY);
    let before = plan(&app, "squat").max;
    import_session(&mut app, "squat", 200.0, 7, &[7, 5, 4], NOW - DAY);
    let after = plan(&app, "squat");
    assert_eq!(kinds(&after)[1], PlanReasonKind::MaxFromMiss);
    assert!(after.max < before);
    assert!(after.reps < 7 || after.weight < 200.0);
}

/// A dumbbell's weight is one dumbbell's, and it steps by 2.5 lb: a
/// lift past the top of its range goes up by that, not 5. Each plan
/// says whether it is done with one dumbbell or a pair.
#[test]
fn dumbbells_step_by_two_and_a_half_pounds_each() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let view = |app: &App, exercise| app.view().exercise_plan(exercise);
    assert_eq!(view(&app, "lateral_raise").step, 2.5);
    assert_eq!(view(&app, "squat").step, 5.0);
    import_session(
        &mut app,
        "lateral_raise",
        20.0,
        12,
        &[12, 12, 12],
        NOW - 2 * DAY,
    );
    assert_eq!(plan(&app, "lateral_raise").weight, 22.5, "one step up");
    assert!(
        view(&app, "goblet_squat").one_dumbbell,
        "held in both hands"
    );
    assert!(view(&app, "dumbbell_row").one_dumbbell, "one arm");
    assert!(!view(&app, "dumbbell_bench_press").one_dumbbell, "a pair");
    assert!(!view(&app, "squat").one_dumbbell, "not a dumbbell lift");
}

/// Each plan carries the lift's step: the plate pair for a barbell, the
/// dumbbell rack's step, none for bodyweight.
#[test]
fn a_plan_carries_its_lifts_step() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Kg);
    let step = |exercise| app.view().exercise_plan(exercise).step;
    let kg = |lb: f32| (schlift_core::weight_units::pounds_to_kg(lb) * 100.0).round() / 100.0;
    assert_eq!(kg(step("squat")), 2.5);
    assert_eq!(kg(step("dumbbell_row")), 2.0);
    assert_eq!(step("pull_up"), 0.0);
}

/// A finished workout's summary carries each lift's estimated max
/// after it: the progress point's.
#[test]
fn the_summary_carries_the_max_after_the_session() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "squat", 200.0, 6, &[6, 6, 6], NOW - DAY);
    let started = start(&mut app, &["squat"]);
    finish(&mut app, &started, |s| s.target_reps, NOW + 60_000);
    let point = app.view().get_exercise_progress().exercises[0]
        .points
        .iter()
        .find(|p| p.workout_id == started.id)
        .unwrap()
        .estimated_max;
    let summary = app
        .view()
        .get_workout(GetWorkoutRequest {
            workout_id: started.id.clone(),
        })
        .unwrap()
        .summary
        .unwrap();
    assert!(point > 0.0);
    assert_eq!(summary.exercises[0].estimated_max_after, point);
}

/// A re-fired EndWorkout changes nothing.
#[test]
fn end_workout_is_idempotent() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "squat", 200.0, 6, &[6, 6, 6], NOW - DAY);
    let started = start(&mut app, &["squat"]);
    let ended = finish(&mut app, &started, |s| s.target_reps, NOW + 60_000);
    let once = home(&mut app).plans;
    app.call()
        .end_workout(EndWorkoutRequest {
            workout_id: started.id.clone(),
            ended_at_ms: ended + 500_000,
            rating: None,
        })
        .unwrap();
    assert_eq!(home(&mut app).plans, once);
    assert_eq!(
        app.view().list_workout_summaries().workouts[0]
            .workout
            .as_ref()
            .unwrap()
            .ended_at_ms,
        ended,
        "the first end stands"
    );
}

/// An override is planned as given, its sets kept by the budget, and the
/// next plan carries on from it.
#[test]
fn an_override_is_a_new_start() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "squat", 300.0, 6, &[6, 6, 6], NOW - 5 * DAY);
    let shown = app
        .call()
        .set_override(SetOverrideRequest {
            exercise: "squat".to_string(),
            weight: 225.0,
            reps: 5,
            sets: Some(4),
        })
        .unwrap()
        .plan
        .unwrap();
    assert!(shown.overridden);
    let d = shown.decision.unwrap();
    assert_eq!((d.weight, d.reps, d.sets), (225.0, 5, 4));
    assert_eq!(kinds(&d), vec![PlanReasonKind::UserSet]);
    assert_eq!(d.reasons[0].at_ms, NOW);

    app.now_ms += 60_000;
    let started = start(&mut app, &["squat", "bench_press"]);
    let squat = working(&started.proposed_sets, "squat");
    assert_eq!(squat.len(), 4, "the override's sets");
    assert!(squat
        .iter()
        .all(|s| s.target_weight == 225.0 && s.target_reps == 5));
    assert!(started
        .proposed_sets
        .iter()
        .any(|s| s.exercise == "squat" && s.warmup));
    let ended = finish(&mut app, &started, |s| s.target_reps, NOW + 600_000);
    app.now_ms = ended + DAY;
    let next = plan(&app, "squat");
    assert_eq!((next.weight, next.reps), (225.0, 6), "a rep up from it");
    assert_eq!(kinds(&next)[0], PlanReasonKind::RepsUp);
    assert_eq!(next.reasons[0].cause, PlanChangeCause::Hit as i32);
    assert_eq!(kinds(&next)[1], PlanReasonKind::MaxUp);

    // Reps of 0 removes it.
    app.call()
        .set_override(SetOverrideRequest {
            exercise: "squat".to_string(),
            ..Default::default()
        })
        .unwrap();
    assert!(app.account.overrides.is_empty());
}

/// Weeks away: the max is cut when the workout is planned.
#[test]
fn time_away_cuts_the_max() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "squat", 200.0, 6, &[6, 6, 6], NOW - 45 * DAY);
    let d = plan(&app, "squat");
    assert_eq!(
        kinds(&d),
        vec![
            PlanReasonKind::WeightDown,
            PlanReasonKind::MaxUp,
            PlanReasonKind::TimeOff
        ]
    );
    assert_eq!(d.reasons[0].cause, PlanChangeCause::TimeOff as i32);
    assert_eq!(d.reasons[2].days_off, 45);
    assert!((d.max - d.reasons[2].before * 0.8).abs() < 1e-3);
    assert!(d.weight < 200.0);
}

/// The progress page's estimated max follows the walk.
#[test]
fn progress_shows_the_estimated_max() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "squat", 200.0, 6, &[6, 6, 6], NOW - 3 * DAY);
    import_session(&mut app, "squat", 200.0, 7, &[7, 7, 7], NOW - DAY);
    let progress = app.view().get_exercise_progress();
    let squat = progress
        .exercises
        .iter()
        .find(|e| e.exercise == "squat")
        .unwrap();
    let maxes: Vec<f32> = squat.points.iter().map(|p| p.estimated_max).collect();
    assert_eq!(maxes.len(), 2);
    assert!(maxes[0] > 200.0 && maxes[1] > maxes[0], "{maxes:?}");
    assert_eq!(maxes[1], plan(&app, "squat").max);
}

/// A bodyweight lift is marked by its load style, so a pull-up with
/// added weight still reads as reps; a barbell lift is not marked.
#[test]
fn progress_marks_bodyweight_lifts_by_load_style() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "pull_up", 25.0, 8, &[8, 8, 8], NOW - DAY);
    import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - DAY);
    let progress = app.view().get_exercise_progress();
    let marked = |ex: &str| {
        progress
            .exercises
            .iter()
            .find(|e| e.exercise == ex)
            .unwrap()
            .bodyweight
    };
    assert!(marked("pull_up"), "added weight is still bodyweight");
    assert!(!marked("squat"));
}

/// The suggestion turns from the template just trained to the other in
/// rotation, and says what is still recovering.
#[test]
fn the_suggestion_chases_the_deficit() {
    let mut app = App::new();
    let before = onboard(&mut app, WeightUnit::Lb);
    for lift in STRONGLIFTS_A {
        import_session(&mut app, lift, 100.0, 5, &[5, 5, 5], NOW - 10 * DAY);
    }
    let legs = before
        .templates
        .iter()
        .find(|t| t.name == "StrongLifts A")
        .unwrap();
    app.now_ms = NOW - 3_600_000;
    let started = app
        .call()
        .start_workout(StartWorkoutRequest {
            template_id: legs.id.clone(),
            ..Default::default()
        })
        .unwrap();
    finish(&mut app, &started, |s| s.target_reps, NOW - 3_000_000);
    app.now_ms = NOW;

    let after = home(&mut app);
    let suggested = after
        .templates
        .iter()
        .find(|t| t.id == after.suggested_template_id)
        .unwrap();
    assert_ne!(suggested.name, "StrongLifts A", "it was just trained");
    // The squat an hour ago rules quads out, and the reason says so.
    let reason = after.suggestion_reason.clone().expect("a reason");
    assert!(
        reason
            .recovering
            .iter()
            .any(|r| r.key == "quads" && r.hours_remaining > 0),
        "{reason:?}"
    );
    let quads = after.volume.iter().find(|v| v.key == "quads").unwrap();
    assert!(quads.completed_sets_7d > 0.0);
}
