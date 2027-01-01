//! What a start does before anything is read or written: events moved to
//! new shapes, once, and the files made to agree with the index.

use std::collections::BTreeSet;

use super::files::Lease;
use super::write::beats_of;
use super::*;

/// What an unnamed file holds that the files the index names don't, or why
/// that can't be told.
type Lacking = std::io::Result<usize>;

/// An account moved: its id, seq, snapshot, latest ids and workout under
/// way.
type Moved = (String, i64, Vec<u8>, String, String);

/// Each file a rewrite wrote, and what it holds of each account.
type Index = Vec<(String, Vec<files::Span>)>;

/// A rewrite worked out: each new file and what it holds, each account's
/// snapshot, and how many events moved.
pub(super) struct Rewritten {
    pub index: Index,
    pub snapshots: Vec<Moved>,
    pub events: usize,
}

/// Rows a rewrite writes to one file.
const REWRITE_FILE_ROWS: usize = 200_000;

impl Ledger {
    // ── The index and the files ──

    /// Deletes the files the index doesn't name, each once everything in it
    /// is in those it does name: a merge's inputs, a rewrite's old files,
    /// or a batch that never committed and whose events were sent again.
    /// One holding anything more stays where it is, unread, with an error
    /// logged at each start until what it holds is written again: the
    /// database may be older than its files, and that the only copy.
    /// Nothing is read when the index names every file. Half written files
    /// go.
    pub(super) async fn reconcile(&self) -> DbResult<()> {
        let mut left = false;
        for kind in [Kind::Events, Kind::Beats] {
            let dir = self.leases.dir(kind);
            let unnamed = self.unnamed(kind).await?;
            let mut covered = Vec::new();
            if !unnamed.is_empty() {
                let files = self.leases.lease_current(kind, &unnamed).await?;
                let names: Vec<String> =
                    files.files().iter().map(|f| f.name().to_string()).collect();
                let lacking = match kind {
                    Kind::Events => self.events_lacking(files).await?,
                    Kind::Beats => self.beats_lacking(files).await?,
                };
                for (name, lacking) in names.into_iter().zip(lacking) {
                    let path = dir.join(&name);
                    let file = path.display();
                    match lacking {
                        Ok(0) => covered.push(path),
                        Ok(lacking) => {
                            left = true;
                            tracing::error!(%file, lacking, "a file the index doesn't name holds events the index lacks: left as it is");
                        }
                        Err(error) => {
                            left = true;
                            tracing::error!(%file, %error, "a file the index doesn't name couldn't be checked: left as it is");
                        }
                    }
                }
            }
            if !covered.is_empty() {
                tracing::info!(
                    files = covered.len(),
                    ?kind,
                    "deleting files whose events are in the files the index names"
                );
            }
            // Events files are kept aside, out of the folder, for a while
            // (`drop_retired`): a rewrite's old files are the only copy in
            // the old shape. Heart-rate files go.
            let aside = match kind {
                Kind::Events => Some(retired_dir(&dir)),
                Kind::Beats => None,
            };
            tokio::task::spawn_blocking(move || -> std::io::Result<()> {
                for path in covered {
                    match &aside {
                        Some(aside) => {
                            let to = aside.join(path.strip_prefix(&dir).map_err(files::other)?);
                            if let Some(parent) = to.parent() {
                                std::fs::create_dir_all(parent)?;
                            }
                            std::fs::rename(&path, to)?;
                        }
                        None => std::fs::remove_file(path)?,
                    }
                }
                files::tidy(&dir)
            })
            .await??;
        }
        self.unnamed_left.store(left, Ordering::Relaxed);
        Ok(())
    }

