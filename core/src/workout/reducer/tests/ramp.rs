//! The calibration ramp by the reps each rung gets: climbing, stepping
//! down, settling, and an append taken back.

use super::super::ramp::would_append;
use super::answers::answer;
use super::*;

// ── Calibration ramp ────────────────────────────────────────────────────

/// A squat rung at `weight` followed by another exercise's set, so the
/// splice point is observable.
pub(super) fn ramp_workout(weight: f32) -> WorkoutRecord {
    let mut rung = proposed("c1", 0, false);
    rung.calibration = true;
    rung.target_reps = 5;
    rung.target_weight = weight;
    rung.rest_seconds = 90;
    let mut other = proposed("b1", 1, false);
    other.exercise = "bench_press".to_string();
    let mut active = active_with(vec![rung, other]);
    active.exercise_logs.push(crate::pb::ExerciseLog {
        decision: Some(ramp_decision(weight)),
        ..Default::default()
    });
    active
}

/// A squat never done: 3 sets, a ramp from `weight`.
fn ramp_decision(weight: f32) -> crate::pb::ExerciseDecision {
    crate::pb::ExerciseDecision {
        exercise: "squat".to_string(),
        sets: 3,
        reps: 5,
        weight,
        rest_seconds: 180,
        warmups: true,
        rep_low: 5,
        rep_high: 8,
        calibration: true,
        ..Default::default()
    }
}

pub(super) fn causes(active: &WorkoutRecord) -> Vec<(WeightChangeCause, f32, f32)> {
    active.exercise_logs[0]
        .changes
        .iter()
        .map(|c| {
            (
                WeightChangeCause::try_from(c.cause).unwrap(),
                c.before,
                c.after,
            )
        })
        .collect()
}

pub(super) fn squat_sets(active: &WorkoutRecord) -> Vec<&ProposedSet> {
    active
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == "squat")
        .collect()
}

fn adjust(active: &mut WorkoutRecord, exercise: &str, weight: f32) {
    apply_adjust_exercise_weight(
        active,
        &ExerciseAdjusted {
            workout_id: "w1".to_string(),
            exercise: exercise.to_string(),
            working_weight: weight,
            target_reps: 0,
            sets: 0,
        },
        AppWeightUnit::Lb,
        &mut Ids::new(&Uuid::new_v4().to_string()),
        3_000,
    )
    .unwrap();
}

pub(super) fn uuid5(base: &str, n: usize) -> String {
    Uuid::new_v5(&Uuid::NAMESPACE_OID, format!("{base}:{n}").as_bytes()).to_string()
}

/// The squat sets after the first, as (weight, calibration).
pub(super) fn squat_plan(active: &WorkoutRecord) -> Vec<(f32, bool)> {
    squat_sets(active)
        .iter()
        .skip(1)
        .map(|s| (s.target_weight, s.calibration))
        .collect()
}

#[test]
fn a_full_rung_climbs_ahead_of_the_next_exercise() {
    let mut active = ramp_workout(45.0);
    complete(&mut active, "c1", 5, 2_000);
    answer(&mut active, "c1", RepsLeft::FivePlus);
    let done = done_id(&active, "c1");
    let next = &active.proposed_sets[1];
    assert!(next.calibration, "another rung");
    assert_eq!(next.target_weight, 50.0, "easy climbs");
    assert_eq!(next.id, uuid5(&done, 0), "derived from the done set");
    assert_eq!(
        active.proposed_sets[2].id, "b1",
        "spliced in ahead of bench"
    );
    assert_eq!(
        active.completed_sets[0].rest_until_ms, 32_000,
        "easy rests 30 s"
    );
}

#[test]
fn a_big_rung_climbs_on_easy() {
    let mut active = ramp_workout(200.0);
    complete(&mut active, "c1", 5, 2_000);
    answer(&mut active, "c1", RepsLeft::FivePlus);
    assert_eq!(active.proposed_sets[1].target_weight, 235.0);
}

