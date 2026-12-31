//! Each stat at its edges: where weeks and months turn over, streaks that
//! break or are still open this week, people just started, and too few
//! workouts to say.

use std::sync::Arc;

use super::*;
use crate::ids::derived_id;
use crate::pb::{BodyWeightReading, CompletedSet, ProposedSet};
use crate::program::{catalogue, Band, ProgramRef, Weekday};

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
            rest_seconds: rest_s as i32,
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
    // The groups are the programme's in the schema before.
    if account.program.small() {
        account.program = Program::builtin_before();
    }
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

/// What was shared in the sessions `ids`.
fn shared(ids: &[&str]) -> Shared {
    Shared {
        sessions: ids.iter().map(|id| id.to_string()).collect(),
        ..Default::default()
    }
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
    let s = page(&account(workouts), MONDAY + 5 * DAY_MS, &[]);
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
    let s = page(&account(workouts), MONDAY, &[]);
    assert_eq!(s.gym_days_this_month, 2);
    assert_eq!(s.first_trained_at_ms, first - DAY_MS);
    assert_eq!(month_of(day_of(first, 0)), (2026, 12));
    assert_eq!(month_of(day_of(first - DAY_MS, 0)), (2026, 11));
}

#[test]
fn a_workout_with_nothing_done_counts_for_nothing() {
    let mut empty = bench(MONDAY - DAY_MS, 100.0);
    empty.completed_sets.clear();
    let s = page(&account(vec![empty]), MONDAY, &[]);
    assert_eq!((s.gym_days_this_month, s.total_workouts), (0, 0));
    assert_eq!(s.first_trained_at_ms, 0);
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
    let s = page(&account(workouts), MONDAY, &[]);
    assert!(!s.huger_since_start);
    assert_eq!(s.lifts.len(), 2);
    for lift in &s.lifts {
        assert!((lift.percent - 10.0).abs() < 0.1, "{lift:?}");
        assert!(!lift.name.is_empty());
        // The line runs from the one max to the other.
        assert_eq!(lift.trend.first(), Some(&lift.from_max));
        assert_eq!(lift.trend.last(), Some(&lift.max));
    }
    assert!((s.huger_percent.unwrap() - 10.0).abs() < 0.1);
}

#[test]
fn a_new_lift_says_nothing_until_done_enough() {
    // Doubled while its weight was being found, over five sessions.
    let mut workouts = sessions("bench_press", 200, 7, &[100.0; 3]);
    workouts.extend(sessions("bench_press", 5, 7, &[105.0; 4]));
    let alone = stats(&account(workouts.clone()), MONDAY).huger_percent;
    workouts.extend(sessions("squat", 1, 5, &[60.0, 90.0, 110.0, 120.0, 125.0]));
    let s = page(&account(workouts), MONDAY, &[]);
    assert_eq!(s.lifts.len(), 1);
    assert_eq!(s.huger_percent, alone);
    // Six sessions, but all in ten days.
    let s = stats(&account(sessions("squat", 1, 2, &[100.0; 6])), MONDAY);
    assert_eq!(s.huger_percent, None);
}

/// As a lift's first sessions pass the six-month line one by one, its gain
/// goes on being from the middle of them.
#[test]
fn a_gain_does_not_lurch_as_the_first_sessions_age() {
    let a = account(sessions(
        "bench_press",
        0,
        3,
        &[60.0, 90.0, 110.0, 120.0, 125.0, 130.0, 130.0, 130.0],
    ));
    let first = MONDAY - 21 * DAY_MS;
    let gain = |days: i64| stats(&a, first + days * DAY_MS).huger_percent.unwrap();
    let before = gain(181);
    for days in [183, 186, 188] {
        assert!((gain(days) - before).abs() < 1e-3, "day {days}");
    }
}

/// Neither a mistyped set, whenever it was, nor a weight set by hand is
/// strength: the planner goes on from either, the page doesn't.
#[test]
fn only_what_was_lifted_moves_a_gain() {
    let steady = [100.0; 12];
    for (odd, at) in [(300.0, 5), (300.0, 9), (300.0, 11), (40.0, 0), (40.0, 6)] {
        let mut weights = steady;
        weights[at] = odd;
        let a = account(sessions("bench_press", 2, 7, &weights));
        let s = page(&a, MONDAY, &[]);
        assert_eq!(s.huger_percent, Some(0.0), "{odd} at {at}");
        assert_eq!(earned(&s, "lift_25"), 0, "{odd} at {at}");
    }
    let mut a = account(sessions("bench_press", 2, 7, &steady));
    a.overrides.insert(
        "bench_press".into(),
        crate::plan::Override {
            weight: 225.0,
            reps: 5,
            sets: None,
            at_ms: MONDAY - 40 * DAY_MS,
        },
    );
    assert_eq!(stats(&a, MONDAY).huger_percent, Some(0.0));
}