    /// Delete the events files kept aside longer than [RETIRED_DAYS]: they
    /// hold deleted accounts' events too, which are to be gone in a month.
    pub(super) async fn drop_retired(&self) {
        let kept = retired_dir(&self.events_dir());
        let Some(all) = kept.ancestors().nth(2).map(Path::to_path_buf) else {
            return;
        };
        let last = crate::time::now_unix() / 86_400 - RETIRED_DAYS;
        let dropped = tokio::task::spawn_blocking(move || drop_days_before(&all, last)).await;
        match dropped {
            Ok(Ok(0)) => {}
            Ok(Ok(days)) => tracing::info!(days, "deleted the old events files kept aside"),
            Ok(Err(error)) => tracing::error!(%error, "deleting the old events files kept aside"),
            Err(error) => tracing::error!(%error, "deleting the old events files kept aside"),
        }
    }

    /// The files in `kind`'s folder the index doesn't name.
    async fn unnamed(&self, kind: Kind) -> DbResult<Vec<String>> {
        let named: HashSet<String> = sqlx::query_scalar(match kind {
            Kind::Events => "SELECT DISTINCT file FROM event_files",
            Kind::Beats => "SELECT DISTINCT file FROM heart_rate_files",
        })
        .fetch_all(&self.read_pool)
        .await?
        .into_iter()
        .collect();
        let dir = self.leases.dir(kind);
        let mut listed = tokio::task::spawn_blocking(move || files::list(&dir)).await??;
        listed.retain(|file| !named.contains(file));
        Ok(listed)
    }

    /// How many events each of `unnamed` holds that the files the index
    /// names don't, by account and id; or why it can't be told. A deleted
    /// account's are to be erased, so they count for nothing.
    pub(super) async fn events_lacking(&self, unnamed: Lease) -> DbResult<Vec<Lacking>> {
        let purged = compact::purged(self).await?;
        let held: Vec<std::io::Result<Vec<(String, String)>>> =
            tokio::task::spawn_blocking(move || {
                unnamed
                    .files()
                    .iter()
                    .map(|file| {
                        let mut ids = files::event_ids(file, None)?;
                        ids.retain(|(user, _)| !purged.contains(user));
                        Ok(ids)
                    })
                    .collect()
            })
            .await?;
        let mut lacking: HashMap<String, HashSet<String>> = HashMap::new();
        for (user, id) in held.iter().flatten().flatten() {
            match lacking.get_mut(user) {
                Some(ids) => {
                    ids.insert(id.clone());
                }
                None => {
                    lacking.insert(user.clone(), HashSet::from([id.clone()]));
                }
            }
        }
        let users: Vec<&String> = lacking.keys().collect();
        let named: Vec<(String, String)> = sqlx::query_as(
            "SELECT file, user_id FROM event_files
             WHERE user_id IN (SELECT value FROM json_each(?))",
        )
        .bind(serde_json::to_string(&users)?)
        .fetch_all(&self.read_pool)
        .await?;
        let mut by_file: HashMap<String, BTreeSet<String>> = HashMap::new();
        for (file, user) in named {
            by_file.entry(file).or_default().insert(user);
        }
        let names: Vec<String> = by_file.keys().cloned().collect();
        // Those there: a database older than its files names some that
        // compaction has since replaced.
        let named = self.leases.lease_current(Kind::Events, &names).await?;
        let lacking = tokio::task::spawn_blocking(move || {
            for file in named.files() {
                let there = files::event_ids(file, by_file.get(file.name()));
                let there = there.unwrap_or_else(|error| {
                    tracing::warn!(file = file.name(), %error, "reading a file the index names");
                    Vec::new()
                });
                for (user, id) in there {
                    if let Some(ids) = lacking.get_mut(&user) {
                        ids.remove(&id);
                    }
                }
            }
            lacking
        })
        .await?;
        let lacks =
            |(user, id): &&(String, String)| lacking.get(user).is_some_and(|ids| ids.contains(id));
        Ok(held
            .into_iter()
            .map(|ids| ids.map(|ids| ids.iter().filter(lacks).count()))
            .collect())
    }

