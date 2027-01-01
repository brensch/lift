//! The moves of stored events to today's shapes: each event as it was
//! stored to the event it is now. Run once by the server over every
//! account's events (`src/db/ledger`, a rewrite named in `ledger_rewrites`),
//! by a phone over the file it opens, and on an export brought in.
//!
//! A change to a fact's shape or meaning is a step here and a
//! `MIN_APP_VERSION` bump in the same release, so no app writes the old
//! shape again. The steps so far:
//!
//! - `proto-events` (26.52.3): events stored as JSON become protobuf.
//!   Every move JSON ever had is made first (`crate::legacy`, which alone
//!   reads JSON); retired kinds become `Retired`, so no seq moves.
//!
//! An event already in today's shape reads as it is.

use crate::events::{wire, Event};

/// Every rewrite this core makes, by its name in `ledger_rewrites`: the
/// JSON moves before 26.52.3 (each made by [read], through
/// `crate::legacy`) and those since. A server never runs on a database
/// that waits on one it doesn't know, nor goes back to a build that doesn't
/// know one done (`deploy/puller/release.sh`). [`SMALL_MUSCLES`] moves
/// nothing: it is there, done, from when a server is switched, for that.
pub const STEPS: &[&str] = &[
    "2.0",
    "muscle-names",
    "lift-answers",
    "set-weight",
    "proto-events",
    SMALL_MUSCLES,
];

/// The switch to counting by small muscles: in the database, done, from just
/// before the first account is told. No build from before it can read those
/// accounts.
pub const SMALL_MUSCLES: &str = "small-muscles";

/// An event as stored: JSON, before 26.52.3, or its bytes.
#[derive(Clone, Copy, Debug)]
pub enum Stored<'a> {
    Json(&'a str),
    Proto(&'a [u8]),
}

/// An event in any shape it was ever stored in, as it is now; an error for
/// one that doesn't read.
pub fn read(stored: Stored) -> Result<Event, String> {
    match stored {
        Stored::Json(json) => {
            crate::legacy::read(serde_json::from_str(json).map_err(|e| e.to_string())?)
        }
        Stored::Proto(bytes) => wire::decode(bytes),
    }
}

impl crate::pb::BodyFigureConfig {
    /// How far it is from F (0) to M (1). "m" alone is from an app that knew
    /// only the two letters.
    pub fn from_f_to_m(&self) -> f32 {
        if self.figure == "m" && self.mix == 0.0 {
            1.0
        } else {
            self.mix
        }
    }
}
