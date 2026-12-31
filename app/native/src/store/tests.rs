//! The account file: what opening, recording, sending and receiving leave
//! in it. The server here is a list of events.

use super::*;
use schlift_core::pb::{
    CompleteOnboardingRequest, EndWorkoutRequest, GetHomeRequest, GetHomeResponse,
    StartWorkoutRequest, StartWorkoutResponse, WeightUnit,
};

/// How many events go before an account's first: one that says it counts by
/// small muscles, from a build that is switched.
const SAID: usize = schlift_core::program::SMALL_MUSCLES as usize;

mod export;
mod format;
mod heart_rate;

fn temp(name: &str) -> std::path::PathBuf {
    std::env::temp_dir().join(format!(
        "schlift-native-{name}-{}.sqlite",
        uuid::Uuid::new_v4()
    ))
}

const U1: &str = "6f1c1d6e-6a39-4c55-9a7e-1b8a8f3f2a01";
const U2: &str = "0b6d2c9a-3f5e-4d1a-8c2b-7e9f1a4d5c02";

fn start(store: &mut Store, template_id: &str) -> StartWorkoutResponse {
    StartWorkoutResponse::decode(
        store
            .call(
                "StartWorkout",
                &StartWorkoutRequest {
                    template_id: template_id.to_string(),
                    ..Default::default()
                }
                .encode_to_vec(),
                2_000_000,
            )
            .unwrap()
            .as_slice(),
    )
    .unwrap()
}

fn onboard(store: &mut Store) -> GetHomeResponse {
    store
        .call(
            "CompleteOnboarding",
            // One workout, not a plan: setup is one event.
            &CompleteOnboardingRequest {
                unit: WeightUnit::Kg as i32,
                library_ids: vec!["stronglifts_a".into()],
            }
            .encode_to_vec(),
            1_000,
        )
        .unwrap();
    let bytes = store
        .call("GetHome", &GetHomeRequest::default().encode_to_vec(), 1_000)
        .unwrap();
    GetHomeResponse::decode(bytes.as_slice()).unwrap()
}

/// The server's part: give `events` the next places after `head`.
fn place(events: Vec<Event>, head: i64) -> Vec<Event> {
    events
        .into_iter()
        .zip(head + 1..)
        .map(|(e, seq)| Event { seq, ..e })
        .collect()
}

/// One flush a write (the log's), and never none: `synchronous` 2 is FULL.
/// An export is one file, with no log beside it.
#[test]
fn a_write_is_flushed_to_the_log() {
    let mut store = Store::open(&temp("flushed"), U1, "una").unwrap();
    onboard(&mut store);
    let asked = |conn: &Connection, pragma: &str| -> String {
        let sql = format!("SELECT CAST({pragma} AS TEXT) FROM pragma_{pragma}");
        conn.query_row(&sql, [], |r| r.get(0)).unwrap()
    };
    assert_eq!(asked(&store.conn, "journal_mode"), "wal");
    assert_eq!(asked(&store.conn, "synchronous"), "2");
    let dest = temp("flushed-export");
    store.export(&dest).unwrap();
    let exported = Connection::open(&dest).unwrap();
    assert_eq!(asked(&exported, "journal_mode"), "delete");
}

/// A phone with no room left can't make the log's index (here a folder has
/// its name): everything still reads, what is only in the log too, and the
/// next open is as ever.
#[test]
fn a_file_opens_with_no_room_for_the_logs_index() {
    let path = temp("full");
    let beside = |end: &str| std::path::PathBuf::from(format!("{}{end}", path.display()));
    let mut store = Store::open(&path, U1, "una").unwrap();
    let home = onboard(&mut store);
    start(&mut store, &home.templates[0].id);
    let before = store.account.clone();
    // As a killed app leaves it: closing would move the log into the file.
    let killed = temp("full-killed");
    std::fs::copy(&path, &killed).unwrap();
    std::fs::copy(beside("-wal"), format!("{}-wal", killed.display())).unwrap();
    drop(store);
    assert!(beside("-wal").exists(), "closing leaves the log");

    for path in [path.clone(), killed] {
        let index = format!("{}-shm", path.display());
        let _ = std::fs::remove_file(&index);
        std::fs::create_dir(&index).unwrap();
        assert_eq!(Store::open(&path, U1, "una").unwrap().account, before);
        std::fs::remove_dir(&index).unwrap();

        let store = Store::open(&path, U1, "una").unwrap();
        assert_eq!(store.account, before);
        assert!(std::path::Path::new(&index).exists(), "the usual way");
    }
}

