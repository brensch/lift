//! Each stat at its edges: where weeks and months turn over, streaks that
//! break or are still open this week, people just started, and too few
//! workouts to say.

use std::sync::Arc;

use super::*;
use crate::pb::{CompletedSet, ProposedSet, TogetherStats};
use crate::program::{ProgramRef, Weekday};

/// Monday 2026-12-21, noon UTC.
const MONDAY: i64 = 1_797_854_400_000;
const HOUR: i64 = 3_600_000;
const WEEK: i64 = 7 * DAY_MS;

/// A workout started at `at_ms`: each lift's sets (weight, reps), done a
/// few minutes apart, each prescribed `rest_s` of rest and rested
/// `rested_s` before the next.
fn workout(at_ms: i64, lifts: &[(&str, f32, i32)], rest_s: i64, rested_s: i64) -> WorkoutRecord {
    let mut record = WorkoutRecord {
        workout: Workout {
            id: format!("w{at_ms}"),
            name: "Push".into(),
            started_at_ms: at_ms,
            ..Default::default()
        },
        ..Default::default()
    };
    let mut clock = at_ms;
    for (i, (exercise, weight, reps)) in lifts.iter().enumerate() {
        let id = format!("{at_ms}-{i}");
        record.proposed_sets.push(ProposedSet {
            id: id.clone(),
            exercise: exercise.to_string(),
            target_reps: *reps,
            target_weight: *weight,
            ..Default::default()
        });
        let ended = clock + 30_000;
        record.completed_sets.push(CompletedSet {
            id: format!("c{id}"),
            proposed_set_id: id,
            actual_reps: *reps,
            actual_weight: *weight,
            started_at_ms: clock,
            ended_at_ms: ended,
            rest_until_ms: ended + rest_s * 1000,
            ..Default::default()
        });
        clock = ended + rested_s * 1000;
    }
    record.workout.ended_at_ms = clock;
    record
}

/// Three bench sets at `weight`, resting as prescribed.
fn bench(at_ms: i64, weight: f32) -> WorkoutRecord {
    workout(at_ms, &[("bench_press", weight, 8); 3], 120, 120)
}

fn account(workouts: Vec<WorkoutRecord>) -> Account {
    Account {
        workouts: workouts.into_iter().map(Arc::new).collect(),
        ..Default::default()
    }
}

/// The built-in programme, changed: what every workout was done under too.
fn with_program(mut account: Account, change: impl FnOnce(&mut Program)) -> Account {
    let mut program = (*account.program).clone();
    change(&mut program);
    account.program = ProgramRef(Arc::new(program));
    for workout in &mut account.workouts {
        Arc::make_mut(workout).program = account.program.clone();
    }
    account
}

fn stats(account: &Account, now_ms: i64) -> GymStats {
    gym_stats(account, now_ms, 0)
}

fn gym_stats(account: &Account, now_ms: i64, offset: i32) -> GymStats {
    Training::new(account, now_ms, offset).stats()
}

fn together_stats(
    account: &Account,
    with: impl Fn(&Workout) -> bool,
    now_ms: i64,
    offset: i32,
) -> TogetherStats {
    Training::new(account, now_ms, offset).together(with)
}

fn huger_since(account: &Account, from_ms: i64, now_ms: i64) -> Option<f32> {
    Training::new(account, now_ms, 0).huger_since(from_ms)
}

/// Three workouts in each of the weeks `ago` (0: this one) before MONDAY.
fn three_a_week(ago: &[i64]) -> Vec<WorkoutRecord> {
    ago.iter()
        .flat_map(|w| [0, 2, 4].map(|d| bench(MONDAY - w * WEEK + d * DAY_MS, 100.0)))
        .collect()
}

#[test]
fn the_gym_streak_counts_weeks_with_every_planned_workout() {
    // Two days' rest plans three a week. Weeks 1–3 ago did, 4 ago didn't.
    let mut workouts = three_a_week(&[1, 2, 3]);
    workouts.push(bench(MONDAY - 4 * WEEK, 100.0));
    let s = stats(&account(workouts), MONDAY + 5 * DAY_MS);
    assert_eq!(s.gym_streak_weeks, 3);
    assert_eq!(s.recent_weeks.len(), 10);
    assert_eq!(
        s.recent_weeks,
        [false, false, false, false, false, false, true, true, true, false],
        "oldest first, this week last and not done yet"
    );
}

