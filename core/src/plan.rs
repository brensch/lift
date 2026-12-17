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

use std::collections::{BTreeMap, HashMap, HashSet};

use crate::account::Account;
use crate::exercise_progress::{session_outcomes, SessionOutcome, SetDone, Track};
use crate::history::{workout_time, WorkoutRecord};
use crate::pb::{
    CompletedSet, ExerciseDecision, ExercisePlan, PlanChangeCause, PlanReason, PlanReasonKind,
    PlannedSet, ProposedSet, RepsLeft, SetRole,
};
use crate::program::formula::{Evaluator, Scope};
use crate::program::{
    Calibration, Context, Estimate, Formula, GroupDef, Phase, Program, Progression, Resolved, Role,
    Scheme, WorkoutDef,
};
use crate::weight_units::AppWeightUnit;

pub const DAY_MS: i64 = 24 * 3_600_000;

/// The most reps a percent-of-max session's estimate reads: past about a
/// dozen, Epley says little.
const PERCENT_MOST_REPS: i32 = 12;

/// A percent-of-max set missed below this share of the max holds it.
const PERCENT_READ_MISSES: f32 = 0.8;

/// The weight and reps (and maybe sets) the user set by hand for a lift.
#[derive(Clone, Debug, PartialEq)]
pub struct Override {
    pub at_ms: i64,
    pub weight: f32, // lb
    pub reps: i32,
    pub sets: Option<i32>,
}

// ── The estimate ──

impl Estimate {
    /// What one set shows (see the module docs): an estimated max, or for a
    /// bodyweight lift a rep max.
    pub fn shown_max(
        &self,
        weight: f32,
        reps: i32,
        reserve: f32,
        set_number: usize,
        bodyweight: bool,
    ) -> f32 {
        let reps =
            reps as f32 + reserve + self.fatigue_per_set * set_number.saturating_sub(1) as f32;
        if bodyweight {
            reps
        } else {
            weight * (1.0 + reps / self.divisor)
        }
    }

    /// The max that `sets` × `reps` @ `weight` takes: the last set's, with
    /// the reserve a hit counts.
    pub fn max_needed(&self, weight: f32, reps: i32, sets: i32, bodyweight: bool) -> f32 {
        self.shown_max(
            weight,
            reps,
            self.reserve_when_hit,
            sets.max(1) as usize,
            bodyweight,
        )
    }

    /// The reps in reserve the last of `sets` sets keeps.
    fn reserve(&self, sets: i32) -> f32 {
        self.reserve_when_hit + self.fatigue_per_set * (sets.max(1) - 1) as f32
    }

    /// The weight `max` takes for `sets` × `reps`: the inverse of
    /// [Estimate::max_needed].
    pub fn weight_for(&self, max: f32, reps: i32, sets: i32) -> f32 {
        max / (1.0 + (reps as f32 + self.reserve(sets)) / self.divisor)
    }

    /// The most reps the max covers at `weight` across `sets` (may be below
    /// zero when it covers none).
    pub fn reps_covered(&self, max: f32, weight: f32, sets: i32, bodyweight: bool) -> i32 {
        let reserve = self.reserve(sets);
        let reps = if bodyweight || weight <= 0.0 {
            max - reserve
        } else {
            (max / weight - 1.0) * self.divisor - reserve
        };
        (reps + 1e-3).floor() as i32
    }
}

impl Calibration {
    /// The reps in reserve a ramp rung's answer to "how many more could you
    /// have done?" counts (`RepsLeft`). None when unanswered or answered
    /// with a specific jump: a full rung then counts the usual reserve.
    pub fn answered_reserve(&self, reps_left: i32) -> Option<f32> {
        match RepsLeft::try_from(reps_left).ok()? {
            RepsLeft::ZeroToOne => Some(self.reserve_zero_to_one),
            RepsLeft::TwoToFour => Some(self.reserve_two_to_four),
            RepsLeft::FivePlus => Some(self.reserve_five_plus),
            RepsLeft::Unspecified => None,
        }
    }
}

impl Program {
    /// The max cut for `days` away: the factor of the longest `time_off`
    /// entry reached, or none.
    pub fn time_off_factor(&self, days: i64) -> f32 {
        self.time_off
            .iter()
            .filter(|t| days >= t.days)
            .max_by_key(|t| t.days)
            .map_or(1.0, |t| t.factor)
    }

    /// The weight and reps a max gives, in order:
    ///
    /// 1. the last weight, for as many reps as the max covers there;
    /// 2. past the top of the range: one step up, for as many reps as the
    ///    max covers there (capped at the top) — or, when the step covers
    ///    less than the bottom (a big jump between dumbbells), the last
    ///    weight for every rep the max covers, past the top, until the step
    ///    fits;
    /// 3. short of the bottom, or 4. no last weight: the heaviest loadable
    ///    weight the max covers at the bottom, for as many reps as it
    ///    covers.
    ///
    /// Bodyweight lifts keep their weight and take the reps.
    pub fn choose(
        &self,
        ex: &str,
        max: f32,
        last_weight: Option<f32>,
        shape: Shape,
        unit: AppWeightUnit,
    ) -> (f32, i32) {
        let Shape {
            sets,
            rep_low,
            rep_high,
        } = shape;
        let e = &self.estimate;
        if self.is_bodyweight(ex) {
            let weight = last_weight.unwrap_or(0.0);
            return (
                weight,
                e.reps_covered(max, weight, sets, true)
                    .clamp(rep_low, rep_high),
            );
        }
        if let Some(last) = last_weight.filter(|w| *w > 0.0) {
            let last = self.snap_lb(ex, last, unit);
            let reps = e.reps_covered(max, last, sets, false);
            if reps > rep_high {
                let up = self.snap_lb(ex, last + self.step_lb(ex, unit), unit);
                let up_reps = e.reps_covered(max, up, sets, false);
                return if up_reps >= rep_low {
                    (up, up_reps.min(rep_high))
                } else {
                    (last, reps)
                };
            }
            if reps >= rep_low {
                return (last, reps);
            }
        }
        let weight = self.snap_down_lb(ex, e.weight_for(max, rep_low, sets), unit);
        (
            weight,
            e.reps_covered(max, weight, sets, false)
                .clamp(rep_low, rep_high),
        )
    }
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

// ── The walk ──

/// A lift's history, walked: where its max stands and why.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Walk {
    /// None until a session (or an override) shows one.
    pub max: Option<f32>,
    /// The heaviest working set's weight: a weight lowered part-way is a bad
    /// day, not where the next plan starts. None when the max came from a
    /// ramp alone.
    pub last_weight: Option<f32>,
    /// When the max was last set: the last session's end, or the override.
    pub last_at_ms: i64,
    /// The override is the latest word: no session since it.
    pub from_override: bool,
    /// The step that set the max.
    pub reason: Option<PlanReason>,
    /// The max after each session, oldest first: (workout id, max).
    pub points: Vec<(String, f32)>,
    /// The last session's working numbers, which the next plan is compared
    /// with. None after an override, or when the last session was a ramp
    /// alone.
    pub last: Option<LastSession>,
}

/// What a lift's last session lifted: its heaviest working set's weight
/// and the reps it was planned for, the working sets planned, and how it
/// went.
#[derive(Clone, Debug, PartialEq)]
pub struct LastSession {
    pub weight: f32, // lb
    pub reps: i32,
    pub sets: i32,
    /// The most reps done in one working set at that weight.
    pub best_reps: i32,
    /// Hit, Missed, StoppedEarly or Rushed.
    pub outcome: PlanChangeCause,
    /// The reps done on its as-many-as-you-can set (the most, with several);
    /// 0 when it had none.
    pub amrap_reps: i32,
    /// The reps left its working sets' effort answers counted, on average
    /// (the program's calibration reserves); None when none was answered.
    pub rir: Option<f32>,
}

