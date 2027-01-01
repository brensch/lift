//! The moves of events stored as JSON (`schlift_core::legacy`): the events
//! stored before 2.0, one of every fact then
//! (`testdata/stored_events_before_2_0.json`, never changed), move to
//! exactly the events at the start of `testdata/stored_events.json`, the
//! JSON stored until 26.52.3 (`stored_events.rs`); after them come the kinds
//! of fact added since, which no move made.

use schlift_core::events::wire::AsMessage;
use schlift_core::events::{ChangeOp, Event, Fact, OverrideSet};
use schlift_core::program::{Program, Progression, Role};
use serde_json::{json, Value};

const BEFORE: &str = include_str!("testdata/stored_events_before_2_0.json");
const STORED: &str = include_str!("testdata/stored_events.json");

/// The built-in program as 1.x stored it.
const PROGRAM_BEFORE: &str = include_str!("testdata/program_before_2_0.json");

fn read(json: &str) -> Vec<Event> {
    let stored: Vec<Value> = serde_json::from_str(json).unwrap();
    stored
        .into_iter()
        .map(|v| schlift_core::legacy::read(v).unwrap())
        .collect()
}

#[test]
fn the_events_stored_before_move_to_the_2_0_events() {
    let moved = read(BEFORE);
    let stored = read(STORED);
    assert_eq!(moved, stored[..moved.len()]);
}

/// Every event reads (nothing is lost) and keeps its id, place and time,
/// and its kind: a suggestion, which nothing writes any more, is retired.
#[test]
fn every_event_moves_in_its_place() {
    let before: Vec<Value> = serde_json::from_str(BEFORE).unwrap();
    let moved = read(BEFORE);
    assert_eq!(moved.len(), before.len());
    for (old, new) in before.iter().zip(&moved) {
        assert_eq!(old["seq"].as_i64(), Some(new.seq));
        assert_eq!(old["id"].as_str(), Some(new.id.as_str()));
        assert_eq!(old["at_ms"].as_i64(), Some(new.at_ms));
        let named = match new.fact {
            Fact::Retired(_) => ["ProgramSuggested", "SuggestionAnswered"]
                .iter()
                .any(|name| old.get(name).is_some()),
            _ => old.get(new.fact.name()).is_some(),
        };
        assert!(named, "{} reads as {}", new.id, new.fact.name());
    }
}

/// The built-in program as 1.x stored it moves to the built-in program:
/// every lift is planned as it was, from settings now. (Only its notes,
/// written for people, were written again, and the lifts that counted the
/// wrong thing put right.)
#[test]
fn the_built_in_program_moves_to_the_built_in_program() {
    let mut program: serde_json::Map<String, Value> = serde_json::from_str(PROGRAM_BEFORE).unwrap();
    schlift_core::legacy::program_now(&mut program);
    let mut moved = Program::parse(&Value::Object(program).to_string()).unwrap();
    let builtin = Program::builtin_before();
    moved.notes = builtin.notes.clone();
    // The lifts added since 1.x come from the account (`set_program`).
    let moved = moved.with_every_builtin();
    assert_eq!(moved.corrected(), Some((*builtin).clone()));
}

/// A built-in muscle still named as the built-in program once named it is
/// named as it names it now, and stores no names; one the person named
/// keeps theirs.
#[test]
fn a_built_in_muscle_takes_the_name_it_has_now() {
    let glutes = |name: &str| {
        let mut program = serde_json::to_value(&*Program::builtin_before()).unwrap();
        for muscle in program["muscles"].as_array_mut().unwrap() {
            if muscle["key"] == "glutes" {
                muscle["name"] = name.into();
                muscle["short_name"] = name.into();
            }
        }
        json!({"seq": 1, "id": "p", "at_ms": 1, "ProgramSet": {"program": program}})
    };
    for (stored, shown, kept) in [("Glutes", "Ass", false), ("Bum", "Bum", true)] {
        let moved = schlift_core::legacy::read(glutes(stored)).unwrap();
        let Fact::ProgramSet(set) = &moved.fact else {
            panic!("a program")
        };
        let m = set.program.muscle("glutes").unwrap();
        assert_eq!((m.name.as_str(), m.short_name.as_str()), (shown, shown));
        let written: Value = serde_json::from_str(&set.to_message().program_json).unwrap();
        let muscles = written["muscles"].as_array().unwrap();
        let glutes = muscles.iter().find(|m| m["key"] == "glutes").unwrap();
        assert_eq!(glutes.get("name").is_some(), kept, "{glutes}");
    }
}

