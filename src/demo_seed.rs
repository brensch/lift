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
    user_setting, workout_mutation, AddLibraryTemplatesRequest, AdjustExerciseWeightRequest,
    AppendWorkoutMutationsRequest, BodyFigureConfig, CompleteSetRequest, CompletedSet,
    ExerciseDecision, ExerciseLog, ExerciseWeight, ImportHistory, ImportedWorkout, ProposedSet,
    StartSetRequest, StartWorkoutRequest, UpdateSettingRequest, UserSetting, Workout,
    WorkoutMutation,
};
use schlift_core::account::Account;
use schlift_core::api::Call;
use schlift_core::events::Event;
use schlift_core::program::{Program, WorkoutDef};
use schlift_core::weight_units::AppWeightUnit;
use serde::Deserialize;
use uuid::Uuid;

const DAY_MS: i64 = 86_400_000;
/// Working sets per lift in the history.
const SETS: i32 = 3;

/// Where a demo lifter's main lifts start, per lift in pounds, at
/// `strength` 0 (the bar) and 1 (very strong); linear between.
const STARTING_RANGE_LB: [(&str, f32, f32); 5] = [
    ("squat", 45.0, 315.0),
    ("bench_press", 35.0, 225.0),
    ("barbell_row", 45.0, 245.0),
    ("overhead_press", 45.0, 165.0),
    ("deadlift", 45.0, 385.0),
];

/// The other lifts' opening weights, as a share of a main lift's (the
/// range above only sets those): what a lifter that strong would
/// put on the bar, or hold in each hand. A lift none of these names opens
/// at nothing, and stays at its smallest step.
const ACCESSORIES: [(&str, &str, f32); 23] = [
    ("hip_thrust", "squat", 1.1),
    ("romanian_deadlift", "deadlift", 0.7),
    ("lunge", "squat", 0.15),
    ("calf_raise", "squat", 0.25),
    ("bulgarian_split_squat", "squat", 0.15),
    ("hip_abduction", "squat", 0.8),
    ("incline_dumbbell_press", "bench_press", 0.3),
    ("lateral_raise", "bench_press", 0.1),
    ("skull_crusher", "bench_press", 0.4),
    ("cable_fly", "bench_press", 0.25),
    ("tricep_pushdown", "bench_press", 0.4),
    ("dumbbell_row", "barbell_row", 0.3),
    ("rear_delt_fly", "barbell_row", 0.08),
    ("barbell_curl", "barbell_row", 0.4),
    ("hammer_curl", "barbell_row", 0.15),
    ("preacher_curl", "barbell_row", 0.35),
    ("t_bar_row", "barbell_row", 0.8),
    ("face_pull", "barbell_row", 0.35),
    ("shrug", "deadlift", 1.0),
    ("overhead_tricep_extension", "overhead_press", 0.25),
    ("arnold_press", "overhead_press", 0.25),
    ("cable_crunch", "squat", 0.6),
    ("russian_twist", "squat", 0.15),
];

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
    /// How far the body is from F (0) to M (1); none keeps the default.
    #[serde(default)]
    pub body: Option<f32>,
    /// Library workouts in the rotation, in order; the history cycles them.
    pub rotation: Vec<String>,
    /// Library workouts kept in the reserves.
    #[serde(default)]
    pub reserves: Vec<String>,
    /// Weeks of history, three sessions a week.
    #[serde(default = "default_weeks")]
    pub weeks: i64,
    /// Hours since the last session started, exactly (the history keeps
    /// its rhythm before it): what Home says is due when. None: two days
    /// and a morning ago.
    #[serde(default)]
    pub last_hours_ago: Option<i64>,
    /// How strong the lifter started, 0 (the bar) to 1 (very strong),
    /// along `STARTING_RANGE_LB`: where their history climbs from.
    #[serde(default = "default_strength")]
    pub strength: f32,
    /// A workout under way.
    #[serde(default)]
    pub live: Option<LiveSpec>,
    /// Accounts training with this one: they are in its session.
    #[serde(default)]
    pub together: Vec<String>,
    /// Someone else here it did some of its past workouts with. Both
    /// accounts say so of each other, alike, with one `last_hours_ago`.
    #[serde(default)]
    pub trained_with: Option<TrainedWith>,
    /// How much longer than prescribed it rests: 0.2 is a fifth.
    #[serde(default)]
    pub yap: f32,
    /// Lifts changed by hand in the live workout before anything is lifted,
    /// as the pencil on a lift in a workout changes them.
    #[serde(default)]
    pub set_lifts: Vec<SetLift>,
}