#[test]
fn this_week_counts_once_it_is_done_and_never_breaks_the_streak_before() {
    let ago = account(three_a_week(&[1, 2]));
    // This week so far: nothing, and the streak still stands.
    assert_eq!(stats(&ago, MONDAY + HOUR).gym_streak_weeks, 2);
    let done = account(three_a_week(&[0, 1, 2]));
    assert_eq!(stats(&done, MONDAY + 5 * DAY_MS).gym_streak_weeks, 3);
    // A week missed ends it.
    let missed = account(three_a_week(&[2, 3]));
    assert_eq!(stats(&missed, MONDAY + HOUR).gym_streak_weeks, 0);
}

#[test]
fn weeks_turn_over_on_monday_on_the_askers_clock() {
    // Sunday 23:00 UTC is Monday 01:00 at UTC+2: the next week there.
    let sunday_late = MONDAY - 13 * HOUR;
    let workouts = vec![
        bench(sunday_late - 2 * DAY_MS, 100.0),
        bench(sunday_late - DAY_MS, 100.0),
        bench(sunday_late, 100.0),
    ];
    let a = account(workouts);
    assert_eq!(gym_stats(&a, MONDAY + HOUR, 0).gym_streak_weeks, 1);
    // At UTC+2 last week had two, and this week one.
    assert_eq!(gym_stats(&a, MONDAY + HOUR, 2 * 3600).gym_streak_weeks, 0);
}

#[test]
fn a_schedule_plans_its_days_and_rest_plans_the_rest() {
    let scheduled = with_program(account(three_a_week(&[1])), |p| {
        p.next = Next::Schedule;
        p.schedule = [Weekday::Mon, Weekday::Wed, Weekday::Fri, Weekday::Sat]
            .into_iter()
            .map(|d| (d, "w".to_string()))
            .collect();
    });
    assert_eq!(
        stats(&scheduled, MONDAY + HOUR).gym_streak_weeks,
        0,
        "four planned"
    );
    let rested = with_program(account(three_a_week(&[1])), |p| p.rest_hours = 72);
    assert_eq!(
        stats(&rested, MONDAY + HOUR).gym_streak_weeks,
        1,
        "two planned"
    );
    assert_eq!(planned_a_week(&Program::builtin()), 3);
}

/// Only chest is tracked, three sets a week its target.
fn chest_only(account: Account) -> Account {
    with_program(account, |p| {
        for m in &mut p.muscles {
            m.tracked = m.key == "chest";
        }
        p.volume.target_low = 3;
    })
}

#[test]
fn the_muscle_streak_counts_weeks_every_tracked_muscle_got_its_sets() {
    // A week of three bench sets is chest's three; a week of one workout
    // of two sets isn't.
    let workouts = vec![
        bench(MONDAY - WEEK, 100.0),
        bench(MONDAY - 2 * WEEK, 100.0),
        workout(MONDAY - 3 * WEEK, &[("bench_press", 100.0, 8); 2], 120, 120),
        bench(MONDAY - 4 * WEEK, 100.0),
    ];
    let a = chest_only(account(workouts));
    assert_eq!(stats(&a, MONDAY + HOUR).muscle_streak_weeks, 2);
    // Tracking another muscle bench doesn't train breaks every week.
    let legs = with_program(a, |p| {
        p.muscles
            .iter_mut()
            .find(|m| m.key == "quads")
            .unwrap()
            .tracked = true
    });
    assert_eq!(stats(&legs, MONDAY + HOUR).muscle_streak_weeks, 0);
}

#[test]
fn no_muscle_target_is_no_streak() {
    // Every target at nothing still needs training that week; none
    // tracked is never a streak.
    let a = with_program(account(vec![bench(MONDAY - WEEK, 100.0)]), |p| {
        p.volume.target_low = 0;
        for m in &mut p.muscles {
            m.target = None;
        }
    });
    assert_eq!(stats(&a, MONDAY + HOUR).muscle_streak_weeks, 1);
    let none = with_program(a, |p| p.muscles.iter_mut().for_each(|m| m.tracked = false));
    assert_eq!(stats(&none, MONDAY + HOUR).muscle_streak_weeks, 0);
}

