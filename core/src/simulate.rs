//! A program run without being set, so whoever writes one can see what it
//! does before it plans anyone's training.
//!
//! **Over the history:** each finished workout's lifts, planned by the
//! draft as of just before it started (the workouts and overrides before
//! it, nothing after), beside the decision recorded then and what was
//! lifted.
//!
//! **Forward:** a copy of the account with the draft set, then `sessions`
//! workouts, `every_days` apart from now: the suggested rotation workout
//! each time (or `template_id`'s, or the lifts `exercises` names; with no
//! workout to pick, the lifts of the last one finished), started, every set done as the `effort`
//! says and ended — through the same API the app uses, so the warmups, the
//! calibration ramp and the sets all run as they would. A lift never
//! done ramps up: its first two rungs are done in full, the third one rep
//! short, which settles it. Given what a lift's max is
//! ([`simulate_detailed`]'s `maxes`), the scripted lifter instead does each
//! rung as that max allows and answers "how many more?" honestly, so the
//! ramp settles where it would for that person.
//!
//! Nothing of either is recorded on the account.

use crate::collections::FastMap;

use crate::account::Account;
use crate::api::{problem_proto, Call};
use crate::history::WorkoutRecord;
use crate::pb::{
    workout_mutation, AnswerRungRequest, AppendWorkoutMutationsRequest, CompleteSetRequest,
    EndWorkoutRequest, ExerciseDecision, RepsLeft, SetRole, SimulateProgramRequest,
    SimulateProgramResponse, SimulatedEffort, SimulatedLift, SimulatedWorkout, StartSetRequest,
    StartWorkoutRequest, WorkoutMutation,
};
use crate::plan::{Planner, DAY_MS};
use crate::program::{self, Program, ProgramRef};
use crate::progress::compute_next_up_set;
use crate::recovery::per_muscle_recovery;
use crate::volume::{suggest, weekly_sets, Standing};

/// The most sessions a forward run takes.
pub const MAX_SESSIONS: i32 = 60;
/// The most past workouts a run plans again.
pub const MAX_HISTORY: i32 = 60;
/// What a set takes in a forward run, start to end.
const SET_MS: i64 = 40_000;
/// The most sets one simulated workout does: a ramp, warmups and twenty
/// lifts' sets fit many times over.
const MOST_SETS: usize = 400;

pub fn simulate(
    account: &Account,
    now_ms: i64,
    req: &SimulateProgramRequest,
) -> SimulateProgramResponse {
    simulate_detailed(account, now_ms, req, &FastMap::default()).0
}

/// What a forward workout did beyond its decisions: how long it took, and
/// each lift's ramp rungs and working sets as done.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct ForwardDetail {
    pub minutes: i32,
    pub lifts: Vec<LiftDone>,
}

#[derive(Clone, Debug, Default, PartialEq)]
pub struct LiftDone {
    pub exercise: String,
    /// The calibration rungs, (weight lb, reps), in order.
    pub ramp: Vec<(f32, i32)>,
    /// The working sets, drops and minis included, (weight lb, reps).
    pub working: Vec<(f32, i32)>,
    /// The ramp ran every rung the program allows (`calibration.max_rungs`)
    /// and settled where it stopped, not where the lifter's max was.
    pub ramp_capped: bool,
}

/// [`simulate`], with each forward workout's [`ForwardDetail`] (in the
/// order of the response's forward workouts, after the past ones), and the
/// scripted lifter's maxes: a lift with one here (lb, the Epley estimate a
/// single rep; reps for a bodyweight lift) does its ramp as that max allows.
pub fn simulate_detailed(
    account: &Account,
    now_ms: i64,
    req: &SimulateProgramRequest,
    maxes: &FastMap<String, f32>,
) -> (SimulateProgramResponse, Vec<ForwardDetail>) {
    let (draft, problems) = if req.program_json.trim().is_empty() {
        (account.program.clone(), Vec::new())
    } else {
        let (program, mut problems) =
            program::validate_for(&req.program_json, account.program.small());
        if let Some(program) = &program {
            problems.extend(crate::api::as_set(account, program, now_ms));
            problems.extend(crate::api::View::new(account, now_ms).exercise_problems(program));
        }
        match program {
            Some(program) if !problems.iter().any(|p| p.error) => {
                (ProgramRef::new(program), problems)
            }
            _ => {
                return (
                    SimulateProgramResponse {
                        problems: problems.iter().map(problem_proto).collect(),
                        workouts: Vec::new(),
                    },
                    Vec::new(),
                )
            }
        }
    };
    let mut workouts = backtest(account, &draft, req.history.clamp(0, MAX_HISTORY) as usize);
    let (ahead, details) = forward(account, draft, now_ms, req, maxes);
    workouts.extend(ahead);
    (
        SimulateProgramResponse {
            problems: problems.iter().map(problem_proto).collect(),
            workouts,
        },
        details,
    )
}