    /// How many workouts' heart rate each of `unnamed` holds that isn't in
    /// the files the index names: the same row, or the event it was
    /// recorded by (readings since recorded again are in no other
    /// heart-rate file); or why it can't be told.
    async fn beats_lacking(&self, unnamed: Lease) -> DbResult<Vec<Lacking>> {
        let purged = compact::purged(self).await?;
        let held: Vec<std::io::Result<Vec<Beats>>> = tokio::task::spawn_blocking(move || {
            unnamed
                .files()
                .iter()
                .map(|file| files::read_all_beats(file, None))
                .collect()
        })
        .await?;
        let mut lacking = Vec::with_capacity(held.len());
        for rows in held {
            let rows = match rows {
                Ok(rows) => rows,
                Err(error) => {
                    lacking.push(Err(error));
                    continue;
                }
            };
            let mut lacks = 0;
            for row in rows.iter().filter(|r| !purged.contains(&r.user_id)) {
                if !self.beats_named(row).await {
                    lacks += 1;
                }
            }
            lacking.push(Ok(lacks));
        }
        Ok(lacking)
    }

    /// Whether the files the index names hold these readings. One that
    /// can't be read holds nothing.
    async fn beats_named(&self, row: &Beats) -> bool {
        let (user, workout) = (&row.user_id, &row.workout_id);
        if let Ok(Some(named)) = self.heart_rate(user, workout).await {
            if named == *row {
                return true;
            }
        }
        let events = self.read_user(user, 0, true).await.unwrap_or_default();
        events
            .iter()
            .filter(|e| e.workout_id == *workout)
            .filter_map(|e| wire::decode(&e.event).ok())
            .any(|event| beats_of(user, &event).contains(row))
    }

    /// The moves of every account's events to today's shapes
    /// (`schlift_core::rewrite`, named in `ledger_rewrites`), all waiting at
    /// once: every account's events, read from the files the index names,
    /// are written again as new files (`rewrite_files`, which stops at the
    /// first event that doesn't move whole), and in one transaction the
    /// index points at those, each account's snapshot is folded from them,
    /// and every move waiting is marked done. `reconcile` then moves the old
    /// files aside. A crash before the commit leaves the old index whole,
    /// and the moves run again. A move this build doesn't know stops the
    /// start: a newer build's database. Heart-rate files stay as they are.
    pub(super) async fn rewrite(&self) -> DbResult<()> {
        if crate::server::small_muscles() {
            self.ask_for(schlift_core::rewrite::BODY_MIX).await?;
        }
        self.rewrite_what_waits().await
    }

    /// Has the move `name` made at this start, unless it was.
    pub(super) async fn ask_for(&self, name: &str) -> DbResult<()> {
        sqlx::query("INSERT OR IGNORE INTO ledger_rewrites (name) VALUES (?)")
            .bind(name)
            .execute(&self.write_pool)
            .await?;
        Ok(())
    }

