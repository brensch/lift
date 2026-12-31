//! Changes sent to the account: sent, answered, withdrawn.

use super::*;
use schlift_core::account::ChangeAnswer;
use schlift_core::events::{ChangeOp, ChangeProposed, OverrideSet};
use schlift_core::program::{Program, ProgramRef};
use serde_json::json;

mod lines;
mod workouts;

fn from(app: &mut App, who: &str, ops: Vec<ChangeOp>) -> Result<String, CoreError> {
    from_over(app, who, ops, "")
}

/// `replacing`: the programme change of theirs they know waits.
fn from_over(
    app: &mut App,
    who: &str,
    ops: Vec<ChangeOp>,
    replacing: &str,
) -> Result<String, CoreError> {
    app.call().propose_change(
        ChangeProposed {
            ops,
            note: "From me".into(),
            title: "A change".into(),
            from: format!("person:{who}"),
            from_name: who.into(),
            via: "Claude".into(),
            ..Default::default()
        },
        replacing,
    )
}

/// A programme change made as edits to the one now.
fn edited(app: &App, edits: serde_json::Value) -> ChangeOp {
    let edits = edits.as_array().unwrap().clone();
    let doc = schlift_core::program::edit::apply(&app.account.program, &edits).unwrap();
    ChangeOp::SetProgram {
        program: ProgramRef::new(Program::parse(&doc.to_string()).unwrap()),
        edits,
        note: String::new(),
    }
}

/// One change to the workout under way.
fn to_workout(id: &str, m: Mutation) -> ChangeOp {
    ChangeOp::Workout {
        workout_id: id.into(),
        mutations: vec![mutation(m)],
    }
}

fn by_hand(exercise: &str, weight: f32, reps: i32) -> ChangeOp {
    ChangeOp::SetWeight(OverrideSet {
        exercise: exercise.into(),
        weight,
        reps,
        sets: None,
        clear_sets: false,
    })
}

/// The account's programme, renamed: a whole programme to send.
fn renamed(app: &App, name: &str) -> Program {
    Program {
        name: name.into(),
        ..(*app.account.program.0).clone()
    }
}

fn answer(app: &mut App, change_id: &str, accept: bool) -> AnswerChangeResponse {
    app.call()
        .answer_change(AnswerChangeRequest {
            change_id: change_id.into(),
            accept,
            ..Default::default()
        })
        .unwrap()
}

fn kinds_since(app: &App, from: usize) -> Vec<String> {
    app.log[from..]
        .iter()
        .map(|e| e.fact.name().to_string())
        .collect()
}

/// Accepted, a change records what doing it directly records, by the
/// sender, then that it was accepted.
#[test]
fn accepted_a_change_records_what_doing_it_does() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let program = renamed(&app, "Sam's plan");
    let ops = vec![
        by_hand("squat", 225.0, 5),
        ChangeOp::BodyWeight {
            weight_kg: 80.0,
            measured_at_ms: 0,
        },
        ChangeOp::SetProgram {
            program: ProgramRef::new(program.clone()),
            edits: Vec::new(),
            note: String::new(),
        },
    ];
    let id = from(&mut app, "Sam", ops).unwrap();
    assert!(app.account.overrides.is_empty(), "nothing changes yet");
    assert_eq!(app.view().get_changes().pending, 1);
    let logged = app.log.len();
    assert_eq!(answer(&mut app, &id, true).problem, "");
    let accepted = kinds_since(&app, logged);

    let mut direct = App::new();
    onboard(&mut direct, WeightUnit::Lb);
    let logged_direct = direct.log.len();
    direct
        .call()
        .set_override(SetOverrideRequest {
            exercise: "squat".into(),
            weight: 225.0,
            reps: 5,
            sets: None,
        })
        .unwrap();
    direct
        .call()
        .record_body_weight(RecordBodyWeightRequest {
            weight_kg: 80.0,
            measured_at_ms: NOW,
            ..Default::default()
        })
        .unwrap();
    let program = renamed(&direct, "Sam's plan");
    direct
        .call()
        .record_program(program, "person:Sam", "From me")
        .unwrap();
    // One fact: the answer, carrying what doing it by hand records.
    assert_eq!(accepted, ["ChangeAnswered"]);
    let Fact::ChangeAnswered(answered) = &app.log.last().unwrap().fact else {
        unreachable!()
    };
    let carried: Vec<String> = answered
        .facts
        .iter()
        .map(|f| f.name().to_string())
        .collect();
    assert_eq!(carried, kinds_since(&direct, logged_direct));
    assert_eq!(app.account.overrides, direct.account.overrides);
    assert_eq!(app.account.body_weights, direct.account.body_weights);
    let set = app.account.programs.last().unwrap();
    assert_eq!(
        (
            set.author.as_str(),
            set.note.as_str(),
            set.program.name.as_str()
        ),
        ("person:Sam", "From me", "Sam's plan")
    );
    let shown = &app.view().changes()[0];
    assert_eq!(shown.state, ChangeState::Accepted as i32);
    assert!(app
        .call()
        .answer_change(AnswerChangeRequest {
            change_id: id,
            accept: false,
            ..Default::default()
        })
        .is_err());
}

