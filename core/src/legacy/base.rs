//! An account folded (`crate::snapshot`) before 26.52.3: the phase under
//! way and each change sent were text in it, as JSON.

use std::io::Read;

use prost::Message;
use serde_json::{json, Value};

use crate::events::wire::AsMessage;
use crate::events::{ChangeProposed, Fact};
use crate::pb::AccountSnapshot;

/// What was JSON in it; the rest is as it is now.
#[derive(Clone, PartialEq, Message)]
struct Texts {
    #[prost(string, tag = "16")]
    phase_start: String,
    #[prost(message, repeated, tag = "17")]
    changes: Vec<ChangeTexts>,
}

#[derive(Clone, PartialEq, Message)]
struct ChangeTexts {
    #[prost(string, tag = "3")]
    proposed: String,
}

/// A fact as it was stored in JSON, on its own.
fn fact(kind: &str, body: Value) -> Result<Fact, String> {
    super::read(json!({ "id": "base", kind: body })).map(|event| event.fact)
}

/// `state` with what was JSON in it in its place now, still folded by the
/// rules it says. One with none comes back the same account.
pub fn base(state: &[u8]) -> Result<Vec<u8>, String> {
    let mut bytes = Vec::new();
    zstd::Decoder::new(state)
        .map_err(|e| e.to_string())?
        .take(crate::snapshot::MAX_SNAPSHOT_BYTES)
        .read_to_end(&mut bytes)
        .map_err(|e| e.to_string())?;
    let texts = Texts::decode(bytes.as_slice()).map_err(|e| e.to_string())?;
    let mut now = AccountSnapshot::decode(bytes.as_slice()).map_err(|e| e.to_string())?;
    let parse = |text: &str| serde_json::from_str::<Value>(text).map_err(|e| e.to_string());
    if !texts.phase_start.is_empty() {
        let mut held = parse(&texts.phase_start)?;
        let at_ms = held["at_ms"].as_i64().ok_or("a phase with no start")?;
        let Fact::PhaseStarted(started) = fact("PhaseStarted", held["started"].take())? else {
            return Err("a phase that isn't one".into());
        };
        now.phase_started = Some(started);
        now.phase_started_at_ms = at_ms;
    }
    for (change, text) in now.changes.iter_mut().zip(&texts.changes) {
        if text.proposed.is_empty() {
            continue;
        }
        let Fact::ChangeProposed(proposed) = fact("ChangeProposed", parse(&text.proposed)?)? else {
            return Err("a change that isn't one".into());
        };
        change.proposed = Some(ChangeProposed::to_message(&proposed));
    }
    zstd::encode_all(now.encode_to_vec().as_slice(), crate::snapshot::LEVEL)
        .map_err(|e| e.to_string())
}
