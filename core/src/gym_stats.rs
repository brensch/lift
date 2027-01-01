//! A person's training in a few numbers, for their gym bros' pages and the
//! leaderboard: streaks, days trained, how much huger they got and how
//! long they yap, what two people do with each other there
//! (`together`), what they earned (`achievements`) and how a year of it
//! went (`year`). What is ranked is
//! against the person's own past, never one person's weights to another's.
//!
//! Weeks are calendar weeks, Monday first, and months calendar months, on
//! the clock of whoever asks (`utc_offset_seconds`), so everyone on one
//! leaderboard is counted by the same weeks. A workout counts once it has a
//! set done; one thrown away is gone from the account and counts for
//! nothing.

mod achievements;
mod together;
mod year;

pub use achievements::Known;

use std::collections::{BTreeMap, BTreeSet, HashSet};
use std::sync::Arc;

use crate::account::Account;
use crate::collections::FastMap;
use crate::history::{done_set_ids, WorkoutRecord};
use crate::muscles::percent_done;
use crate::pb::{self, GymStats, LiftGain, Workout};
use crate::phase::week_of;
use crate::plan::{Planner, DAY_MS};
use crate::program::catalogue::standard_groups;
use crate::program::{Measure, Next, Program, ProgramRef};
use crate::progress::{compute_workout_summary, workout_kcal};
use crate::session::SHOWN_FOR_MS;
use crate::volume::dated_sets_after;

/// The weeks the gym streak's row shows, this one included.
const RECENT_WEEKS: i64 = 10;
/// How far back "huger" and the yap factor look: six months.
const LOOK_BACK_MS: i64 = 182 * DAY_MS;
/// Someone who started under this long ago isn't ranked yet.
const WARMING_UP_MS: i64 = 4 * 7 * DAY_MS;
/// The fewest workouts a yap factor is worked out from (each side's, for
/// one with a gym bro against one without).
const YAP_LEAST: usize = 3;
/// The sessions each end of a lift's gain is the middle of: one light day,
/// or one set typed wrong, moves neither.
const GAIN_SESSIONS: usize = 3;
/// A gap this long between two sets isn't a rest: they walked away, or
/// ticked the set off later.
const LEFT_MS: i64 = 60 * 60 * 1000;
/// The least time between a new lift's two ends.
const GAIN_LEAST_MS: i64 = 14 * DAY_MS;
/// The most points a lift's trend has.
const TREND_POINTS: usize = 24;
/// The lifts a person's page shows each one's gain of.
const MAIN_LIFTS: usize = 5;

/// What someone shared with one person they trained with: the sessions, and
/// their own workouts in them (a workout may not know its session).
#[derive(Clone, Debug, Default)]
pub struct Shared {
    pub sessions: HashSet<String>,
    pub workouts: HashSet<String>,
}

impl Shared {
    /// Whether `workout` was one of theirs together.
    pub fn includes(&self, workout: &Workout) -> bool {
        self.workouts.contains(&workout.id) || self.sessions.contains(&workout.session_id)
    }
}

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
    /// The weeks with as many workouts as were planned, each with when the
    /// one that made it was.
    gym_weeks: BTreeMap<i64, i64>,
    /// The weeks every tracked muscle got its sets, each with when the last
    /// of them did.
    muscle_weeks: BTreeMap<i64, i64>,
}

/// The estimated max each session of a lift showed, oldest first.
struct LiftMaxes {
    exercise: String,
    /// It has a weight: its max is one, not a count of reps or seconds.
    weighed: bool,
    points: Vec<MaxPoint>,
}

#[derive(Clone)]
struct MaxPoint {
    /// Where its workout is in [`Training::trained`].
    workout: usize,
    at_ms: i64,
    max: f32,
}

impl<'a> Training<'a> {
    pub fn new(account: &'a Account, now_ms: i64, utc_offset_seconds: i32) -> Self {
        let trained = trained(account);
        let week = |at_ms: i64| week_of(at_ms, utc_offset_seconds);
        Self {
            account,
            now_ms,
            utc_offset_seconds,
            lifts: lift_maxes(account, &trained, now_ms),
            gym_weeks: gym_weeks(account, &trained, week),
            muscle_weeks: muscle_weeks(account, &trained, week),
            trained,
        }
    }

    fn week(&self, at_ms: i64) -> i64 {
        week_of(at_ms, self.utc_offset_seconds)
    }

    fn first_ms(&self) -> Option<i64> {
        self.trained.first().map(|r| r.workout.started_at_ms)
    }

