//! Events on the wire: an `EventBatch` (`proto/workout/v1/events.proto`),
//! zstd-compressed. Both ends of the Sync stream pack and unpack with these.
//! Each event is written as `events::wire` writes it, so one of a kind this
//! version doesn't know passes through unchanged.

use std::io::Read;

use crate::account::CoreError;
use crate::events::wire::{self, Field};
use crate::events::Event;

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
    let mut batch = Vec::new();
    let mut one = Vec::new();
    for event in events {
        one.clear();
        wire::encode_into(event, &mut one);
        wire::put_bytes(1, &one, &mut batch);
    }
    // In one call, so zstd sizes its window to the input, not to a stream.
    // Compressing to memory can't fail.
    zstd::bulk::compress(&batch, LEVEL).unwrap_or_default()
}

/// A batch the server sent: the account's events, however many.
pub fn unpack(packed: &[u8]) -> Result<Vec<Event>, CoreError> {
    unpack_at_most(packed, MAX_BATCH_BYTES, usize::MAX)
}

/// A batch a phone pushed, refused past `MAX_PUSH_BYTES` or
/// `MAX_EVENTS_PER_PUSH` events.
pub fn unpack_push(packed: &[u8]) -> Result<Vec<Event>, CoreError> {
    unpack_at_most(packed, MAX_PUSH_BYTES, MAX_EVENTS_PER_PUSH)
}

fn bad(e: impl std::fmt::Display) -> CoreError {
    CoreError::InvalidArgument(format!("bad batch: {e}"))
}

fn unpack_at_most(
    packed: &[u8],
    max_bytes: u64,
    max_events: usize,
) -> Result<Vec<Event>, CoreError> {
    let mut batch = Vec::new();
    zstd::stream::read::Decoder::new(packed)
        .map_err(bad)?
        .take(max_bytes + 1)
        .read_to_end(&mut batch)
        .map_err(bad)?;
    if batch.len() as u64 > max_bytes {
        return Err(bad(format!("larger than {max_bytes} bytes")));
    }
    let mut events = Vec::new();
    for field in wire::fields(&batch) {
        let (1, Field::Bytes(event)) = field.map_err(bad)? else {
            return Err(bad("not a batch of events"));
        };
        if events.len() == max_events {
            return Err(bad(format!("more than {max_events} events")));
        }
        events.push(wire::decode(event).map_err(bad)?);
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
            id: "x".repeat(MAX_PUSH_BYTES as usize),
            ..event(0)
        };
        let packed = pack(&[padded]);
        assert!(matches!(
            unpack_push(&packed),
            Err(CoreError::InvalidArgument(_))
        ));
        assert_eq!(unpack(&packed).unwrap().len(), 1);
        let zeros = vec![0; MAX_BATCH_BYTES as usize + 1];
        let packed = zstd::encode_all(zeros.as_slice(), LEVEL).unwrap();
        assert!(matches!(
            unpack(&packed),
            Err(CoreError::InvalidArgument(_))
        ));
    }

    #[test]
    fn unpack_refuses_what_is_not_a_batch_of_events() {
        // JSON, as sent before 26.52.2; an event without a fact; another
        // field; cut short.
        let empty = crate::pb::Event {
            id: "e".into(),
            ..Default::default()
        };
        let mut no_fact = Vec::new();
        wire::put_bytes(1, &prost::Message::encode_to_vec(&empty), &mut no_fact);
        let mut whole = Vec::new();
        wire::put_bytes(1, &wire::encode(&event(0)), &mut whole);
        for batch in [
            &b"[{\"seq\":0,\"id\":\"e\",\"at_ms\":1,\"WorkoutDiscarded\":{}}]"[..],
            &no_fact,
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
}