/// The reps a lifter whose max is `max` can do at `weight`, to failure.
fn reps_possible(program: &Program, exercise: &str, max: f32, weight: f32) -> i32 {
    let reps = if program.is_bodyweight(exercise) || weight <= 0.0 {
        max
    } else {
        (max / weight - 1.0) * program.estimate.divisor
    };
    (reps + 1e-3).floor().max(0.0) as i32
}

/// A lift's calibration rungs and working sets as done in `record`.
fn done_sets(record: &WorkoutRecord, exercise: &str) -> LiftDone {
    let mut lift = LiftDone {
        exercise: exercise.to_string(),
        ..Default::default()
    };
    for set in record
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == exercise && !s.warmup && !s.cancelled)
    {
        let Some(done) = record
            .completed_sets
            .iter()
            .find(|c| c.proposed_set_id == set.id && c.ended_at_ms > 0)
        else {
            continue;
        };
        let pair = (done.actual_weight, done.actual_reps);
        if set.calibration {
            lift.ramp.push(pair);
        } else {
            lift.working.push(pair);
        }
    }
    lift.ramp_capped = lift.ramp.len() >= record.program.calibration.max_rungs;
    lift
}

/// The last `count` finished workouts, each planned again by `draft` as of
/// just before it started.
fn backtest(account: &Account, draft: &Program, count: usize) -> Vec<SimulatedWorkout> {
    let mut finished: Vec<&WorkoutRecord> = account
        .workouts
        .iter()
        .map(|r| &**r)
        .filter(|r| r.workout.ended_at_ms > 0)
        .collect();
    finished.sort_by_key(|r| r.workout.started_at_ms);
    let skip = finished.len().saturating_sub(count);
    finished
        .into_iter()
        .skip(skip)
        .map(|record| {
            let start = record.workout.started_at_ms;
            let before = Account {
                workouts: account
                    .workouts
                    .iter()
                    .filter(|r| r.workout.started_at_ms < start)
                    .cloned()
                    .collect(),
                overrides: account
                    .overrides
                    .iter()
                    .filter(|(_, o)| o.at_ms < start)
                    .map(|(k, o)| (k.clone(), o.clone()))
                    .collect(),
                active_workout_id: String::new(),
                ..account.clone()
            };
            let recorded = first_decisions(record);
            // Its lifts in the order planned: by its decisions, or (history
            // brought in without them) its sets.
            let mut exercises: Vec<String> = recorded.iter().map(|d| d.exercise.clone()).collect();
            for set in &record.proposed_sets {
                if !exercises.contains(&set.exercise) {
                    exercises.push(set.exercise.clone());
                }
            }
            exercises.retain(|ex| draft.knows(ex));
            let template = Some(record.workout.template_id.as_str()).filter(|id| !id.is_empty());
            let planned =
                Planner::with_program(&before, draft, start).workout(template, &exercises, &[]);
            SimulatedWorkout {
                at_ms: start,
                template_id: record.workout.template_id.clone(),
                name: record.workout.name.clone(),
                past: true,
                lifts: planned
                    .into_iter()
                    .map(|decision| {
                        let (done_weight, done_reps, hit) = lifted(record, &decision.exercise);
                        SimulatedLift {
                            exercise: decision.exercise.clone(),
                            recorded: recorded
                                .iter()
                                .find(|d| d.exercise == decision.exercise)
                                .cloned(),
                            decision: Some(decision),
                            done_weight,
                            done_reps,
                            hit,
                        }
                    })
                    .collect(),
            }
        })
        .collect()
}

/// Each lift's first decision in a workout, in the order planned.
fn first_decisions(record: &WorkoutRecord) -> Vec<ExerciseDecision> {
    let mut out: Vec<ExerciseDecision> = Vec::new();
    for d in record
        .exercise_logs
        .iter()
        .filter_map(|l| l.decision.as_ref())
    {
        if out.iter().all(|o| o.exercise != d.exercise) {
            out.push(d.clone());
        }
    }
    out
}

/// A lift's heaviest working set done in a workout (weight, reps), and
/// whether every working rep of it was hit.
fn lifted(record: &WorkoutRecord, exercise: &str) -> (f32, i32, bool) {
    let mut heaviest = (0.0_f32, 0);
    let mut hit = true;
    let mut any = false;
    for set in record
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == exercise && s.is_judged() && !s.cancelled)
    {
        match record
            .completed_sets
            .iter()
            .find(|c| c.proposed_set_id == set.id && c.ended_at_ms > 0)
        {
            Some(done) => {
                any = true;
                hit &= done.actual_reps >= set.target_reps;
                if done.actual_weight > heaviest.0
                    || (done.actual_weight == heaviest.0 && done.actual_reps > heaviest.1)
                {
                    heaviest = (done.actual_weight, done.actual_reps);
                }
            }
            None => hit = false,
        }
    }
    (heaviest.0, heaviest.1, any && hit)
}