/// A miss ends the ramp: the missed rung, a set to failure, gives the
/// max, and the decision's working sets are planned from it.
#[test]
fn a_miss_settles_from_the_max_the_rung_shows() {
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    answer(&mut active, "c1", RepsLeft::FivePlus);
    let rung2 = active.proposed_sets[1].id.clone();
    assert_eq!(active.proposed_sets[1].target_weight, 115.0);
    complete(&mut active, &rung2, 4, 2_200);
    let done2 = done_id(&active, &rung2);
    let working: Vec<&ProposedSet> = squat_sets(&active)
        .into_iter()
        .filter(|s| !s.calibration)
        .collect();
    assert_eq!(working.len(), 3, "the decision's sets");
    // 115 × 4 to failure shows a higher max; it settles to 105 × 5.
    for (n, set) in working.iter().enumerate() {
        assert_eq!((set.target_weight, set.target_reps), (105.0, 5));
        assert_eq!(set.id, uuid5(&done2, n));
        assert_eq!(set.rest_seconds, 180);
    }
    assert_eq!(active.proposed_sets.last().unwrap().id, "b1");
    assert_eq!(
        causes(&active),
        vec![
            (WeightChangeCause::CalibrationStep, 100.0, 115.0),
            (WeightChangeCause::CalibrationSettled, 115.0, 105.0),
        ]
    );
}

#[test]
fn a_first_rung_missed_settles_under_it() {
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 3, 2_000);
    // 100 × 3 shows 110: 85 covers 6 at the bottom of the range.
    assert_eq!(squat_plan(&active), vec![(85.0, false); 3]);
    assert_eq!(
        squat_sets(&active).last().unwrap().target_reps,
        6,
        "a rep more before the next plate"
    );
}

#[test]
fn the_sixth_rung_settles_whatever_it_did() {
    let mut active = ramp_workout(100.0);
    let mut at = 2_000;
    for _ in 0..Program::builtin().calibration.max_rungs {
        let rung = squat_sets(&active)
            .into_iter()
            .find(|s| {
                s.calibration
                    && !active
                        .completed_sets
                        .iter()
                        .any(|c| c.proposed_set_id == s.id)
            })
            .unwrap()
            .clone();
        complete(&mut active, &rung.id, 5, at);
        answer(&mut active, &rung.id, RepsLeft::FivePlus);
        at += 200;
    }
    let rungs: Vec<f32> = squat_sets(&active)
        .iter()
        .filter(|s| s.calibration)
        .map(|s| s.target_weight)
        .collect();
    assert_eq!(rungs.len(), Program::builtin().calibration.max_rungs);
    let top = *rungs.last().unwrap();
    // The last rung was answered Easy (five-plus reps left), so it settles
    // from that reserve, not a full rung's.
    let max = Program::builtin().estimate.shown_max(top, 5, 8.0, 1, false);
    let (weight, reps) = Program::builtin().choose(
        "squat",
        max,
        None,
        crate::plan::Shape {
            sets: 3,
            rep_low: 5,
            rep_high: 8,
        },
        AppWeightUnit::Lb,
    );
    let working: Vec<(f32, i32)> = squat_sets(&active)
        .iter()
        .filter(|s| !s.calibration)
        .map(|s| (s.target_weight, s.target_reps))
        .collect();
    assert_eq!(working, vec![(weight, reps); 3]);
}

// ── Too heavy: a rung under TOO_HEAVY_REPS steps the ramp down ──────

/// The calibration rung pending for the squat, if any.
fn pending_rung(active: &WorkoutRecord) -> Option<ProposedSet> {
    squat_sets(active)
        .into_iter()
        .find(|s| {
            s.calibration
                && !active
                    .completed_sets
                    .iter()
                    .any(|c| c.proposed_set_id == s.id)
        })
        .cloned()
}

/// 0, 1 or 2 reps: not a max, the next rung a fifth lighter (snapped
/// down to what loads), no question, a CALIBRATION_STEP down.
#[test]
fn too_few_reps_step_the_ramp_down_a_fifth() {
    for reps in 0..Program::builtin().calibration.too_heavy_reps {
        let mut active = ramp_workout(200.0);
        complete(&mut active, "c1", reps, 2_000);
        assert_eq!(squat_plan(&active), vec![(160.0, true)], "{reps} reps");
        assert_eq!(rung_question(&active), None, "{reps} reps: no question");
        assert_eq!(
            causes(&active),
            vec![(WeightChangeCause::CalibrationStep, 200.0, 160.0)]
        );
        assert_eq!(active.proposed_sets[2].id, "b1", "ahead of bench");
    }
    // 0.8 × 135 = 108 snaps down to 105.
    let mut active = ramp_workout(135.0);
    complete(&mut active, "c1", 1, 2_000);
    assert_eq!(squat_plan(&active), vec![(105.0, true)]);
}

