//! Weekly volume per muscle, and the template suggestion built on it.
//!
//! Volume is the clearest dose-response lever in hypertrophy training, so
//! the app makes it visible: weighted hard sets per muscle over the
//! program's window (`volume.window_days`), against its band
//! (`target_low`–`target_high`). A completed working set counts what its
//! lift's weights say for each muscle (`Program::weights`: 1 is a whole
//! set); warmups and cancelled sets count 0.
//!
//! The suggestion is a pure sort over the user's rotation by how much of
//! the recovered muscles' deficits each workout would close, leaving out
//! templates whose first lift's muscle is still recovering, computed fresh
//! every request from history and never stored. If it ever needs to
//! remember something between sessions, it has gone wrong.

use std::cmp::Ordering;
use std::collections::{BTreeMap, HashMap};
use std::ops::Range;

use crate::history::WorkoutRecord;
use crate::pb::{MuscleVolume, NextRule, RecoveringMuscle, SuggestionMuscle, SuggestionReason};
use crate::plan::DAY_MS;
use crate::program::{Next, Program, Weekday, WorkoutDef};
use crate::recovery::MuscleRecovery;

/// Weighted hard sets per muscle in the program's window, by key. Counts
/// completed, non-warmup, non-cancelled sets from every workout in the
/// window — the in-progress one included, so the display moves while you
/// train. Calibration rungs count as warmups; drops and minis part of a set.
pub fn weekly_sets(
    program: &Program,
    history: &[impl AsRef<WorkoutRecord>],
    now_ms: i64,
) -> BTreeMap<String, f32> {
    let mut sets: BTreeMap<String, f32> = BTreeMap::new();
    for (_, muscle, credit) in dated_sets(program, history, now_ms) {
        *sets.entry(muscle).or_insert(0.0) += credit;
    }
    sets
}

/// What [`weekly_sets`] sums, each part with when its set ended: (ended at
/// ms, muscle, credit). For a projection to let them leave the window.
pub fn dated_sets(
    program: &Program,
    history: &[impl AsRef<WorkoutRecord>],
    now_ms: i64,
) -> Vec<(i64, String, f32)> {
    let cutoff = now_ms - program.volume.window_days * DAY_MS;
    let mut out = Vec::new();
    let mut weights: HashMap<&str, Vec<(String, f32)>> = HashMap::new();

    for record in history.iter().map(AsRef::as_ref) {
        let proposed_by_id: HashMap<&str, _> = record
            .proposed_sets
            .iter()
            .map(|set| (set.id.as_str(), set))
            .collect();
        for completed in &record.completed_sets {
            if completed.ended_at_ms <= cutoff || completed.ended_at_ms == 0 {
                continue;
            }
            let Some(proposed) = proposed_by_id.get(completed.proposed_set_id.as_str()) else {
                continue;
            };
            if !proposed.is_working() || proposed.cancelled {
                continue;
            }
            // A drop or a mini counts part of a set (`volume.partial_credit`).
            let share = if proposed.is_partial() {
                program.volume.partial_credit
            } else {
                1.0
            };
            let lift = weights
                .entry(proposed.exercise.as_str())
                .or_insert_with(|| program.weights(&proposed.exercise));
            for (muscle, credit) in lift.iter() {
                out.push((completed.ended_at_ms, muscle.clone(), credit * share));
            }
        }
    }
    out
}

/// The window's sets per tracked muscle, against the band, as Home shows
/// them.
pub fn muscle_volume(
    program: &Program,
    history: &[impl AsRef<WorkoutRecord>],
    now_ms: i64,
) -> Vec<MuscleVolume> {
    volume_rows(program, &weekly_sets(program, history, now_ms))
}

/// Every tracked muscle's sets, against its band, in the program's order.
pub fn volume_rows(program: &Program, sets: &BTreeMap<String, f32>) -> Vec<MuscleVolume> {
    program
        .muscles
        .iter()
        .filter(|m| m.tracked)
        .map(|m| {
            let (low, high) = program.band(&m.key);
            MuscleVolume {
                completed_sets_7d: sets.get(&m.key).copied().unwrap_or(0.0),
                target_low: low,
                target_high: high,
                key: m.key.clone(),
            }
        })
        .collect()
}

