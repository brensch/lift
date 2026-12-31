//! What to train next: the template suggestion, and those after it.
//!
//! The suggestion is a pure sort over the user's rotation by how much of
//! the recovered muscles' deficits each workout would close, leaving out
//! templates whose first lift's muscle is still recovering, computed fresh
//! every request from history and never stored. If it ever needs to
//! remember something between sessions, it has gone wrong.

use std::cmp::Ordering;
use std::ops::Range;

use super::*;
use crate::pb::{NextRule, RecoveringMuscle, SuggestionMuscle, SuggestionReason};
use crate::program::{Next, Weekday, WorkoutDef};
use crate::recovery::MuscleRecovery;

/// The suggestion: a rotation template and why.
#[derive(Clone, Debug, PartialEq)]
pub struct Suggestion {
    pub template_id: String,
    pub reason: SuggestionReason,
}

/// Pick the rotation template that closes the most of the recovered
/// muscles' weekly deficits.
///
/// score = Σ over the muscles the template trains ([`trained_muscles`])
///         that have recovered of min(deficit, the sets it gives them),
///         deficit = max(0, target_low − sets so far)
///
/// Groups that share parts (Upper chest inside Chest) count once, by the
/// one that adds more (`Program::counted_once`).
///
/// A template whose first lift's main muscle is still recovering is left
/// out. Of the rest, every template within `volume.tie_fraction` of the
/// best score is tied; the tie goes to the one started least recently
/// (never started first), so the rotation turns over instead of one broad
/// template winning every day. When none of them is both recovered and
/// behind, the one started least recently (`fallback`). When every
/// template is left out, the one whose first lift's muscle recovers
/// soonest (`first_lift_recovering`). Reserves (templates out of rotation)
/// are never picked; None when nothing is in rotation.
pub fn suggest_template(
    program: &Program,
    volume: &[MuscleVolume],
    recovery: &[MuscleRecovery],
    now_ms: i64,
    last_started: &FastMap<String, i64>,
    utc_offset: i64,
) -> Option<Suggestion> {
    let mut s = match program.next {
        Next::Sequence => in_sequence(program, last_started),
        Next::Schedule => by_schedule(program, now_ms, last_started, utc_offset)
            .or_else(|| by_volume(program, volume, recovery, now_ms, last_started)),
        Next::Volume => by_volume(program, volume, recovery, now_ms, last_started),
    }?;
    s.reason.due_at_ms = due_at(program, &s, recovery, now_ms, last_started, utc_offset);
    Some(s)
}

/// The suggestion and those after it, each picked as if the one before
/// were done when it was due: its muscles recovering from then, its sets
/// in the window's volume, the rest from it. Each is picked by the volume
/// of the window up to it, history's sets and the projected ones leaving
/// it as it moves on, so the picks stay true weeks ahead. From `span`'s
/// start (now) up to `count` of them, none due at or after its end.
pub fn upcoming(
    program: &Program,
    history: &[impl AsRef<WorkoutRecord>],
    recovery: &[MuscleRecovery],
    span: Range<i64>,
    last_started: &FastMap<String, i64>,
    utc_offset: i64,
    count: usize,
) -> Vec<(String, i64)> {
    const HOUR_MS: i64 = 3_600_000;
    let window = program.volume.window_days * DAY_MS;
    // Every set that counts, history's and those projected, by when.
    let mut sets = dated_sets(program, history, span.start);
    let mut recovery = recovery.to_vec();
    let mut last = last_started.clone();
    let mut at = span.start;
    let mut out = Vec::new();
    for _ in 0..count {
        let mut in_window: BTreeMap<String, f32> = BTreeMap::new();
        for (ended, muscle, credit) in &sets {
            if *ended > at - window {
                *in_window.entry(muscle.clone()).or_insert(0.0) += credit;
            }
        }
        let volume = volume_rows(program, &in_window);
        let Some(s) = suggest_template(program, &volume, &recovery, at, &last, utc_offset) else {
            break;
        };
        let due = s.reason.due_at_ms;
        if due >= span.end {
            break;
        }
        out.push((s.template_id.clone(), due));
        // Done when it's due (or now, when that's passed), and after the
        // one before: with no rest, they'd all tie at now.
        let done = due.max(at);
        last.insert(s.template_id.clone(), done);
        let exercises = program
            .workout(&s.template_id)
            .map(|w| w.exercises.clone())
            .unwrap_or_default();
        // Recovery as `per_muscle_recovery` counts it: every muscle a lift
        // credits enough, tracked or not.
        let min_credit = program.recovery.min_credit;
        let mut tired: Vec<String> = Vec::new();
        for ex in &exercises {
            for (muscle, weight) in program.weights(ex) {
                if weight >= min_credit && !tired.contains(&muscle) {
                    tired.push(muscle);
                }
            }
        }
        for muscle in tired {
            let recovered =
                done.saturating_add(program.recovery_hours(&muscle).saturating_mul(HOUR_MS));
            match recovery.iter_mut().find(|r| r.muscle == muscle) {
                Some(r) => {
                    r.last_trained_at_ms = done;
                    r.recovered_at_ms = recovered;
                }
                None => recovery.push(MuscleRecovery {
                    muscle,
                    last_trained_at_ms: done,
                    recovered_at_ms: recovered,
                }),
            }
        }
        // Its sets in the window from when it's done: the tracked
        // muscles, as Home counts them.
        for (muscle, credit) in trained_muscles(program, &exercises) {
            sets.push((done, muscle, credit));
        }
        at = done.saturating_add(1);
    }
    out
}