/// The log stays small: a phone short of room has little for it.
#[test]
fn the_log_goes_into_the_file_often() {
    let path = temp("small-log");
    let mut store = Store::open(&path, U1, "una").unwrap();
    onboard(&mut store);
    settings(&mut store, 400);
    let log = std::fs::metadata(format!("{}-wal", path.display())).unwrap();
    assert!(log.len() < 1 << 20, "{} bytes", log.len());
}

#[test]
fn a_reopened_file_is_the_same_account() {
    let path = temp("reopen");
    let mut store = Store::open(&path, U1, "una").unwrap();
    let home = onboard(&mut store);
    let placed = place(store.pending().unwrap(), 0);
    store.receive(placed).unwrap();
    let started = start(&mut store, &home.templates[0].id);
    let before = store.account.clone();
    drop(store);

    let store = Store::open(&path, U1, "una").unwrap();
    assert_eq!(store.account, before, "history, then what's pending");
    assert_eq!(store.account.active_workout_id, started.id);
}

#[test]
fn someone_elses_file_is_refused() {
    let path = temp("owner");
    Store::open(&path, U1, "una").unwrap();
    assert!(Store::open(&path, U2, "").is_err());
    assert_eq!(file_owner(&path).unwrap(), (U1.into(), "una".into()));
}

#[test]
fn a_file_whose_owner_is_not_an_id_is_refused() {
    let path = temp("not-an-id");
    Store::open(&path, "../../elsewhere", "").unwrap();
    assert!(file_owner(&path).is_err());
}

#[test]
fn own_events_placed_by_the_server_leave_pending() {
    let mut store = Store::open(&temp("own"), U1, "").unwrap();
    onboard(&mut store);
    let pending = store.pending().unwrap();
    assert_eq!(pending.len(), SAID + 1);
    assert_eq!(store.confirmed().unwrap(), 0);
    let before = store.account.clone();
    assert!(
        !store.receive(place(pending, 0)).unwrap(),
        "nothing new to the app"
    );
    assert!(store.pending().unwrap().is_empty());
    assert_eq!(store.confirmed().unwrap(), SAID as i64 + 1);
    assert_eq!(store.account, before);
    // The same events again change nothing.
    let again = store.placed().unwrap();
    assert!(!store.receive(again).unwrap());
}

#[test]
fn another_devices_events_go_first_and_ours_replay_after() {
    let mut phone = Store::open(&temp("phone"), U1, "").unwrap();
    let mut tablet = Store::open(&temp("tablet"), U1, "").unwrap();
    let home = onboard(&mut tablet);
    let theirs = place(tablet.pending().unwrap(), 0);
    tablet.receive(theirs.clone()).unwrap();
    // The phone, offline, starts a workout from the same library.
    phone.receive(theirs.clone()).unwrap();
    let started = start(&mut phone, &home.templates[0].id);
    // The tablet saves a setting meanwhile, placed first.
    tablet
        .call(
            "UpdateSetting",
            &schlift_core::pb::UpdateSettingRequest {
                setting: Some(schlift_core::pb::UserSetting {
                    setting: Some(schlift_core::pb::user_setting::Setting::WeightUnit(
                        schlift_core::pb::WeightUnitConfig {
                            unit: WeightUnit::Lb as i32,
                        },
                    )),
                }),
            }
            .encode_to_vec(),
            3_000,
        )
        .unwrap();
    let setting = place(tablet.pending().unwrap(), SAID as i64 + 1);
    let ours = place(phone.pending().unwrap(), SAID as i64 + 2);
    assert!(
        phone.receive(setting.clone()).unwrap(),
        "the account moved under the app"
    );
    assert_eq!(
        phone.pending().unwrap().len(),
        1,
        "still waiting for a place"
    );
    assert_eq!(
        phone.account.active_workout_id, started.id,
        "replayed on top"
    );
    assert!(!phone.receive(ours.clone()).unwrap());
    let history = [theirs, setting, ours].concat();
    assert_eq!(phone.placed().unwrap(), history);
    assert_eq!(phone.account, Account::fold_without_heart_rate(&history));
    assert_eq!(
        phone.confirmed_account(),
        &Account::fold_without_heart_rate(&history)
    );
}

