//! The plan's operations on a workout under way.

use super::*;
use crate::pb::Workout;

const SQUAT: &str = "squat";
const BENCH: &str = "bench_press";
const DEADLIFT: &str = "deadlift";

fn builtin() -> crate::program::ProgramRef {
    Program::builtin()
}

fn calibration_set(workout_id: &str, exercise: &str, weight: f32) -> ProposedSet {
    super::layout::calibration_set(&builtin(), workout_id, exercise, weight)
}

fn next_calibration_weight(exercise: &str, weight: f32, unit: AppWeightUnit) -> f32 {
    super::next_calibration_weight(&builtin(), exercise, weight, unit)
}

fn working_sets_after_calibration(
    workout_id: &str,
    decision: &ExerciseDecision,
    max: f32,
    unit: AppWeightUnit,
) -> Vec<ProposedSet> {
    super::working_sets_after_calibration(&builtin(), workout_id, decision, max, unit)
}

fn plan(exercise: &str, weight: f32, warmup: bool) -> ExerciseDecision {
    ExerciseDecision {
        exercise: exercise.to_string(),
        weight,
        sets: 3,
        reps: 6,
        rep_low: 5,
        rep_high: 8,
        rest_seconds: 180,
        warmups: warmup,
        ..Default::default()
    }
}

fn empty_workout() -> WorkoutRecord {
    WorkoutRecord::new(
        Workout {
            id: "w1".to_string(),
            name: "T".to_string(),
            started_at_ms: 1,
            ..Default::default()
        },
        vec![],
        vec![],
    )
}

fn test_ids() -> Ids {
    Ids::new(&uuid::Uuid::new_v4().to_string())
}

fn workout_with(plans: &[ExerciseDecision]) -> WorkoutRecord {
    let mut active = empty_workout();
    apply_add_exercises(&mut active, plans, AppWeightUnit::Lb, &mut test_ids()).unwrap();
    active
}

fn complete(active: &mut WorkoutRecord, proposed_id: &str) {
    active.completed_sets.push(CompletedSet {
        id: format!("c_{proposed_id}"),
        workout_id: "w1".to_string(),
        proposed_set_id: proposed_id.to_string(),
        actual_reps: 5,
        actual_weight: 0.0,
        ended_at_ms: 200,
        rest_until_ms: 0,
        ..Default::default()
    });
}

fn visible(active: &WorkoutRecord) -> Vec<&ProposedSet> {
    active
        .proposed_sets
        .iter()
        .filter(|s| !s.cancelled)
        .collect()
}

fn working<'a>(active: &'a WorkoutRecord, exercise: &str) -> Vec<&'a ProposedSet> {
    active
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == exercise && s.is_working() && !s.cancelled)
        .collect()
}

fn set_count(active: &mut WorkoutRecord, sets: i32, reps: i32) {
    apply_adjust_exercise_weight(
        active,
        &ExerciseAdjusted {
            workout_id: "w1".to_string(),
            exercise: SQUAT.to_string(),
            working_weight: 200.0,
            target_reps: reps,
            sets,
        },
        AppWeightUnit::Lb,
        &mut test_ids(),
        500,
    )
    .unwrap();
}

#[test]
fn more_sets_are_copies_after_the_last() {
    let mut active = workout_with(&[plan(SQUAT, 200.0, false), plan(BENCH, 135.0, false)]);
    set_count(&mut active, 5, 0);
    let sets = working(&active, SQUAT);
    assert_eq!(sets.len(), 5);
    assert!(sets
        .iter()
        .all(|s| s.target_weight == 200.0 && s.target_reps == 6));
    let ids: std::collections::HashSet<&str> = sets.iter().map(|s| s.id.as_str()).collect();
    assert_eq!(ids.len(), 5, "each new set has its own id");
    // Still one block: the squats come before the bench.
    let order: Vec<&str> = visible(&active)
        .iter()
        .map(|s| s.exercise.as_str())
        .collect();
    assert_eq!(
        order,
        [SQUAT, SQUAT, SQUAT, SQUAT, SQUAT, BENCH, BENCH, BENCH]
    );
    assert!(visible(&active)
        .iter()
        .enumerate()
        .all(|(i, s)| s.workout_order == i as i32));
}

