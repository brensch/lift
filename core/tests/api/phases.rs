//! Phases: added, they run from now; Home says where they are; "deload
//! now" runs the deload (lighter, and moving no max), then back.

use super::*;
use schlift_core::program::{Phase, Program, Reps, Settings};

fn with_phases(app: &mut App) {
    let mut p: Program = (*app.account.program).clone();
    p.phases = vec![
        Phase {
            id: "volume".into(),
            name: "Volume".into(),
            weeks: 4,
            scale: 1.0,
            settings: Settings {
                reps: Some(Reps::Range(10, 12)),
                ..Default::default()
            },
            lifts: Default::default(),
        },
        Phase {
            id: "strength".into(),
            name: "Strength".into(),
            weeks: 3,
            scale: 1.0,
            settings: Settings {
                reps: Some(Reps::One(3)),
                sets: Some(5),
                ..Default::default()
            },
            lifts: Default::default(),
        },
    ];
    let set = app
        .call()
        .set_program(SetProgramRequest {
            program_json: p.to_json(),
            note: "phases".into(),
            author: "app".into(),
            utc_offset_seconds: Some(36_000),
        })
        .unwrap();
    assert!(set.problems.iter().all(|p| !p.error), "{:?}", set.problems);
}

#[test]
fn phases_run_from_when_they_are_added() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    assert!(home(&mut app).phase.is_none(), "no phases, nothing shown");
    with_phases(&mut app);
    let phase = home(&mut app).phase.unwrap();
    assert_eq!(
        (phase.name.as_str(), phase.week, phase.weeks),
        ("Volume", 1, 4)
    );
    assert_eq!(phase.next_name, "Strength");
    assert_eq!(plan(&app, "barbell_curl").reps, 10, "the phase's reps");
    // Started on: the phase's settings.
    app.call()
        .start_phase(StartPhaseRequest {
            phase_id: "strength".into(),
            ..Default::default()
        })
        .unwrap();
    let curl = plan(&app, "barbell_curl");
    assert_eq!((curl.sets, curl.reps), (5, 3));
    assert_eq!(curl.phase_id, "strength");
    let state = Account::fold(&app.log);
    assert_eq!(state.phase_start, app.account.phase_start, "it folds");
}

#[test]
fn a_deload_now_is_lighter_then_back() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "squat", 200.0, 8, &[8, 8, 8], NOW - 2 * DAY);
    with_phases(&mut app);
    let before = plan(&app, "squat");
    let status = app
        .call()
        .start_phase(StartPhaseRequest {
            deload: true,
            ..Default::default()
        })
        .unwrap()
        .phase
        .unwrap();
    assert!(status.detour);
    assert_eq!(status.next_name, "Volume", "back where it was");
    let light = plan(&app, "squat");
    assert_eq!(light.scale, 0.6);
    assert!(
        light.weight < before.weight * 0.7,
        "{} after {}",
        light.weight,
        before.weight
    );
    assert!(matches!(
        app.call().start_phase(StartPhaseRequest {
            deload: true,
            ..Default::default()
        }),
        Err(CoreError::FailedPrecondition(_))
    ));
}

fn set_phases(app: &mut App, phases: Vec<Phase>) -> Vec<ProgramProblem> {
    let mut p: Program = (*app.account.program).clone();
    p.phases = phases;
    app.call()
        .set_program(SetProgramRequest {
            program_json: p.to_json(),
            note: "x".into(),
            author: "app".into(),
            utc_offset_seconds: Some(36_000),
        })
        .unwrap()
        .problems
}

fn deload_now(app: &mut App) {
    app.call()
        .start_phase(StartPhaseRequest {
            deload: true,
            ..Default::default()
        })
        .unwrap();
}

/// A deload over long ago stays over: taking a phase away moves the
/// phases on, it doesn't start the deload again.
#[test]
fn a_deload_long_over_isnt_started_again() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    with_phases(&mut app);
    deload_now(&mut app);
    app.now_ms += 21 * DAY;
    assert!(!home(&mut app).phase.unwrap().detour);
    let kept = app.account.program.phases[1..].to_vec();
    set_phases(&mut app, kept);
    let phase = home(&mut app).phase.unwrap();
    assert_eq!((phase.name.as_str(), phase.detour), ("Strength", false));
}

/// Phases added after a deload without them run from the first, not
/// as another deload.
#[test]
fn phases_added_after_a_deload_start_plainly() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    deload_now(&mut app);
    app.now_ms += 30 * DAY;
    with_phases(&mut app);
    let phase = home(&mut app).phase.unwrap();
    assert_eq!((phase.name.as_str(), phase.detour), ("Volume", false));
}

/// The phase a running deload returns to taken away: the deload runs
/// on as it was (its weeks not started again), said first.
#[test]
fn a_running_deload_runs_on_when_its_return_goes() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    with_phases(&mut app);
    deload_now(&mut app);
    let started = app.account.phase_start.clone();
    app.now_ms += 3 * DAY;
    let kept = app.account.program.phases[1..].to_vec();
    let problems = set_phases(&mut app, kept);
    assert!(
        problems
            .iter()
            .any(|p| !p.error && p.message.contains("after it")),
        "{problems:?}"
    );
    assert_eq!(app.account.phase_start, started, "the deload as it was");
    assert!(home(&mut app).phase.unwrap().detour);
}

/// Taking away the phase running moves them on to the one after it,
/// said first; not back to the first. Taking away another moves
/// nothing.
#[test]
fn taking_away_the_phase_running_moves_on_not_back() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    with_phases(&mut app);
    let mut p: Program = (*app.account.program).clone();
    let mut peak = p.phases[1].clone();
    peak.id = "peak".into();
    peak.name = "Peak".into();
    p.phases.push(peak);
    let set = |app: &mut App, p: &Program| {
        app.call()
            .set_program(SetProgramRequest {
                program_json: p.to_json(),
                note: "x".into(),
                author: "app".into(),
                utc_offset_seconds: Some(36_000),
            })
            .unwrap()
            .problems
    };
    set(&mut app, &p);
    app.call()
        .start_phase(StartPhaseRequest {
            phase_id: "strength".into(),
            ..Default::default()
        })
        .unwrap();

    // Volume is first: without the move, that's where they'd go.
    p.phases.retain(|ph| ph.id != "strength");
    let problems = set(&mut app, &p);
    assert!(
        problems
            .iter()
            .any(|p| !p.error && p.path == "phases" && p.message.contains("Peak")),
        "{problems:?}"
    );
    assert_eq!(home(&mut app).phase.unwrap().name, "Peak");

    p.phases.retain(|ph| ph.id != "volume");
    let problems = set(&mut app, &p);
    assert!(problems.is_empty(), "{problems:?}");
    assert_eq!(home(&mut app).phase.unwrap().name, "Peak");
    let state = Account::fold(&app.log);
    assert_eq!(state.phase_start, app.account.phase_start, "it folds");
}