/// `sessions` workouts from now on a copy of the account with `draft` set.
fn forward(
    account: &Account,
    draft: ProgramRef,
    now_ms: i64,
    req: &SimulateProgramRequest,
    maxes: &FastMap<String, f32>,
) -> (Vec<SimulatedWorkout>, Vec<ForwardDetail>) {
    let sessions = req.sessions.clamp(0, MAX_SESSIONS);
    if sessions == 0 {
        return (Vec::new(), Vec::new());
    }
    let mut sim = account.clone();
    let mut ids = 0_u64;
    let mut next_id = || {
        ids += 1;
        format!("simulation-{ids}")
    };
    if *sim.program != *draft {
        let mut call = Call::new(&mut sim, now_ms, next_id());
        if call
            .record_program((*draft).clone(), "simulation", "")
            .is_err()
        {
            return (Vec::new(), Vec::new());
        }
    }
    // A workout left under way is over before the run starts.
    if let Some(active) = sim.active_workout().map(|r| r.workout.id.clone()) {
        let mut call = Call::new(&mut sim, now_ms, next_id());
        let _ = call.end_workout(EndWorkoutRequest {
            workout_id: active,
            ended_at_ms: now_ms,
            rating: None,
        });
    }
    let every = i64::from(if req.every_days > 0 {
        req.every_days
    } else {
        2
    }) * DAY_MS;
    let effort = SimulatedEffort::try_from(req.effort).unwrap_or(SimulatedEffort::AllHit);
    let mut out = Vec::new();
    let mut details = Vec::new();
    for n in 0..sessions {
        let at = now_ms + i64::from(n) * every;
        let Some((template_id, exercises)) = pick(&sim, at, req) else {
            break;
        };
        let started = {
            let mut call = Call::new(&mut sim, at, next_id());
            call.start_workout(StartWorkoutRequest {
                template_id: template_id.clone(),
                exercises,
                started_at_ms: at,
                ..Default::default()
            })
        };
        let Ok(started) = started else {
            break;
        };
        let workout_id = started.id;
        let short_session = match effort {
            SimulatedEffort::MissEvery => req.miss_every > 0 && (n + 1) % req.miss_every == 0,
            _ => false,
        };
        let mut clock = at;
        let mut rungs: FastMap<String, usize> = FastMap::default();
        for _ in 0..MOST_SETS {
            let Some(record) = sim.workout(&workout_id) else {
                break;
            };
            let Some(set) = compute_next_up_set(&record.proposed_sets, &record.completed_sets)
            else {
                break;
            };
            // The last main set: a short one judges the session, a drop
            // after it doesn't.
            let last_of_lift = !record.proposed_sets.iter().any(|s| {
                s.id != set.id
                    && s.exercise == set.exercise
                    && s.is_main()
                    && !s.cancelled
                    && !record
                        .completed_sets
                        .iter()
                        .any(|c| c.proposed_set_id == s.id)
            });
            // A lifter of a known max does a rung as far as it goes, and
            // says honestly how many more it had in it.
            let known = maxes
                .get(&set.exercise)
                .filter(|_| set.calibration)
                .map(|max| reps_possible(&sim.program, &set.exercise, *max, set.target_weight));
            let reps = if let Some(possible) = known {
                possible.min(set.target_reps)
            } else if set.calibration {
                let rung = rungs.entry(set.exercise.clone()).or_default();
                *rung += 1;
                if *rung >= 3 {
                    set.target_reps - 1
                } else {
                    set.target_reps
                }
            } else if set.warmup || set.is_partial() {
                // Drops and minis go as far as they go: their target.
                set.target_reps
            } else {
                let short = match effort {
                    SimulatedEffort::AllShort => true,
                    SimulatedEffort::LastSetShort => last_of_lift,
                    SimulatedEffort::MissEvery => short_session && last_of_lift,
                    _ => false,
                };
                if short {
                    set.target_reps - 1
                } else if set.role == SetRole::Amrap as i32 {
                    // As many as you can: a hit one goes a couple past it.
                    set.target_reps + 2
                } else {
                    set.target_reps
                }
            }
            .max(0);
            let started_at_ms = clock;
            clock += SET_MS;
            let mut call = Call::new(&mut sim, clock, next_id());
            let mut mutations = vec![
                WorkoutMutation {
                    mutation: Some(workout_mutation::Mutation::StartSet(StartSetRequest {
                        workout_id: workout_id.clone(),
                        proposed_set_id: set.id.clone(),
                        started_at_ms,
                    })),
                },
                WorkoutMutation {
                    mutation: Some(workout_mutation::Mutation::CompleteSet(
                        CompleteSetRequest {
                            workout_id: workout_id.clone(),
                            proposed_set_id: set.id.clone(),
                            actual_reps: reps,
                            actual_weight: set.target_weight,
                            completed_at_ms: clock,
                        },
                    )),
                },
            ];
            // A full calibration rung now waits for its answer before the next
            // one loads; the scripted lifter answers "a couple left", the usual
            // climb (a short rung settles on its own).
            if set.calibration && reps >= set.target_reps {
                let reps_left = match known.map(|possible| possible - set.target_reps) {
                    Some(left) if left <= 1 => RepsLeft::ZeroToOne,
                    Some(left) if left >= 5 => RepsLeft::FivePlus,
                    _ => RepsLeft::TwoToFour,
                };
                mutations.push(WorkoutMutation {
                    mutation: Some(workout_mutation::Mutation::AnswerRung(AnswerRungRequest {
                        workout_id: workout_id.clone(),
                        proposed_set_id: set.id.clone(),
                        reps_left: reps_left as i32,
                        jump_lb: 0.0,
                    })),
                });
            }
            let done = call.append_workout_mutations(AppendWorkoutMutationsRequest { mutations });
            if done.is_err() {
                break;
            }
            clock += i64::from(set.rest_seconds.max(0)) * 1000;
        }
        let mut call = Call::new(&mut sim, clock, next_id());
        let _ = call.end_workout(EndWorkoutRequest {
            workout_id: workout_id.clone(),
            ended_at_ms: clock,
            rating: None,
        });
        let Some(record) = sim.workout(&workout_id) else {
            break;
        };
        let lifts = first_decisions(record);
        details.push(ForwardDetail {
            minutes: ((clock - at) / 60_000) as i32,
            lifts: lifts
                .iter()
                .map(|d| done_sets(record, &d.exercise))
                .collect(),
        });
        out.push(SimulatedWorkout {
            at_ms: at,
            template_id,
            name: record.workout.name.clone(),
            past: false,
            lifts: lifts
                .into_iter()
                .map(|decision| {
                    let (done_weight, done_reps, hit) = lifted(record, &decision.exercise);
                    SimulatedLift {
                        exercise: decision.exercise.clone(),
                        decision: Some(decision),
                        recorded: None,
                        done_weight,
                        done_reps,
                        hit,
                    }
                })
                .collect(),
        });
    }
    (out, details)
}