#[test]
fn fewer_sets_cancels_the_last_undone_and_keeps_the_done() {
    let mut active = workout_with(&[plan(SQUAT, 200.0, false)]);
    let first = working(&active, SQUAT)[0].id.clone();
    let second = working(&active, SQUAT)[1].id.clone();
    complete(&mut active, &first);
    complete(&mut active, &second);
    set_count(&mut active, 1, 0);
    let left: Vec<String> = working(&active, SQUAT)
        .iter()
        .map(|s| s.id.clone())
        .collect();
    assert_eq!(
        left,
        [first, second],
        "a set already done is never taken away"
    );

    // Back up again: new sets, at the reps given with it.
    set_count(&mut active, 4, 8);
    let sets = working(&active, SQUAT);
    assert_eq!(sets.len(), 4);
    assert_eq!(sets[3].target_reps, 8);
}

#[test]
fn no_set_count_leaves_the_sets() {
    let mut active = workout_with(&[plan(SQUAT, 200.0, true)]);
    let before: Vec<String> = visible(&active).iter().map(|s| s.id.clone()).collect();
    set_count(&mut active, 0, 0);
    let after: Vec<String> = visible(&active).iter().map(|s| s.id.clone()).collect();
    assert_eq!(before.len(), after.len());
    assert_eq!(working(&active, SQUAT).len(), 3);
}

fn pending_warmup_weights(active: &WorkoutRecord, exercise: &str) -> Vec<f32> {
    let done = done_set_ids(&active.completed_sets);
    active
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == exercise && s.warmup && !s.cancelled && !done.contains(&s.id))
        .map(|s| s.target_weight)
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
        &mut test_ids(),
        5_000,
    )
    .unwrap();
}

#[test]
fn adjust_with_reps_sets_the_remaining_working_sets() {
    let mut active = workout_with(&[plan(SQUAT, 200.0, true)]);
    let first_working = visible(&active)
        .iter()
        .find(|s| !s.warmup)
        .unwrap()
        .id
        .clone();
    active.completed_sets.push(CompletedSet {
        id: "c1".to_string(),
        workout_id: "w1".to_string(),
        proposed_set_id: first_working.clone(),
        actual_reps: 6,
        actual_weight: 200.0,
        ended_at_ms: 2_000,
        ..Default::default()
    });
    apply_adjust_exercise_weight(
        &mut active,
        &ExerciseAdjusted {
            workout_id: "w1".to_string(),
            exercise: SQUAT.to_string(),
            working_weight: 210.0,
            target_reps: 4,
            sets: 0,
        },
        AppWeightUnit::Lb,
        &mut test_ids(),
        0,
    )
    .unwrap();
    let sets = visible(&active);
    for s in sets.iter().filter(|s| !s.warmup) {
        if s.id == first_working {
            assert_eq!(s.target_reps, 6, "a done set keeps its reps");
        } else {
            assert_eq!(s.target_reps, 4);
            assert!((s.target_weight - 210.0).abs() < 1e-3);
        }
    }
    assert!(
        sets.iter().filter(|s| s.warmup).all(|s| s.target_reps != 4),
        "warmups keep their ladder reps"
    );
}

// ── AddExercises ────────────────────────────────────────────────────────