#[test]
fn gym_days_are_this_calendar_months_days() {
    // 2026-12-01 noon, and two workouts on one day of it; November's last
    // day doesn't count.
    let first = MONDAY - 20 * DAY_MS;
    let workouts = vec![
        bench(first - DAY_MS, 100.0),
        bench(first, 100.0),
        bench(first + 2 * HOUR, 100.0),
        bench(MONDAY - DAY_MS, 100.0),
    ];
    let s = stats(&account(workouts), MONDAY);
    assert_eq!(s.gym_days_this_month, 2);
    assert_eq!(s.last_trained_at_ms, MONDAY - DAY_MS);
    assert_eq!(s.first_trained_at_ms, first - DAY_MS);
    assert_eq!(month_of(day_of(first, 0)), (2026, 12));
    assert_eq!(month_of(day_of(first - DAY_MS, 0)), (2026, 11));
}

#[test]
fn a_workout_with_nothing_done_counts_for_nothing() {
    let mut empty = bench(MONDAY - DAY_MS, 100.0);
    empty.completed_sets.clear();
    let s = stats(&account(vec![empty]), MONDAY);
    assert_eq!(s.gym_days_this_month, 0);
    assert_eq!(s.last_trained_at_ms, 0);
    assert!(s.warming_up);
}

#[test]
fn under_four_weeks_is_warming_up() {
    let a = account(vec![bench(MONDAY - 27 * DAY_MS, 100.0)]);
    assert!(stats(&a, MONDAY).warming_up);
    assert!(!stats(&a, MONDAY + 2 * DAY_MS).warming_up);
}

/// `lift` done at `weights`, one session each, `every` days apart, the last
/// `ago` days before Monday.
fn sessions(lift: &'static str, ago: i64, every: i64, weights: &[f32]) -> Vec<WorkoutRecord> {
    let last = weights.len() as i64 - 1;
    weights
        .iter()
        .enumerate()
        .map(|(i, &w)| {
            let at = MONDAY - (ago + (last - i as i64) * every) * DAY_MS;
            workout(at, &[(lift, w, 5); 3], 180, 180)
        })
        .collect()
}

#[test]
fn huger_is_the_estimated_max_against_six_months_ago() {
    // Bench since before, squat first done three months back: both count.
    let mut workouts = sessions("bench_press", 200, 7, &[100.0; 3]);
    workouts.extend(sessions("bench_press", 5, 7, &[110.0; 4]));
    workouts.extend(sessions(
        "squat",
        4,
        14,
        &[200.0, 200.0, 200.0, 220.0, 220.0, 220.0],
    ));
    let s = stats(&account(workouts), MONDAY);
    assert!(!s.huger_since_start);
    assert_eq!(s.lifts.len(), 2);
    for lift in &s.lifts {
        assert!(lift.percent > 0.0 && lift.percent < 15.0, "{lift:?}");
        assert!(!lift.name.is_empty());
    }
    let middle = (s.lifts[0].percent + s.lifts[1].percent) / 2.0;
    assert!((s.huger_percent.unwrap() - middle).abs() < 1e-4);
}

#[test]
fn a_new_lift_says_nothing_until_done_enough() {
    // Doubled while its weight was being found, over five sessions.
    let mut workouts = sessions("bench_press", 200, 7, &[100.0; 3]);
    workouts.extend(sessions("bench_press", 5, 7, &[105.0; 4]));
    let alone = stats(&account(workouts.clone()), MONDAY).huger_percent;
    workouts.extend(sessions("squat", 1, 5, &[60.0, 90.0, 110.0, 120.0, 125.0]));
    let s = stats(&account(workouts), MONDAY);
    assert_eq!(s.lifts.len(), 1);
    assert_eq!(s.huger_percent, alone);
    // Six sessions, but all in ten days.
    let s = stats(&account(sessions("squat", 1, 2, &[100.0; 6])), MONDAY);
    assert_eq!(s.huger_percent, None);
}

#[test]
fn one_odd_session_does_not_move_a_gain() {
    let steady = [100.0; 8];
    let mut typo = steady;
    typo[7] = 300.0;
    let mut light = steady;
    light[0] = 40.0;
    for weights in [steady, typo, light] {
        let s = stats(&account(sessions("bench_press", 2, 7, &weights)), MONDAY);
        let percent = s.huger_percent.unwrap();
        assert!(percent.abs() < 5.0, "{weights:?}: {percent}");
    }
}

#[test]
fn a_lift_needs_a_max_at_both_ends() {
    // Not since six months ago, or done once: no gain to say.
    let mut workouts = sessions("bench_press", 250, 7, &[100.0; 6]);
    workouts.extend(sessions("squat", 10, 7, &[200.0]));
    let s = stats(&account(workouts), MONDAY);
    assert!(s.lifts.is_empty());
    assert_eq!(s.huger_percent, None);
}

