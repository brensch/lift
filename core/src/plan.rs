//! The planner: what every lift is given — its sets, reps, weight and rest
//! — read off the account's program (`crate::program`) and the lift's
//! history. It is an interpreter: every rule and number is the program's,
//! and the same program, history and time always give the same decisions.
//!
//! **The walk.** Every lift has an estimated max (a rep max for bodyweight
//! lifts), worked out by walking its finished sessions in order. A set
//! shows the program's Epley estimate:
//!
//! ```text
//! shown max = weight × (1 + (reps + reserve + fatigue × (set number − 1)) / divisor)
//! ```
//!
//! with `estimate.reserve_when_hit` reps of reserve when it hit its target
//! (none when it ran short).
//!
//! | Session | The max after it |
//! |---|---|
//! | every working rep hit | the higher of the max before and what the session shows with one more rep on every set |
//! | a rep missed | the most any working set shows, never more than the max before |
//! | stopped early, or a miss rushed (started before the previous set's rest was up) | unchanged |
//!
//! Time away cuts it by the program's `time_off` table. A lift never done
//! runs the calibration ramp, whose rungs give the first max. An override
//! (weight and reps, maybe sets) is converted to the max that prescribes it
//! and is a new starting point.
//!
//! **The rule.** Each lift follows the progression its settings name
//! (`crate::program::Settings`, resolved for the workout and the phase
//! running): `estimated_max` plans from the walked max in the settings' rep
//! range; `fixed`, `linear`, `double`, `cycle`, `formula` and
//! `percent_of_max` as the guide describes. A rule reads the lift's last
//! session done the same way (its **track**: progression, reps and set
//! layout), so a lift done two ways in two workouts progresses each way on
//! its own, from one max. A phase's scale (a deload's 0.6) multiplies the
//! weight last; a session planned at a scale below 1 moves neither the max
//! nor the track.
//!
//! **Why.** A plan's reasons lead with the comparison with the lift's last
//! session — heavier, lighter, more reps, fewer, the same — and why in those
//! terms, then the rule's own steps.
//!
//! Everything here is pure. A workout's start records what it decides;
//! folding the event lays the sets out from that record and never runs it.

use crate::collections::{FastMap, FastSet};
use std::cell::OnceCell;
use std::collections::BTreeMap;

use crate::account::Account;
use crate::exercise_progress::{session_outcome, SessionOutcome, SetDone, Track};
use crate::history::{workout_time, WorkoutRecord};
use crate::pb::{
    CompletedSet, ExerciseDecision, ExercisePlan, LiftAnswer, PlanChangeCause, PlanReason,
    PlanReasonKind, PlannedSet, ProposedSet, RepsLeft, SetRole,
};
use crate::program::formula::{Evaluator, Scope};
use crate::program::{
    Calibration, Context, Estimate, Formula, GroupDef, Phase, Program, Progression, Resolved, Role,
    Scheme, WorkoutDef,
};
use crate::weight_units::AppWeightUnit;

mod costs;
mod estimate;
mod lift;
mod walk;

use costs::scheme_extra_seconds;
pub use costs::{lift_seconds, main_sets, workout_left, Costs, Left, Lift};
pub use lift::{group_lifts, lead_in, plan_lift, rule_sets, shape_lift, LiftInputs, TrackView};
use walk::{last_session, same_weight, versus_last};
pub use walk::{walk, LastSession, Walk};

pub const DAY_MS: i64 = 24 * 3_600_000;

/// The weight and reps (and maybe sets) the user set by hand for a lift.
#[derive(Clone, Debug, PartialEq)]
pub struct Override {
    pub at_ms: i64,
    pub weight: f32, // lb
    pub reps: i32,
    pub sets: Option<i32>,
}

/// How many working sets a plan has and the rep range it works in.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Shape {
    pub sets: i32,
    pub rep_low: i32,
    pub rep_high: i32,
}

impl Shape {
    pub fn of(d: &ExerciseDecision) -> Self {
        Self {
            sets: d.sets,
            rep_low: d.rep_low,
            rep_high: d.rep_high,
        }
    }
}

// ── The account's lifts, planned ──