/// Where a fifth lighter snaps back to the same weight, one step under
/// it; never under the empty bar.
#[test]
fn a_step_down_is_always_lighter_and_never_under_the_bar() {
    let step = |w: f32| {
        planning::stepped_down_calibration_weight(
            &Program::builtin(),
            "squat",
            w,
            None,
            AppWeightUnit::Lb,
        )
    };
    assert_eq!(step(50.0), Some(45.0), "0.8 × 50 is under the bar");
    assert_eq!(step(45.0), None, "nothing under the empty bar");
    // A stack in steps of 5: 0.8 × 5 = 4 snaps to 5, the same weight.
    let press = "leg_press";
    let machine = |w: f32| {
        planning::stepped_down_calibration_weight(
            &Program::builtin(),
            press,
            w,
            None,
            AppWeightUnit::Lb,
        )
    };
    assert_eq!(machine(10.0), Some(5.0));
    assert_eq!(machine(5.0), None);
    for w in [50.0, 95.0, 135.0, 225.0, 315.0] {
        let down = step(w).unwrap();
        assert!(down < w && down >= 45.0, "{w} → {down}");
    }
    // Kilograms: 0.8 × 100 kg = 80 kg.
    let kg = crate::weight_units::kg_to_pounds;
    let down = planning::stepped_down_calibration_weight(
        &Program::builtin(),
        "squat",
        kg(100.0),
        None,
        AppWeightUnit::Kg,
    )
    .unwrap();
    assert!((crate::weight_units::pounds_to_kg(down) - 80.0).abs() < 0.01);
}

/// A too-heavy rung on the empty bar has nothing lighter to try: the
/// ramp settles from it as a set to failure of at least one rep.
#[test]
fn too_heavy_on_the_bar_settles() {
    let mut active = ramp_workout(45.0);
    complete(&mut active, "c1", 0, 2_000);
    assert!(squat_plan(&active).iter().all(|(_, rung)| !rung));
    assert_eq!(squat_plan(&active).len(), 3);
}

/// 3 or 4 reps settle the ramp, as a miss always did.
#[test]
fn three_or_four_reps_settle() {
    for reps in [3, 4] {
        let mut active = ramp_workout(200.0);
        complete(&mut active, "c1", reps, 2_000);
        let plan = squat_plan(&active);
        assert_eq!(plan.len(), 3, "{reps} reps");
        assert!(plan.iter().all(|(_, rung)| !rung), "{reps} reps");
    }
}

/// A step down then a full rung: the question is asked, as on any full
/// rung, and the ramp climbs from there.
#[test]
fn a_full_rung_after_a_step_down_asks() {
    let mut active = ramp_workout(200.0);
    complete(&mut active, "c1", 0, 2_000);
    let rung2 = pending_rung(&active).unwrap();
    complete(&mut active, &rung2.id, 5, 2_200);
    assert_eq!(rung_question(&active).as_deref(), Some(rung2.id.as_str()));
    answer(&mut active, &rung2.id, RepsLeft::FivePlus);
    assert_eq!(
        pending_rung(&active).unwrap().target_weight,
        190.0,
        "easy climbs from 160"
    );
}

/// A step down then a 3–4 miss: the working sets come from that rung,
/// not the too-heavy one.
#[test]
fn a_miss_after_a_step_down_settles_from_it() {
    let mut active = ramp_workout(200.0);
    complete(&mut active, "c1", 1, 2_000);
    let rung2 = pending_rung(&active).unwrap();
    complete(&mut active, &rung2.id, 4, 2_200);
    let decision = ramp_decision(200.0);
    let want = planning::working_sets_after_calibration(
        &Program::builtin(),
        "w1",
        &decision,
        Program::builtin()
            .estimate
            .shown_max(160.0, 4, 0.0, 1, false),
        AppWeightUnit::Lb,
    );
    let working: Vec<(f32, i32)> = squat_sets(&active)
        .iter()
        .filter(|s| !s.calibration)
        .map(|s| (s.target_weight, s.target_reps))
        .collect();
    let want: Vec<(f32, i32)> = want
        .iter()
        .map(|s| (s.target_weight, s.target_reps))
        .collect();
    assert_eq!(working, want);
    assert_eq!(
        causes(&active),
        vec![
            (WeightChangeCause::CalibrationStep, 200.0, 160.0),
            (WeightChangeCause::CalibrationSettled, 160.0, want[0].0),
        ]
    );
}

