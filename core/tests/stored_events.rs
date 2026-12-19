//! Events already stored, on phones and the server, must keep reading the
//! same. `testdata/stored_events.json` holds one of every fact as 1.0
//! stores it (made by `schlift_core::rewrite` from the events stored
//! before, `rewrite.rs`). A field renamed or removed (in a fact, or in a
//! message one holds) would be dropped on reading, and fails here; a field
//! added is fine, taking its default. Changing a fact's shape on purpose is
//! a step in `schlift_core::rewrite`, run over every stored account, with
//! `MIN_APP_VERSION` raised to the app that knows it.

use schlift_core::account::Account;
use schlift_core::events::{Event, Fact};
use serde_json::Value;

const STORED: &str = include_str!("testdata/stored_events.json");

/// Kinds no version writes any more, still in accounts: a friend's workout
/// sent before it was a `ChangeProposed`, and its answer.
const RETIRED: [&str; 2] = ["ProgramSuggested", "SuggestionAnswered"];

/// Sent and received, every fact is the same event; and on the way it holds
/// nothing the version before can't read (it refuses a role `amrap`).
#[test]
fn every_fact_travels_in_a_shape_the_version_before_reads() {
    let events: Vec<Event> = serde_json::from_str(STORED).unwrap();
    let packed = schlift_core::sync::pack(&events);
    let sent = String::from_utf8(zstd::decode_all(packed.as_slice()).unwrap()).unwrap();
    assert!(STORED.contains(r#""role": "amrap""#) && sent.contains(r#""amrap":true"#));
    for unread in [r#""role":"amrap""#, r#""role":5"#] {
        assert!(!sent.contains(unread), "{unread} was sent");
    }
    assert_eq!(schlift_core::sync::unpack(&packed).unwrap(), events);
}

/// Everything in `stored` is in `read`, the same: `read` may hold more.
fn holds(read: &Value, stored: &Value, path: &str) -> Result<(), String> {
    match (read, stored) {
        (Value::Object(read), Value::Object(stored)) => {
            for (key, value) in stored {
                let path = format!("{path}.{key}");
                let read = read.get(key).ok_or(format!("{path} was dropped"))?;
                holds(read, value, &path)?;
            }
            Ok(())
        }
        (Value::Array(read), Value::Array(stored)) if read.len() == stored.len() => read
            .iter()
            .zip(stored)
            .enumerate()
            .try_for_each(|(i, (read, stored))| holds(read, stored, &format!("{path}[{i}]"))),
        _ if read == stored => Ok(()),
        _ => Err(format!("{path} reads as {read}, stored as {stored}")),
    }
}

#[test]
fn stored_events_read_the_same() {
    let stored: Vec<Value> = serde_json::from_str(STORED).unwrap();
    for value in &stored {
        let event: Event = serde_json::from_value(value.clone())
            .unwrap_or_else(|e| panic!("{value} no longer reads: {e}"));
        // With every_fact_is_stored, this proves each variant is in
        // Fact::KINDS: one missing would read back as Unknown and fold as
        // nothing.
        assert!(
            !matches!(&event.fact, Fact::Unknown(u) if !RETIRED.contains(&u.name.as_str())),
            "{value} reads as a kind this version doesn't know: add it to Fact::KINDS"
        );
        // Through text, as it is stored: a value would widen each f32.
        let read: Value = serde_json::from_str(&serde_json::to_string(&event).unwrap()).unwrap();
        if let Err(problem) = holds(&read, value, &event.id) {
            panic!("{problem}");
        }
    }
}

#[test]
fn every_fact_is_stored() {
    // Serde names every variant when refusing one it doesn't know.
    let refused = serde_json::from_str::<Fact>(r#"{"":null}"#)
        .unwrap_err()
        .to_string();
    let (_, names) = refused.split_once("expected one of ").unwrap();
    let stored: Vec<Value> = serde_json::from_str(STORED).unwrap();
    for name in names.split(", ") {
        let name = name.split('`').nth(1).unwrap();
        assert!(
            stored.iter().any(|event| event.get(name).is_some()),
            "no {name} in testdata/stored_events.json: add one"
        );
    }
}

/// A retired kind stays in the account as it came, and changes nothing. The
/// programme an accepted suggestion made is its own `ProgramSet`, so no
/// programme goes with it.
#[test]
fn a_retired_fact_folds_as_nothing() {
    let stored: Vec<Event> = serde_json::from_str(STORED).unwrap();
    let without: Vec<Event> = stored
        .iter()
        .filter(|e| !RETIRED.contains(&e.fact.name()))
        .cloned()
        .collect();
    assert_eq!(stored.len() - without.len(), RETIRED.len(), "both are kept");
    assert_eq!(Account::fold(&stored), Account::fold(&without));
    let mut account = Account::default();
    for event in stored.iter().filter(|e| RETIRED.contains(&e.fact.name())) {
        assert!(account.replay(event).is_some(), "folded as nothing");
        assert_eq!(account, Account::default());
        // A phone's, still unsent: taken as it is, it holds up no push.
        assert!(event.reads_back() && event.plans_are_sane());
    }
}
