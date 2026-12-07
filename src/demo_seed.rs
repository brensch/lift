//! Demo accounts with weeks of believable training history, for store
//! screenshots and local demos.
//!
//! Compiled only with the `test-auth` feature, like dev login, so it cannot
//! exist in a production binary. Two ways in, both at startup:
//!
//! - `SEED_SCENES=<file>`: every account the file describes (see
//!   `store/scenes.yaml`): its workouts, its history, a workout under way
//!   stopped at any set, and who is training with it.
//! - `SEED_DEMO_USER=<name>`: `<name>` with sixteen weeks of finished
//!   sessions, and `<name>-live` with the same plus a session under way.
//!
//! A no-op for a user that already exists. The account is written as events,
//! made by the core's own API: the history as one import of plain, rising
//! sessions (the core's walk works out each lift's max from them, as it
//! would for anyone's), the live session through the real start, so it is
//! planned by the same rules as every other. The phone pulls it on sign-in
//! like any account.

use std::collections::{BTreeMap, HashMap};

use crate::db::{DbResult, ServerDb};
use crate::time::now_ms;
use schlift::workout::v1::{
    workout_mutation, AddLibraryTemplatesRequest, AppendWorkoutMutationsRequest,
    CompleteSetRequest, CompletedSet, ExerciseDecision, ExerciseLog, ExerciseWeight, ImportHistory,
    ImportedWorkout, ProposedSet, SetOverrideRequest, StartSetRequest, StartWorkoutRequest,
    Workout, WorkoutMutation,
};
use schlift_core::account::Account;
use schlift_core::api::Call;
use schlift_core::events::Event;
use schlift_core::onboarding::starting_weights_for_strength;
use schlift_core::program::Program;
use schlift_core::weight_units::AppWeightUnit;
use serde::Deserialize;
use uuid::Uuid;

const DAY_MS: i64 = 86_400_000;
/// Working sets per lift in the history.
const SETS: i32 = 3;

/// The accounts a scene file describes.
#[derive(Debug, Deserialize)]
pub struct Scenes {
    pub accounts: Vec<AccountSpec>,
}

/// One account: who it is, its workouts, how long it has trained, and the
/// workout it is in the middle of, if any.
#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AccountSpec {
    /// The username, as dev login takes it.
    pub name: String,
    /// The profile's emoji and colour (#RRGGBB); empty keeps the default.
    #[serde(default)]
    pub emoji: String,
    #[serde(default)]
    pub colour: String,
    /// Library workouts in the rotation, in order; the history cycles them.
    pub rotation: Vec<String>,
    /// Library workouts kept in the reserves.
    #[serde(default)]
    pub reserves: Vec<String>,
    /// Weeks of history, three sessions a week.
    #[serde(default = "default_weeks")]
    pub weeks: i64,
    /// Where the lifter sits on the setup slider (0 new, 1 strong).
    #[serde(default = "default_strength")]
    pub strength: f32,
    /// A workout under way.
    #[serde(default)]
    pub live: Option<LiveSpec>,
    /// Accounts training with this one: they are in its session.
    #[serde(default)]
    pub together: Vec<String>,
    /// Lifts set by hand after the history, as the app's weight sheet sets
    /// them: the next workout plans them at exactly this.
    #[serde(default)]
    pub set_lifts: Vec<SetLift>,
}

/// One lift's next weight and reps, set by hand.
#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SetLift {
    pub exercise: String,
    /// Pounds.
    pub weight: f32,
    pub reps: i32,
    #[serde(default)]
    pub sets: Option<i32>,
}

/// A workout under way: which, how far it has got, and whether the next
/// set is being lifted right now (else its rest is running).
#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct LiveSpec {
    /// The library workout (in the rotation or the reserves) it is.
    pub workout: String,
    /// Planned sets done, in the order they come, warmups included.
    #[serde(default)]
    pub sets_done: usize,
    /// The next set was started this many seconds ago; 0: it hasn't been,
    /// and the last set ended just now.
    #[serde(default)]
    pub lifting_for_seconds: i64,
}

fn default_weeks() -> i64 {
    16
}

fn default_strength() -> f32 {
    0.3
}

