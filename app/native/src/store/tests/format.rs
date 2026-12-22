//! A file of format 7, its events stored as JSON, moved to protobuf where
//! it is: nothing waiting is dropped, and the account is the same.

use super::*;

const GOLDEN: &[u8] = include_bytes!(concat!(
    env!("CARGO_MANIFEST_DIR"),
    "/../../testkit/tests/testdata/golden_events.json.zst"
));

/// Format 7's tables.
const SCHEMA_7: &str = "
CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
CREATE TABLE base (id INTEGER PRIMARY KEY CHECK (id = 1), seq INTEGER NOT NULL,
    fold TEXT NOT NULL, state BLOB NOT NULL);
CREATE TABLE placed (seq INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE, event TEXT NOT NULL);
CREATE TABLE pending (n INTEGER PRIMARY KEY AUTOINCREMENT, id TEXT NOT NULL UNIQUE,
    event TEXT NOT NULL);
CREATE TABLE heart_rate (workout_id TEXT NOT NULL, sampled_at_ms INTEGER NOT NULL,
    bpm REAL NOT NULL, PRIMARY KEY (workout_id, sampled_at_ms)) WITHOUT ROWID;
CREATE TABLE workout_heart_rate (workout_id TEXT PRIMARY KEY, start_ms INTEGER NOT NULL,
    packed TEXT NOT NULL) WITHOUT ROWID;
CREATE TABLE session_roster (session_id TEXT PRIMARY KEY, roster BLOB NOT NULL) WITHOUT ROWID;
PRAGMA user_version = 7;
";

/// The golden account as a phone of format 7 held it: the first `placed`
/// events placed, the rest waiting (with no place), every workout's heart
/// rate kept apart; and those events, read.
fn file_of_7(path: &Path, placed: usize) -> Vec<Event> {
    let json: Vec<serde_json::Value> =
        serde_json::from_slice(&zstd::decode_all(GOLDEN).unwrap()).unwrap();
    let conn = Connection::open(path).unwrap();
    conn.execute_batch(SCHEMA_7).unwrap();
    conn.execute(
        "INSERT INTO meta (key, value) VALUES ('user_id', ?), ('name', 'una'), ('last_id', ?)",
        [U1, json[placed - 1]["id"].as_str().unwrap()],
    )
    .unwrap();
    let mut events = Vec::new();
    for (i, value) in json.into_iter().enumerate() {
        let id = value["id"].as_str().unwrap().to_string();
        if let Some(recorded) = value.get("HeartRateRecorded") {
            conn.execute(
                "INSERT OR REPLACE INTO workout_heart_rate VALUES (?, ?, ?)",
                params![
                    recorded["workout_id"].as_str().unwrap(),
                    recorded["start_ms"].as_i64().unwrap(),
                    recorded["packed"].as_str().unwrap()
                ],
            )
            .unwrap();
        }
        let mut value = value;
        if i < placed {
            conn.execute(
                "INSERT INTO placed (seq, id, event) VALUES (?, ?, ?)",
                params![value["seq"].as_i64().unwrap(), id, value.to_string()],
            )
            .unwrap();
        } else {
            value["seq"] = 0.into();
            conn.execute(
                "INSERT INTO pending (id, event) VALUES (?, ?)",
                params![id, value.to_string()],
            )
            .unwrap();
        }
        events.push(schlift_core::legacy::read(value).unwrap());
    }
    events
}

