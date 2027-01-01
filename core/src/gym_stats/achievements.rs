//! What a person earned, each a picture of its own on their page. Nothing
//! won by training is stored: each is worked out of the training itself, so
//! everyone has the ones they earned before there were any, and a workout
//! thrown away takes what it earned with it. Only workouts done in the app
//! count, not those brought in from another app's file. What isn't training
//! (who they trained with, the releases they used) comes from the server
//! ([`Known`]). Weeks are on the clock of whoever asks, as every stat's are.

use std::collections::BTreeMap;

use super::{day_of, middle_max, month_and_day, working_sets, LiftMaxes, Rests, Shared, Training};
use super::{GAIN_LEAST_MS, GAIN_SESSIONS};
use crate::collections::FastMap;
use crate::history::{done_set_ids, WorkoutRecord};
use crate::import::is_imported;
use crate::pb::{Achievement, CompletedSet, ProposedSet};
use crate::plan::DAY_MS;
use crate::program::EquipmentStyle;
use crate::progress::{body_weight_kg, compute_workout_summary};
use crate::weight_units::kg_to_pounds;

/// Whether the ones drafted before the owner wrote theirs ([`Training::drafts`])
/// can be earned: they are kept to pick from, and nobody sees them.
const DRAFTS: bool = false;

/// How much a lift goes up, in percent, to be a gain.
const GAIN_PERCENT: i32 = 10;
/// What a fish finger as big as a garage weighs, in pounds: one of 28 g and
/// 9 cm grown to 6 m long.
const GARAGE_FISH_FINGER_LB: f64 = 18_300.0;
/// The lightest an empty bar is, in pounds: 20 kg, a little under 45 lb.
const BAR_LB: f64 = 44.0;
/// A set this many pounds under a bodyweight is at it: the two are typed in
/// different units and rounded.
const ROUNDING_LB: f64 = 0.1;
/// The muscles curls are for.
const ARMS: [&str; 3] = ["biceps", "triceps", "forearms"];

/// What only the server knows of someone: what they did with others, and
/// what they did in the app outside a workout. Times are unix ms, oldest
/// first.
#[derive(Clone, Debug, Default)]
pub struct Known {
    /// What they shared with each person they have trained with.
    pub company: Vec<Shared>,
    /// When they first used each release of the app.
    pub releases: Vec<i64>,
    /// When they changed their emoji.
    pub emoji_changes: Vec<i64>,
    /// When they first opened the release notes.
    pub release_notes: Vec<i64>,
    /// When they first sent someone a motivation.
    pub motivations: Vec<i64>,
    /// When a motivational quote of theirs was first accepted.
    pub quotes: Vec<i64>,
    /// When they first saved something made to share.
    pub shares: Vec<i64>,
    /// Their workouts that were the first anyone finished on a release.
    pub firsts: Vec<String>,
}

const HOUR_MS: i64 = 3_600_000;
/// A workout over sooner than this is a quick one.
const QUICK_MS: i64 = 15 * 60_000;
/// The working sets a quick workout has at least.
const QUICK_SETS: i32 = 5;
/// Two plates a side, in pounds: 100 kg, a little under 225 lb.
const TWO_PLATES_LB: f64 = 220.4;
/// Off this long, and back.
const PRODIGAL_MS: i64 = 30 * DAY_MS;
/// This many exercises in one workout is a lot.
const MANY_LIFTS: usize = 10;
/// The most one yap counts for: over an hour takes more than three of them,
/// so a workout left going until its last set is ticked off isn't one.
const YAP_MOST_MS: i64 = 20 * 60_000;
/// What the three big lifts add up to in da club, in pounds.
const DA_CLUB_LB: f64 = 1000.0;
/// The rests a workout has at least, for its yapping to count.
const YAPPED_RESTS: i64 = 5;
/// Away this long, and back, is a comeback.
const AWAY_MS: i64 = 21 * DAY_MS;
/// A session this long is moving in. A day is not a session: it was left
/// open.
const MOVED_IN_MS: std::ops::Range<i64> = 3 * HOUR_MS..12 * HOUR_MS;

