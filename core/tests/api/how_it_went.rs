//! How a lift went, said once its sets are done: what each answer does is
//! the programme's, the workout shows it at once, and the next session is
//! exactly what it showed.

use super::*;
use schlift_core::program::{AnswerSteps, Answers, Program, Progression, Reps, Settings};

const LINEAR: Progression = Progression::Linear {
    increment_lb: 0.0,
    deload_after_fails: 3,
    deload_factor: 0.9,
};
const DOUBLE: Progression = Progression::Double {
    increment_lb: 0.0,
    rep_step: 1,
};

/// An account whose squat is done by `settings`, with one session of it at
/// `weight` × `reps` behind it, planned that way.
fn doing(settings: Settings, weight: f32, reps: i32) -> App {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    import_session(&mut app, "squat", weight, 5, &[5, 5, 5], NOW - 9 * DAY);
    let mut p: Program = (*app.account.program).clone();
    for e in p.exercises.iter_mut().filter(|e| e.key == "squat") {
        e.settings = settings.clone();
    }
    set(&mut app, &p);
    by_hand(&mut app, weight, reps);
    app
}

fn set(app: &mut App, p: &Program) {
    let set = app
        .call()
        .set_program(SetProgramRequest {
            program_json: p.to_json(),
            note: "how it went".into(),
            author: "test".into(),
            ..Default::default()
        })
        .unwrap();
    let errors: Vec<_> = set.problems.iter().filter(|p| p.error).collect();
    assert!(errors.is_empty(), "{errors:?}");
}

fn by_hand(app: &mut App, weight: f32, reps: i32) {
    app.call()
        .set_override(SetOverrideRequest {
            exercise: "squat".into(),
            weight,
            reps,
            sets: None,
        })
        .unwrap();
}

fn settings(progression: Progression, reps: Reps) -> Settings {
    Settings {
        sets: Some(3),
        reps: Some(reps),
        warmups: Some(false),
        progression: Some(progression),
        ..Default::default()
    }
}

fn said(id: &str, answer: LiftAnswer) -> WorkoutMutation {
    mutation(Mutation::AnswerLift(AnswerLiftRequest {
        workout_id: id.into(),
        exercise: "squat".into(),
        answer: answer as i32,
    }))
}

/// The squat alone, every set done, the last `short` reps short.
fn squatted(app: &mut App, short: i32) -> GetWorkoutResponse {
    let started = start(app, &["squat"]);
    let sets = working(&started.proposed_sets, "squat");
    let at = app.now_ms;
    let last = sets.len() - 1;
    let done = sets
        .iter()
        .enumerate()
        .map(|(i, s)| {
            let reps = s.target_reps - if i == last { short } else { 0 };
            // Each past the rest before it, so a miss is a real one.
            complete_set(s, reps, s.target_weight, at + i as i64 * 600_000)
        })
        .collect();
    app.now_ms = at + last as i64 * 600_000;
    batch(app, done).workout_state.unwrap()
}

fn next(state: &GetWorkoutResponse) -> (f32, i32) {
    let [next] = state.next_times.as_slice() else {
        panic!("{:?}", state.next_times);
    };
    (next.weight, next.reps)
}

/// Say it, see what it does, end the workout: the next session is that.
fn after(mut app: App, answer: Option<LiftAnswer>) -> (f32, i32) {
    let mut state = squatted(&mut app, 0);
    assert_eq!(state.lift_question, "squat");
    let id = state.workout.as_ref().unwrap().id.clone();
    if let Some(answer) = answer {
        state = batch(&mut app, vec![said(&id, answer)])
            .workout_state
            .unwrap();
        assert_eq!(state.lift_question, "", "answered");
        assert_eq!(state.next_times[0].answer(), answer);
    }
    assert!(state.next_times[0].asks, "it can be said again");
    let shown = next(&state);
    let now = app.now_ms;
    end(&mut app, &id, now);
    app.now_ms += 2 * DAY;
    let d = plan(&app, "squat");
    assert_eq!((d.weight, d.reps), shown, "what was shown is what comes");
    shown
}

