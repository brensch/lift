//! A person's training in a few numbers, for their gym bros' pages and the
//! leaderboard: streaks, days trained, how much huger they got and how
//! long they yap, what two people do with each other there
//! (`together`) and what they earned (`achievements`). What is ranked is
//! against the person's own past, never one person's weights to another's.
//!
//! Weeks are calendar weeks, Monday first, and months calendar months, on
//! the clock of whoever asks (`utc_offset_seconds`), so everyone on one
//! leaderboard is counted by the same weeks. A workout counts once it has a
//! set done; one thrown away is gone from the account and counts for
//! nothing.

mod achievements;
mod together;

use std::collections::{BTreeMap, BTreeSet, HashSet};

use crate::account::Account;
use crate::collections::FastMap;
use crate::history::{done_set_ids, WorkoutRecord};
use crate::pb::{self, GymStats, LiftGain, Workout};
use crate::phase::week_of;
use crate::plan::{Planner, DAY_MS};
use crate::program::{Next, Program};
use crate::progress::{compute_workout_summary, workout_kcal};
use crate::session::SHOWN_FOR_MS;
use crate::volume::dated_sets_after;

/// The weeks the gym streak's row shows, this one included.
const RECENT_WEEKS: i64 = 10;
/// How far back "huger" and the yap factor look: six months.
const LOOK_BACK_MS: i64 = 182 * DAY_MS;
/// Someone who started under this long ago is huger since they started.
const SINCE_START_MS: i64 = 8 * 7 * DAY_MS;
/// Someone who started under this long ago isn't ranked yet.
const WARMING_UP_MS: i64 = 4 * 7 * DAY_MS;
/// The fewest workouts a yap factor is worked out from (each side's, for
/// one with a gym bro against one without).
const YAP_LEAST: usize = 3;
/// The sessions each end of a lift's gain is the middle of: one light day,
/// or one set typed wrong, moves neither.
const GAIN_SESSIONS: usize = 3;
/// The least time between a new lift's two ends.
const GAIN_LEAST_MS: i64 = 14 * DAY_MS;
/// The most points a lift's trend has.
const TREND_POINTS: usize = 24;
/// The lifts a person's page shows each one's gain of.
const MAIN_LIFTS: usize = 5;

/// An account's training, read once for every number worked out of it. Its
/// weeks, months and hours are on the clock `utc_offset_seconds` east of
/// UTC.
pub struct Training<'a> {
    account: &'a Account,
    now_ms: i64,
    utc_offset_seconds: i32,
    /// Its workouts with a set done in them, by when they started.
    trained: Vec<&'a WorkoutRecord>,
    lifts: Vec<LiftMaxes>,
}

/// A lift's estimated max after each session of it, oldest first.
struct LiftMaxes {
    exercise: String,
    points: Vec<MaxPoint>,
}

struct MaxPoint {
    /// Where its workout is in [`Training::trained`].
    workout: usize,
    at_ms: i64,
    max: f32,
}

impl<'a> Training<'a> {
    pub fn new(account: &'a Account, now_ms: i64, utc_offset_seconds: i32) -> Self {
        let trained = trained(account);
        let lifts = lift_maxes(account, &trained, now_ms);
        Self {
            account,
            now_ms,
            utc_offset_seconds,
            trained,
            lifts,
        }
    }

    fn week(&self, at_ms: i64) -> i64 {
        week_of(at_ms, self.utc_offset_seconds)
    }

    /// What the leaderboard ranks, and a page's streaks and lifts.
    pub fn stats(&self) -> GymStats {
        let now_ms = self.now_ms;
        let now_week = self.week(now_ms);
        let first_ms = self.trained.first().map(|r| r.workout.started_at_ms);
        // No week before the first workout's can be hit.
        let first_week = first_ms.map_or(now_week + 1, |at| self.week(at));
        let gym_weeks = self.gym_weeks();
        let muscle_weeks = self.muscle_weeks();

        let day = |at_ms: i64| day_of(at_ms, self.utc_offset_seconds);
        let this_month = month_of(day(now_ms));
        let days_this_month: BTreeSet<i64> = self
            .trained
            .iter()
            .map(|r| day(r.workout.started_at_ms))
            .filter(|&d| month_of(d) == this_month)
            .collect();

        let gains = self.gains(now_ms - LOOK_BACK_MS);
        let rests: Vec<f64> = self
            .trained
            .iter()
            .filter(|r| r.workout.started_at_ms > now_ms - LOOK_BACK_MS)
            .filter_map(|r| Rests::of(r).ratio())
            .collect();
        let recent = |hit: &BTreeMap<i64, i64>| {
            (now_week - RECENT_WEEKS + 1..=now_week)
                .map(|w| hit.contains_key(&w))
                .collect()
        };

        GymStats {
            gym_streak_weeks: streak(now_week, first_week, |w| gym_weeks.contains_key(&w)),
            recent_weeks: recent(&gym_weeks),
            muscle_streak_weeks: streak(now_week, first_week, |w| muscle_weeks.contains_key(&w)),
            recent_muscle_weeks: recent(&muscle_weeks),
            gym_days_this_month: days_this_month.len() as i32,
            last_trained_at_ms: self.trained.last().map_or(0, |r| r.workout.started_at_ms),
            first_trained_at_ms: first_ms.unwrap_or(0),
            warming_up: first_ms.is_none_or(|first| now_ms - first < WARMING_UP_MS),
            huger_percent: typical(&gains),
            huger_since_start: first_ms.is_some_and(|first| now_ms - first < SINCE_START_MS),
            lifts: gains
                .into_iter()
                .take(MAIN_LIFTS)
                .map(|(gain, _)| gain)
                .collect(),
            yap_percent: (rests.len() >= YAP_LEAST).then(|| percent(median(rests))),
            ..Default::default()
        }
    }