/// Too heavy after a rung done in full: the step down never goes back
/// to or under that rung, it splits the gap; with nothing loadable
/// between, the ramp settles from the full rung.
#[test]
fn a_step_down_stays_over_a_full_rung() {
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    answer(&mut active, "c1", RepsLeft::FivePlus);
    let rung2 = pending_rung(&active).unwrap();
    assert_eq!(rung2.target_weight, 115.0);
    complete(&mut active, &rung2.id, 2, 2_200);
    assert_eq!(
        pending_rung(&active).unwrap().target_weight,
        105.0,
        "steps down but stays over the 100 done in full"
    );

    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    answer(&mut active, "c1", RepsLeft::FivePlus);
    let rung2 = pending_rung(&active).unwrap();
    adjust(&mut active, "squat", 105.0);
    let rung2 = squat_sets(&active)
        .into_iter()
        .find(|s| s.id == rung2.id)
        .unwrap()
        .clone();
    assert_eq!(rung2.target_weight, 105.0);
    complete(&mut active, &rung2.id, 0, 2_200);
    // Settled from the 100 done in full, capped by the 105 it failed.
    let max = Program::builtin()
        .estimate
        .shown_max(100.0, 5, 1.0, 1, false)
        .min(
            Program::builtin()
                .estimate
                .shown_max(105.0, 1, 0.0, 1, false),
        );
    let want = planning::working_sets_after_calibration(
        &Program::builtin(),
        "w1",
        &ramp_decision(100.0),
        max,
        AppWeightUnit::Lb,
    );
    let working: Vec<(f32, i32)> = squat_sets(&active)
        .iter()
        .filter(|s| !s.calibration)
        .map(|s| (s.target_weight, s.target_reps))
        .collect();
    assert_eq!(working.len(), 3, "settled from the 100 done in full");
    assert_eq!(working[0], (want[0].target_weight, want[0].target_reps));
}

/// The sixth rung too heavy: the ramp can go no further, so it settles
/// from that rung as best it can — a set to failure, at least one rep.
#[test]
fn a_too_heavy_sixth_rung_settles() {
    let mut active = ramp_workout(300.0);
    let mut at = 2_000;
    for n in 0..Program::builtin().calibration.max_rungs {
        let rung = pending_rung(&active).unwrap();
        complete(&mut active, &rung.id, 0, at);
        at += 200;
        let rungs = squat_sets(&active).iter().filter(|s| s.calibration).count();
        if n + 1 < Program::builtin().calibration.max_rungs {
            assert_eq!(rungs, n + 2, "rung {} steps down", n + 1);
        }
    }
    let rungs: Vec<f32> = squat_sets(&active)
        .iter()
        .filter(|s| s.calibration)
        .map(|s| s.target_weight)
        .collect();
    assert_eq!(rungs.len(), Program::builtin().calibration.max_rungs);
    assert!(rungs.windows(2).all(|w| w[1] < w[0]), "{rungs:?}");
    let last = *rungs.last().unwrap();
    let want = planning::working_sets_after_calibration(
        &Program::builtin(),
        "w1",
        &ramp_decision(300.0),
        Program::builtin()
            .estimate
            .shown_max(last, 1, 0.0, 1, false),
        AppWeightUnit::Lb,
    );
    let working: Vec<(f32, i32)> = squat_sets(&active)
        .iter()
        .filter(|s| !s.calibration)
        .map(|s| (s.target_weight, s.target_reps))
        .collect();
    assert_eq!(working.len(), 3);
    assert_eq!(working[0], (want[0].target_weight, want[0].target_reps));
}