#[test]
fn a_lift_without_a_weight_is_listed_but_makes_no_one_huger() {
    let pull_ups = |added: f32| -> Vec<WorkoutRecord> {
        (0..6)
            .map(|i| {
                let reps = 8 + i as i32;
                let at = MONDAY - (6 - i) * WEEK;
                workout(at, &[("pull_up", added, reps); 3], 120, 120)
            })
            .collect()
    };
    let s = page(&account(pull_ups(0.0)), MONDAY, &[]);
    assert_eq!(s.lifts.len(), 1);
    assert!(s.lifts[0].bodyweight && s.lifts[0].percent > 0.0);
    assert_eq!(s.huger_percent, None);
    // With weight added its reps alone say nothing.
    let s = page(&account(pull_ups(25.0)), MONDAY, &[]);
    assert!(s.lifts.is_empty());
}

#[test]
fn a_lift_needs_a_max_at_both_ends() {
    // Not since six months ago, or done once: no gain to say.
    let mut workouts = sessions("bench_press", 250, 7, &[100.0; 6]);
    workouts.extend(sessions("squat", 10, 7, &[200.0]));
    let s = page(&account(workouts), MONDAY, &[]);
    assert_eq!(s.lifts.len(), 0);
    assert_eq!(s.huger_percent, None);
}

