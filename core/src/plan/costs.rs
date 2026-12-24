//! Costs: how long a workout's parts take, and how long one has left.

use super::*;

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
            let by_id: FastMap<&str, &ProposedSet> = record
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
            let mut seen: FastSet<&str> = FastSet::default();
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
pub(super) fn scheme_extra_seconds(costs: &Costs, scheme: &Scheme) -> f32 {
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
        // A miss may rest longer than was planned (the program's on_miss).
        let given = if c.actual_reps < last.target_reps {
            ((c.rest_until_ms - c.ended_at_ms) / 1000).clamp(0, 3600) as i32
        } else {
            0
        };
        let rest_after = rest(last.rest_seconds.max(given));
        left.gap_seconds = if next.exercise == last.exercise {
            if lead(last) {
                0.0
            } else {
                rest_after
            }
        } else if same_group {
            rest_after
        } else {
            costs.between_seconds
        };
    }
    left
}