/// What the lifter did on their `n`th session of a lift (0-based): reps
/// climb the class's range a rep a session and the weight steps up past the
/// top, from `opening`. Every ninth session the last set comes up a rep
/// short. Simple and rising; the core's walk works out the max from it.
fn session_of(p: &Program, ex: &str, opening: f32, n: i32) -> (f32, i32, bool) {
    let r = p.class_of(ex);
    let span = r.rep_high - r.rep_low + 1;
    let reps = r.rep_low + n % span;
    let weight = if p.is_bodyweight(ex) {
        0.0
    } else {
        let step = p.step_lb(ex, AppWeightUnit::Lb);
        p.snap_lb(ex, opening + step * (n / span) as f32, AppWeightUnit::Lb)
    };
    (weight, reps, n % 9 == 8)
}

/// One finished session of `exercises`, starting at `start`. `done` counts
/// each lift's sessions so far and is advanced.
fn session(
    name: &str,
    template_id: &str,
    exercises: &[String],
    openings: &BTreeMap<String, f32>,
    done: &mut HashMap<String, i32>,
    start: i64,
) -> ImportedWorkout {
    let p = Program::builtin();
    let workout_id = Uuid::new_v4().to_string();
    let mut proposed = Vec::new();
    let mut completed = Vec::new();
    let mut logs = Vec::new();
    let mut clock = start + 120_000;
    for ex in exercises {
        let ex = ex.as_str();
        let r = p.class_of(ex).clone();
        let n = done.entry(ex.to_string()).or_insert(0);
        let opening = openings.get(ex).copied().unwrap_or(0.0);
        let (weight, reps, missed) = session_of(&p, ex, opening, *n);
        *n += 1;
        let warmups: &[f32] = if r.warmups { &[0.5, 0.75] } else { &[] };
        let mut sets: Vec<(f32, i32, i32, bool)> = warmups
            .iter()
            .map(|f| (p.snap_lb(ex, weight * f, AppWeightUnit::Lb), 5, 5, true))
            .collect();
        for set_no in 0..SETS {
            let actual = if missed && set_no == SETS - 1 {
                reps - 1
            } else {
                reps
            };
            sets.push((weight, reps, actual, false));
        }
        for (w, target, actual, warmup) in sets {
            let rest = if warmup { 60 } else { r.rest_seconds };
            let id = Uuid::new_v4().to_string();
            proposed.push(ProposedSet {
                id: id.clone(),
                workout_id: workout_id.clone(),
                workout_order: proposed.len() as i32,
                exercise: ex.to_string(),
                target_reps: target,
                target_weight: w,
                warmup,
                rest_seconds: rest,
                ..Default::default()
            });
            completed.push(CompletedSet {
                id: Uuid::new_v4().to_string(),
                workout_id: workout_id.clone(),
                proposed_set_id: id,
                actual_reps: actual,
                actual_weight: w,
                started_at_ms: clock,
                ended_at_ms: clock + 35_000,
                rest_until_ms: clock + 35_000 + i64::from(rest) * 1000,
                ..Default::default()
            });
            clock += 35_000 + i64::from(rest) * 1000;
        }
        logs.push(ExerciseLog {
            decision: Some(ExerciseDecision {
                exercise: ex.to_string(),
                sets: SETS,
                reps,
                weight,
                rest_seconds: r.rest_seconds,
                warmups: r.warmups,
                rep_low: r.rep_low,
                rep_high: r.rep_high,
                max: p
                    .estimate
                    .max_needed(weight, reps, SETS, p.is_bodyweight(ex)),
                progression: p.progression_name(ex).to_string(),
                progression_kind: p.progression_of(ex).kind().to_string(),
                ..Default::default()
            }),
            changes: Vec::new(),
        });
    }
    ImportedWorkout {
        workout: Some(Workout {
            id: workout_id,
            name: name.to_string(),
            started_at_ms: start,
            ended_at_ms: clock + 60_000,
            template_id: template_id.to_string(),
            ..Default::default()
        }),
        proposed_sets: proposed,
        completed_sets: completed,
        exercise_logs: logs,
        ..Default::default()
    }
}

