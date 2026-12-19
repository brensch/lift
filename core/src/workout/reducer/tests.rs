//! The transitions of a workout's sets, and the state each leaves.

use super::questions::{effort_question, rung_question};
use super::state::*;
use super::*;
use crate::pb::Workout;
use uuid::Uuid;

mod answers;
mod ramp;

fn proposed(id: &str, order: i32, warmup: bool) -> ProposedSet {
    ProposedSet {
        id: id.to_string(),
        workout_id: "w1".to_string(),
        workout_order: order,
        exercise: "squat".to_string(),
        target_reps: 5,
        target_weight: 135.0,
        warmup,
        rest_seconds: 180,
        cancelled: false,
        calibration: false,
        skipped: false,
        ..Default::default()
    }
}

fn active_with(sets: Vec<ProposedSet>) -> WorkoutRecord {
    WorkoutRecord::new(
        Workout {
            id: "w1".to_string(),
            name: "Test".to_string(),
            started_at_ms: 1_000,
            ended_at_ms: 0,
            session_id: String::new(),
            ..Default::default()
        },
        sets,
        vec![],
    )
}

/// Done at the set's own weight.
fn complete(active: &mut WorkoutRecord, set_id: &str, reps: i32, at: i64) {
    let weight = active
        .proposed_sets
        .iter()
        .find(|s| s.id == set_id)
        .map(|s| s.target_weight)
        .unwrap_or(0.0);
    apply_complete_set_to_active(
        active,
        &SetCompleted {
            workout_id: "w1".to_string(),
            proposed_set_id: set_id.to_string(),
            actual_reps: reps,
            actual_weight: weight,
            completed_at_ms: at,
        },
        AppWeightUnit::Lb,
        &mut Ids::new(&Uuid::new_v4().to_string()),
    );
}

fn start(active: &mut WorkoutRecord, set_id: &str, at: i64) {
    apply_start_set_to_active(
        active,
        &SetStarted {
            workout_id: "w1".to_string(),
            proposed_set_id: set_id.to_string(),
            started_at_ms: at,
        },
        AppWeightUnit::Lb,
    );
}

// ── StartSet ────────────────────────────────────────────────────────────

#[test]
fn start_lifts_the_set_until_its_done() {
    let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
    start(&mut active, "s1", 1_000);
    let snap = snapshot(&active, 1_010);
    assert_eq!(snap.state, STATE_LIFTING);
    assert_eq!(snap.display_set.unwrap().id, "s1");
    assert_eq!(
        snap.lifting_started_at_ms, 1_000,
        "the timer counts up from Start"
    );
    assert_eq!(snap.rest_until_ms, 0);

    complete(&mut active, "s1", 5, 1_040);
    assert_eq!(
        active.completed_sets[0].started_at_ms, 1_000,
        "the done set keeps its start"
    );
    assert!(
        active.workout.lifting_set_id.is_empty() && active.workout.lifting_started_at_ms == 0,
        "Done ends the lifting"
    );
    assert_eq!(snapshot(&active, 1_050).state, STATE_RESTING);
}

#[test]
fn starting_while_resting_is_lifting() {
    let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
    complete(&mut active, "s1", 5, 1_000);
    assert_eq!(snapshot(&active, 1_010).state, STATE_RESTING);
    start(&mut active, "s2", 1_010);
    let snap = snapshot(&active, 1_020);
    assert_eq!(snap.state, STATE_LIFTING, "Start ends the rest early");
    assert_eq!(snap.display_set.unwrap().id, "s2");
}

#[test]
fn restarting_keeps_the_first_start_and_another_set_moves_it() {
    let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
    start(&mut active, "s1", 1_000);
    start(&mut active, "s1", 1_005);
    assert_eq!(
        active.workout.lifting_started_at_ms, 1_000,
        "a re-sent Start"
    );
    start(&mut active, "s2", 1_010);
    assert_eq!(active.workout.lifting_set_id, "s2");
    assert_eq!(active.workout.lifting_started_at_ms, 1_010);
}

#[test]
fn starting_a_done_or_unknown_set_is_a_no_op() {
    let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
    complete(&mut active, "s1", 5, 1_000);
    start(&mut active, "s1", 1_010);
    start(&mut active, "nope", 1_010);
    assert!(active.workout.lifting_set_id.is_empty());
    assert_eq!(snapshot(&active, 1_020).state, STATE_RESTING);
}

#[test]
fn a_done_set_never_started_has_no_start() {
    let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
    complete(&mut active, "s1", 5, 1_000);
    assert_eq!(active.completed_sets[0].started_at_ms, 0);
}

// ── CompleteSet ─────────────────────────────────────────────────────────