/// The account's history, to plan any number of lifts at one moment under
/// one program (the account's, or a draft's).
pub struct Planner<'a> {
    account: &'a Account,
    program: &'a Program,
    lifts: FastMap<&'a str, Lifted<'a>>,
    costs: Costs,
    /// The phase running at `now_ms`, if the programme has phases.
    phase: Option<Phase>,
    now_ms: i64,
}

/// A lift's history. What each workout said of it is worked out when the
/// lift is first asked about: a workout plans a handful of lifts, and a
/// history holds years of all the others.
#[derive(Default)]
struct Lifted<'a> {
    /// The finished workouts it was in, oldest first.
    workouts: Vec<&'a WorkoutRecord>,
    sessions: OnceCell<Vec<SessionOutcome<'a>>>,
}

/// One lift as a workout plans it: its walk, its settings there and its
/// sessions done that way.
struct Planned<'a> {
    walk: Walk<'a>,
    settings: Resolved,
    track: TrackView,
}

impl<'a> Planner<'a> {
    /// Under the account's program.
    pub fn new(account: &'a Account, now_ms: i64) -> Self {
        Self::with_program(account, &account.program, now_ms)
    }

    /// Under the account's program, with `ended` (the workout under way, as
    /// if it had) after the others: what its lifts would be given next time.
    pub fn after(account: &'a Account, ended: &'a WorkoutRecord, now_ms: i64) -> Self {
        Self::with(account, &account.program, now_ms, Some(ended))
    }

    /// Under `program`, whatever the account's is.
    pub fn with_program(account: &'a Account, program: &'a Program, now_ms: i64) -> Self {
        Self::with(account, program, now_ms, None)
    }

    fn with(
        account: &'a Account,
        program: &'a Program,
        now_ms: i64,
        ended: Option<&'a WorkoutRecord>,
    ) -> Self {
        let mut finished: Vec<&WorkoutRecord> = account
            .workouts
            .iter()
            .map(|r| &**r)
            .filter(|r| r.workout.ended_at_ms > 0)
            .chain(ended)
            .collect();
        finished.sort_by_key(|r| (workout_time(r), r.workout.started_at_ms));
        let mut lifts: FastMap<&str, Lifted> = FastMap::default();
        for record in finished {
            // A lift's sets mostly follow each other.
            for sets in record
                .proposed_sets
                .chunk_by(|a, b| a.exercise == b.exercise)
            {
                let held = &mut lifts.entry(&sets[0].exercise).or_default().workouts;
                if !held.last().is_some_and(|last| std::ptr::eq(*last, record)) {
                    held.push(record);
                }
            }
        }
        Self {
            account,
            program,
            lifts,
            costs: Costs::learned(program, &account.workouts, now_ms),
            phase: crate::phase::at(account, program, now_ms).map(|at| at.phase),
            now_ms,
        }
    }

    pub fn program(&self) -> &Program {
        self.program
    }

    pub fn costs(&self) -> &Costs {
        &self.costs
    }

    /// What each workout with `ex` said of it, oldest first: nothing from
    /// one with none of it done.
    fn sessions(&self, ex: &str) -> &[SessionOutcome<'a>] {
        let Some(lift) = self.lifts.get(ex) else {
            return &[];
        };
        lift.sessions.get_or_init(|| {
            let workouts = lift.workouts.iter();
            workouts
                .filter_map(|record| session_outcome(record, ex))
                .collect()
        })
    }