#[test]
fn add_builds_a_block_with_warmups_first() {
    let active = workout_with(&[plan(SQUAT, 200.0, true)]);
    let sets = visible(&active);
    assert_eq!(sets.len(), 7, "4 warmups + 3 working");
    assert!(sets.iter().take(4).all(|s| s.warmup));
    assert!(sets.iter().skip(4).all(|s| !s.warmup));
    assert!(sets
        .iter()
        .filter(|s| !s.warmup)
        .all(|s| { (s.target_weight - 200.0).abs() < 1e-3 && s.target_reps == 6 }));
    // Warmups climb and stay under the working weight.
    let warmups: Vec<f32> = sets
        .iter()
        .filter(|s| s.warmup)
        .map(|s| s.target_weight)
        .collect();
    assert!(warmups.windows(2).all(|w| w[0] <= w[1]));
    assert!(warmups.iter().all(|&w| w < 200.0));
    // The last warmup rolls into the working set: working rest.
    let last_warmup = sets.iter().rfind(|s| s.warmup).unwrap();
    assert_eq!(last_warmup.rest_seconds, 180);
    assert_eq!(sets[0].rest_seconds, builtin().warmups.rest_seconds);
    // Orders are sequential.
    assert!(sets
        .iter()
        .enumerate()
        .all(|(i, s)| s.workout_order == i as i32));
}

#[test]
fn a_calibration_plan_is_one_rung() {
    let mut calibration = plan(SQUAT, 110.0, true);
    calibration.calibration = true;
    let active = workout_with(&[calibration, plan(BENCH, 100.0, false)]);
    let squat: Vec<&ProposedSet> = active
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == SQUAT)
        .collect();
    assert_eq!(
        squat.len(),
        1,
        "no ladder, no working sets: the ramp is the warmup"
    );
    let rung = squat[0];
    assert!(rung.calibration);
    assert!(!rung.warmup);
    assert_eq!(rung.target_reps, builtin().calibration.reps);
    assert_eq!(rung.target_weight, 110.0);
    assert_eq!(rung.rest_seconds, builtin().calibration.rest_seconds);
    assert_eq!(
        active.proposed_sets.len(),
        4,
        "the bench block is untouched"
    );
}

#[test]
fn the_next_rung_is_a_step_or_ten_percent_whichever_is_more() {
    let unit = AppWeightUnit::Lb;
    assert_eq!(
        next_calibration_weight(SQUAT, 45.0, unit),
        50.0,
        "a bar step"
    );
    assert_eq!(next_calibration_weight(SQUAT, 200.0, unit), 220.0, "10%");
    let raise = "lateral_raise";
    assert_eq!(
        next_calibration_weight(raise, 10.0, unit),
        12.5,
        "a dumbbell step"
    );
}

#[test]
fn working_sets_after_calibration_follow_the_decision_and_the_max() {
    let decision = plan(SQUAT, 45.0, true);
    let max = builtin().estimate.max_needed(95.0, 5, 3, false);
    let sets = working_sets_after_calibration("w1", &decision, max, AppWeightUnit::Lb);
    assert_eq!(sets.len(), 3, "the decision's sets");
    for set in &sets {
        assert_eq!((set.target_weight, set.target_reps), (95.0, 5));
        assert_eq!(set.rest_seconds, 180);
        assert!(set.is_working());
    }
}

/// Every block starts its lift's weight log with the decision.
#[test]
fn add_logs_each_decision() {
    let active = workout_with(&[plan(SQUAT, 200.0, true), plan(BENCH, 100.0, false)]);
    assert_eq!(active.exercise_logs.len(), 2);
    assert_eq!(active.decision(BENCH).unwrap().weight, 100.0);
    assert_eq!(active.planned_weight(SQUAT), 200.0);
}

#[test]
fn insert_sets_after_splices_ahead_of_the_following_block() {
    let mut active = workout_with(&[plan(SQUAT, 200.0, false), plan(BENCH, 100.0, false)]);
    let anchor = active.proposed_sets[0].id.clone();
    insert_sets_after(
        &mut active,
        &anchor,
        vec![calibration_set("w1", SQUAT, 50.0)],
    );
    assert_eq!(active.proposed_sets.len(), 7);
    assert!(active.proposed_sets[1].calibration);
    assert_eq!(active.proposed_sets[1].workout_order, 1);
    assert!(active.proposed_sets[4..]
        .iter()
        .all(|s| s.exercise == BENCH));
    assert!(active
        .proposed_sets
        .iter()
        .enumerate()
        .all(|(i, s)| s.workout_order == i as i32));

    // A missing anchor appends at the end rather than losing the sets.
    insert_sets_after(
        &mut active,
        "missing",
        vec![calibration_set("w1", SQUAT, 55.0)],
    );
    assert_eq!(active.proposed_sets.len(), 8);
    assert_eq!(active.proposed_sets[7].target_weight, 55.0);
}

