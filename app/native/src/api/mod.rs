//! What Dart sees (generated into `lib/gen/native` by flutter_rust_bridge).
//! Accounts are opened by path and used by handle: the signed-in user's
//! file, and in-memory ones (the tutorial's sandbox, tests).

pub mod logs;

use std::path::PathBuf;

use schlift_core::events::{Event, Fact};
use schlift_core::sync::{pack, unpack, unpack_raw};

use crate::early;
use crate::registry::{insert, remove, with_store};
use crate::store::{file_owner, Store, StoreResult};

/// Now, in unix ms.
fn now_ms() -> i64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| i64::try_from(d.as_millis()).unwrap_or(i64::MAX))
        .unwrap_or_default()
}

#[flutter_rust_bridge::frb(init)]
pub fn init_app() {
    flutter_rust_bridge::setup_default_user_utils();
}

/// Open the account file at `path` (":memory:" for one that lives only
/// while open) for `user_id`, known as `name`. Returns its handle.
pub fn open_account(path: String, user_id: String, name: String) -> StoreResult<u32> {
    let path = PathBuf::from(path);
    let store = match early::take(&path, &user_id) {
        Some(mut opened) => {
            opened.name(&name)?;
            opened
        }
        None => Store::open(&path, &user_id, &name)?,
    };
    early::remember(&path, &user_id);
    insert(store)
}

/// A pretend account for a lesson, in memory: one that counts its sets by
/// small muscles when `small`, told so as the server tells an account.
pub fn open_sample(name: String, small: bool) -> StoreResult<u32> {
    let mut store = Store::open(&PathBuf::from(":memory:"), &name, "")?;
    if small {
        store.receive(vec![Event {
            seq: 1,
            id: "small-muscles".into(),
            at_ms: now_ms(),
            fact: Fact::MuscleGroupsOrdered(Default::default()),
        }])?;
    }
    insert(store)
}

pub fn close_account(handle: u32) {
    remove(handle);
}

/// Answer one RPC by its gRPC method name, request and response as proto
/// bytes, and whether it stored events for the server: a write, or a read
/// that recorded an ended workout's heart rate. Errors read `code: message`.
pub fn call(handle: u32, method: String, request: Vec<u8>) -> StoreResult<(Vec<u8>, bool)> {
    with_store(handle, |store| {
        let before = store.pending_count()?;
        let response = store.call(&method, &request, now_ms())?;
        Ok((response, store.pending_count()? > before))
    })
}

/// The last seq the file holds.
pub fn confirmed(handle: u32) -> StoreResult<i64> {
    with_store(handle, |store| store.confirmed())
}

/// What the Sync stream opens with: the last seq the file holds placed (0
/// while its account is by rules from before an update, so the server sends
/// it whole).
pub fn opens_after(handle: u32) -> StoreResult<i64> {
    with_store(handle, |store| store.opens_after())
}

/// The rules this app folds accounts by: sent when the stream opens, so the
/// server only sends an account whole to an app that folds the same.
pub fn fold_rules() -> String {
    schlift_core::FOLD.to_string()
}

/// The ids of what waits for the server, sent when the stream opens.
pub fn pending_ids(handle: u32) -> StoreResult<Vec<String>> {
    with_store(handle, |store| store.pending_ids())
}

/// When the oldest event waiting for the server was recorded (unix ms), or
/// 0 if none waits.
pub fn oldest_pending_at_ms(handle: u32) -> StoreResult<i64> {
    with_store(handle, |store| {
        Ok(store.oldest_pending_at_ms()?.unwrap_or(0))
    })
}

/// The account whole from the server, as of `seq`, and which of this
/// device's pending events it holds already. The account changes under the
/// app.
pub fn receive_account(
    handle: u32,
    snapshot: Vec<u8>,
    seq: i64,
    last_id: String,
    placed_ids: Vec<String>,
) -> StoreResult<()> {
    with_store(handle, |store| {
        store.receive_account(&snapshot, seq, &last_id, &placed_ids)
    })
}

/// The id of the last event the server placed that the file holds: sent
/// when the stream opens.
pub fn confirmed_id(handle: u32) -> StoreResult<String> {
    with_store(handle, |store| Ok(store.confirmed_id().to_string()))
}

/// Bring in the export at `path`: what in it the file lacks waits to be
/// placed (the server skips what it holds); nothing is removed. Returns how many events it added.
pub fn import_file(handle: u32, path: String) -> StoreResult<i64> {
    with_store(handle, |store| {
        store
            .import(&PathBuf::from(path), now_ms())
            .map(|added| added as i64)
    })
}

/// What this device recorded that the server hasn't placed, after the
/// pending event numbered `after` (the last one this stream sent): packed
/// for the Sync stream (empty when there's nothing), and the number of the
/// last. Numbers only grow, so a stream sends each event once.
pub fn outbox(handle: u32, after: i64) -> StoreResult<(Vec<u8>, i64)> {
    with_store(handle, |store| {
        let (events, last) = store.pending_after(after)?;
        let packed = if events.is_empty() {
            Vec::new()
        } else {
            pack(&events)
        };
        Ok((packed, last))
    })
}

/// How many events this device recorded that the server hasn't placed.
pub fn pending_count(handle: u32) -> StoreResult<i64> {
    with_store(handle, |store| store.pending_count())
}

/// Events from the server (packed), in its order. Returns whether the
/// account changed under the app.
pub fn receive(handle: u32, packed: Vec<u8>) -> StoreResult<bool> {
    let events = if packed.is_empty() {
        Vec::new()
    } else {
        unpack_raw(&packed).map_err(|e| format!("invalid_argument: {e}"))?
    };
    with_store(handle, |store| store.receive_as_sent(events))
}

/// A session partner's workout events (packed) from the server: their
/// workout so far when `whole`, else more of it.
pub fn receive_partner(
    handle: u32,
    partner: String,
    packed: Vec<u8>,
    whole: bool,
) -> StoreResult<()> {
    let events = if packed.is_empty() {
        Vec::new()
    } else {
        unpack(&packed).map_err(|e| format!("invalid_argument: {e}"))?
    };
    with_store(handle, |store| {
        store.receive_partner(&partner, events, whole);
        Ok(())
    })
}

/// Where a partner is up to now (a ParticipantStatus, without who they are),
/// given when they joined and ended (unix ms) from the session; None once
/// they're off show.
pub fn partner_status(
    handle: u32,
    partner: String,
    joined_at_ms: i64,
    ended_at_ms: i64,
) -> StoreResult<Option<Vec<u8>>> {
    with_store(handle, |store| {
        Ok(store.partner_status(&partner, joined_at_ms, ended_at_ms, now_ms()))
    })
}

/// Forget the partners not in `partners`: the session's members now.
pub fn keep_partners(handle: u32, partners: Vec<String>) -> StoreResult<()> {
    with_store(handle, |store| {
        store.keep_partners(&partners);
        Ok(())
    })
}

/// Write the whole account to `dest` (a single SQLite file).
pub fn export_account(handle: u32, dest: String) -> StoreResult<()> {
    with_store(handle, |store| store.export(&PathBuf::from(dest)))
}

/// Whose account the file at `path` holds: the user's id and name.
pub fn account_file_owner(path: String) -> StoreResult<(String, String)> {
    file_owner(&PathBuf::from(path))
}