    async fn rewrite_what_waits(&self) -> DbResult<()> {
        let pending: Vec<String> =
            sqlx::query_scalar("SELECT name FROM ledger_rewrites WHERE done_at = 0 ORDER BY name")
                .fetch_all(&self.read_pool)
                .await?;
        if pending.is_empty() {
            return Ok(());
        }
        if let Some(unknown) = pending
            .iter()
            .find(|name| !schlift_core::rewrite::STEPS.contains(&name.as_str()))
        {
            return Err(format!(
                "the database waits on a rewrite this build doesn't know ({unknown}): run a newer build"
            )
            .into());
        }
        let started = Instant::now();
        let query = sqlx::query_as::<_, (String, String, i64, i64, i64)>(
            "SELECT file, user_id, min_seq, max_seq, events FROM event_files",
        )
        .fetch_all(&self.read_pool);
        let (lease, spans) = self
            .leases
            .lease(
                Kind::Events,
                async { Ok(query.await?) },
                |spans: &Vec<(String, String, i64, i64, i64)>| {
                    spans.iter().map(|(f, ..)| f.clone()).collect()
                },
            )
            .await?;
        let dir = self.events_dir();
        // Each run's files in a folder of its own, beside any there: a
        // crashed try's, or those of a database newer than this one, which
        // `reconcile` sees to.
        let out = format!("rewrite/{}", pending.join("+"));
        let rewritten =
            tokio::task::spawn_blocking(move || rewrite_files(&dir, &out, lease.files(), spans))
                .await??;
        let Rewritten {
            index,
            snapshots,
            events,
        } = rewritten;
        let mut tx = self.write_pool.begin().await?;
        sqlx::query("DELETE FROM event_files")
            .execute(&mut *tx)
            .await?;
        for (file, spans) in &index {
            let rows: Vec<(&str, &str, i64, i64, i64)> = spans
                .iter()
                .map(|s| {
                    (
                        file.as_str(),
                        s.user_id.as_str(),
                        s.min_seq,
                        s.max_seq,
                        s.events,
                    )
                })
                .collect();
            sqlx::query(
                "INSERT INTO event_files (file, user_id, min_seq, max_seq, events)
                 SELECT value ->> 0, value ->> 1, value ->> 2, value ->> 3, value ->> 4
                 FROM json_each(?) WHERE EXISTS (SELECT 1 FROM users WHERE id = value ->> 1)",
            )
            .bind(serde_json::to_string(&rows)?)
            .execute(&mut *tx)
            .await?;
        }
        // An account with no events left starts again from nothing.
        sqlx::query("DELETE FROM account_snapshots")
            .execute(&mut *tx)
            .await?;
        let now = now_unix();
        for (user, seq, state, recent, active) in &snapshots {
            sqlx::query(
                "INSERT INTO account_snapshots
                     (user_id, seq, fold, state, recent_ids, updated_at, active_workout, last_id)
                 SELECT ?1, ?2, ?3, ?4, ?5, ?6, ?7, coalesce(?5 ->> '$[#-1]', '')
                 WHERE EXISTS (SELECT 1 FROM users WHERE id = ?1)",
            )
            .bind(user)
            .bind(seq)
            .bind(schlift_core::FOLD)
            .bind(state)
            .bind(recent)
            .bind(now)
            .bind(active)
            .execute(&mut *tx)
            .await?;
        }
        sqlx::query("UPDATE ledger_rewrites SET done_at = ? WHERE done_at = 0")
            .bind(now)
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
        tracing::info!(
            rewrites = pending.join(","),
            events,
            accounts = snapshots.len(),
            ms = started.elapsed().as_millis() as u64,
            "moved account events to today's shapes"
        );
        Ok(())
    }
}

/// How many days events files no longer needed are kept aside.
const RETIRED_DAYS: i64 = 28;

/// Delete the `day-<n>` folders in `retired` from before day `last`; how
/// many went. Anything else there is left alone.
pub(super) fn drop_days_before(retired: &Path, last: i64) -> std::io::Result<usize> {
    let days = match std::fs::read_dir(retired) {
        Ok(days) => days,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => return Ok(0),
        Err(e) => return Err(e),
    };
    let mut dropped = 0;
    for day in days {
        let day = day?;
        let name = day.file_name();
        let number = name
            .to_str()
            .and_then(|name| name.strip_prefix("day-"))
            .and_then(|n| n.parse::<i64>().ok());
        if number.is_some_and(|n| n < last) {
            std::fs::remove_dir_all(day.path())?;
            dropped += 1;
        }
    }
    Ok(dropped)
}

/// Where `reconcile` keeps the events files it no longer needs: beside the
/// events folder, by the day they were put there.
pub(super) fn retired_dir(events: &Path) -> PathBuf {
    let day = crate::time::now_unix() / 86_400;
    let parent = events.parent().unwrap_or(events);
    parent.join("retired").join(format!("day-{day}")).join(
        events
            .file_name()
            .map_or_else(|| "events".into(), |n| n.to_owned()),
    )
}