/// Walk a lift's finished sessions (oldest first). The override takes its
/// place among them by time and starts the walk again from its max.
pub fn walk(
    program: &Program,
    ex: &str,
    sessions: &[SessionOutcome],
    over: Option<&Override>,
) -> Walk {
    // A lift counted in seconds or metres walks like a bodyweight one: its
    // max is the most it showed of its number.
    let walker = Walker {
        program,
        bodyweight: program.is_bodyweight(ex)
            || program
                .exercise(ex)
                .is_some_and(|e| e.measure != crate::program::Measure::Reps),
    };
    let mut walk = Walk::default();
    let mut pending = over;
    for session in sessions {
        if let Some(o) = pending.filter(|o| o.at_ms < session.at_ms) {
            walker.apply_override(&mut walk, o);
            pending = None;
        }
        if let Some(max) = walk.max {
            let days = session.started_at_ms.saturating_sub(walk.last_at_ms) / DAY_MS;
            walk.max = Some(max * program.time_off_factor(days));
        }
        // A deload says nothing about strength, but the lift was done:
        // time off counts from it.
        if session.deload() {
            walk.last_at_ms = session.at_ms;
            continue;
        }
        walker.step(&mut walk, session);
    }
    if let Some(o) = pending {
        walker.apply_override(&mut walk, o);
    }
    walk
}

struct Walker<'a> {
    program: &'a Program,
    bodyweight: bool,
}

impl Walker<'_> {
    fn estimate(&self) -> &Estimate {
        &self.program.estimate
    }

    fn apply_override(&self, walk: &mut Walk, o: &Override) {
        let after = self.estimate().max_needed(
            o.weight,
            o.reps,
            o.sets.unwrap_or(self.program.override_sets),
            self.bodyweight,
        );
        walk.reason = Some(PlanReason {
            kind: PlanReasonKind::UserSet as i32,
            before: walk.max.unwrap_or(0.0),
            after,
            at_ms: o.at_ms,
            ..Default::default()
        });
        walk.max = Some(after);
        walk.last_weight = Some(o.weight);
        walk.last_at_ms = o.at_ms;
        walk.from_override = true;
        walk.last = None;
    }

    /// The most any of `sets` shows, with `extra` reps on each, and the set.
    fn most_shown<'s>(&self, sets: &'s [SetDone], extra: i32) -> Option<(f32, &'s str)> {
        let e = self.estimate();
        sets.iter()
            .enumerate()
            .map(|(i, set)| {
                (
                    e.shown_max(
                        set.weight,
                        set.reps.saturating_add(extra),
                        // A set with an effort answer counts the reserve it
                        // said, as a rung's answer does; else the usual.
                        match self.program.calibration.answered_reserve(set.reps_left) {
                            Some(said) if set.hit => said,
                            _ if set.hit => e.reserve_when_hit,
                            _ => 0.0,
                        },
                        i + 1,
                        self.bodyweight,
                    ),
                    set.set_id.as_str(),
                )
            })
            .fold(None, |best: Option<(f32, &str)>, (shown, id)| match best {
                Some((b, _)) if b >= shown => best,
                _ => Some((shown, id)),
            })
    }

    /// What a percent-of-max session shows beyond what it asked: only reps
    /// past a set's target, or a reps-left answer, say more than the plan
    /// did. Reps past `PERCENT_MOST_REPS` read as that many.
    fn beyond_asked(&self, sets: &[SetDone]) -> Option<f32> {
        let e = self.estimate();
        sets.iter()
            .enumerate()
            .filter_map(|(i, set)| {
                let said = self.program.calibration.answered_reserve(set.reps_left);
                (set.reps > set.target || said.is_some()).then(|| {
                    e.shown_max(
                        set.weight,
                        set.reps.min(PERCENT_MOST_REPS),
                        said.unwrap_or(0.0),
                        i + 1,
                        self.bodyweight,
                    )
                })
            })
            .reduce(f32::max)
    }

    /// What a calibration ramp found, from the rung that ended it (the
    /// reducer's `would_append`): the first rung missed with at least
    /// `too_heavy_reps` reps (a set to failure, no reserve), or else the
    /// last rung that was not too heavy, counting the reserve its answer
    /// gave (the usual reserve when unanswered). A too-heavy rung only
    /// stepped the ramp down and gives nothing — except when it is the last
    /// rung and the ramp could go no further or left nothing else: then it
    /// is read as best it can be, a set to failure with at least one rep.
    fn ramp_max<'s>(&self, rungs: &'s [SetDone]) -> Option<(f32, &'s str)> {
        let c = &self.program.calibration;
        let e = self.estimate();
        let too_heavy = |r: &SetDone| !r.hit && r.reps < c.too_heavy_reps;
        let missed = rungs.iter().find(|r| !r.hit && !too_heavy(r));
        let last = rungs.last()?;
        let last_fair = rungs.iter().rev().find(|r| !too_heavy(r));
        let (rung, reps, reserve) = match (missed, last_fair) {
            (Some(missed), _) => (missed, missed.reps, 0.0),
            (None, Some(fair)) if rungs.len() < c.max_rungs || !too_heavy(last) => (
                fair,
                fair.reps,
                c.answered_reserve(fair.reps_left)
                    .unwrap_or(e.reserve_when_hit),
            ),
            _ => (last, last.reps.max(1), 0.0),
        };
        // A rung short of its reps ran to failure: the max is no more than
        // it shows, whatever an answer on a full rung implied.
        let cap = rungs
            .iter()
            .filter(|r| !r.hit)
            .map(|r| e.shown_max(r.weight, r.reps.max(1), 0.0, 1, self.bodyweight))
            .fold(f32::INFINITY, f32::min);
        Some((
            e.shown_max(rung.weight, reps, reserve, 1, self.bodyweight)
                .min(cap),
            rung.set_id.as_str(),
        ))
    }

    fn step(&self, walk: &mut Walk, session: &SessionOutcome) {
        let ramp = if walk.max.is_none() {
            self.ramp_max(&session.rungs)
        } else {
            None
        };
        let before = walk.max.or(ramp.map(|(max, _)| max));
        let outcome = outcome(session);
        let (kind, after, set_id) = if session.excused() {
            let after = before.or(self.most_shown(&session.sets, 0).map(|(m, _)| m));
            (PlanReasonKind::Held, after, "")
        } else if session.all_hit() {
            let shown = match session.percent {
                Some(_) => self.beyond_asked(&session.sets),
                None => self.most_shown(&session.sets, 1).map(|(m, _)| m),
            };
            match (before, shown) {
                (Some(b), Some(s)) if s > b + 1e-3 => (PlanReasonKind::MaxUp, Some(s), ""),
                (Some(b), _) => (PlanReasonKind::Held, Some(b), ""),
                (None, s) => (PlanReasonKind::MaxUp, s, ""),
            }
        } else if let (Some(b), Some(share)) = (before, session.percent) {
            // A light percent-of-max set missed is a bad day, not a lower
            // max; a heavy one is read, though no further than
            // `PERCENT_MOST_REPS`.
            if share < PERCENT_READ_MISSES {
                (PlanReasonKind::Held, Some(b), "")
            } else {
                let capped: Vec<SetDone> = session
                    .sets
                    .iter()
                    .map(|s| SetDone {
                        reps: s.reps.min(PERCENT_MOST_REPS),
                        ..s.clone()
                    })
                    .collect();
                match self.most_shown(&capped, 0) {
                    Some((best, _)) => (PlanReasonKind::MaxFromMiss, Some(b.min(best)), ""),
                    None => (PlanReasonKind::Held, Some(b), ""),
                }
            }
        } else if let Some((best, id)) = self.most_shown(&session.sets, 0) {
            let after = before.map_or(best, |b| b.min(best));
            (PlanReasonKind::MaxFromMiss, Some(after), id)
        } else {
            // The ramp alone: it found the max.
            let id = ramp.map(|(_, id)| id).unwrap_or("");
            (PlanReasonKind::FirstTime, before, id)
        };
        let Some(after) = after else {
            return;
        };
        let cause = if session.excused() {
            outcome
        } else {
            PlanChangeCause::Unspecified
        };
        walk.reason = Some(PlanReason {
            kind: kind as i32,
            before: walk.max.unwrap_or(0.0),
            after,
            workout_id: session.workout_id.clone(),
            set_id: set_id.to_string(),
            at_ms: session.at_ms,
            cause: cause as i32,
            ..Default::default()
        });
        walk.max = Some(after);
        walk.last_weight = session.sets.iter().map(|s| s.weight).reduce(f32::max);
        walk.last_at_ms = session.at_ms;
        walk.from_override = false;
        walk.points.push((session.workout_id.clone(), after));
        walk.last = last_session(self.program, session);
    }
}