/// The workout to do at `at`, as a template and the lifts to start it
/// with (none: the template's): the lifts asked for, the workout asked
/// for, the rotation's suggestion, the program's first workout, or — with
/// no workout at all — the lifts of the last one finished.
fn pick(account: &Account, at: i64, req: &SimulateProgramRequest) -> Option<(String, Vec<String>)> {
    let program = &account.program;
    if !req.exercises.is_empty() {
        return Some((String::new(), req.exercises.clone()));
    }
    if !req.template_id.is_empty() {
        return program
            .workout(&req.template_id)
            .map(|w| (w.id.clone(), Vec::new()));
    }
    let template = suggestion(account, at);
    if template.is_some() {
        return template.map(|id| (id, Vec::new()));
    }
    let last = account
        .workouts
        .iter()
        .filter(|r| r.workout.ended_at_ms > 0)
        .max_by_key(|r| r.workout.started_at_ms)?;
    let mut lifts: Vec<String> = Vec::new();
    for set in &last.completed_sets {
        let Some(proposed) = last
            .proposed_sets
            .iter()
            .find(|p| p.id == set.proposed_set_id)
        else {
            continue;
        };
        if program.knows(&proposed.exercise) && !lifts.contains(&proposed.exercise) {
            lifts.push(proposed.exercise.clone());
        }
    }
    (!lifts.is_empty()).then(|| (String::new(), lifts))
}

/// The rotation's suggestion at `at`, or the program's first workout.
fn suggestion(account: &Account, at: i64) -> Option<String> {
    let program = &account.program;
    let sets = weekly_sets(program, &account.workouts, at);
    let recovery = per_muscle_recovery(program, &account.workouts);
    let mut last_started: FastMap<String, i64> = FastMap::default();
    for r in &account.workouts {
        let entry = last_started
            .entry(r.workout.template_id.clone())
            .or_default();
        *entry = (*entry).max(r.workout.started_at_ms);
    }
    // The server doesn't know the person's offset; a schedule reads UTC days.
    let standing = Standing {
        program,
        groups: &account.muscle_groups,
        sets: &sets,
        recovery: &recovery,
    };
    suggest(standing, at, &last_started, 0)
        .map(|s| s.template_id)
        .or_else(|| program.workouts.first().map(|w| w.id.clone()))
}