    /// What the leaderboard ranks.
    pub fn stats(&self) -> GymStats {
        self.ranked(&self.gains())
    }

    fn ranked(&self, gains: &[Gain]) -> GymStats {
        let now_ms = self.now_ms;
        let first_ms = self.first_ms();
        let rests: Vec<f64> = self
            .trained
            .iter()
            .filter(|r| r.workout.started_at_ms > now_ms - LOOK_BACK_MS)
            .filter_map(|r| Rests::of(r).ratio())
            .collect();
        GymStats {
            gym_streak_weeks: self.streak(&self.gym_weeks),
            muscle_streak_weeks: self.streak(&self.muscle_weeks),
            huger_percent: typical(gains),
            yap_percent: (rests.len() >= YAP_LEAST).then(|| percent(median(rests))),
            warming_up: first_ms.is_none_or(|first| now_ms - first < WARMING_UP_MS),
            ..Default::default()
        }
    }

    /// [`Self::stats`] and the rest of a person's page, `known` being what
    /// the server knows of them.
    pub fn page(&self, known: &Known) -> GymStats {
        let day = |at_ms: i64| day_of(at_ms, self.utc_offset_seconds);
        let this_month = month_of(day(self.now_ms));
        let days_this_month: BTreeSet<i64> = self
            .trained
            .iter()
            .map(|r| day(r.workout.started_at_ms))
            .filter(|&d| month_of(d) == this_month)
            .collect();
        let now_week = self.week(self.now_ms);
        let recent = |hit: &BTreeMap<i64, i64>| {
            (now_week - RECENT_WEEKS + 1..=now_week)
                .map(|w| hit.contains_key(&w))
                .collect()
        };
        let (mut kcal, mut total_ms) = (0.0, 0);
        let (mut lifting_ms, mut resting_ms, mut yapping_ms) = (0, 0, 0);
        for r in self.trained.iter().filter(|r| r.workout.ended_at_ms > 0) {
            let w = &r.workout;
            let lasted = w.ended_at_ms - w.started_at_ms;
            kcal += f64::from(workout_kcal(
                w.ended_at_ms,
                lasted,
                &self.account.body_weights,
            ));
            let took = compute_workout_summary(w, &r.proposed_sets, &r.completed_sets);
            total_ms += took.duration_ms;
            lifting_ms += took.lifting_ms;
            resting_ms += took.resting_ms;
            yapping_ms += took.yapping_ms;
        }
        let gains = self.gains();
        GymStats {
            first_trained_at_ms: self.first_ms().unwrap_or(0),
            huger_since_start: self
                .first_ms()
                .is_some_and(|first| self.now_ms - first < LOOK_BACK_MS),
            total_workouts: self.trained.len() as i32,
            total_sets: self.trained.iter().map(|r| working_sets(r)).sum(),
            total_kcal: kcal.round() as i32,
            lifting_ms,
            resting_ms,
            yapping_ms,
            total_ms,
            food: Some(self.account.food()),
            gym_days_this_month: days_this_month.len() as i32,
            recent_weeks: recent(&self.gym_weeks),
            recent_muscle_weeks: recent(&self.muscle_weeks),
            achievements: self.achievements(known),
            lifts: gains
                .iter()
                .take(MAIN_LIFTS)
                .map(|g| g.gain.clone())
                .collect(),
            ..self.ranked(&gains)
        }
    }

    /// Weeks in a row that were `hit`, up to this one. This week counts
    /// once it is hit; until then the streak runs to last week, as the week
    /// isn't over.
    fn streak(&self, hit: &BTreeMap<i64, i64>) -> i32 {
        let now_week = self.week(self.now_ms);
        let last = if hit.contains_key(&now_week) {
            now_week
        } else {
            now_week - 1
        };
        (0..).take_while(|n| hit.contains_key(&(last - n))).count() as i32
    }