#[test]
fn under_eight_weeks_is_huger_since_starting() {
    let weights = [100.0, 100.0, 100.0, 110.0, 110.0, 110.0];
    let s = stats(&account(sessions("bench_press", 1, 7, &weights)), MONDAY);
    assert!(s.huger_since_start);
    assert!(s.huger_percent.unwrap() > 0.0);
    let s = stats(&account(vec![bench(MONDAY - 57 * DAY_MS, 100.0)]), MONDAY);
    assert!(!s.huger_since_start);
}

#[test]
fn huger_since_teaming_up_starts_from_then() {
    let a = account(sessions("bench_press", 1, 7, &[100.0; 12]));
    // Flat since day 40: nothing gained since.
    let since = huger_since(&a, MONDAY - 40 * DAY_MS, MONDAY).unwrap();
    assert!(since.abs() < 1e-3, "{since}");
}

#[test]
fn yap_is_the_median_rest_over_prescribed_from_three_workouts() {
    // Rested 3 min of 2 prescribed: +50%, twice; and once spot on.
    let sets = [("bench_press", 100.0, 8); 3];
    let mut workouts = vec![
        workout(MONDAY - 3 * DAY_MS, &sets, 120, 180),
        workout(MONDAY - 2 * DAY_MS, &sets, 120, 180),
    ];
    let two = stats(&account(workouts.clone()), MONDAY);
    assert_eq!(two.yap_percent, None, "two workouts are too few");
    workouts.push(workout(MONDAY - DAY_MS, &sets, 120, 120));
    let three = stats(&account(workouts), MONDAY);
    assert!((three.yap_percent.unwrap() - 50.0).abs() < 1e-3);
}

#[test]
fn rest_is_counted_to_the_next_sets_start() {
    let mut record = workout(MONDAY, &[("bench_press", 100.0, 8); 2], 60, 90);
    assert!((Rests::of(&record).ratio().unwrap() - 1.5).abs() < 1e-9);
    // A set done without being started: up to when it was done.
    record.completed_sets[1].started_at_ms = 0;
    assert!((Rests::of(&record).ratio().unwrap() - 2.0).abs() < 1e-9);
    // One set: no rest to say.
    record.completed_sets.pop();
    assert_eq!(Rests::of(&record).ratio(), None);
}

/// Three workouts with them resting `with_s`, three without resting 120,
/// all prescribed 120.
fn yap_account(with_s: i64, together: usize) -> Account {
    let sets = [("bench_press", 100.0, 8); 3];
    let workouts = (0..6)
        .map(|i| {
            let mut w = workout(
                MONDAY - (i as i64 + 1) * DAY_MS,
                &sets,
                120,
                if i < together { with_s } else { 120 },
            );
            if i < together {
                w.workout.session_id = "s".into();
            }
            w
        })
        .collect();
    account(workouts)
}

fn with_them(w: &Workout) -> bool {
    w.session_id == "s"
}

#[test]
fn yap_with_them_is_against_yap_without() {
    let t = together_stats(&yap_account(240, 3), with_them, MONDAY, 0);
    assert_eq!(t.workouts, 3);
    assert!((t.yap_percent.unwrap() - 100.0).abs() < 1e-3);
    let few = together_stats(&yap_account(240, 2), with_them, MONDAY, 0);
    assert_eq!(few.yap_percent, None, "two together are too few");
    let alone = together_stats(&yap_account(240, 4), with_them, MONDAY, 0);
    assert_eq!(alone.yap_percent, None, "two apart are too few");
}

#[test]
fn the_together_streak_is_weeks_with_one_together() {
    let mut workouts: Vec<WorkoutRecord> = [1, 2, 4]
        .iter()
        .map(|w| {
            let mut r = bench(MONDAY - w * WEEK, 100.0);
            r.workout.session_id = "s".into();
            r
        })
        .collect();
    workouts.push(bench(MONDAY - 3 * WEEK, 100.0));
    let a = account(workouts);
    let t = together_stats(&a, with_them, MONDAY + HOUR, 0);
    assert_eq!(t.workouts, 3);
    assert_eq!(t.streak_weeks, 2, "week 3 was apart");
    let none = together_stats(&a, |_| false, MONDAY, 0);
    assert_eq!((none.workouts, none.streak_weeks), (0, 0));
}