    /// [`Self::stats`] and the rest of a person's page: their totals and
    /// achievements, `company` being the sessions they shared with each
    /// person they have trained with.
    pub fn page(&self, company: &[&HashSet<String>]) -> GymStats {
        let kcal: f64 = self
            .trained
            .iter()
            .filter(|r| r.workout.ended_at_ms > 0)
            .map(|r| {
                let summary =
                    compute_workout_summary(&r.workout, &r.proposed_sets, &r.completed_sets);
                f64::from(workout_kcal(
                    r.workout.ended_at_ms,
                    summary.duration_ms,
                    &self.account.body_weights,
                ))
            })
            .sum();
        GymStats {
            total_workouts: self.trained.len() as i32,
            total_sets: self.trained.iter().map(|r| working_sets(r)).sum(),
            total_kcal: kcal.round() as i32,
            food: Some(self.account.food()),
            achievements: self.achievements(company),
            ..self.stats()
        }
    }

    /// The weeks with as many workouts as were planned, each with when the
    /// one that made it was.
    fn gym_weeks(&self) -> BTreeMap<i64, i64> {
        let mut workouts_in: BTreeMap<i64, Vec<&WorkoutRecord>> = BTreeMap::new();
        for record in &self.trained {
            workouts_in
                .entry(self.week(record.workout.started_at_ms))
                .or_default()
                .push(record);
        }
        let today = planned_a_week(&self.account.program);
        workouts_in
            .into_iter()
            .filter_map(|(week, records)| {
                // By the programme it was trained under, so planning more
                // days from now on takes no old week away; or by today's
                // if it asks less (an import knows no programme).
                let planned = planned_a_week(&records.last()?.program).min(today);
                let made_it = records.get(planned - 1)?;
                Some((week, made_it.workout.started_at_ms))
            })
            .collect()
    }

    /// The weeks every tracked muscle got its sets, each with when the last
    /// of them did.
    fn muscle_weeks(&self) -> BTreeMap<i64, i64> {
        let program: &Program = &self.account.program;
        let targets: Vec<(&str, f32)> = program
            .muscles
            .iter()
            .filter(|m| m.tracked)
            .map(|m| (m.key.as_str(), program.band(&m.key).0 as f32))
            .collect();
        if targets.is_empty() {
            return BTreeMap::new();
        }
        let mut sets = dated_sets_after(program, &self.account.workouts, i64::MIN);
        sets.sort_by_key(|(at_ms, _, _)| *at_ms);
        let mut done: BTreeMap<i64, FastMap<String, f32>> = BTreeMap::new();
        let mut hit = BTreeMap::new();
        for (at_ms, muscle, credit) in sets {
            let week = self.week(at_ms);
            if hit.contains_key(&week) {
                continue;
            }
            let done = done.entry(week).or_default();
            *done.entry(muscle).or_default() += credit;
            let all = targets
                .iter()
                .all(|(muscle, low)| done.get(*muscle).copied().unwrap_or(0.0) >= *low);
            if all {
                hit.insert(week, at_ms);
            }
        }
        hit
    }

    /// How much huger they got since `from_ms`, as
    /// [`GymStats::huger_percent`] is over the last six months.
    pub fn huger_since(&self, from_ms: i64) -> Option<f32> {
        typical(&self.gains(from_ms))
    }