#[test]
fn add_without_warmups_gets_none() {
    let active = workout_with(&[plan(SQUAT, 200.0, false)]);
    assert!(active.proposed_sets.iter().all(|s| !s.warmup));
    assert_eq!(active.proposed_sets.len(), 3);
}

#[test]
fn add_appends_after_the_existing_plan() {
    let mut active = workout_with(&[plan(SQUAT, 200.0, false)]);
    apply_add_exercises(
        &mut active,
        &[plan(BENCH, 135.0, false)],
        AppWeightUnit::Lb,
        &mut test_ids(),
    )
    .unwrap();
    let exercises: Vec<&str> = active
        .proposed_sets
        .iter()
        .map(|s| s.exercise.as_str())
        .collect();
    assert_eq!(exercises, vec![SQUAT, SQUAT, SQUAT, BENCH, BENCH, BENCH]);
}

#[test]
fn every_op_rejects_a_finished_workout() {
    let mut active = workout_with(&[plan(SQUAT, 200.0, true)]);
    active.workout.ended_at_ms = 9_999;
    assert!(apply_add_exercises(
        &mut active,
        &[plan(BENCH, 135.0, false)],
        AppWeightUnit::Lb,
        &mut test_ids(),
    )
    .is_err());
    assert!(apply_adjust_exercise_weight(
        &mut active,
        &ExerciseAdjusted {
            workout_id: "w1".to_string(),
            exercise: SQUAT.to_string(),
            working_weight: 100.0,
            target_reps: 0,
            sets: 0,
        },
        AppWeightUnit::Lb,
        &mut test_ids(),
        0,
    )
    .is_err());
    assert!(apply_remove_exercise(
        &mut active,
        &ExerciseRemoved {
            workout_id: "w1".to_string(),
            exercise: SQUAT.to_string(),
        },
    )
    .is_err());
    assert!(apply_reorder_exercises(
        &mut active,
        &ExercisesReordered {
            workout_id: "w1".to_string(),
            exercises: vec![SQUAT.to_string()],
        },
    )
    .is_err());
}

// ── AdjustExerciseWeight ────────────────────────────────────────────────

#[test]
fn adjust_moves_pending_working_sets_and_recalculates_warmups() {
    let mut active = workout_with(&[plan(SQUAT, 200.0, true)]);
    let before = pending_warmup_weights(&active, SQUAT);
    adjust(&mut active, SQUAT, 300.0);

    assert!(active
        .proposed_sets
        .iter()
        .filter(|s| !s.warmup)
        .all(|s| (s.target_weight - 300.0).abs() < 1e-3));
    let warmups = pending_warmup_weights(&active, SQUAT);
    assert_eq!(warmups.len(), 4, "a fresh ladder is 4 warmups");
    assert_ne!(warmups, before, "warmups follow the new weight");
    assert!(warmups.iter().all(|&w| w < 300.0));
    // Warmups still precede working sets, orders sequential.
    let sets = visible(&active);
    assert!(sets.iter().take(4).all(|s| s.warmup));
    assert!(sets
        .iter()
        .enumerate()
        .all(|(i, s)| s.workout_order == i as i32));
}

