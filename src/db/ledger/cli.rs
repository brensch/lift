//! `schlift ledger …`: looking at the events a data folder holds, and the
//! moves of stored events (`schlift_core::rewrite`), from the command line.
//! `rewrites-known`, `rewrites-asked` and `census` never open the database
//! to write, so they are safe beside a live server or on a build older or
//! newer than the data; `events` and `verify-rewrite` open it as the
//! server does (migrating it, and rewriting what waits): `verify-rewrite`
//! only on a copy. `small-muscles` reads a copy without migrating or writing.

use std::collections::{BTreeMap, HashMap};
use std::path::{Path, PathBuf};
use std::str::FromStr;
use std::time::Instant;

use schlift_core::account::Account;
use schlift_core::events::{wire, Event};
use sqlx::sqlite::SqliteConnectOptions;
use sqlx::{ConnectOptions, Connection};

use super::files::{self, Leased};
use crate::db::{DbResult, ServerDb};

/// Every rewrite this build makes, one a line: what `release.sh` asks
/// before going back to it.
pub fn rewrites_known() -> String {
    schlift_core::rewrite::STEPS.join("\n")
}

/// The rewrites the database in `data_dir` asks for, done or not, one a
/// line: a build that doesn't know one can't be gone back to, as it would
/// take one still waiting for done having moved nothing. Read
/// without migrating or writing: none for a folder with no database yet.
pub async fn rewrites_asked(data_dir: &Path) -> DbResult<String> {
    let path = data_dir.join("server.sqlite");
    if !path.exists() {
        return Ok(String::new());
    }
    let mut conn = SqliteConnectOptions::from_str(&format!("sqlite://{}", path.display()))?
        .read_only(true)
        .connect()
        .await?;
    let has: Option<String> = sqlx::query_scalar(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'ledger_rewrites'",
    )
    .fetch_optional(&mut conn)
    .await?;
    let asked: Vec<String> = match has {
        Some(_) => {
            sqlx::query_scalar("SELECT name FROM ledger_rewrites ORDER BY name")
                .fetch_all(&mut conn)
                .await?
        }
        None => Vec::new(),
    };
    conn.close().await?;
    Ok(asked.join("\n"))
}

/// How many events of each kind the events files in `data_dir` hold, and
/// their bytes as stored: read from the files alone (JSON or protobuf),
/// every file there, named by the index or not. What the kinds' numbers in
/// events.proto were chosen by.
pub fn census(data_dir: &Path) -> DbResult<String> {
    let dir = data_dir.join("events");
    let mut kinds: BTreeMap<String, (usize, usize)> = BTreeMap::new();
    for name in files::list(&dir)? {
        for (kind, bytes) in files::census(&Leased::unleased(&dir, &name))? {
            let counted = kinds.entry(kind).or_default();
            counted.0 += 1;
            counted.1 += bytes;
        }
    }
    let mut by_count: Vec<(String, (usize, usize))> = kinds.into_iter().collect();
    by_count.sort_by(|a, b| b.1 .0.cmp(&a.1 .0).then_with(|| a.0.cmp(&b.0)));
    let mut out = String::from("kind\tevents\tbytes\n");
    for (kind, (events, bytes)) in by_count {
        out.push_str(&format!("{kind}\t{events}\t{bytes}\n"));
    }
    Ok(out)
}

/// An account's events, readable: a line each, its seq, time, kind and
/// fact as JSON. By the account's id or name.
pub async fn events(db: &ServerDb, account: &str) -> DbResult<String> {
    let user = match db.get_user(account).await? {
        Some(user) => user,
        None => db
            .get_user_by_name(account)
            .await?
            .ok_or_else(|| format!("no account {account:?}"))?,
    };
    let mut out = String::new();
    for row in db.ledger.read_user(&user.id, 0, true).await? {
        let event = wire::decode(&row.event)?;
        let fact = schlift_core::pb::ToJson::to_json(&event.fact.to_message());
        out.push_str(&format!(
            "{}\t{}\t{}\t{}\t{fact}\n",
            event.seq,
            event.at_ms,
            event.id,
            event.fact.name()
        ));
    }
    Ok(out)
}