/// Every account's events in `files`, as far as the index (`spans`: file,
/// account, first and last seq, count) names them, moved to today's shapes
/// and written as new files under `out` in `dir`: a merge of every file by
/// account and seq, one account in memory at a time. Stops, writing
/// nothing the index will name, at the first account whose events don't
/// all move whole: one that doesn't read, a seq or id not as stored, seqs
/// out of order, a count not the index's, bytes that don't read back as the
/// event or aren't written the same again, or a fold of what was written
/// that isn't the fold of what was read.
pub(super) fn rewrite_files(
    dir: &Path,
    out: &str,
    leased: &[files::Leased],
    spans: Vec<(String, String, i64, i64, i64)>,
) -> DbResult<Rewritten> {
    use std::cmp::Reverse;
    use std::collections::BinaryHeap;
    let mut by_file: HashMap<String, Vec<(String, i64, i64)>> = HashMap::new();
    let mut indexed: HashMap<String, i64> = HashMap::new();
    for (file, user, min, max, events) in spans {
        by_file
            .entry(file)
            .or_default()
            .push((user.clone(), min, max));
        *indexed.entry(user).or_default() += events;
    }
    let mut cursors = Vec::with_capacity(leased.len());
    let mut heap = BinaryHeap::new();
    for file in leased {
        let mut cursor = files::StoredCursor::open(file)?;
        if let Some(row) = cursor.next_row()? {
            heap.push(Reverse((row.user_id.clone(), row.seq, cursors.len())));
            cursors.push((cursor, Some(row), file.name().to_string()));
        }
    }
    let mut writer = RewriteWriter::new(dir, out);
    let mut snapshots = Vec::new();
    let mut account: Vec<files::StoredRow> = Vec::new();
    loop {
        let next = heap.pop();
        let row = match &next {
            Some(Reverse((_, _, at))) => {
                let (cursor, row, name) = &mut cursors[*at];
                let taken = row.take().expect("a row the heap names");
                *row = cursor.next_row()?;
                if let Some(next) = row {
                    heap.push(Reverse((next.user_id.clone(), next.seq, *at)));
                }
                let named = by_file.get(name.as_str()).is_some_and(|named| {
                    named.iter().any(|(user, min, max)| {
                        *user == taken.user_id && (*min..=*max).contains(&taken.seq)
                    })
                });
                named.then_some(taken)
            }
            None => None,
        };
        let done = next.is_none();
        let other_account = row
            .as_ref()
            .is_some_and(|r| account.first().is_some_and(|a| a.user_id != r.user_id));
        if (done || other_account) && !account.is_empty() {
            let stored = std::mem::take(&mut account);
            let user = stored[0].user_id.clone();
            let expected = indexed.remove(&user).unwrap_or(0);
            snapshots.push(move_account(&user, &stored, expected, &mut writer)?);
        }
        if let Some(row) = row {
            account.push(row);
        }
        if done {
            break;
        }
    }
    if let Some((user, events)) = indexed.iter().find(|(_, events)| **events > 0) {
        return Err(format!(
            "the rewrite stopped: the index names {events} events of account {user} the files don't hold"
        )
        .into());
    }
    let (index, events) = writer.finish()?;
    Ok(Rewritten {
        index,
        snapshots,
        events,
    })
}

