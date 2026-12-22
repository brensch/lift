//! Events as they were stored before 26.52.3, as JSON: read by the one
//! rewrite of the server's files to protobuf, by a phone moving its file
//! (format 7 to 8) and by the import of an export from before. Nothing else
//! knows that shape, and this module is frozen: it is never edited, only
//! deleted once no such JSON is worth reading.
//!
//! An event is read in three steps: its JSON moved to the last shape JSON
//! had (`moves`, every step a rewrite ever made); read (serde) into the
//! messages events were stored as then (`stored.proto`, a frozen copy of
//! 26.52.3's, and the few facts whose JSON held a program as a document of
//! its own, `facts`); and those messages' bytes, 26.52.3's encoding, read
//! as an event as any other is (`events::wire`), by whatever moves the core
//! makes of stored protobuf from then on (`crate::rewrite`).

use prost::Message;
use serde_json::{Map, Value};

use crate::events::{wire, Event};

mod base;
mod facts;
mod moves;

pub use base::base;
pub use moves::program_now;

/// The messages events were stored as when JSON was last stored, frozen,
/// with the serde derives that read that JSON (`build.rs`).
pub(crate) mod pb {
    include!(concat!(env!("OUT_DIR"), "/legacy/workout.v1.rs"));
}

/// Whether a field is at its default: as serde wrote one then, left out.
pub(crate) fn is_default<T: Default + PartialEq>(value: &T) -> bool {
    *value == T::default()
}

/// An event as it was stored in JSON, as it is now; an error for one that
/// doesn't read (of a kind never known, or not an event).
pub fn read(mut stored: Value) -> Result<Event, String> {
    moves::move_event(&mut stored);
    wire::decode(&encoded(stored)?)
}

/// An event as it was stored in JSON, as 26.52.3 encodes it.
pub fn encoded(stored: Value) -> Result<Vec<u8>, String> {
    let Value::Object(mut object) = stored else {
        return Err("an event that isn't an object".into());
    };
    let number = |key: &str, object: &mut Map<String, Value>| {
        object.remove(key).map_or(Ok(0), |v| {
            v.as_i64()
                .ok_or(format!("an event whose {key} isn't a number"))
        })
    };
    let seq = number("seq", &mut object)?;
    let at_ms = number("at_ms", &mut object)?;
    let id = match object.remove("id") {
        Some(Value::String(id)) => id,
        _ => return Err("an event without an id".into()),
    };
    let mut entries = object.into_iter();
    let (Some((kind, body)), None) = (entries.next(), entries.next()) else {
        return Err(format!("event {id} doesn't hold one fact"));
    };
    let fact = facts::read(&kind, body).map_err(|e| format!("event {id}: {e}"))?;
    Ok(pb::Event {
        seq,
        id,
        at_ms,
        fact: Some(fact),
    }
    .encode_to_vec())
}

/// An event as it was stored in JSON, as it is now; None if it doesn't
/// read.
pub fn event(stored: &Value) -> Option<Event> {
    read(stored.clone()).ok()
}

/// A workout's heart rate as a phone kept it apart from its events until
/// 26.52.3 (its start, and its readings packed as text; none is empty).
pub fn heart_rate(
    workout_id: &str,
    start_ms: i64,
    packed: &str,
) -> Result<crate::events::HeartRateRecorded, String> {
    let legacy = facts::HeartRateRecorded {
        workout_id: workout_id.to_string(),
        start_ms,
        packed: packed.to_string(),
    }
    .message()?;
    // The frozen message is 26.52.3's, field for field.
    crate::events::HeartRateRecorded::decode(legacy.encode_to_vec().as_slice())
        .map_err(|e| e.to_string())
}