#[test]
fn a_file_from_before_drops_its_events_for_the_server_to_resend() {
    let path = temp("old");
    let conn = Connection::open(&path).unwrap();
    conn.execute_batch(&format!(
        "CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
             INSERT INTO meta VALUES ('user_id', '{U1}'), ('acked', '7');
             CREATE TABLE events (seq INTEGER PRIMARY KEY, id TEXT NOT NULL,
                 at INTEGER NOT NULL, event_blob BLOB NOT NULL);
             INSERT INTO events VALUES (1, 'e', 1, x'0801');"
    ))
    .unwrap();
    drop(conn);
    let store = Store::open(&path, U1, "").unwrap();
    assert_eq!(store.confirmed().unwrap(), 0);
    assert_eq!(store.account, Account::fold_without_heart_rate([]));
    drop(store);
    // Opening again keeps what it has.
    let mut store = Store::open(&path, U1, "").unwrap();
    onboard(&mut store);
    drop(store);
    assert_eq!(
        Store::open(&path, U1, "").unwrap().pending().unwrap().len(),
        SAID + 1
    );
}

/// The workout's start, in ms: test readings are counted from it.
fn start_ms(store: &Store, workout_id: &str) -> i64 {
    store
        .account
        .workout(workout_id)
        .unwrap()
        .workout
        .started_at_ms
}

/// Readings at `at` ms after the workout's start.
fn heart_rate(store: &mut Store, workout_id: &str, at: &[i64], now: i64) {
    let base = start_ms(store, workout_id);
    store
        .call(
            "AppendWorkoutHeartRate",
            &AppendWorkoutHeartRateRequest {
                workout_id: workout_id.to_string(),
                samples: at
                    .iter()
                    .map(|&after| WorkoutHeartRatePoint {
                        sampled_at_ms: base + after,
                        bpm: 120.0,
                    })
                    .collect(),
            }
            .encode_to_vec(),
            now,
        )
        .unwrap();
}

fn end(store: &mut Store, workout_id: &str, now: i64) {
    store
        .call(
            "EndWorkout",
            &EndWorkoutRequest {
                workout_id: workout_id.to_string(),
                ended_at_ms: now,
                rating: None,
            }
            .encode_to_vec(),
            now,
        )
        .unwrap();
}

/// The readings shown, in ms after the workout's start.
fn shown_heart_rate(store: &mut Store, workout_id: &str) -> Vec<i64> {
    let base = start_ms(store, workout_id);
    let answer = store
        .call(
            "GetWorkoutHeartRate",
            &GetWorkoutHeartRateRequest {
                workout_id: workout_id.to_string(),
            }
            .encode_to_vec(),
            0,
        )
        .unwrap();
    GetWorkoutHeartRateResponse::decode(answer.as_slice())
        .unwrap()
        .samples
        .iter()
        .map(|s| s.sampled_at_ms - base)
        .collect()
}

/// The server places a workout when it ends: until then its events
/// waiting don't make the app unsynced; anything else waiting does.
#[test]
fn a_workout_under_way_is_not_unsynced() {
    let mut store = Store::open(&temp("unsynced"), U1, "").unwrap();
    let home = onboard(&mut store);
    let onboarded = store.oldest_pending_at_ms().unwrap();
    assert!(onboarded.is_some(), "onboarding waits like any write");
    let placed = place(store.pending().unwrap(), 0);
    store.receive(placed).unwrap();
    assert_eq!(store.oldest_pending_at_ms().unwrap(), None);
    let started = start(&mut store, &home.templates[0].id);
    assert!(!store.pending().unwrap().is_empty());
    assert_eq!(store.oldest_pending_at_ms().unwrap(), None, "under way");
    end(&mut store, &started.id, 2_010_000);
    assert!(
        store.oldest_pending_at_ms().unwrap().is_some(),
        "ended: waits"
    );
}

/// Any write: what's gathered for an ended workout is recorded after it.
fn any_call(store: &mut Store) {
    store
        .call(
            "GetHome",
            &GetHomeRequest::default().encode_to_vec(),
            2_030_000,
        )
        .unwrap();
}