/// What a session lifted, as the next plan compares with it: its heaviest
/// working set, the reps planned, the sets, and how it went.
fn last_session(program: &Program, session: &SessionOutcome) -> Option<LastSession> {
    let heaviest = session
        .sets
        .iter()
        .reduce(|best, s| if s.weight > best.weight { s } else { best })?;
    let said: Vec<f32> = session
        .sets
        .iter()
        .filter_map(|s| program.calibration.answered_reserve(s.reps_left))
        .collect();
    Some(LastSession {
        weight: heaviest.weight,
        reps: heaviest.target,
        sets: session.planned_sets.max(session.sets.len() as i32),
        best_reps: session
            .sets
            .iter()
            .filter(|s| same_weight(s.weight, heaviest.weight))
            .map(|s| s.reps)
            .max()
            .unwrap_or(0),
        outcome: outcome(session),
        amrap_reps: session
            .sets
            .iter()
            .filter(|s| s.amrap)
            .map(|s| s.reps)
            .max()
            .unwrap_or(0),
        rir: (!said.is_empty()).then(|| said.iter().sum::<f32>() / said.len() as f32),
    })
}

/// How a session went for its lift.
fn outcome(session: &SessionOutcome) -> PlanChangeCause {
    if session.stopped_early {
        PlanChangeCause::StoppedEarly
    } else if session.rushed {
        PlanChangeCause::Rushed
    } else if session.all_hit() {
        PlanChangeCause::Hit
    } else {
        PlanChangeCause::Missed
    }
}

/// Two weights the same, give or take a conversion's rounding.
fn same_weight(a: f32, b: f32) -> bool {
    (a - b).abs() < 0.05
}

/// Which way `weight` × `reps` moved from the last session's.
fn direction(weight: f32, reps: i32, last: &LastSession) -> PlanReasonKind {
    if same_weight(weight, last.weight) {
        match reps.cmp(&last.reps) {
            std::cmp::Ordering::Greater => PlanReasonKind::RepsUp,
            std::cmp::Ordering::Less => PlanReasonKind::RepsDown,
            std::cmp::Ordering::Equal => PlanReasonKind::SameAsLast,
        }
    } else if weight > last.weight {
        PlanReasonKind::WeightUp
    } else {
        PlanReasonKind::WeightDown
    }
}

/// The plan (`d`, with its sets) against the last session: what moved and
/// why. `kept` is what last time's number of sets would have been given:
/// when it moves another way than the plan, the sets did it. A max held
/// (stopped early, rushed) moves nothing itself: when the plan moved anyway
/// and the sets differ, the sets did it.
fn versus_last(
    d: &ExerciseDecision,
    last: &LastSession,
    kept: (f32, i32),
    days_off: Option<i64>,
) -> PlanReason {
    let kind = direction(d.weight, d.reps, last);
    let held = matches!(
        last.outcome,
        PlanChangeCause::StoppedEarly | PlanChangeCause::Rushed
    );
    let cause = if days_off.is_some() {
        PlanChangeCause::TimeOff
    } else if d.sets != last.sets
        && (direction(kept.0, kept.1, last) != kind || (held && kind != PlanReasonKind::SameAsLast))
    {
        PlanChangeCause::Sets
    } else {
        last.outcome
    };
    PlanReason {
        kind: kind as i32,
        before: last.weight,
        after: d.weight,
        cause: cause as i32,
        reps_before: last.reps,
        reps_after: d.reps,
        sets_before: last.sets,
        sets_after: d.sets,
        days_off: days_off.unwrap_or(0) as i32,
        ..Default::default()
    }
}

// ── One lift ──

/// Everything one lift's plan reads.
#[derive(Clone, Copy)]
pub struct LiftInputs<'a> {
    pub program: &'a Program,
    pub exercise: &'a str,
    /// Its settings where it's planned.
    pub settings: &'a Resolved,
    pub walk: &'a Walk,
    /// Its sessions done the way it's planned now.
    pub track: &'a TrackView,
    /// The weight a lift never done calibrates from.
    pub start: Option<f32>,
    pub over: Option<&'a Override>,
    pub now_ms: i64,
    pub unit: AppWeightUnit,
}

/// A lift's sessions done one way ([`Track`]), as its progression reads
/// them. Deloads are left out.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct TrackView {
    /// The last of them.
    pub last: Option<LastSession>,
    /// How many lifted working sets: what a cycle counts its steps by.
    pub sessions: usize,
    /// Every rep hit, in a row, to the last.
    pub hits_in_row: i32,
    /// A rep missed at the last one's weight, in a row, to the last.
    pub fails_in_row: i32,
    /// The lift was done another way since the last of them: the track
    /// resumes, and starts no lower than the max gives.
    pub resumed: bool,
}

impl TrackView {
    /// `sessions` (a lift's, oldest first) done the way `track` says.
    pub fn of(program: &Program, sessions: &[SessionOutcome], track: &Track) -> Self {
        let kept: Vec<&SessionOutcome> = sessions.iter().filter(|s| !s.deload()).collect();
        let mine: Vec<&SessionOutcome> = kept
            .iter()
            .copied()
            .filter(|s| s.track.counts_for(track))
            .collect();
        let (hits_in_row, fails_in_row) = runs(&mine);
        Self {
            last: mine.last().and_then(|s| last_session(program, s)),
            sessions: mine.iter().filter(|s| !s.sets.is_empty()).count(),
            hits_in_row,
            fails_in_row,
            resumed: matches!((mine.last(), kept.last()), (Some(a), Some(b)) if a.workout_id != b.workout_id),
        }
    }
}

/// How a run of sessions ends: in a row, to the last, with every rep hit,
/// and with a rep missed at the last session's weight. Sessions stopped
/// early or rushed, and ramps alone, neither break nor extend a run.
fn runs(sessions: &[&SessionOutcome]) -> (i32, i32) {
    let judged: Vec<&SessionOutcome> = sessions
        .iter()
        .copied()
        .filter(|s| !s.excused() && !s.sets.is_empty())
        .collect();
    let hits = judged.iter().rev().take_while(|s| s.all_hit()).count() as i32;
    let heaviest = |s: &SessionOutcome| s.sets.iter().map(|x| x.weight).fold(0.0, f32::max);
    let last_weight = judged.last().map(|s| heaviest(s));
    let fails = judged
        .iter()
        .rev()
        .take_while(|s| !s.all_hit() && last_weight.is_some_and(|w| same_weight(heaviest(s), w)))
        .count() as i32;
    (hits, fails)
}

/// The formula's variables for one lift (`program::formula::VARIABLES`).
struct LiftScope<'a> {
    inputs: &'a LiftInputs<'a>,
    vars: BTreeMap<&'static str, f64>,
}

