//! Training together, and notes.

use super::*;

fn set_session(workout_id: &str, session_id: &str) -> WorkoutMutation {
    mutation(Mutation::SetSession(SetWorkoutSessionRequest {
        workout_id: workout_id.into(),
        session_id: session_id.into(),
    }))
}

/// Who a workout was trained with is set on it, and goes to partners.
#[test]
fn a_session_is_set_on_the_workout() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["lateral_raise"]);
    batch(&mut app, vec![set_session(&started.id, "s1")]);
    let read = app
        .view()
        .get_workout(GetWorkoutRequest {
            workout_id: started.id.clone(),
        })
        .unwrap();
    assert_eq!(read.workout.unwrap().session_id, "s1");
    let recorded = &app.log.last().unwrap().fact;
    assert!(matches!(recorded, Fact::SessionSet(_)));
    assert!(schlift_core::session::shared_with_partners(recorded));

    let logged = app.log.len();
    batch(&mut app, vec![set_session("nope", "s2")]);
    assert_eq!(app.log.len(), logged, "no such workout: nothing logged");
}

fn note(workout_id: &str, note_id: &str, text: &str) -> WorkoutMutation {
    set_note(workout_id, "", note_id, text)
}

fn set_note(workout_id: &str, set_id: &str, note_id: &str, text: &str) -> WorkoutMutation {
    WorkoutMutation {
        mutation: Some(Mutation::WriteNote(WriteWorkoutNoteRequest {
            workout_id: workout_id.into(),
            note_id: note_id.into(),
            text: text.into(),
            set_id: set_id.into(),
            draft: false,
        })),
    }
}

fn draft(workout_id: &str, set_id: &str, note_id: &str, text: &str) -> WorkoutMutation {
    WorkoutMutation {
        mutation: Some(Mutation::WriteNote(WriteWorkoutNoteRequest {
            workout_id: workout_id.into(),
            note_id: note_id.into(),
            text: text.into(),
            set_id: set_id.into(),
            draft: true,
        })),
    }
}

/// A note left unsubmitted is a draft: kept, changed as a draft, and
/// submitted by a change without the flag; never among a lift's notes
/// until it is. A submitted note never goes back to a draft.
#[test]
fn a_draft_is_kept_until_submitted() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["lateral_raise"]);
    let set = started.proposed_sets[0].clone();
    let notes = |app: &App| {
        app.view()
            .get_workout(GetWorkoutRequest {
                workout_id: started.id.clone(),
            })
            .unwrap()
            .workout
            .unwrap()
            .notes
    };
    let on_lift = |app: &App| {
        app.view()
            .list_exercise_notes(ListExerciseNotesRequest {
                exercise: "lateral_raise".into(),
            })
            .unwrap()
            .notes
            .len()
    };
    batch(&mut app, vec![draft(&started.id, &set.id, "", "Shoulder")]);
    let written = notes(&app);
    assert!(written[0].draft);
    assert_eq!(on_lift(&app), 0, "a draft isn't among the lift's notes");
    let id = written[0].id.clone();
    batch(
        &mut app,
        vec![draft(&started.id, &set.id, &id, "Shoulder pinch")],
    );
    assert_eq!(
        (notes(&app)[0].text.as_str(), notes(&app)[0].draft),
        ("Shoulder pinch", true)
    );
    batch(
        &mut app,
        vec![set_note(&started.id, &set.id, &id, "Shoulder pinched")],
    );
    assert!(!notes(&app)[0].draft, "submitted");
    assert_eq!(on_lift(&app), 1);
    batch(
        &mut app,
        vec![draft(&started.id, &set.id, &id, "Shoulder fine")],
    );
    let kept = &notes(&app)[0];
    assert_eq!((kept.text.as_str(), kept.draft), ("Shoulder fine", false));
}

