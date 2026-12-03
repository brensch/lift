//! The move to 1.0 (`schlift_core::rewrite`): the events stored before it,
//! one of every fact (`testdata/stored_events_before_1_0.json`, never
//! changed), move to exactly `testdata/stored_events.json`, the 1.0 events
//! that every later core must keep reading (`stored_events.rs`).
//! `GOLDEN=rewrite` writes that file again from the move, to review in the
//! diff.

use schlift_core::events::{Event, Fact};
use serde_json::Value;

const BEFORE: &str = include_str!("testdata/stored_events_before_1_0.json");

fn moved() -> Vec<Event> {
    let before: Vec<Value> = serde_json::from_str(BEFORE).unwrap();
    schlift_core::rewrite::account(&before)
}

#[test]
fn the_events_stored_before_move_to_the_1_0_events() {
    let moved = moved();
    let written = format!("{}\n", serde_json::to_string_pretty(&moved).unwrap());
    let path = concat!(
        env!("CARGO_MANIFEST_DIR"),
        "/tests/testdata/stored_events.json"
    );
    if std::env::var("GOLDEN").is_ok_and(|g| g == "rewrite") {
        std::fs::write(path, &written).unwrap();
    }
    let stored = std::fs::read_to_string(path).unwrap();
    assert_eq!(written, stored, "GOLDEN=rewrite writes it again");
}

/// Every event reads (nothing is lost), keeps its id and order, and every
/// time is the second it was, in ms.
#[test]
fn every_event_moves_with_its_time_in_ms() {
    let before: Vec<Value> = serde_json::from_str(BEFORE).unwrap();
    let moved = moved();
    assert_eq!(moved.len(), before.len());
    for (n, (old, new)) in before.iter().zip(&moved).enumerate() {
        assert_eq!(new.seq, n as i64 + 1);
        assert_eq!(old["id"].as_str(), Some(new.id.as_str()));
        assert!(!matches!(new.fact, Fact::Unknown(_)), "{} reads", new.id);
        let at = old["at"].as_i64().unwrap() * 1000;
        match (&new.fact, old.get("WorkoutNoted")) {
            // A note's time is the time it was given, when it was new.
            (Fact::WorkoutNoted(noted), Some(was)) if noted.note_id == new.id => {
                let given = was["at"]
                    .as_i64()
                    .filter(|a| *a > 0)
                    .map_or(at, |a| a * 1000);
                assert_eq!(new.at_ms, given);
            }
            _ => assert_eq!(new.at_ms, at, "{}", new.id),
        }
        let old_time = |fact: &str, key: &str| old[fact][key].as_i64().map(|s| s * 1000);
        match &new.fact {
            Fact::WorkoutStarted(f) => {
                assert_eq!(
                    Some(f.started_at_ms),
                    old_time("WorkoutStarted", "started_at")
                )
            }
            Fact::SetStarted(f) => {
                assert_eq!(Some(f.started_at_ms), old_time("SetStarted", "started_at"))
            }
            Fact::SetCompleted(f) => {
                assert_eq!(
                    Some(f.completed_at_ms),
                    old_time("SetCompleted", "completed_at")
                )
            }
            Fact::WorkoutEnded(f) => {
                assert_eq!(Some(f.ended_at_ms), old_time("WorkoutEnded", "ended_at"))
            }
            Fact::WorkoutEndMoved(f) => {
                assert_eq!(Some(f.ended_at_ms), old_time("WorkoutEndMoved", "ended_at"))
            }
            _ => {}
        }
    }
}

/// A 1.0 event is read as it is: moving twice moves once.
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