#[test]
fn declined_a_change_records_only_the_answer() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let id = from(&mut app, "Sam", vec![by_hand("squat", 225.0, 5)]).unwrap();
    let before = app.account.clone();
    let logged = app.log.len();
    answer(&mut app, &id, false);
    assert_eq!(kinds_since(&app, logged), ["ChangeAnswered"]);
    assert_eq!(app.account.overrides, before.overrides);
    assert_eq!(app.view().changes()[0].state, ChangeState::Declined as i32);
}

/// One op that no longer applies: nothing of the change is recorded,
/// and the answer says why.
#[test]
fn a_change_is_accepted_whole_or_not_at_all() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let workout = import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - 2 * DAY);
    let id = from(
        &mut app,
        "Sam",
        vec![
            by_hand("bench_press", 135.0, 5),
            ChangeOp::Discard {
                workout_id: workout.clone(),
            },
        ],
    )
    .unwrap();
    app.call()
        .discard_workout(DiscardWorkoutRequest {
            workout_id: workout,
        })
        .unwrap();
    assert!(!app.view().changes()[0].problem.is_empty());
    let logged = app.log.len();
    let answered = answer(&mut app, &id, true);
    assert!(!answered.problem.is_empty());
    assert_eq!(app.log.len(), logged, "nothing recorded");
    assert!(!app.account.overrides.contains_key("bench_press"));
    assert_eq!(app.view().get_changes().pending, 1, "still waiting");
}

/// Accepted on a phone that hadn't heard the change was withdrawn: the
/// answer and everything it does fold as nothing.
#[test]
fn an_accept_after_a_withdrawal_does_nothing() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let id = from(&mut app, "Sam", vec![by_hand("squat", 225.0, 5)]).unwrap();
    let mut phone = App {
        switched: builds::this(),
        written_before: 0,
        account: app.account.clone(),
        now_ms: app.now_ms,
        log: app.log.clone(),
    };
    assert_eq!(answer(&mut phone, &id, true).problem, "");
    assert!(!phone.account.overrides.is_empty());
    app.call().withdraw_changes("person:Sam").unwrap();
    let late = phone.log.last().unwrap().clone();
    assert!(app.account.replay(&late).is_some(), "already answered");
    assert!(app.account.overrides.is_empty(), "nothing it does lands");
}

/// Several answered together are answered in order, each on its own: one
/// that doesn't apply goes on waiting and says why.
#[test]
fn changes_accepted_together_land_each_on_its_own() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let fits = from(&mut app, "Sam", vec![by_hand("squat", 225.0, 5)]).unwrap();
    let workout = import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - 2 * DAY);
    let gone = from(
        &mut app,
        "Sam",
        vec![ChangeOp::Discard {
            workout_id: workout.clone(),
        }],
    )
    .unwrap();
    app.call()
        .discard_workout(DiscardWorkoutRequest {
            workout_id: workout,
        })
        .unwrap();
    let both = app
        .call()
        .answer_change(AnswerChangeRequest {
            change_ids: vec![gone.clone(), fits],
            accept: true,
            ..Default::default()
        })
        .unwrap();
    assert!(!both.problem.is_empty());
    assert!(app.account.overrides.contains_key("squat"), "this one did");
    let left = app.view().get_changes();
    assert_eq!((left.pending, &left.changes[0].id), (1, &gone));
}

/// A programme edited in the app since a new one was sent counts as
/// changed since, as one set does.
#[test]
fn a_programme_edited_since_is_moved() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let program = ProgramRef::new(renamed(&app, "Sam's"));
    from(
        &mut app,
        "Sam",
        vec![ChangeOp::SetProgram {
            program,
            edits: Vec::new(),
            note: String::new(),
        }],
    )
    .unwrap();
    assert!(!app.view().changes()[0].program_moved);
    let template = app.account.program.workouts[0].id.clone();
    app.call()
        .delete_template(DeleteTemplateRequest {
            template_id: template,
        })
        .unwrap();
    assert!(app.view().changes()[0].program_moved);
}

