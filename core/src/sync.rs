//! Events on the wire: an `EventBatch` (`proto/workout/v1/events.proto`),
//! zstd-compressed. Both ends of the Sync stream pack and unpack with these.

use std::io::Read;

use crate::account::CoreError;
use crate::events::{wire, Event};

/// zstd's default: a good ratio at a cost nobody notices for a few events.
const LEVEL: i32 = 3;

/// The most a batch from the server may decompress to: a whole account's
/// history, years of it.
const MAX_BATCH_BYTES: u64 = 64 << 20;

/// The most a pushed batch may decompress to. The largest real push, a whole
/// imported history, is a few MB; this bounds what a crafted push can make
/// the server hold.
const MAX_PUSH_BYTES: u64 = 16 << 20;

/// The most events one push may hold. Far above anything a phone records (an
/// outbox after weeks offline, an import of years of training); counted
/// while reading, before more are kept.
pub const MAX_EVENTS_PER_PUSH: usize = 100_000;

pub fn pack(events: &[Event]) -> Vec<u8> {
    compress(&wire::batch(events))
}

/// Events already encoded (as stored), packed as [pack] packs them.
pub fn pack_raw(events: Vec<Vec<u8>>) -> Vec<u8> {
    compress(&wire::raw_batch(events))
}

fn compress(batch: &[u8]) -> Vec<u8> {
    // In one call, so zstd sizes its window to the input, not to a stream.
    // Compressing to memory can't fail.
    zstd::bulk::compress(batch, LEVEL).unwrap_or_default()
}

/// A batch the server sent: the account's events, however many.
pub fn unpack(packed: &[u8]) -> Result<Vec<Event>, CoreError> {
    let batch = decompress(packed, MAX_BATCH_BYTES)?;
    read(&batch, usize::MAX, |_, event| Ok(event))
}

/// A batch the server sent, each event with its bytes as they came: what a
/// phone keeps, so an event of a kind it doesn't know yet reads as that
/// kind once it does.
pub fn unpack_raw(packed: &[u8]) -> Result<Vec<(Vec<u8>, Event)>, CoreError> {
    let batch = decompress(packed, MAX_BATCH_BYTES)?;
    read(&batch, usize::MAX, |bytes, event| {
        Ok((bytes.to_vec(), event))
    })
}

/// A batch a phone pushed, refused past `MAX_PUSH_BYTES` or
/// `MAX_EVENTS_PER_PUSH` events, or holding a fact of a kind this version
/// doesn't know: the server is deployed before any app that writes a new
/// kind, so no app sends one it doesn't know.
pub fn unpack_push(packed: &[u8]) -> Result<Vec<Event>, CoreError> {
    let batch = decompress(packed, MAX_PUSH_BYTES)?;
    read(&batch, MAX_EVENTS_PER_PUSH, |_, event| {
        if event.fact.is_unknown() {
            return Err(bad(format!("{} is of a kind not known here", event.id)));
        }
        Ok(event)
    })
}

fn bad(e: impl std::fmt::Display) -> CoreError {
    CoreError::InvalidArgument(format!("bad batch: {e}"))
}

fn decompress(packed: &[u8], max_bytes: u64) -> Result<Vec<u8>, CoreError> {
    let mut batch = Vec::new();
    zstd::stream::read::Decoder::new(packed)
        .map_err(bad)?
        .take(max_bytes + 1)
        .read_to_end(&mut batch)
        .map_err(bad)?;
    if batch.len() as u64 > max_bytes {
        return Err(bad(format!("larger than {max_bytes} bytes")));
    }
    Ok(batch)
}