#[test]
fn each_rule_moves_by_the_steps_the_answer_has() {
    use LiftAnswer::{Easy, Hard, Perfect};
    let cases = [
        // Squat +5 lb.
        (settings(LINEAR, Reps::One(5)), (155.0, 5), Easy, (165.0, 5)),
        (
            settings(LINEAR, Reps::One(5)),
            (155.0, 5),
            Perfect,
            (160.0, 5),
        ),
        (settings(LINEAR, Reps::One(5)), (155.0, 5), Hard, (155.0, 5)),
        // 8 to 12, a rep at a time.
        (
            settings(DOUBLE, Reps::Range(8, 12)),
            (95.0, 9),
            Easy,
            (95.0, 11),
        ),
        (
            settings(DOUBLE, Reps::Range(8, 12)),
            (95.0, 9),
            Perfect,
            (95.0, 10),
        ),
        (
            settings(DOUBLE, Reps::Range(8, 12)),
            (95.0, 9),
            Hard,
            (95.0, 9),
        ),
        // Over the top: one rep up, then the weight and back to the bottom.
        (
            settings(DOUBLE, Reps::Range(8, 12)),
            (95.0, 11),
            Easy,
            (100.0, 8),
        ),
        (
            settings(DOUBLE, Reps::Range(8, 12)),
            (95.0, 12),
            Easy,
            (100.0, 9),
        ),
        (
            settings(DOUBLE, Reps::Range(8, 12)),
            (95.0, 12),
            Hard,
            (95.0, 12),
        ),
    ];
    for (s, (weight, reps), answer, next) in cases {
        let got = after(doing(s.clone(), weight, reps), Some(answer));
        assert_eq!(got, next, "{weight} × {reps}, {answer:?}");
    }
}

/// An estimated max counts as many more reps as the answer has steps.
#[test]
fn an_estimated_max_moves_by_the_answer() {
    let way = || settings(Progression::EstimatedMax, Reps::Range(5, 12));
    let hard = after(doing(way(), 155.0, 7), Some(LiftAnswer::Hard));
    let perfect = after(doing(way(), 155.0, 7), Some(LiftAnswer::Perfect));
    let easy = after(doing(way(), 155.0, 7), Some(LiftAnswer::Easy));
    assert_eq!([hard, perfect, easy], [(155.0, 7), (155.0, 8), (155.0, 9)]);
}

#[test]
fn no_answer_is_perfect() {
    let way = || doing(settings(LINEAR, Reps::One(5)), 155.0, 5);
    assert_eq!(after(way(), None), (160.0, 5));
}

/// The numbers are the programme's: another's do something else, and it
/// can say different ones for one lift.
#[test]
fn the_programme_says_what_an_answer_does() {
    let steps = Answers::Steps(AnswerSteps {
        easy: 4,
        perfect: 2,
        hard: -1,
    });
    let way = Settings {
        answers: Some(steps),
        ..settings(LINEAR, Reps::One(5))
    };
    let at = |answer| after(doing(way.clone(), 155.0, 5), answer);
    assert_eq!(at(Some(LiftAnswer::Easy)), (175.0, 5));
    assert_eq!(at(None), (165.0, 5));
    assert_eq!(at(Some(LiftAnswer::Hard)), (150.0, 5));
}

/// A formula reads what was said, and how often: hard holds it only once.
#[test]
fn a_formula_can_hold_only_once() {
    let formula = Progression::Formula(schlift_core::program::Formula {
        lets: Default::default(),
        sets: None,
        reps: "5".into(),
        weight: "last.weight + if(last.hit and hards_in_row != 1, step, 0)".into(),
        rest_seconds: None,
        note: String::new(),
    });
    let mut app = doing(settings(formula, Reps::One(5)), 155.0, 5);
    for (i, weight) in [155.0, 155.0, 160.0].into_iter().enumerate() {
        let state = squatted(&mut app, 0);
        assert_eq!(state.proposed_sets[0].target_weight, weight, "session {i}");
        let id = state.workout.unwrap().id;
        batch(&mut app, vec![said(&id, LiftAnswer::Hard)]);
        let now = app.now_ms;
        end(&mut app, &id, now);
        app.now_ms += 2 * DAY;
    }
}