/// Corrections either way re-settle by the same rules: a too-heavy rung
/// corrected to 3 settles, and back to 2 steps down again; a 3-rep rung
/// corrected to 2 steps down.
#[test]
fn correcting_a_too_heavy_rung_resettles_it() {
    let mut active = ramp_workout(200.0);
    complete(&mut active, "c1", 2, 2_000);
    let done = done_id(&active, "c1");
    assert_eq!(squat_plan(&active), vec![(160.0, true)]);
    edit(&mut active, &done, 3, 200.0);
    let plan = squat_plan(&active);
    assert_eq!(plan.len(), 3);
    assert!(plan.iter().all(|(_, rung)| !rung), "settled at 3");
    assert_eq!(
        causes(&active)
            .iter()
            .filter(|c| c.0 == WeightChangeCause::CalibrationStep)
            .count(),
        0,
        "the step down it took back is gone from the log"
    );
    edit(&mut active, &done, 2, 200.0);
    assert_eq!(squat_plan(&active), vec![(160.0, true)], "and back");

    let mut active = ramp_workout(200.0);
    complete(&mut active, "c1", 4, 2_000);
    let done = done_id(&active, "c1");
    edit(&mut active, &done, 1, 200.0);
    assert_eq!(squat_plan(&active), vec![(160.0, true)]);
}

/// Tapping a rep off a rung after Done (the way a miss is recorded)
/// settles it again — while nothing after it has been lifted.
#[test]
fn tapping_a_rep_off_a_rung_settles_it() {
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    assert_eq!(squat_plan(&active), vec![], "waits for its answer");
    let done = done_id(&active, "c1");
    // Tapping a rep off records a miss: the ramp settles from it.
    edit(&mut active, &done, 4, 100.0);
    assert_eq!(squat_plan(&active), vec![(90.0, false); 3]);
    assert_eq!(
        causes(&active),
        vec![(WeightChangeCause::CalibrationSettled, 100.0, 90.0)],
    );
    // Back to a full rung: it waits for its answer again.
    edit(&mut active, &done, 5, 100.0);
    assert_eq!(squat_plan(&active), vec![], "waits again");
    assert_eq!(rung_question(&active).as_deref(), Some("c1"), "asks again");
}

#[test]
fn a_rung_stands_once_a_set_after_it_is_lifted() {
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    answer(&mut active, "c1", RepsLeft::FivePlus);
    let rung2 = active.proposed_sets[1].id.clone();
    complete(&mut active, &rung2, 5, 2_200);
    let plan = squat_plan(&active);
    let done = done_id(&active, "c1");
    edit(&mut active, &done, 4, 100.0);
    assert_eq!(squat_plan(&active), plan);
}

/// Once a working set the rung settled is lifted, correcting the rung
/// leaves the plan, and that set, where they are.
#[test]
fn a_settled_set_lifted_keeps_the_rung_settled() {
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 3, 2_000);
    let first = active.proposed_sets[1].id.clone();
    complete(&mut active, &first, 5, 2_200);
    let plan = squat_plan(&active);
    let done = done_id(&active, "c1");
    edit(&mut active, &done, 5, 100.0);
    assert_eq!(squat_plan(&active), plan);
    assert!(active.completed_sets.iter().all(|c| active
        .proposed_sets
        .iter()
        .any(|s| s.id == c.proposed_set_id)));
}

/// A weight typed mid-ramp moves the pending rung there: it is still a
/// rung, with its id, and the ramp goes on from it.
#[test]
fn typing_a_weight_mid_ramp_moves_the_pending_rung() {
    let mut active = ramp_workout(45.0);
    complete(&mut active, "c1", 5, 2_000);
    answer(&mut active, "c1", RepsLeft::FivePlus);
    let pending_rung = active.proposed_sets[1].id.clone();
    assert!(active.proposed_sets[1].calibration);

    adjust(&mut active, "squat", 100.0);
    let squat = squat_sets(&active);
    assert_eq!(squat.len(), 2, "the done rung and the pending one");
    assert_eq!(squat[1].id, pending_rung, "the same rung");
    assert!(squat[1].calibration, "still ramping");
    assert_eq!(squat[1].target_weight, 100.0);
    assert_eq!(
        active.proposed_sets.last().unwrap().id,
        "b1",
        "other exercises stay behind"
    );
    assert_eq!(
        causes(&active).last(),
        Some(&(WeightChangeCause::UserAdjust, 50.0, 100.0))
    );
}