impl<'a> LiftScope<'a> {
    fn new(inputs: &'a LiftInputs<'a>) -> Self {
        let p = inputs.program;
        let ex = inputs.exercise;
        let walk = inputs.walk;
        let track = inputs.track;
        let last = track.last.as_ref();
        let flag = |b: bool| if b { 1.0 } else { 0.0 };
        let days_off = if walk.last_at_ms > 0 {
            inputs.now_ms.saturating_sub(walk.last_at_ms) / DAY_MS
        } else {
            0
        };
        let vars = BTreeMap::from([
            ("last.weight", last.map_or(0.0, |l| l.weight as f64)),
            ("last.reps", last.map_or(0.0, |l| l.reps as f64)),
            ("last.sets", last.map_or(0.0, |l| l.sets as f64)),
            ("last.best_reps", last.map_or(0.0, |l| l.best_reps as f64)),
            ("last.amrap_reps", last.map_or(0.0, |l| l.amrap_reps as f64)),
            (
                "last.rir",
                last.and_then(|l| l.rir).map_or(-1.0, |r| r as f64),
            ),
            (
                "last.hit",
                flag(last.is_some_and(|l| l.outcome == PlanChangeCause::Hit)),
            ),
            (
                "last.missed",
                flag(last.is_some_and(|l| l.outcome == PlanChangeCause::Missed)),
            ),
            (
                "last.stopped_early",
                flag(last.is_some_and(|l| {
                    matches!(
                        l.outcome,
                        PlanChangeCause::StoppedEarly | PlanChangeCause::Rushed
                    )
                })),
            ),
            ("has_last", flag(last.is_some())),
            ("sessions", track.sessions as f64),
            ("hits_in_row", track.hits_in_row as f64),
            ("fails_in_row", track.fails_in_row as f64),
            ("days_off", days_off as f64),
            ("max", walk.max.unwrap_or(0.0) as f64),
            ("start", inputs.start.unwrap_or(0.0) as f64),
            ("step", p.step_lb(ex, inputs.unit) as f64),
            ("kg", flag(inputs.unit == AppWeightUnit::Kg)),
            ("bodyweight", flag(p.is_bodyweight(ex))),
            ("rep_low", inputs.settings.rep_low as f64),
            ("rep_high", inputs.settings.rep_high as f64),
        ]);
        Self { inputs, vars }
    }
}

impl Scope for LiftScope<'_> {
    fn var(&self, name: &str) -> Option<f64> {
        self.vars.get(name).copied()
    }

    fn snap(&self, weight_lb: f64) -> f64 {
        let i = self.inputs;
        i.program.snap_lb(i.exercise, weight_lb as f32, i.unit) as f64
    }
}

/// What a formula gives, evaluated: weight (lb), reps, and the rest it
/// names. Its sets, when it names them, are `rule_sets`.
struct FormulaPlan {
    weight: f32,
    reps: i32,
    rest_seconds: Option<i32>,
}

fn evaluate_formula(f: &Formula, inputs: &LiftInputs) -> Result<FormulaPlan, String> {
    let scope = LiftScope::new(inputs);
    let evaluator = Evaluator::new(&f.lets, &scope)?;
    let whole = |src: &str, what: &str, lo: f64, hi: f64| -> Result<i32, String> {
        let v = evaluator
            .eval_src(src)
            .map_err(|e| format!("{what}: {e}"))?
            .round();
        if !(lo..=hi).contains(&v) {
            return Err(format!("{what} came to {v}, outside {lo}..={hi}"));
        }
        Ok(v as i32)
    };
    let weight = evaluator
        .eval_src(&f.weight)
        .map_err(|e| format!("weight: {e}"))?;
    if !(0.0..=2000.0).contains(&weight) {
        return Err(format!("weight came to {weight}, outside 0..=2000"));
    }
    Ok(FormulaPlan {
        weight: weight as f32,
        reps: whole(&f.reps, "reps", 1.0, 100.0)?,
        rest_seconds: f
            .rest_seconds
            .as_deref()
            .map(|s| whole(s, "rest_seconds", 0.0, 1800.0))
            .transpose()?,
    })
}

/// A lift's working sets: hand-set numbers' own, a scheme's numbered sets
/// when it has no `rest` step, a cycle step's or a formula's, else the
/// settings'.
pub fn rule_sets(inputs: &LiftInputs) -> i32 {
    if let Some(sets) = inputs.over.and_then(|o| o.sets) {
        return sets;
    }
    // A scheme of numbered sets only fixes them; one with a `rest` step
    // takes the settings', at least its numbered ones.
    if let Some(scheme) = inputs.program.scheme(&inputs.settings.scheme) {
        let (numbered, rest) = main_sets(scheme);
        if !rest {
            return numbered.max(1);
        }
    }
    match &inputs.settings.progression {
        Progression::Cycle { steps } => steps[inputs.track.sessions % steps.len().max(1)].sets,
        Progression::Formula(f) => f
            .sets
            .as_deref()
            .and_then(|sets| {
                let scope = LiftScope::new(inputs);
                let value = Evaluator::new(&f.lets, &scope).ok()?.eval_src(sets).ok()?;
                let sets = value.round();
                (1.0..=20.0).contains(&sets).then_some(sets as i32)
            })
            .unwrap_or(inputs.settings.sets),
        _ => inputs.settings.sets,
    }
}

/// Whether a lift opens with warmups or a calibration ramp: the time its
/// sets wait for.
pub fn lead_in(inputs: &LiftInputs) -> bool {
    inputs.settings.warmups || ramps(inputs)
}

/// A lift never done that finds its max with the calibration ramp.
fn ramps(inputs: &LiftInputs) -> bool {
    inputs.walk.max.is_none()
        && !inputs.program.is_bodyweight(inputs.exercise)
        && inputs.settings.progression.ramps()
}

/// What one lift is given with `sets` sets, at `now`, by its settings.
pub fn plan_lift(inputs: &LiftInputs, sets: i32) -> ExerciseDecision {
    let mut d = plan_unscaled(inputs, sets);
    let s = inputs.settings;
    d.phase_id = s.phase.clone().unwrap_or_default();
    d.scale = s.scale;
    if s.scale < 1.0 && d.weight > 0.0 && !inputs.program.is_bodyweight(inputs.exercise) {
        let lighter = inputs
            .program
            .snap_down_lb(inputs.exercise, d.weight * s.scale, inputs.unit);
        d.reasons.push(PlanReason {
            kind: PlanReasonKind::Deload as i32,
            before: d.weight,
            after: lighter,
            ..Default::default()
        });
        d.weight = lighter;
    }
    d
}