    /// Each lift done enough since `from_ms` to say how its estimated
    /// one-rep max changed, with how many sessions of it there were since:
    /// from the middle of its last few sessions up to `from_ms` to the
    /// middle of its latest few. A lift first done since goes from its
    /// first few, once it has as many again after them and a while
    /// between: until then a new lift, which mostly climbs as its weight
    /// is found, says nothing. Most done first.
    fn gains(&self, from_ms: i64) -> Vec<(LiftGain, usize)> {
        let program: &Program = &self.account.program;
        let mut gains: Vec<(LiftGain, usize)> = self
            .lifts
            .iter()
            .filter_map(|lift| {
                let split = lift.points.partition_point(|p| p.at_ms <= from_ms);
                let (before, since) = lift.points.split_at(split);
                let from = if before.is_empty() {
                    if since.len() < 2 * GAIN_SESSIONS {
                        return None;
                    }
                    &since[..GAIN_SESSIONS]
                } else {
                    &before[before.len().saturating_sub(GAIN_SESSIONS)..]
                };
                if since.len() < GAIN_SESSIONS {
                    return None;
                }
                let to = &since[since.len() - GAIN_SESSIONS..];
                if before.is_empty() && to[0].at_ms - from[0].at_ms < GAIN_LEAST_MS {
                    return None;
                }
                let (from_max, max) = (middle_max(from), middle_max(to));
                let known = program.exercise(&lift.exercise);
                let gain = LiftGain {
                    exercise: lift.exercise.clone(),
                    name: known.map_or_else(|| lift.exercise.clone(), |e| e.name.clone()),
                    percent: percent(max / from_max),
                    from_max: from_max as f32,
                    max: max as f32,
                    bodyweight: program.is_bodyweight(&lift.exercise),
                    measure: known.map_or(pb::Measure::Unspecified, |e| e.measure.to_proto())
                        as i32,
                    trend: thinned(since),
                };
                Some((gain, since.len()))
            })
            .collect();
        gains.sort_by(|(a, a_sessions), (b, b_sessions)| {
            b_sessions.cmp(a_sessions).then_with(|| a.name.cmp(&b.name))
        });
        gains
    }
}

/// The middle of the maxes at `points`, which isn't empty.
fn middle_max(points: &[MaxPoint]) -> f64 {
    median(points.iter().map(|p| f64::from(p.max)).collect())
}

/// The maxes at `points`, at most [`TREND_POINTS`] of them, evenly spread
/// and the last always there: a line a few dozen pixels wide.
fn thinned(points: &[MaxPoint]) -> Vec<f32> {
    let step = points.len().div_ceil(TREND_POINTS).max(1);
    let mut trend: Vec<f32> = points.iter().rev().step_by(step).map(|p| p.max).collect();
    trend.reverse();
    trend
}

/// Every lift's estimated max (the programme's, as its walk has it after
/// each session) by the workouts of `trained`.
fn lift_maxes(account: &Account, trained: &[&WorkoutRecord], now_ms: i64) -> Vec<LiftMaxes> {
    let planner = Planner::new(account, now_ms);
    let place: FastMap<&str, usize> = trained
        .iter()
        .enumerate()
        .map(|(i, r)| (r.workout.id.as_str(), i))
        .collect();
    account
        .exercises_used()
        .into_iter()
        .map(|exercise| {
            let mut points: Vec<MaxPoint> = planner
                .walk(&exercise)
                .points
                .iter()
                .filter(|(_, max)| max.is_finite() && *max > 0.0)
                .filter_map(|(id, max)| {
                    let workout = *place.get(id.as_str())?;
                    Some(MaxPoint {
                        workout,
                        at_ms: trained[workout].workout.started_at_ms,
                        max: *max,
                    })
                })
                .collect();
            points.sort_by_key(|p| p.workout);
            LiftMaxes { exercise, points }
        })
        .collect()
}

/// The working sets done in `record`.
fn working_sets(record: &WorkoutRecord) -> i32 {
    let done = done_set_ids(&record.completed_sets);
    record
        .proposed_sets
        .iter()
        .filter(|s| s.is_working() && done.contains(&s.id))
        .count() as i32
}

/// The workout `account` is doing at `now_ms`: the one under way, as long
/// as it started, or had something done, within the last `SHOWN_FOR_MS`
/// (one walked away from and left open is not being done).
pub fn training_now(account: &Account, now_ms: i64) -> Option<&Workout> {
    let record = account.active_workout()?;
    let workout = &record.workout;
    if workout.ended_at_ms > 0 {
        return None;
    }
    let last = record
        .completed_sets
        .iter()
        .map(|c| c.ended_at_ms)
        .chain([workout.started_at_ms, workout.lifting_started_at_ms])
        .max()
        .unwrap_or(0);
    (now_ms - last <= SHOWN_FOR_MS).then_some(workout)
}

