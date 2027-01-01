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
//! - The body, "m" or "f", becomes how far it is from F to M
//!   ([`body_to_mix`]). Made whenever an event is read here, and as one
//!   folds. It is named in [`STEPS`], so that the server moves what it has
//!   stored, once every app out there reads `mix`: an older one draws a body
//!   with no letter as M.
//!
//! An event already in today's shape reads as it is.

use crate::events::{wire, Event, Fact};
use crate::pb::{user_setting, UserSetting};

/// Every rewrite this core makes, by its name in `ledger_rewrites`: the
/// JSON moves before 26.52.3 (each made by [read], through
/// `crate::legacy`) and those since. A server never runs on a database
/// that waits on one it doesn't know, nor goes back to a build that doesn't
/// know one done (`deploy/puller/release.sh`).
pub const STEPS: &[&str] = &[
    "2.0",
    "muscle-names",
    "lift-answers",
    "set-weight",
    "proto-events",
    BODY_MIX,
];

/// The body's move. The server asks for it at the start that finds it
/// switched to small muscles, which waits for the same apps.
pub const BODY_MIX: &str = "body-mix";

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
    .map(|mut event| {
        if let Fact::SettingUpdated(updated) = &mut event.fact {
            if let Some(setting) = &mut updated.setting {
                body_to_mix(setting);
            }
        }
        event
    })
}

/// A body stored as a letter, as how far it is from F to M.
pub fn body_to_mix(setting: &mut UserSetting) {
    if let Some(user_setting::Setting::BodyFigure(body)) = &mut setting.setting {
        match std::mem::take(&mut body.figure).as_str() {
            "" => {}
            "f" => body.mix = 0.0,
            _ => body.mix = 1.0,
        }
    }
}