#[test]
fn adjust_keeps_completed_sets_and_recalculates_the_remaining_warmups() {
    let mut active = workout_with(&[plan(SQUAT, 200.0, true)]);
    let (wu1, wu2) = {
        let warmups: Vec<&ProposedSet> = active.proposed_sets.iter().filter(|s| s.warmup).collect();
        (warmups[0].id.clone(), warmups[1].id.clone())
    };
    complete(&mut active, &wu1);
    complete(&mut active, &wu2);
    adjust(&mut active, SQUAT, 300.0);

    // 2 done + 2 recalculated = 4, never doubled.
    let all_warmups: Vec<&ProposedSet> = active
        .proposed_sets
        .iter()
        .filter(|s| s.warmup && !s.cancelled)
        .collect();
    assert_eq!(all_warmups.len(), 4);
    let pending = pending_warmup_weights(&active, SQUAT);
    assert_eq!(pending.len(), 2, "the top two rungs were recalculated");
    assert!(pending.iter().all(|&w| w < 300.0));
    // The done rows are untouched.
    assert!(all_warmups.iter().any(|s| s.id == wu1));
    assert!(all_warmups.iter().any(|s| s.id == wu2));
}

#[test]
fn a_large_downward_adjust_drops_warmups_youve_passed() {
    let mut active = workout_with(&[plan(SQUAT, 200.0, true)]);
    let done_ids: Vec<String> = active
        .proposed_sets
        .iter()
        .filter(|s| s.warmup)
        .take(3)
        .map(|s| s.id.clone())
        .collect();
    let heaviest_done = active
        .proposed_sets
        .iter()
        .filter(|s| s.warmup)
        .take(3)
        .map(|s| s.target_weight)
        .fold(f32::MIN, f32::max);
    for id in &done_ids {
        complete(&mut active, id);
    }
    adjust(&mut active, SQUAT, 100.0);

    let pending = pending_warmup_weights(&active, SQUAT);
    assert!(
        pending.iter().all(|&w| w > heaviest_done),
        "no recalculated rung at/below one already done: {pending:?}"
    );
}

/// Complete a whole ladder, remove the exercise, add it again, then
/// adjust the weight. The earlier block's completed warmups must not
/// consume the fresh block's rungs — that would delete the new ladder
/// outright (the skip is derived from the pending count, not the
/// completed count).
#[test]
fn adjust_after_remove_and_re_add_keeps_the_fresh_ladder() {
    let mut active = workout_with(&[plan(SQUAT, 200.0, true)]);
    let (first_warmups, max_done): (Vec<String>, f32) = {
        let warmups: Vec<&ProposedSet> = active.proposed_sets.iter().filter(|s| s.warmup).collect();
        (
            warmups.iter().map(|s| s.id.clone()).collect(),
            warmups
                .iter()
                .map(|s| s.target_weight)
                .fold(f32::MIN, f32::max),
        )
    };
    for id in &first_warmups {
        complete(&mut active, id);
    }
    apply_remove_exercise(
        &mut active,
        &ExerciseRemoved {
            workout_id: "w1".to_string(),
            exercise: SQUAT.to_string(),
        },
    )
    .unwrap();
    apply_add_exercises(
        &mut active,
        &[plan(SQUAT, 200.0, true)],
        AppWeightUnit::Lb,
        &mut test_ids(),
    )
    .unwrap();
    adjust(&mut active, SQUAT, 400.0);

    let pending = pending_warmup_weights(&active, SQUAT);
    assert!(
        !pending.is_empty(),
        "the re-added block keeps a recalculated ladder"
    );
    assert!(
        pending.iter().all(|&w| w > max_done),
        "the surpassed-weight guard still applies: {pending:?}"
    );
}

#[test]
fn adjust_past_the_warmups_leaves_them_alone() {
    let mut active = workout_with(&[plan(SQUAT, 200.0, true)]);
    let warmup_ids: Vec<String> = active
        .proposed_sets
        .iter()
        .filter(|s| s.warmup)
        .map(|s| s.id.clone())
        .collect();
    for id in &warmup_ids {
        complete(&mut active, id);
    }
    let count_before = active.proposed_sets.len();
    adjust(&mut active, SQUAT, 250.0);

    assert_eq!(
        active.proposed_sets.len(),
        count_before,
        "no new rungs mid-lift"
    );
    assert!(active
        .proposed_sets
        .iter()
        .filter(|s| !s.warmup)
        .all(|s| (s.target_weight - 250.0).abs() < 1e-3));
}