/// A note about a set names it; the next workout with that lift shows
/// it (with the set) among its lift's past notes, and a set the
/// workout hasn't is refused.
#[test]
fn a_set_note_shows_on_the_lift_next_time() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let first = start(&mut app, &["lateral_raise"]);
    let set = first.proposed_sets[0].clone();
    let logged = app.log.len();
    batch(&mut app, vec![set_note(&first.id, "nope", "", "x")]);
    assert_eq!(app.log.len(), logged, "no such set");
    batch(
        &mut app,
        vec![set_note(&first.id, &set.id, "", "Shoulder pinched")],
    );
    let from = app.now_ms;
    let ended = finish(&mut app, &first, |s| s.target_reps, from);
    app.now_ms = ended + DAY;
    let second = start(&mut app, &["lateral_raise", "squat"]);
    let read = app
        .view()
        .get_workout(GetWorkoutRequest {
            workout_id: second.id.clone(),
        })
        .unwrap();
    assert_eq!(read.past_notes.len(), 1);
    let past = &read.past_notes[0];
    assert_eq!(
        (
            past.exercise.as_str(),
            past.text.as_str(),
            past.workout_id.as_str()
        ),
        ("lateral_raise", "Shoulder pinched", first.id.as_str())
    );
    assert_eq!(
        (past.weight, past.reps),
        (set.target_weight, set.target_reps)
    );
    let first_read = app
        .view()
        .get_workout(GetWorkoutRequest {
            workout_id: first.id.clone(),
        })
        .unwrap();
    assert!(first_read.past_notes.is_empty(), "only earlier workouts'");
    assert_eq!(first_read.workout.unwrap().notes[0].set_id, set.id);

    // The lift's page of notes: every one, the workout under way's too,
    // newest first, and none about another lift.
    let raise = second.proposed_sets[0].clone();
    assert_eq!(raise.exercise, "lateral_raise");
    batch(
        &mut app,
        vec![set_note(&second.id, &raise.id, "", "Better today")],
    );
    let notes_on = |app: &App, lift: &str| {
        app.view()
            .list_exercise_notes(ListExerciseNotesRequest {
                exercise: lift.into(),
            })
            .unwrap()
            .notes
            .into_iter()
            .map(|n| n.text)
            .collect::<Vec<_>>()
    };
    assert_eq!(
        notes_on(&app, "lateral_raise"),
        ["Better today", "Shoulder pinched"]
    );
    assert!(notes_on(&app, "squat").is_empty());
}

/// A note is written on the workout with its time, changed, removed;
/// an empty or overlong one is refused; partners never get them.
#[test]
fn notes_are_written_changed_and_removed() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let started = start(&mut app, &["lateral_raise"]);
    let notes = |app: &App| {
        app.view()
            .get_workout(GetWorkoutRequest {
                workout_id: started.id.clone(),
            })
            .unwrap()
            .workout
            .unwrap()
            .notes
    };
    app.now_ms = NOW + 5_000;
    batch(&mut app, vec![note(&started.id, "", "  Left knee ok  ")]);
    let written = notes(&app);
    assert_eq!(written.len(), 1);
    assert_eq!(
        (written[0].text.as_str(), written[0].at_ms),
        ("Left knee ok", NOW + 5_000)
    );
    let recorded = &app.log.last().unwrap().fact;
    assert!(!schlift_core::session::shared_with_partners(recorded));

    let id = written[0].id.clone();
    app.now_ms = NOW + 9_000;
    batch(&mut app, vec![note(&started.id, &id, "Left knee sore")]);
    let changed = notes(&app);
    assert_eq!(changed[0].text, "Left knee sore");
    assert_eq!(
        changed[0].at_ms,
        NOW + 5_000,
        "a change keeps when it was written"
    );

    let logged = app.log.len();
    batch(
        &mut app,
        vec![
            note(&started.id, "", "   "),
            note(&started.id, "", &"x".repeat(2001)),
        ],
    );
    assert_eq!(app.log.len(), logged, "empty and overlong: nothing logged");

    batch(&mut app, vec![note(&started.id, &id, "")]);
    assert!(notes(&app).is_empty());
}
