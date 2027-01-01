//! Schlift's domain, with no IO: one implementation of every rule, linked by
//! the server and the app alike. See `docs/architecture/local-first.md`.

/// The proto messages (`workout.v1`).
/// The rules accounts fold by: a hash of this crate's sources, the protos
/// and every dependency's version (build.rs). A snapshot folded by other
/// rules is not used.
pub const FOLD: &str = env!("SCHLIFT_FOLD");

/// Whether a value is its type's default: such a field is not written into
/// a stored event or a program (it reads back as the default), except
/// inside [with_defaults].
pub fn is_default<T: Default + PartialEq>(value: &T) -> bool {
    skips(*value == T::default())
}

thread_local! {
    static WRITE_DEFAULTS: std::cell::Cell<bool> = const { std::cell::Cell::new(false) };
}

/// Whether a field at its default (`at_default`) is left out of what is
/// written: always, but inside [with_defaults].
pub fn skips(at_default: bool) -> bool {
    at_default && !WRITE_DEFAULTS.with(std::cell::Cell::get)
}

/// `write`, with every field written, defaults too: a whole program
/// document, for edits by path and for comparing two programs.
pub fn with_defaults<R>(write: impl FnOnce() -> R) -> R {
    let was = WRITE_DEFAULTS.with(|w| w.replace(true));
    let written = write();
    WRITE_DEFAULTS.with(|w| w.set(was));
    written
}

pub mod collections;
pub mod pb {
    include!(concat!(env!("OUT_DIR"), "/workout.v1.rs"));
    pub use crate::pb_traits::{Finite, ToJson};
    include!(concat!(env!("OUT_DIR"), "/traits.rs"));

    /// The descriptors of every message here (a `FileDescriptorSet`), for
    /// what reads messages by their schema (the tests that every field of
    /// a fact is in the stored history).
    pub const DESCRIPTORS: &[u8] = include_bytes!(concat!(env!("OUT_DIR"), "/descriptors.bin"));
}
pub mod pb_traits;

pub mod account;
pub mod activity;
pub mod api;
pub mod events;
pub mod exercise_progress;
pub mod foods;
pub mod gym_stats;
pub mod history;
pub mod ids;
pub mod import;
pub mod legacy;
pub mod muscles;
pub mod phase;
pub mod plan;
pub mod program;
pub mod progress;
pub mod projection;
pub mod recovery;
pub mod rewrite;
pub mod rotation;
pub mod session;
pub mod simulate;
pub mod snapshot;
pub mod sync;
pub mod template_library;
pub mod volume;
pub mod weight_units;
pub mod workout;