/// Fixing a done set's weight is a correction on the log; fixing only
/// its reps is not a weight change.
#[test]
fn a_fixed_weight_is_a_correction() {
    let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
    active.exercise_logs.push(crate::pb::ExerciseLog {
        decision: Some(crate::pb::ExerciseDecision {
            exercise: "squat".to_string(),
            weight: 135.0,
            ..Default::default()
        }),
        ..Default::default()
    });
    complete(&mut active, "s1", 5, 2_000);
    let id = done_id(&active, "s1");
    edit(&mut active, &id, 4, 135.0);
    assert!(causes(&active).is_empty());
    edit(&mut active, &id, 4, 125.0);
    assert_eq!(
        causes(&active),
        vec![(WeightChangeCause::Correction, 135.0, 125.0)]
    );
    let change = &active.exercise_logs[0].changes[0];
    assert_eq!((change.at_ms, change.from_set_id.as_str()), (9_000, "s1"));
    assert_eq!(
        active.planned_weight("squat"),
        135.0,
        "the plan's weight stands"
    );
}

#[test]
fn adjusting_without_a_pending_rung_is_unchanged() {
    let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
    complete(&mut active, "s1", 5, 2_000);
    adjust(&mut active, "squat", 102.0);
    let ids: Vec<&str> = active.proposed_sets.iter().map(|s| s.id.as_str()).collect();
    assert_eq!(ids, vec!["s1", "s2"], "no sets added or removed");
    assert_eq!(
        active.proposed_sets[0].target_weight, 135.0,
        "done set untouched"
    );
    assert_eq!(
        active.proposed_sets[1].target_weight, 102.0,
        "moved in place, as before"
    );
}

#[test]
fn done_twice_on_the_same_set_is_a_no_op() {
    let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
    complete(&mut active, "s1", 5, 2_000);
    let before = active.completed_sets.clone();
    complete(&mut active, "s1", 3, 2_050);
    assert_eq!(active.completed_sets, before, "one row, untouched");
}

/// Undoing a rung takes back the rung it appended, so doing it again
/// appends one, not a second.
#[test]
fn an_undone_rung_takes_back_its_append() {
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    answer(&mut active, "c1", RepsLeft::FivePlus);
    assert_eq!(squat_plan(&active), vec![(115.0, true)], "climbed on easy");
    let done = done_id(&active, "c1");
    apply_delete_completed_set_to_active(
        &mut active,
        &SetUndone {
            workout_id: "w1".to_string(),
            completed_set_id: done,
        },
        AppWeightUnit::Lb,
        0,
    );
    assert_eq!(squat_plan(&active), Vec::<(f32, bool)>::new());
    assert!(causes(&active).is_empty(), "and its log entry");
    complete(&mut active, "c1", 5, 2_100);
    answer(&mut active, "c1", RepsLeft::FivePlus);
    assert_eq!(squat_plan(&active), vec![(115.0, true)], "appends once");
}

/// Two rungs of the squat, the first stamped later than all after it (a
/// watch's clock running ahead), with another lift's set done after each.
fn rungs_stamped_out_of_order(done_in_order: bool) -> WorkoutRecord {
    let mut active = ramp_workout(100.0);
    active.done_in_order = done_in_order;
    let mut other = proposed("b2", 2, false);
    other.exercise = "bench_press".to_string();
    active.proposed_sets.push(other);
    complete(&mut active, "c1", 5, 9_000);
    complete(&mut active, "b1", 5, 2_100);
    let rung2 = pending_rung(&active).unwrap();
    complete(&mut active, &rung2.id, 5, 2_200);
    active
}

/// The clock says the first rung was done last. The one done last is asked
/// about, and passing it over adds the rung after it: no set is planned
/// twice, and the lift goes on.
#[test]
fn a_rung_stamped_late_settles_once() {
    let mut active = rungs_stamped_out_of_order(true);
    let rung2 = squat_sets(&active)[1].clone();
    assert_eq!(rung_question(&active).as_deref(), Some(rung2.id.as_str()));
    complete(&mut active, "b2", 5, 2_300);
    let sets = squat_sets(&active);
    assert_eq!(sets.len(), 3, "three rungs, each once");
    let ids: std::collections::BTreeSet<&str> = sets.iter().map(|s| s.id.as_str()).collect();
    assert_eq!(ids.len(), 3);
    let rung3 = pending_rung(&active).unwrap();
    assert!(rung3.target_weight > rung2.target_weight);
    assert_eq!(rung_question(&active), None);

    // Stamped in order it comes to the same sets.
    let weights =
        |w: &WorkoutRecord| -> Vec<f32> { squat_sets(w).iter().map(|s| s.target_weight).collect() };
    let mut usual = ramp_workout(100.0);
    complete(&mut usual, "c1", 5, 2_000);
    complete(&mut usual, "b1", 5, 2_100);
    let next = pending_rung(&usual).unwrap();
    complete(&mut usual, &next.id, 5, 2_200);
    let mut other = proposed("b2", 9, false);
    other.exercise = "bench_press".to_string();
    usual.proposed_sets.push(other);
    complete(&mut usual, "b2", 5, 2_300);
    assert_eq!(weights(&active), weights(&usual));
}