/// Past workouts done with someone: every `every`th, the latest `times` of
/// them, with a set more of each lift and `yap` more rest.
#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct TrainedWith {
    pub name: String,
    pub every: usize,
    pub times: usize,
    #[serde(default)]
    pub yap: f32,
}

impl TrainedWith {
    /// The session `ago` workouts before the last, if they shared it.
    fn session(&self, username: &str, ago: usize) -> Option<String> {
        let nth = ago / self.every;
        (ago.is_multiple_of(self.every) && nth < self.times).then(|| self.session_id(username, nth))
    }

    fn session_id(&self, username: &str, nth: usize) -> String {
        let other = self.name.as_str();
        let (a, b) = (username.min(other), username.max(other));
        format!("demo-{a}-{b}-{nth}")
    }
}

/// One lift's weight and reps in the live workout, changed by hand.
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
    /// The workout's motivational quote; the app picks one at random when
    /// it starts a workout, so a scene names one to look the same each time.
    #[serde(default)]
    pub motivation: String,
}

fn default_weeks() -> i64 {
    16
}

fn default_strength() -> f32 {
    0.3
}

/// One lift's history as it unfolds: a strength that climbs fast and then
/// slows, a slow wander around that curve, now and then a setback it climbs
/// back from (a cold, a bad week), and the day's form on top. Seeded from
/// the account and the lift, so a scene always seeds the same history.
struct LiftWalk {
    rng: u64,
    wander: f32,
    setback: f32,
}

impl LiftWalk {
    fn new(username: &str, exercise: &str) -> Self {
        // FNV-1a over the names: stable across builds and platforms.
        let mut h: u64 = 0xcbf2_9ce4_8422_2325;
        for b in username.bytes().chain([0]).chain(exercise.bytes()) {
            h = (h ^ u64::from(b)).wrapping_mul(0x0100_0000_01b3);
        }
        LiftWalk {
            rng: h,
            wander: 0.0,
            setback: 0.0,
        }
    }