#[test]
fn a_discard_accepted_says_who() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let workout = import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - 2 * DAY);
    let id = from(
        &mut app,
        "Sam",
        vec![ChangeOp::Discard {
            workout_id: workout.clone(),
        }],
    )
    .unwrap();
    let lines = &app.view().changes()[0].steps[0].lines;
    assert!(lines[0].ends_with(": Deleted"), "{lines:?}");
    assert_eq!(answer(&mut app, &id, true).problem, "");
    assert!(app.account.workout(&workout).is_none());
    let discarded = app
        .log
        .iter()
        .find_map(|e| match &e.fact {
            Fact::ChangeAnswered(a) => a.facts.iter().find_map(|f| match f {
                Fact::WorkoutDiscarded(d) => Some(d.clone()),
                _ => None,
            }),
            _ => None,
        })
        .unwrap();
    assert_eq!(discarded.author, "person:Sam");
}

/// Nobody is asked about a change that can't be made, nor about who
/// they train with.
#[test]
fn a_change_must_apply_when_sent() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    assert!(from(&mut app, "Sam", vec![by_hand("no_such_lift", 100.0, 5)]).is_err());
    assert!(from(&mut app, "Sam", vec![]).is_err());
    let started = start(&mut app, &["squat"]);
    let join = to_workout(
        &started.id,
        Mutation::SetSession(SetWorkoutSessionRequest {
            workout_id: started.id.clone(),
            session_id: "theirs".into(),
        }),
    );
    assert!(from(&mut app, "Sam", vec![join]).is_err());
    assert!(app.account.changes.is_empty());
}

/// Each sender has room of their own: friends, however many, never keep
/// out the person's own assistant.
#[test]
fn each_sender_can_only_have_so_many_waiting() {
    use schlift_core::api::MAX_WAITING_PER_SENDER;
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    for friend in 0..4 {
        for _ in 0..MAX_WAITING_PER_SENDER {
            let op = by_hand("squat", 100.0, 5);
            from(&mut app, &format!("friend{friend}"), vec![op]).unwrap();
        }
    }
    assert!(matches!(
        from(&mut app, "friend0", vec![by_hand("squat", 200.0, 5)]),
        Err(CoreError::FailedPrecondition(_))
    ));
    from(&mut app, "me", vec![by_hand("squat", 100.0, 5)]).unwrap();
    // Answering makes room.
    let id = app.view().changes()[0].id.clone();
    answer(&mut app, &id, false);
    from(&mut app, "friend0", vec![by_hand("squat", 100.0, 5)]).unwrap();
}

#[test]
fn a_new_programme_replaces_the_one_waiting_from_the_same_sender() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let set_program = |name: &str, app: &App| ChangeOp::SetProgram {
        program: ProgramRef::new(renamed(app, name)),
        edits: Vec::new(),
        note: String::new(),
    };
    let op = set_program("One", &app);
    let first = from(&mut app, "Sam", vec![op]).unwrap();
    let op = set_program("Alex's", &app);
    let theirs = from(&mut app, "Alex", vec![op]).unwrap();
    let weights = from(&mut app, "Sam", vec![by_hand("squat", 100.0, 5)]).unwrap();
    let op = set_program("Two", &app);
    // Not knowing the first waits, the second would silently undo it.
    let refused = from(&mut app, "Sam", vec![op.clone()]).unwrap_err();
    assert!(refused.to_string().contains(&first), "{refused}");
    assert!(from_over(&mut app, "Sam", vec![op.clone()], "other").is_err());
    assert_eq!(app.view().get_changes().pending, 3, "nothing withdrawn");
    let second = from_over(&mut app, "Sam", vec![op], &first).unwrap();
    let state = |app: &App, id: &str| {
        app.account
            .changes
            .iter()
            .find(|c| c.id == id)
            .unwrap()
            .answer
            .map(|(a, _)| a)
    };
    assert_eq!(state(&app, &first), Some(ChangeAnswer::Withdrawn));
    assert_eq!(state(&app, &theirs), None, "another sender's stays");
    assert_eq!(state(&app, &weights), None, "not a programme: stays");
    assert_eq!(state(&app, &second), None);
    assert_eq!(app.view().get_changes().pending, 3);
}

