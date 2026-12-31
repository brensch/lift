//! Time-mocked recovery: build synthetic completed workouts at controlled
//! timestamps, advance `now`, and assert the windows behave.

use super::*;
use crate::history::WorkoutRecord;
use crate::pb::{CompletedSet, ProposedSet, Workout};

const DAY_MS: i64 = 24 * HOUR_MS;

/// A workout started at unix time `at` that completed `exercises` half an
/// hour later. Recovery counts from the start.
fn workout(at: i64, exercises: &[&str]) -> WorkoutRecord {
    let mut proposed = Vec::new();
    let mut completed = Vec::new();
    for (i, &ex) in exercises.iter().enumerate() {
        let id = format!("p{at}-{i}");
        proposed.push(ProposedSet {
            id: id.clone(),
            workout_id: "w".into(),
            workout_order: i as i32,
            exercise: ex.to_string(),
            target_reps: 5,
            target_weight: 100.0,
            ..Default::default()
        });
        completed.push(CompletedSet {
            id: format!("c{at}-{i}"),
            workout_id: "w".into(),
            proposed_set_id: id,
            actual_reps: 5,
            actual_weight: 100.0,
            ended_at_ms: at + 30 * 60_000,
            rest_until_ms: 0,
            ..Default::default()
        });
    }
    WorkoutRecord {
        workout: Workout {
            id: format!("w{at}"),
            name: "T".into(),
            started_at_ms: at,
            ended_at_ms: at + 30 * 60_000,
            session_id: String::new(),
            ..Default::default()
        },
        proposed_sets: proposed,
        completed_sets: completed,
        heart_rate: Vec::new(),
        exercise_logs: Vec::new(),
        ..Default::default()
    }
}

fn recovery_for(list: &[MuscleRecovery], muscle: &str) -> MuscleRecovery {
    list.iter().find(|r| r.muscle == muscle).unwrap().clone()
}

/// Squats train quads and glutes; both open a 48-hour window, and both
/// close it on schedule.
#[test]
fn a_squat_session_blocks_legs_for_two_days() {
    let t0 = 1_700_000_000_000i64;
    let history = vec![workout(t0, &["squat"])];

    let after = per_muscle_recovery(&Program::builtin_before(), &history);
    let quads = recovery_for(&after, "quads");
    assert!(!quads.is_recovered(t0 + HOUR_MS));
    assert_eq!(quads.recovered_at_ms, t0 + 48 * HOUR_MS);
    assert!(recovery_for(&after, "glutes").recovered_at_ms == t0 + 48 * HOUR_MS);
    // Chest untouched: recovered, never trained.
    let chest = recovery_for(&after, "chest");
    assert!(chest.is_recovered(t0 + HOUR_MS));
    assert_eq!(chest.last_trained_at_ms, 0);

    let later = per_muscle_recovery(&Program::builtin_before(), &history);
    assert!(recovery_for(&later, "quads").is_recovered(t0 + 2 * DAY_MS + HOUR_MS));
}

/// Small muscles come back faster than big ones.
#[test]
fn windows_scale_with_the_muscle() {
    let t0 = 1_700_000_000_000i64;
    let history = vec![workout(t0, &["barbell_curl", "crunch"])];
    let rec = per_muscle_recovery(&Program::builtin_before(), &history);
    assert_eq!(
        recovery_for(&rec, "biceps").recovered_at_ms,
        t0 + 36 * HOUR_MS
    );
    assert_eq!(
        recovery_for(&rec, "core").recovered_at_ms,
        t0 + 24 * HOUR_MS
    );
}

/// The most recent session that trained a muscle wins.
#[test]
fn the_latest_session_sets_the_clock() {
    let t0 = 1_700_000_000_000i64;
    let history = vec![
        workout(t0 - 5 * DAY_MS, &["bench_press"]),
        workout(t0, &["push_up"]),
    ];
    let rec = per_muscle_recovery(&Program::builtin_before(), &history);
    let chest = recovery_for(&rec, "chest");
    assert_eq!(chest.last_trained_at_ms, t0);
    assert_eq!(chest.hours_remaining(t0 + 24 * HOUR_MS), 24);
}

/// A planned-but-never-done set trains nothing.
#[test]
fn unfinished_sets_do_not_count() {
    let t0 = 1_700_000_000_000i64;
    let mut record = workout(t0, &["squat"]);
    record.completed_sets.clear();
    let rec = per_muscle_recovery(&Program::builtin_before(), &[record]);
    assert!(recovery_for(&rec, "quads").is_recovered(t0 + HOUR_MS));
}

/// Always all ten muscles, in catalog order.
#[test]
fn every_muscle_reports() {
    let rec = per_muscle_recovery(&Program::builtin_before(), &[] as &[WorkoutRecord]);
    assert_eq!(
        rec.len(),
        Program::builtin_before().muscles.len(),
        "tracked or not"
    );
    for entry in &rec {
        assert!(entry.is_recovered(1_000));
    }
}