/// The live workout: started through the real API, its first `sets_done`
/// sets done in order, slid back in time so that either the next set
/// started `lifting_for_seconds` ago or the last set ended just now:
/// nothing lies in the future.
fn live_session(account: &mut Account, template_id: &str, live: &LiveSpec, now: i64) -> Vec<Event> {
    fn mutate(call: &mut Call, mutation: workout_mutation::Mutation) -> Sets {
        call.append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![WorkoutMutation {
                mutation: Some(mutation),
            }],
        })
        .expect("a planned set moves on")
        .workout_state
        .map(|w| (w.proposed_sets, w.completed_sets))
        .unwrap_or_default()
    }
    // Runs the workout from `start`; returns its events and the moment to
    // line up with now.
    fn run(
        account: &mut Account,
        template_id: &str,
        live: &LiveSpec,
        start: i64,
    ) -> (Vec<Event>, i64) {
        let mut call = Call::new(account, start, Uuid::new_v4().to_string());
        let started = call
            .start_workout(StartWorkoutRequest {
                template_id: template_id.to_string(),
                started_at_ms: start,
                ..Default::default()
            })
            .expect("the scene's workout starts");
        let mut state: Sets = (
            started.proposed_sets.clone(),
            started.completed_sets.clone(),
        );
        let mut clock = start + 120_000;
        let mut last_done = start;
        for _ in 0..live.sets_done {
            let Some(set) = next_set(&state) else { break };
            // Started, then done after a warmup's 30 s or a work set's 40 s,
            // as the app does it: the lifting shows on the heart chart.
            mutate(
                &mut call,
                workout_mutation::Mutation::StartSet(StartSetRequest {
                    workout_id: started.id.clone(),
                    proposed_set_id: set.id.clone(),
                    started_at_ms: clock,
                }),
            );
            clock += if set.warmup { 30_000 } else { 40_000 };
            state = mutate(
                &mut call,
                workout_mutation::Mutation::CompleteSet(CompleteSetRequest {
                    workout_id: started.id.clone(),
                    proposed_set_id: set.id.clone(),
                    actual_reps: set.target_reps,
                    actual_weight: set.target_weight,
                    completed_at_ms: clock,
                }),
            );
            last_done = clock;
            clock = state
                .1
                .iter()
                .find(|c| c.proposed_set_id == set.id)
                .map(|c| c.rest_until_ms)
                .unwrap_or(clock);
        }
        let mut now_is = last_done;
        if live.lifting_for_seconds > 0 {
            if let Some(set) = next_set(&state) {
                mutate(
                    &mut call,
                    workout_mutation::Mutation::StartSet(StartSetRequest {
                        workout_id: started.id.clone(),
                        proposed_set_id: set.id.clone(),
                        started_at_ms: clock,
                    }),
                );
                now_is = clock + live.lifting_for_seconds * 1000;
            }
        }
        (std::mem::take(&mut call.events), now_is)
    }
    // A dry run on a copy finds how long it takes; the real one is shifted.
    let (_, now_is) = run(&mut account.clone(), template_id, live, 0);
    run(account, template_id, live, now - now_is).0
}

/// A workout's planned sets and the ones done.
type Sets = (Vec<ProposedSet>, Vec<CompletedSet>);

/// The workout's next set to lift: the first planned one not done or
/// cancelled, in the order they come.
fn next_set((proposed, completed): &Sets) -> Option<ProposedSet> {
    let mut sets: Vec<&ProposedSet> = proposed
        .iter()
        .filter(|p| !p.cancelled && !completed.iter().any(|c| c.proposed_set_id == p.id))
        .collect();
    sets.sort_by_key(|p| p.workout_order);
    sets.first().map(|p| (*p).clone())
}