#[test]
fn taking_access_away_withdraws_what_they_sent() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    from(&mut app, "Sam", vec![by_hand("squat", 100.0, 5)]).unwrap();
    from(&mut app, "Sam", vec![by_hand("bench_press", 100.0, 5)]).unwrap();
    let kept = from(&mut app, "Alex", vec![by_hand("squat", 100.0, 5)]).unwrap();
    assert_eq!(app.call().withdraw_changes("person:Sam").unwrap(), 2);
    let changes = app.view().get_changes();
    assert_eq!(changes.pending, 1);
    assert_eq!(changes.changes[0].id, kept);
    assert!(changes.changes[1..]
        .iter()
        .all(|c| c.state == ChangeState::Withdrawn as i32));
    assert_eq!(app.call().withdraw_changes("person:Sam").unwrap(), 0);
}

/// Another account's programme, made this one's: its own lifts (by
/// history or a hand-set weight) stay, a lift both have by another key
/// is called by this account's, and workouts it has by name keep their
/// ids.
#[test]
fn adopting_a_programme_keeps_what_is_the_accounts_own() {
    let mut target = App::new();
    onboard(&mut target, WeightUnit::Lb);
    let mut mine = (*target.account.program.0).clone();
    let squat = mine.exercise("squat").unwrap().clone();
    mine.exercises.push(schlift_core::program::ExerciseDef {
        key: "jefferson_squat".into(),
        name: "Jefferson Squat".into(),
        ..squat.clone()
    });
    mine.exercises.push(schlift_core::program::ExerciseDef {
        key: "hatfield_squat".into(),
        name: "Hatfield Squat".into(),
        ..squat.clone()
    });
    target
        .call()
        .set_program(SetProgramRequest {
            program_json: mine.to_json(),
            ..Default::default()
        })
        .unwrap();
    target
        .call()
        .set_override(SetOverrideRequest {
            exercise: "jefferson_squat".into(),
            weight: 135.0,
            reps: 5,
            sets: None,
        })
        .unwrap();
    import_session(
        &mut target,
        "hatfield_squat",
        200.0,
        5,
        &[5, 5, 5],
        NOW - DAY,
    );

    let mut source = App::new();
    onboard(&mut source, WeightUnit::Lb);
    let mut theirs = (*source.account.program.0).clone();
    theirs.name = "Theirs".into();
    // Hatfield squat, by another key.
    theirs.exercises.push(schlift_core::program::ExerciseDef {
        key: "hatfield_squat_machine".into(),
        name: "hatfield squat".into(),
        ..squat
    });
    theirs.workouts[0]
        .exercises
        .push("hatfield_squat_machine".into());
    let adopted = schlift_core::program::adopt(&theirs, &target.account);
    assert_eq!(adopted.name, "Theirs");
    assert!(adopted.knows("jefferson_squat"), "a hand-set lift stays");
    assert!(adopted.knows("hatfield_squat"));
    assert!(
        !adopted.knows("hatfield_squat_machine"),
        "called by its key here"
    );
    assert!(adopted.workouts[0]
        .exercises
        .contains(&"hatfield_squat".to_string()));
    for w in &adopted.workouts {
        let here = target
            .account
            .program
            .workouts
            .iter()
            .find(|m| m.name == w.name)
            .unwrap();
        assert_eq!(w.id, here.id, "{} keeps its id", w.name);
    }
    let overrides = target.account.overrides.clone();
    let set = target
        .call()
        .record_program(adopted, "person:Sam", "")
        .unwrap();
    assert!(set.iter().all(|p| !p.error), "{set:?}");
    assert_eq!(target.account.overrides, overrides, "hand-set weights stay");
}

/// Made as edits, a programme change lands on the programme as it is
/// when accepted: what the person changed meanwhile stays.
#[test]
fn edits_land_on_the_programme_as_it_is_by_then() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let arms = edited(
        &app,
        json!([{ "set": "workouts[arms]", "value": {
            "name": "Arms", "exercises": ["barbell_curl", "skull_crusher"] } }]),
    );
    let id = from(&mut app, "Sam", vec![arms]).unwrap();
    let gone = app.account.program.workouts[0].id.clone();
    app.call()
        .delete_template(DeleteTemplateRequest {
            template_id: gone.clone(),
        })
        .unwrap();
    let shown = &app.view().changes()[0];
    assert!(!shown.program_moved, "nothing of theirs is undone");
    let workouts = &shown.steps[0].diff.as_ref().unwrap().workouts;
    assert_eq!(
        workouts
            .iter()
            .map(|w| (w.verb, w.name.as_str()))
            .collect::<Vec<_>>(),
        [(ChangeVerb::Add as i32, "Arms")]
    );
    assert_eq!(answer(&mut app, &id, true).problem, "");
    assert!(app.account.program.workout("arms").is_some());
    assert!(app.account.program.workout(&gone).is_none());

    // One that no longer fits says so, in words, and records nothing.
    let first = app.account.program.workouts[0].id.clone();
    let rest = edited(
        &app,
        json!([{ "set": format!("workouts[{first}].rotation"), "value": false }]),
    );
    let id = from(&mut app, "Sam", vec![rest]).unwrap();
    app.call()
        .delete_template(DeleteTemplateRequest { template_id: first })
        .unwrap();
    assert_eq!(
        app.view().changes()[0].problem,
        "It doesn't fit your programme as it is now"
    );
    let logged = app.log.len();
    assert!(!answer(&mut app, &id, true).problem.is_empty());
    assert_eq!(app.log.len(), logged);
}

