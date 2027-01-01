//! The account's API end to end, as the app uses it: onboarding → home →
//! start → sets done → end → the next plan follows. Every test also checks
//! that replaying the recorded events rebuilds exactly the same account.

use schlift_core::account::{Account, CoreError};
use schlift_core::api::{Call, View};
use schlift_core::events::{Event, Fact, WorkoutStarted};
use schlift_core::pb::workout_mutation::Mutation;
use schlift_core::pb::*;
use uuid::Uuid;

mod batches;
mod body_measures;
mod body_weight;
mod builds;
mod calibration;
mod changes;
mod ending;
mod fields;
mod heart_rate_fold;
mod home_and_onboarding;
mod how_it_went;
mod imports;
mod lifting;
mod live_edits;
mod merged;
mod merges;
mod overrides;
mod phases;
mod programs;
mod recorded;
mod records;
mod refused_writes;
mod rep_step;
mod rotation;
mod sessions;
mod set_types;
mod sets;
mod settings;
mod small_muscles;
mod starting_weights;
mod templates;
mod the_log;
mod the_walk;
mod time_left;
mod weight_log;

/// One change to a workout, as the app sends it.
fn mutation(m: Mutation) -> WorkoutMutation {
    WorkoutMutation { mutation: Some(m) }
}

/// A plausible "now" for tests that read the clock.
const NOW: i64 = 1_800_000_000_000;
const DAY: i64 = 24 * 3_600_000;

/// The phone, minus storage: an account, a clock and the event log.
struct App {
    account: Account,
    now_ms: i64,
    log: Vec<Event>,
}

impl App {
    fn new() -> Self {
        Self::of(builds::this())
    }

    /// A new account, which counts by small muscles from its first event or
    /// not at all.
    fn of(small: bool) -> Self {
        let mut app = Self {
            account: Account::default(),
            now_ms: NOW,
            log: Vec::new(),
        };
        if small {
            app.switch();
        }
        app
    }

    /// The server's word that the account counts by small muscles from now
    /// on, as it writes it once it is switched.
    fn switch(&mut self) {
        let says = builds::says(self.now_ms);
        self.account.apply(&says).expect("it is taken");
        self.log.push(says);
    }

    /// What was recorded, but for the event that only says the account counts
    /// by small muscles.
    fn recorded(&self) -> Vec<&Event> {
        let says = |e: &&Event| matches!(&e.fact, Fact::MuscleGroupsOrdered(ordered) if ordered.ids.is_empty());
        self.log.iter().filter(|e| !says(e)).collect()
    }

    fn view(&self) -> View<'_> {
        View::new(&self.account, self.now_ms)
    }

    fn call(&mut self) -> Recording<'_> {
        let id = Uuid::new_v4().to_string();
        Recording {
            call: Call::new(&mut self.account, self.now_ms, id),
            log: &mut self.log,
        }
    }
}

/// A call whose events land in the app's log when it's done.
struct Recording<'a> {
    call: Call<'a>,
    log: &'a mut Vec<Event>,
}

impl<'a> std::ops::Deref for Recording<'a> {
    type Target = Call<'a>;
    fn deref(&self) -> &Self::Target {
        &self.call
    }
}

impl std::ops::DerefMut for Recording<'_> {
    fn deref_mut(&mut self) -> &mut Self::Target {
        &mut self.call
    }
}

impl Drop for Recording<'_> {
    fn drop(&mut self) {
        self.log.append(&mut self.call.events);
    }
}

impl Drop for App {
    /// Replaying the log rebuilds the account exactly: the same ids, the
    /// same times, the same everything.
    fn drop(&mut self) {
        if std::thread::panicking() {
            return;
        }
        assert_eq!(Account::fold(&self.log), self.account, "replay rebuilds it");
        builds::each_reads(&self.log);
        // The server's fold is the same, less every heart-rate reading.
        let mut server = self.account.clone();
        server.without_heart_rate = true;
        for record in &mut server.workouts {
            std::sync::Arc::make_mut(record).heart_rate.clear();
        }
        assert_eq!(
            Account::fold_without_heart_rate(&self.log),
            server,
            "the server's fold is the phone's without heart rate"
        );
    }
}

/// Setup's defaults (the StrongLifts workouts), then the built-in rules
/// again: what most of these tests walk is the estimated max.
/// The body picked, from F (0) to M (1), which says where a lift never done
/// starts.
fn set_body(app: &mut App, mix: f32) {
    app.call()
        .update_setting(UpdateSettingRequest {
            setting: Some(UserSetting {
                setting: Some(user_setting::Setting::BodyFigure(BodyFigureConfig {
                    mix,
                    ..Default::default()
                })),
            }),
        })
        .unwrap();
}

fn onboard(app: &mut App, unit: WeightUnit) -> GetHomeResponse {
    app.call()
        .complete_onboarding(CompleteOnboardingRequest {
            unit: unit as i32,
            ..Default::default()
        })
        .unwrap();
    app.call()
        .reset_program(ResetProgramRequest::default())
        .unwrap();
    app.view().home()
}