#[test]
fn a_long_outbox_goes_up_in_pieces() {
    let mut store = Store::open(&temp("pieces"), U1, "").unwrap();
    let setting = schlift_core::pb::UpdateSettingRequest {
        setting: Some(schlift_core::pb::UserSetting {
            setting: Some(schlift_core::pb::user_setting::Setting::WeightUnit(
                schlift_core::pb::WeightUnitConfig {
                    unit: WeightUnit::Kg as i32,
                },
            )),
        }),
    }
    .encode_to_vec();
    let recorded = PUSH_EVENTS as usize + 20;
    for n in 0..recorded {
        store.call("UpdateSetting", &setting, n as i64).unwrap();
    }
    let (first, last) = store.pending_after(0).unwrap();
    assert_eq!(first.len(), PUSH_EVENTS as usize);
    let (rest, end) = store.pending_after(last).unwrap();
    assert_eq!(rest.len(), 20 + SAID);
    assert!(store.pending_after(end).unwrap().0.is_empty());
}

#[test]
fn server_events_after_a_gap_are_refused_and_change_nothing() {
    let mut store = Store::open(&temp("gap"), U1, "").unwrap();
    onboard(&mut store);
    let pending = store.pending().unwrap();
    let before = store.account.clone();
    // Placed at 2 while this file holds nothing: seq 1 is missing.
    let error = store.receive(place(pending.clone(), 1)).unwrap_err();
    assert!(error.starts_with("failed_precondition"), "{error}");
    assert!(store.placed().unwrap().is_empty());
    assert_eq!(store.pending().unwrap(), pending);
    assert_eq!(store.confirmed().unwrap(), 0);
    assert_eq!(store.account, before);
}

/// The server's placement, as `push_events` does it: what it doesn't
/// hold, by id, after the head.
fn push(server: &mut Vec<Event>, events: Vec<Event>) {
    for event in events {
        if !server.iter().any(|e| e.id == event.id) {
            let seq = server.len() as i64 + 1;
            server.push(Event { seq, ..event });
        }
    }
}

/// A stream, as the app opens one: from where the store says, all the
/// server holds after that, until the store takes it (a stream opened
/// past the head is ended unread). Then what waits goes up and comes
/// back placed.
fn sync(store: &mut Store, server: &mut Vec<Event>) {
    for _ in 0..16 {
        let after = store.opens_after().unwrap() as usize;
        let head = server.len() as i64;
        let sent = server.get(after..).map_or(Vec::new(), <[Event]>::to_vec);
        if store.receive(sent).is_ok() && after as i64 <= head {
            push(server, store.pending().unwrap());
            let confirmed = store.confirmed().unwrap() as usize;
            store.receive(server[confirmed..].to_vec()).unwrap();
            return;
        }
    }
    panic!("never caught up");
}

/// `count` settings saved, one event each.
fn settings(store: &mut Store, count: usize) {
    for n in 0..count {
        let unit = if n % 2 == 0 {
            WeightUnit::Lb
        } else {
            WeightUnit::Kg
        };
        let request = schlift_core::pb::UpdateSettingRequest {
            setting: Some(schlift_core::pb::UserSetting {
                setting: Some(schlift_core::pb::user_setting::Setting::WeightUnit(
                    schlift_core::pb::WeightUnitConfig { unit: unit as i32 },
                )),
            }),
        };
        store
            .call("UpdateSetting", &request.encode_to_vec(), 3_000 + n as i64)
            .unwrap();
    }
}

/// The server's placed events are folded into the base once there are
/// enough of them, and let go: the file holds the account, not the
/// history, and opens as the same account.
#[test]
fn placed_events_fold_into_the_base_and_the_file_opens_the_same() {
    let path = temp("base");
    let mut server = Vec::new();
    let mut store = Store::open(&path, U1, "").unwrap();
    onboard(&mut store);
    for _ in 0..3 {
        settings(&mut store, 200);
        sync(&mut store, &mut server);
    }
    assert_eq!(store.confirmed().unwrap(), server.len() as i64);
    assert!(
        store.placed().unwrap().len() < FOLD_PLACED_AT as usize,
        "folded in and let go"
    );
    assert_eq!(
        store.confirmed_account(),
        &Account::fold_without_heart_rate(&server)
    );
    let account = store.account.clone();
    drop(store);
    let store = Store::open(&path, U1, "").unwrap();
    assert_eq!(store.account, account);
    assert_eq!(store.opens_after().unwrap(), server.len() as i64);
}

