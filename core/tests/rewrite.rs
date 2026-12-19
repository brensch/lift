//! The move to 2.0 (`schlift_core::rewrite`): the events stored before it,
//! one of every fact (`testdata/stored_events_before_2_0.json`, never
//! changed), move to exactly the start of `testdata/stored_events.json`,
//! the 2.0 events that every later core must keep reading
//! (`stored_events.rs`); after them come the kinds of fact added since,
//! which no rewrite made. `GOLDEN=rewrite` writes the start of that file
//! again from the move, to review in the diff.

use schlift_core::events::{Event, Fact};
use schlift_core::program::Program;
use serde_json::{json, Value};

const BEFORE: &str = include_str!("testdata/stored_events_before_2_0.json");

/// The built-in program as 1.x stored it.
const PROGRAM_BEFORE: &str = include_str!("testdata/program_before_2_0.json");

fn moved() -> Vec<Event> {
    let before: Vec<Value> = serde_json::from_str(BEFORE).unwrap();
    schlift_core::rewrite::account(&before)
}

#[test]
fn the_events_stored_before_move_to_the_2_0_events() {
    let moved = moved();
    let path = concat!(
        env!("CARGO_MANIFEST_DIR"),
        "/tests/testdata/stored_events.json"
    );
    let stored: Vec<Value> = serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap();
    // The facts added since 2.0 follow the moved ones.
    let since: Vec<Value> = stored.iter().skip(moved.len()).cloned().collect();
    let mut written: Vec<Value> = moved
        .iter()
        // Through text, as it is stored: a value would widen each f32.
        .map(|e| serde_json::from_str(&serde_json::to_string(e).unwrap()).unwrap())
        .collect();
    if std::env::var("GOLDEN").is_ok_and(|g| g == "rewrite") {
        // As events, which keep their fields in order.
        let mut whole = moved;
        whole.extend(
            since
                .into_iter()
                .map(|v| serde_json::from_value::<Event>(v).unwrap()),
        );
        let text = format!("{}\n", serde_json::to_string_pretty(&whole).unwrap());
        std::fs::write(path, text).unwrap();
        return;
    }
    written.extend(since);
    assert_eq!(written, stored, "GOLDEN=rewrite writes it again");
}

/// Every event reads (nothing is lost) and keeps its id, place and time.
#[test]
fn every_event_moves_in_its_place() {
    let before: Vec<Value> = serde_json::from_str(BEFORE).unwrap();
    let moved = moved();
    assert_eq!(moved.len(), before.len());
    for (old, new) in before.iter().zip(&moved) {
        assert_eq!(old["seq"].as_i64(), Some(new.seq));
        assert_eq!(old["id"].as_str(), Some(new.id.as_str()));
        assert_eq!(old["at_ms"].as_i64(), Some(new.at_ms));
        // A suggestion, which nothing writes any more, stays as it was.
        assert!(
            !matches!(&new.fact, Fact::Unknown(u) if !old[&u.name].is_object()),
            "{} reads",
            new.id
        );
    }
}

/// A 2.0 event is read as it is: moving twice moves once.
#[test]
fn a_moved_event_stays_as_it_is() {
    let moved = moved();
    let again: Vec<Value> = moved
        .iter()
        .map(|e| serde_json::to_value(e).unwrap())
        .collect();
    assert_eq!(schlift_core::rewrite::account(&again), moved);
}

/// Each fact's name is its key in the event's JSON.
#[test]
fn a_fact_is_named_by_its_key() {
    for event in moved() {
        let json = serde_json::to_value(&event).unwrap();
        assert!(
            json.get(event.fact.name()).is_some(),
            "{}",
            event.fact.name()
        );
    }
}

/// The built-in program as 1.x stored it moves to the built-in program:
/// every lift is planned as it was, from settings now. (Only its notes,
/// written for people, were written again.)
#[test]
fn the_built_in_program_moves_to_the_built_in_program() {
    let mut program: serde_json::Map<String, Value> = serde_json::from_str(PROGRAM_BEFORE).unwrap();
    schlift_core::rewrite::program_now(&mut program);
    let mut moved = Program::parse(&Value::Object(program).to_string()).unwrap();
    let builtin = Program::builtin();
    moved.notes = builtin.notes.clone();
    // The lifts added since 1.x come from the account (`set_program`).
    assert_eq!(moved.with_every_builtin(), *builtin);
}

/// A built-in muscle still named as the built-in program once named it is
/// named as it names it now, and stores no names; one the person named
/// keeps theirs.
#[test]
fn a_built_in_muscle_takes_the_name_it_has_now() {
    let glutes = |name: &str| {
        let mut program = serde_json::to_value(&*Program::builtin()).unwrap();
        for muscle in program["muscles"].as_array_mut().unwrap() {
            if muscle["key"] == "glutes" {
                muscle["name"] = name.into();
                muscle["short_name"] = name.into();
            }
        }
        json!({"seq": 1, "id": "p", "at_ms": 1, "ProgramSet": {"program": program}})
    };
    for (stored, shown, kept) in [("Glutes", "Ass", false), ("Bum", "Bum", true)] {
        let moved = schlift_core::rewrite::event(&glutes(stored)).unwrap();
        let Fact::ProgramSet(set) = &moved.fact else {
            panic!("a program")
        };
        let m = set.program.muscle("glutes").unwrap();
        assert_eq!((m.name.as_str(), m.short_name.as_str()), (shown, shown));
        let written = serde_json::to_value(&moved).unwrap();
        let muscles = written["ProgramSet"]["program"]["muscles"]
            .as_array()
            .unwrap();
        let glutes = muscles.iter().find(|m| m["key"] == "glutes").unwrap();
        assert_eq!(glutes.get("name").is_some(), kept, "{glutes}");
    }
}