#[test]
fn training_now_is_a_workout_under_way_and_lately_touched() {
    let mut record = bench(MONDAY - HOUR, 100.0);
    record.workout.ended_at_ms = 0;
    let mut a = account(vec![record]);
    assert!(training_now(&a, MONDAY).is_none(), "nothing under way");
    a.active_workout_id = format!("w{}", MONDAY - HOUR);
    assert_eq!(training_now(&a, MONDAY).unwrap().name, "Push");
    assert!(training_now(&a, MONDAY + 4 * HOUR).is_none(), "walked off");
}

/// `n` workouts a day apart, the last at `last`, as [`bench`].
fn daily(n: i64, last: i64) -> Vec<WorkoutRecord> {
    (0..n)
        .rev()
        .map(|d| bench(last - d * DAY_MS, 100.0))
        .collect()
}

fn page(account: &Account, now_ms: i64, company: &[&HashSet<String>]) -> GymStats {
    Training::new(account, now_ms, 0).page(company)
}

fn earned(stats: &GymStats, key: &str) -> i64 {
    achievement(stats, key).map_or(0, |a| a.earned_at_ms)
}

fn achievement<'a>(stats: &'a GymStats, key: &str) -> Option<&'a crate::pb::Achievement> {
    stats.achievements.iter().find(|a| a.key == key)
}

#[test]
fn a_page_totals_the_sets_and_the_calories_in_their_food() {
    let s = page(&account(daily(4, MONDAY - DAY_MS)), MONDAY, &[]);
    assert_eq!((s.total_workouts, s.total_sets), (4, 12));
    // Four of 7:30 at five a minute, each whole.
    assert_eq!(s.total_kcal, 4 * 38);
    assert_eq!(s.food.as_ref().unwrap().key, "burger");
    // The leaderboard doesn't work any of it out.
    let ranked = stats(&account(daily(4, MONDAY - DAY_MS)), MONDAY);
    assert_eq!(ranked.total_sets, 0);
    assert!(ranked.achievements.is_empty());
}

#[test]
fn counted_achievements_are_earned_by_the_workout_that_reached_them() {
    let last = MONDAY - DAY_MS;
    let nine = page(&account(daily(9, last)), MONDAY, &[]);
    assert_eq!(earned(&nine, "workouts_10"), 0);
    let ten = achievement(&nine, "workouts_10").unwrap();
    assert_eq!((ten.have, ten.need), (9, 10));
    let more = page(&account(daily(12, last)), MONDAY, &[]);
    assert_eq!(
        earned(&more, "workouts_10"),
        last - 2 * DAY_MS,
        "the tenth's own time, whatever came after"
    );
    assert!(more.achievements[0].earned_at_ms > 0, "earned ones first");
}

#[test]
fn a_streak_once_reached_stays_earned() {
    // Four weeks in a row, ended eight weeks ago.
    let s = page(&account(three_a_week(&[8, 9, 10, 11])), MONDAY, &[]);
    assert_eq!(s.gym_streak_weeks, 0);
    assert_eq!(
        earned(&s, "streak_4"),
        MONDAY - 8 * WEEK + 4 * DAY_MS,
        "when the last week's last planned workout was"
    );
    assert_eq!(achievement(&s, "streak_13").unwrap().have, 0, "begun again");
}

#[test]
fn planning_more_days_later_takes_no_old_week_away() {
    let done = three_a_week(&[1, 2, 3, 4]);
    let mut a = with_program(account(vec![]), |p| p.rest_hours = 24);
    a.workouts = done.into_iter().map(Arc::new).collect();
    assert_eq!(stats(&a, MONDAY + HOUR).gym_streak_weeks, 4);
}

#[test]
fn secret_achievements_are_named_only_once_earned() {
    // A first workout at noon earns none of them.
    let s = page(&account(vec![bench(MONDAY - DAY_MS, 100.0)]), MONDAY, &[]);
    assert!(achievement(&s, "comeback").is_none());
    assert!(s.achievements.iter().any(|a| a.key.is_empty()));
    let back = MONDAY - DAY_MS;
    let away = page(
        &account(vec![bench(back - 21 * DAY_MS, 100.0), bench(back, 100.0)]),
        MONDAY,
        &[],
    );
    assert_eq!(earned(&away, "comeback"), back);
}