/// The account whole from the server becomes the base: what it says it
/// holds of this phone's waiting events goes, the rest is applied on
/// top, and events from its seq carry on from there.
#[test]
fn an_account_from_the_server_becomes_the_base() {
    let mut server = Vec::new();
    let mut tablet = Store::open(&temp("whole-tablet"), U1, "").unwrap();
    onboard(&mut tablet);
    settings(&mut tablet, 40);
    sync(&mut tablet, &mut server);
    // A phone, with three of its own waiting; the server placed two of
    // them already (their acks lost).
    let mut phone = Store::open(&temp("whole-phone"), U1, "").unwrap();
    settings(&mut phone, 3);
    let waiting = phone.pending().unwrap();
    let two = SAID + 2;
    push(&mut server, waiting[..two].to_vec());
    let snapshot = schlift_core::snapshot::snapshot(
        &Account::fold_without_heart_rate(&server),
        server.len() as i64,
    );
    let held: Vec<String> = waiting[..two].iter().map(|e| e.id.clone()).collect();
    phone
        .receive_account(
            &snapshot,
            server.len() as i64,
            &server.last().unwrap().id,
            &held,
        )
        .unwrap();
    assert_eq!(phone.confirmed().unwrap(), server.len() as i64);
    assert_eq!(phone.pending_ids().unwrap(), vec![waiting[two].id.clone()]);
    let mut shown = Account::fold_without_heart_rate(&server);
    shown.replay(&waiting[two]);
    assert_eq!(phone.account, shown);
    // The last goes up and comes back placed after the snapshot.
    sync(&mut phone, &mut server);
    assert!(phone.pending().unwrap().is_empty());
    assert_eq!(
        phone.confirmed_account(),
        &Account::fold_without_heart_rate(&server)
    );
}

/// A workout with readings 1 s and 3 s in, ended, placed and folded
/// into the base: long settled.
fn settled_workout(path: &Path, server: &mut Vec<Event>) -> (Store, String) {
    let mut phone = Store::open(path, U1, "").unwrap();
    let home = onboard(&mut phone);
    let started = start(&mut phone, &home.templates[0].id);
    heart_rate(&mut phone, &started.id, &[1_000, 3_000], 2_001_000);
    end(&mut phone, &started.id, 2_010_000);
    sync(&mut phone, server);
    settings(&mut phone, 300);
    sync(&mut phone, server);
    (phone, started.id)
}

/// A roster kept is what the server last said; a session it didn't
/// name is kept with nobody, so it isn't asked again.
#[test]
fn rosters_are_kept_and_a_missing_one_as_nobody() {
    let mut phone = Store::open(&temp("rosters"), U1, "").unwrap();
    let roster = SessionRoster {
        session_id: "s1".to_string(),
        partners: vec![schlift_core::pb::User {
            id: "u2".to_string(),
            ..Default::default()
        }],
    };
    phone
        .call(
            "KeepSessionRosters",
            &KeepSessionRostersRequest {
                session_ids: vec!["s1".to_string(), "s2".to_string()],
                rosters: vec![roster.clone()],
            }
            .encode_to_vec(),
            0,
        )
        .unwrap();
    let answer = phone
        .call(
            "KeptSessionRosters",
            &GetSessionRostersRequest {
                session_ids: vec!["s2".to_string(), "s1".to_string(), "s3".to_string()],
            }
            .encode_to_vec(),
            0,
        )
        .unwrap();
    let kept = GetSessionRostersResponse::decode(answer.as_slice()).unwrap();
    assert_eq!(
        kept.rosters,
        vec![
            SessionRoster {
                session_id: "s2".to_string(),
                partners: Vec::new(),
            },
            roster,
        ]
    );
}

/// A file made before heart rate and rosters were kept gets their
/// tables when it opens, and moves its base's heart rate into one.
#[test]
fn a_file_from_before_the_kept_tables_opens() {
    let path = temp("hr-before-tables");
    let mut server = Vec::new();
    let (phone, workout) = settled_workout(&path, &mut server);
    drop(phone);
    let conn = Connection::open(&path).unwrap();
    let seq: i64 = conn
        .query_row("SELECT seq FROM base", [], |r| r.get(0))
        .unwrap();
    let old = schlift_core::snapshot::snapshot(&Account::fold(&server[..seq as usize]), seq);
    conn.execute("UPDATE base SET state = ?", [old]).unwrap();
    conn.execute_batch(
        "DROP TABLE workout_heart_rate; DROP TABLE session_roster;
             DELETE FROM meta WHERE key = 'heart_rate_kept';",
    )
    .unwrap();
    drop(conn);
    let mut phone = Store::open(&path, U1, "").unwrap();
    assert_eq!(shown_heart_rate(&mut phone, &workout), vec![1_000, 3_000]);
}