/// Every event, placed and waiting, in its place and order; every
/// workout's heart rate; the same account. Says how long the move took.
#[test]
fn a_file_of_format_7_moves_in_place() {
    let path = temp("format-7");
    let events = file_of_7(&path, 200);
    let started = std::time::Instant::now();
    let phone = Store::open(&path, U1, "una").unwrap();
    eprintln!(
        "{} events moved and opened in {:?}",
        events.len(),
        started.elapsed()
    );
    assert_eq!(phone.placed().unwrap(), events[..200]);
    assert_eq!(phone.pending().unwrap(), events[200..]);
    assert_eq!(phone.account, Account::fold_without_heart_rate(&events));
    let conn = Connection::open(&path).unwrap();
    let format: i64 = conn
        .query_row("PRAGMA user_version", [], |r| r.get(0))
        .unwrap();
    assert_eq!(format, FORMAT);
    let kept: i64 = conn
        .query_row(
            "SELECT COUNT(*) FROM workout_heart_rate WHERE length(readings) > 0",
            [],
            |r| r.get(0),
        )
        .unwrap();
    assert_eq!(kept, 36);
    for event in &events {
        if let Fact::HeartRateRecorded(recorded) = &event.fact {
            assert_eq!(
                phone.kept_heart_rate(&recorded.workout_id).unwrap(),
                recorded.samples().unwrap()
            );
        }
    }
    drop(phone);
    // Opened again, it is as it was.
    let started = std::time::Instant::now();
    let again = Store::open(&path, U1, "una").unwrap();
    eprintln!("and opened again in {:?}", started.elapsed());
    assert_eq!(again.pending().unwrap(), events[200..]);
}

/// An event waiting that doesn't read stops the move: the file stays as
/// it was, for an app that reads it.
#[test]
fn a_file_of_format_7_holding_what_doesnt_read_is_left_as_it_was() {
    let path = temp("format-7-damaged");
    file_of_7(&path, 1_400);
    let conn = Connection::open(&path).unwrap();
    conn.execute(
        "UPDATE pending SET event = '{\"seq\":0,\"id\":\"x\",\"NoSuchKind\":{}}' WHERE n = 1",
        [],
    )
    .unwrap();
    drop(conn);
    assert!(Store::open(&path, U1, "una").is_err());
    let conn = Connection::open(&path).unwrap();
    let format: i64 = conn
        .query_row("PRAGMA user_version", [], |r| r.get(0))
        .unwrap();
    assert_eq!(format, 7);
    let waiting: i64 = conn
        .query_row("SELECT COUNT(*) FROM pending", [], |r| r.get(0))
        .unwrap();
    assert_eq!(waiting, 8);
}

/// The base's phase and changes were text in it: opened with no server to
/// send the account again, the phase still runs and the change still holds
/// what it would do.
#[test]
fn a_base_of_format_7_keeps_its_phase_and_what_waits() {
    use prost::Message;
    #[derive(Clone, PartialEq, Message)]
    struct Change {
        #[prost(string, tag = "1")]
        id: String,
        #[prost(string, tag = "3")]
        proposed: String,
    }
    #[derive(Clone, PartialEq, Message)]
    struct Texts {
        #[prost(string, tag = "16")]
        phase_start: String,
        #[prost(message, repeated, tag = "17")]
        changes: Vec<Change>,
    }
    let path = temp("format-7-base");
    file_of_7(&path, 200);
    let account = Account::fold_without_heart_rate([]);
    let mut state =
        zstd::decode_all(schlift_core::snapshot::snapshot(&account, 200).as_slice()).unwrap();
    state.extend(
        Texts {
            phase_start: r#"{"at_ms":77,"started":{"phase_id":"deload"}}"#.into(),
            changes: vec![Change {
                id: "waits".into(),
                proposed: r#"{"ops":[{"SetByHand":{"exercise":"squat","weight":225.0,"reps":5}}],"title":"Squat"}"#.into(),
            }],
        }
        .encode_to_vec(),
    );
    let conn = Connection::open(&path).unwrap();
    conn.execute(
        "INSERT OR REPLACE INTO base (id, seq, fold, state) VALUES (1, 200, 'before', ?)",
        [zstd::encode_all(state.as_slice(), 1).unwrap()],
    )
    .unwrap();
    conn.execute("DELETE FROM placed", []).unwrap();
    conn.execute("DELETE FROM pending", []).unwrap();
    drop(conn);
    let phone = Store::open(&path, U1, "una").unwrap();
    let phase = phone.account.phase_start.as_ref().expect("a phase runs");
    assert_eq!(
        (phase.at_ms, phase.started.phase_id.as_str()),
        (77, "deload")
    );
    let change = &phone.account.changes[0];
    assert_eq!(
        (change.id.as_str(), change.proposed.title.as_str()),
        ("waits", "Squat")
    );
    assert_eq!(change.proposed.ops.len(), 1);
}