/// Seed one account as [spec] describes it.
/// In [in_session], if one is given: joined before its training is written,
/// as the server keeps a session member's workout for partners only from
/// what is written while they are in it, and its live workout the one
/// they do there.
async fn seed_one(db: &ServerDb, spec: &AccountSpec, in_session: Option<&str>) -> DbResult<()> {
    let username = spec.name.as_str();
    if db.get_user_by_name(username).await?.is_some() {
        tracing::info!(username, "demo user already exists; not reseeding");
        return Ok(());
    }
    let user_id = format!("demo-{}", username.trim().to_lowercase());
    db.create_user_with_id(&user_id, username).await?;
    if !spec.emoji.is_empty() || !spec.colour.is_empty() {
        db.update_user_profile(&user_id, &spec.emoji, &spec.colour, 0.0, 0)
            .await?;
    }
    tracing::info!(username, %user_id, "seeding demo account");
    if let Some(session_id) = in_session {
        db.join_session(session_id, &user_id).await?;
    }

    let now = now_ms();
    let mut account = Account::default();
    let mut events = Vec::new();
    for (ids, in_rotation) in [(&spec.rotation, true), (&spec.reserves, false)] {
        if ids.is_empty() {
            continue;
        }
        let mut call = Call::new(&mut account, now, Uuid::new_v4().to_string());
        call.add_library_templates(AddLibraryTemplatesRequest {
            library_ids: ids.clone(),
            in_rotation,
        })
        .expect("the scene's workouts are in the library");
        events.append(&mut call.events);
    }
    let rotation: Vec<_> = account
        .program
        .workouts
        .iter()
        .filter(|w| w.rotation)
        .cloned()
        .collect();

    let openings: BTreeMap<String, f32> =
        starting_weights_for_strength(&Program::builtin(), spec.strength, AppWeightUnit::Lb)
            .into_iter()
            .collect();
    let mut done = HashMap::new();
    // Sessions on a Mon/Wed/Fri rhythm, most recent one two days ago so the
    // recovery view shows a mix of recovered and recovering muscles.
    let mut session_days: Vec<i64> = (0..spec.weeks)
        .flat_map(|week| [0, 2, 4].map(|offset| 2 + week * 7 + offset))
        .collect();
    session_days.sort_unstable_by(|a, b| b.cmp(a)); // oldest first
    let total = session_days.len();
    if !rotation.is_empty() && total > 0 {
        let workouts: Vec<ImportedWorkout> = session_days
            .into_iter()
            .enumerate()
            .map(|(i, days_ago)| {
                let template = &rotation[i % rotation.len()];
                // 07:10 local-ish start, ~55 minutes long.
                let start = now - days_ago * DAY_MS - 9 * 3_600_000 + (i as i64 % 3) * 600_000;
                session(
                    &template.name,
                    &template.id,
                    &template.exercises,
                    &openings,
                    &mut done,
                    start,
                )
            })
            .collect();
        let mut call = Call::new(&mut account, now, Uuid::new_v4().to_string());
        call.import_history(ImportHistory {
            workouts,
            starting_weights: openings
                .iter()
                .map(|(exercise, &weight_lb)| ExerciseWeight {
                    exercise: exercise.clone(),
                    weight_lb,
                })
                .collect(),
        })
        .expect("the demo history imports");
        events.append(&mut call.events);
    }

    for lift in &spec.set_lifts {
        let mut call = Call::new(&mut account, now, Uuid::new_v4().to_string());
        call.set_override(SetOverrideRequest {
            exercise: lift.exercise.clone(),
            weight: lift.weight,
            reps: lift.reps,
            sets: lift.sets,
        })
        .expect("the scene's lift is set");
        events.append(&mut call.events);
    }

    if let Some(live) = &spec.live {
        let template_id = account
            .program
            .workouts
            .iter()
            .find(|w| w.from_library == live.workout)
            .map(|w| w.id.clone())
            .unwrap_or_else(|| {
                panic!(
                    "{username}: live workout {} isn't one of its workouts",
                    live.workout
                )
            });
        events.extend(live_session(&mut account, &template_id, live, now));
        tracing::info!(username, workout = %account.active_workout_id, "live session in progress");
    }

    db.push_events(&user_id, events).await?;
    if let (Some(session_id), false) = (in_session, account.active_workout_id.is_empty()) {
        db.put_workout_in_session(session_id, &user_id, &account.active_workout_id)
            .await?;
    }
    tracing::info!(username, sessions = total, "demo account seeded");
    Ok(())
}