#[test]
fn hours_and_dates_are_on_the_askers_clock() {
    // 2026-12-25 at 04:30 UTC.
    let at = MONDAY + 4 * DAY_MS - 7 * HOUR - HOUR / 2;
    let a = account(vec![bench(at, 100.0)]);
    let utc = Training::new(&a, at + DAY_MS, 0).page(&[]);
    assert_eq!((earned(&utc, "dawn"), earned(&utc, "christmas")), (at, at));
    // Five hours west it is still Christmas Eve, half past eleven.
    let west = Training::new(&a, at + DAY_MS, -5 * 3600).page(&[]);
    assert_eq!((earned(&west, "dawn"), earned(&west, "christmas")), (0, 0));
    assert_eq!(earned(&west, "night"), at);
}

#[test]
fn half_as_huge_again_takes_more_than_one_big_day() {
    let steady = sessions("bench_press", 60, 5, &[100.0; 8]);
    let mut once = steady.clone();
    once.push(bench(MONDAY - DAY_MS, 170.0));
    assert_eq!(earned(&page(&account(once), MONDAY, &[]), "lift_50"), 0);
    let mut kept = steady;
    kept.extend(sessions("bench_press", 15, 5, &[170.0; 3]));
    let s = page(&account(kept), MONDAY, &[]);
    assert!(earned(&s, "lift_50") > 0);
    assert_eq!(earned(&s, "lift_100"), 0);
}

#[test]
fn training_with_others_is_by_the_sessions_they_shared() {
    let mut workouts = daily(25, MONDAY - DAY_MS);
    for w in &mut workouts {
        w.workout.session_id = format!("s{}", w.workout.started_at_ms);
    }
    let sessions: HashSet<String> = workouts
        .iter()
        .map(|w| w.workout.session_id.clone())
        .collect();
    let last: HashSet<String> = [workouts[24].workout.session_id.clone()].into();
    let a = account(workouts);
    let s = page(&a, MONDAY, &[&last, &sessions]);
    assert_eq!(earned(&s, "bro_25"), MONDAY - DAY_MS);
    assert_eq!(earned(&s, "rack_4"), 0, "two others are three");
    let four = page(&a, MONDAY, &[&last, &sessions, &last]);
    assert_eq!(earned(&four, "rack_4"), MONDAY - DAY_MS);
}

#[test]
fn a_side_is_what_they_do_with_the_other_against_without() {
    // Alone: three workouts of three sets, rests as prescribed. Together:
    // three of two sets, a minute over each.
    let mut workouts = daily(3, MONDAY - 10 * DAY_MS);
    for d in 1..=3 {
        let mut with = workout(
            MONDAY - d * DAY_MS,
            &[("bench_press", 100.0, 8); 2],
            120,
            180,
        );
        with.workout.session_id = "us".into();
        workouts.push(with);
    }
    workouts.sort_by_key(|w| w.workout.started_at_ms);
    // One rep of the sixteen missed in the latest.
    workouts.last_mut().unwrap().completed_sets[0].actual_reps = 7;
    let a = account(workouts);
    let training = Training::new(&a, MONDAY, 0);
    let side = training.side(|w| w.session_id == "us");
    assert_eq!(side.sets, 6);
    assert_eq!(side.yapped_ms, 3 * 60_000);
    assert_eq!(side.planned_rest_seconds, 120);
    let (with, without) = (side.together.unwrap(), side.apart.unwrap());
    assert_eq!((with.rest_seconds, without.rest_seconds), (180, 120));
    assert_eq!((with.sets, without.sets), (2.0, 3.0));
    assert!((with.reps_done_percent - 47.0 / 48.0 * 100.0).abs() < 0.01);
    assert_eq!(without.reps_done_percent, 100.0);
    // Two workouts together are too few to compare.
    let two = training.side(|w| w.started_at_ms >= MONDAY - 2 * DAY_MS);
    assert_eq!(two.sets, 4);
    assert_eq!((two.together, two.apart), (None, None));
}

#[test]
fn every_achievement_has_its_words_and_its_plate_in_the_app() {
    const COPY: &str = include_str!("../../../app/copy.yaml");
    const NAMES: &str = include_str!("../../../app/lib/logic/achievements.dart");
    const PLATES: &str = include_str!("../../../app/lib/widgets/gym_bro/plate.dart");
    let a = account(vec![]);
    for key in Training::new(&a, MONDAY, 0).achievement_keys() {
        assert!(COPY.contains(&format!("\n  {key}:\n    name: ")), "{key}");
        assert!(NAMES.contains(&format!("'{key}' =>")), "{key}");
        assert!(PLATES.contains(&format!("'{key}': _Face(")), "{key}");
    }
}
