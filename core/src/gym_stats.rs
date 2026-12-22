//! A person's training in a few numbers, for their gym bros' pages and the
//! leaderboard: streaks, days trained, how much huger they got and how
//! long they yap. Every number is against the person's own past, and none
//! is a weight: the stats hold counts, times and percentages only.
//!
//! Weeks are calendar weeks, Monday first, and months calendar months, on
//! the clock of whoever asks (`utc_offset_seconds`), so everyone on one
//! leaderboard is counted by the same weeks. A workout counts once it has a
//! set done; one thrown away is gone from the account and counts for
//! nothing.

use std::collections::{BTreeMap, BTreeSet};

use crate::account::Account;
use crate::collections::FastMap;
use crate::history::WorkoutRecord;
use crate::pb::{GymStats, LiftGain, TogetherStats, Workout};
use crate::phase::week_of;
use crate::plan::{Planner, DAY_MS};
use crate::program::{Next, Program};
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
/// The lifts a person's page shows each one's gain of.
const MAIN_LIFTS: usize = 5;

/// `account`'s stats at `now_ms`, its weeks and months on the clock
/// `utc_offset_seconds` east of UTC.
pub fn gym_stats(account: &Account, now_ms: i64, utc_offset_seconds: i32) -> GymStats {
    let program: &Program = &account.program;
    let trained = trained(account);
    let week = |at_ms: i64| week_of(at_ms, utc_offset_seconds);
    let now_week = week(now_ms);
    let first_ms = trained.first().map(|r| r.workout.started_at_ms);
    // No week before the first workout's can be hit.
    let first_week = first_ms.map_or(now_week + 1, week);

    let mut workouts_in: BTreeMap<i64, usize> = BTreeMap::new();
    for record in &trained {
        *workouts_in
            .entry(week(record.workout.started_at_ms))
            .or_default() += 1;
    }
    let planned = planned_a_week(program);
    let gym_week = |w: i64| workouts_in.get(&w).is_some_and(|&n| n >= planned);

    let mut sets_in: BTreeMap<i64, BTreeMap<String, f32>> = BTreeMap::new();
    for (at_ms, muscle, credit) in dated_sets_after(program, &account.workouts, i64::MIN) {
        *sets_in
            .entry(week(at_ms))
            .or_default()
            .entry(muscle)
            .or_default() += credit;
    }
    let targets: Vec<(&str, f32)> = program
        .muscles
        .iter()
        .filter(|m| m.tracked)
        .map(|m| (m.key.as_str(), program.band(&m.key).0 as f32))
        .collect();
    let muscle_week = |w: i64| {
        let Some(sets) = sets_in.get(&w) else {
            return false;
        };
        !targets.is_empty()
            && targets
                .iter()
                .all(|(muscle, low)| sets.get(*muscle).copied().unwrap_or(0.0) >= *low)
    };

    let day = |at_ms: i64| day_of(at_ms, utc_offset_seconds);
    let this_month = month_of(day(now_ms));
    let days_this_month: BTreeSet<i64> = trained
        .iter()
        .map(|r| day(r.workout.started_at_ms))
        .filter(|&d| month_of(d) == this_month)
        .collect();

    let since_start = first_ms.is_some_and(|first| now_ms - first < SINCE_START_MS);
    let gains = gains(account, now_ms - LOOK_BACK_MS, now_ms);
    let rests: Vec<f64> = trained
        .iter()
        .filter(|r| r.workout.started_at_ms > now_ms - LOOK_BACK_MS)
        .filter_map(|r| rest_over_prescribed(r))
        .collect();

    GymStats {
        gym_streak_weeks: streak(now_week, first_week, gym_week),
        recent_weeks: (now_week - RECENT_WEEKS + 1..=now_week)
            .map(gym_week)
            .collect(),
        muscle_streak_weeks: streak(now_week, first_week, muscle_week),
        gym_days_this_month: days_this_month.len() as i32,
        last_trained_at_ms: trained
            .iter()
            .map(|r| r.workout.started_at_ms)
            .max()
            .unwrap_or(0),
        first_trained_at_ms: first_ms.unwrap_or(0),
        warming_up: first_ms.is_none_or(|first| now_ms - first < WARMING_UP_MS),
        huger_percent: average(&gains),
        huger_since_start: since_start,
        lifts: gains
            .into_iter()
            .take(MAIN_LIFTS)
            .map(|(gain, _)| gain)
            .collect(),
        yap_percent: (rests.len() >= YAP_LEAST).then(|| percent(median(rests))),
    }
}

