//! An event as it is stored and sent: `Event` in
//! `proto/workout/v1/events.proto`, encoded and decoded by prost. A fact is
//! its message, or (for those holding a program) moved to and from it here
//! by [`AsMessage`].

use prost::encoding::{decode_key, decode_varint, WireType};
use prost::Message;

use super::{Event, Fact};
use crate::pb;

/// The largest event read: as large as a push may be, far past any real
/// one (a year's import is a few hundred KB).
pub const MAX_EVENT_BYTES: usize = 16 << 20;

/// A fact's type as its message, and back.
pub trait AsMessage: Sized {
    type Message;
    fn to_message(&self) -> Self::Message;
    /// An error for one that doesn't read as this (a programme document
    /// that isn't one).
    fn from_message(message: Self::Message) -> Result<Self, String>;
}

/// A fact that is its message.
impl<M: Message + Clone> AsMessage for M {
    type Message = M;

    fn to_message(&self) -> M {
        self.clone()
    }

    fn from_message(message: M) -> Result<M, String> {
        Ok(message)
    }
}

/// A programme document (or a part of one), as a fact holds it: its JSON,
/// as the core writes it.
pub fn document<T: serde::Serialize + ?Sized>(document: &T) -> String {
    // Plain data with text keys: writing it can't fail.
    serde_json::to_string(document).unwrap_or_default()
}

/// A programme document a fact holds, read.
pub fn read_document<T: serde::de::DeserializeOwned>(json: &str) -> Result<T, String> {
    serde_json::from_str(json).map_err(|e| e.to_string())
}

/// A oneof member as prost generates it, itself or (for a message that
/// holds its own kind, `ChangeAnswered`) boxed.
pub trait Owned<T> {
    fn owned(self) -> T;
}

impl<T> Owned<T> for T {
    fn owned(self) -> T {
        self
    }
}

impl<T> Owned<T> for Box<T> {
    fn owned(self) -> T {
        *self
    }
}

pub fn unboxed<T>(member: impl Owned<T>) -> T {
    member.owned()
}

impl Event {
    pub fn to_message(&self) -> pb::Event {
        pb::Event {
            seq: self.seq,
            id: self.id.clone(),
            at_ms: self.at_ms,
            fact: match self.fact {
                Fact::Unknown => None,
                _ => Some(self.fact.to_message()),
            },
        }
    }

    pub fn from_message(message: pb::Event) -> Result<Event, String> {
        Ok(Event {
            seq: message.seq,
            id: message.id,
            at_ms: message.at_ms,
            fact: match message.fact {
                Some(fact) => Fact::from_message(fact)?,
                None => Fact::Unknown,
            },
        })
    }
}

/// An event, as stored and sent.
pub fn encode(event: &Event) -> Vec<u8> {
    event.to_message().encode_to_vec()
}

/// An event as stored or sent. One of a kind this version doesn't know
/// reads, as `Fact::Unknown`; bytes that aren't an event, one past
/// [MAX_EVENT_BYTES], or a fact that doesn't read as its kind, don't.
pub fn decode(bytes: &[u8]) -> Result<Event, String> {
    if bytes.len() > MAX_EVENT_BYTES {
        return Err(format!("an event larger than {MAX_EVENT_BYTES} bytes"));
    }
    let message = pb::Event::decode(bytes).map_err(|e| e.to_string())?;
    Event::from_message(message)
}

/// The events of an `EventBatch`, each as its bytes, unread: the batch read
/// as a `RawBatch`, the same bytes. One at a time, so a caller can stop
/// (past a limit) before more is kept.
pub fn split(batch: &[u8]) -> impl Iterator<Item = Result<&[u8], String>> {
    let mut at = batch;
    let mut failed = false;
    std::iter::from_fn(move || {
        if at.is_empty() || failed {
            return None;
        }
        let next = next_event(&mut at);
        failed = next.is_err();
        Some(next)
    })
}

fn next_event<'a>(at: &mut &'a [u8]) -> Result<&'a [u8], String> {
    let bad = |e: prost::DecodeError| e.to_string();
    let (number, wire_type) = decode_key(at).map_err(bad)?;
    if (number, wire_type) != (1, WireType::LengthDelimited) {
        return Err("not a batch of events".into());
    }
    let len = usize::try_from(decode_varint(at).map_err(bad)?)
        .map_err(|_| "an event too long".to_string())?;
    if len > at.len() {
        return Err("an event cut short".into());
    }
    let (event, rest) = at.split_at(len);
    *at = rest;
    Ok(event)
}

/// Events as an `EventBatch`.
pub fn batch(events: &[Event]) -> Vec<u8> {
    pb::EventBatch {
        events: events.iter().map(Event::to_message).collect(),
    }
    .encode_to_vec()
}

/// Events, each as its bytes, as an `EventBatch` (a `RawBatch`).
pub fn raw_batch(events: Vec<Vec<u8>>) -> Vec<u8> {
    pb::RawBatch { events }.encode_to_vec()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::events::{SetCompleted, WorkoutDiscarded};

    fn event(n: i64, fact: Fact) -> Event {
        Event {
            seq: n,
            id: format!("e{n}"),
            at_ms: 1_000 + n,
            fact,
        }
    }

    #[test]
    fn split_reads_a_batch_as_a_raw_batch_does() {
        let events = vec![
            event(
                1,
                Fact::SetCompleted(SetCompleted {
                    workout_id: "w".into(),
                    actual_reps: 5,
                    actual_weight: 102.5,
                    ..Default::default()
                }),
            ),
            event(2, Fact::Unknown),
            event(
                3,
                Fact::WorkoutDiscarded(WorkoutDiscarded {
                    workout_id: "w".into(),
                    author: String::new(),
                }),
            ),
        ];
        let batch = batch(&events);
        let split: Vec<&[u8]> = split(&batch).collect::<Result<_, _>>().unwrap();
        let raw = pb::RawBatch::decode(batch.as_slice()).unwrap();
        assert_eq!(
            split,
            raw.events.iter().map(Vec::as_slice).collect::<Vec<_>>()
        );
        let read: Vec<Event> = split.iter().map(|e| decode(e).unwrap()).collect();
        assert_eq!(read, events);
        assert_eq!(raw_batch(raw.events), batch);
    }

    #[test]
    fn what_is_not_a_batch_does_not_split() {
        for bytes in [&[0x08, 0x01][..], &[0x0a, 0x05, 0x01], &[0x0a]] {
            assert!(split(bytes).any(|e| e.is_err()), "{bytes:?}");
        }
    }

    #[test]
    fn an_event_too_large_is_not_read() {
        let large = event(1, Fact::Unknown);
        let large = Event {
            id: "x".repeat(MAX_EVENT_BYTES),
            ..large
        };
        assert!(decode(&encode(&large)).is_err());
    }
}