#[test]
fn under_six_months_is_huger_since_starting() {
    let since_start = |days: i64| {
        page(
            &account(vec![bench(MONDAY - days * DAY_MS, 100.0)]),
            MONDAY,
            &[],
        )
        .huger_since_start
    };
    assert!(since_start(181));
    assert!(!since_start(183));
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

/// Nobody chats for an hour between sets: the rest is left out.
#[test]
fn a_set_ticked_off_hours_later_is_no_rest() {
    let mut record = workout(MONDAY, &[("bench_press", 100.0, 8); 3], 60, 90);
    record.completed_sets[2].started_at_ms += 14 * HOUR;
    record.completed_sets[2].ended_at_ms += 14 * HOUR;
    let rests = Rests::of(&record);
    assert_eq!((rests.count, rests.over_ms), (1, 30_000));
}

/// Another app's file has no rests of its own: the import makes them up.
#[test]
fn an_imported_workout_says_nothing_of_rests_or_reps() {
    let mut workouts = daily(8, MONDAY - DAY_MS);
    for w in &mut workouts[..4] {
        for set in &mut w.proposed_sets {
            set.rest_seconds = 0;
        }
    }
    for w in &mut workouts[5..] {
        w.workout.session_id = "s".into();
    }
    let a = account(workouts);
    assert_eq!(Rests::of(&a.workouts[0]).ratio(), None);
    let (_, side) = Training::new(&a, MONDAY, 0).with(&shared(&["s"]));
    assert!(side.apart.is_none(), "one of their own apart is too few");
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

fn page(account: &Account, now_ms: i64, company: &[&Shared]) -> GymStats {
    opened(&Training::new(account, now_ms, 0), company)
}

/// The page with the drafted achievements on it too: their rules hold for
/// when one is picked.
fn opened(training: &Training, company: &[&Shared]) -> GymStats {
    let known = with(company);
    let mut all = training.owned(&known);
    all.extend(training.drafts(&known.company));
    GymStats {
        achievements: training.told(all),
        ..training.page(&known)
    }
}

fn with(company: &[&Shared]) -> Known {
    Known {
        company: company.iter().map(|s| (*s).clone()).collect(),
        ..Default::default()
    }
}

#[test]
fn only_the_owners_achievements_are_on_a_page() {
    let years = account(daily(400, MONDAY - DAY_MS));
    let all = Training::new(&years, MONDAY, 0)
        .page(&Known::default())
        .achievements;
    assert_eq!(all.len(), 47);
    let secret = all.iter().filter(|a| a.key.is_empty()).count();
    assert_eq!(secret, 6, "{all:?}");
    assert!(all.iter().all(|a| a.key != "workouts_10"));
}

#[test]
fn an_imported_workout_earns_nothing() {
    let imported = |mut r: WorkoutRecord| {
        r.workout.id = derived_id(&format!("import:{}", r.workout.started_at_ms), 0);
        r
    };
    let last = MONDAY - DAY_MS;
    let mut all: Vec<_> = daily(60, last - DAY_MS).into_iter().map(imported).collect();
    let s = page(&account(all.clone()), MONDAY, &[]);
    assert_eq!(s.total_workouts, 60, "they are still training");
    assert!(s
        .achievements
        .iter()
        .filter(|a| OWNERS.contains(&a.key.as_str()))
        .all(|a| a.earned_at_ms == 0 && a.have == 0));
    all.push(bench(last, 100.0));
    let s = page(&account(all), MONDAY, &[]);
    assert_eq!(earned(&s, "n00b"), last);
    assert_eq!(achievement(&s, "deciwerkout").unwrap().have, 1);
    // Named by its second, as they were before moments were in ms.
    let mut old = bench(last, 100.0);
    old.workout.id = derived_id(&format!("import:{}", last / 1000), 0);
    assert_eq!(earned(&page(&account(vec![old]), MONDAY, &[]), "n00b"), 0);
}
/// Those a page of training alone can say something of.
const OWNERS: [&str; 6] = [
    "n00b",
    "gainz",
    "streaker",
    "moon",
    "deciwerkout",
    "good_achievement",
];

#[test]
fn a_workout_counts_once_it_has_ended() {
    let mut going = bench(MONDAY - HOUR, 100.0);
    going.workout.ended_at_ms = 0;
    assert_eq!(earned(&page(&account(vec![going]), MONDAY, &[]), "n00b"), 0);
}

#[test]
fn one_workout_a_week_keeps_a_streak() {
    let weekly = |weeks: std::ops::Range<i64>| -> Vec<_> {
        weeks
            .rev()
            .map(|w| bench(MONDAY - w * WEEK, 100.0))
            .collect()
    };
    let s = page(&account(weekly(1..5)), MONDAY, &[]);
    assert_eq!(earned(&s, "streaker"), MONDAY - WEEK);
    assert_eq!(achievement(&s, "kilostreaker").unwrap().have, 4);
    let mut gap = weekly(5..8);
    gap.extend(weekly(1..4));
    assert_eq!(earned(&page(&account(gap), MONDAY, &[]), "streaker"), 0);
}

#[test]
fn gains_count_each_lift_that_made_them() {
    const LIFTS: [&str; 5] = [
        "bench_press",
        "squat",
        "deadlift",
        "overhead_press",
        "barbell_row",
    ];
    let all_of = |at_ms: i64, weight: f32, lifts: usize| {
        let sets: Vec<_> = LIFTS[..lifts].iter().map(|l| (*l, weight, 8)).collect();
        workout(at_ms, &sets, 120, 120)
    };
    let grew = |lifts: usize| {
        let at = |week: i64| MONDAY - week * WEEK;
        let mut done: Vec<_> = (7..10).rev().map(|w| all_of(at(w), 100.0, 5)).collect();
        done.extend((1..4).rev().map(|w| {
            let mut r = all_of(at(w), 100.0, 5);
            for (set, done) in r.proposed_sets.iter_mut().zip(&mut r.completed_sets) {
                if LIFTS[..lifts].contains(&set.exercise.as_str()) {
                    set.target_weight = 115.0;
                    done.actual_weight = 115.0;
                }
            }
            r
        }));
        page(&account(done), MONDAY, &[])
    };
    let four = grew(4);
    assert!(earned(&four, "gainz") > 0);
    assert_eq!(earned(&four, "diverse_gainz"), 0);
    assert_eq!(achievement(&four, "diverse_gainz").unwrap().have, 4);
    assert!(earned(&grew(5), "diverse_gainz") > 0);
    assert_eq!(earned(&grew(0), "gainz"), 0);
}

#[test]
fn lifting_yourself_takes_a_bodyweight() {
    let done = vec![workout(MONDAY - DAY_MS, &[("squat", 180.0, 3)], 60, 60)];
    let mut a = account(done);
    assert_eq!(earned(&page(&a, MONDAY, &[]), "squat_1_you"), 0);
    // 180 lb is 81.65 kg.
    a.body_weights = vec![BodyWeightReading {
        weight_kg: 81.6,
        measured_at_ms: MONDAY - WEEK,
        ..Default::default()
    }];
    let s = page(&a, MONDAY, &[]);
    assert_eq!(earned(&s, "squat_1_you"), MONDAY - DAY_MS);
    assert_eq!(achievement(&s, "squat_2_you").unwrap().have, 50);
    assert_eq!(earned(&s, "bench_1_you"), 0, "a squat is no bench");
}

#[test]
fn the_bar_alone_is_a_good_achievement() {
    let of = |lb: f32| {
        let done = vec![workout(MONDAY - DAY_MS, &[("bench_press", lb, 5)], 60, 60)];
        earned(&page(&account(done), MONDAY, &[]), "good_achievement")
    };
    assert!(of(45.0) > 0);
    assert!(of(44.092_45) > 0, "20 kg");
    assert_eq!(of(35.0), 0);
}

#[test]
fn a_workout_under_fifteen_minutes_is_quick() {
    let of = |sets: usize, minutes: i64| {
        let sets = vec![("bench_press", 100.0, 8); sets];
        let mut done = workout(MONDAY - DAY_MS, &sets, 60, 60);
        done.workout.ended_at_ms = done.workout.started_at_ms + minutes * 60_000;
        earned(&page(&account(vec![done]), MONDAY, &[]), "quiche") > 0
    };
    assert!(of(5, 14));
    assert!(!of(5, 15));
    assert!(!of(4, 14));
}

#[test]
fn two_plates_are_so_in_kilos_too() {
    let of = |lb: f32| page(&account(vec![bench(MONDAY - DAY_MS, lb)]), MONDAY, &[]);
    assert!(earned(&of(225.0), "gold_standard") > 0);
    assert!(earned(&of(220.462), "gold_standard") > 0, "100 kg");
    assert_eq!(earned(&of(220.0), "gold_standard"), 0);
    assert_eq!(achievement(&of(110.5), "gold_standard").unwrap().have, 50);
}

#[test]
fn twice_in_a_day_and_back_after_a_month() {
    let of = |hours: i64, key: &str| {
        let second = MONDAY - HOUR;
        let done = vec![bench(second - hours * HOUR, 100.0), bench(second, 100.0)];
        let won = earned(&page(&account(done), MONDAY, &[]), key);
        assert!(won == 0 || won == second, "the second one wins it");
        won > 0
    };
    assert!(of(3, "magic_pudding"));
    assert!(!of(24, "magic_pudding"));
    assert!(of(30 * 24, "prodigal_bro"));
    assert!(!of(29 * 24, "prodigal_bro"));
}

#[test]
fn ten_exercises_in_a_workout() {
    let lifts = [
        "squat",
        "bench_press",
        "deadlift",
        "overhead_press",
        "bicep_curl",
        "pull_up",
        "dip",
        "lat_pulldown",
        "leg_press",
        "leg_curl",
    ];
    let of = |lifts: &[&str]| {
        let sets: Vec<_> = lifts.iter().map(|l| (*l, 50.0, 8)).collect();
        let done = vec![workout(MONDAY - DAY_MS, &sets, 60, 60)];
        earned(&page(&account(done), MONDAY, &[]), "more_is_more") > 0
    };
    assert!(of(&lifts));
    assert!(!of(&[&lifts[..9], &lifts[..9]].concat()));
}

#[test]
fn a_single_at_the_max_it_had() {
    let before = bench(MONDAY - 3 * DAY_MS, 100.0);
    let a = account(vec![before.clone()]);
    let training = Training::new(&a, MONDAY, 0);
    let max = training.lifts[0].points[0].max;
    let of = |lift: &str, lb: f32, reps: i32| {
        let single = workout(MONDAY - DAY_MS, &[(lift, lb, reps)], 60, 60);
        earned(
            &page(&account(vec![before.clone(), single]), MONDAY, &[]),
            "benchmaxxing",
        ) > 0
    };
    assert!(of("bench_press", max, 1));
    assert!(of("bench_press", max + 10.0, 1));
    assert!(!of("bench_press", max - 5.0, 1));
    assert!(!of("bench_press", max, 2));
    assert!(!of("squat", max, 1));
    // With no session before it there is no max to be at.
    let alone = workout(MONDAY - DAY_MS, &[("bench_press", 500.0, 1)], 60, 60);
    assert_eq!(
        earned(&page(&account(vec![alone]), MONDAY, &[]), "benchmaxxing"),
        0
    );
}

#[test]
fn a_workout_all_for_one_thing() {
    let of = |lifts: &[&str], key: &str| {
        let sets: Vec<_> = lifts.iter().map(|l| (*l, 50.0, 8)).collect();
        let done = vec![workout(MONDAY - DAY_MS, &sets, 60, 60)];
        earned(&page(&account(done), MONDAY, &[]), key) > 0
    };
    assert!(of(&["sumo_deadlift", "trap_bar_deadlift"], "dat_ass"));
    assert!(!of(&["sumo_deadlift", "bench_press"], "dat_ass"));
    assert!(of(&["close_grip_bench_press"], "curls_for_da_boys"));
    assert!(!of(&["bench_press"], "curls_for_da_boys"));
}

#[test]
fn a_garage_sized_fish_finger() {
    let of = |lb: f32| {
        let done = vec![workout(MONDAY - DAY_MS, &[("squat", lb, 10); 10], 60, 60)];
        page(&account(done), MONDAY, &[])
    };
    assert!(earned(&of(183.0), "moon") > 0);
    let half = of(91.5);
    assert_eq!(achievement(&half, "moon").unwrap().have, 50);
}

#[test]
fn company_counts_everyone_in_the_same_workout() {
    let done = daily(2, MONDAY - DAY_MS);
    let (one, both) = (done[0].workout.id.clone(), done[1].workout.id.clone());
    let a = account(done);
    let shared = |ids: &[&String]| Shared {
        workouts: ids.iter().map(|id| (*id).clone()).collect(),
        ..Default::default()
    };
    let (x, y) = (shared(&[&one]), shared(&[&both]));
    let s = page(&a, MONDAY, &[&x, &x, &y, &y]);
    assert!(earned(&s, "ready_player_2") > 0);
    assert_eq!(earned(&s, "squad_goals"), 0, "four, but never at once");
    assert!(earned(&page(&a, MONDAY, &[&x; 4]), "squad_goals") > 0);
    assert_eq!(earned(&page(&a, MONDAY, &[&x; 9]), "influencer"), 0);
    assert!(earned(&page(&a, MONDAY, &[&x; 10]), "influencer") > 0);
}

#[test]
fn an_hour_of_yapping_takes_more_than_three_yaps() {
    // Each rest a minute, run over by `minutes` more.
    let of = |yaps: usize, minutes: i64| {
        let sets = vec![("bench_press", 100.0, 8); yaps + 1];
        let done = workout(MONDAY - DAY_MS, &sets, 60, 60 + minutes * 60);
        let s = page(&account(vec![done]), MONDAY, &[]);
        achievement(&s, "yapfessional").unwrap().clone()
    };
    assert!(of(5, 13).earned_at_ms > 0);
    assert_eq!(of(5, 12).earned_at_ms, 0, "an hour is not over one");
    assert_eq!(of(3, 50).earned_at_ms, 0);
    assert_eq!(of(1, 50).have, 33, "one counts for twenty minutes");
    // Left on after the last set.
    let mut left = bench(MONDAY - DAY_MS, 100.0);
    left.workout.ended_at_ms += 5 * HOUR;
    let s = page(&account(vec![left]), MONDAY, &[]);
    assert_eq!(achievement(&s, "yapfessional").unwrap().have, 0);
}

#[test]
fn birds_owls_and_holidays_are_on_the_askers_clock() {
    let won = |at_ms: i64, offset: i32| {
        let a = account(vec![bench(at_ms, 100.0)]);
        let all = Training::new(&a, at_ms + DAY_MS, offset)
            .page(&Known::default())
            .achievements;
        let mut keys: Vec<_> = all.into_iter().filter(|a| a.earned_at_ms > 0).collect();
        keys.retain(|a| ["huge_bird", "huge_owl", "gymmas", "new_year"].contains(&a.key.as_str()));
        let mut keys: Vec<_> = keys.into_iter().map(|a| a.key).collect();
        keys.sort();
        keys
    };
    let midnight = MONDAY - 12 * HOUR;
    let hours = |key: &str| -> Vec<i64> {
        let all = (0..24).filter(|h| won(midnight + h * HOUR, 0).contains(&key.to_string()));
        all.collect()
    };
    assert_eq!(hours("huge_bird"), [3, 4, 5]);
    assert_eq!(hours("huge_owl"), [0, 1, 2, 22, 23]);
    // MONDAY is 21 December.
    assert_eq!(won(MONDAY + 4 * DAY_MS, 0), ["gymmas"]);
    assert_eq!(won(MONDAY + 11 * DAY_MS, 0), ["new_year"]);
    let eve = MONDAY + 11 * DAY_MS - 14 * HOUR;
    assert_eq!(won(eve, 0), ["huge_owl"], "ten at night on the 31st");
    assert_eq!(
        won(eve, 3 * 3600),
        ["huge_owl", "new_year"],
        "one on the 1st"
    );
}

#[test]
fn a_thousand_pounds_between_three_lifts() {
    let one =
        |days: i64, lift: &str, lb: f32| workout(MONDAY - days * DAY_MS, &[(lift, lb, 1)], 60, 60);
    let of = |deadlift: f32| {
        let done = vec![
            one(5, "squat", 350.0),
            one(3, "bench_press", 250.0),
            one(2, "deadlift", deadlift),
        ];
        page(&account(done), MONDAY, &[])
    };
    assert_eq!(earned(&of(400.0), "da_club"), MONDAY - 2 * DAY_MS);
    let short = of(395.0);
    assert_eq!(earned(&short, "da_club"), 0);
    assert_eq!(achievement(&short, "da_club").unwrap().have, 99);
    // Two of them don't make it, however heavy.
    let two = vec![one(5, "squat", 600.0), one(3, "deadlift", 600.0)];
    assert_eq!(earned(&page(&account(two), MONDAY, &[]), "da_club"), 0);
}

#[test]
fn a_rep_missed_on_the_bench() {
    let of = |lift: &str, reps: i32, change: &dyn Fn(&mut ProposedSet)| {
        let mut done = workout(MONDAY - DAY_MS, &[(lift, 100.0, 5)], 60, 60);
        done.completed_sets[0].actual_reps = reps;
        change(&mut done.proposed_sets[0]);
        earned(&page(&account(vec![done]), MONDAY, &[]), "grim_spotter") > 0
    };
    assert!(of("bench_press", 4, &|_| ()));
    assert!(of("bench_press", 0, &|_| ()));
    assert!(!of("bench_press", 5, &|_| ()));
    assert!(!of("squat", 4, &|_| ()));
    assert!(!of("bench_press", 4, &|s| s.warmup = true));
    assert!(!of("bench_press", 4, &|s| s.calibration = true));
}

#[test]
fn a_lift_doubled_from_where_it_started() {
    let of = |lb: f32| {
        let mut done = sessions("bench_press", 60, 5, &[100.0; 8]);
        done.extend(sessions("bench_press", 15, 5, &[lb; 3]));
        earned(&page(&account(done), MONDAY, &[]), "infinite_growth") > 0
    };
    assert!(of(205.0));
    assert!(!of(190.0));
}

#[test]
fn the_same_bro_often_or_a_different_one_each_time() {
    let done = daily(25, MONDAY - DAY_MS);
    let ids: Vec<_> = done.iter().map(|r| r.workout.id.clone()).collect();
    let a = account(done);
    let shared = |ids: &[String]| Shared {
        workouts: ids.iter().cloned().collect(),
        ..Default::default()
    };
    let always = shared(&ids);
    let s = page(&a, MONDAY, &[&always]);
    assert_eq!(earned(&s, "best_gym_bros"), MONDAY - DAY_MS);
    assert_eq!(achievement(&s, "tour_de_france").unwrap().have, 1);
    let most = page(&a, MONDAY, &[&shared(&ids[1..])]);
    assert_eq!(achievement(&most, "best_gym_bros").unwrap().have, 24);
    // Ten people, a workout each: the tenth's wins it.
    let ten: Vec<_> = ids[..10]
        .iter()
        .map(|id| shared(std::slice::from_ref(id)))
        .collect();
    let s = page(&a, MONDAY, &ten.iter().collect::<Vec<_>>());
    assert_eq!(earned(&s, "tour_de_france"), MONDAY - 16 * DAY_MS);
    assert_eq!(earned(&s, "influencer"), 0, "never at once");
    let nine = page(&a, MONDAY, &ten[..9].iter().collect::<Vec<_>>());
    assert_eq!(earned(&nine, "tour_de_france"), 0);
}

#[test]
fn what_was_just_won_is_told_by_what_won_it() {
    let last = MONDAY - DAY_MS;
    let a = account(daily(10, last));
    let training = Training::new(&a, MONDAY, 0);
    let known = Known {
        emoji_changes: vec![1, 2, 3, 4],
        release_notes: vec![2],
        motivations: vec![5],
        quotes: vec![6],
        shares: vec![7],
        firsts: vec![format!("w{last}")],
        ..Default::default()
    };
    let keys = |won: Vec<crate::pb::Achievement>| {
        let mut keys: Vec<_> = won.into_iter().map(|a| a.key).collect();
        keys.sort();
        keys
    };
    assert_eq!(
        keys(training.won_in(&format!("w{last}"), &known)),
        ["deciwerkout", "first"]
    );
    assert_eq!(keys(training.won_at(3, &known)), ["picky"]);
    assert_eq!(keys(training.won_at(2, &known)), ["vibe_peruser"]);
    assert_eq!(keys(training.won_at(5, &known)), ["motivational_tweaker"]);
    assert_eq!(keys(training.won_at(6, &known)), ["no_llms_allowed"]);
    assert_eq!(keys(training.won_at(7, &known)), ["clout"]);
    assert!(training.won_at(4, &known).is_empty());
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
    // Its time is every workout's own split, as the menu adds up yours.
    let one = page(&account(daily(1, MONDAY - DAY_MS)), MONDAY, &[]);
    assert!(one.lifting_ms + one.resting_ms + one.yapping_ms > 0);
    assert_eq!(s.lifting_ms, 4 * one.lifting_ms);
    assert_eq!(s.resting_ms, 4 * one.resting_ms);
    assert_eq!(s.yapping_ms, 4 * one.yapping_ms);
    assert_eq!(s.total_ms, 4 * 450_000);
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
fn a_higher_muscle_target_takes_no_old_week_away() {
    let mut a = chest_only(account(three_a_week(&[1, 2, 3, 4])));
    let before = stats(&a, MONDAY + HOUR).muscle_streak_weeks;
    assert_eq!(before, 4);
    let mut program = (*a.program).clone();
    for m in &mut program.muscles {
        m.target = Some(Band { low: 50, high: 60 });
    }
    a.program = ProgramRef(Arc::new(program));
    assert_eq!(stats(&a, MONDAY + HOUR).muscle_streak_weeks, 4);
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
    let utc = opened(&Training::new(&a, at + DAY_MS, 0), &[]);
    assert_eq!((earned(&utc, "dawn"), earned(&utc, "christmas")), (at, at));
    // Five hours west it is still Christmas Eve, half past eleven.
    let west = opened(&Training::new(&a, at + DAY_MS, -5 * 3600), &[]);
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

/// The same workouts the page counts as together, one that doesn't know
/// its session included.
#[test]
fn training_with_others_is_by_the_workouts_they_shared() {
    let mut workouts = daily(25, MONDAY - DAY_MS);
    let mut most = Shared::default();
    for w in &mut workouts[1..] {
        w.workout.session_id = format!("s{}", w.workout.started_at_ms);
        most.sessions.insert(w.workout.session_id.clone());
    }
    most.workouts.insert(workouts[0].workout.id.clone());
    let last = shared(&[&workouts[24].workout.session_id]);
    let a = account(workouts);
    assert_eq!(Training::new(&a, MONDAY, 0).with(&most).0, 25);
    let s = page(&a, MONDAY, &[&last, &most]);
    assert_eq!(earned(&s, "bro_25"), MONDAY - DAY_MS);
    assert_eq!(earned(&s, "rack_4"), 0, "two others are three");
    let four = page(&a, MONDAY, &[&last, &most, &last]);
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
    // A lift taken out part-way: its sets were never going to be done.
    let last = workouts.last_mut().unwrap();
    last.proposed_sets.push(ProposedSet {
        id: "gone".into(),
        exercise: "squat".into(),
        target_reps: 5,
        cancelled: true,
        ..Default::default()
    });
    let a = account(workouts);
    let training = Training::new(&a, MONDAY, 0);
    let (together, side) = training.with(&shared(&["us"]));
    assert_eq!(together, 3);
    assert_eq!(side.sets, 6);
    assert_eq!(side.yapped_ms, 3 * 60_000);
    assert_eq!(side.planned_rest_seconds, 120);
    let (with, without) = (side.together.unwrap(), side.apart.unwrap());
    assert_eq!((with.rest_seconds, without.rest_seconds), (180, 120));
    assert_eq!((with.sets, without.sets), (2.0, 3.0));
    assert!((with.reps_done_percent.unwrap() - 47.0 / 48.0 * 100.0).abs() < 0.01);
    assert_eq!(without.reps_done_percent, Some(100.0));
    // Two workouts together are too few to compare.
    let lately = Shared {
        workouts: [1, 2].map(|d| format!("w{}", MONDAY - d * DAY_MS)).into(),
        ..Default::default()
    };
    let (_, two) = training.with(&lately);
    assert_eq!(two.sets, 4);
    assert_eq!((two.together, two.apart), (None, None));
}

#[test]
fn every_achievement_has_its_words_and_its_plate_in_the_app() {
    const COPY: &str = include_str!("../../../app/copy.yaml");
    const NAMES: &str = include_str!("../../../app/lib/logic/achievements.dart");
    const PLATES: &str = include_str!("../../../app/lib/widgets/gym_bro/plate.dart");
    const PICTURES: &str =
        include_str!("../../../app/lib/widgets/gym_bro/achievement_pictures.dart");
    let a = account(vec![]);
    for key in Training::new(&a, MONDAY, 0).achievement_keys() {
        assert!(COPY.contains(&format!("\n  {key}:\n    name: ")), "{key}");
        assert!(NAMES.contains(&format!("'{key}' =>")), "{key}");
        let drawn = [PLATES.replace("_Face(", "'''"), PICTURES.into()];
        assert!(
            drawn.iter().any(|d| d.contains(&format!("'{key}': '''"))),
            "{key}"
        );
    }
}

/// The year 2026, UTC.
const YEAR: std::ops::Range<i64> = 1_767_225_600_000..1_798_761_600_000;

fn year(account: &Account) -> crate::pb::GetYearResponse {
    Training::new(account, YEAR.end + DAY_MS, 0).year(YEAR)
}

#[test]
fn a_year_is_the_workouts_started_in_it() {
    let first = bench(YEAR.start, 100.0);
    let last = bench(YEAR.end - 1, 100.0);
    let mut open = bench(YEAR.start + DAY_MS, 100.0);
    open.workout.ended_at_ms = 0;
    let before = bench(YEAR.start - 1, 100.0);
    let after = bench(YEAR.end, 100.0);
    let y = year(&account(vec![before, first, open, last, after]));
    assert_eq!(y.started_at_ms, [YEAR.start, YEAR.end - 1]);
    assert_eq!((y.sets, y.volume), (6, 6.0 * 800.0));
    let most = y.most_done.unwrap();
    assert_eq!((most.exercise.as_str(), most.workouts), ("bench_press", 2));
}

#[test]
fn a_year_without_training_says_nothing() {
    assert_eq!(year(&Account::default()), Default::default());
    // Bodyweight alone weighs nothing, and has no best set.
    let y = year(&account(vec![workout(
        YEAR.start,
        &[("pull_up", 0.0, 9)],
        60,
        60,
    )]));
    assert_eq!((y.volume, y.bests.len(), y.grew), (0.0, 0, None));
}

#[test]
fn a_years_time_leaves_out_going_home() {
    // Four sets half a minute long: rested 2 minutes, then 5, then left.
    let mut w = workout(YEAR.start, &[("bench_press", 100.0, 5); 4], 120, 120);
    for (set, late) in [(2, 3), (3, 93)] {
        w.completed_sets[set].started_at_ms += late * 60_000;
        w.completed_sets[set].ended_at_ms += late * 60_000;
    }
    let second = w.completed_sets[1].ended_at_ms;
    let y = year(&account(vec![w]));
    let minutes = |m: f64| (m * 60_000.0) as i64;
    assert_eq!(y.lifting_ms, minutes(2.0));
    assert_eq!(y.gym_ms, minutes(9.0));
    assert_eq!(y.yapped_ms, minutes(3.0));
    assert_eq!(y.longest_rest_ms, minutes(5.0));
    assert_eq!(y.longest_rest_at_ms, second);
}

#[test]
fn a_years_growth_is_from_its_first_sessions_to_its_best() {
    let at = |week: i64| YEAR.start + week * WEEK;
    let weights = [100.0, 100.0, 105.0, 110.0, 120.0, 90.0];
    let sessions = weights.iter().zip(0..).map(|(&w, i)| bench(at(i), w));
    let y = year(&account(sessions.collect()));
    let grew = y.grew.unwrap();
    let (from, to) = (grew.from.unwrap(), grew.to.unwrap());
    assert_eq!((from.weight, from.at_ms), (100.0, at(0)));
    assert_eq!((to.weight, to.at_ms), (120.0, at(4)));
    assert_eq!(grew.weights, [100.0, 100.0, 105.0, 110.0, 120.0]);
    assert_eq!(grew.new_bests, 3);
    assert!((grew.percent - 20.0).abs() < 0.5, "{}", grew.percent);
    let best = &y.bests[0];
    assert_eq!((best.weight, best.reps), (120.0, 8));

    // Four sessions are too few to say.
    let few = (0..4).map(|i| bench(at(i), 100.0 + 5.0 * i as f32));
    assert_eq!(year(&account(few.collect())).grew, None);
    // Nor is getting weaker growth.
    let down = (0..6).map(|i| bench(at(i), 100.0 - 5.0 * i as f32));
    assert_eq!(year(&account(down.collect())).grew, None);
}

#[test]
fn a_years_achievements_are_those_earned_in_it() {
    let (early, late) = (YEAR.start - WEEK, YEAR.start + 5 * WEEK);
    let y = year(&account(vec![bench(early, 100.0), bench(late, 100.0)]));
    let keys: Vec<&str> = y.achievements.iter().map(|a| a.key.as_str()).collect();
    assert!(!keys.contains(&"n00b"), "earned the year before: {keys:?}");
    assert!(keys.contains(&"prodigal_bro"), "{keys:?}");
}

/// Squats and hinges never fill the inner thighs' group, so the streak
/// doesn't ask it: a week that fills the rest counts.
#[test]
fn the_muscle_streak_asks_nothing_of_the_inner_thighs() {
    let lifts = [
        "bench_press",
        "incline_bench_press",
        "barbell_row",
        "pull_up",
        "shrug",
        "lateral_raise",
        "face_pull",
        "rear_delt_fly",
        "barbell_curl",
        "overhead_tricep_extension",
        "squat",
        "leg_curl",
        "romanian_deadlift",
        "hip_thrust",
        "calf_raise",
        "crunch",
        "cable_wood_chop",
        "plank",
    ];
    let sets: Vec<(&str, f32, i32)> = lifts.iter().flat_map(|l| [(*l, 100.0, 8); 20]).collect();
    let week = |sets: &[(&str, f32, i32)]| {
        let mut account = account(vec![workout(MONDAY, sets, 120, 120)]);
        account.program = Program::builtin_small();
        small_muscle_weeks(&account, |_| 0).len()
    };
    let done = account(vec![workout(MONDAY, &sets, 120, 120)]);
    let each = crate::volume::sets_done(&Program::builtin_small(), &done.workouts, 0);
    let short: Vec<&str> = standard_groups()
        .iter()
        .filter(|g| g.on_home && !week_met(g.completion(&Program::builtin_small(), &each)))
        .map(|g| g.id.as_str())
        .collect();
    assert_eq!(short, [NOT_FOR_STREAK]);
    assert_eq!(week(&sets), 1);
    let no_calves: Vec<_> = sets
        .iter()
        .filter(|s| s.0 != "calf_raise")
        .copied()
        .collect();
    assert_eq!(week(&no_calves), 0, "every other group it asks for");
}

/// A week is met by the number they are shown: at an even 75% and at what
/// rounds up to it, not at what is shown as 74%.
#[test]
fn a_week_shown_as_met_is_met() {
    for (completion, shown, met) in [
        (0.7449, 74, false),
        (0.7451, 75, true),
        (0.7499, 75, true),
        (0.75, 75, true),
        (0.004, 1, false),
        (0.998, 99, true),
        (1.0, 100, true),
    ] {
        assert_eq!(percent_done(completion), shown, "{completion}");
        assert_eq!(week_met(completion), met, "{completion}");
    }
    // The streak too: every group well over but one, that one a hair either
    // side of the edge.
    let calves = standard_groups().iter().find(|g| g.id == "calves").unwrap();
    let week = |of_calves: f32| {
        let sets: BTreeMap<String, f32> = catalogue::muscles()
            .iter()
            .map(|m| {
                let share = if calves.holds(&m.id) { of_calves } else { 1.0 };
                (m.id.clone(), 10.0 * share)
            })
            .collect();
        met_by(&sets)
    };
    assert!(week(0.7451) && week(0.75));
    assert!(!week(0.7449));
}