/// One being worked out: earned when, or how far along.
pub(super) struct Progress {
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

    /// Reached by the first of `shares` (when, and how much of it was done)
    /// that is whole; so far, the most, in percent.
    fn share(key: &'static str, shares: impl Iterator<Item = (i64, f64)>) -> Self {
        let (mut earned, mut most): (Option<i64>, f64) = (None, 0.0);
        for (at_ms, share) in shares {
            most = most.max(share);
            if share >= 1.0 && earned.is_none() {
                earned = Some(at_ms);
            }
        }
        Self {
            key,
            earned_at_ms: earned,
            have: ((most * 100.0) as i32).clamp(0, 100),
            need: 100,
            secret: false,
        }
    }

    fn secret(mut self) -> Self {
        self.secret = true;
        self
    }
}

/// The working sets done in `record`.
fn working_done(record: &WorkoutRecord) -> impl Iterator<Item = &ProposedSet> {
    let done = done_set_ids(&record.completed_sets);
    let sets = record.proposed_sets.iter();
    sets.filter(move |s| s.is_working() && done.contains(&s.id))
}

impl Training<'_> {
    /// Every achievement, those earned first, latest first; then the ones
    /// being worked towards, nearest first; then the rest. A secret one not
    /// earned has no key.
    pub(super) fn achievements(&self, known: &Known) -> Vec<Achievement> {
        let mut all = self.owned(known);
        if DRAFTS {
            all.extend(self.drafts(&known.company));
        }
        self.told(all)
    }

    /// What the workout `workout_id` earned.
    pub fn won_in(&self, workout_id: &str, known: &Known) -> Vec<Achievement> {
        let mut all = self.achievements(known);
        all.retain(|a| a.workout_id == workout_id && a.earned_at_ms > 0);
        all
    }

    /// What was earned outside a workout at `at_ms`, a time in `known`.
    pub fn won_at(&self, at_ms: i64, known: &Known) -> Vec<Achievement> {
        let mut all = self.achievements(known);
        all.retain(|a| a.workout_id.is_empty() && a.earned_at_ms == at_ms);
        all
    }

    /// `all` in the order and with the words of [`Self::achievements`].
    pub(super) fn told(&self, mut all: Vec<Progress>) -> Vec<Achievement> {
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
                    workout_id: self
                        .trained
                        .iter()
                        .find(|r| r.workout.started_at_ms == at_ms)
                        .map(|r| r.workout.id.clone())
                        .unwrap_or_default(),
                },
                None if p.secret => Achievement::default(),
                None => Achievement {
                    key: p.key.into(),
                    have: p.have,
                    need: p.need,
                    ..Default::default()
                },
            })
            .collect()
    }

    /// The owner's, in the order they wrote them.
    pub(super) fn owned(&self, known: &Known) -> Vec<Progress> {
        let done: Vec<&WorkoutRecord> = self
            .trained
            .iter()
            .copied()
            .filter(|r| r.workout.ended_at_ms > 0 && !is_imported(&r.workout))
            .collect();
        let at = |r: &&WorkoutRecord| r.workout.started_at_ms;
        let started: Vec<i64> = done.iter().map(at).collect();
        let first = |hit: &dyn Fn(&WorkoutRecord) -> bool| done.iter().find(|r| hit(r)).map(at);
        let day = |at_ms: i64| day_of(at_ms, self.utc_offset_seconds);
        let on = |date: (i64, i64)| first(&|r| month_and_day(day(r.workout.started_at_ms)) == date);
        let hour = |r: &WorkoutRecord| self.hour(r.workout.started_at_ms);
        // The first started when `hit` says so of the one before and it.
        let after_last = |hit: &dyn Fn(i64, i64) -> bool| {
            let mut pairs = started.windows(2);
            pairs.find(|w| hit(w[0], w[1])).map(|w| w[1])
        };
        let mut weeks = BTreeMap::new();
        for &at_ms in &started {
            weeks.entry(self.week(at_ms)).or_insert(at_ms);
        }
        let now_week = self.week(self.now_ms);
        let lifts = self.done_here(&done);
        let gained = gained_at(&lifts, GAIN_PERCENT);
        let with = |others: usize| {
            first(&|r| {
                let company = known.company.iter();
                company.filter(|s| s.includes(&r.workout)).count() >= others
            })
        };
        let volumes = done.iter().map(|r| {
            let summary = compute_workout_summary(&r.workout, &r.proposed_sets, &r.completed_sets);
            (
                at(r),
                f64::from(summary.total_volume) / GARAGE_FISH_FINGER_LB,
            )
        });
        let of_you = |key, lift: &str, times: f64| {
            let sets = done.iter().filter_map(|r| {
                let kg = body_weight_kg(r.workout.ended_at_ms, &self.account.body_weights)?;
                let need = f64::from(kg_to_pounds(kg as f32)) * times;
                let lifted = self.heaviest(r, lift)? + ROUNDING_LB;
                Some((at(r), lifted / need))
            });
            Progress::share(key, sets)
        };

        vec![
            Progress::once("n00b", started.first().copied()),
            lift_gained("gainz", &lifts, GAIN_PERCENT),
            Progress::count("diverse_gainz", &gained, 5),
            Progress::count("bucket_gainz", &gained, 10),
            Progress::weeks("streaker", &weeks, now_week, 4),
            Progress::weeks("kilostreaker", &weeks, now_week, 8),
            Progress::weeks("megastreaker", &weeks, now_week, 26),
            Progress::weeks("gigastreaker", &weeks, now_week, 52),
            Progress::share("moon", volumes),
            Progress::count("deciwerkout", &started, 10),
            Progress::count("toe_workout", &started, 20),
            Progress::count("body_temperature", &started, 100),
            Progress::count("nice", &started, 69),
            Progress::count("lifer", &started, 1000),
            Progress::once("ready_player_2", with(1)),
            Progress::once("squad_goals", with(4)),
            // "Viral Marketing": the app that came with it called it influencer.
            Progress::once("influencer", with(10)),
            Progress::once("dat_ass", first(&|r| self.all_for(r, &["glutes"]))).secret(),
            Progress::once("curls_for_da_boys", first(&|r| self.all_for(r, &ARMS))).secret(),
            Progress::once("first", first(&|r| known.firsts.contains(&r.workout.id))),
            of_you("bench_1_you", "bench_press", 1.0),
            of_you("squat_2_you", "squat", 2.0),
            of_you("squat_1_you", "squat", 1.0),
            of_you("deadlift_3_you", "deadlift", 3.0),
            Progress::once(
                "good_achievement",
                first(&|r| {
                    self.heaviest(r, "bench_press")
                        .is_some_and(|lb| lb >= BAR_LB)
                }),
            ),
            Progress::once(
                "quiche",
                first(&|r| {
                    r.workout.ended_at_ms - r.workout.started_at_ms < QUICK_MS
                        && working_sets(r) >= QUICK_SETS
                }),
            ),
            Progress::share(
                "gold_standard",
                done.iter().filter_map(|r| {
                    Some((at(r), self.heaviest(r, "bench_press")? / TWO_PLATES_LB))
                }),
            ),
            Progress::once(
                "magic_pudding",
                after_last(&|before, now| day(before) == day(now)),
            ),
            Progress::once(
                "prodigal_bro",
                after_last(&|before, now| now - before >= PRODIGAL_MS),
            ),
            Progress::once(
                "more_is_more",
                first(&|r| {
                    let lifts: std::collections::HashSet<_> =
                        working_done(r).map(|s| &s.exercise).collect();
                    lifts.len() >= MANY_LIFTS
                }),
            )
            .secret(),
            Progress::once(
                "benchmaxxing",
                first(&|r| self.single_at_max(r, "bench_press")),
            )
            .secret(),
            Progress::once("motivational_tweaker", known.motivations.first().copied()),
            Progress::once("no_llms_allowed", known.quotes.first().copied()),
            // "Influencer".
            Progress::once("clout", known.shares.first().copied()),
            Progress::count("many_releases", &known.releases, 10),
            Progress::once("vibe_peruser", known.release_notes.first().copied()).secret(),
            Progress::count("picky", &known.emoji_changes, 3).secret(),
            Progress::once("new_year", on((1, 1))),
            Progress::once("gymmas", on((12, 25))),
            Progress::share(
                "yapfessional",
                done.iter().map(|r| {
                    // Over an hour, not an hour.
                    (at(r), yapped_ms(r) as f64 / (HOUR_MS + 1) as f64)
                }),
            ),
            Progress::once("huge_bird", first(&|r| (3..6).contains(&hour(r)))),
            Progress::once("huge_owl", first(&|r| !(3..22).contains(&hour(r)))),
            Progress::share("da_club", self.big_three(&done).into_iter()),
            lift_gained("infinite_growth", &lifts, 100),
            with_one_bro("best_gym_bros", &done, &known.company),
            with_different_bros("tour_de_france", &done, &known.company, 10),
            Progress::once("grim_spotter", first(&|r| self.missed(r, "bench_press"))),
        ]
    }

    /// The hour of the day `at_ms` was in.
    fn hour(&self, at_ms: i64) -> i64 {
        at_ms
            .saturating_add(i64::from(self.utc_offset_seconds) * 1000)
            .rem_euclid(DAY_MS)
            / HOUR_MS
    }

    /// How much of [`DA_CLUB_LB`] the heaviest squat, bench and deadlift so
    /// far came to, at each of the workouts `done` since all three were.
    fn big_three(&self, done: &[&WorkoutRecord]) -> Vec<(i64, f64)> {
        let mut best: [Option<f64>; 3] = [None; 3];
        let mut totals = vec![];
        for record in done {
            for (best, lift) in best.iter_mut().zip(["squat", "bench_press", "deadlift"]) {
                // None is less than any.
                if let Some(lb) = self.heaviest(record, lift).filter(|lb| Some(*lb) > *best) {
                    *best = Some(lb);
                }
            }
            if let [Some(squat), Some(bench), Some(deadlift)] = best {
                let total = squat + bench + deadlift + ROUNDING_LB;
                totals.push((record.workout.started_at_ms, total / DA_CLUB_LB));
            }
        }
        totals
    }

    /// Each lift's maxes from the workouts `done`, alone.
    fn done_here(&self, done: &[&WorkoutRecord]) -> Vec<LiftMaxes> {
        let here: std::collections::HashSet<&str> =
            done.iter().map(|r| r.workout.id.as_str()).collect();
        let counts = |workout: usize| here.contains(self.trained[workout].workout.id.as_str());
        self.lifts
            .iter()
            .map(|lift| LiftMaxes {
                exercise: lift.exercise.clone(),
                weighed: lift.weighed,
                points: lift
                    .points
                    .iter()
                    .filter(|p| counts(p.workout))
                    .cloned()
                    .collect(),
            })
            .collect()
    }

    /// Whether a set of `exercise` is a whole one for the group `key`.
    fn whole_set_for(&self, exercise: &str, key: &str) -> bool {
        let program = &self.account.program;
        if program.small() {
            let trains = program.exercise(exercise).map(|e| &e.trains);
            let group = crate::muscles::standard(key);
            return trains
                .zip(group)
                .is_some_and(|(trains, g)| g.credit(trains) >= 1.0);
        }
        let mut weights = program.weights(exercise).into_iter();
        weights.any(|(m, credit)| m == key && credit >= 1.0)
    }

    /// Whether every lift done in `record` is mainly for one of `muscles`.
    fn all_for(&self, record: &WorkoutRecord, muscles: &[&str]) -> bool {
        let mut lifts = working_done(record).peekable();
        lifts.peek().is_some()
            && lifts.all(|set| muscles.iter().any(|m| self.whole_set_for(&set.exercise, m)))
    }

    /// Whether `record` has a set of one rep of `exercise` at the max it
    /// had by then, or over: what its session before showed.
    fn single_at_max(&self, record: &WorkoutRecord, exercise: &str) -> bool {
        let lift = self.lifts.iter().find(|l| l.exercise == exercise);
        let max = lift.and_then(|lift| {
            let before = record.workout.started_at_ms;
            let mut points = lift.points.iter().rev();
            points.find(|p| p.at_ms < before).map(|p| p.max)
        });
        let Some(max) = max.map(f64::from) else {
            return false;
        };
        record.completed_sets.iter().any(|c| {
            c.ended_at_ms > 0
                && c.actual_reps == 1
                && f64::from(c.actual_weight) + ROUNDING_LB >= max
                && record
                    .proposed_sets
                    .iter()
                    .any(|s| s.id == c.proposed_set_id && s.exercise == exercise && !s.off_measure)
        })
    }

    /// The sets done in `record` of a barbell `lift` or a way of doing it
    /// (`pause_squat` is a squat), each with what was planned.
    fn sets_of<'r>(
        &'r self,
        record: &'r WorkoutRecord,
        lift: &'r str,
    ) -> impl Iterator<Item = (&'r CompletedSet, &'r ProposedSet)> {
        let program = &self.account.program;
        let done = record.completed_sets.iter().filter(|c| c.ended_at_ms > 0);
        done.filter_map(move |c| {
            let mut planned = record.proposed_sets.iter();
            let set = planned.find(|s| s.id == c.proposed_set_id)?;
            (set.exercise.ends_with(lift)
                && !set.off_measure
                && set.exercise != "landmine_squat"
                && program.equipment_of(&set.exercise) == EquipmentStyle::Barbell)
                .then_some((c, set))
        })
    }

    /// The heaviest set done in `record`, in pounds, of a barbell `lift`.
    fn heaviest(&self, record: &WorkoutRecord, lift: &str) -> Option<f64> {
        self.sets_of(record, lift)
            .filter(|(done, _)| done.actual_reps > 0)
            .map(|(done, _)| f64::from(done.actual_weight))
            .max_by(f64::total_cmp)
    }

    /// Whether a rep of a barbell `lift` was missed in `record`: not in a
    /// warmup, a rung that finds the weight, or a set taken to failure by
    /// design.
    fn missed(&self, record: &WorkoutRecord, lift: &str) -> bool {
        self.sets_of(record, lift).any(|(done, set)| {
            set.is_working() && !set.is_partial() && done.actual_reps < set.target_reps
        })
    }

    #[cfg(test)]
    pub(super) fn achievement_keys(&self) -> Vec<&'static str> {
        let (owned, drafts) = (self.owned(&Known::default()), self.drafts(&[]));
        owned.iter().chain(&drafts).map(|p| p.key).collect()
    }

    /// Those drafted before the owner wrote theirs.
    pub(super) fn drafts(&self, company: &[Shared]) -> Vec<Progress> {
        let started: Vec<i64> = self
            .trained
            .iter()
            .map(|r| r.workout.started_at_ms)
            .collect();
        let (gym, muscles) = (&self.gym_weeks, &self.muscle_weeks);
        let legs = self.leg_weeks();
        let now_week = self.week(self.now_ms);
        let sets = self.set_times();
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
            lift_gained("lift_25", &self.lifts, 25),
            lift_gained("lift_50", &self.lifts, 50),
            lift_gained("lift_100", &self.lifts, 100),
            Progress::once("records_3", first(&|i| records[i] >= 3)),
            Progress::once("dawn", first(&|i| (3..6).contains(&self.hour(started[i])))),
            Progress::once("night", first(&|i| self.hour(started[i]) >= 22)),
            Progress::once(
                "yapper",
                first(&|i| {
                    let rests = Rests::of(self.trained[i]);
                    rests.count >= YAPPED_RESTS && rests.ratio().is_some_and(|r| r >= 2.0)
                }),
            ),
            with_one_bro("bro_25", &self.trained, company),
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
                    && *legs
                        .entry(set.exercise.as_str())
                        .or_insert_with(|| self.whole_set_for(&set.exercise, "quads"))
            });
            if trained_legs {
                weeks.entry(self.week(at_ms)).or_insert(at_ms);
            }
        }
        weeks
    }

    /// A workout with three others.
    fn with_three_bros(&self, company: &[Shared]) -> Progress {
        let rack = self
            .trained
            .iter()
            .find(|r| company.iter().filter(|s| s.includes(&r.workout)).count() >= 3);
        Progress::once("rack_4", rack.map(|r| r.workout.started_at_ms))
    }
}