/// When [s] is due (unix ms; 0 when nothing has been done: due now). By
/// the day: the start of its day. Otherwise `rest_hours` after the last
/// workout started, and by volume no sooner than its first lift's muscle
/// has recovered.
fn due_at(
    program: &Program,
    s: &Suggestion,
    recovery: &[MuscleRecovery],
    now_ms: i64,
    last_started: &FastMap<String, i64>,
    utc_offset: i64,
) -> i64 {
    if s.reason.rule == NextRule::Schedule as i32 {
        let offset_ms = utc_offset * 1000;
        let today = (now_ms + offset_ms).div_euclid(DAY_MS);
        return (today + i64::from(s.reason.days_until)) * DAY_MS - offset_ms;
    }
    let last = last_started.values().copied().max().unwrap_or(0);
    let rested = if last == 0 {
        0
    } else {
        last.saturating_add(program.rest_hours.saturating_mul(3_600_000))
    };
    if s.reason.rule == NextRule::Sequence as i32 {
        return rested;
    }
    // By volume: its first lift's main muscle, recovered.
    let recovered = program
        .workout(&s.template_id)
        .and_then(|t| t.exercises.iter().find_map(|ex| program.primary_muscle(ex)))
        .and_then(|m| recovery.iter().find(|r| r.muscle == m))
        .filter(|r| r.last_trained_at_ms > 0)
        .map_or(0, |r| r.recovered_at_ms);
    rested.max(recovered)
}

/// `next: sequence`: the rotation workout after the last one started, round
/// and round; the first when none has been.
fn in_sequence(program: &Program, last_started: &FastMap<String, i64>) -> Option<Suggestion> {
    let rotation: Vec<&WorkoutDef> = program.workouts.iter().filter(|t| t.rotation).collect();
    let started = |t: &WorkoutDef| last_started.get(&t.id).copied().unwrap_or(0);
    let last = rotation
        .iter()
        .enumerate()
        .filter(|(_, t)| started(t) > 0)
        .max_by_key(|(i, t)| (started(t), std::cmp::Reverse(*i)))
        .map(|(i, _)| i);
    let next = match last {
        Some(i) => rotation[(i + 1) % rotation.len()],
        None => rotation.first()?,
    };
    Some(Suggestion {
        template_id: next.id.clone(),
        reason: SuggestionReason {
            rule: NextRule::Sequence as i32,
            ..Default::default()
        },
    })
}

/// `next: schedule`: the workout `schedule` gives today, unless it was
/// already started today; otherwise the next day that has one. None when
/// the schedule names no workout the program has.
fn by_schedule(
    program: &Program,
    now_ms: i64,
    last_started: &FastMap<String, i64>,
    utc_offset: i64,
) -> Option<Suggestion> {
    let day = |t: i64| (t + utc_offset * 1000).div_euclid(DAY_MS);
    let today = Weekday::of(now_ms, utc_offset).index();
    // Through to the same day next week, for a schedule of one day.
    (0..=7).find_map(|d| {
        let id = program.schedule.get(&Weekday::ALL[(today + d) % 7])?;
        program.workout(id)?;
        let done_today = last_started
            .get(id)
            .is_some_and(|&at| day(at) == day(now_ms));
        (d > 0 || !done_today).then(|| Suggestion {
            template_id: id.clone(),
            reason: SuggestionReason {
                rule: NextRule::Schedule as i32,
                days_until: d as i32,
                ..Default::default()
            },
        })
    })
}

fn recovering_muscle(r: &MuscleRecovery, now_ms: i64) -> RecoveringMuscle {
    RecoveringMuscle {
        hours_remaining: r.hours_remaining(now_ms) as i32,
        key: r.muscle.clone(),
    }
}

