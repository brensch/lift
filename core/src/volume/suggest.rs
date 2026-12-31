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

/// What there is to suggest from: the programme, the groups to bring along,
/// the sets of the window (by what `program` counts them for) and what is
/// still recovering.
#[derive(Clone, Copy)]
pub struct Standing<'a> {
    pub program: &'a Program,
    pub groups: &'a MuscleGroups,
    pub sets: &'a BTreeMap<String, f32>,
    pub recovery: &'a [MuscleRecovery],
}

/// The suggestion for an account standing so ([`suggest_template`], which
/// counts by groups; by small muscles, the workout that adds the most to
/// the week's completion of the groups on Home, [`MuscleGroups::worth`]).
pub fn suggest(
    standing: Standing,
    now_ms: i64,
    last_started: &FastMap<String, i64>,
    utc_offset: i64,
) -> Option<Suggestion> {
    let Standing {
        program,
        groups,
        sets,
        recovery,
    } = standing;
    if !program.small() {
        let volume = volume_rows(program, groups, sets);
        return suggest_template(program, &volume, recovery, now_ms, last_started, utc_offset);
    }
    let by_volume = || by_completion(standing, now_ms, last_started);
    let mut s = match program.next {
        Next::Sequence => in_sequence(program, last_started),
        Next::Schedule => by_schedule(program, now_ms, last_started, utc_offset).or_else(by_volume),
        Next::Volume => by_volume(),
    }?;
    s.reason.due_at_ms = due_at(program, &s, recovery, now_ms, last_started, utc_offset);
    Some(s)
}

/// Pick the rotation template that closes the most of the recovered
/// muscles' weekly deficits.
///
/// score = Σ over the muscles the template trains ([`trained_muscles`])
///         that have recovered of min(deficit, the sets it gives them),
///         deficit = max(0, target_low − sets so far)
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
    (program, groups): (&Program, &MuscleGroups),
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
        let standing = Standing {
            program,
            groups,
            sets: &in_window,
            recovery: &recovery,
        };
        let Some(s) = suggest(standing, at, &last, utc_offset) else {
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
        let given = program.small().then(|| sets_given(program, &exercises));
        for (muscle, sets) in given.iter().flatten() {
            if *sets >= program.recovery.min_sets {
                tired.push(muscle.clone());
            }
        }
        for ex in exercises.iter().filter(|_| given.is_none()) {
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
        let counted = given.map_or_else(
            || trained_muscles(program, groups, &exercises),
            |given| given.into_iter().collect(),
        );
        for (muscle, credit) in counted {
            sets.push((done, muscle, credit));
        }
        at = done.saturating_add(1);
    }
    out
}

/// When [s] is due (unix ms; 0 when nothing has been done: due now). By
/// the day: the start of its day. Otherwise `rest_hours` after the last
/// workout started, and by volume no sooner than what its first lift is for
/// has recovered ([`waits_for`]).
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
    // By volume: what its first lift is for, recovered.
    let first = program.workout(&s.template_id);
    let first = first.map(|t| first_muscles(program, t)).unwrap_or_default();
    rested.max(waits_for(&first, recovery).map_or(0, |r| r.recovered_at_ms))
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

/// The muscles a workout waits for: what its first lift is mainly for (by
/// groups, the one).
fn first_muscles(program: &Program, workout: &WorkoutDef) -> Vec<String> {
    let mut lifts = workout.exercises.iter();
    if program.small() {
        lifts
            .map(|ex| program.main_muscles(ex))
            .find(|main| !main.is_empty())
            .unwrap_or_default()
    } else {
        lifts
            .find_map(|ex| program.primary_muscle(ex))
            .into_iter()
            .collect()
    }
}

/// What the first lift of a workout waits for: of the muscles it is mainly
/// for, the one that makes half of them by size rested
/// ([`crate::muscles::half_rested`]). A small one still tired after face
/// pulls doesn't keep the lats from a row. None when nothing was trained.
fn waits_for<'a>(first: &[String], recovery: &'a [MuscleRecovery]) -> Option<&'a MuscleRecovery> {
    let trained = recovery.iter().filter(|r| r.last_trained_at_ms > 0);
    let trained: Vec<&MuscleRecovery> = trained.filter(|r| first.contains(&r.muscle)).collect();
    let at = crate::muscles::half_rested(first.iter().map(|m| {
        let of = trained.iter().find(|r| r.muscle == *m);
        let size = crate::program::catalogue::muscle(m).map_or(1, |m| m.size);
        (of.map_or(0, |r| r.recovered_at_ms), size)
    }));
    trained.into_iter().find(|r| r.recovered_at_ms == at)
}

fn recovering_muscle(r: &MuscleRecovery, now_ms: i64) -> RecoveringMuscle {
    RecoveringMuscle {
        muscle: String::new(),
        hours_remaining: r.hours_remaining(now_ms) as i32,
        key: r.muscle.clone(),
    }
}

