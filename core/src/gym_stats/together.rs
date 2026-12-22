//! What two gym bros do with each other there: each one's workouts with the
//! other against the rest of their own.

use std::collections::BTreeSet;

use super::{median, percent, streak, working_sets, Rests, Training, YAP_LEAST};
use crate::history::WorkoutRecord;
use crate::pb::{Measure, TogetherSide, TogetherStats, Workout, WorkoutAverages};

impl Training<'_> {
    /// Their training with one gym bro: the workouts that were `with` them,
    /// against the rest. What the gym bro got huger since and when they
    /// first trained together are theirs and the server's to add
    /// ([`Training::huger_since`]).
    pub fn together(&self, with: impl Fn(&Workout) -> bool) -> TogetherStats {
        let (together, apart) = self.split(with);
        let weeks: BTreeSet<i64> = together
            .iter()
            .map(|&i| self.week(self.trained[i].workout.started_at_ms))
            .collect();
        let first_week = weeks.first().copied().unwrap_or(i64::MAX);
        TogetherStats {
            // As History lists them, which the count opens: not one under
            // way.
            workouts: together.iter().filter(|&&i| self.finished(i)).count() as i32,
            streak_weeks: streak(self.week(self.now_ms), first_week, |w| weeks.contains(&w)),
            yap_percent: self.rest_ratio(&together).zip(self.rest_ratio(&apart)).map(
                |(with, without)| {
                    if without > 0.0 {
                        percent(with / without)
                    } else {
                        0.0
                    }
                },
            ),
            ..Default::default()
        }
    }

    /// How they train `with` one gym bro and without them. One under way is
    /// in neither: half a workout would look like a poor one.
    pub fn side(&self, with: impl Fn(&Workout) -> bool) -> TogetherSide {
        let (mut together, mut apart) = self.split(with);
        together.retain(|&i| self.finished(i));
        apart.retain(|&i| self.finished(i));
        let rests = |workouts: &[usize]| -> Vec<Rests> {
            workouts
                .iter()
                .map(|&i| Rests::of(self.trained[i]))
                .collect()
        };
        let (shared, alone) = (rests(&together), rests(&apart));
        let all = || shared.iter().chain(&alone);
        let count: i64 = all().map(|r| r.count).sum();
        let planned = if count > 0 {
            all().map(|r| r.prescribed_ms).sum::<i64>() as f64 / count as f64 / 1000.0
        } else {
            0.0
        };
        let enough = together.len() >= YAP_LEAST && apart.len() >= YAP_LEAST;
        let records = self.records();
        TogetherSide {
            sets: together
                .iter()
                .map(|&i| working_sets(self.trained[i]))
                .sum(),
            yapped_ms: shared.iter().map(|r| r.over_ms).sum(),
            planned_rest_seconds: planned.round() as i32,
            together: enough.then(|| self.averages(&together, planned, &records)),
            apart: enough.then(|| self.averages(&apart, planned, &records)),
        }
    }

    /// Where the workouts `with` someone are in [`Training::trained`], and
    /// the rest.
    fn split(&self, with: impl Fn(&Workout) -> bool) -> (Vec<usize>, Vec<usize>) {
        (0..self.trained.len()).partition(|&i| with(&self.trained[i].workout))
    }

    fn finished(&self, workout: usize) -> bool {
        self.trained[workout].workout.ended_at_ms > 0
    }

    /// The middle of how long the rests of `workouts` ran against what was
    /// prescribed; None with too few that had any.
    fn rest_ratio(&self, workouts: &[usize]) -> Option<f64> {
        let ratios: Vec<f64> = workouts
            .iter()
            .filter_map(|&i| Rests::of(self.trained[i]).ratio())
            .collect();
        (ratios.len() >= YAP_LEAST).then(|| median(ratios))
    }

    /// How many lifts set a new best estimated max in each workout. A
    /// lift's first few sessions set none: they are finding its weight.
    pub(super) fn records(&self) -> Vec<i32> {
        let mut records = vec![0; self.trained.len()];
        for lift in &self.lifts {
            let mut best = 0.0_f32;
            for (session, point) in lift.points.iter().enumerate() {
                // More than rounding.
                if point.max > best * 1.001 {
                    if session >= super::GAIN_SESSIONS {
                        records[point.workout] += 1;
                    }
                    best = point.max;
                }
            }
        }
        records
    }

    fn averages(&self, workouts: &[usize], planned: f64, records: &[i32]) -> WorkoutAverages {
        let count = workouts.len() as f32;
        let (mut planned_reps, mut done_reps) = (0_i64, 0_i64);
        for &i in workouts {
            let (planned, done) = reps(self.trained[i]);
            planned_reps += planned;
            done_reps += done;
        }
        let sets: i32 = workouts
            .iter()
            .map(|&i| working_sets(self.trained[i]))
            .sum();
        let set: i32 = workouts.iter().map(|&i| records[i]).sum();
        WorkoutAverages {
            rest_seconds: self
                .rest_ratio(workouts)
                .map_or(0, |ratio| (planned * ratio).round() as i32),
            reps_done_percent: if planned_reps > 0 {
                (done_reps as f64 / planned_reps as f64 * 100.0) as f32
            } else {
                0.0
            },
            sets: sets as f32 / count,
            records_in_ten: set as f32 / count * 10.0,
        }
    }
}

/// The working reps `record` planned, and how many of them were done: more
/// than planned in one set makes up for none missed in another. Lifts
/// counted in seconds or metres have none.
fn reps(record: &WorkoutRecord) -> (i64, i64) {
    let (mut planned, mut done) = (0, 0);
    for set in &record.proposed_sets {
        let counted = set.is_main()
            && !set.skipped
            && set.target_reps > 0
            && set.measure == Measure::Unspecified as i32;
        if !counted {
            continue;
        }
        planned += i64::from(set.target_reps);
        done += record
            .completed_sets
            .iter()
            .find(|c| c.ended_at_ms > 0 && c.proposed_set_id == set.id)
            .map_or(0, |c| i64::from(c.actual_reps.clamp(0, set.target_reps)));
    }
    (planned, done)
}