fn plan_unscaled(inputs: &LiftInputs, sets: i32) -> ExerciseDecision {
    let LiftInputs {
        program: p,
        exercise: ex,
        settings,
        walk,
        track,
        start,
        over,
        now_ms,
        unit,
    } = *inputs;
    let rule = &settings.progression;
    let bodyweight = p.is_bodyweight(ex);
    let (rep_low, rep_high) = match rule {
        Progression::Fixed { .. }
        | Progression::Linear { .. }
        | Progression::PercentOfMax { .. } => (settings.rep_low, settings.rep_low),
        _ => (settings.rep_low, settings.rep_high),
    };
    let mut d = ExerciseDecision {
        exercise: ex.to_string(),
        sets,
        rest_seconds: settings.rest_seconds,
        warmups: settings.warmups,
        rep_low,
        rep_high,
        reps: rep_low,
        progression_kind: rule.kind().to_string(),
        ..Default::default()
    };
    let rule_reason = |text: &str| PlanReason {
        kind: PlanReasonKind::Rule as i32,
        rule: rule.kind().to_string(),
        text: text.to_string(),
        ..Default::default()
    };
    let note = match rule {
        Progression::Formula(f) => f.note.as_str(),
        _ => "",
    };
    // The last session done this way, which the plan is compared with; the
    // lift's last when this way is new.
    let compared = track.last.as_ref().or(walk.last.as_ref());

    // A fixed rule knows its numbers, history or not.
    if let Progression::Fixed { weight_lb } = rule {
        d.weight = if bodyweight {
            *weight_lb
        } else {
            p.snap_lb(ex, *weight_lb, unit)
        };
        if let Some(last) = compared {
            d.reasons
                .push(versus_last(&d, last, (d.weight, d.reps), None));
        }
        d.reasons.push(rule_reason(note));
        return d;
    }

    // Never done: the ramp finds the max (a bodyweight lift starts at the
    // bottom of its range).
    let Some(max) = walk.max else {
        let start = start.filter(|w| *w > 0.0);
        if !bodyweight {
            let opener = p.opener_lb(ex, unit);
            d.weight = start
                .map(|w| {
                    p.snap_lb(ex, w * p.calibration.start_fraction, unit)
                        .max(opener)
                })
                .unwrap_or(opener);
            d.calibration = true;
        }
        d.reasons.push(PlanReason {
            kind: PlanReasonKind::FirstTime as i32,
            before: start.unwrap_or(0.0),
            after: d.weight,
            ..Default::default()
        });
        if !matches!(rule, Progression::EstimatedMax) {
            d.reasons.push(rule_reason(note));
        }
        return d;
    };

    let days = now_ms.saturating_sub(walk.last_at_ms) / DAY_MS;
    let factor = p.time_off_factor(days);
    let off = (factor < 1.0).then_some(days);
    let walked = max;
    let max = walked * factor;
    d.max = max;
    let time_off = |before: f32, after: f32| PlanReason {
        kind: PlanReasonKind::TimeOff as i32,
        before,
        after,
        days_off: days as i32,
        at_ms: walk.last_at_ms,
        ..Default::default()
    };

    // The user's own numbers are the next session's, exactly.
    if let Some(o) = over.filter(|_| walk.from_override && factor >= 1.0) {
        d.reasons.extend(walk.reason.clone());
        d.weight = if bodyweight {
            o.weight
        } else {
            p.snap_lb(ex, o.weight, unit)
        };
        d.reps = o.reps;
        if !matches!(rule, Progression::EstimatedMax) {
            d.reasons.push(rule_reason(note));
        }
        return d;
    }

    // A track coming back after the lift was done another way starts no
    // lower than the max gives at its reps.
    let resume_floor = |weight: f32, reps: i32| -> f32 {
        if track.resumed && !bodyweight {
            weight.max(from_max(p, ex, max, reps, sets, unit))
        } else {
            weight
        }
    };

    match rule {
        Progression::EstimatedMax | Progression::Fixed { .. } => {
            estimated_max(inputs, &mut d, walked, factor, off);
        }
        Progression::PercentOfMax { fraction } => {
            d.weight = if bodyweight {
                walk.last_weight.unwrap_or(0.0)
            } else {
                p.snap_down_lb(ex, max * fraction, unit)
            };
            d.reasons.extend(walk.reason.clone());
            if off.is_some() {
                d.reasons.push(time_off(walked, max));
            }
            if let Some(last) = compared {
                let comparison = versus_last(&d, last, (d.weight, d.reps), off);
                d.reasons.insert(0, comparison);
            }
            d.reasons.push(rule_reason(note));
        }
        Progression::Linear {
            increment_lb,
            deload_after_fails,
            deload_factor,
        } => {
            let step = if *increment_lb > 0.0 {
                *increment_lb
            } else {
                p.step_lb(ex, unit)
            };
            match (&track.last, off) {
                (Some(last), None) => {
                    d.weight = match last.outcome {
                        PlanChangeCause::Hit => p.snap_lb(ex, last.weight + step, unit),
                        PlanChangeCause::Missed
                            if *deload_after_fails > 0
                                && track.fails_in_row >= *deload_after_fails =>
                        {
                            let lighter = p.snap_down_lb(ex, last.weight * deload_factor, unit);
                            d.reasons.push(PlanReason {
                                kind: PlanReasonKind::Deload as i32,
                                before: last.weight,
                                after: lighter,
                                count: track.fails_in_row,
                                ..Default::default()
                            });
                            lighter
                        }
                        _ => p.snap_lb(ex, last.weight, unit),
                    };
                    d.weight = resume_floor(d.weight, d.reps);
                    let comparison = versus_last(&d, last, (d.weight, d.reps), None);
                    d.reasons.insert(0, comparison);
                }
                (Some(last), Some(_)) => {
                    d.weight = p.snap_down_lb(ex, last.weight * factor, unit);
                    d.reasons.push(time_off(last.weight, d.weight));
                    let comparison = versus_last(&d, last, (d.weight, d.reps), off);
                    d.reasons.insert(0, comparison);
                }
                (None, _) => {
                    d.weight = from_max(p, ex, max, d.reps, sets, unit);
                    d.reasons.extend(walk.reason.clone());
                }
            }
            if bodyweight && *increment_lb <= 0.0 {
                d.weight = walk.last_weight.unwrap_or(0.0);
            }
            d.reasons.push(rule_reason(note));
        }
        Progression::Double {
            increment_lb,
            rep_step,
        } => {
            let step = if *increment_lb > 0.0 {
                *increment_lb
            } else {
                p.step_lb(ex, unit)
            };
            match (&track.last, off) {
                (Some(last), None) => {
                    let reps = last.reps.clamp(rep_low, rep_high);
                    (d.weight, d.reps) = match last.outcome {
                        PlanChangeCause::Hit if reps >= rep_high && step > 0.0 => {
                            (p.snap_lb(ex, last.weight + step, unit), rep_low)
                        }
                        PlanChangeCause::Hit => (
                            p.snap_lb(ex, last.weight, unit),
                            (reps + (*rep_step).max(1)).min(rep_high),
                        ),
                        _ => (p.snap_lb(ex, last.weight, unit), reps),
                    };
                    d.weight = resume_floor(d.weight, d.reps);
                    if bodyweight {
                        d.weight = last.weight;
                    }
                    let comparison = versus_last(&d, last, (d.weight, d.reps), None);
                    d.reasons.insert(0, comparison);
                }
                (Some(last), Some(_)) => {
                    d.weight = p.snap_down_lb(ex, last.weight * factor, unit);
                    d.reps = last.reps.clamp(rep_low, rep_high);
                    d.reasons.push(time_off(last.weight, d.weight));
                    let comparison = versus_last(&d, last, (d.weight, d.reps), off);
                    d.reasons.insert(0, comparison);
                }
                (None, _) => {
                    (d.weight, d.reps) = p.choose(ex, max, None, Shape::of(&d), unit);
                    d.reasons.extend(walk.reason.clone());
                }
            }
            d.reasons.push(rule_reason(note));
        }
        Progression::Cycle { steps } => {
            let i = track.sessions % steps.len().max(1);
            let step = &steps[i];
            d.reps = step.reps;
            d.rep_low = step.reps;
            d.rep_high = step.reps;
            d.weight = if bodyweight {
                walk.last_weight.unwrap_or(0.0)
            } else {
                p.snap_down_lb(ex, max * step.fraction, unit)
            };
            d.reasons.extend(walk.reason.clone());
            if off.is_some() {
                d.reasons.push(time_off(walked, max));
            }
            d.reasons.push(PlanReason {
                kind: PlanReasonKind::CycleStep as i32,
                after: step.fraction,
                count: i as i32 + 1,
                of: steps.len() as i32,
                ..Default::default()
            });
            if let Some(last) = compared {
                let comparison = versus_last(&d, last, (d.weight, d.reps), off);
                d.reasons.insert(0, comparison);
            }
            d.reasons.push(rule_reason(note));
        }
        Progression::Formula(f) => match evaluate_formula(f, inputs) {
            Ok(plan) => {
                d.weight = if bodyweight {
                    plan.weight
                } else {
                    p.snap_lb(ex, plan.weight, unit)
                };
                d.reps = plan.reps;
                d.rep_low = plan.reps;
                d.rep_high = plan.reps;
                if let Some(rest) = plan.rest_seconds {
                    d.rest_seconds = rest;
                }
                if let Some(last) = compared {
                    let comparison = versus_last(&d, last, (d.weight, d.reps), off);
                    d.reasons.insert(0, comparison);
                }
                d.reasons.push(rule_reason(note));
            }
            Err(error) => {
                d.progression_kind = Progression::EstimatedMax.kind().to_string();
                estimated_max(inputs, &mut d, walked, factor, off);
                d.reasons.push(PlanReason {
                    kind: PlanReasonKind::Fallback as i32,
                    rule: rule.kind().to_string(),
                    text: error,
                    ..Default::default()
                });
            }
        },
    }
    d
}