#[test]
fn adjust_leaves_completed_working_sets_at_their_lifted_weight() {
    let mut active = workout_with(&[plan(SQUAT, 200.0, false)]);
    let first_working = active.proposed_sets[0].id.clone();
    complete(&mut active, &first_working);
    adjust(&mut active, SQUAT, 250.0);

    let done_set = active
        .proposed_sets
        .iter()
        .find(|s| s.id == first_working)
        .unwrap();
    assert!(
        (done_set.target_weight - 200.0).abs() < 1e-3,
        "history is history"
    );
    assert!(active
        .proposed_sets
        .iter()
        .filter(|s| s.id != first_working)
        .all(|s| (s.target_weight - 250.0).abs() < 1e-3));
}

#[test]
fn adjust_only_touches_its_own_exercise() {
    let mut active = workout_with(&[plan(SQUAT, 200.0, false), plan(BENCH, 135.0, false)]);
    adjust(&mut active, SQUAT, 250.0);
    assert!(active
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == BENCH)
        .all(|s| (s.target_weight - 135.0).abs() < 1e-3));
}

// ── RemoveExercise ──────────────────────────────────────────────────────

#[test]
fn remove_cancels_pending_sets_and_keeps_completed_ones() {
    let mut active = workout_with(&[plan(SQUAT, 200.0, false), plan(BENCH, 135.0, false)]);
    let first_squat = active.proposed_sets[0].id.clone();
    complete(&mut active, &first_squat);
    apply_remove_exercise(
        &mut active,
        &ExerciseRemoved {
            workout_id: "w1".to_string(),
            exercise: SQUAT.to_string(),
        },
    )
    .unwrap();

    let squat_sets: Vec<&ProposedSet> = active
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == SQUAT)
        .collect();
    assert!(squat_sets
        .iter()
        .filter(|s| s.id != first_squat)
        .all(|s| s.cancelled));
    assert!(
        !squat_sets
            .iter()
            .find(|s| s.id == first_squat)
            .unwrap()
            .cancelled
    );
    assert!(active
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == BENCH)
        .all(|s| !s.cancelled));
}

// ── ReorderExercises ────────────────────────────────────────────────────

#[test]
fn reorder_moves_whole_blocks_and_renumbers() {
    let mut active = workout_with(&[plan(SQUAT, 200.0, false), plan(BENCH, 135.0, false)]);
    apply_reorder_exercises(
        &mut active,
        &ExercisesReordered {
            workout_id: "w1".to_string(),
            exercises: vec![BENCH.to_string(), SQUAT.to_string()],
        },
    )
    .unwrap();
    let exercises: Vec<&str> = active
        .proposed_sets
        .iter()
        .map(|s| s.exercise.as_str())
        .collect();
    assert_eq!(exercises, vec![BENCH, BENCH, BENCH, SQUAT, SQUAT, SQUAT]);
    assert!(active
        .proposed_sets
        .iter()
        .enumerate()
        .all(|(i, s)| s.workout_order == i as i32));
}

#[test]
fn reorder_leaves_unlisted_exercises_after_the_listed_ones() {
    let mut active = workout_with(&[
        plan(SQUAT, 200.0, false),
        plan(BENCH, 135.0, false),
        plan(DEADLIFT, 100.0, false),
    ]);
    apply_reorder_exercises(
        &mut active,
        &ExercisesReordered {
            workout_id: "w1".to_string(),
            exercises: vec![DEADLIFT.to_string()],
        },
    )
    .unwrap();
    let exercises: Vec<&str> = active
        .proposed_sets
        .iter()
        .map(|s| s.exercise.as_str())
        .collect();
    assert_eq!(
        exercises,
        vec![DEADLIFT, DEADLIFT, DEADLIFT, SQUAT, SQUAT, SQUAT, BENCH, BENCH, BENCH]
    );
}