/// One account's stored events moved, checked and written; its snapshot.
fn move_account(
    user_id: &str,
    stored: &[files::StoredRow],
    indexed: i64,
    writer: &mut RewriteWriter,
) -> DbResult<Moved> {
    let wrong = |what: String| -> DbResult<Moved> {
        Err(format!("the rewrite stopped at account {user_id}: {what}").into())
    };
    if stored.len() as i64 != indexed {
        return wrong(format!(
            "{} events in the files, {indexed} in the index",
            stored.len()
        ));
    }
    let mut moved = Vec::with_capacity(stored.len());
    let mut encoded = Vec::with_capacity(stored.len());
    let mut last = 0;
    for row in stored {
        let event = match schlift_core::rewrite::read(row.event.as_stored()) {
            Ok(event) => event,
            Err(e) => return wrong(format!("event {} doesn't read: {e}", row.seq)),
        };
        if event.seq != row.seq || event.id != row.id {
            return wrong(format!(
                "event {} ({}) reads as {} ({})",
                row.seq, row.id, event.seq, event.id
            ));
        }
        if row.seq <= last {
            return wrong(format!("event {} comes after {last}", row.seq));
        }
        last = row.seq;
        let bytes = wire::encode(&event);
        match wire::decode(&bytes) {
            Ok(read) if read == event && wire::encode(&read) == bytes => {}
            _ => return wrong(format!("event {} doesn't read back as written", row.seq)),
        }
        encoded.push(bytes);
        moved.push(event);
    }
    let fold = |events: &[Event]| {
        let mut folded = Account::fold_without_heart_rate([]);
        for event in events.iter().filter(|e| !is_heart_rate(e)) {
            folded.replay(event);
        }
        folded
    };
    let folded = fold(&moved);
    let written: Vec<Event> = encoded
        .iter()
        .map(|bytes| wire::decode(bytes))
        .collect::<Result<_, _>>()?;
    if fold(&written) != folded {
        return wrong("what was written folds otherwise".to_string());
    }
    for (event, bytes) in moved.iter().zip(encoded) {
        writer.push(Row {
            user_id: user_id.to_string(),
            seq: event.seq,
            id: event.id.clone(),
            at_ms: event.at_ms,
            kind: event.fact.name().to_string(),
            workout_id: event.workout_id().unwrap_or_default().to_string(),
            heart_rate: is_heart_rate(event),
            event: bytes,
        })?;
    }
    let seq = moved.last().map_or(0, |e| e.seq);
    let ids: Vec<&String> = moved.iter().map(|e| &e.id).collect();
    let recent = &ids[ids.len().saturating_sub(RECENT_IDS)..];
    Ok((
        user_id.to_string(),
        seq,
        schlift_core::snapshot::snapshot(&folded, seq),
        serde_json::to_string(recent)?,
        folded.active_workout_id.clone(),
    ))
}

/// A rewrite's rows into files of [REWRITE_FILE_ROWS], each with what it
/// holds of each account.
struct RewriteWriter<'a> {
    dir: &'a Path,
    out: &'a str,
    open: Option<(String, files::EventsWriter, Vec<files::Span>)>,
    index: Index,
    rows: usize,
    events: usize,
}

impl<'a> RewriteWriter<'a> {
    fn new(dir: &'a Path, out: &'a str) -> Self {
        Self {
            dir,
            out,
            open: None,
            index: Vec::new(),
            rows: 0,
            events: 0,
        }
    }

    fn push(&mut self, row: Row) -> DbResult<()> {
        if self.open.is_none() {
            let file = format!("{}/r-{:06}.parquet", self.out, self.index.len());
            let file = files::unused(self.dir, Path::new(&file))
                .to_string_lossy()
                .into_owned();
            let writer = files::EventsWriter::create(&self.dir.join(&file), 3)?;
            self.open = Some((file, writer, Vec::new()));
        }
        let (_, writer, spans) = self.open.as_mut().expect("a file open");
        match spans.last_mut() {
            Some(span) if span.user_id == row.user_id => {
                span.max_seq = row.seq;
                span.events += 1;
            }
            _ => spans.push(files::Span {
                user_id: row.user_id.clone(),
                min_seq: row.seq,
                max_seq: row.seq,
                events: 1,
            }),
        }
        writer.push(row)?;
        self.rows += 1;
        self.events += 1;
        if self.rows >= REWRITE_FILE_ROWS {
            self.close()?;
        }
        Ok(())
    }

    fn close(&mut self) -> DbResult<()> {
        if let Some((file, writer, spans)) = self.open.take() {
            writer.finish()?;
            self.index.push((file, spans));
        }
        self.rows = 0;
        Ok(())
    }

    fn finish(mut self) -> DbResult<(Index, usize)> {
        self.close()?;
        Ok((self.index, self.events))
    }
}