/// An import's lift sorted on a yes: into another lift, its history
/// with it, carried by the answer; or one of its own, its muscles put
/// right. Sorted meanwhile, it says so.
#[test]
fn a_lift_is_sorted_on_a_yes() {
    let sort = |exercise: &str, into: &str| ChangeOp::SortLift {
        exercise: exercise.into(),
        into: into.into(),
        weights: Default::default(),
        equipment: String::new(),
    };
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let mut mine = (*app.account.program.0).clone();
    for (key, name) in [("shrug_x", "Shrugs (Strong)"), ("sled", "Sled")] {
        let like = mine.exercise("barbell_row").unwrap().clone();
        mine.exercises.push(schlift_core::program::ExerciseDef {
            key: key.into(),
            name: name.into(),
            builtin: false,
            unsorted: true,
            also_called: Vec::new(),
            ..like
        });
    }
    app.call()
        .set_program(SetProgramRequest {
            program_json: mine.to_json(),
            ..Default::default()
        })
        .unwrap();
    // Many workouts: each is thrown away and imported again.
    for day in 1..=40 {
        import_session(&mut app, "shrug_x", 135.0, 5, &[5, 5], NOW - day * DAY);
    }
    let id = from(&mut app, "me", vec![sort("shrug_x", "barbell_row")]).unwrap();
    let late = from(&mut app, "Sam", vec![sort("shrug_x", "")]).unwrap();
    let line = &app.view().changes()[0].steps[0].lines[0];
    assert!(
        line.starts_with("Shrugs (Strong): The same lift as "),
        "{line}"
    );
    assert_eq!(answer(&mut app, &id, true).problem, "");
    assert!(app.account.program.exercise("shrug_x").is_none());
    assert_eq!(app.account.workouts.len(), 40);
    assert!(app
        .account
        .workouts
        .iter()
        .all(|w| w.proposed_sets.iter().all(|s| s.exercise == "barbell_row")));
    let answered = app.log.last().unwrap();
    assert!(answered.plans_are_sane(), "the server takes it");
    let waiting = &app.view().changes()[0];
    assert_eq!(waiting.id, late);
    assert_eq!(waiting.problem, "The lift it sorts is sorted already");

    let own = ChangeOp::SortLift {
        exercise: "sled".into(),
        into: String::new(),
        weights: [("quads".to_string(), 1.0)].into(),
        equipment: "machine".into(),
    };
    let id = from(&mut app, "me", vec![own]).unwrap();
    assert_eq!(answer(&mut app, &id, true).problem, "");
    let sled = app.account.program.exercise("sled").unwrap();
    assert!(!sled.unsorted);
    if app.account.program.small() {
        assert!(sled.trains["vastus_lateralis"] > 0.0, "a group's muscles");
    } else {
        assert_eq!(sled.weights.len(), 1);
        assert_eq!(app.account.programs.last().unwrap().author, "person:me");
    }
}

#[test]
fn changes_survive_a_snapshot() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let a = from(&mut app, "Sam", vec![by_hand("squat", 100.0, 5)]).unwrap();
    let b = from(&mut app, "Sam", vec![by_hand("bench_press", 100.0, 5)]).unwrap();
    from(&mut app, "Alex", vec![by_hand("squat", 110.0, 5)]).unwrap();
    from(&mut app, "Kim", vec![by_hand("squat", 120.0, 5)]).unwrap();
    answer(&mut app, &a, true);
    answer(&mut app, &b, false);
    app.call().withdraw_changes("person:Alex").unwrap();
    let written = schlift_core::snapshot::snapshot(&app.account, 7);
    let (restored, seq) = schlift_core::snapshot::restore(&written).unwrap();
    assert_eq!(seq, 7);
    assert_eq!(restored, app.account);
    assert_eq!(restored.changes.len(), 4);
}