/// The rewrites waiting on the data in `copy` made there, as a start makes
/// them, and checked: what the files and index held before and after, that
/// every account's snapshot is the fold of its events as now stored, that
/// every event is the same bytes written again, that each account the build
/// before folded (its snapshot, from before the move) is what its events now
/// fold to (with nothing rewritten, the fields new rules changed), how long it took, the most
/// memory it held, and the disk the events take. Only ever on a copy: it
/// migrates and rewrites what it is given.
pub async fn verify_rewrite(copy: &Path) -> DbResult<String> {
    let before = index_counts(copy).await?;
    let folded_before = snapshots_before(copy).await?;
    let disk_before = disk(&copy.join("events"));
    let retired_before = disk(&copy.join("retired"));
    let started = Instant::now();
    let db = ServerDb::new_in_dir(copy).await?;
    let took = started.elapsed();
    let peak = peak_rss_kb();
    let after = index_counts(copy).await?;
    let disk_after = disk(&copy.join("events"));
    let disk_retired = disk(&copy.join("retired"));
    let users: Vec<String> = sqlx::query_scalar("SELECT DISTINCT user_id FROM event_files")
        .fetch_all(&db.read_pool)
        .await?;
    let mut problems = Vec::new();
    let mut checked = 0usize;
    let mut as_before = 0usize;
    let rewritten = disk_retired != retired_before || disk_before != disk_after;
    let mut unfolded = 0usize;
    let mut changed: Vec<String> = Vec::new();
    for user in &users {
        let rows = db.ledger.read_user(user, 0, true).await?;
        let mut events = Vec::with_capacity(rows.len());
        for row in &rows {
            let event = wire::decode(&row.event)?;
            if wire::encode(&event) != row.event {
                problems.push(format!("{user} {}: not the same bytes again", row.seq));
            }
            if event.seq != row.seq || event.id != row.id {
                problems.push(format!("{user} {}: not the row's seq and id", row.seq));
            }
            events.push(event);
        }
        let mut folded = Account::fold_without_heart_rate([]);
        for event in events.iter().filter(|e| !super::is_heart_rate(e)) {
            folded.replay(event);
        }
        let saved: Option<(i64, Vec<u8>)> = sqlx::query_as(
            "SELECT seq, state FROM account_snapshots WHERE user_id = ? AND fold = ?",
        )
        .bind(user)
        .bind(schlift_core::FOLD)
        .fetch_optional(&db.read_pool)
        .await?;
        let head = events.last().map_or(0, |e| e.seq);
        // With nothing rewritten an account is folded by new rules when it is
        // next used: until then, the snapshot it would be given is checked.
        let saved = match saved {
            None if !rewritten => {
                unfolded += 1;
                Some((head, schlift_core::snapshot::snapshot(&folded, head)))
            }
            saved => saved,
        };
        let snapshot = saved.and_then(|(seq, state)| {
            let (mut account, _) = schlift_core::snapshot::restore(&state).ok()?;
            account.without_heart_rate = true;
            Some((seq, account))
        });
        if snapshot != Some((head, folded)) {
            problems.push(format!("{user}: its snapshot isn't the fold of its events"));
        }
        checked += events.len();
        if let Some((seq, before)) = folded_before.get(user) {
            let mut now = Account::fold_without_heart_rate([]);
            for event in events
                .iter()
                .filter(|e| e.seq <= *seq && !super::is_heart_rate(e))
            {
                now.replay(event);
            }
            match before {
                Ok(before) if *before == now => as_before += 1,
                Ok(before) if !rewritten => {
                    changed.push(format!("{user} (at {seq}): {}", fields_apart(before, &now)))
                }
                Ok(_) => problems.push(format!(
                    "{user}: folds otherwise than the build before folded it (at {seq})"
                )),
                Err(e) => problems.push(format!("{user}: its old snapshot doesn't read ({e})")),
            }
        }
    }
    db.ledger.shut_down().await?;
    let mut out = String::new();
    out.push_str(&format!(
        "before: {} accounts, {} events in the index\n",
        before.0, before.1
    ));
    out.push_str(&format!(
        "after:  {} accounts, {} events in the index; {checked} read back\n",
        after.0, after.1
    ));
    out.push_str(&format!(
        "took {:.1} s; peak memory {peak} kB\n",
        took.as_secs_f64()
    ));
    out.push_str(&format!(
        "events on disk: {disk_before} bytes before, {disk_after} after ({disk_retired} moved aside)\n"
    ));
    out.push_str(&format!(
        "{as_before} of {} accounts the build before had folded are the same account now\n",
        folded_before.len()
    ));
    if !rewritten {
        out.push_str(&format!(
            "nothing was rewritten; {unfolded} accounts are folded when next used\n"
        ));
    }
    for account in changed {
        out.push_str(&format!("this build's rules fold otherwise: {account}\n"));
    }
    if before != after {
        problems.push("the index counts changed".to_string());
    }
    if problems.is_empty() {
        out.push_str("every account checked: same counts, same bytes again, snapshots its fold\n");
        Ok(out)
    } else {
        Err(format!("{out}{}", problems.join("\n")).into())
    }
}

