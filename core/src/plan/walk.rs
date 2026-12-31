//! The walk: one lift's sessions in order, each moving what is next.

use super::*;

/// The most reps a percent-of-max session's estimate reads: past about a
/// dozen, Epley says little.
const PERCENT_MOST_REPS: i32 = 12;

/// A percent-of-max set missed below this share of the max holds it.
const PERCENT_READ_MISSES: f32 = 0.8;

/// A lift's history, walked: where its max stands and why.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Walk<'r> {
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
    pub points: Vec<(&'r str, f32)>,
    /// The max each of those sessions itself showed. Unlike `points`, a
    /// weight set by hand, or one session's typo, carries into no other:
    /// this is what was lifted, not what to plan from.
    pub shown: Vec<(&'r str, f32)>,
    /// The last session's working numbers, which the next plan is compared
    /// with. None after an override, or when the last session was a ramp
    /// alone.
    pub last: Option<LastSession>,
    /// The heaviest main set in the four weeks up to its last session, done
    /// any way but in a deload, and the most reps done at it.
    pub recent: Option<(f32, i32)>,
}

/// The days up to a lift's last session its recent weight is from.
const RECENT_DAYS: i64 = 28;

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
    /// How the person said it went; no answer is perfect.
    pub answer: LiftAnswer,
    /// How many steps that answer moves it after every rep hit.
    pub steps: i32,
}

/// Walk a lift's finished sessions (oldest first). The override takes its
/// place among them by time and starts the walk again from its max.
pub fn walk<'r>(
    program: &Program,
    ex: &str,
    sessions: &[SessionOutcome<'r>],
    over: Option<&Override>,
) -> Walk<'r> {
    // A lift counted in seconds or metres walks like a bodyweight one: its
    // max is the most it showed of its number.
    let rule = |s: &SessionOutcome| s.track.progression == "double";
    let walker = Walker {
        program,
        metres: sessions.iter().any(rule) && program.goes_further(ex, "double"),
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
        // One that says nothing about strength: the lift was done, and time
        // off counts from it.
        if session.says_nothing() {
            walk.last_at_ms = session.at_ms;
            continue;
        }
        walker.step(&mut walk, session);
    }
    if let Some(o) = pending {
        walker.apply_override(&mut walk, o);
    }
    walk.recent = recent(sessions);
    walk
}

fn recent(sessions: &[SessionOutcome]) -> Option<(f32, i32)> {
    let told = || {
        sessions
            .iter()
            .filter(|s| !s.says_nothing() && !s.sets.is_empty())
    };
    let since = told()
        .next_back()?
        .at_ms
        .saturating_sub(RECENT_DAYS * DAY_MS);
    told()
        .filter(|s| s.at_ms >= since)
        .flat_map(|s| &s.sets)
        .map(|s| (s.weight, s.reps))
        .max_by(|a, b| a.0.total_cmp(&b.0).then(a.1.cmp(&b.1)))
}