/// A workout started before keeps what it folded to: sets were logged on
/// its twin, and a different fold would lose them.
#[test]
fn a_workout_from_before_folds_as_it_did() {
    let mut active = rungs_stamped_out_of_order(false);
    assert_eq!(rung_question(&active).as_deref(), Some("c1"));
    complete(&mut active, "b2", 5, 2_300);
    let sets = squat_sets(&active);
    assert_eq!(sets.len(), 3);
    assert!(
        sets.iter().filter(|s| s.id == sets[1].id).count() == 2,
        "twins"
    );
}

/// The rungs left to do taken off, then the done rung's reps corrected:
/// what it added before isn't added again.
#[test]
fn a_correction_adds_nothing_twice() {
    let mut active = ramp_workout(100.0);
    active.done_in_order = true;
    complete(&mut active, "c1", 5, 2_000);
    complete(&mut active, "b1", 5, 2_100);
    active.proposed_sets[1].cancelled = true;
    let sets = active.proposed_sets.clone();
    let done = done_id(&active, "c1");
    settle_rung(&mut active, &done, AppWeightUnit::Lb, 2_200);
    assert_eq!(active.proposed_sets, sets);
}

/// A carry's ramp tries the distance it starts at, reads under three fifths
/// of it as too heavy, and settles on a round distance.
#[test]
fn a_carrys_ramp_goes_its_distance() {
    a_ramp_goes_as_long_as_the_lift("goblet_carry", crate::pb::Measure::Metres);
}

/// A hold's the same, by its seconds: five of them say nothing of twenty.
#[test]
fn a_holds_ramp_lasts_its_time() {
    for hold in ["barbell_hold", "farmers_hold", "plate_pinch"] {
        a_ramp_goes_as_long_as_the_lift(hold, crate::pb::Measure::Seconds);
    }
}

fn a_ramp_goes_as_long_as_the_lift(lift: &str, measure: crate::pb::Measure) {
    let program = crate::program::Program::builtin_small();
    let decision = crate::pb::ExerciseDecision {
        exercise: lift.to_string(),
        rep_low: 20,
        rep_high: 40,
        progression_kind: "double".to_string(),
        measure: measure as i32,
        ..ramp_decision(50.0)
    };
    let lb = AppWeightUnit::Lb;
    let mut rung = planning::rung(&program, "w1", &decision, 50.0);
    assert_eq!(rung.target_reps, 20);
    rung.id = "r1".to_string();
    let after = |metres: i32, answer: RepsLeft| {
        let done = CompletedSet {
            id: "d1".to_string(),
            proposed_set_id: "r1".to_string(),
            actual_reps: metres,
            actual_weight: 50.0,
            ended_at_ms: 1,
            reps_left: answer as i32,
            ..Default::default()
        };
        let sets = std::slice::from_ref(&rung);
        would_append(&program, sets, &[done], &rung, "d1", &decision, lb)
    };
    let up = after(20, RepsLeft::Unspecified);
    assert!(up[0].calibration && up[0].target_weight > 50.0);
    assert_eq!(up[0].target_reps, 20);
    let down = after(11, RepsLeft::Unspecified);
    assert!(down[0].calibration && down[0].target_weight < 50.0);
    for settled in [
        after(12, RepsLeft::Unspecified),
        after(17, RepsLeft::Unspecified),
        after(20, RepsLeft::ZeroToOne),
        after(20, RepsLeft::JustRight),
    ] {
        assert_eq!(settled.len(), 3);
        assert!(!settled[0].calibration);
        assert_eq!(settled[0].target_reps % 5, 0);
        assert!((20..=40).contains(&settled[0].target_reps));
        assert!(settled[0].target_weight <= 50.0);
    }
}