    pub fn walk(&self, ex: &str) -> Walk<'a> {
        walk(
            self.program,
            ex,
            self.sessions(ex),
            self.account.overrides.get(ex),
        )
    }

    /// The settings of `ex` in workout `workout` (None: a lift on its own)
    /// with the phase running.
    pub fn settings(&self, ex: &str, workout: Option<&str>) -> Resolved {
        self.program.resolve(
            ex,
            Context {
                workout,
                phase: self.phase.as_ref(),
            },
        )
    }

    fn planned(&self, ex: &str, workout: Option<&str>) -> Planned<'a> {
        let settings = self.settings(ex, workout);
        let track = TrackView::of(self.program, self.sessions(ex), &settings.track());
        Planned {
            walk: self.walk(ex),
            settings,
            track,
        }
    }

    /// The weight a lift never done ramps from: the account's starting
    /// weight for it, else what they lift on the exercise it is a variation
    /// of, else the program's typical one for its body figure.
    fn start(&self, ex: &str) -> Option<f32> {
        let given = |ex: &str| self.account.starting_weights.get(ex).copied();
        let typical = |ex: &str| {
            let calibration = &self.program.calibration;
            calibration.typical_start(self.account.body_figure(), ex)
        };
        let base = self.base(ex);
        given(ex)
            .or_else(|| self.walk(base?).last_weight.or_else(|| given(base?)))
            .or_else(|| typical(ex))
            .or_else(|| typical(base?))
    }

    /// The exercise `ex` is a variation of, when a weight on one says
    /// something of the other: loaded and counted the same way. The ramp
    /// still finds what they can do, from well under it.
    fn base(&self, ex: &str) -> Option<&'static str> {
        let base = crate::program::catalogue::variation_of(ex);
        let base = base.filter(|_| self.program.small())?;
        let (a, b) = (self.program.exercise(ex)?, self.program.exercise(base)?);
        let loaded = |e: &crate::program::ExerciseDef| {
            (
                e.builtin,
                e.equipment,
                e.measure,
                e.one_dumbbell,
                e.per_side,
            )
        };
        (loaded(a) == loaded(b)).then_some(base)
    }

    fn inputs<'w>(&'w self, ex: &'w str, planned: &'w Planned) -> LiftInputs<'w> {
        LiftInputs {
            program: self.program,
            exercise: ex,
            settings: &planned.settings,
            walk: &planned.walk,
            track: &planned.track,
            start: self.start(ex),
            over: self.account.overrides.get(ex),
            now_ms: self.now_ms,
            unit: self.account.unit(),
        }
    }

    /// `exercises` planned as starting workout `template` records them:
    /// [`Self::workout`], then the template's supersets and circuits among
    /// them. Home's card for a workout shows the same.
    pub fn starting(&self, template: Option<&str>, exercises: &[String]) -> Vec<ExerciseDecision> {
        let mut decisions = self.workout(template, exercises, &[]);
        if let Some(workout) = template.and_then(|id| self.program.workout(id)) {
            group_lifts(self.program, &mut decisions, &workout.groups);
        }
        decisions
    }

    /// The decisions for `exercises` joining workout `workout` (the
    /// template's id, which says how it does its lifts; None for lifts on
    /// their own) whose lifts already planned are `planned`. Exercises the
    /// program doesn't know are left out.
    pub fn workout(
        &self,
        workout: Option<&str>,
        exercises: &[String],
        planned: &[ExerciseDecision],
    ) -> Vec<ExerciseDecision> {
        let first = planned.is_empty();
        exercises
            .iter()
            .filter(|ex| self.program.knows(ex))
            .enumerate()
            .map(|(n, ex)| {
                let lift = self.planned(ex, workout);
                let inputs = self.inputs(ex, &lift);
                let sets = rule_sets(&inputs);
                let mut d = plan_lift(&inputs, sets);
                shape_lift(&inputs, &mut d);
                let cost = Lift {
                    exercise: ex.to_string(),
                    rest_seconds: d.rest_seconds,
                    sets,
                    lead_in: lead_in(&inputs),
                    extra_seconds: self
                        .program
                        .scheme(&lift.settings.scheme)
                        .map_or(0.0, |scheme| scheme_extra_seconds(&self.costs, scheme)),
                };
                d.estimated_seconds =
                    lift_seconds(&self.costs, &cost, sets, first && n == 0) as i32;
                d
            })
            .collect()
    }

    /// `d` at `reps` in place of its own: at the weight the max gives for
    /// them, where it has one, not the one chosen for other reps.
    pub fn at_reps(&self, d: &mut ExerciseDecision, reps: i32) {
        if d.calibration {
            // The ramp settles on the reps asked for.
            (d.rep_low, d.rep_high) = (reps, reps);
        } else if reps != d.reps
            && d.max > 0.0
            && self.program.counts_reps(&d.exercise)
            && !self.program.is_bodyweight(&d.exercise)
        {
            let unit = self.account.unit();
            let whole = lift::from_max(self.program, &d.exercise, d.max, reps, d.sets, unit);
            d.weight = if d.scale > 0.0 && d.scale < 1.0 {
                self.program
                    .snap_down_lb(&d.exercise, whole * d.scale, unit)
            } else {
                whole
            };
            d.reasons.clear();
        }
        d.reps = reps;
    }

    /// Every workout of the programme as it would go now: its name, its
    /// lifts with their settings and numbers, and how they are grouped.
    fn upcoming(&self) -> Vec<(&WorkoutDef, Vec<Resolved>, Vec<ExerciseDecision>)> {
        self.program
            .workouts
            .iter()
            .map(|w| {
                let settings = w
                    .exercises
                    .iter()
                    .map(|ex| self.settings(ex, Some(&w.id)))
                    .collect();
                (w, settings, self.workout(Some(&w.id), &w.exercises, &[]))
            })
            .collect()
    }

    /// A decision as the screens show it.
    pub fn view(&self, decision: ExerciseDecision) -> ExercisePlan {
        let ex = decision.exercise.as_str();
        ExercisePlan {
            overridden: self.account.overrides.contains_key(ex),
            equipment: self.program.equipment_of(ex).to_proto() as i32,
            step: self.program.step_lb(ex, self.account.unit()),
            one_dumbbell: self.program.one_dumbbell(ex),
            last_performed_at_ms: self.sessions(ex).last().map(|s| s.at_ms).unwrap_or(0),
            decision: Some(decision),
        }
    }
}