/// The heaviest loadable weight `max` covers for `sets` × `reps`.
fn from_max(p: &Program, ex: &str, max: f32, reps: i32, sets: i32, unit: AppWeightUnit) -> f32 {
    if p.is_bodyweight(ex) {
        return 0.0;
    }
    p.snap_down_lb(ex, p.estimate.weight_for(max, reps, sets), unit)
}

/// The estimated max rule: the walked max (cut for time away) in the
/// decision's rep range, compared with last time.
fn estimated_max(
    inputs: &LiftInputs,
    d: &mut ExerciseDecision,
    walked: f32,
    factor: f32,
    off: Option<i64>,
) {
    let LiftInputs {
        program: p,
        exercise: ex,
        walk,
        track,
        unit,
        ..
    } = *inputs;
    d.reasons.extend(walk.reason.clone());
    let max = walked * factor;
    let mut last = walk.last_weight;
    if factor < 1.0 {
        d.reasons.push(PlanReason {
            kind: PlanReasonKind::TimeOff as i32,
            before: walked,
            after: max,
            days_off: off.unwrap_or(0) as i32,
            at_ms: walk.last_at_ms,
            ..Default::default()
        });
        last = None;
    }
    // The last weight only steadies a lift done the same way.
    if track.last.is_none() {
        last = None;
    }
    (d.weight, d.reps) = p.choose(ex, max, last, Shape::of(d), unit);
    if let Some(previous) = track.last.as_ref().or(walk.last.as_ref()) {
        let kept = p.choose(
            ex,
            max,
            last,
            Shape {
                sets: previous.sets,
                ..Shape::of(d)
            },
            unit,
        );
        d.reasons.insert(0, versus_last(d, previous, kept, off));
    }
}

// ── Costs: what a workout's parts take ──

/// What a workout's parts take, in seconds: the user's own medians over the
/// program's learning window once there are enough of a kind, the
/// program's defaults until then.
#[derive(Clone, Debug, PartialEq)]
pub struct Costs {
    /// Lifting one set: its start to its end.
    pub set_seconds: f32,
    /// How long the person rests against what a set asks: a working set's
    /// end to the next one's start on the same lift, over the rest it was
    /// planned with. 1 until learned.
    pub rest_factor: f32,
    /// A lift's warmups (or a ramp): their span.
    pub warmup_seconds: f32,
    /// A lift's last set's end to the next lift's first set's start.
    pub between_seconds: f32,
}

fn median(mut samples: Vec<f32>, enough: usize) -> Option<f32> {
    if samples.len() < enough.max(1) {
        return None;
    }
    samples.sort_by(f32::total_cmp);
    let mid = samples.len() / 2;
    Some(if samples.len().is_multiple_of(2) {
        (samples[mid - 1] + samples[mid]) / 2.0
    } else {
        samples[mid]
    })
}

impl Costs {
    /// The program's defaults: its costs, and every lift resting what
    /// it's planned to.
    pub fn defaults(program: &Program) -> Self {
        let c = &program.costs;
        Self {
            set_seconds: c.set_seconds,
            rest_factor: 1.0,
            warmup_seconds: c.warmup_seconds,
            between_seconds: c.between_seconds,
        }
    }

    /// Learned from the set timestamps of the workouts started in the
    /// program's learning window before `now`.
    pub fn learned(program: &Program, workouts: &[impl AsRef<WorkoutRecord>], now_ms: i64) -> Self {
        let c = &program.costs;
        let window = c.learn_window_days * DAY_MS;
        // Costs are seconds; a span between two moments is ms.
        let secs = |ms: i64| ms as f32 / 1000.0;
        let mut lifting = Vec::new();
        // Each rest with the rest it was planned with.
        let mut rests: Vec<(f32, f32)> = Vec::new();
        let mut warmups = Vec::new();
        let mut between = Vec::new();
        for record in workouts.iter().map(AsRef::as_ref).filter(|r| {
            r.workout.started_at_ms >= now_ms.saturating_sub(window)
                && r.workout.started_at_ms <= now_ms
        }) {
            let by_id: HashMap<&str, &ProposedSet> = record
                .proposed_sets
                .iter()
                .map(|p| (p.id.as_str(), p))
                .collect();
            let mut done: Vec<(&CompletedSet, &ProposedSet)> = record
                .completed_sets
                .iter()
                .filter(|c| c.ended_at_ms > 0)
                .filter_map(|c| by_id.get(c.proposed_set_id.as_str()).map(|p| (c, *p)))
                .collect();
            done.sort_by_key(|(c, _)| c.ended_at_ms);
            let mut spans: Vec<(&str, i64, i64)> = Vec::new();
            let mut seen: HashSet<&str> = HashSet::new();
            let mut prev: Option<(&CompletedSet, &ProposedSet)> = None;
            for (c, p) in done {
                let working = p.is_working();
                if p.warmup {
                    let from = if c.started_at_ms > 0 {
                        c.started_at_ms
                    } else {
                        c.ended_at_ms
                    };
                    match spans.iter_mut().find(|(ex, _, _)| *ex == p.exercise) {
                        Some(span) => span.2 = c.ended_at_ms,
                        None => spans.push((&p.exercise, from, c.ended_at_ms)),
                    }
                }
                if working && c.started_at_ms > 0 {
                    lifting.push(secs(c.ended_at_ms.saturating_sub(c.started_at_ms)));
                }
                if let Some((pc, pp)) = prev {
                    let gap = c.started_at_ms.saturating_sub(pc.ended_at_ms);
                    if c.started_at_ms > 0 && gap >= 0 {
                        if pp.exercise == p.exercise && working && pp.is_working() {
                            if pp.rest_seconds > 0 {
                                rests.push((secs(gap), pp.rest_seconds as f32));
                            }
                        } else if pp.exercise != p.exercise && !seen.contains(p.exercise.as_str()) {
                            between.push(secs(gap));
                        }
                    }
                }
                seen.insert(&p.exercise);
                prev = Some((c, p));
            }
            warmups.extend(
                spans
                    .into_iter()
                    .map(|(_, from, to)| secs(to.saturating_sub(from))),
            );
        }
        // Only what was really timed counts: a set shorter than
        // `learn_min_set_seconds`, or a gap shorter than
        // `learn_min_gap_seconds`, was tapped through.
        let real = |samples: Vec<f32>, least: f32| -> Vec<f32> {
            samples.into_iter().filter(|s| *s >= least).collect()
        };
        let enough = c.learn_samples;
        let defaults = Self::defaults(program);
        let rest_factors = rests
            .into_iter()
            .filter(|(taken, _)| *taken >= c.learn_min_gap_seconds)
            .map(|(taken, planned)| taken / planned)
            .collect();
        Self {
            set_seconds: median(real(lifting, c.learn_min_set_seconds), enough)
                .unwrap_or(defaults.set_seconds),
            rest_factor: median(rest_factors, enough).unwrap_or(defaults.rest_factor),
            warmup_seconds: median(real(warmups, c.learn_min_gap_seconds), enough)
                .unwrap_or(defaults.warmup_seconds),
            between_seconds: median(real(between, c.learn_min_gap_seconds), enough)
                .unwrap_or(defaults.between_seconds),
        }
    }