/// A file from before 2.0 keeps who it's for and its events not yet
/// sent, moved to 2.0; its base and what was placed go, for the server
/// to send again.
#[test]
fn a_file_from_before_2_0_keeps_only_what_waits() {
    let path = temp("before-2-0");
    let conn = Connection::open(&path).unwrap();
    conn.execute_batch(&format!(
        "CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
             INSERT INTO meta VALUES ('user_id', '{U1}'), ('name', 'una'), ('last_id', 'x');
             CREATE TABLE placed (seq INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE,
                 event TEXT NOT NULL);
             INSERT INTO placed VALUES (1, 'x', '{{}}');
             CREATE TABLE pending (n INTEGER PRIMARY KEY AUTOINCREMENT,
                 id TEXT NOT NULL UNIQUE, event TEXT NOT NULL);
             INSERT INTO pending (id, event) VALUES ('e1',
                 '{{\"seq\":0,\"id\":\"e1\",\"at_ms\":1700000000000,\"ExercisesAdded\":
                   {{\"workout_id\":\"w\",\"decisions\":[{{\"exercise\":\"squat\",
                     \"progression\":\"estimated_max\",\"progression_kind\":\"estimated_max\"}}]}}}}');
             PRAGMA user_version = 4;"
    ))
    .unwrap();
    drop(conn);
    let store = Store::open(&path, U1, "").unwrap();
    assert_eq!(file_owner(&path).unwrap(), (U1.into(), "una".into()));
    assert_eq!(store.confirmed().unwrap(), 0);
    assert!(store.placed().unwrap().is_empty());
    let pending = store.pending().unwrap();
    assert_eq!(pending.len(), 1);
    let schlift_core::events::Fact::ExercisesAdded(added) = &pending[0].fact else {
        panic!("{:?}", pending[0].fact);
    };
    assert_eq!(added.decisions[0].progression_kind, "estimated_max");
}

/// After an update that changes the rules, the base by the old ones is
/// shown, and the stream opens from nothing so the server sends the
/// account again by the new.
#[test]
fn a_base_by_other_rules_is_shown_until_the_server_sends_the_account() {
    let path = temp("other-rules");
    let mut server = Vec::new();
    let mut store = Store::open(&path, U1, "").unwrap();
    onboard(&mut store);
    settings(&mut store, 300);
    sync(&mut store, &mut server);
    let account = store.account.clone();
    drop(store);
    let conn = Connection::open(&path).unwrap();
    let state: Vec<u8> = conn
        .query_row("SELECT state FROM base", [], |r| r.get(0))
        .unwrap();
    let mut message: schlift_core::pb::AccountSnapshot =
        prost::Message::decode(zstd::decode_all(state.as_slice()).unwrap().as_slice()).unwrap();
    message.fold = "an older core".to_string();
    let state = zstd::encode_all(message.encode_to_vec().as_slice(), 1).unwrap();
    conn.execute("UPDATE base SET state = ?, fold = 'an older core'", [state])
        .unwrap();
    drop(conn);
    let store = Store::open(&path, U1, "").unwrap();
    assert_eq!(store.account, account, "shown as it was");
    assert_eq!(store.opens_after().unwrap(), 0, "and sent again whole");
}

/// A server on other rules than this app's sends every event instead
/// of the account whole: a base by other rules is let go, and they're
/// folded here from the first.
#[test]
fn a_base_by_other_rules_is_folded_again_from_every_event() {
    let path = temp("other-rules-events");
    let mut server = Vec::new();
    let mut store = Store::open(&path, U1, "").unwrap();
    onboard(&mut store);
    settings(&mut store, 300);
    sync(&mut store, &mut server);
    let account = store.account.clone();
    drop(store);
    let conn = Connection::open(&path).unwrap();
    let state: Vec<u8> = conn
        .query_row("SELECT state FROM base", [], |r| r.get(0))
        .unwrap();
    let mut message: schlift_core::pb::AccountSnapshot =
        prost::Message::decode(zstd::decode_all(state.as_slice()).unwrap().as_slice()).unwrap();
    message.fold = "an older core".to_string();
    let state = zstd::encode_all(message.encode_to_vec().as_slice(), 1).unwrap();
    conn.execute("UPDATE base SET state = ?, fold = 'an older core'", [state])
        .unwrap();
    drop(conn);
    let mut store = Store::open(&path, U1, "").unwrap();
    let head = server.len() as i64;
    // In two messages, as a server sends a long history.
    store.receive(server[..100].to_vec()).unwrap();
    store.receive(server[100..].to_vec()).unwrap();
    assert_eq!(store.account, account);
    assert_eq!(store.opens_after().unwrap(), head);
    drop(store);
    let store = Store::open(&path, U1, "").unwrap();
    assert_eq!(store.account, account, "and written down by these rules");
    assert_eq!(store.opens_after().unwrap(), head);
}

/// What the server last said of the new kinds of set is kept with the store:
/// off until it says so, and there with no server to ask.
#[test]
fn the_servers_word_on_set_options_is_kept() {
    use schlift_core::pb::{PhoneOptionsRequest, PhoneOptionsResponse};
    let path = temp("set-options");
    let ask = |store: &mut Store, set_options| {
        let request = PhoneOptionsRequest {
            set_options,
            ..Default::default()
        }
        .encode_to_vec();
        let answer = store
            .call("PhoneOptions", &request, 1_800_000_000_000)
            .unwrap();
        <PhoneOptionsResponse as prost::Message>::decode(answer.as_slice())
            .unwrap()
            .set_options
    };
    let mut store = Store::open(&path, U1, "").unwrap();
    assert!(!ask(&mut store, None));
    assert!(ask(&mut store, Some(true)));
    drop(store);
    let mut store = Store::open(&path, U1, "").unwrap();
    assert!(ask(&mut store, None));
    assert!(!ask(&mut store, Some(false)));
}

/// A change accepted while the server is gone: kept in the file, and placed
/// once however often it is sent (an answer lost on the way, the app started
/// again between).
#[test]
fn a_change_accepted_with_the_server_gone_is_placed_once() {
    use schlift_core::events::{ChangeOp, ChangeProposed, Fact, OverrideSet};
    use schlift_core::pb::{AnswerChangeRequest, AnswerChangeResponse};

    let path = temp("accepted");
    let mut store = Store::open(&path, U1, "").unwrap();
    onboard(&mut store);
    let mut server = place(store.pending().unwrap(), 0);
    let change = Event {
        seq: server.len() as i64 + 1,
        id: "c1".into(),
        at_ms: 2_000,
        fact: Fact::ChangeProposed(ChangeProposed {
            ops: vec![ChangeOp::SetWeight(OverrideSet {
                exercise: "squat".into(),
                weight: 225.0,
                reps: 5,
                sets: None,
                clear_sets: false,
            })],
            from: "person:u2".into(),
            from_name: "Sam".into(),
            ..Default::default()
        }),
    };
    server.push(change);
    store.receive(server.clone()).unwrap();

    let answer = AnswerChangeRequest {
        change_id: "c1".into(),
        accept: true,
        ..Default::default()
    };
    let said = store
        .call("AnswerChange", &answer.encode_to_vec(), 3_000)
        .unwrap();
    assert_eq!(
        AnswerChangeResponse::decode(said.as_slice())
            .unwrap()
            .problem,
        ""
    );
    let after = store.account.clone();
    let kept = store.pending().unwrap();
    assert!(!kept.is_empty());

    // Sent each time it opens until it hears back, which it does the third.
    for heard in [false, false, true] {
        drop(store);
        store = Store::open(&path, U1, "").unwrap();
        assert_eq!(store.account, after);
        let sent = store.pending().unwrap();
        assert_eq!(sent, kept);
        for event in sent {
            if server.iter().all(|e| e.id != event.id) {
                let seq = server.len() as i64 + 1;
                server.push(Event { seq, ..event });
            }
        }
        if heard {
            let from = store.confirmed().unwrap() as usize;
            store.receive(server[from..].to_vec()).unwrap();
        }
    }
    assert_eq!(store.pending().unwrap(), Vec::new());
    assert_eq!(store.account, after);
    let answers = |e: &&Event| matches!(&e.fact, Fact::ChangeAnswered(a) if a.accepted);
    assert_eq!(server.iter().filter(answers).count(), 1);
    assert_eq!(store.placed().unwrap(), server);
}