/// A programme change that leaves every workout to come as it was.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct NothingNew {
    /// The phase running, by name, when its settings are why: they win
    /// over the lifts' own the change sets. Empty otherwise.
    pub phase: String,
}

/// Whether the workouts to come are the same in `after` as in `before`
/// (one account, a programme change apart), as planned now.
pub fn nothing_new(before: &Account, after: &Account, now_ms: i64) -> Option<NothingNew> {
    let (was, is) = (Planner::new(before, now_ms), Planner::new(after, now_ms));
    let general = |p: &Planner| {
        (
            p.program.warmups.clone(),
            p.program.calibration.clone(),
            p.program.equipment.clone(),
            p.program.end_of_exercise_rest_seconds,
            p.program.transition_seconds,
        )
    };
    // What a workout shows and does. How it sets its own lifts counts where
    // it tells, in the settings.
    let shown = |p: &Planner| -> Vec<_> {
        p.upcoming()
            .into_iter()
            .map(|(w, settings, decisions)| {
                let w = WorkoutDef {
                    lifts: Default::default(),
                    ..w.clone()
                };
                (w, settings, decisions)
            })
            .collect()
    };
    if general(&was) != general(&is) || shown(&was) != shown(&is) {
        return None;
    }
    // What is counted, and what Home shows and suggests by.
    let counted = |a: &Account| {
        let p = &a.program;
        let exercises: Vec<_> = p
            .exercises
            .iter()
            // The settings tell in the workouts, above.
            .map(|e| crate::program::ExerciseDef {
                settings: crate::program::catalogue::exercise(&e.key)
                    .filter(|_| e.builtin)
                    .map(|apps| apps.settings.clone())
                    .unwrap_or_default(),
                ..e.clone()
            })
            .filter(|e| !e.builtin || crate::program::catalogue::exercise(&e.key) != Some(e))
            .collect();
        (
            a.muscle_groups.clone(),
            exercises,
            p.volume.clone(),
            p.recovery.clone(),
            (p.next, p.rest_hours, p.schedule.clone()),
        )
    };
    if after.program.small() && counted(before) != counted(after) {
        return None;
    }
    let without_phase = |p: &Planner| -> Vec<Resolved> {
        let workouts = p.program.workouts.iter();
        workouts
            .flat_map(|w| {
                w.exercises.iter().map(|ex| {
                    let at = Context {
                        workout: Some(&w.id),
                        phase: None,
                    };
                    p.program.resolve(ex, at)
                })
            })
            .collect()
    };
    let held = without_phase(&was) != without_phase(&is);
    Some(NothingNew {
        phase: is
            .phase
            .filter(|_| held)
            .map_or_else(String::new, |p| p.name),
    })
}

#[cfg(test)]
mod tests;