/// The account's workouts with a set done in them, by when they started.
fn trained(account: &Account) -> Vec<&WorkoutRecord> {
    let mut trained: Vec<&WorkoutRecord> = account
        .workouts
        .iter()
        .map(|r| &**r)
        .filter(|r| r.completed_sets.iter().any(|c| c.ended_at_ms > 0))
        .collect();
    trained.sort_by_key(|r| r.workout.started_at_ms);
    trained
}

/// The workouts a week `program` plans: its days by `schedule`, otherwise
/// as many as its rest between workouts lets into a week (two days' rest:
/// three a week).
fn planned_a_week(program: &Program) -> usize {
    if program.next == Next::Schedule && !program.schedule.is_empty() {
        return program.schedule.len();
    }
    (7 * 24 / program.rest_hours.max(1)).clamp(1, 7) as usize
}

/// Weeks in a row up to `now_week` that were `hit`, none before
/// `first_week`. This week counts once it is hit; until then the streak
/// runs to last week, as the week isn't over.
fn streak(now_week: i64, first_week: i64, hit: impl Fn(i64) -> bool) -> i32 {
    let mut week = if hit(now_week) {
        now_week
    } else {
        now_week - 1
    };
    let mut weeks = 0;
    while week >= first_week && hit(week) {
        weeks += 1;
        week -= 1;
    }
    weeks
}

/// The middle of the gains' percentages, so one odd lift doesn't carry the
/// rest; None without any.
fn typical(gains: &[(LiftGain, usize)]) -> Option<f32> {
    (!gains.is_empty())
        .then(|| median(gains.iter().map(|(g, _)| f64::from(g.percent)).collect()) as f32)
}

/// A workout's rests: from each set done to the next one's start, where
/// the set had a rest prescribed.
#[derive(Clone, Copy, Default)]
struct Rests {
    count: i64,
    rested_ms: i64,
    prescribed_ms: i64,
    /// What each ran over by, in all; one cut short takes none back.
    over_ms: i64,
}

impl Rests {
    fn of(record: &WorkoutRecord) -> Self {
        let mut done: Vec<_> = record
            .completed_sets
            .iter()
            .filter(|c| c.ended_at_ms > 0)
            .collect();
        done.sort_by_key(|c| c.ended_at_ms);
        let mut rests = Self::default();
        for pair in done.windows(2) {
            let (set, next) = (pair[0], pair[1]);
            let given = set.rest_until_ms - set.ended_at_ms;
            if given <= 0 {
                continue;
            }
            // The next set began at its start, or its end if never started.
            let began = if next.started_at_ms > 0 {
                next.started_at_ms
            } else {
                next.ended_at_ms
            };
            let rested = (began - set.ended_at_ms).max(0);
            rests.count += 1;
            rests.rested_ms += rested;
            rests.prescribed_ms += given;
            rests.over_ms += (rested - given).max(0);
        }
        rests
    }

    /// How long they ran against what was prescribed; None without any.
    fn ratio(self) -> Option<f64> {
        (self.prescribed_ms > 0).then(|| self.rested_ms as f64 / self.prescribed_ms as f64)
    }
}

/// The middle of `values`, or between the two middles; `values` isn't
/// empty.
fn median(mut values: Vec<f64>) -> f64 {
    values.sort_by(f64::total_cmp);
    let mid = values.len() / 2;
    if values.len().is_multiple_of(2) {
        (values[mid - 1] + values[mid]) / 2.0
    } else {
        values[mid]
    }
}

/// A ratio as the percent it is over (or under) one.
fn percent(ratio: f64) -> f32 {
    ((ratio - 1.0) * 100.0) as f32
}

/// The day `at_ms` is on, `utc_offset_seconds` east of UTC, counted from
/// 1970-01-01.
fn day_of(at_ms: i64, utc_offset_seconds: i32) -> i64 {
    at_ms
        .saturating_add(i64::from(utc_offset_seconds) * 1000)
        .div_euclid(DAY_MS)
}

/// The year and month of a day counted from 1970-01-01 (Howard Hinnant's
/// civil-from-days).
fn month_of(day: i64) -> (i64, i64) {
    let z = day + 719_468;
    let era = z.div_euclid(146_097);
    let doe = z.rem_euclid(146_097);
    let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let month = if mp < 10 { mp + 3 } else { mp - 9 };
    (yoe + era * 400 + i64::from(month <= 2), month)
}

/// The month and the day of it, of a day counted from 1970-01-01.
fn month_and_day(day: i64) -> (i64, i64) {
    let (_, month) = month_of(day);
    let into = (0..31)
        .take_while(|back| month_of(day - back).1 == month)
        .count();
    (month, into as i64)
}

#[cfg(test)]
mod tests;