/// A rotation workout, and what it would do.
struct Scored<'a> {
    template: &'a WorkoutDef,
    index: usize,
    started: i64,
    score: f32,
    behind: Vec<String>,
    /// What its first lift is for, while it recovers.
    blocked: Option<&'a MuscleRecovery>,
}

/// The one to do next, and whether it is only the one done longest ago.
fn best<'s, 'a>(scored: &'s [Scored<'a>], program: &Program) -> Option<(&'s Scored<'a>, bool)> {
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
    Some((winner, fallback))
}

/// `next: volume`, by small muscles: the rotation workout whose rested
/// muscles add the most to the groups on Home.
fn by_completion(
    standing: Standing,
    now_ms: i64,
    last_started: &FastMap<String, i64>,
) -> Option<Suggestion> {
    let Standing {
        program,
        groups,
        sets,
        recovery,
    } = standing;
    let recovering = |muscle: &str| {
        let of = recovery.iter().find(|r| r.muscle == muscle);
        of.filter(|r| !r.is_recovered(now_ms))
    };
    let completion: BTreeMap<&str, f32> = groups
        .on_home()
        .map(|g| (g.id.as_str(), g.completion(program, sets)))
        .collect();
    let mut scored = Vec::new();
    // Each group on Home with a muscle left out because it still recovers,
    // by the muscle that takes longest.
    let mut waiting: Vec<(&str, &MuscleRecovery)> = Vec::new();
    for (index, template) in program.workouts.iter().filter(|t| t.rotation).enumerate() {
        let mut gives = sets_given(program, &template.exercises);
        let trained = trained_muscles(program, groups, &template.exercises);
        let behind_on = |id: &str| completion.get(id).is_some_and(|c| *c < 1.0);
        gives.retain(|muscle, _| {
            let Some(r) = recovering(muscle) else {
                return true;
            };
            for g in groups.on_home().filter(|g| g.holds(muscle)) {
                if !behind_on(&g.id) || !trained.iter().any(|(id, _)| *id == g.id) {
                    continue;
                }
                match waiting.iter_mut().find(|(id, _)| *id == g.id) {
                    Some((_, most)) if most.recovered_at_ms >= r.recovered_at_ms => {}
                    Some((_, most)) => *most = r,
                    None => waiting.push((&g.id, r)),
                }
            }
            false
        });
        let mut behind: Vec<String> = trained
            .into_iter()
            .map(|(id, _)| id)
            .filter(|id| {
                let moved = |g: &crate::muscles::MuscleGroup| {
                    g.muscles.iter().any(|m| gives.contains_key(m))
                };
                behind_on(id) && groups.get(id).is_some_and(moved)
            })
            .collect();
        behind.sort_by(|a, b| completion[a.as_str()].total_cmp(&completion[b.as_str()]));
        let first = first_muscles(program, template);
        scored.push(Scored {
            blocked: waits_for(&first, recovery).filter(|r| !r.is_recovered(now_ms)),
            template,
            index,
            started: last_started.get(&template.id).copied().unwrap_or(0),
            score: groups.worth(program, sets, &gives),
            behind,
        });
    }
    let (winner, fallback) = best(&scored, program)?;
    waiting.sort_by(|a, b| completion[a.0].total_cmp(&completion[b.0]));
    let named = |group: &str, r: &MuscleRecovery| RecoveringMuscle {
        key: group.to_string(),
        muscle: r.muscle.clone(),
        ..recovering_muscle(r, now_ms)
    };
    Some(Suggestion {
        template_id: winner.template.id.clone(),
        reason: SuggestionReason {
            behind: winner
                .behind
                .iter()
                .filter_map(|id| groups.get(id))
                .map(|g| {
                    let completion = completion[g.id.as_str()];
                    let (target, _) = g.band(program);
                    SuggestionMuscle {
                        sets_7d: completion * target as f32,
                        target,
                        key: g.id.clone(),
                        completion,
                    }
                })
                .collect(),
            recovering: waiting.iter().map(|(id, r)| named(id, r)).collect(),
            fallback,
            score: winner.score,
            first_lift_recovering: winner
                .blocked
                .filter(|_| scored.iter().all(|s| s.blocked.is_some()))
                .map(|r| {
                    let group = groups.of_muscle(&r.muscle);
                    named(group.map_or("", |g| &g.id), r)
                }),
            ..Default::default()
        },
    })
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
        let mut score = 0.0;
        for (muscle, gives) in
            trained_muscles(program, &MuscleGroups::default(), &template.exercises)
        {
            let gap = deficit(&muscle);
            if gap <= 0.0 {
                continue;
            }
            if recovering(&muscle).is_some() {
                if !ruled_out.contains(&muscle) {
                    ruled_out.push(muscle);
                }
            } else {
                score += gap.min(gives);
                behind.push(muscle);
            }
        }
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
    let (winner, fallback) = best(&scored, program)?;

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
                        completion: crate::muscles::complete(done, target),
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
                .filter(|_| scored.iter().all(|s| s.blocked.is_some()))
                .map(|r| recovering_muscle(r, now_ms)),
            ..Default::default()
        },
    })
}
