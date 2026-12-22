//! What a person earned by training, each a weight plate on their page.
//! Nothing is stored: each is worked out of the training itself, so
//! everyone has the ones they earned before there were any, and a workout
//! thrown away takes what it earned with it. Weeks and hours are on the
//! clock of whoever asks, as every stat's are.

use std::collections::BTreeMap;

use super::{day_of, middle_max, month_and_day, working_sets, Rests, Shared, Training};
use super::{GAIN_LEAST_MS, GAIN_SESSIONS};
use crate::collections::FastMap;
use crate::history::done_set_ids;
use crate::pb::Achievement;
use crate::plan::DAY_MS;

/// Whether they can be earned yet. Until the owner has settled their names
/// and rules, every one is a secret that nothing earns, and the page says
/// they are coming. Opening them, say in the privacy policy that some tell
/// how often someone trains with others.
const OPEN: bool = false;

const HOUR_MS: i64 = 3_600_000;
/// The rests a workout has at least, for its yapping to count.
const YAPPED_RESTS: i64 = 5;
/// Away this long, and back, is a comeback.
const AWAY_MS: i64 = 21 * DAY_MS;
/// A session this long is moving in. A day is not a session: it was left
/// open.
const MOVED_IN_MS: std::ops::Range<i64> = 3 * HOUR_MS..12 * HOUR_MS;

/// One being worked out: earned when, or how far along.
struct Progress {
    key: &'static str,
    earned_at_ms: Option<i64>,
    have: i32,
    /// 0 for one that just happens.
    need: i32,
    /// Not told of until earned.
    secret: bool,
}

impl Progress {
    /// Reached at the `need`th of `times`, in order.
    fn count(key: &'static str, times: &[i64], need: usize) -> Self {
        Self {
            key,
            earned_at_ms: times.get(need - 1).copied(),
            have: times.len().min(need) as i32,
            need: need as i32,
            secret: false,
        }
    }

    /// Reached by `need` weeks in a row of `hit` (each week, and when it
    /// was made); so far, those up to `now_week` (or last week: this one
    /// isn't over).
    fn weeks(key: &'static str, hit: &BTreeMap<i64, i64>, now_week: i64, need: i32) -> Self {
        let (mut run, mut last, mut earned) = (0, None, None);
        for (&week, &at_ms) in hit {
            run = if last == Some(week - 1) { run + 1 } else { 1 };
            last = Some(week);
            if run == need && earned.is_none() {
                earned = Some(at_ms);
            }
        }
        let going = last.is_some_and(|week| week >= now_week - 1);
        Self {
            key,
            earned_at_ms: earned,
            have: if going { run.min(need) } else { 0 },
            need,
            secret: false,
        }
    }

    /// Happened, or not.
    fn once(key: &'static str, earned_at_ms: Option<i64>) -> Self {
        Self {
            key,
            earned_at_ms,
            have: 0,
            need: 0,
            secret: false,
        }
    }

    fn secret(mut self) -> Self {
        self.secret = true;
        self
    }
}