    /// Each lift done enough to say how its estimated one-rep max changed
    /// over the last six months: from the middle of its last few sessions
    /// before them to the middle of its latest few. A lift with fewer
    /// before goes from its first few ever, once it has as many again and a
    /// while between: until then a new lift, which mostly climbs as its
    /// weight is found, says nothing. Most done first.
    fn gains(&self) -> Vec<Gain> {
        let program: &Program = &self.account.program;
        let from_ms = self.now_ms - LOOK_BACK_MS;
        let mut gains: Vec<Gain> = self
            .lifts
            .iter()
            .filter_map(|lift| {
                let points = &lift.points;
                let before = points.partition_point(|p| p.at_ms <= from_ms);
                let start = before.max(GAIN_SESSIONS);
                if points.len() < start + GAIN_SESSIONS {
                    return None;
                }
                let from = &points[start - GAIN_SESSIONS..start];
                let to = &points[points.len() - GAIN_SESSIONS..];
                if to[0].at_ms - from[0].at_ms < GAIN_LEAST_MS {
                    return None;
                }
                let (from_max, max) = (middle_max(from), middle_max(to));
                let known = program.exercise(&lift.exercise);
                Some(Gain {
                    weighed: lift.weighed,
                    sessions: points.len() - before,
                    gain: LiftGain {
                        exercise: lift.exercise.clone(),
                        name: known.map_or_else(|| lift.exercise.clone(), |e| e.name.clone()),
                        percent: percent(max / from_max),
                        from_max: from_max as f32,
                        max: max as f32,
                        bodyweight: program.is_bodyweight(&lift.exercise),
                        measure: known.map_or(pb::Measure::Unspecified, |e| e.measure.to_proto())
                            as i32,
                        trend: thinned(&points[start - GAIN_SESSIONS..]),
                    },
                })
            })
            .collect();
        gains.sort_by(|a, b| {
            b.sessions
                .cmp(&a.sessions)
                .then_with(|| a.gain.name.cmp(&b.gain.name))
        });
        gains
    }
}

/// How one lift changed.
struct Gain {
    gain: LiftGain,
    weighed: bool,
    /// How many sessions of it there were since.
    sessions: usize,
}

/// [`Training::gym_weeks`].
fn gym_weeks(
    account: &Account,
    trained: &[&WorkoutRecord],
    week: impl Fn(i64) -> i64,
) -> BTreeMap<i64, i64> {
    let mut workouts_in: BTreeMap<i64, Vec<&WorkoutRecord>> = BTreeMap::new();
    for record in trained {
        workouts_in
            .entry(week(record.workout.started_at_ms))
            .or_default()
            .push(record);
    }
    let today = planned_a_week(&account.program);
    workouts_in
        .into_iter()
        .filter_map(|(week, records)| {
            // By the programme it was trained under, so planning more days
            // from now on takes no old week away; or by today's if it asks
            // less (an import knows no programme).
            let planned = planned_a_week(&records.last()?.program).min(today);
            let made_it = records.get(planned - 1)?;
            Some((week, made_it.workout.started_at_ms))
        })
        .collect()
}

/// [`Training::muscle_weeks`]: by the programme each week was trained
/// under, or today's, whichever it met, as [`gym_weeks`].
fn muscle_weeks(
    account: &Account,
    trained: &[&WorkoutRecord],
    week: impl Fn(i64) -> i64,
) -> BTreeMap<i64, i64> {
    if !account.program.small() {
        return group_weeks(account, &account.program, trained, &week);
    }
    // A week met the way it was counted then still is, so nobody loses a
    // streak or what they earned by one.
    let builtin = Program::builtin_before();
    let before = account.program_before.as_ref().unwrap_or(&builtin);
    let mut hit = group_weeks(account, before, trained, &week);
    let until = account.small_since_ms.saturating_add(COUNTED_BOTH_WAYS_MS);
    hit.retain(|_, at_ms| *at_ms < until);
    for (week, at_ms) in small_muscle_weeks(account, &week) {
        hit.entry(week)
            .and_modify(|at| *at = at_ms.min(*at))
            .or_insert(at_ms);
    }
    hit
}

/// How much of a standard group's week, in percent, makes it met, for the streak and what
/// is earned by it alone: every screen shows the completion itself. Under
/// all of it, because an average over a group's muscles says less of the same
/// training than counting its best-trained muscle did: at three quarters, a
/// group the app's own plans met before is still met, but for the one they
/// give no work of its own (`docs/architecture/muscles.md`).
pub const WEEK_MET: i32 = 75;

/// Whether a group this complete has met its week: by the number they see
/// ([`percent_done`]), so nobody reads 75% of a week that isn't met.
pub fn week_met(completion: f32) -> bool {
    percent_done(completion) >= WEEK_MET
}

/// For how long after an account begins to count by small muscles a week of
/// its also counts if it met its programme's groups as they were counted
/// before: eight weeks, so a streak has weeks of the new count in it by the
/// time the old one goes.
pub const COUNTED_BOTH_WAYS_MS: i64 = 56 * 86_400_000;