/// How long was yapped in `record`: what each rest ran over by, no one of
/// them more than [`YAP_MOST_MS`]. Nothing after the last set.
fn yapped_ms(record: &WorkoutRecord) -> i64 {
    Rests::over(record).map(|ms| ms.min(YAP_MOST_MS)).sum()
}

/// When each of `records` shared with someone was.
fn times_with(records: &[&WorkoutRecord], shared: &Shared) -> Vec<i64> {
    let with = records.iter().filter(|r| shared.includes(&r.workout));
    with.map(|r| r.workout.started_at_ms).collect()
}

/// 25 of `records` with the same person.
fn with_one_bro(key: &'static str, records: &[&WorkoutRecord], company: &[Shared]) -> Progress {
    const NEED: usize = 25;
    company
        .iter()
        .map(|shared| Progress::count(key, &times_with(records, shared), NEED))
        // The first reached, or else the nearest.
        .min_by_key(|p| (p.earned_at_ms.unwrap_or(i64::MAX), -p.have))
        .unwrap_or_else(|| Progress::count(key, &[], NEED))
}

/// `need` people trained with, each since the first of `records` with them.
fn with_different_bros(
    key: &'static str,
    records: &[&WorkoutRecord],
    company: &[Shared],
    need: usize,
) -> Progress {
    let firsts = company.iter().map(|shared| times_with(records, shared));
    let mut met: Vec<i64> = firsts.filter_map(|t| t.first().copied()).collect();
    met.sort_unstable();
    Progress::count(key, &met, need)
}