/// The fields two folds of an account differ in, and in how many places:
/// names only, never what a person wrote.
pub(super) fn fields_apart(before: &Account, now: &Account) -> String {
    let lines = |account: &Account| {
        let mut counts: BTreeMap<String, i64> = BTreeMap::new();
        for line in format!("{account:#?}").lines() {
            *counts.entry(line.trim().to_string()).or_default() += 1;
        }
        counts
    };
    let (before, mut apart) = (lines(before), lines(now));
    for (line, n) in before {
        *apart.entry(line).or_default() -= n;
    }
    let mut fields: BTreeMap<String, i64> = BTreeMap::new();
    for (line, n) in apart.into_iter().filter(|(_, n)| *n != 0) {
        let name = line.split(':').next().unwrap_or_default();
        let name = if name.chars().all(|c| c.is_ascii_lowercase() || c == '_') {
            name
        } else {
            "(other)"
        };
        *fields.entry(name.to_string()).or_default() += n.abs();
    }
    let fields: Vec<String> = fields.iter().map(|(f, n)| format!("{f} {n}")).collect();
    fields.join(", ")
}

/// Each account as the build before folded it, and up to which event: the
/// snapshots in the database not by this build's rules, read without
/// migrating. The check of the move that nothing it does could hide from.
async fn snapshots_before(
    data_dir: &Path,
) -> DbResult<HashMap<String, (i64, Result<Account, String>)>> {
    let rows = saved_accounts(data_dir).await?.into_iter();
    Ok(rows
        .filter(|saved| saved.fold != schlift_core::FOLD)
        .map(|saved| (saved.user, (saved.seq, saved.account)))
        .collect())
}

struct SavedAccount {
    user: String,
    seq: i64,
    fold: String,
    account: Result<Account, String>,
}

/// Every account's snapshot in the database, by whichever build's rules, read
/// without migrating or writing.
async fn saved_accounts(data_dir: &Path) -> DbResult<Vec<SavedAccount>> {
    let path = data_dir.join("server.sqlite");
    let mut conn = SqliteConnectOptions::from_str(&format!("sqlite://{}", path.display()))?
        .read_only(true)
        .connect()
        .await?;
    let rows: Vec<(String, i64, String, Vec<u8>)> =
        sqlx::query_as("SELECT user_id, seq, fold, state FROM account_snapshots ORDER BY user_id")
            .fetch_all(&mut conn)
            .await?;
    conn.close().await?;
    Ok(rows
        .into_iter()
        .map(|(user, seq, fold, state)| {
            let account = schlift_core::legacy::base(&state)
                .and_then(|state| schlift_core::snapshot::restore_by_any_rules(&state))
                .map(|(mut account, _)| {
                    account.without_heart_rate = true;
                    account
                });
            SavedAccount {
                user,
                seq,
                fold,
                account,
            }
        })
        .collect())
}