    /// Uniform in [0, 1) (splitmix64).
    fn uniform(&mut self) -> f32 {
        self.rng = self.rng.wrapping_add(0x9e37_79b9_7f4a_7c15);
        let mut z = self.rng;
        z = (z ^ (z >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
        ((z ^ (z >> 31)) >> 40) as f32 / (1u64 << 24) as f32
    }

    /// Roughly normal, mean 0, deviation 1 (the sum of four uniforms).
    fn normal(&mut self) -> f32 {
        ((0..4).map(|_| self.uniform()).sum::<f32>() - 2.0) * 1.732
    }

    /// The day's session `weeks` into the history: weight, reps, and
    /// whether the last set came up short.
    fn session(&mut self, p: &Program, ex: &str, opening: f32, weeks: f32) -> (f32, i32, bool) {
        let r = p.resolve(ex, Default::default());
        let span = (r.rep_high - r.rep_low + 1).max(1);
        let reps = r.rep_low + (self.uniform() * span as f32) as i32 % span;
        self.wander = self.wander * 0.92 + self.normal() * 0.012;
        self.setback *= 0.82;
        if self.uniform() < 0.015 {
            self.setback += 0.08 + self.uniform() * 0.07;
        }
        let missed = self.uniform() < 0.12;
        if p.is_bodyweight(ex) {
            return (0.0, reps, missed);
        }
        // The one-rep max the opening weight was for (at the range's
        // middle), then the curve: most of the gain in the first year.
        let epley = |reps: i32| 1.0 + reps as f32 / 30.0;
        let middle = (r.rep_low + r.rep_high) / 2;
        let curve = 1.0 + 0.85 * (1.0 - (-weeks / 38.0).exp());
        let form = 1.0 + self.wander - self.setback + self.normal() * 0.015;
        let max = opening * epley(middle) * curve * form;
        let weight = p.snap_lb(ex, max / epley(reps), AppWeightUnit::Lb);
        (weight.max(p.step_lb(ex, AppWeightUnit::Lb)), reps, missed)
    }
}

/// One lifter's history so far: who they are, the weights each lift opened
/// at, and each lift's walk, made on its first session.
struct History<'a> {
    username: &'a str,
    openings: BTreeMap<String, f32>,
    walks: HashMap<String, LiftWalk>,
}

/// Who a past session was with, as it shows in the training.
struct Company {
    /// The session shared, or "".
    session_id: String,
    extra_sets: i32,
    /// How much longer than prescribed the rests ran.
    yap: f32,
}

/// One finished session of `template`, starting at `start`, `weeks` into
/// the lifter's history.
fn session(
    history: &mut History,
    template: &WorkoutDef,
    start: i64,
    weeks: f32,
    company: &Company,
) -> ImportedWorkout {
    let p = Program::builtin();
    let workout_id = Uuid::new_v4().to_string();
    let mut proposed = Vec::new();
    let mut completed = Vec::new();
    let mut logs = Vec::new();
    let mut clock = start + 120_000;
    for ex in &template.exercises {
        let ex = ex.as_str();
        let r = p.resolve(ex, Default::default());
        let opening = history.openings.get(ex).copied().unwrap_or(0.0);
        let username = history.username;
        let (weight, reps, missed) = history
            .walks
            .entry(ex.to_string())
            .or_insert_with(|| LiftWalk::new(username, ex))
            .session(&p, ex, opening, weeks);
        let warmups: &[f32] = if r.warmups { &[0.5, 0.75] } else { &[] };
        let mut sets: Vec<(f32, i32, i32, bool)> = warmups
            .iter()
            .map(|f| (p.snap_lb(ex, weight * f, AppWeightUnit::Lb), 5, 5, true))
            .collect();
        for set_no in 0..SETS + company.extra_sets {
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
            clock += 35_000 + (rest as f32 * (1.0 + company.yap) * 1000.0) as i64;
        }
        logs.push(ExerciseLog {
            lift_weight: None,
            answer: 0,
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
                progression_kind: r.progression.kind().to_string(),
                ..Default::default()
            }),
            changes: Vec::new(),
        });
    }
    ImportedWorkout {
        workout: Some(Workout {
            id: workout_id,
            name: template.name.clone(),
            started_at_ms: start,
            ended_at_ms: clock + 60_000,
            template_id: template.id.clone(),
            session_id: company.session_id.clone(),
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
fn live_session(
    account: &mut Account,
    template_id: &str,
    live: &LiveSpec,
    lifts: &[SetLift],
    now: i64,
) -> Vec<Event> {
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
        lifts: &[SetLift],
        start: i64,
    ) -> (Vec<Event>, i64) {
        let mut call = Call::new(account, start, Uuid::new_v4().to_string());
        call.set_options = crate::server::set_options();
        let started = call
            .start_workout(StartWorkoutRequest {
                template_id: template_id.to_string(),
                started_at_ms: start,
                motivation: live.motivation.clone(),
                ..Default::default()
            })
            .expect("the scene's workout starts");
        let mut state: Sets = (
            started.proposed_sets.clone(),
            started.completed_sets.clone(),
        );
        // The scene's lifts, changed as the pencil on a lift in the workout
        // changes them, before anything is lifted.
        for lift in lifts {
            if state.0.iter().any(|s| s.exercise == lift.exercise) {
                state = mutate(
                    &mut call,
                    workout_mutation::Mutation::AdjustExerciseWeight(AdjustExerciseWeightRequest {
                        workout_id: started.id.clone(),
                        exercise: lift.exercise.clone(),
                        working_weight: lift.weight,
                        target_reps: lift.reps,
                        sets: lift.sets.unwrap_or(0),
                    }),
                );
            }
        }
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
    let (_, now_is) = run(&mut account.clone(), template_id, live, lifts, 0);
    run(account, template_id, live, lifts, now - now_is).0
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
    db.begin_account(&user_id).await;
    if !spec.emoji.is_empty() || !spec.colour.is_empty() {
        db.update_user_profile(&user_id, &spec.emoji, &spec.colour, 0.0, 0)
            .await?;
    }
    tracing::info!(username, %user_id, "seeding demo account");
    if let Some(session_id) = in_session {
        db.join_session(session_id, &user_id).await?;
    }

    let now = now_ms();
    let mut account = db.read_account(&user_id, Clone::clone).await?;
    account.without_heart_rate = false;
    let mut events = Vec::new();
    if let Some(mix) = spec.body {
        let mut call = Call::new(&mut account, now, Uuid::new_v4().to_string());
        call.set_options = crate::server::set_options();
        call.update_setting(UpdateSettingRequest {
            setting: Some(UserSetting {
                setting: Some(user_setting::Setting::BodyFigure(BodyFigureConfig {
                    mix,
                    ..Default::default()
                })),
            }),
        })
        .expect("the scene's body is from 0 to 1");
        events.append(&mut call.events);
    }
    for (ids, in_rotation) in [(&spec.rotation, true), (&spec.reserves, false)] {
        if ids.is_empty() {
            continue;
        }
        let mut call = Call::new(&mut account, now, Uuid::new_v4().to_string());
        call.set_options = crate::server::set_options();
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

    let builtin = Program::builtin();
    let mut openings: BTreeMap<String, f32> = STARTING_RANGE_LB
        .iter()
        .filter(|(lift, _, _)| builtin.knows(lift))
        .map(|(lift, lo, hi)| {
            let lb = builtin.snap_lb(lift, lo + (hi - lo) * spec.strength, AppWeightUnit::Lb);
            (
                lift.to_string(),
                lb.max(builtin.opener_lb(lift, AppWeightUnit::Lb)),
            )
        })
        .collect();
    for (lift, main, share) in ACCESSORIES {
        let Some(&main_lb) = openings.get(main) else {
            continue;
        };
        if builtin.knows(lift) {
            let lb = builtin.snap_lb(lift, main_lb * share, AppWeightUnit::Lb);
            openings.insert(lift.to_string(), lb);
        }
    }
    let mut history = History {
        username,
        openings,
        walks: HashMap::new(),
    };
    // Sessions on a Mon/Wed/Fri rhythm, most recent one two days ago so the
    // recovery view shows a mix of recovered and recovering muscles (or
    // `last_hours_ago`, the rest moved with it).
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
                let start = match spec.last_hours_ago {
                    Some(hours) => now - (days_ago - 2) * DAY_MS - hours * 3_600_000,
                    None => now - days_ago * DAY_MS - 9 * 3_600_000 + (i as i64 % 3) * 600_000,
                };
                let weeks = (spec.weeks * 7 - days_ago) as f32 / 7.0;
                let with = spec.trained_with.as_ref();
                let shared = with.and_then(|w| Some((w, w.session(username, total - 1 - i)?)));
                let company = Company {
                    extra_sets: i32::from(shared.is_some()),
                    yap: spec.yap + shared.as_ref().map_or(0.0, |(w, _)| w.yap),
                    session_id: shared.map(|(_, id)| id).unwrap_or_default(),
                };
                session(&mut history, template, start, weeks, &company)
            })
            .collect();
        let mut call = Call::new(&mut account, now, Uuid::new_v4().to_string());
        call.set_options = crate::server::set_options();
        call.import_history(ImportHistory {
            workouts,
            starting_weights: history
                .openings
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

    if let Some(live) = &spec.live {
        let template_id = account
            .program
            .workouts
            .iter()
            .find(|w| {
                schlift_core::template_library::library()
                    .iter()
                    .any(|e| e.id == live.workout && e.name == w.name)
            })
            .map(|w| w.id.clone())
            .unwrap_or_else(|| {
                panic!(
                    "{username}: live workout {} isn't one of its workouts",
                    live.workout
                )
            });
        events.extend(live_session(
            &mut account,
            &template_id,
            live,
            &spec.set_lifts,
            now,
        ));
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
    for spec in &scenes.accounts {
        let Some(with) = &spec.trained_with else {
            continue;
        };
        let (me, them) = (
            db.get_user_by_name(&spec.name).await?,
            db.get_user_by_name(&with.name).await?,
        );
        let (Some(me), Some(them)) = (me, them) else {
            return Err(format!("{}: {} isn't in the scene file", spec.name, with.name).into());
        };
        // Once for the pair, and only when just seeded: into each session
        // and on to the next, then out of the last.
        if spec.name > with.name || db.are_friends(&me.id, &them.id).await? {
            continue;
        }
        for nth in (0..with.times).rev() {
            let session_id = with.session_id(&spec.name, nth);
            for user in [&me.id, &them.id] {
                db.join_session(&session_id, user).await?;
            }
        }
        for user in [&me.id, &them.id] {
            db.leave_session(&with.session_id(&spec.name, 0), user)
                .await?;
        }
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
        body: None,
        rotation: vec!["stronglifts_a".into(), "stronglifts_b".into()],
        reserves: Vec::new(),
        weeks: default_weeks(),
        last_hours_ago: None,
        strength: default_strength(),
        live: None,
        together: Vec::new(),
        trained_with: None,
        yap: 0.0,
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
                motivation: String::new(),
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

    /// The gym bro page's pair: friends, with the workouts they shared.
    #[tokio::test]
    async fn the_gym_bros_trained_together() {
        let dir = std::env::temp_dir().join(format!("lift-bros-{}", Uuid::new_v4()));
        let db = ServerDb::new_in_dir(&dir).await.unwrap();
        let scenes = concat!(env!("CARGO_MANIFEST_DIR"), "/store/scenes.yaml");
        seed_scenes(&db, scenes).await.unwrap();
        let (sam, me) = ("demo-sam", "demo-demo-bro");
        assert!(db.are_friends(sam, me).await.unwrap());
        for (user, other) in [(sam, me), (me, sam)] {
            let shared = db.trained_with(user).await.unwrap().remove(other).unwrap();
            let account = db.read_account(user, Clone::clone).await.unwrap();
            let together = account
                .workouts
                .iter()
                .filter(|w| shared.sessions.contains(&w.workout.session_id))
                .count();
            assert_eq!(together, 23, "{user}");
        }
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