/// Every account in the scene file at [path], then the sessions they train
/// in together.
pub async fn seed_scenes(
    db: &ServerDb,
    path: &str,
) -> Result<(), Box<dyn std::error::Error + Send + Sync>> {
    let text = std::fs::read_to_string(path)?;
    let scenes: Scenes = serde_yaml::from_str(&text)?;
    // Each account's session, if it trains with others: a new one for each
    // that names partners, them in it too.
    let mut sessions = std::collections::HashMap::new();
    for spec in &scenes.accounts {
        if spec.together.is_empty() {
            continue;
        }
        let session_id = Uuid::new_v4().to_string();
        for name in std::iter::once(&spec.name).chain(&spec.together) {
            if !scenes.accounts.iter().any(|a| &a.name == name) {
                return Err(format!("{}: {name} isn't in the scene file", spec.name).into());
            }
            sessions.insert(name.clone(), session_id.clone());
        }
    }
    for spec in &scenes.accounts {
        seed_one(db, spec, sessions.get(&spec.name).map(String::as_str)).await?;
    }
    // Written now, not when the ledger next goes quiet.
    db.flush().await?;
    Ok(())
}

/// The demo lifter `<username>` and `<username>-live`, mid-workout.
pub async fn seed_demo_user(db: &ServerDb, username: &str) -> DbResult<()> {
    let spec = AccountSpec {
        name: username.to_string(),
        emoji: String::new(),
        colour: String::new(),
        rotation: vec!["stronglifts_a".into(), "stronglifts_b".into()],
        reserves: Vec::new(),
        weeks: default_weeks(),
        strength: default_strength(),
        live: None,
        together: Vec::new(),
        set_lifts: Vec::new(),
    };
    seed_one(db, &spec, None).await?;
    // The next workout in the rotation, its first two exercises done.
    seed_one(
        db,
        &AccountSpec {
            name: format!("{username}-live"),
            live: Some(LiveSpec {
                workout: if default_weeks() * 3 % 2 == 0 {
                    "stronglifts_a".into()
                } else {
                    "stronglifts_b".into()
                },
                sets_done: 14,
                lifting_for_seconds: 0,
            }),
            ..spec
        },
        None,
    )
    .await?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use schlift_core::plan::Planner;

    #[tokio::test]
    async fn the_demo_history_walks_to_rising_maxes() {
        let dir = std::env::temp_dir().join(format!("lift-demo-seed-{}", Uuid::new_v4()));
        let db = ServerDb::new_in_dir(&dir).await.unwrap();
        seed_demo_user(&db, "demo").await.unwrap();
        let account = db.read_account("demo-demo", Clone::clone).await.unwrap();
        assert_eq!(account.workouts.len() as i64, default_weeks() * 3);
        assert!(account.active_workout_id.is_empty());
        let walk = Planner::new(&account, now_ms()).walk("squat");
        let (first, last) = (walk.points.first().unwrap().1, walk.max.unwrap());
        assert!(last > first, "the squat's max rises: {first} -> {last}");

        let live = db
            .read_account("demo-demo-live", Clone::clone)
            .await
            .unwrap();
        let workout = live.active_workout().expect("a session under way");
        assert!(!workout.completed_sets.is_empty());
        assert!(workout
            .exercise_logs
            .iter()
            .all(|log| log.decision.is_some()));
    }

    /// The store's scenes: each partner in a session is seen mid-workout,
    /// as their partners' phones fold them.
    #[tokio::test]
    async fn the_store_scenes_train_together() {
        let dir = std::env::temp_dir().join(format!("lift-scenes-{}", Uuid::new_v4()));
        let db = ServerDb::new_in_dir(&dir).await.unwrap();
        let scenes = concat!(env!("CARGO_MANIFEST_DIR"), "/store/scenes.yaml");
        seed_scenes(&db, scenes).await.unwrap();
        let group = db.get_user_by_name("demo-group").await.unwrap().unwrap();
        let session = db
            .get_user_current_session(&group.id)
            .await
            .unwrap()
            .expect("in a session");
        let workouts = db.session_workouts(&session).await.unwrap();
        assert_eq!(workouts.len(), 3);
        for (user, workout) in workouts {
            let events: Vec<Event> = db
                .workout_events(&user, &workout)
                .await
                .unwrap()
                .into_iter()
                .filter(|e| schlift_core::session::shared_with_partners(&e.fact))
                .collect();
            let status =
                schlift_core::session::partner_status(&events, now_ms() - 1000, 0, now_ms())
                    .expect("on show");
            assert_eq!(
                status.active_workout_id,
                workout,
                "{user}: {} events",
                events.len()
            );
        }
    }
}