/// Each account of the copy in `data_dir` with the files that hold its
/// events, in order, by the index.
pub(super) async fn accounts_files(data_dir: &Path) -> DbResult<BTreeMap<String, Vec<String>>> {
    let path = data_dir.join("server.sqlite");
    let mut conn = SqliteConnectOptions::from_str(&format!("sqlite://{}", path.display()))?
        .read_only(true)
        .connect()
        .await?;
    let rows: Vec<(String, String)> =
        sqlx::query_as("SELECT user_id, file FROM event_files ORDER BY user_id, min_seq")
            .fetch_all(&mut conn)
            .await?;
    conn.close().await?;
    let mut files: BTreeMap<String, Vec<String>> = BTreeMap::new();
    for (user, file) in rows {
        files.entry(user).or_default().push(file);
    }
    Ok(files)
}

/// Every event of `user` in `files` of the copy in `data_dir`, but for their
/// heart rate, in order.
pub(super) fn events_in(data_dir: &Path, user: &str, files: &[String]) -> DbResult<Vec<Event>> {
    let dir = data_dir.join("events");
    let mut rows = Vec::new();
    for file in files {
        rows.extend(files::read_rows(&Leased::unleased(&dir, file), Some(user))?);
    }
    rows.retain(|row| !row.heart_rate);
    rows.sort_by_key(|row| row.seq);
    rows.dedup_by_key(|row| row.seq);
    let read = |row: files::Row| {
        let event = wire::decode(&row.event);
        event
            .map(|event| Event {
                seq: row.seq,
                ..event
            })
            .map_err(|e| format!("event {}: {e}", row.id).into())
    };
    rows.into_iter().map(read).collect()
}

/// The users of the copy in `data_dir` with no saved state, and how many of
/// those have events: a state is saved with every event placed, so none.
pub(super) async fn without_state(data_dir: &Path) -> DbResult<(usize, usize)> {
    let path = data_dir.join("server.sqlite");
    let mut conn = SqliteConnectOptions::from_str(&format!("sqlite://{}", path.display()))?
        .read_only(true)
        .connect()
        .await?;
    let has_events: Vec<bool> = sqlx::query_scalar(
        "SELECT EXISTS (SELECT 1 FROM event_files f WHERE f.user_id = u.id) FROM users u
         WHERE NOT EXISTS (SELECT 1 FROM account_snapshots s WHERE s.user_id = u.id)",
    )
    .fetch_all(&mut conn)
    .await?;
    conn.close().await?;
    let with = has_events.iter().filter(|has| **has).count();
    Ok((has_events.len(), with))
}

/// Accounts and events the index names, read without migrating.
async fn index_counts(data_dir: &Path) -> DbResult<(i64, i64)> {
    let path = data_dir.join("server.sqlite");
    let mut conn = SqliteConnectOptions::from_str(&format!("sqlite://{}", path.display()))?
        .read_only(true)
        .connect()
        .await?;
    let counts: (i64, i64) =
        sqlx::query_as("SELECT COUNT(DISTINCT user_id), coalesce(SUM(events), 0) FROM event_files")
            .fetch_one(&mut conn)
            .await?;
    conn.close().await?;
    Ok(counts)
}

/// Bytes the files under `dir` take.
fn disk(dir: &Path) -> u64 {
    fn walk(dir: &PathBuf, total: &mut u64) {
        let Ok(entries) = std::fs::read_dir(dir) else {
            return;
        };
        for entry in entries.flatten() {
            let path = entry.path();
            if path.is_dir() {
                walk(&path, total);
            } else if let Ok(meta) = entry.metadata() {
                *total += meta.len();
            }
        }
    }
    let mut total = 0;
    walk(&dir.to_path_buf(), &mut total);
    total
}

/// The most memory this process has held (Linux; 0 elsewhere).
fn peak_rss_kb() -> u64 {
    std::fs::read_to_string("/proc/self/status")
        .ok()
        .and_then(|status| {
            status
                .lines()
                .find_map(|l| l.strip_prefix("VmHWM:"))
                .and_then(|v| v.trim().trim_end_matches(" kB").trim().parse().ok())
        })
        .unwrap_or(0)
}