/// A program aiming at reps left in the tank (before 26.51.8): its lifts say
/// so in a hint, where they said which scheme they do, and keep the scheme
/// (a lift progresses from its last session done the same way). One that
/// does another scheme doesn't show a hint from the level under it.
#[test]
fn reps_left_become_a_hint() {
    let step = |role: &str, rir: Option<i32>| {
        let mut step =
            json!({"role": role, "count": if role == "top" { json!(1) } else { json!("rest") }});
        if let Some(rir) = rir {
            step["rir"] = rir.into();
        }
        step
    };
    let mut program = serde_json::to_value(&*Program::builtin_before()).unwrap();
    let defaults = program["defaults"].as_object_mut().unwrap();
    defaults.remove("answers");
    defaults.insert("scheme".into(), "one".into());
    let schemes = program["schemes"].as_object_mut().unwrap();
    for (name, steps) in [
        ("one", json!([step("working", Some(1))])),
        ("two", json!([step("working", Some(2))])),
        (
            "top",
            json!([step("top", Some(1)), step("backoff", Some(3))]),
        ),
        (
            "backs",
            json!([step("top", None), step("backoff", Some(2))]),
        ),
        (
            "down",
            json!([
                {"role": "working", "count": 1, "rir": 3},
                {"role": "working", "count": 1, "rir": 2},
                {"role": "working", "count": 1, "amrap": true, "rir": 0}
            ]),
        ),
    ] {
        schemes.insert(name.into(), json!({"steps": steps}));
    }
    let does = [
        ("bench_press", "two"),
        ("squat", "top"),
        ("deadlift", "backs"),
        ("leg_press", "down"),
        ("lunge", "straight"),
    ];
    for e in program["exercises"].as_array_mut().unwrap() {
        if let Some((_, scheme)) = does.iter().find(|(key, _)| e["key"] == *key) {
            e["settings"] = json!({"scheme": scheme});
        }
        if e["key"] == "plank" {
            e["settings"] = json!({"progression": {
                "kind": "formula", "let": {"left": "last.rir"}, "sets": null, "reps": "5",
                "weight": "if(left < 0, last.weight, last.weight + last.rir)",
                "rest_seconds": null, "note": "Reads last.rir"
            }});
        }
    }
    let Value::Object(mut program) = program else {
        panic!("a program")
    };
    schlift_core::legacy::program_now(&mut program);
    let once = program.clone();
    schlift_core::legacy::program_now(&mut program);
    assert_eq!(program, once, "moving twice moves once");
    let moved = Program::parse(&Value::Object(program).to_string()).unwrap();
    let hint = |key: &str| moved.resolve(key, Default::default()).hint;
    assert_eq!(
        hint("crunch"),
        "Aim to leave 1 rep in the tank on each set."
    );
    assert_eq!(
        hint("bench_press"),
        "Aim to leave 2 reps in the tank on each set."
    );
    assert_eq!(
        hint("squat"),
        "Aim to leave 1 rep in the tank on the top set, 3 on the back-offs."
    );
    assert_eq!(
        hint("deadlift"),
        "Aim to leave 2 reps in the tank on the back-offs."
    );
    assert_eq!(
        hint("leg_press"),
        "Reps to leave in the tank: 3, then 2, then 0."
    );
    assert_eq!(hint("lunge"), "");
    let resolved = moved.resolve("bench_press", Default::default());
    assert_eq!(resolved.scheme, "two");
    assert_eq!(moved.schemes["down"].steps[2].role, Role::Amrap);
    let steps = resolved.answers.unwrap();
    assert_eq!((steps.easy, steps.perfect, steps.hard), (2, 1, 0));
    let Progression::Formula(formula) = moved.resolve("plank", Default::default()).progression
    else {
        panic!("a formula")
    };
    assert_eq!(
        formula.weight,
        "if(left < 0, last.weight, last.weight + (-1))"
    );
}

