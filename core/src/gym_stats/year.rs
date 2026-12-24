//! A stretch of someone's training to look back on: 2026 Huged's numbers.

use std::cmp::Ordering;
use std::collections::BTreeSet;
use std::ops::Range;

use super::achievements::Known;
use super::{median, percent, thinned_by, LiftMaxes, MaxPoint, Rests, Training};
use super::{GAIN_SESSIONS, LEFT_MS, TREND_POINTS};
use crate::collections::FastMap;
use crate::history::WorkoutRecord;
use crate::pb::{CompletedSet, GetYearResponse, Measure, ProposedSet};
use crate::pb::{YearGrowth, YearLift, YearSet};

/// The sessions a lift needs for its growth to be worth telling.
const GROWTH_SESSIONS: usize = 5;
/// The least growth worth a page, in percent.
const GROWTH_PERCENT: f32 = 1.0;
/// The lifts whose best set is told.
const BESTS: usize = 5;

impl Training<'_> {
    /// What was done in the workouts started within `when` and finished.
    pub fn year(&self, when: Range<i64>) -> GetYearResponse {
        let within = |r: &WorkoutRecord| {
            when.contains(&r.workout.started_at_ms) && r.workout.ended_at_ms > 0
        };
        let of: Vec<usize> = (0..self.trained.len())
            .filter(|&i| within(self.trained[i]))
            .collect();
        let mut year = GetYearResponse::default();
        let mut sessions = BTreeSet::new();
        // Each lift's workouts, and the heaviest set of it in each.
        let mut lifts: FastMap<&str, Vec<(usize, Option<Best>)>> = FastMap::default();
        for &i in &of {
            let record = self.trained[i];
            year.started_at_ms.push(record.workout.started_at_ms);
            if !record.workout.session_id.is_empty() {
                sessions.insert(record.workout.session_id.clone());
            }
            add_times(&mut year, record);
            for (set, done) in sets_done(record) {
                year.sets += 1;
                let weighed = lifted(set, done);
                year.volume += weighed.map_or(0.0, |b| b.weight * f64::from(b.reps));
                if !set.is_working() {
                    continue;
                }
                let workouts = lifts.entry(&set.exercise).or_default();
                if workouts.last().is_none_or(|(last, _)| *last != i) {
                    workouts.push((i, None));
                }
                if let Some((_, top)) = workouts.last_mut() {
                    *top = heavier(*top, weighed);
                }
            }
        }
        year.session_ids = sessions.into_iter().collect();

        let mut lifts: Vec<_> = lifts.into_iter().collect();
        lifts.sort_by(|(a, some), (b, others)| others.len().cmp(&some.len()).then(a.cmp(b)));
        year.most_done = lifts.first().map(|(exercise, workouts)| YearLift {
            exercise: exercise.to_string(),
            name: self.lift_name(exercise),
            workouts: workouts.len() as i32,
        });
        year.bests = lifts
            .iter()
            .filter_map(|(exercise, workouts)| {
                let (at, best) = workouts
                    .iter()
                    .filter_map(|(i, top)| Some((*i, (*top)?)))
                    .reduce(|best, next| {
                        if next.1.cmp(&best.1).is_gt() {
                            next
                        } else {
                            best
                        }
                    })?;
                Some(self.year_set(exercise, at, best))
            })
            .take(BESTS)
            .collect();
        year.grew = self
            .lifts
            .iter()
            .filter(|lift| lift.weighed)
            .filter_map(|lift| {
                let (_, tops) = lifts.iter().find(|(e, _)| *e == lift.exercise)?;
                self.growth(lift, tops)
            })
            .max_by(|a, b| a.percent.total_cmp(&b.percent));
        year.achievements = self
            .achievements(&Known::default())
            .into_iter()
            .filter(|a| a.earned_at_ms > 0 && when.contains(&a.earned_at_ms))
            .collect();
        year
    }

    /// How `lift` grew over its sessions in `tops`: from the middle of its
    /// first few (one light day isn't where it stood) to its best.
    fn growth(&self, lift: &LiftMaxes, tops: &[(usize, Option<Best>)]) -> Option<YearGrowth> {
        let top_in: FastMap<usize, Best> =
            tops.iter().filter_map(|(i, t)| Some((*i, (*t)?))).collect();
        let points: Vec<&MaxPoint> = lift
            .points
            .iter()
            .filter(|p| top_in.contains_key(&p.workout))
            .collect();
        if points.len() < GROWTH_SESSIONS {
            return None;
        }
        let first = points[..GAIN_SESSIONS].iter().map(|p| f64::from(p.max));
        let stood = median(first.collect()) as f32;
        let from = points.iter().position(|p| p.max == stood)?;
        // The first at its best, not a later one level with it.
        let to = (from..points.len()).reduce(|best, i| {
            if points[i].max > points[best].max {
                i
            } else {
                best
            }
        })?;
        let grown = percent(f64::from(points[to].max) / f64::from(stood));
        if grown < GROWTH_PERCENT {
            return None;
        }
        let climb = &points[from..=to];
        let mut best = stood;
        let mut new_bests = 0;
        for p in climb {
            // More than rounding.
            if p.max > best * 1.001 {
                best = p.max;
                new_bests += 1;
            }
        }
        let set = |p: &MaxPoint| self.year_set(&lift.exercise, p.workout, top_in[&p.workout]);
        Some(YearGrowth {
            percent: grown,
            from: Some(set(points[from])),
            to: Some(set(points[to])),
            weights: thinned_by(climb, TREND_POINTS, |p| top_in[&p.workout].weight),
            new_bests,
        })
    }

    fn year_set(&self, exercise: &str, workout: usize, best: Best) -> YearSet {
        YearSet {
            exercise: exercise.into(),
            name: self.lift_name(exercise),
            weight: best.weight,
            reps: best.reps,
            at_ms: self.trained[workout].workout.started_at_ms,
        }
    }

    fn lift_name(&self, exercise: &str) -> String {
        let known = self.account.program.exercise(exercise);
        known.map_or_else(|| exercise.into(), |e| e.name.clone())
    }
}