fn home(app: &mut App) -> GetHomeResponse {
    app.view().get_home(GetHomeRequest::default()).unwrap()
}

/// The lift's plan on its own at the app's now.
fn plan(app: &App, exercise: &str) -> ExerciseDecision {
    app.view()
        .exercise_plan(exercise)
        .decision
        .expect("every plan has a decision")
}

fn kinds(d: &ExerciseDecision) -> Vec<PlanReasonKind> {
    d.reasons
        .iter()
        .map(|r| PlanReasonKind::try_from(r.kind).unwrap())
        .collect()
}

/// A finished session of one lift brought in by import: one working set per
/// entry of `reps`, each at `weight` against `target`, ending at `end`.
/// Returns its workout id.
fn import_session(
    app: &mut App,
    exercise: &str,
    weight: f32,
    target: i32,
    reps: &[i32],
    end: i64,
) -> String {
    let id = Uuid::new_v4().to_string();
    let mut workout = ImportedWorkout {
        workout: Some(Workout {
            id: id.clone(),
            name: "Imported".into(),
            started_at_ms: end - 3_600_000,
            ended_at_ms: end,
            ..Default::default()
        }),
        ..Default::default()
    };
    for (n, done) in reps.iter().enumerate() {
        let set_id = format!("{id}:{n}");
        workout.proposed_sets.push(ProposedSet {
            id: set_id.clone(),
            workout_id: id.clone(),
            workout_order: n as i32,
            exercise: exercise.to_string(),
            target_reps: target,
            target_weight: weight,
            rest_seconds: 120,
            ..Default::default()
        });
        workout.completed_sets.push(CompletedSet {
            id: format!("{set_id}:done"),
            workout_id: id.clone(),
            proposed_set_id: set_id,
            actual_reps: *done,
            actual_weight: weight,
            ended_at_ms: end - 600_000 + n as i64 * 100_000,
            ..Default::default()
        });
    }
    app.call()
        .import_history(ImportHistory {
            workouts: vec![workout],
            starting_weights: vec![],
        })
        .unwrap();
    id
}

fn start(app: &mut App, exercises: &[&str]) -> StartWorkoutResponse {
    app.call()
        .start_workout(StartWorkoutRequest {
            exercises: exercises.iter().map(|e| e.to_string()).collect(),
            ..Default::default()
        })
        .unwrap()
}

fn working(sets: &[ProposedSet], exercise: &str) -> Vec<ProposedSet> {
    sets.iter()
        .filter(|s| s.exercise == exercise && !s.warmup && !s.calibration && !s.cancelled)
        .cloned()
        .collect()
}

/// Do every working set of a workout at the given reps, a minute apart from
/// `from`, then end it. Returns the end time.
fn finish(
    app: &mut App,
    started: &StartWorkoutResponse,
    reps_for: impl Fn(&ProposedSet) -> i32,
    from: i64,
) -> i64 {
    let mut ts = from;
    for set in started
        .proposed_sets
        .iter()
        .filter(|s| !s.warmup && !s.calibration)
    {
        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![mutation(Mutation::CompleteSet(CompleteSetRequest {
                    workout_id: started.id.clone(),
                    proposed_set_id: set.id.clone(),
                    actual_reps: reps_for(set),
                    actual_weight: set.target_weight,
                    completed_at_ms: ts,
                }))],
            })
            .unwrap();
        ts += 60_000;
    }
    app.call()
        .end_workout(EndWorkoutRequest {
            workout_id: started.id.clone(),
            ended_at_ms: ts,
            rating: None,
        })
        .unwrap();
    ts
}

fn decision(started: &StartWorkoutResponse, exercise: &str) -> ExerciseDecision {
    started
        .exercise_logs
        .iter()
        .filter_map(|l| l.decision.clone())
        .find(|d| d.exercise == exercise)
        .expect("the lift was planned")
}

const STRONGLIFTS_A: [&str; 3] = ["squat", "barbell_row", "bench_press"];

fn end(app: &mut App, id: &str, at: i64) -> i64 {
    app.call()
        .end_workout(EndWorkoutRequest {
            workout_id: id.to_string(),
            ended_at_ms: at,
            rating: None,
        })
        .unwrap()
        .workout
        .unwrap()
        .ended_at_ms
}

/// One batch of changes, its response.
fn batch(app: &mut App, mutations: Vec<WorkoutMutation>) -> AppendWorkoutMutationsResponse {
    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest { mutations })
        .unwrap()
}

fn complete_set(set: &ProposedSet, reps: i32, weight: f32, at: i64) -> WorkoutMutation {
    mutation(Mutation::CompleteSet(CompleteSetRequest {
        workout_id: set.workout_id.clone(),
        proposed_set_id: set.id.clone(),
        actual_reps: reps,
        actual_weight: weight,
        completed_at_ms: at,
    }))
}