/// A program that doesn't ask how a lift went keeps not asking: only one
/// from before it could say is given what each answer does.
#[test]
fn a_program_that_asks_nothing_still_asks_nothing() {
    let mut program = serde_json::to_value(&*Program::builtin_before()).unwrap();
    program["defaults"]["answers"] = "none".into();
    let Value::Object(mut program) = program else {
        panic!("a program")
    };
    schlift_core::legacy::program_now(&mut program);
    assert_eq!(program["defaults"]["answers"], "none");
}

/// A change stored as setting a lift's weight by hand (`SetByHand`, until
/// 26.52) reads as a `SetWeight`, the same numbers.
#[test]
fn a_weight_set_by_hand_is_a_set_weight() {
    let stored = json!({"seq": 1, "id": "e1", "at_ms": 1, "ChangeProposed": {"ops": [
        {"SetByHand": {"exercise": "squat", "weight": 225.0, "reps": 5, "sets": 3}}
    ]}});
    let moved = schlift_core::legacy::read(stored).unwrap();
    let Fact::ChangeProposed(proposed) = moved.fact else {
        panic!("a change")
    };
    assert_eq!(
        proposed.ops,
        [ChangeOp::SetWeight(OverrideSet {
            exercise: "squat".into(),
            weight: 225.0,
            reps: 5,
            sets: Some(3),
            clear_sets: false,
        })]
    );
}

/// A body stored as a letter alone reads as how far it is from F to M; one
/// with a letter beside that, for an app that knew no other, by the number.
/// None is changed where it is stored.
#[test]
fn a_body_stored_as_a_letter_is_a_number() {
    use schlift_core::events::{wire, SettingUpdated};
    use schlift_core::pb::{user_setting, BodyFigureConfig, UserSetting};
    use schlift_core::rewrite::{self, Stored};
    for (figure, stored, mix) in [
        ("m", 0.0, 1.0),
        ("f", 0.0, 0.0),
        ("m", 0.6, 0.6),
        ("f", 0.35, 0.35),
        ("", 0.35, 0.35),
        ("", 0.0, 0.0),
    ] {
        let event = Event {
            seq: 1,
            id: "body".into(),
            at_ms: 1,
            fact: Fact::SettingUpdated(SettingUpdated {
                setting: Some(UserSetting {
                    setting: Some(user_setting::Setting::BodyFigure(BodyFigureConfig {
                        figure: figure.into(),
                        mix: stored,
                        ..Default::default()
                    })),
                }),
            }),
        };
        let read = rewrite::read(Stored::Proto(&wire::encode(&event))).unwrap();
        assert_eq!(read, event);
        let folded = schlift_core::account::Account::fold([&event]);
        assert_eq!(folded.body_mix(), mix);
        // Once the account is switched the letter has gone, and says no more.
        let told = Event {
            id: "told".into(),
            fact: Fact::MuscleGroupsOrdered(Default::default()),
            ..event.clone()
        };
        let alone = Some(UserSetting {
            setting: Some(user_setting::Setting::BodyFigure(BodyFigureConfig {
                mix,
                ..Default::default()
            })),
        });
        for order in [[&event, &told], [&told, &event]] {
            let account = schlift_core::account::Account::fold(order);
            assert_eq!(account.settings.first(), alone.as_ref());
        }
    }
}

/// A lift never done starts as far between M's typical weight and F's as
/// the body is, and at either end from exactly that one.
#[test]
fn a_body_between_starts_between() {
    let calibration = &Program::builtin().calibration;
    let start = |mix| calibration.typical_start(mix, "squat");
    assert_eq!(start(1.0), Some(135.0));
    assert_eq!(start(0.5), Some(105.0));
    assert_eq!(start(0.0), Some(75.0));
    assert_eq!(calibration.typical_start(0.5, "no_such_lift"), None);
}