impl Training<'_> {
    /// Every achievement, those earned first, latest first; then the ones
    /// being worked towards, nearest first; then the rest. A secret one not
    /// earned has no key. `company` is the sessions shared with each person
    /// they have trained with.
    pub(super) fn achievements(&self, company: &[&Shared]) -> Vec<Achievement> {
        let mut all = self.earned(company);
        if !OPEN {
            all.fill(Achievement::default());
        }
        all
    }

    /// [`Self::achievements`], open or not.
    pub(super) fn earned(&self, company: &[&Shared]) -> Vec<Achievement> {
        let mut all = self.progress(company);
        all.sort_by(|a, b| {
            let near = |p: &Progress| f64::from(p.have) / f64::from(p.need.max(1));
            b.earned_at_ms
                .cmp(&a.earned_at_ms)
                .then(a.secret.cmp(&b.secret))
                .then(near(b).total_cmp(&near(a)))
        });
        all.into_iter()
            .map(|p| match p.earned_at_ms {
                Some(at_ms) => Achievement {
                    key: p.key.into(),
                    earned_at_ms: at_ms,
                    have: p.need,
                    need: p.need,
                },
                None if p.secret => Achievement::default(),
                None => Achievement {
                    key: p.key.into(),
                    earned_at_ms: 0,
                    have: p.have,
                    need: p.need,
                },
            })
            .collect()
    }

    #[cfg(test)]
    pub(super) fn achievement_keys(&self) -> Vec<&'static str> {
        self.progress(&[]).iter().map(|p| p.key).collect()
    }

    fn progress(&self, company: &[&Shared]) -> Vec<Progress> {
        let started: Vec<i64> = self
            .trained
            .iter()
            .map(|r| r.workout.started_at_ms)
            .collect();
        let (gym, muscles) = (&self.gym_weeks, &self.muscle_weeks);
        let legs = self.leg_weeks();
        let now_week = self.week(self.now_ms);
        let sets = self.set_times();
        let hour = |at_ms: i64| {
            at_ms
                .saturating_add(i64::from(self.utc_offset_seconds) * 1000)
                .rem_euclid(DAY_MS)
                / HOUR_MS
        };
        let first = |hit: &dyn Fn(usize) -> bool| {
            (0..self.trained.len())
                .find(|&i| hit(i))
                .map(|i| started[i])
        };
        let records = self.records();
        let day = |i: usize| day_of(started[i], self.utc_offset_seconds);
        let lasted = |i: usize| self.trained[i].workout.ended_at_ms - started[i];

        vec![
            Progress::count("workouts_10", &started, 10),
            Progress::count("workouts_50", &started, 50),
            Progress::count("workouts_100", &started, 100),
            Progress::count("workouts_250", &started, 250),
            Progress::weeks("streak_4", gym, now_week, 4),
            Progress::weeks("streak_13", gym, now_week, 13),
            Progress::weeks("streak_26", gym, now_week, 26),
            Progress::weeks("streak_52", gym, now_week, 52),
            Progress::weeks("muscles_4", muscles, now_week, 4),
            Progress::weeks("legs_8", &legs, now_week, 8),
            Progress::count("sets_1000", &sets, 1000),
            Progress::count("sets_5000", &sets, 5000),
            self.lift_gained("lift_25", 25),
            self.lift_gained("lift_50", 50),
            self.lift_gained("lift_100", 100),
            Progress::once("records_3", first(&|i| records[i] >= 3)),
            Progress::once("dawn", first(&|i| (3..6).contains(&hour(started[i])))),
            Progress::once("night", first(&|i| hour(started[i]) >= 22)),
            Progress::once(
                "yapper",
                first(&|i| {
                    let rests = Rests::of(self.trained[i]);
                    rests.count >= YAPPED_RESTS && rests.ratio().is_some_and(|r| r >= 2.0)
                }),
            ),
            self.with_one_bro(company),
            self.with_three_bros(company),
            Progress::once(
                "comeback",
                first(&|i| i > 0 && started[i] - started[i - 1] >= AWAY_MS),
            )
            .secret(),
            Progress::once("christmas", first(&|i| month_and_day(day(i)) == (12, 25))).secret(),
            Progress::once("two_a_day", first(&|i| i > 0 && day(i) == day(i - 1))).secret(),
            Progress::once("moved_in", first(&|i| MOVED_IN_MS.contains(&lasted(i)))).secret(),
            Progress::once("workouts_69", started.get(68).copied()).secret(),
        ]
    }

    /// When each working set they ever did was, near enough: its workout.
    fn set_times(&self) -> Vec<i64> {
        self.trained
            .iter()
            .flat_map(|r| {
                std::iter::repeat_n(r.workout.started_at_ms, working_sets(r).max(0) as usize)
            })
            .collect()
    }

    /// The weeks with a set for the front of the legs, each with when the
    /// first was.
    fn leg_weeks(&self) -> BTreeMap<i64, i64> {
        let mut weeks = BTreeMap::new();
        let mut legs: FastMap<&str, bool> = FastMap::default();
        for record in &self.trained {
            let at_ms = record.workout.started_at_ms;
            let done = done_set_ids(&record.completed_sets);
            let trained_legs = record.proposed_sets.iter().any(|set| {
                set.is_working()
                    && done.contains(&set.id)
                    && *legs.entry(set.exercise.as_str()).or_insert_with(|| {
                        let weights = self.account.program.weights(&set.exercise);
                        weights
                            .iter()
                            .any(|(m, credit)| m == "quads" && *credit >= 1.0)
                    })
            });
            if trained_legs {
                weeks.entry(self.week(at_ms)).or_insert(at_ms);
            }
        }
        weeks
    }

    /// One lift's estimated max up `need` percent on where it began, each
    /// the middle of a few sessions ([`Training::gains`]).
    fn lift_gained(&self, key: &'static str, need: i32) -> Progress {
        let (mut earned, mut most): (Option<i64>, f64) = (None, 0.0);
        for lift in self.lifts.iter().filter(|l| l.weighed) {
            if lift.points.len() < 2 * GAIN_SESSIONS {
                continue;
            }
            let began = &lift.points[..GAIN_SESSIONS];
            let from = middle_max(began);
            for latest in lift.points[GAIN_SESSIONS..].windows(GAIN_SESSIONS) {
                if latest[0].at_ms - began[0].at_ms < GAIN_LEAST_MS {
                    continue;
                }
                let gained = (middle_max(latest) / from - 1.0) * 100.0;
                most = most.max(gained);
                if gained >= f64::from(need) {
                    let at_ms = latest[GAIN_SESSIONS - 1].at_ms;
                    earned = Some(earned.map_or(at_ms, |e| e.min(at_ms)));
                    break;
                }
            }
        }
        Progress {
            key,
            earned_at_ms: earned,
            have: (most as i32).clamp(0, need),
            need,
            secret: false,
        }
    }

    /// 25 workouts with the same person.
    fn with_one_bro(&self, company: &[&Shared]) -> Progress {
        const NEED: usize = 25;
        company
            .iter()
            .map(|shared| {
                let times: Vec<i64> = self
                    .trained
                    .iter()
                    .filter(|r| shared.includes(&r.workout))
                    .map(|r| r.workout.started_at_ms)
                    .collect();
                Progress::count("bro_25", &times, NEED)
            })
            // The first reached, or else the nearest.
            .min_by_key(|p| (p.earned_at_ms.unwrap_or(i64::MAX), -p.have))
            .unwrap_or_else(|| Progress::count("bro_25", &[], NEED))
    }

    /// A workout with three others.
    fn with_three_bros(&self, company: &[&Shared]) -> Progress {
        let rack = self
            .trained
            .iter()
            .find(|r| company.iter().filter(|s| s.includes(&r.workout)).count() >= 3);
        Progress::once("rack_4", rack.map(|r| r.workout.started_at_ms))
    }
}