/// The suggestion: a rotation template and why.
#[derive(Clone, Debug, PartialEq)]
pub struct Suggestion {
    pub template_id: String,
    pub reason: SuggestionReason,
}

/// The tracked muscles a list of lifts trains — some lift counts at least
/// `recovery.min_credit` of a set for it — each with the sets one pass
/// through the lifts gives it (`rotation_check.sets_per_lift` a lift, each
/// lift once), in the order the lifts first train them.
pub fn trained_muscles(program: &Program, exercises: &[String]) -> Vec<(String, f32)> {
    let per_lift = program.rotation_check.sets_per_lift;
    let tracked: Vec<String> = program
        .muscles
        .iter()
        .filter(|m| m.tracked)
        .map(|m| m.key.clone())
        .collect();
    let mut seen: Vec<&String> = Vec::new();
    let mut out: Vec<(String, f32)> = Vec::new();
    let mut main: Vec<String> = Vec::new();
    for ex in exercises {
        if seen.contains(&ex) {
            continue;
        }
        seen.push(ex);
        for (muscle, weight) in program.weights(ex) {
            if !tracked.contains(&muscle) {
                continue;
            }
            if weight >= program.recovery.min_credit && !main.contains(&muscle) {
                main.push(muscle.clone());
            }
            match out.iter_mut().find(|(m, _)| *m == muscle) {
                Some((_, sets)) => *sets += weight * per_lift,
                None => out.push((muscle, weight * per_lift)),
            }
        }
    }
    out.retain(|(m, _)| main.contains(m));
    out.sort_by_key(|(m, _)| main.iter().position(|k| k == m));
    out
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
    last_started: &HashMap<String, i64>,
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
    last_started: &HashMap<String, i64>,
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
    last_started: &HashMap<String, i64>,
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
fn in_sequence(program: &Program, last_started: &HashMap<String, i64>) -> Option<Suggestion> {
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
    last_started: &HashMap<String, i64>,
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
    last_started: &HashMap<String, i64>,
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
        let mut score = 0.0;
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

#[cfg(test)]
mod tests {
    use super::*;
    use crate::pb::{CompletedSet, ProposedSet, Workout};

    fn record_with_sets(at: i64, sets: &[(&str, bool)]) -> WorkoutRecord {
        let mut proposed = Vec::new();
        let mut completed = Vec::new();
        for (i, (ex, warmup)) in sets.iter().enumerate() {
            let id = format!("s{i}");
            proposed.push(ProposedSet {
                id: id.clone(),
                exercise: ex.to_string(),
                target_reps: 10,
                warmup: *warmup,
                ..Default::default()
            });
            completed.push(CompletedSet {
                proposed_set_id: id,
                actual_reps: 10,
                actual_weight: 100.0,
                ended_at_ms: at,
                ..Default::default()
            });
        }
        WorkoutRecord {
            workout: Workout {
                id: format!("w{at}"),
                started_at_ms: at - 3_600_000,
                ended_at_ms: at,
                ..Default::default()
            },
            proposed_sets: proposed,
            completed_sets: completed,
            heart_rate: Vec::new(),
            exercise_logs: Vec::new(),
            ..Default::default()
        }
    }

    fn volume_for(volume: &[MuscleVolume], muscle: &str) -> f32 {
        volume
            .iter()
            .find(|v| v.key == muscle)
            .unwrap()
            .completed_sets_7d
    }

    fn keys<T>(list: &[T], key: impl Fn(&T) -> &str) -> Vec<String> {
        list.iter().map(|x| key(x).to_string()).collect()
    }

    /// A set counts its lift's weights: three bench sets are 3.0 chest
    /// and 1.5 each for triceps and shoulders. Every tracked muscle has a
    /// row, and only those.
    #[test]
    fn secondary_muscles_get_half_credit() {
        let now_ms = 1_000_000_000;
        let history = vec![record_with_sets(
            now_ms - 3_600_000,
            &[
                ("bench_press", false),
                ("bench_press", false),
                ("bench_press", false),
            ],
        )];
        let volume = muscle_volume(&Program::builtin(), &history, now_ms);
        assert_eq!(volume_for(&volume, "chest"), 3.0);
        assert_eq!(volume_for(&volume, "triceps"), 1.5);
        assert_eq!(volume_for(&volume, "shoulders"), 1.5);
        assert_eq!(volume_for(&volume, "quads"), 0.0);
        let tracked = Program::builtin()
            .muscles
            .iter()
            .filter(|m| m.tracked)
            .count();
        assert_eq!(
            volume.len(),
            tracked,
            "one entry per tracked muscle, always"
        );
        assert!(volume.iter().all(|v| v.key != "forearms"), "not tracked");
        assert_eq!(volume[0].key, "chest");
    }

    /// Warmups count 0, and sets older than 7 days fall out of the window.
    #[test]
    fn warmups_and_old_sets_are_excluded() {
        let now_ms = 1_000_000_000;
        let history = vec![
            record_with_sets(now_ms - 3_600_000, &[("squat", true), ("squat", false)]),
            record_with_sets(now_ms - 7 * DAY_MS - 100, &[("squat", false)]),
        ];
        let volume = muscle_volume(&Program::builtin(), &history, now_ms);
        assert_eq!(volume_for(&volume, "quads"), 1.0);
    }

    fn template(id: &str, exercises: &[&str]) -> WorkoutDef {
        WorkoutDef {
            id: id.to_string(),
            name: id.to_string(),
            exercises: exercises.iter().map(|e| e.to_string()).collect(),
            rotation: true,
            notes: String::new(),
            from_library: String::new(),
            groups: Vec::new(),
        }
    }

    fn suggest(
        templates: &[WorkoutDef],
        history: &[WorkoutRecord],
        now_ms: i64,
        last: &HashMap<String, i64>,
    ) -> Option<Suggestion> {
        let program = Program::builtin().with_workouts(templates.to_vec());
        suggest_template(
            &program,
            &muscle_volume(&program, history, now_ms),
            &per_muscle_recovery(&program, history),
            now_ms,
            last,
            0,
        )
    }

    use crate::recovery::per_muscle_recovery;

    /// The template closing the most of the week's gaps wins, and the
    /// reason names the muscles it scored on with their sets and target.
    #[test]
    fn suggestion_picks_the_biggest_deficit() {
        let now_ms = 1_000_000_000;
        // Ten leg extensions three days ago: quads covered and rested, so
        // legs closes only glutes' and adductors' gaps (1.5 each from the
        // squat) and pull back's, biceps', rear delts' and traps' (10.5).
        let history = vec![record_with_sets(
            now_ms - 3 * 86_400_000,
            &[("leg_extension", false); 10],
        )];
        let templates = vec![
            template("legs", &["squat", "leg_extension"]),
            template("pull", &["barbell_row", "barbell_curl"]),
        ];
        let got = suggest(&templates, &history, now_ms, &HashMap::new()).expect("a suggestion");
        assert_eq!(got.template_id, "pull");
        assert_eq!(
            keys(&got.reason.behind, |m| &m.key),
            ["back", "traps", "rear_delts", "biceps"],
            "all ten behind: in Home's order"
        );
        assert_eq!(got.reason.behind[0].sets_7d, 0.0);
        assert_eq!(
            got.reason.behind[0].target,
            Program::builtin().volume.target_low
        );
        assert!(got.reason.recovering.is_empty());
        assert!(!got.reason.fallback);
    }

    /// A muscle still recovering scores nothing, however far behind: a
    /// squat yesterday rules quads, glutes and adductors out (legs opens on
    /// the Romanian deadlift, so it is still in) and the reason says for
    /// how long.
    #[test]
    fn recovering_muscles_score_nothing() {
        let now_ms = 1_000_000_000;
        let history = vec![record_with_sets(
            now_ms - 20 * 3_600_000,
            &[("squat", false)],
        )];
        let templates = vec![
            template("legs", &["romanian_deadlift", "squat", "hip_thrust"]),
            template("arms", &["barbell_curl"]),
        ];
        let got = suggest(&templates, &history, now_ms, &HashMap::new()).expect("a suggestion");
        // Legs: glutes and adductors (9.5 behind) and quads (9)
        // recovering, so only hamstrings count (3.75 sets: the RDL's three
        // and a quarter of the hip thrust's); arms: biceps (3). Within a
        // fifth, so tied, and neither started: the higher score.
        assert_eq!(got.template_id, "legs");
        let recovering: Vec<(&str, i32)> = got
            .reason
            .recovering
            .iter()
            .map(|r| (r.key.as_str(), r.hours_remaining))
            .collect();
        assert_eq!(
            recovering,
            vec![("glutes", 27), ("adductors", 27), ("quads", 27)]
        );
        assert_eq!(keys(&got.reason.behind, |m| &m.key), ["hamstrings"]);
    }

    /// Within 20% of the best score is a tie, and the tie goes to the
    /// template started least recently. Past 20% the higher score wins
    /// whoever was started last.
    #[test]
    fn ties_within_a_fifth_go_to_the_least_recent() {
        let now_ms = 1_000_000_000;
        // Nothing done: big closes 16.5 sets of gaps, pull 10.5.
        let big = template("big", &["bench_press", "barbell_row", "barbell_curl"]);
        let pull = template("pull", &["barbell_row", "barbell_curl"]);
        let mut last = HashMap::new();
        last.insert("big".to_string(), now_ms - 86_400_000);
        last.insert("pull".to_string(), now_ms - 2 * 86_400_000);
        // 10.5 is under 80% of 16.5: big wins though started since.
        let got = suggest(&[big.clone(), pull], &[], now_ms, &last).unwrap();
        assert_eq!(got.template_id, "big");

        // Core 5 behind as well, and the crunch closes 3 of it: 13.5
        // against 16.5 is a tie, and the template started earlier wins it.
        let pull_core = template("pull_core", &["barbell_row", "barbell_curl", "crunch"]);
        last.insert("pull_core".to_string(), now_ms - 2 * 86_400_000);
        let history = vec![record_with_sets(
            now_ms - 3 * 86_400_000,
            &[("crunch", false); 5],
        )];
        let got = suggest(&[big.clone(), pull_core.clone()], &history, now_ms, &last).unwrap();
        assert_eq!(got.template_id, "pull_core", "it won the tie on its score");

        // Started more recently than big: big wins the tie.
        last.insert("pull_core".to_string(), now_ms - 2 * 3_600_000);
        let got = suggest(&[big, pull_core], &history, now_ms, &last).unwrap();
        assert_eq!(got.template_id, "big");
    }

    /// A template whose first lift's muscle is recovering is left out,
    /// however far behind the rest of it is; when every template is, the
    /// one whose first lift recovers soonest, and the reason says so.
    #[test]
    fn a_recovering_first_lift_leaves_the_template_out() {
        let now_ms = 1_000_000_000;
        // Bench started 21 hours ago: chest has 27 hours to go, triceps 15.
        let history = vec![record_with_sets(
            now_ms - 20 * 3_600_000,
            &[("bench_press", false)],
        )];
        let push = template("push", &["bench_press", "overhead_press", "lateral_raise"]);
        let arms = template("arms", &["barbell_curl"]);
        let got = suggest(&[push.clone(), arms], &history, now_ms, &HashMap::new()).unwrap();
        assert_eq!(got.template_id, "arms", "push opens on chest");
        assert!(got.reason.first_lift_recovering.is_none());

        // Only templates that open on something recovering: the one that
        // comes back first, whoever is behind.
        let dips = template("dips", &["skull_crusher", "barbell_curl"]);
        let got = suggest(&[push, dips], &history, now_ms, &HashMap::new()).unwrap();
        assert_eq!(got.template_id, "dips", "triceps back before chest");
        let waiting = got.reason.first_lift_recovering.expect("says so");
        assert_eq!(
            (waiting.key.as_str(), waiting.hours_remaining),
            ("triceps", 15)
        );
        assert!(!got.reason.fallback);
    }

    /// Nothing recovered and behind: the rotation template started least
    /// recently, flagged as the fallback.
    #[test]
    fn nothing_behind_falls_back_to_the_least_recent() {
        let now_ms = 1_000_000_000;
        // Quads rested and past ten this week, and glutes and adductors at
        // ten from the squat's half a set each.
        let history = vec![record_with_sets(
            now_ms - 3 * 86_400_000,
            &[("squat", false); 20],
        )];
        let templates = vec![template("a", &["squat"]), template("b", &["leg_press"])];
        let mut last = HashMap::new();
        last.insert("a".to_string(), now_ms - 2 * 86_400_000);
        last.insert("b".to_string(), now_ms - 5 * 86_400_000);
        let got = suggest(&templates, &history, now_ms, &last).expect("a suggestion");
        assert_eq!(got.template_id, "b");
        assert!(got.reason.fallback);
        assert!(got.reason.behind.is_empty());
    }

    /// Reserves are never suggested, however far behind; with nothing in
    /// rotation there is no suggestion.
    #[test]
    fn reserves_are_never_suggested() {
        let now_ms = 1_000_000_000;
        let mut legs = template("legs", &["squat", "romanian_deadlift"]);
        legs.rotation = false;
        let arms = template("arms", &["barbell_curl"]);
        let got = suggest(&[legs.clone(), arms], &[], now_ms, &HashMap::new()).unwrap();
        assert_eq!(got.template_id, "arms");
        assert!(suggest(&[legs], &[], now_ms, &HashMap::new()).is_none());
    }

    /// The rotation in order: the one after the last started, round and
    /// round, the first when none has been; recovery and volume don't
    /// skip one.
    #[test]
    fn sequence_goes_in_order() {
        let mut program = Program::builtin().with_workouts(vec![
            template("a", &["squat"]),
            template("b", &["bench_press"]),
            template("c", &["deadlift"]),
        ]);
        program.next = Next::Sequence;
        let pick = |last: &[(&str, i64)]| {
            let last: HashMap<String, i64> =
                last.iter().map(|(id, at)| (id.to_string(), *at)).collect();
            let s = suggest_template(&program, &[], &[], 1_000_000, &last, 0).unwrap();
            assert_eq!(s.reason.rule, NextRule::Sequence as i32);
            s.template_id
        };
        assert_eq!(pick(&[]), "a");
        assert_eq!(pick(&[("a", 10), ("b", 20)]), "c");
        assert_eq!(pick(&[("a", 10), ("b", 20), ("c", 30)]), "a");
        // A workout outside the rotation doesn't move it.
        assert_eq!(pick(&[("b", 20), ("reserve", 40)]), "c");
    }

    /// By the day: today's workout, unless it's been started today; then
    /// the next day that has one. The day is the phone's, by its offset.
    #[test]
    fn schedule_reads_the_day() {
        let mut program = Program::builtin().with_workouts(vec![
            template("upper", &["bench_press"]),
            template("lower", &["squat"]),
        ]);
        program.next = Next::Schedule;
        program.schedule = BTreeMap::from([
            (Weekday::Mon, "upper".to_string()),
            (Weekday::Thu, "lower".to_string()),
        ]);
        // Monday 3 March 2025, 10:00 UTC.
        let monday = 1_740_996_000_000;
        assert_eq!(Weekday::of(monday, 0), Weekday::Mon);
        let pick = |now_ms: i64, last: &[(&str, i64)], offset: i64| {
            let last: HashMap<String, i64> =
                last.iter().map(|(id, at)| (id.to_string(), *at)).collect();
            let s = suggest_template(&program, &[], &[], now_ms, &last, offset).unwrap();
            assert_eq!(s.reason.rule, NextRule::Schedule as i32);
            (s.template_id, s.reason.days_until)
        };
        assert_eq!(pick(monday, &[], 0), ("upper".to_string(), 0));
        // Done this morning: Thursday's is next.
        assert_eq!(
            pick(monday, &[("upper", monday - 3_600_000)], 0),
            ("lower".to_string(), 3)
        );
        // Tuesday: Thursday's, two days off.
        assert_eq!(pick(monday + 86_400_000, &[], 0), ("lower".to_string(), 2));
        // Eleven hours behind UTC it's still Sunday: Monday's, tomorrow.
        assert_eq!(pick(monday, &[], -11 * 3600), ("upper".to_string(), 1));
        // One day a week, done today: the same day next week.
        program.schedule = BTreeMap::from([(Weekday::Mon, "upper".to_string())]);
        let pick_one = suggest_template(
            &program,
            &[],
            &[],
            monday,
            &HashMap::from([("upper".to_string(), monday - 60_000)]),
            0,
        )
        .unwrap();
        assert_eq!(pick_one.reason.days_until, 7);
    }

    /// When the suggestion is due: in order, `rest_hours` after the last
    /// start; by volume, no sooner than that and not before its first
    /// lift's muscle has recovered; by the day, the start of its day; and
    /// nothing done yet, now.
    #[test]
    fn due_by_each_rule() {
        const H: i64 = 3_600_000;
        let mut program = Program::builtin().with_workouts(vec![
            template("a", &["squat"]),
            template("b", &["bench_press"]),
        ]);
        program.rest_hours = 48;
        let now = 1_740_996_000_000;
        let last = HashMap::from([("a".to_string(), now - 10 * H)]);
        let due = |p: &Program, recovery: &[MuscleRecovery], last: &HashMap<String, i64>| {
            suggest_template(p, &[], recovery, now, last, 0)
                .unwrap()
                .reason
                .due_at_ms
        };

        program.next = Next::Sequence;
        assert_eq!(due(&program, &[], &HashMap::new()), 0, "nothing done: now");
        assert_eq!(due(&program, &[], &last), now + 38 * H);

        // By volume, with b alone: its chest recovers in 60 hours, later
        // than the rest.
        let mut program = Program::builtin().with_workouts(vec![template("b", &["bench_press"])]);
        program.rest_hours = 48;
        program.next = Next::Volume;
        let chest = MuscleRecovery {
            muscle: "chest".to_string(),
            last_trained_at_ms: now - 12 * H,
            recovered_at_ms: now + 60 * H,
        };
        assert_eq!(
            due(&program, std::slice::from_ref(&chest), &last),
            now + 60 * H
        );
        // Recovered already: the rest decides.
        let rested = MuscleRecovery {
            recovered_at_ms: now - H,
            ..chest
        };
        assert_eq!(due(&program, &[rested], &last), now + 38 * H);

        // By the day: Thursday's, from the start of Thursday.
        program.next = Next::Schedule;
        program.schedule = BTreeMap::from([(Weekday::Thu, "b".to_string())]);
        let monday_midnight = now - 10 * H;
        assert_eq!(due(&program, &[], &last), monday_midnight + 3 * DAY_MS);
    }

    /// The week ahead: each workout as if the one before were done when
    /// it was due. In order, one every `rest_hours`; by volume, each waits
    /// for its first lift's muscle, which the one before tired.
    #[test]
    fn upcoming_chains_each_on_the_last() {
        const H: i64 = 3_600_000;
        let now = 1_740_996_000_000;
        let mut program = Program::builtin().with_workouts(vec![
            template("a", &["squat"]),
            template("b", &["bench_press"]),
        ]);
        program.rest_hours = 48;
        program.next = Next::Sequence;
        let last = HashMap::from([("b".to_string(), now - 10 * H)]);
        let got = upcoming(
            &program,
            &[] as &[WorkoutRecord],
            &[],
            now..i64::MAX,
            &last,
            0,
            3,
        );
        assert_eq!(
            got,
            vec![
                ("a".to_string(), now + 38 * H),
                ("b".to_string(), now + 86 * H),
                ("a".to_string(), now + 134 * H),
            ]
        );

        // By volume with one workout: it waits for its own muscle each
        // time, never sooner than the rest.
        let mut program = Program::builtin().with_workouts(vec![template("a", &["squat"])]);
        program.rest_hours = 24;
        program.next = Next::Volume;
        let got = upcoming(
            &program,
            &[] as &[WorkoutRecord],
            &[],
            now..i64::MAX,
            &HashMap::new(),
            0,
            2,
        );
        assert_eq!(got[0], ("a".to_string(), 0), "nothing done: now");
        let quads = program.recovery_hours("quads").max(24);
        assert_eq!(got[1], ("a".to_string(), now + quads * H));
    }

    /// Weeks ahead: none due at or after the span's end, and the rotation
    /// keeps its rhythm to the last week. The week's volume is the window
    /// up to each pick, the projected sets leaving it as it moves on; were
    /// they never to leave, every muscle would look done by week two.
    #[test]
    fn upcoming_weeks_ahead_keeps_the_rhythm() {
        let now = 1_740_996_000_000;
        let mut program = Program::builtin().with_workouts(vec![
            template("a", &["squat", "leg_curl"]),
            template("b", &["bench_press", "overhead_press"]),
            template("c", &["barbell_row", "lat_pulldown"]),
        ]);
        program.rest_hours = 24;
        program.next = Next::Volume;
        let end = now + 42 * DAY_MS;
        let got = upcoming(
            &program,
            &[] as &[WorkoutRecord],
            &[],
            now..end,
            &HashMap::new(),
            0,
            100,
        );
        assert!(got.iter().all(|(_, due)| *due < end));
        let week = |n: i64| {
            let from = now + n * 7 * DAY_MS;
            got.iter()
                .filter(|(_, due)| (from..from + 7 * DAY_MS).contains(due))
                .map(|(id, _)| id.as_str())
                .collect::<Vec<_>>()
        };
        let (second, last) = (week(1), week(5));
        assert!(!second.is_empty());
        assert_eq!(second.len(), last.len(), "{second:?} then {last:?}");
        for id in ["a", "b", "c"] {
            assert!(last.contains(&id), "{id} still comes round: {last:?}");
        }
    }

    /// With no rest the week still goes round the rotation, each after
    /// the one before; and a freestyle workout (no template) is rest's
    /// last start too.
    #[test]
    fn upcoming_without_rest_and_after_freestyle() {
        const H: i64 = 3_600_000;
        let now = 1_740_996_000_000;
        let mut program = Program::builtin().with_workouts(vec![
            template("a", &["squat"]),
            template("b", &["bench_press"]),
        ]);
        program.rest_hours = 0;
        program.next = Next::Sequence;
        let last = HashMap::from([("b".to_string(), now - 10 * H)]);
        let ids: Vec<String> = upcoming(
            &program,
            &[] as &[WorkoutRecord],
            &[],
            now..i64::MAX,
            &last,
            0,
            4,
        )
        .into_iter()
        .map(|(id, _)| id)
        .collect();
        assert_eq!(ids, ["a", "b", "a", "b"]);

        program.rest_hours = 48;
        let last = HashMap::from([
            ("b".to_string(), now - 100 * H),
            (String::new(), now - 10 * H),
        ]);
        let got = upcoming(
            &program,
            &[] as &[WorkoutRecord],
            &[],
            now..i64::MAX,
            &last,
            0,
            1,
        );
        assert_eq!(got[0], ("a".to_string(), now + 38 * H));
    }

    /// A muscle's own target is its band on Home and what the suggestion
    /// scores it against.
    #[test]
    fn a_muscles_own_target() {
        let mut program = Program::clone(&Program::builtin());
        program
            .muscles
            .iter_mut()
            .find(|m| m.key == "shoulders")
            .unwrap()
            .target = Some(crate::program::Band { low: 16, high: 24 });
        let rows = volume_rows(&program, &BTreeMap::new());
        let shoulders = rows.iter().find(|r| r.key == "shoulders").unwrap();
        assert_eq!((shoulders.target_low, shoulders.target_high), (16, 24));
        let chest = rows.iter().find(|r| r.key == "chest").unwrap();
        assert_eq!(
            (chest.target_low, chest.target_high),
            (program.volume.target_low, program.volume.target_high)
        );
    }

    /// A muscle of the program's own is counted, shown and aimed at like
    /// a built-in one: forearms tracked, a hammer curl behind it.
    #[test]
    fn a_muscle_of_its_own() {
        let now_ms = 1_000_000_000;
        let mut program = Program::builtin().with_workouts(vec![
            template("grip", &["hammer_curl", "shrug"]),
            template("calves", &["calf_raise"]),
        ]);
        for m in &mut program.muscles {
            m.tracked = m.key == "forearms" || m.key == "calves";
        }
        // Calves done this week; forearms not.
        let history = vec![record_with_sets(
            now_ms - 3 * 86_400_000,
            &[("calf_raise", false); 10],
        )];
        let volume = muscle_volume(&program, &history, now_ms);
        assert_eq!(keys(&volume, |v| &v.key), ["forearms", "calves"]);
        let got = suggest_template(
            &program,
            &volume,
            &crate::recovery::per_muscle_recovery(&program, &history),
            now_ms,
            &HashMap::new(),
            0,
        )
        .unwrap();
        assert_eq!(got.template_id, "grip");
        assert_eq!(keys(&got.reason.behind, |m| &m.key), ["forearms"]);
    }
}