/// A standard group on Home that the streak doesn't ask for: only its largest
/// muscle works in squats, lunges and hinges, which never take it past 56%,
/// so asking would make inner thigh work a condition of every streak.
const NOT_FOR_STREAK: &str = "adductors";

/// Whether a week of `sets` (by muscle) met every group the streak asks for.
fn met_by(sets: &BTreeMap<String, f32>) -> bool {
    let standard = Program::builtin_small();
    let mut asked = standard_groups()
        .iter()
        .filter(|g| g.on_home && g.id != NOT_FOR_STREAK);
    asked.all(|g| week_met(g.completion(&standard, sets)))
}

/// The weeks each standard group that starts on Home, but for
/// [`NOT_FOR_STREAK`], was at least [`WEEK_MET`] complete, at the standard
/// target, each with when the last of
/// them was. Whatever the person makes of their own groups: a streak is the
/// same thing for everyone.
fn small_muscle_weeks(account: &Account, week: impl Fn(i64) -> i64) -> BTreeMap<i64, i64> {
    let program = &account.program;
    let mut weeks: BTreeMap<i64, Vec<(i64, String, f32)>> = BTreeMap::new();
    for set in dated_sets_after(program, &account.workouts, i64::MIN) {
        weeks.entry(week(set.0)).or_default().push(set);
    }
    let sum = |sets: &[(i64, String, f32)]| {
        let mut out: BTreeMap<String, f32> = BTreeMap::new();
        for (_, muscle, credit) in sets {
            *out.entry(muscle.clone()).or_default() += credit;
        }
        out
    };
    weeks
        .into_iter()
        .filter_map(|(week, mut sets)| {
            if !met_by(&sum(&sets)) {
                return None;
            }
            sets.sort_by_key(|(at_ms, _, _)| *at_ms);
            // More sets never undo it: the first that meets it is found by
            // halves.
            let (mut short, mut enough) = (0, sets.len());
            while short + 1 < enough {
                let half = usize::midpoint(short, enough);
                if met_by(&sum(&sets[..half])) {
                    enough = half;
                } else {
                    short = half;
                }
            }
            Some((week, sets[enough - 1].0))
        })
        .collect()
}

/// The weeks each muscle group a programme tracks got its sets, counted by
/// groups: how it was before small muscles.
fn group_weeks(
    account: &Account,
    today: &ProgramRef,
    trained: &[&WorkoutRecord],
    week: impl Fn(i64) -> i64,
) -> BTreeMap<i64, i64> {
    let mut under: BTreeMap<i64, &ProgramRef> = BTreeMap::new();
    for record in trained {
        under.insert(week(record.workout.started_at_ms), &record.program);
    }
    // Each programme's targets, worked out once.
    let mut targets: FastMap<*const Program, Vec<(&str, f32)>> = FastMap::default();
    for program in under.values().copied().chain([today]) {
        targets
            .entry(Arc::as_ptr(&program.0))
            .or_insert_with(|| muscle_targets(program));
    }
    let mut sets = dated_sets_after(today, &account.workouts, i64::MIN);
    sets.sort_by_key(|(at_ms, _, _)| *at_ms);
    let mut done: BTreeMap<i64, FastMap<String, f32>> = BTreeMap::new();
    let mut hit = BTreeMap::new();
    for (at_ms, muscle, credit) in sets {
        let week = week(at_ms);
        if hit.contains_key(&week) {
            continue;
        }
        let done = done.entry(week).or_default();
        *done.entry(muscle).or_default() += credit;
        let met = |program: &ProgramRef| {
            let targets = &targets[&Arc::as_ptr(&program.0)];
            !targets.is_empty()
                && targets
                    .iter()
                    .all(|(muscle, low)| done.get(*muscle).copied().unwrap_or(0.0) >= *low)
        };
        if met(today) || under.get(&week).is_some_and(|then| met(then)) {
            hit.insert(week, at_ms);
        }
    }
    hit
}

/// The muscles `program` tracks, each with the low end of its week's sets.
fn muscle_targets(program: &Program) -> Vec<(&str, f32)> {
    program
        .muscles
        .iter()
        .filter(|m| m.tracked)
        .map(|m| (m.key.as_str(), program.band(&m.key).0 as f32))
        .collect()
}

/// The middle of the maxes at `points`, which isn't empty.
fn middle_max(points: &[MaxPoint]) -> f64 {
    median(points.iter().map(|p| f64::from(p.max)).collect())
}

