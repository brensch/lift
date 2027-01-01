//! One lift's plan: its rule read against its walk, and its sets laid out by
//! its scheme and its group.

use super::*;

/// Everything one lift's plan reads.
#[derive(Clone, Copy)]
pub struct LiftInputs<'a> {
    pub program: &'a Program,
    pub exercise: &'a str,
    /// Its settings where it's planned.
    pub settings: &'a Resolved,
    pub walk: &'a Walk<'a>,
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
    /// Every rep hit and said to be easy, in a row, to the last.
    pub easies_in_row: i32,
    /// Every rep hit and said to be hard, in a row, to the last.
    pub hards_in_row: i32,
    /// The lift was done another way since the last of them: the track
    /// resumes, and starts no lower than the max gives.
    pub resumed: bool,
    /// When the last of them was; 0 with none.
    pub last_at_ms: i64,
}

impl TrackView {
    /// `sessions` (a lift's, oldest first) done the way `track` says.
    pub fn of(program: &Program, sessions: &[SessionOutcome], track: &Track) -> Self {
        let kept: Vec<&SessionOutcome> = sessions.iter().filter(|s| !s.says_nothing()).collect();
        let mine: Vec<&SessionOutcome> = kept
            .iter()
            .copied()
            .filter(|s| s.counts_for(track, program))
            .collect();
        let (hits_in_row, fails_in_row) = runs(&mine);
        let said = |answer: LiftAnswer| {
            mine.iter()
                .rev()
                .filter(|s| !s.excused() && !s.sets.is_empty())
                .take_while(|s| s.all_hit() && s.answer == answer)
                .count() as i32
        };
        Self {
            last: mine.last().and_then(|s| last_session(s)),
            sessions: mine.iter().filter(|s| !s.sets.is_empty()).count(),
            hits_in_row,
            fails_in_row,
            easies_in_row: said(LiftAnswer::Easy),
            hards_in_row: said(LiftAnswer::Hard),
            resumed: matches!((mine.last(), kept.last()), (Some(a), Some(b)) if a.workout_id != b.workout_id),
            last_at_ms: mine.last().map_or(0, |s| s.at_ms),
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
                "last.answer",
                last.map_or(1.0, |l| match l.answer {
                    LiftAnswer::Easy => 2.0,
                    LiftAnswer::Hard => 0.0,
                    _ => 1.0,
                }),
            ),
            ("last.steps", last.map_or(1.0, |l| l.steps as f64)),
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
            ("easies_in_row", track.easies_in_row as f64),
            ("hards_in_row", track.hards_in_row as f64),
            ("days_off", days_off as f64),
            ("max", walk.max.unwrap_or(0.0) as f64),
            (
                "max_now",
                (walk.max.unwrap_or(0.0) * p.time_off_factor(days_off)) as f64,
            ),
            ("recent.weight", walk.recent.map_or(0.0, |r| r.0) as f64),
            ("recent.reps", walk.recent.map_or(0.0, |r| r.1 as f64)),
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
    d.hint = s.hint.clone();
    if inputs.program.counts_reps(inputs.exercise) {
        d.rep_ms = s.rep_ms;
    }
    d.answers = s
        .answers
        .filter(|_| answers_move(inputs))
        .map(|a| a.to_proto());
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
    // A fixed barbell, under the empty bar, has no warmups to lay out.
    d.warmups &= !inputs
        .program
        .on_fixed_bar(inputs.exercise, d.weight, inputs.unit);
    d
}

/// Whether an answer to how the lift went can move its next session: its
/// rule has a step to take, and reads one (a formula only if it says so),
/// and it isn't a deload, which nothing is read from.
fn answers_move(inputs: &LiftInputs) -> bool {
    let (p, ex, s) = (inputs.program, inputs.exercise, inputs.settings);
    let loads = |increment_lb: f32| increment_lb > 0.0 || p.step_lb(ex, inputs.unit) > 0.0;
    let ranges = s.rep_high > s.rep_low;
    s.scale >= 1.0
        && match &s.progression {
            Progression::EstimatedMax => ranges || !p.is_bodyweight(ex),
            Progression::Linear { increment_lb, .. } => loads(*increment_lb),
            Progression::Double { increment_lb, .. } => ranges || loads(*increment_lb),
            Progression::Formula(f) => crate::program::formula::reads_answers(f),
            Progression::Fixed { .. }
            | Progression::Cycle { .. }
            | Progression::PercentOfMax { .. } => false,
        }
}

/// `steps` steps of a double progression from `weight` × `reps`: reps climb
/// to the top of the range, then the weight goes up and they start again at
/// the bottom. Fewer than none goes back the way it came.
fn double_steps(
    from: (f32, i32),
    steps: i32,
    (step, rep_step): (f32, i32),
    (rep_low, rep_high): (i32, i32),
) -> (f32, i32) {
    (0..steps.abs()).fold(from, |(weight, reps), _| {
        if steps > 0 {
            if reps >= rep_high && step > 0.0 {
                (weight + step, rep_low)
            } else {
                (weight, (reps + rep_step).min(rep_high))
            }
        } else if reps <= rep_low && step > 0.0 && weight > step {
            (weight - step, rep_high)
        } else {
            (weight, (reps - rep_step).max(rep_low))
        }
    })
}

/// Sessions in a row that miss the same distance with the same weight before
/// a carry gets a step lighter: it has no max to come down by.
const LIGHTER_AFTER_MISSES: i32 = 3;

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
    // A way taken up again is cut for the time since it was itself last
    // done, however lately the lift was.
    let way_days = if track.resumed {
        now_ms.saturating_sub(track.last_at_ms) / DAY_MS
    } else {
        days
    };
    let way_factor = p.time_off_factor(way_days);
    let way_off = (way_factor < 1.0).then_some(way_days);
    let way_time_off = |before: f32, after: f32| PlanReason {
        days_off: way_days as i32,
        at_ms: if track.resumed {
            track.last_at_ms
        } else {
            walk.last_at_ms
        },
        ..time_off(before, after)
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
    // A lift not counted in reps has no max a weight can be read from: done
    // another way, it goes on from its last weight.
    let counts_reps = p
        .exercise(ex)
        .is_none_or(|e| e.measure == crate::program::Measure::Reps);
    let last_weight = walk
        .last_weight
        .filter(|w| *w > 0.0 && !counts_reps)
        .map(|w| w * factor.min(1.0));
    let resume_floor = |weight: f32, reps: i32| -> f32 {
        if track.resumed && !bodyweight && counts_reps {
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
            match (&track.last, way_off) {
                (Some(last), None) => {
                    d.weight = match last.outcome {
                        PlanChangeCause::Hit => {
                            let steps = last.steps as f32;
                            p.snap_lb(ex, (last.weight + step * steps).max(0.0), unit)
                        }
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
                    d.weight = p.snap_down_lb(ex, last.weight * way_factor, unit);
                    d.weight = resume_floor(d.weight, d.reps);
                    d.reasons.push(way_time_off(last.weight, d.weight));
                    let comparison = versus_last(&d, last, (d.weight, d.reps), way_off);
                    d.reasons.insert(0, comparison);
                }
                (None, _) => {
                    d.weight = match last_weight {
                        Some(last) => p.snap_lb(ex, last, unit),
                        None => from_max(p, ex, max, d.reps, sets, unit),
                    };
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
            match (&track.last, way_off) {
                (Some(last), None) => {
                    let reps = last.reps.clamp(rep_low, rep_high);
                    (d.weight, d.reps) = match last.outcome {
                        PlanChangeCause::Hit => {
                            let (weight, reps) = double_steps(
                                (last.weight, reps),
                                last.steps,
                                (step, (*rep_step).max(1)),
                                (rep_low, rep_high),
                            );
                            (p.snap_lb(ex, weight, unit), reps)
                        }
                        PlanChangeCause::Missed
                            if track.fails_in_row >= LIGHTER_AFTER_MISSES
                                && p.goes_further(ex, rule.kind())
                                && last.weight > step =>
                        {
                            let lighter = p.snap_down_lb(ex, last.weight - step, unit);
                            d.reasons.push(PlanReason {
                                kind: PlanReasonKind::Deload as i32,
                                before: last.weight,
                                after: lighter,
                                count: track.fails_in_row,
                                ..Default::default()
                            });
                            (lighter, reps)
                        }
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
                    d.weight = p.snap_down_lb(ex, last.weight * way_factor, unit);
                    d.reps = last.reps.clamp(rep_low, rep_high);
                    d.weight = resume_floor(d.weight, d.reps);
                    d.reasons.push(way_time_off(last.weight, d.weight));
                    let comparison = versus_last(&d, last, (d.weight, d.reps), way_off);
                    d.reasons.insert(0, comparison);
                }
                (None, _) => {
                    (d.weight, d.reps) = match last_weight {
                        Some(last) => (p.snap_lb(ex, last, unit), rep_low),
                        None => p.start_from(&d, max, unit),
                    };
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
pub(super) fn from_max(
    p: &Program,
    ex: &str,
    max: f32,
    reps: i32,
    sets: i32,
    unit: AppWeightUnit,
) -> f32 {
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
    match (&track.last, &walk.last) {
        (None, _) => last = None,
        // Done another way since: this way goes on from its own.
        (Some(way), Some(latest)) if way != latest => last = last.map(|_| way.weight),
        _ => {}
    }
    // No steps is the same again, even when the max covers more than was
    // asked (a first session, a weight set by hand).
    let again = track.last.as_ref().filter(|l| {
        l.outcome == PlanChangeCause::Hit
            && l.steps == 0
            && l.sets == d.sets
            && factor >= 1.0
            && !track.resumed
            && (d.rep_low..=d.rep_high).contains(&l.reps)
    });
    (d.weight, d.reps) = match again {
        Some(l) => (p.snap_lb(ex, l.weight, unit), l.reps),
        None => p.choose(ex, max, last, Shape::of(d), unit),
    };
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

/// A decision given its lift's shape: what its number counts, sides,
/// and, when its scheme isn't straight sets (and the weight
/// wasn't set by hand, which is exactly that), its sets one by one. The
/// rule's sets are the main sets: the scheme's numbered ones, and its
/// `rest` step's share of the rest. Drops chain off the set before.
pub fn shape_lift(inputs: &LiftInputs, d: &mut ExerciseDecision) {
    let p = inputs.program;
    let ex = inputs.exercise;
    if let Some(def) = p.exercise(ex) {
        d.measure = def.measure.to_proto() as i32;
        d.per_side = def.per_side;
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
                measure: step.measure.map(|m| m.to_proto() as i32),
                rep_ms: step.rep_seconds.map(|s| (s * 1000.0).round() as i32),
                style: step.style.map_or(0, |s| s.to_proto() as i32),
                weight: 0.0,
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
