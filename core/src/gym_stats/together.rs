//! What two gym bros do with each other there: each one's workouts with the
//! other against the rest of their own.

use super::{median, planned_here, working_sets, Rests, Shared, Training, YAP_LEAST};
use crate::history::WorkoutRecord;
use crate::pb::{Measure, TogetherSide, WorkoutAverages};

impl Training<'_> {
    /// Their finished workouts `with` one gym bro, as History lists them,
    /// and how they train there and without them. One under way is in
    /// neither: half a workout would look like a poor one.
    pub fn with(&self, with: &Shared) -> (i32, TogetherSide) {
        let finished = (0..self.trained.len()).filter(|&i| self.trained[i].workout.ended_at_ms > 0);
        let (together, mut apart): (Vec<usize>, Vec<usize>) =
            finished.partition(|&i| with.includes(&self.trained[i].workout));
        // Another app's file says nothing of what was planned.
        apart.retain(|&i| planned_here(self.trained[i]));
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
        let side = TogetherSide {
            sets: together
                .iter()
                .map(|&i| working_sets(self.trained[i]))
                .sum(),
            yapped_ms: shared.iter().map(|r| r.over_ms).sum(),
            planned_rest_seconds: planned.round() as i32,
            together: enough.then(|| self.averages(&together, planned, &records)),
            apart: enough.then(|| self.averages(&apart, planned, &records)),
        };
        (together.len() as i32, side)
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
            reps_done_percent: (planned_reps > 0)
                .then_some((done_reps as f64 / planned_reps as f64 * 100.0) as f32),
            sets: sets as f32 / count,
            records_in_ten: set as f32 / count * 10.0,
        }
    }
}

/// The working reps `record` planned (those of a set since taken out
/// aside), and how many of them were done: more
/// than planned in one set makes up for none missed in another. Lifts
/// counted in seconds or metres have none.
fn reps(record: &WorkoutRecord) -> (i64, i64) {
    let (mut planned, mut done) = (0, 0);
    for set in &record.proposed_sets {
        let counted = set.is_main()
            && !set.cancelled
            && set.target_reps > 0
            && !set.off_measure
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