/// The maxes at `points`, as few as a line a few dozen pixels wide needs.
fn thinned(points: &[MaxPoint]) -> Vec<f32> {
    thinned_by(points, TREND_POINTS, |p| p.max)
}

/// What `of` says of `points`, at most `most` of them, evenly spread and
/// the last always there.
fn thinned_by<P, T>(points: &[P], most: usize, of: impl Fn(&P) -> T) -> Vec<T> {
    let step = points.len().div_ceil(most).max(1);
    let mut trend: Vec<T> = points.iter().rev().step_by(step).map(of).collect();
    trend.reverse();
    trend
}

/// The estimated max each session of every lift showed, by the workouts of
/// `trained`. A bodyweight lift done with weight added is left out: its
/// reps alone say nothing.
fn lift_maxes(account: &Account, trained: &[&WorkoutRecord], now_ms: i64) -> Vec<LiftMaxes> {
    let planner = Planner::new(account, now_ms);
    let place: FastMap<&str, usize> = trained
        .iter()
        .enumerate()
        .map(|(i, r)| (r.workout.id.as_str(), i))
        .collect();
    let program: &Program = &account.program;
    let loaded: HashSet<&str> = trained
        .iter()
        .flat_map(|r| &r.proposed_sets)
        .filter(|s| s.target_weight > 0.0)
        .map(|s| s.exercise.as_str())
        .collect();
    account
        .exercises_used()
        .into_iter()
        .filter(|e| !(program.is_bodyweight(e) && loaded.contains(e.as_str())))
        .map(|exercise| {
            let mut points: Vec<MaxPoint> = planner
                .walk(&exercise)
                .shown
                .iter()
                .filter(|(_, max)| max.is_finite() && *max > 0.0)
                .filter_map(|(id, max)| {
                    let workout = *place.get(id)?;
                    Some(MaxPoint {
                        workout,
                        at_ms: trained[workout].workout.started_at_ms,
                        max: *max,
                    })
                })
                .collect();
            points.sort_by_key(|p| p.workout);
            LiftMaxes {
                weighed: !program.is_bodyweight(&exercise)
                    && program
                        .exercise(&exercise)
                        .is_none_or(|e| e.measure == Measure::Reps),
                exercise,
                points,
            }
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

/// The middle of the gains of the lifts with a weight, so one odd lift
/// doesn't carry the rest; None without any.
fn typical(gains: &[Gain]) -> Option<f32> {
    let percents: Vec<f64> = gains
        .iter()
        .filter(|g| g.weighed)
        .map(|g| f64::from(g.gain.percent))
        .collect();
    (!percents.is_empty()).then(|| median(percents) as f32)
}

/// Whether `record` was planned here: a workout brought in from another
/// app's file has no rests of its own, and only the reps that were done.
fn planned_here(record: &WorkoutRecord) -> bool {
    record.proposed_sets.iter().any(|s| s.rest_seconds > 0)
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
        let mut rests = Self::default();
        for (rested, given) in Self::each(record) {
            rests.count += 1;
            rests.rested_ms += rested;
            rests.prescribed_ms += given;
            rests.over_ms += (rested - given).max(0);
        }
        rests
    }

    /// What each rest in `record` ran over by.
    fn over(record: &WorkoutRecord) -> impl Iterator<Item = i64> {
        let each = Self::each(record).into_iter();
        each.map(|(rested, given)| (rested - given).max(0))
    }

    /// How long each rest in `record` ran, and was prescribed.
    fn each(record: &WorkoutRecord) -> Vec<(i64, i64)> {
        if !planned_here(record) {
            return vec![];
        }
        let mut done: Vec<_> = record
            .completed_sets
            .iter()
            .filter(|c| c.ended_at_ms > 0)
            .collect();
        done.sort_by_key(|c| c.ended_at_ms);
        done.windows(2)
            .filter_map(|pair| {
                let (set, next) = (pair[0], pair[1]);
                let given = set.rest_until_ms - set.ended_at_ms;
                // The next set began at its start, or its end if never started.
                let began = if next.started_at_ms > 0 {
                    next.started_at_ms
                } else {
                    next.ended_at_ms
                };
                let rested = (began - set.ended_at_ms).max(0);
                (given > 0 && rested < LEFT_MS).then_some((rested, given))
            })
            .collect()
    }

    /// How long they ran against what was prescribed; None without any.
    fn ratio(self) -> Option<f64> {
        (self.prescribed_ms > 0).then_some(self.rested_ms as f64 / self.prescribed_ms as f64)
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