/// What isn't asked: a programme that says nothing, a rule no answer
/// moves, a formula that reads none, and a lift with a rep missed, which
/// shows what the miss does.
#[test]
fn it_is_not_asked_when_no_answer_would_matter() {
    let none = Settings {
        answers: Some(Answers::NONE),
        ..settings(LINEAR, Reps::One(5))
    };
    let fixed = settings(Progression::Fixed { weight_lb: 155.0 }, Reps::One(5));
    let share = settings(Progression::PercentOfMax { fraction: 0.7 }, Reps::One(5));
    let formula = settings(
        Progression::Formula(schlift_core::program::Formula {
            lets: Default::default(),
            sets: None,
            reps: "5".into(),
            weight: "last.weight + step".into(),
            rest_seconds: None,
            note: String::new(),
        }),
        Reps::One(5),
    );
    for way in [none, fixed, share, formula] {
        let mut app = doing(way.clone(), 155.0, 5);
        let state = squatted(&mut app, 0);
        assert_eq!(state.lift_question, "", "{way:?}");
        assert_eq!(state.next_times.len(), 1, "what comes is shown");
        assert!(!state.next_times[0].asks);
        let id = state.workout.unwrap().id;
        let before = app.log.len();
        batch(&mut app, vec![said(&id, LiftAnswer::Easy)]);
        assert_eq!(app.log.len(), before, "nothing is recorded");
    }
    let mut app = doing(settings(LINEAR, Reps::One(5)), 155.0, 5);
    let state = squatted(&mut app, 1);
    assert_eq!(state.lift_question, "");
    assert!(!state.next_times[0].asks);
    assert_eq!(next(&state), (155.0, 5), "a miss stays there");
}

/// Said again, the last counts; a set taken back asks again; the question
/// goes once the next lift starts, but can still be answered.
#[test]
fn it_can_be_said_again_until_the_workout_ends() {
    let mut app = doing(settings(LINEAR, Reps::One(5)), 155.0, 5);
    let started = start(&mut app, &["squat", "bench_press"]);
    let id = started.id.clone();
    let mut at = app.now_ms;
    let mut state = None;
    for s in working(&started.proposed_sets, "squat") {
        at += 600_000;
        state = batch(
            &mut app,
            vec![complete_set(&s, s.target_reps, s.target_weight, at)],
        )
        .workout_state;
    }
    app.now_ms = at;
    let state = state.unwrap();
    assert_eq!(state.lift_question, "squat");
    let bench = state
        .proposed_sets
        .iter()
        .find(|s| s.exercise == "bench_press")
        .unwrap();
    let state = batch(
        &mut app,
        vec![mutation(Mutation::StartSet(StartSetRequest {
            workout_id: id.clone(),
            proposed_set_id: bench.id.clone(),
            started_at_ms: at + 1000,
        }))],
    )
    .workout_state
    .unwrap();
    assert_eq!(state.lift_question, "", "they're on to the next");
    assert!(state.next_times[0].asks);
    for (answer, weight) in [
        (LiftAnswer::Hard, 155.0),
        (LiftAnswer::Easy, 165.0),
        (LiftAnswer::Perfect, 160.0),
    ] {
        let state = batch(&mut app, vec![said(&id, answer)])
            .workout_state
            .unwrap();
        assert_eq!(next(&state), (weight, 5));
    }
    // A set taken back: the lift isn't over, and is asked about again.
    let last = state
        .completed_sets
        .iter()
        .max_by_key(|c| c.ended_at_ms)
        .unwrap();
    let state = batch(
        &mut app,
        vec![mutation(Mutation::DeleteCompletedSet(
            DeleteCompletedSetRequest {
                workout_id: id.clone(),
                completed_set_id: last.id.clone(),
            },
        ))],
    )
    .workout_state
    .unwrap();
    assert!(state.next_times.is_empty());
    let record = app.account.workout(&id).unwrap();
    assert_eq!(record.lift_answer("squat"), LiftAnswer::Unspecified);
}

/// A lift's hint comes with its plan, and a workout can say its own.
#[test]
fn a_hint_comes_with_the_plan() {
    let way = Settings {
        hint: Some("Sit back, chest up.".into()),
        ..settings(LINEAR, Reps::One(5))
    };
    let mut app = doing(way, 155.0, 5);
    let started = start(&mut app, &["squat"]);
    assert_eq!(decision(&started, "squat").hint, "Sit back, chest up.");
}
