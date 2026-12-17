//! Everyone's training, counted for the admin page.

use super::*;
use crate::db::AccountRow;
use std::collections::{BTreeMap, HashMap, HashSet};

/// The most workouts one training answer lists; the counts cover them all.
const MAX_WORKOUTS_LISTED: usize = 500;

/// An account's training, folded from its events for one answer.
#[derive(Default)]
pub(super) struct Training {
    /// Finished workouts, newest first.
    pub(super) workouts: Vec<WorkoutWithSummary>,
    pub(super) lifting_now: bool,
}

/// Everyone's accounts and training as the admin page shows them.
pub(super) fn training_stats(
    accounts: Vec<(AccountRow, Training)>,
    together: &HashSet<String>,
    days: i32,
    since_ms: i64,
) -> GetTrainingStatsResponse {
    let mut response = GetTrainingStatsResponse {
        days,
        ..Default::default()
    };
    // Per UTC day: workouts started, and who started them.
    let mut daily: BTreeMap<i64, (i64, HashSet<String>)> = BTreeMap::new();
    // Per exercise: sets, volume, and who did it.
    let mut exercises: HashMap<String, (i64, f64, HashSet<String>)> = HashMap::new();

    for (row, training) in accounts {
        let mut user = AdminUser {
            username: row.username.clone(),
            created_at: row.created_at,
            last_seen_ms: row.last_seen_ms,
            platform: row.platform,
            app_version: row.app_version,
            passkeys: row.passkeys,
            logins: row.logins,
            events: row.events,
            is_admin: row.is_admin,
            lifting_now: training.lifting_now,
            ..Default::default()
        };
        for entry in &training.workouts {
            let (Some(workout), Some(summary)) = (&entry.workout, &entry.summary) else {
                continue;
            };
            user.workouts += 1;
            user.volume_lb += summary.total_volume as f64;
            user.last_workout_at_ms = user.last_workout_at_ms.max(workout.started_at_ms);
            response.workouts_total += 1;
            if workout.started_at_ms < since_ms {
                continue;
            }
            user.workouts_in_window += 1;
            response.workouts_in_window += 1;
            response.volume_lb_in_window += summary.total_volume as f64;
            let day = daily
                .entry(workout.started_at_ms.div_euclid(86_400_000))
                .or_default();
            day.0 += 1;
            day.1.insert(row.user_id.clone());
            for exercise in &summary.exercises {
                let used = exercises.entry(exercise.exercise.clone()).or_default();
                used.0 += exercise.total_sets as i64;
                used.1 += exercise.total_volume as f64;
                used.2.insert(row.user_id.clone());
            }
            response.workouts.push(AdminWorkout {
                username: row.username.clone(),
                name: workout.name.clone(),
                started_at_ms: workout.started_at_ms,
                duration_ms: summary.duration_ms,
                volume_lb: summary.total_volume as f64,
                sets: summary.exercises.iter().map(|e| e.total_sets).sum(),
                exercises: summary.exercises.len() as i32,
                together: together.contains(&workout.id),
            });
        }
        if user.workouts_in_window > 0 {
            response.lifters_in_window += 1;
        }
        response.users.push(user);
    }

    response.users.sort_by(|a, b| {
        (b.last_seen_ms, b.created_at)
            .cmp(&(a.last_seen_ms, a.created_at))
            .then_with(|| a.username.cmp(&b.username))
    });
    response.workouts.sort_by(|a, b| {
        b.started_at_ms
            .cmp(&a.started_at_ms)
            .then_with(|| a.username.cmp(&b.username))
    });
    response.workouts.truncate(MAX_WORKOUTS_LISTED);
    response.daily = daily
        .into_iter()
        .map(|(epoch_day, (workouts, lifters))| TrainingDay {
            epoch_day,
            workouts,
            lifters: lifters.len() as i64,
        })
        .collect();
    response.exercises = exercises
        .into_iter()
        .map(|(exercise, (sets, volume_lb, lifters))| ExerciseUse {
            name: exercise_name(&exercise),
            exercise,
            sets,
            lifters: lifters.len() as i64,
            volume_lb,
        })
        .collect();
    response.exercises.sort_by(|a, b| {
        b.sets
            .cmp(&a.sets)
            .then_with(|| a.exercise.cmp(&b.exercise))
    });
    response
}

/// What the admin page calls a lift: the built-in program's name, or the key
/// made readable (`zercher_squat` → `Zercher squat`) for one of a lifter's
/// own.
fn exercise_name(key: &str) -> String {
    if let Some(def) = schlift_core::program::Program::builtin().exercise(key) {
        return def.name.clone();
    }
    let words = key.replace('_', " ");
    let mut chars = words.chars();
    match chars.next() {
        Some(first) => first.to_uppercase().chain(chars).collect(),
        None => String::new(),
    }
}