#[test]
fn complete_set_creates_the_done_row() {
    let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
    complete(&mut active, "s1", 5, 2_040);

    assert_eq!(active.completed_sets.len(), 1);
    let c = &active.completed_sets[0];
    assert_eq!(c.proposed_set_id, "s1");
    assert_eq!(c.ended_at_ms, 2_040);
    assert_eq!(c.actual_reps, 5);
}

#[test]
fn a_set_rests_its_own_rest_hit_or_not() {
    for reps in [5, 3] {
        let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
        complete(&mut active, "s1", reps, 2_000);
        assert_eq!(active.completed_sets[0].rest_until_ms, 2_000 + 180_000);
    }
}

#[test]
fn the_last_set_of_an_exercise_gets_the_short_between_exercise_rest() {
    // No point resting three minutes when the next thing is a different
    // exercise — the final set of an exercise rests Program::builtin().end_of_exercise_rest_seconds.
    let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
    complete(&mut active, "s1", 5, 2_000);
    complete(&mut active, "s2", 5, 2_300);

    let last = active
        .completed_sets
        .iter()
        .find(|c| c.proposed_set_id == "s2")
        .unwrap();
    assert_eq!(
        last.rest_until_ms,
        2_300 + Program::builtin().end_of_exercise_rest_seconds * 1000,
        "the exercise's final set should use the short rest"
    );
}

#[test]
fn completing_a_cancelled_set_is_a_no_op() {
    let mut sets = vec![proposed("s1", 0, true), proposed("s2", 1, false)];
    sets[0].cancelled = true;
    let mut active = active_with(sets);
    complete(&mut active, "s1", 5, 2_000);
    assert!(active.completed_sets.is_empty());
}

// ── Any set, any order: warmups are never removed ───────────────────────

fn snap_at(active: &WorkoutRecord, now_ms: i64) -> WorkoutStateSnapshot {
    workout_state_snapshot(
        &active.workout,
        &active.proposed_sets,
        &active.completed_sets,
        now_ms,
    )
}

#[test]
fn a_working_set_moves_past_its_warmups() {
    let mut active = active_with(vec![
        proposed("w1", 0, true),
        proposed("w2", 1, true),
        proposed("s1", 2, false),
        proposed("s2", 3, false),
    ]);
    complete(&mut active, "w1", 5, 2_000);
    complete(&mut active, "s1", 5, 2_100);
    let snap = snap_at(&active, 2_150);
    assert_eq!(
        snap.display_set.unwrap().id,
        "s2",
        "the warmup left behind is not up next"
    );
    complete(&mut active, "s2", 5, 2_300);
    assert_eq!(
        snap_at(&active, 2_400).state,
        STATE_ALL_DONE,
        "an undone warmup doesn't hold the workout open"
    );
    assert!(
        !active.proposed_sets.iter().any(|p| p.cancelled),
        "nothing is removed"
    );
}

#[test]
fn the_last_working_set_rests_short_with_warmups_undone() {
    let mut active = active_with(vec![proposed("w1", 0, true), proposed("s1", 1, false)]);
    complete(&mut active, "s1", 5, 2_000);
    assert_eq!(
        active.completed_sets[0].rest_until_ms,
        2_000 + Program::builtin().end_of_exercise_rest_seconds * 1000,
        "the exercise is finished: its warmup was moved past"
    );
}

#[test]
fn skipping_one_warmup_leaves_the_rest() {
    let mut active = active_with(vec![
        proposed("w1", 0, true),
        proposed("w2", 1, true),
        proposed("s1", 2, false),
    ]);
    apply_skip_warmups_to_active(
        &mut active,
        &WarmupsSkipped {
            workout_id: "w1".to_string(),
            exercise: "squat".to_string(),
            proposed_set_id: "w1".to_string(),
        },
    );
    let by_id = |id: &str| active.proposed_sets.iter().find(|p| p.id == id).unwrap();
    assert!(by_id("w1").skipped);
    assert!(!by_id("w2").skipped);
    assert_eq!(
        snap_at(&active, 2_050).display_set.unwrap().id,
        "w2",
        "up next is the next warmup"
    );
}

#[test]
fn skipping_warmups_marks_them_and_moves_past() {
    let mut active = active_with(vec![
        proposed("w1", 0, true),
        proposed("w2", 1, true),
        proposed("s1", 2, false),
    ]);
    complete(&mut active, "w1", 5, 2_000);
    apply_skip_warmups_to_active(
        &mut active,
        &WarmupsSkipped {
            workout_id: "w1".to_string(),
            exercise: "squat".to_string(),
            proposed_set_id: String::new(),
        },
    );
    let by_id = |id: &str| active.proposed_sets.iter().find(|p| p.id == id).unwrap();
    assert!(!by_id("w1").skipped, "a done warmup isn't skipped");
    assert!(by_id("w2").skipped);
    assert!(!by_id("w2").cancelled, "nothing is removed");
    assert_eq!(
        snap_at(&active, 2_050).display_set.unwrap().id,
        "s1",
        "up next is the working set"
    );

    // A skipped warmup can still be done; it records like any set.
    complete(&mut active, "w2", 5, 2_100);
    assert!(active
        .completed_sets
        .iter()
        .any(|c| c.proposed_set_id == "w2"));
}