/// One of `lifts`' estimated max up `need` percent on where it settled, each
/// the middle of a few sessions ([`Training::gains`]).
fn lift_gained(key: &'static str, lifts: &[LiftMaxes], need: i32) -> Progress {
    let most = lifts
        .iter()
        .flat_map(gains_of)
        .map(|(_, percent)| percent)
        .fold(0.0, f64::max);
    Progress {
        key,
        earned_at_ms: gained_at(lifts, need).first().copied(),
        have: (most as i32).clamp(0, need),
        need,
        secret: false,
    }
}

/// When each of `lifts` that went up `need` percent did, oldest first.
fn gained_at(lifts: &[LiftMaxes], need: i32) -> Vec<i64> {
    let mut times: Vec<i64> = lifts
        .iter()
        .filter_map(|lift| gains_of(lift).find(|(_, percent)| *percent >= f64::from(need)))
        .map(|(at_ms, _)| at_ms)
        .collect();
    times.sort_unstable();
    times
}

/// How much `lift` was up on its first few sessions, in percent, at each
/// session since that says; nothing for a lift without a weight.
fn gains_of(lift: &LiftMaxes) -> impl Iterator<Item = (i64, f64)> + '_ {
    let (began, since) = lift.points.split_at(GAIN_SESSIONS.min(lift.points.len()));
    since
        .windows(GAIN_SESSIONS)
        .filter(|latest| lift.weighed && latest[0].at_ms - began[0].at_ms >= GAIN_LEAST_MS)
        .map(|latest| {
            let percent = (middle_max(latest) / middle_max(began) - 1.0) * 100.0;
            (latest[GAIN_SESSIONS - 1].at_ms, percent)
        })
}
