//! Each stat at its edges: where weeks and months turn over, streaks that
//! break or are still open this week, people just started, and too few
//! workouts to say.

use std::sync::Arc;

use super::*;
use crate::pb::{CompletedSet, ProposedSet};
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

/// The built-in programme, changed.
fn with_program(mut account: Account, change: impl FnOnce(&mut Program)) -> Account {
    let mut program = (*account.program).clone();
    change(&mut program);
    account.program = ProgramRef(Arc::new(program));
    account
}

fn stats(account: &Account, now_ms: i64) -> GymStats {
    gym_stats(account, now_ms, 0)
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

#[test]
fn huger_is_the_estimated_max_against_six_months_ago() {
    // Bench went 100 → 110 (eight months back, then a month back), squat
    // first done three months back and up since: both count, and nothing
    // in it is a weight.
    let workouts = vec![
        bench(MONDAY - 240 * DAY_MS, 100.0),
        bench(MONDAY - 30 * DAY_MS, 110.0),
        workout(MONDAY - 90 * DAY_MS, &[("squat", 200.0, 5); 3], 180, 180),
        workout(MONDAY - 20 * DAY_MS, &[("squat", 220.0, 5); 3], 180, 180),
    ];
    let a = account(workouts);
    let s = stats(&a, MONDAY);
    assert!(!s.huger_since_start);
    assert_eq!(s.lifts.len(), 2);
    let bench_gain = s
        .lifts
        .iter()
        .find(|l| l.exercise == "bench_press")
        .unwrap();
    let squat_gain = s.lifts.iter().find(|l| l.exercise == "squat").unwrap();
    assert!(bench_gain.percent > 0.0, "{bench_gain:?}");
    assert!(squat_gain.percent > 0.0, "{squat_gain:?}");
    assert!(!bench_gain.name.is_empty());
    let average = (bench_gain.percent + squat_gain.percent) / 2.0;
    assert!((s.huger_percent.unwrap() - average).abs() < 1e-4);
}

#[test]
fn a_lift_needs_a_max_at_both_ends() {
    // Done once, or not since six months ago: no gain to say.
    let workouts = vec![
        bench(MONDAY - 300 * DAY_MS, 100.0),
        bench(MONDAY - 250 * DAY_MS, 110.0),
        workout(MONDAY - 10 * DAY_MS, &[("squat", 200.0, 5); 3], 180, 180),
    ];
    let s = stats(&account(workouts), MONDAY);
    assert!(s.lifts.is_empty());
    assert_eq!(s.huger_percent, None);
}

#[test]
fn under_eight_weeks_is_huger_since_starting() {
    let workouts = vec![
        bench(MONDAY - 50 * DAY_MS, 100.0),
        bench(MONDAY - DAY_MS, 105.0),
    ];
    let s = stats(&account(workouts), MONDAY);
    assert!(s.huger_since_start);
    assert!(s.huger_percent.unwrap() > 0.0);
    let s = stats(&account(vec![bench(MONDAY - 57 * DAY_MS, 100.0)]), MONDAY);
    assert!(!s.huger_since_start);
}

#[test]
fn huger_since_teaming_up_starts_from_then() {
    let workouts = vec![
        bench(MONDAY - 100 * DAY_MS, 100.0),
        bench(MONDAY - 50 * DAY_MS, 100.0),
        bench(MONDAY - DAY_MS, 100.0),
    ];
    let a = account(workouts);
    // Flat since day 50: nothing gained since.
    let since = huger_since(&a, MONDAY - 50 * DAY_MS, MONDAY).unwrap();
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
    assert!((rest_over_prescribed(&record).unwrap() - 1.5).abs() < 1e-9);
    // A set done without being started: up to when it was done.
    record.completed_sets[1].started_at_ms = 0;
    assert!((rest_over_prescribed(&record).unwrap() - 2.0).abs() < 1e-9);
    // One set: no rest to say.
    record.completed_sets.pop();
    assert_eq!(rest_over_prescribed(&record), None);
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