struct Walker<'a> {
    program: &'a Program,
    bodyweight: bool,
    /// Carried or pushed further, then heavier (`Program::goes_further`).
    metres: bool,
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
        self.most(sets, extra, |set, i| (set.weight, i + 1))
    }

    /// The max a session's sets call for, on the lift's own weight: a set
    /// laid out over it is read as its share. With every rep hit as laid
    /// out, the plan's sets are covered wherever the heavy one comes, as
    /// `Estimate::weight_for` asks of them.
    fn called_for<'s>(&self, session: &'s SessionOutcome, extra: i32) -> Option<(f32, &'s str)> {
        let covered = session.all_hit() && session.as_laid;
        let n = session.sets.len();
        // With no set at all of the lift's weight, that weight is still what
        // the next plan asks the max to cover.
        let under = session
            .sets
            .iter()
            .all(|s| !s.own_weight && s.weight < s.planned_from - 0.05);
        self.most(&session.sets, extra, |set, i| {
            let weight = if under { set.planned_from } else { set.whole };
            (weight, if covered { n } else { i + 1 })
        })
    }

    fn most<'s>(
        &self,
        sets: &'s [SetDone],
        extra: i32,
        read: impl Fn(&SetDone, usize) -> (f32, usize),
    ) -> Option<(f32, &'s str)> {
        let e = self.estimate();
        sets.iter()
            .enumerate()
            .map(|(i, set)| {
                let (weight, place) = read(set, i);
                (
                    e.shown_max(
                        weight,
                        set.reps.saturating_add(extra),
                        // A set answered with reps left (before 26.51.8)
                        // counts those, as a rung's answer does; else the
                        // usual.
                        match self.program.calibration.answered_reserve(set.reps_left) {
                            Some(said) if set.hit => said,
                            _ if set.hit => e.reserve_when_hit,
                            _ => 0.0,
                        },
                        place,
                        self.bodyweight,
                    ),
                    set.set_id,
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
    /// gave (the usual reserve when unanswered; just right, the reserve the
    /// lift's `sets` working sets at that weight take). A too-heavy rung only
    /// stepped the ramp down and gives nothing — except when it is the last
    /// rung and the ramp could go no further or left nothing else: then it
    /// is read as best it can be, a set to failure with at least one rep.
    fn ramp_max<'s>(
        &self,
        rungs: &'s [SetDone],
        sets: i32,
        max_rungs: usize,
    ) -> Option<(f32, &'s str)> {
        let c = &self.program.calibration;
        let e = self.estimate();
        let too_heavy = |r: &SetDone| !r.hit && c.too_heavy(r.reps, r.target, self.metres);
        let missed = rungs.iter().find(|r| !r.hit && !too_heavy(r));
        let last = rungs.last()?;
        let last_fair = rungs.iter().rev().find(|r| !too_heavy(r));
        let (rung, reps, reserve) = match (missed, last_fair) {
            (Some(missed), _) => (missed, missed.reps, 0.0),
            (None, Some(fair)) if rungs.len() < max_rungs || !too_heavy(last) => (
                fair,
                fair.reps,
                if fair.reps_left == RepsLeft::JustRight as i32 {
                    e.reserve(sets)
                } else {
                    c.answered_reserve(fair.reps_left)
                        .unwrap_or(e.reserve_when_hit)
                },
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
            rung.set_id,
        ))
    }

    /// The max `session` itself showed, on the terms `after`, the max it
    /// left, is on. A percent-of-max session asks less than the lifter has,
    /// and a ramp or a rushed session has no set to say: those show what
    /// the walk makes of them.
    fn shown(&self, session: &SessionOutcome, after: f32) -> f32 {
        if session.percent.is_some() {
            return after;
        }
        let steps = if session.all_hit() { session.steps } else { 0 };
        self.most_shown(&session.sets, steps)
            .map_or(after, |(shown, _)| shown)
    }

    fn step<'r>(&self, walk: &mut Walk<'r>, session: &SessionOutcome<'r>) {
        let ramp = if walk.max.is_none() {
            self.ramp_max(&session.rungs, session.planned_sets, session.max_rungs)
        } else {
            None
        };
        let before = walk.max.or(ramp.map(|(max, _)| max));
        let outcome = outcome(session);
        let (kind, after, set_id) = if session.excused() {
            let after = before.or(self.called_for(session, 0).map(|(m, _)| m));
            (PlanReasonKind::Held, after, "")
        } else if session.all_hit() {
            let shown = match session.percent {
                Some(_) => self.beyond_asked(&session.sets),
                // The max that covers `steps` more reps on every set.
                None => self.called_for(session, session.steps).map(|(m, _)| m),
            };
            match (before, shown) {
                (Some(b), Some(s)) if s > b + 1e-3 => (PlanReasonKind::MaxUp, Some(s), ""),
                (Some(b), _) => (PlanReasonKind::Held, Some(b), ""),
                (None, s) => (PlanReasonKind::MaxUp, s, ""),
            }
        } else if let (Some(b), true) = (
            before,
            !session.sets.is_empty() && session.sets.iter().all(|s| s.hit || s.harder),
        ) {
            // Every rep missed was a harder one than it counts as.
            (PlanReasonKind::Held, Some(b), "")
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
        } else if let Some((best, id)) = self.called_for(session, 0) {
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
            workout_id: session.workout_id.to_string(),
            set_id: set_id.to_string(),
            at_ms: session.at_ms,
            cause: cause as i32,
            ..Default::default()
        });
        walk.max = Some(after);
        // What a ramp alone finds in metres is no weight: its rung is.
        let rung = || {
            let id = ramp.filter(|_| self.metres)?.1;
            Some(session.rungs.iter().find(|r| r.set_id == id)?.weight)
        };
        walk.last_weight = session.goes_on_from().or_else(rung);
        walk.last_at_ms = session.at_ms;
        walk.from_override = false;
        walk.points.push((session.workout_id, after));
        let shown = self.shown(session, after);
        walk.shown.push((session.workout_id, shown));
        walk.last = last_session(session);
    }
}

/// What a session lifted, as the next plan compares with it: its heaviest
/// working set, the reps planned, the sets, and how it went.
pub(super) fn last_session(session: &SessionOutcome) -> Option<LastSession> {
    let heaviest = session
        .lift_sets()
        .reduce(|best, s| if s.weight > best.weight { s } else { best })?;
    Some(LastSession {
        weight: session.goes_on_from().unwrap_or(heaviest.weight),
        reps: session.rule_reps(heaviest),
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
        answer: session.answer,
        steps: if session.eased() {
            session.steps.min(0)
        } else {
            session.steps
        },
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
pub(super) fn same_weight(a: f32, b: f32) -> bool {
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
pub(super) fn versus_last(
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
        match (last.outcome, last.answer) {
            (PlanChangeCause::Hit, LiftAnswer::Easy) => PlanChangeCause::SaidEasy,
            (PlanChangeCause::Hit, LiftAnswer::Hard) => PlanChangeCause::SaidHard,
            (outcome, _) => outcome,
        }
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
