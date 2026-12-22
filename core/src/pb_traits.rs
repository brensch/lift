//! What every message a fact can hold has, generated from the descriptors
//! (`core/build/traits.rs`), so no list of fields is kept by hand.

use base64::Engine;
use serde_json::Value;

/// Whether every float the message holds, at any depth, is a number: no
/// NaN, no infinity. One that isn't would fold differently on another
/// device (NaN equals nothing), so no event holding one is recorded or
/// stored.
pub trait Finite {
    fn is_finite(&self) -> bool;
}

/// The message as JSON, for people and assistants to read (the live feed,
/// `schlift ledger events`); never stored or read back. A field at its
/// default is left out, a oneof is its member's name, an enum its number,
/// and a `*_json` field the document it holds, under its name without
/// `_json`.
pub trait ToJson {
    fn to_json(&self) -> Value;
}

/// An f32 as people write it (`0.1`, not its f64 widening's
/// `0.10000000149011612`); null if it isn't a number.
pub fn float32(value: f32) -> Value {
    float64(value.to_string().parse().unwrap_or(f64::NAN))
}

/// An f64; null if it isn't a number.
pub fn float64(value: f64) -> Value {
    serde_json::Number::from_f64(value).map_or(Value::Null, Value::Number)
}

/// A JSON document held as text, as itself; as the text if it isn't one.
pub fn document(text: &str) -> Value {
    serde_json::from_str(text).unwrap_or_else(|_| Value::String(text.to_string()))
}

/// Bytes, as base64.
pub fn bytes(bytes: &[u8]) -> Value {
    Value::String(base64::engine::general_purpose::STANDARD.encode(bytes))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_float_is_written_as_people_write_it() {
        assert_eq!(float32(0.1).to_string(), "0.1");
        assert_eq!(float32(102.5).to_string(), "102.5");
        assert_eq!(float32(f32::INFINITY), Value::Null);
        assert_eq!(float64(f64::NAN), Value::Null);
    }
}