#[test]
fn up_next_is_the_first_open_set_in_order() {
    let mut sets = vec![
        proposed("a1", 0, false),
        proposed("a2", 1, false),
        proposed("b1", 2, false),
        proposed("b2", 3, false),
    ];
    for s in &mut sets[2..] {
        s.exercise = "bench_press".to_string();
    }
    let mut active = active_with(sets);
    complete(&mut active, "b1", 5, 2_000);
    assert_eq!(
        snap_at(&active, 2_050).display_set.unwrap().id,
        "a1",
        "a set done out of order doesn't move up next off the top"
    );
}

// ── DeleteCompletedSet ──────────────────────────────

#[test]
fn deleting_a_completed_set_returns_it_to_pending() {
    let mut active = active_with(vec![proposed("s1", 0, false)]);
    complete(&mut active, "s1", 5, 2_000);
    let completed_id = active.completed_sets[0].id.clone();

    apply_delete_completed_set_to_active(
        &mut active,
        &SetUndone {
            workout_id: "w1".to_string(),
            completed_set_id: completed_id,
        },
        AppWeightUnit::Lb,
        0,
    );

    assert!(active.completed_sets.is_empty());
    let snap = workout_state_snapshot(
        &active.workout,
        &active.proposed_sets,
        &active.completed_sets,
        3_000,
    );
    assert_eq!(snap.state, STATE_READY, "the set should be up again");
    assert_eq!(snap.display_set.unwrap().id, "s1");
}

// ── Snapshot state machine ──────────────────────────────────────────────

#[test]
fn resting_snapshot_focuses_the_next_set_not_the_finished_one() {
    // Two sets in one group. Finish the first; while resting, the snapshot
    // must point display_set at the SECOND set — that's the set every UI's
    // Done button acts on. Pointing it back at the finished set logs it
    // in an infinite loop (dev regression: a warmup completed 6× in 40s and
    // the workout never advanced past set 0).
    let mut active = active_with(vec![proposed("s1", 0, true), proposed("s2", 1, false)]);
    complete(&mut active, "s1", 5, 2_000);
    let snap = workout_state_snapshot(
        &active.workout,
        &active.proposed_sets,
        &active.completed_sets,
        2_050,
    );
    assert_eq!(snap.state, STATE_RESTING);
    assert_eq!(
        snap.display_set.unwrap().id,
        "s2",
        "resting must focus the upcoming set, not the one just finished"
    );
}

#[test]
fn snapshot_walks_ready_resting_done() {
    // Two sets so RESTING is genuinely reachable (rest happens *before* the
    // next set). A single-set workout would jump straight to ALL_DONE after
    // the last set — there is nothing to rest for.
    let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);

    let snap = workout_state_snapshot(
        &active.workout,
        &active.proposed_sets,
        &active.completed_sets,
        1_000,
    );
    assert_eq!(snap.state, STATE_READY);
    assert_eq!(snap.display_set.unwrap().id, "s1");

    // Finish set 1: resting before set 2, focused on set 2.
    complete(&mut active, "s1", 5, 2_040);
    let snap = workout_state_snapshot(
        &active.workout,
        &active.proposed_sets,
        &active.completed_sets,
        2_050,
    );
    assert_eq!(snap.state, STATE_RESTING);
    assert_eq!(snap.display_set.unwrap().id, "s2");
    assert_eq!(snap.rest_until_ms, 2_040 + 180_000);

    // Rest expires: yapping until set 2 is done, counting up from the rest end.
    let snap = workout_state_snapshot(
        &active.workout,
        &active.proposed_sets,
        &active.completed_sets,
        200_000,
    );
    assert_eq!(snap.state, STATE_YAPPING);
    assert_eq!(snap.display_set.unwrap().id, "s2");
    assert_eq!(
        snap.rest_until_ms,
        2_040 + 180_000,
        "yapping carries the rest end so its count-up survives a reload"
    );

    // Finish the final set: done immediately, no lingering rest state that
    // could re-offer the just-finished set (dev regression: the last set was
    // logged 10× because rest fell back to it).
    complete(&mut active, "s2", 5, 200_140);
    let snap = workout_state_snapshot(
        &active.workout,
        &active.proposed_sets,
        &active.completed_sets,
        200_150,
    );
    assert_eq!(
        snap.state, STATE_ALL_DONE,
        "after the final set there is nothing to rest for"
    );
    assert!(snap.display_set.is_none());
}