/// `next: volume`: the rotation workout that closes most of the rested
/// muscles' gaps to the week's targets.
fn by_volume(
    program: &Program,
    volume: &[MuscleVolume],
    recovery: &[MuscleRecovery],
    now_ms: i64,
    last_started: &FastMap<String, i64>,
) -> Option<Suggestion> {
    let sets = |muscle: &str| {
        volume.iter().find(|v| v.key == muscle).map_or_else(
            || (0.0, program.band(muscle).0),
            |v| (v.completed_sets_7d, v.target_low),
        )
    };
    let deficit = |muscle: &str| {
        let (done, target) = sets(muscle);
        (target as f32 - done).max(0.0)
    };
    let recovering = |muscle: &str| {
        recovery
            .iter()
            .find(|r| r.muscle == muscle)
            .filter(|r| !r.is_recovered(now_ms))
    };
    let order: Vec<String> = program.muscles.iter().map(|m| m.key.clone()).collect();
    let place = |m: &str| order.iter().position(|k| k == m).unwrap_or(usize::MAX);

    struct Scored<'a> {
        template: &'a WorkoutDef,
        index: usize,
        started: i64,
        score: f32,
        behind: Vec<String>,
        /// The first lift's muscle, while it recovers.
        blocked: Option<&'a MuscleRecovery>,
    }
    let by_deficit = |a: &String, b: &String| {
        deficit(b)
            .partial_cmp(&deficit(a))
            .unwrap_or(Ordering::Equal)
            .then(place(a).cmp(&place(b)))
    };
    let mut scored = Vec::new();
    let mut ruled_out: Vec<String> = Vec::new();
    for (index, template) in program.workouts.iter().filter(|t| t.rotation).enumerate() {
        let mut behind = Vec::new();
        let mut closes = Vec::new();
        for (muscle, gives) in trained_muscles(program, &template.exercises) {
            let gap = deficit(&muscle);
            if gap <= 0.0 {
                continue;
            }
            if recovering(&muscle).is_some() {
                if !ruled_out.contains(&muscle) {
                    ruled_out.push(muscle);
                }
            } else {
                closes.push((muscle.clone(), gap.min(gives)));
                behind.push(muscle);
            }
        }
        let score = program
            .counted_once(&closes)
            .into_iter()
            .zip(&closes)
            .filter(|(counted, _)| *counted)
            .fold(0.0, |sum, (_, (_, adds))| sum + adds);
        behind.sort_by(by_deficit);
        let first = template
            .exercises
            .iter()
            .find_map(|ex| program.primary_muscle(ex));
        scored.push(Scored {
            blocked: first.as_deref().and_then(recovering),
            template,
            index,
            started: last_started.get(&template.id).copied().unwrap_or(0),
            score,
            behind,
        });
    }
    let ready: Vec<&Scored> = scored.iter().filter(|s| s.blocked.is_none()).collect();
    let best = ready.iter().map(|s| s.score).fold(0.0f32, f32::max);
    let fallback = !ready.is_empty() && best <= 0.0;
    let least_recent = |a: &&Scored, b: &&Scored| {
        a.started
            .cmp(&b.started)
            .then(b.score.partial_cmp(&a.score).unwrap_or(Ordering::Equal))
            .then(a.index.cmp(&b.index))
    };
    let winner = if ready.is_empty() {
        scored.iter().min_by(|a, b| {
            let soonest = |s: &Scored| s.blocked.map_or(0, |r| r.recovered_at_ms);
            soonest(a).cmp(&soonest(b)).then(least_recent(a, b))
        })?
    } else {
        ready
            .iter()
            .copied()
            .filter(|s| fallback || s.score >= best * program.volume.tie_fraction)
            .min_by(least_recent)?
    };

    ruled_out.sort_by(by_deficit);
    Some(Suggestion {
        template_id: winner.template.id.clone(),
        reason: SuggestionReason {
            behind: winner
                .behind
                .iter()
                .map(|m| {
                    let (done, target) = sets(m);
                    SuggestionMuscle {
                        sets_7d: done,
                        target,
                        key: m.clone(),
                    }
                })
                .collect(),
            recovering: ruled_out
                .iter()
                .filter_map(|m| recovering(m))
                .map(|r| recovering_muscle(r, now_ms))
                .collect(),
            fallback,
            score: winner.score,
            first_lift_recovering: winner
                .blocked
                .filter(|_| ready.is_empty())
                .map(|r| recovering_muscle(r, now_ms)),
            ..Default::default()
        },
    })
}