    /// The rest after one working set of `lift`: what it's planned, as
    /// long as the person takes.
    pub fn rest(&self, lift: &Lift) -> f32 {
        lift.rest_seconds as f32 * self.rest_factor
    }

    /// One more working set of `lift`: lifting it and the rest after it.
    pub fn per_set(&self, lift: &Lift) -> f32 {
        self.set_seconds + self.rest(lift)
    }
}

/// One lift going into the allocation.
#[derive(Clone, Debug, PartialEq)]
pub struct Lift {
    pub exercise: String,
    /// The rest its settings plan, until it's learned.
    pub rest_seconds: i32,
    /// Its sets.
    pub sets: i32,
    /// Warmups, or a calibration ramp, before its working sets.
    pub lead_in: bool,
    /// What its scheme adds beyond its main sets: drops and minis.
    pub extra_seconds: f32,
}

/// A scheme's numbered main sets (working, top, back-off), and whether it
/// has a `rest` step for the settings' others.
pub fn main_sets(scheme: &Scheme) -> (i32, bool) {
    let mut numbered = 0;
    let mut rest = false;
    for step in scheme.steps.iter().filter(|s| s.role.is_main()) {
        match &step.count {
            crate::program::StepCount::Sets(n) => numbered += (*n).max(0),
            crate::program::StepCount::Word(_) => rest = true,
        }
    }
    (numbered, rest)
}

/// What a scheme's drops and minis add to a lift's time, as the estimate
/// counts it: a drop a whole set, a mini half, each with its own rest.
fn scheme_extra_seconds(costs: &Costs, scheme: &Scheme) -> f32 {
    scheme
        .steps
        .iter()
        .filter(|s| !s.role.is_main())
        .map(|s| {
            let n = match &s.count {
                crate::program::StepCount::Sets(n) => (*n).max(0) as f32,
                crate::program::StepCount::Word(_) => 0.0,
            };
            let set = if s.role == Role::Mini { 0.5 } else { 1.0 };
            n * (costs.set_seconds * set + s.rest_seconds.unwrap_or(0) as f32)
        })
        .sum()
}

/// One set of `role` against a whole set: a mini is half of one.
fn set_share(role: i32) -> f32 {
    if role == SetRole::Mini as i32 {
        0.5
    } else {
        1.0
    }
}

/// A decision given its lift's shape: what its number counts, sides, a
/// tempo cue, and, when its scheme isn't straight sets (and the weight
/// wasn't set by hand, which is exactly that), its sets one by one. The
/// rule's sets are the main sets: the scheme's numbered ones, and its
/// `rest` step's share of the rest. Drops chain off the set before.
pub fn shape_lift(inputs: &LiftInputs, d: &mut ExerciseDecision) {
    let p = inputs.program;
    let ex = inputs.exercise;
    if let Some(def) = p.exercise(ex) {
        d.measure = def.measure.to_proto() as i32;
        d.per_side = def.per_side;
        d.tempo = def.tempo.clone();
    }
    let Some(scheme) = p.scheme(&inputs.settings.scheme) else {
        return;
    };
    d.scheme = inputs.settings.scheme.clone();
    let (numbered, has_rest) = main_sets(scheme);
    let rest_count = if has_rest {
        (d.sets - numbered).max(0)
    } else {
        0
    };
    let mut planned = Vec::new();
    let mut last_fraction = 1.0;
    for step in &scheme.steps {
        let count = match &step.count {
            crate::program::StepCount::Sets(n) => (*n).max(0),
            crate::program::StepCount::Word(_) => rest_count,
        };
        for _ in 0..count {
            let fraction = if step.role == Role::Drop {
                last_fraction * step.fraction
            } else {
                step.fraction
            };
            last_fraction = fraction;
            planned.push(PlannedSet {
                role: step.role.to_proto() as i32,
                reps: step.reps.unwrap_or(0),
                fraction,
                amrap: step.amrap,
                rir: step.rir,
                rest_seconds: step.rest_seconds.unwrap_or(if step.role == Role::Drop {
                    0
                } else {
                    d.rest_seconds
                }),
                every_seconds: step.every_seconds.unwrap_or(0),
                on_miss: step.on_miss.as_ref().map(|m| crate::pb::OnMiss {
                    rest_seconds: m.rest_seconds.unwrap_or(0),
                    fraction: m.fraction.unwrap_or(0.0),
                    stop: m.stop,
                }),
            });
        }
    }
    // The rest after each set is for what comes next: none before a drop,
    // a mini's short pause before a mini, and after a lift's last drop or
    // mini its usual rest.
    let partial =
        |p: &PlannedSet| matches!(SetRole::try_from(p.role), Ok(SetRole::Drop | SetRole::Mini));
    for k in 0..planned.len() {
        let next = planned.get(k + 1).cloned();
        planned[k].rest_seconds = match next {
            Some(n) if n.role == SetRole::Drop as i32 => 0,
            Some(n) if n.role == SetRole::Mini as i32 => n.rest_seconds,
            _ if partial(&planned[k]) => d.rest_seconds,
            _ => planned[k].rest_seconds,
        };
    }
    let mains = planned.iter().filter(|p| !partial(p)).count() as i32;
    if mains == 0 || planned.is_empty() {
        return; // a scheme with no main set lays out nothing: straight
    }
    d.sets = mains;
    d.scheme_sets = planned;
}

/// A workout's groups put on its decisions: each group of two or more of
/// its lifts gets an id, its lifts' sets one by one (straight ones too),
/// and the rest that ends each lift's round shortened to the program's
/// `transition_seconds`, except the group's last lift, whose round ends on
/// the group's rest (or its own). Layout alternates the sets.
pub fn group_lifts(program: &Program, decisions: &mut [ExerciseDecision], groups: &[GroupDef]) {
    for (n, group) in groups.iter().enumerate() {
        let members: Vec<usize> = decisions
            .iter()
            .enumerate()
            .filter(|(_, d)| group.exercises.contains(&d.exercise) && d.group.is_empty())
            .map(|(i, _)| i)
            .collect();
        if members.len() < 2 {
            continue;
        }
        let id = format!("g{}", n + 1);
        for (m, &i) in members.iter().enumerate() {
            let d = &mut decisions[i];
            d.group = id.clone();
            if d.scheme_sets.is_empty() {
                d.scheme_sets = (0..d.sets.max(1))
                    .map(|_| PlannedSet {
                        role: SetRole::Unspecified as i32,
                        reps: 0,
                        fraction: 1.0,
                        rest_seconds: d.rest_seconds,
                        ..Default::default()
                    })
                    .collect();
            }
            let last = m + 1 == members.len();
            let round_rest = if last {
                group.rest_seconds.unwrap_or(d.rest_seconds)
            } else {
                program.transition_seconds
            };
            // A round ends at a set whose next set starts a new round (a
            // main set) or at the last set.
            let len = d.scheme_sets.len();
            for k in 0..len {
                let next_is_main = d.scheme_sets.get(k + 1).is_none_or(|next| {
                    !matches!(
                        SetRole::try_from(next.role),
                        Ok(SetRole::Drop | SetRole::Mini)
                    )
                });
                if next_is_main {
                    d.scheme_sets[k].rest_seconds = round_rest;
                }
            }
        }
    }
}

/// The seconds one lift takes with `sets`: its sets with a rest between
/// each (none after the last: the move to the next lift is its own cost),
/// its lead-in, and the move to it when it is not the first.
pub fn lift_seconds(costs: &Costs, lift: &Lift, sets: i32, first: bool) -> f32 {
    let mut seconds = sets as f32 * costs.per_set(lift) - costs.rest(lift) + lift.extra_seconds;
    if lift.lead_in {
        seconds += costs.warmup_seconds;
    }
    if !first {
        seconds += costs.between_seconds;
    }
    seconds
}