/// Each event of a batch, decoded and taken by `keep`; refused once it
/// holds more than `max_events`.
fn read<T>(
    batch: &[u8],
    max_events: usize,
    mut keep: impl FnMut(&[u8], Event) -> Result<T, CoreError>,
) -> Result<Vec<T>, CoreError> {
    let mut events = Vec::new();
    for bytes in wire::split(batch) {
        let bytes = bytes.map_err(bad)?;
        if events.len() == max_events {
            return Err(bad(format!("more than {max_events} events")));
        }
        events.push(keep(bytes, wire::decode(bytes).map_err(bad)?)?);
    }
    Ok(events)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::events::{Fact, WorkoutDiscarded};

    fn event(n: usize) -> Event {
        Event {
            seq: 0,
            id: format!("e{n}"),
            at_ms: 1,
            fact: Fact::WorkoutDiscarded(WorkoutDiscarded {
                workout_id: "w".into(),
                ..Default::default()
            }),
        }
    }

    #[test]
    fn unpack_reverses_pack() {
        let events: Vec<Event> = (0..3).map(event).collect();
        assert_eq!(unpack(&pack(&events)).unwrap(), events);
    }

    #[test]
    fn unpack_push_takes_a_push_at_the_limit_and_refuses_one_past_it() {
        let events: Vec<Event> = (0..MAX_EVENTS_PER_PUSH).map(event).collect();
        assert_eq!(
            unpack_push(&pack(&events)).unwrap().len(),
            MAX_EVENTS_PER_PUSH
        );
        let more: Vec<Event> = (0..=MAX_EVENTS_PER_PUSH).map(event).collect();
        assert!(matches!(
            unpack_push(&pack(&more)),
            Err(CoreError::InvalidArgument(_))
        ));
        assert_eq!(unpack(&pack(&more)).unwrap().len(), MAX_EVENTS_PER_PUSH + 1);
    }

    #[test]
    fn unpack_refuses_a_batch_that_expands_past_its_limit() {
        let padded = Event {
            id: "x".repeat(MAX_PUSH_BYTES as usize / 2),
            ..event(0)
        };
        let packed = pack(&[padded.clone(), padded]);
        assert!(matches!(
            unpack_push(&packed),
            Err(CoreError::InvalidArgument(_))
        ));
        assert_eq!(unpack(&packed).unwrap().len(), 2);
        let zeros = vec![0; MAX_BATCH_BYTES as usize + 1];
        let packed = zstd::encode_all(zeros.as_slice(), LEVEL).unwrap();
        assert!(matches!(
            unpack(&packed),
            Err(CoreError::InvalidArgument(_))
        ));
    }

    #[test]
    fn unpack_refuses_what_is_not_a_batch_of_events() {
        // JSON, as sent before 26.52.3; another field; cut short.
        let whole = wire::batch(&[event(0)]);
        for batch in [
            &b"[{\"seq\":0,\"id\":\"e\",\"at_ms\":1,\"WorkoutDiscarded\":{}}]"[..],
            b"\x10\x01",
            &whole[..whole.len() - 1],
        ] {
            let packed = zstd::encode_all(batch, LEVEL).unwrap();
            assert!(
                unpack(&packed).is_err(),
                "{}",
                String::from_utf8_lossy(batch)
            );
        }
        assert!(unpack(b"not zstd").is_err());
    }

    /// A phone takes an event of a kind it doesn't know (and keeps its
    /// bytes); the server, which knows every kind an app may write, refuses
    /// a push holding one, or an answer carrying one.
    #[test]
    fn only_a_phone_takes_a_kind_it_does_not_know() {
        let unknown = Event {
            fact: Fact::Unknown,
            ..event(1)
        };
        let packed = pack(&[event(0), unknown.clone()]);
        let raw = unpack_raw(&packed).unwrap();
        assert_eq!(raw[1].1, unknown);
        assert_eq!(wire::decode(&raw[1].0).unwrap(), unknown);
        assert!(unpack_push(&packed).is_err());
        let carried = Event {
            fact: Fact::ChangeAnswered(crate::events::ChangeAnswered {
                change_id: "c".into(),
                accepted: true,
                withdrawn: false,
                facts: vec![Fact::Unknown],
                replaced_by: String::new(),
                said: Vec::new(),
            }),
            ..event(2)
        };
        assert!(unpack_push(&pack(&[carried])).is_err());
        assert_eq!(unpack_push(&pack(&[event(0)])).unwrap(), vec![event(0)]);
    }
}
