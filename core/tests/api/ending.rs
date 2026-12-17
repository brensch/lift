//! A workout ended, or thrown away.

use super::*;

/// Discarding a workout, under way or finished, leaves the account as if it
/// never happened: no workout under way, nothing in history, and the log
/// still replays to the same account.
#[test]
fn a_discarded_workout_is_gone() {
    let mut app = App::new();
    let kept = start(&mut app, &["squat"]);
    let end = finish(&mut app, &kept, |s| s.target_reps, NOW);
    app.call()
        .end_workout(EndWorkoutRequest {
            workout_id: kept.id.clone(),
            ended_at_ms: end,
            rating: None,
        })
        .unwrap();
    let tested = start(&mut app, &["bench_press"]);
    app.call()
        .discard_workout(DiscardWorkoutRequest {
            workout_id: tested.id.clone(),
        })
        .unwrap();
    assert!(app.view().get_active_workout().workout.is_none());
    let finished = app.view().list_workout_summaries().workouts;
    assert_eq!(finished.len(), 1);
    assert_eq!(finished[0].workout.as_ref().unwrap().id, kept.id);

    app.call()
        .discard_workout(DiscardWorkoutRequest {
            workout_id: kept.id.clone(),
        })
        .unwrap();
    assert!(app.view().list_workout_summaries().workouts.is_empty());
    assert!(app
        .call()
        .discard_workout(DiscardWorkoutRequest {
            workout_id: kept.id.clone(),
        })
        .is_err());
}

/// One set of `started` done at `at`; returns it as recorded.
fn one_set(app: &mut App, started: &StartWorkoutResponse, at: i64) -> CompletedSet {
    let set = started.next_up_set.clone().unwrap();
    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![mutation(Mutation::CompleteSet(CompleteSetRequest {
                workout_id: started.id.clone(),
                proposed_set_id: set.id.clone(),
                actual_reps: set.target_reps,
                actual_weight: set.target_weight,
                completed_at_ms: at,
            }))],
        })
        .unwrap();
    // A full calibration rung waits for its answer before it rests and the ramp
    // goes on; answer Easy (a no-op for a non-rung set).
    let state = app
        .call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![mutation(Mutation::AnswerRung(AnswerRungRequest {
                workout_id: started.id.clone(),
                proposed_set_id: set.id.clone(),
                reps_left: RepsLeft::FivePlus as i32,
                jump_lb: 0.0,
            }))],
        })
        .unwrap()
        .workout_state
        .unwrap();
    state
        .completed_sets
        .into_iter()
        .find(|c| c.proposed_set_id == set.id)
        .unwrap()
}

/// Saved with how it went: the rating is the workout's, 0 to 4 (0 is a
/// rating, not "none"); unsaid, it has none; ending again changes nothing.
#[test]
fn a_saved_workout_keeps_its_rating() {
    let mut app = App::new();
    let rate = |app: &mut App, id: &str, rating: Option<i32>| {
        app.call()
            .end_workout(EndWorkoutRequest {
                workout_id: id.to_string(),
                ended_at_ms: 1_800_000_000_000,
                rating,
            })
            .unwrap()
            .workout
            .unwrap()
            .rating
    };
    let first = start(&mut app, &["squat"]);
    assert_eq!(rate(&mut app, &first.id, Some(9)), Some(4));
    assert_eq!(rate(&mut app, &first.id, Some(1)), Some(4), "ended once");
    let cooked = start(&mut app, &["squat"]);
    assert_eq!(rate(&mut app, &cooked.id, Some(0)), Some(0));
    let unsaid = start(&mut app, &["squat"]);
    assert_eq!(rate(&mut app, &unsaid.id, None), None);
}

/// A workout left running ends where the training did: its last set's end
/// plus that set's rest, at most five minutes. One ended sooner keeps its
/// time; one with nothing done ends when asked. The start always counts.
#[test]
fn a_workout_left_running_ends_after_its_last_set() {
    let mut app = App::new();
    let started = start(&mut app, &["squat"]);
    let done = one_set(&mut app, &started, NOW + 120_000);
    let rest = (done.rest_until_ms - done.ended_at_ms).min(300_000);
    assert!(rest > 0);
    let ended = end(&mut app, &started.id, NOW + 3 * 3_600_000);
    assert_eq!(ended, done.ended_at_ms + rest);
    let workout = app
        .view()
        .list_workout_summaries()
        .workouts
        .remove(0)
        .workout
        .unwrap();
    assert_eq!(
        workout.started_at_ms,
        started.workout.unwrap().started_at_ms
    );

    let mut app = App::new();
    let started = start(&mut app, &["squat"]);
    let done = one_set(&mut app, &started, NOW + 120_000);
    assert_eq!(
        end(&mut app, &started.id, done.ended_at_ms + 30_000),
        done.ended_at_ms + 30_000
    );

    let mut app = App::new();
    let started = start(&mut app, &["squat"]);
    assert_eq!(
        end(&mut app, &started.id, NOW + 3 * 3_600_000),
        NOW + 3 * 3_600_000
    );
}

/// Heart rate past the end is left out, and moving the end earlier takes
/// the readings after it with it. Only an ended workout's end moves.
#[test]
fn heart_rate_stays_within_the_workout() {
    let mut app = App::new();
    let started = start(&mut app, &["squat"]);
    let start_ms = started.workout.as_ref().unwrap().started_at_ms;
    assert!(app.call().move_workout_end(&started.id, NOW).is_err());
    let done = one_set(&mut app, &started, NOW + 120_000);
    let ended = end(&mut app, &started.id, NOW + 3 * 3_600_000);
    let at = |ms: i64| WorkoutHeartRatePoint {
        sampled_at_ms: ms,
        bpm: 120.0,
    };
    app.call()
        .record_heart_rate(
            &started.id,
            &[
                at(start_ms - 5_000),
                at(start_ms + 1_000),
                at(done.ended_at_ms),
                at(ended + 60_000),
            ],
        )
        .unwrap();
    let samples = |app: &mut App| {
        app.view()
            .get_workout_heart_rate(GetWorkoutHeartRateRequest {
                workout_id: started.id.clone(),
            })
            .unwrap()
            .samples
            .len()
    };
    assert_eq!(samples(&mut app), 2, "only those within the workout");
    app.call()
        .move_workout_end(&started.id, NOW + 60_000)
        .unwrap();
    assert_eq!(
        samples(&mut app),
        1,
        "the end moved, the later reading with it"
    );
}