/// What a workout under way still needs, as `lift_seconds` counts a
/// planned lift: `seconds` the sets not done from the next one's start,
/// `gap_seconds` the rest or move before it from the last done set's end.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Left {
    pub seconds: f32,
    pub gap_seconds: f32,
    pub last_ended_at_ms: i64,
}

/// What is left of `record`, each lift with sets to do counted by
/// `lift_seconds` from its sets not done: each set as `set_share` costs
/// it, the rest each one's row asks for after it (what a rest edit or a
/// group made it) but the lift's last, which `lift_seconds` never counts,
/// the rest of its lead-in (the share of its warmups or rungs still
/// ahead), and the move to it unless it is the next, under way, or in a
/// group with a lift before it (the group's round rests are those moves).
/// A lift on a calibration ramp whose working sets aren't laid out yet
/// counts the sets and rest its decision planned. Fresh, a lift of
/// straight sets or a scheme is its `estimated_seconds` under the same
/// costs.
pub fn workout_left(costs: &Costs, record: &WorkoutRecord) -> Left {
    use crate::progress::{is_done, is_passed_warmup};
    let live: Vec<&ProposedSet> = {
        let mut live: Vec<&ProposedSet> = record
            .proposed_sets
            .iter()
            .filter(|s| !s.cancelled)
            .collect();
        live.sort_by_key(|s| s.workout_order);
        live
    };
    let all: Vec<ProposedSet> = live.iter().map(|s| (*s).clone()).collect();
    let done = |s: &ProposedSet| is_done(&s.id, &record.completed_sets);
    let pending = |s: &ProposedSet| {
        !done(s) && !s.skipped && !is_passed_warmup(s, &all, &record.completed_sets)
    };
    let lead = |s: &ProposedSet| s.warmup || s.calibration;
    let rest = |seconds: i32| seconds.max(0) as f32 * costs.rest_factor;

    // Lifts in the order their next set comes.
    let mut order: Vec<&str> = Vec::new();
    for s in live.iter().filter(|s| pending(s)) {
        if !order.contains(&s.exercise.as_str()) {
            order.push(&s.exercise);
        }
    }
    let mut groups_met: Vec<&str> = Vec::new();
    let mut left = Left::default();
    for (n, ex) in order.iter().enumerate() {
        let sets: Vec<&ProposedSet> = live.iter().copied().filter(|s| s.exercise == *ex).collect();
        let ahead: Vec<&ProposedSet> = sets
            .iter()
            .copied()
            .filter(|s| !lead(s) && pending(s))
            .collect();
        let leads = sets.iter().filter(|s| lead(s)).count();
        let leads_ahead = sets.iter().filter(|s| lead(s) && pending(s)).count();
        let lead_in = if leads > 0 {
            costs.warmup_seconds * leads_ahead as f32 / leads as f32
        } else {
            0.0
        };
        // Every set but the lift's last, its rest after it.
        let mut extra: f32 = ahead
            .iter()
            .map(|s| set_share(s.role) * costs.set_seconds)
            .sum();
        if let Some((_, before_last)) = ahead.split_last() {
            extra += before_last
                .iter()
                .map(|s| rest(s.rest_seconds))
                .sum::<f32>();
        }
        // Rungs still being climbed: the working sets come after them, as
        // the decision planned them.
        if !sets.iter().any(|s| !lead(s)) {
            if let Some(d) = record
                .exercise_logs
                .iter()
                .rev()
                .filter_map(|l| l.decision.as_ref())
                .find(|d| d.exercise == *ex)
            {
                let main = d.sets.max(0) as f32;
                extra += main * costs.set_seconds + (main - 1.0).max(0.0) * rest(d.rest_seconds);
            }
        }
        let group = sets
            .iter()
            .map(|s| s.group.as_str())
            .find(|g| !g.is_empty());
        let grouped = group.is_some_and(|g| groups_met.contains(&g));
        if let Some(g) = group {
            groups_met.push(g);
        }
        let under_way = sets.iter().any(|s| done(s));
        let lift = Lift {
            exercise: ex.to_string(),
            rest_seconds: 0,
            sets: 0,
            lead_in: false,
            extra_seconds: extra + lead_in,
        };
        left.seconds += lift_seconds(costs, &lift, 0, n == 0 || under_way || grouped);
    }

    // The gap before the next set: the rest after the last done one (a
    // group's round rest to the next lift of the round too), or the move to
    // another lift; nothing inside a lead-in, which its own cost covers.
    let last = record
        .completed_sets
        .iter()
        .filter(|c| c.ended_at_ms > 0)
        .max_by_key(|c| c.ended_at_ms)
        .and_then(|c| {
            live.iter()
                .find(|s| s.id == c.proposed_set_id)
                .map(|s| (c, *s))
        });
    let next = live.iter().find(|s| pending(s));
    if let (Some((c, last)), Some(next)) = (last, next) {
        left.last_ended_at_ms = c.ended_at_ms;
        let same_group = !last.group.is_empty() && last.group == next.group;
        left.gap_seconds = if next.exercise == last.exercise {
            if lead(last) {
                0.0
            } else {
                rest(last.rest_seconds)
            }
        } else if same_group {
            rest(last.rest_seconds)
        } else {
            costs.between_seconds
        };
    }
    left
}

// ── The account's lifts, planned ──

/// The account's history gathered once, to plan any number of lifts at one
/// moment under one program (the account's, or a draft's).
pub struct Planner<'a> {
    account: &'a Account,
    program: &'a Program,
    sessions: HashMap<String, Vec<SessionOutcome>>,
    costs: Costs,
    /// The phase running at `now_ms`, if the programme has phases.
    phase: Option<Phase>,
    now_ms: i64,
}

/// One lift as a workout plans it: its walk, its settings there and its
/// sessions done that way.
struct Planned {
    walk: Walk,
    settings: Resolved,
    track: TrackView,
}

impl<'a> Planner<'a> {
    /// Under the account's program.
    pub fn new(account: &'a Account, now_ms: i64) -> Self {
        Self::with_program(account, &account.program, now_ms)
    }

    /// Under `program`, whatever the account's is.
    pub fn with_program(account: &'a Account, program: &'a Program, now_ms: i64) -> Self {
        let mut finished: Vec<&WorkoutRecord> = account
            .workouts
            .iter()
            .map(|r| &**r)
            .filter(|r| r.workout.ended_at_ms > 0)
            .collect();
        finished.sort_by_key(|r| (workout_time(r), r.workout.started_at_ms));
        let mut sessions: HashMap<String, Vec<SessionOutcome>> = HashMap::new();
        for record in finished {
            let mut outcomes: Vec<_> = session_outcomes(record).into_iter().collect();
            outcomes.sort_by(|(a, _), (b, _)| a.cmp(b));
            for (ex, outcome) in outcomes {
                sessions.entry(ex).or_default().push(outcome);
            }
        }
        Self {
            account,
            program,
            sessions,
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

    fn sessions(&self, ex: &str) -> &[SessionOutcome] {
        self.sessions.get(ex).map(Vec::as_slice).unwrap_or(&[])
    }

    pub fn walk(&self, ex: &str) -> Walk {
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

    fn planned(&self, ex: &str, workout: Option<&str>) -> Planned {
        let settings = self.settings(ex, workout);
        let track = TrackView::of(self.program, self.sessions(ex), &settings.track());
        Planned {
            walk: self.walk(ex),
            settings,
            track,
        }
    }

    fn inputs<'w>(&'w self, ex: &'w str, planned: &'w Planned) -> LiftInputs<'w> {
        LiftInputs {
            program: self.program,
            exercise: ex,
            settings: &planned.settings,
            walk: &planned.walk,
            track: &planned.track,
            start: self.account.starting_weights.get(ex).copied(),
            over: self.account.overrides.get(ex),
            now_ms: self.now_ms,
            unit: self.account.unit(),
        }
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