#[test]
fn cancelled_sets_do_not_hold_the_workout_open() {
    let mut sets = vec![proposed("s1", 0, true), proposed("s2", 1, false)];
    sets[0].cancelled = true;
    let mut active = active_with(sets);
    complete(&mut active, "s2", 5, 2_000);

    let snap = workout_state_snapshot(
        &active.workout,
        &active.proposed_sets,
        &active.completed_sets,
        9_000,
    );
    assert_eq!(
        snap.state, STATE_ALL_DONE,
        "a cancelled warmup must not keep the workout in READY"
    );
}

// ── Exceptions: edit a done set ──────────────────────────────────────

fn done_id(active: &WorkoutRecord, proposed_id: &str) -> String {
    active
        .completed_sets
        .iter()
        .find(|c| c.proposed_set_id == proposed_id)
        .unwrap()
        .id
        .clone()
}

fn edit(active: &mut WorkoutRecord, completed_id: &str, reps: i32, weight: f32) {
    apply_edit_completed_set_to_active(
        active,
        &SetEdited {
            workout_id: "w1".to_string(),
            completed_set_id: completed_id.to_string(),
            actual_reps: reps,
            actual_weight: weight,
        },
        AppWeightUnit::Lb,
        9_000,
    )
    .unwrap();
}

fn snapshot(active: &WorkoutRecord, now_ms: i64) -> WorkoutStateSnapshot {
    workout_state_snapshot(
        &active.workout,
        &active.proposed_sets,
        &active.completed_sets,
        now_ms,
    )
}

#[test]
fn editing_a_done_set_recomputes_its_rest_from_when_it_ended() {
    let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
    complete(&mut active, "s1", 5, 2_000);
    let id = done_id(&active, "s1");
    assert_eq!(active.completed_sets[0].rest_until_ms, 182_000);

    // Reps and weight change; the rest stays anchored at ended_at_ms.
    edit(&mut active, &id, 3, 125.0);
    let c = &active.completed_sets[0];
    assert_eq!((c.actual_reps, c.actual_weight), (3, 125.0));
    assert_eq!(c.rest_until_ms, 182_000);

    // The exercise's final set keeps the short between-exercise rest.
    complete(&mut active, "s2", 5, 2_400);
    let last = done_id(&active, "s2");
    edit(&mut active, &last, 2, 135.0);
    let c = active.completed_sets.iter().find(|c| c.id == last).unwrap();
    assert_eq!(
        c.rest_until_ms,
        2_400 + Program::builtin().end_of_exercise_rest_seconds * 1000
    );
}

#[test]
fn editing_an_unknown_set_is_a_no_op() {
    let mut active = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
    complete(&mut active, "s1", 5, 2_000);
    let before = active.completed_sets.clone();
    edit(&mut active, "nope", 1, 1.0);
    assert_eq!(active.completed_sets, before);
}

// ── The rest a set will have ────────────────────────────────────────────

/// What the watch shows on Done before the phone answers is what the
/// workout then says, for every set it can be said of.
#[test]
fn the_rest_told_before_done_is_the_rest_after_it() {
    let mut every = proposed("every", 3, false);
    every.every_seconds = 90;
    let mut effort = proposed("effort", 4, false);
    effort.target_rir = Some(2);
    let mut other = proposed("other", 5, false);
    other.exercise = "deadlift".to_string();
    let mut active = active_with(vec![
        proposed("warm", 0, true),
        proposed("first", 1, false),
        proposed("second", 2, false),
        every,
        effort,
        other,
    ]);
    assert_eq!(
        get_workout_response_from_active(&active, 0).rest_if_done_ms,
        0
    );
    let mut at = 1_000_000;
    let mut told = Vec::new();
    for id in ["warm", "first", "second", "every", "effort", "other"] {
        start(&mut active, id, at);
        at += 30_000;
        let rest = get_workout_response_from_active(&active, at).rest_if_done_ms;
        complete(&mut active, id, 5, at);
        if rest > 0 {
            let after = snapshot(&active, at);
            assert_eq!(after.state, STATE_RESTING, "{id}");
            assert_eq!(after.rest_until_ms - at, rest, "{id}");
            assert_eq!(effort_question(&active), None, "{id}");
            told.push(id);
        }
        at += 300_000;
    }
    // Not the one on an interval, the one that asks, nor the last.
    assert_eq!(told, ["warm", "first", "second"]);
}