/// `account`'s training with one gym bro at `now_ms`: its workouts that
/// were `with` them, against the rest. What the gym bro got huger since
/// and when they first trained together are theirs and the server's to
/// add ([`huger_since`]).
pub fn together_stats(
    account: &Account,
    with: impl Fn(&Workout) -> bool,
    now_ms: i64,
    utc_offset_seconds: i32,
) -> TogetherStats {
    let week = |at_ms: i64| week_of(at_ms, utc_offset_seconds);
    let (together, apart): (Vec<&WorkoutRecord>, Vec<&WorkoutRecord>) =
        trained(account).into_iter().partition(|r| with(&r.workout));
    let weeks: BTreeSet<i64> = together
        .iter()
        .map(|r| week(r.workout.started_at_ms))
        .collect();
    let first_week = weeks.first().copied().unwrap_or(i64::MAX);
    let rests = |records: &[&WorkoutRecord]| -> Vec<f64> {
        records
            .iter()
            .filter_map(|r| rest_over_prescribed(r))
            .collect()
    };
    let (with_them, without) = (rests(&together), rests(&apart));
    let yap = (with_them.len() >= YAP_LEAST && without.len() >= YAP_LEAST).then(|| {
        let alone = median(without);
        if alone > 0.0 {
            percent(median(with_them) / alone)
        } else {
            0.0
        }
    });
    TogetherStats {
        // As History lists them, which the count opens: not one under way.
        workouts: together
            .iter()
            .filter(|r| r.workout.ended_at_ms > 0)
            .count() as i32,
        streak_weeks: streak(week(now_ms), first_week, |w| weeks.contains(&w)),
        yap_percent: yap,
        huger_percent: None,
        first_at_ms: 0,
    }
}

/// How much huger `account` got since `from_ms`, as [`GymStats::huger_percent`]
/// is over the last six months.
pub fn huger_since(account: &Account, from_ms: i64, now_ms: i64) -> Option<f32> {
    average(&gains(account, from_ms, now_ms))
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

/// Each lift done since `from_ms` whose estimated one-rep max (the
/// programme's, as its walk has it after each session) is known at both
/// ends, with how many sessions of it there were since: from where it
/// stood at `from_ms` (or, first done since, its first) to its latest.
/// Most done first.
fn gains(account: &Account, from_ms: i64, now_ms: i64) -> Vec<(LiftGain, usize)> {
    let planner = Planner::new(account, now_ms);
    let started: FastMap<&str, i64> = account
        .workouts
        .iter()
        .map(|r| (r.workout.id.as_str(), r.workout.started_at_ms))
        .collect();
    let mut gains = Vec::new();
    for exercise in account.exercises_used() {
        let mut maxes: Vec<(i64, f32)> = planner
            .walk(&exercise)
            .points
            .iter()
            .filter(|(_, max)| max.is_finite() && *max > 0.0)
            .filter_map(|(id, max)| Some((*started.get(id.as_str())?, *max)))
            .collect();
        maxes.sort_by_key(|(at_ms, _)| *at_ms);
        let Some(&(last_at, last)) = maxes.last() else {
            continue;
        };
        if last_at <= from_ms {
            continue;
        }
        let from = maxes
            .iter()
            .rposition(|(at_ms, _)| *at_ms <= from_ms)
            .unwrap_or(0);
        if from == maxes.len() - 1 {
            continue;
        }
        let sessions = maxes.iter().filter(|(at_ms, _)| *at_ms > from_ms).count();
        let name = account
            .program
            .exercise(&exercise)
            .map_or_else(|| exercise.clone(), |e| e.name.clone());
        gains.push((
            LiftGain {
                percent: percent(f64::from(last) / f64::from(maxes[from].1)),
                exercise,
                name,
            },
            sessions,
        ));
    }
    gains.sort_by(|(a, a_sessions), (b, b_sessions)| {
        b_sessions.cmp(a_sessions).then_with(|| a.name.cmp(&b.name))
    });
    gains
}

/// The gains' percentages averaged; None without any.
fn average(gains: &[(LiftGain, usize)]) -> Option<f32> {
    (!gains.is_empty())
        .then(|| gains.iter().map(|(g, _)| g.percent).sum::<f32>() / gains.len() as f32)
}

/// How long a workout's rests ran against what they were prescribed: the
/// time from each set done to the next one's start, over its rest. None
/// when no set had a rest with another after it.
fn rest_over_prescribed(record: &WorkoutRecord) -> Option<f64> {
    let mut done: Vec<_> = record
        .completed_sets
        .iter()
        .filter(|c| c.ended_at_ms > 0)
        .collect();
    done.sort_by_key(|c| c.ended_at_ms);
    let (mut rested, mut prescribed) = (0_i64, 0_i64);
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
        rested += (began - set.ended_at_ms).max(0);
        prescribed += given;
    }
    (prescribed > 0).then(|| rested as f64 / prescribed as f64)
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

#[cfg(test)]
mod tests;