/// A set with a weight, as it was done.
#[derive(Clone, Copy)]
struct Best {
    weight: f64,
    reps: i32,
}

impl Best {
    /// The heavier is the better, then the one with more reps.
    fn cmp(&self, other: &Self) -> Ordering {
        let weight = self.weight.total_cmp(&other.weight);
        weight.then(self.reps.cmp(&other.reps))
    }
}

fn heavier(a: Option<Best>, b: Option<Best>) -> Option<Best> {
    match (a, b) {
        (Some(a), Some(b)) => Some(if b.cmp(&a).is_gt() { b } else { a }),
        (a, b) => a.or(b),
    }
}

/// What was lifted in `set`; None without a weight, or for one counted in
/// seconds or metres.
fn lifted(set: &ProposedSet, done: &CompletedSet) -> Option<Best> {
    let counted = !set.off_measure && set.measure == Measure::Unspecified as i32;
    let weight = f64::from(done.actual_weight);
    (counted && weight.is_finite() && weight > 0.0 && done.actual_reps > 0).then_some(Best {
        weight,
        reps: done.actual_reps,
    })
}

/// The sets done in `record`, as planned and as done, in the order done.
fn sets_done(record: &WorkoutRecord) -> Vec<(&ProposedSet, &CompletedSet)> {
    let planned: FastMap<&str, &ProposedSet> = record
        .proposed_sets
        .iter()
        .map(|p| (p.id.as_str(), p))
        .collect();
    let mut done: Vec<_> = record
        .completed_sets
        .iter()
        .filter(|c| c.ended_at_ms > 0)
        .filter_map(|c| Some((*planned.get(c.proposed_set_id.as_str())?, c)))
        .collect();
    done.sort_by_key(|(_, c)| c.ended_at_ms);
    done
}

/// Adds how long `record` took, and where the time went.
fn add_times(year: &mut GetYearResponse, record: &WorkoutRecord) {
    let sets = sets_done(record);
    let mut last: Option<i64> = None;
    for (_, c) in &sets {
        let began = if c.started_at_ms > 0 {
            c.started_at_ms.min(c.ended_at_ms)
        } else {
            c.ended_at_ms
        };
        let took = c.ended_at_ms - began;
        // Started and forgotten isn't lifting.
        if took < LEFT_MS {
            year.lifting_ms += took;
            year.gym_ms += took;
        }
        if let Some(last) = last {
            let rested = (began - last).max(0);
            if rested < LEFT_MS {
                year.gym_ms += rested;
                if rested > year.longest_rest_ms {
                    year.longest_rest_ms = rested;
                    year.longest_rest_at_ms = last;
                }
            }
        }
        last = Some(c.ended_at_ms);
    }
    year.yapped_ms += Rests::of(record).over_ms;
}
