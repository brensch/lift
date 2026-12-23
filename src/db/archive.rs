//! Old telemetry, moved out of SQLite into Parquet files and kept for good:
//!
//! ```text
//! telemetry/page_views/2026-11.parquet      a month, whole
//! telemetry/auth_attempts/2026-11.parquet
//! telemetry/bug_reports/2026-11.parquet
//! telemetry/tool_calls/2026-11.parquet
//! ```
//!
//! A month moves once all of it is older than anything the stats page reads.
//! Its file is written under another name, read back and compared with what
//! went in, and only then put in place. A row leaves SQLite only by being
//! read from the file in place and found the same, so a crash anywhere
//! loses nothing and doubles nothing: the next pass finds the file there and
//! carries on removing. A month's file is never written twice, but for one
//! thing: a deleted account's rows are taken out of it.

use std::fs::File;
use std::io;
use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::time::Duration;

use arrow_array::{Array, ArrayRef, Int64Array, RecordBatch, StringArray};
use arrow_schema::{DataType, Field, Schema};
use parquet::arrow::arrow_reader::ParquetRecordBatchReaderBuilder;
use parquet::arrow::ProjectionMask;
use sha2::{Digest, Sha256};
use sqlx::{Pool, Sqlite};
use tokio::runtime::Handle;

use super::ledger::files::{other, place, FileWriter};
use super::reader::Reader;
use super::{DbResult, MAX_STATS_WINDOW_DAYS};
use crate::time::now_ms;

const EVERY: Duration = Duration::from_secs(3600);

/// Written once and kept for good, off the hot path: packed tight.
const LEVEL: i32 = 19;
const ROWS_PER_GROUP: usize = 1 << 17;

/// What stays in SQLite: a day more than the stats page's widest window.
const KEEP_MS: i64 = (MAX_STATS_WINDOW_DAYS + 1) * 86_400_000;

/// A table whose old rows move to files.
struct Table {
    name: &'static str,
    text: &'static [&'static str],
    ints: &'static [&'static str],
    /// The column a row's month comes from, and how many of it are a second.
    time: &'static str,
    per_second: i64,
    /// A unique order that puts like rows together.
    order: &'static str,
    /// The column that holds a deleted account's id.
    owner: &'static str,
    /// Which old rows may leave SQLite.
    removable: &'static str,
    /// Rows in memory at once.
    batch: usize,
}

const TABLES: [Table; 4] = [
    Table {
        name: "page_views",
        text: &[
            "user_id",
            "app_session_id",
            "page",
            "platform",
            "app_version",
        ],
        ints: &["seq", "entered_at_ms", "duration_ms"],
        time: "entered_at_ms",
        per_second: 1000,
        order: "user_id, app_session_id, seq",
        owner: "user_id",
        // Each person's latest stays (as well as being in the file): it is
        // when they were last seen.
        removable: "EXISTS (SELECT 1 FROM page_views n WHERE n.user_id = page_views.user_id
                        AND +n.entered_at_ms > page_views.entered_at_ms)",
        batch: 1_000,
    },
    Table {
        name: "auth_attempts",
        text: &[
            "attempt_id",
            "kind",
            "outcome",
            "reason",
            "platform",
            "app_version",
        ],
        ints: &["started_at", "finished_at"],
        time: "started_at",
        per_second: 1,
        order: "started_at, attempt_id",
        // A sign-up's attempt is named by the user it made.
        owner: "attempt_id",
        removable: "1",
        batch: 1_000,
    },
    Table {
        name: "bug_reports",
        text: &[
            "user_id",
            "title",
            "body",
            "logs",
            "app_version",
            "platform",
        ],
        ints: &["id", "created_at_ms"],
        time: "created_at_ms",
        per_second: 1000,
        order: "id",
        owner: "user_id",
        removable: "1",
        // Each has up to 2 MB of log.
        batch: 4,
    },
    Table {
        name: "tool_calls",
        text: &["user_id", "client_name", "tool", "outcome"],
        ints: &[
            "id",
            "for_friend",
            "duration_ms",
            "answer_bytes",
            "called_at_ms",
        ],
        time: "called_at_ms",
        per_second: 1000,
        order: "id",
        owner: "user_id",
        removable: "1",
        batch: 1_000,
    },
];

impl Table {
    fn columns(&self) -> Vec<&'static str> {
        self.text.iter().chain(self.ints).copied().collect()
    }

    fn schema(&self) -> Arc<Schema> {
        let field = |name: &&str, of: DataType| Field::new(*name, of, false);
        Arc::new(Schema::new(
            self.text
                .iter()
                .map(|c| field(c, DataType::Utf8))
                .chain(self.ints.iter().map(|c| field(c, DataType::Int64)))
                .collect::<Vec<_>>(),
        ))
    }
}

#[derive(Clone, Debug, PartialEq)]
enum Value {
    Text(String),
    Int(i64),
}

type Row = Vec<Value>;

/// The rows gone by: how many, and what they said.
#[derive(Default)]
struct Tally {
    rows: usize,
    said: Sha256,
}

impl Tally {
    fn add(&mut self, row: &Row) {
        self.rows += 1;
        for value in row {
            match value {
                Value::Text(text) => {
                    self.said.update(text.len().to_le_bytes());
                    self.said.update(text);
                }
                Value::Int(n) => self.said.update(n.to_le_bytes()),
            }
        }
    }

    fn total(self) -> (usize, Vec<u8>) {
        (self.rows, self.said.finalize().to_vec())
    }
}

/// An archive on its way to `path`: nothing is there until `finish`.
struct Writer {
    writer: FileWriter,
    schema: Arc<Schema>,
    path: PathBuf,
    batch: usize,
    rows: Vec<Row>,
    tally: Tally,
}

impl Writer {
    fn create(path: &Path, schema: Arc<Schema>, batch: usize) -> io::Result<Self> {
        Ok(Self {
            writer: FileWriter::create(
                &path.with_extension("unchecked"),
                schema.clone(),
                LEVEL,
                ROWS_PER_GROUP,
            )?,
            schema,
            path: path.to_path_buf(),
            batch,
            rows: Vec::new(),
            tally: Tally::default(),
        })
    }

    fn push(&mut self, row: Row) -> io::Result<()> {
        self.tally.add(&row);
        self.rows.push(row);
        if self.rows.len() >= self.batch {
            self.write_rows()?;
        }
        Ok(())
    }

    fn write_rows(&mut self) -> io::Result<()> {
        let rows = std::mem::take(&mut self.rows);
        let columns = (0..self.schema.fields().len())
            .map(|c| match self.schema.field(c).data_type() {
                DataType::Int64 => {
                    Arc::new(Int64Array::from_iter(rows.iter().map(|r| match &r[c] {
                        Value::Int(n) => Some(*n),
                        Value::Text(_) => None,
                    }))) as ArrayRef
                }
                _ => Arc::new(StringArray::from_iter(rows.iter().map(|r| match &r[c] {
                    Value::Text(text) => Some(text.as_str()),
                    Value::Int(_) => None,
                }))),
            })
            .collect();
        let batch = RecordBatch::try_new(self.schema.clone(), columns).map_err(other)?;
        self.writer.write(&batch)
    }

    /// Read back what was written and, if it is what went in, put it in
    /// place; how many rows it holds.
    fn finish(mut self) -> io::Result<usize> {
        self.write_rows()?;
        self.writer.finish()?;
        let unchecked = self.path.with_extension("unchecked");
        let mut read = Tally::default();
        for rows in read_file(&unchecked, self.batch, None)? {
            rows?.iter().for_each(|row| read.add(row));
        }
        let rows = read.rows;
        if read.total() != self.tally.total() {
            return Err(other(format!(
                "{} doesn't read back as it was written",
                unchecked.display()
            )));
        }
        place(&unchecked, &self.path)?;
        Ok(rows)
    }
}

fn schema_of(path: &Path) -> io::Result<Arc<Schema>> {
    let builder = ParquetRecordBatchReaderBuilder::try_new(File::open(path)?).map_err(other)?;
    Ok(Arc::new(Schema::new(builder.schema().fields().clone())))
}

/// The file's rows, `batch` at a time (only the column `only`, if said).
fn read_file(
    path: &Path,
    batch: usize,
    only: Option<&str>,
) -> io::Result<impl Iterator<Item = io::Result<Vec<Row>>>> {
    let mut builder = ParquetRecordBatchReaderBuilder::try_new(File::open(path)?)
        .map_err(other)?
        .with_batch_size(batch);
    if let Some(column) = only {
        let mask = ProjectionMask::columns(builder.parquet_schema(), [column]);
        builder = builder.with_projection(mask);
    }
    Ok(builder
        .build()
        .map_err(other)?
        .map(|batch| rows_of(&batch.map_err(other)?)))
}

fn rows_of(batch: &RecordBatch) -> io::Result<Vec<Row>> {
    let mut rows = vec![Vec::with_capacity(batch.num_columns()); batch.num_rows()];
    for column in batch.columns() {
        let any = column.as_any();
        if let Some(texts) = any.downcast_ref::<StringArray>() {
            for (i, row) in rows.iter_mut().enumerate() {
                row.push(Value::Text(texts.value(i).to_string()));
            }
        } else if let Some(ints) = any.downcast_ref::<Int64Array>() {
            for (i, row) in rows.iter_mut().enumerate() {
                row.push(Value::Int(ints.value(i)));
            }
        } else {
            return Err(other(format!("a column of {}", column.data_type())));
        }
    }
    Ok(rows)
}

pub struct Archive {
    dir: PathBuf,
    reader: Arc<Reader>,
    write_pool: Pool<Sqlite>,
}

impl Archive {
    pub fn new(data_dir: &Path, reader: Arc<Reader>, write_pool: Pool<Sqlite>) -> Arc<Self> {
        Arc::new(Self {
            dir: data_dir.join("telemetry"),
            reader,
            write_pool,
        })
    }

    /// A pass every hour, the first an hour in.
    pub fn run(self: Arc<Self>) {
        tokio::spawn(async move {
            loop {
                tokio::time::sleep(EVERY).await;
                if self.write_pool.is_closed() {
                    return;
                }
                if let Err(error) = self.clone().pass(now_ms()).await {
                    tracing::error!(%error, "archiving old telemetry; tried again later");
                }
            }
        });
    }

    /// Every month old enough moved to its file, then deleted accounts' rows
    /// taken out of the files. One table's trouble doesn't hold up the rest.
    async fn pass(self: Arc<Self>, now_ms: i64) -> DbResult<()> {
        let runtime = Handle::current();
        tokio::task::spawn_blocking(move || {
            let mut result = Ok(());
            for table in &TABLES {
                result = result.and(self.archive(table, now_ms - KEEP_MS, &runtime));
            }
            // After the files are written: an account deleted while one was
            // is noted by now.
            result.and(self.scrub(&runtime))
        })
        .await?
    }

    /// Move `table`'s months that ended by `cutoff_ms`.
    fn archive(&self, table: &Table, cutoff_ms: i64, runtime: &Handle) -> DbResult<()> {
        let (name, time, unit) = (table.name, table.time, table.per_second);
        let cutoff = cutoff_ms / 1000 * unit;
        let mut from = i64::MIN;
        loop {
            // The oldest month with rows to move: its name, start and end.
            let month = self.reader.read(|c| {
                c.query_row(
                    &format!(
                        "SELECT strftime('%Y-%m', s, 'unixepoch'),
                             unixepoch(s, 'unixepoch', 'start of month') * {unit},
                             unixepoch(s, 'unixepoch', 'start of month', '+1 month') * {unit}
                         FROM (SELECT {time} / {unit} AS s FROM {name}
                               WHERE {time} >= ? AND {time} < ? AND {removable}
                               ORDER BY {time} LIMIT 1)",
                        removable = table.removable
                    ),
                    [from, cutoff],
                    |r| Ok((r.get::<_, String>(0)?, r.get(1)?, r.get(2)?)),
                )
                .map(Some)
                .or_else(|e| match e {
                    rusqlite::Error::QueryReturnedNoRows => Ok(None),
                    e => Err(e),
                })
            })?;
            let Some((month, start, end)) = month else {
                return Ok(());
            };
            if end > cutoff {
                return Ok(());
            }
            let path = self.dir.join(name).join(format!("{month}.parquet"));
            if !path.try_exists()? {
                let rows = self.write_month(table, start, end, &path)?;
                tracing::info!(file = %path.display(), rows, "telemetry archived");
            }
            let left = self.remove(table, start, end, &path, runtime)?;
            if left > 0 {
                tracing::error!(file = %path.display(), left,
                    "rows of an archived month that aren't in its file: kept in SQLite");
            }
            from = end;
        }
    }

    /// Write the table's rows from `start` to `end` as the file at `path`.
    fn write_month(&self, table: &Table, start: i64, end: i64, path: &Path) -> DbResult<usize> {
        let mut writer = Writer::create(path, table.schema(), table.batch)?;
        let texts = table.text.len();
        let columns = table.columns();
        // One statement, so one moment of the table.
        self.reader.read(|c| {
            let mut statement = c.prepare(&format!(
                "SELECT {} FROM {} WHERE {time} >= ? AND {time} < ? ORDER BY {}",
                columns.join(", "),
                table.name,
                table.order,
                time = table.time
            ))?;
            let mut rows = statement.query([start, end])?;
            while let Some(row) = rows.next()? {
                let row = (0..columns.len())
                    .map(|i| {
                        Ok(if i < texts {
                            Value::Text(row.get(i)?)
                        } else {
                            Value::Int(row.get(i)?)
                        })
                    })
                    .collect::<rusqlite::Result<Row>>()?;
                if let Err(error) = writer.push(row) {
                    return Ok(Err(error));
                }
            }
            Ok(Ok(()))
        })??;
        Ok(writer.finish()?)
    }

    /// Remove from SQLite the rows read from the file at `path`, each only
    /// if it is the same in every column; how many of the month are left
    /// that should have gone.
    fn remove(
        &self,
        table: &Table,
        start: i64,
        end: i64,
        path: &Path,
        runtime: &Handle,
    ) -> DbResult<i64> {
        if schema_of(path)? != table.schema() {
            return Err(format!("{}: other columns than {}", path.display(), table.name).into());
        }
        let (name, removable) = (table.name, table.removable);
        let delete = format!(
            "DELETE FROM {name} WHERE {} = ? AND {removable}",
            table.columns().join(" = ? AND ")
        );
        for rows in read_file(path, table.batch, None)? {
            let rows = rows?;
            runtime.block_on(async {
                let mut tx = self.write_pool.begin().await?;
                for row in rows {
                    let mut query = sqlx::query(sqlx::AssertSqlSafe(delete.as_str()));
                    for value in row {
                        query = match value {
                            Value::Text(text) => query.bind(text),
                            Value::Int(n) => query.bind(n),
                        };
                    }
                    query.execute(&mut *tx).await?;
                }
                tx.commit().await
            })?;
        }
        self.reader.read(|c| {
            c.query_row(
                &format!(
                    "SELECT count(*) FROM {name}
                     WHERE {time} >= ? AND {time} < ? AND {removable}",
                    time = table.time
                ),
                [start, end],
                |r| r.get(0),
            )
        })
    }

    /// Take the rows of accounts deleted since the last pass out of every
    /// file. The note of each (`purge_files`) goes once every file has been
    /// gone through, so a crash only means going through them again.
    fn scrub(&self, runtime: &Handle) -> DbResult<()> {
        let deleted: Vec<String> = self.reader.read(|c| {
            c.prepare("SELECT user_id FROM purge_files WHERE kind = 'telemetry'")?
                .query_map([], |r| r.get(0))?
                .collect()
        })?;
        if deleted.is_empty() {
            return Ok(());
        }
        let gone = |value: &Value| matches!(value, Value::Text(id) if deleted.contains(id));
        for table in &TABLES {
            let dir = self.dir.join(table.name);
            if !dir.try_exists()? {
                continue;
            }
            for entry in std::fs::read_dir(dir)? {
                let path = entry?.path();
                if path.extension().is_none_or(|e| e != "parquet") {
                    continue;
                }
                let mut holds = false;
                for owners in read_file(&path, table.batch, Some(table.owner))? {
                    holds |= owners?.iter().flatten().any(gone);
                }
                if !holds {
                    continue;
                }
                let schema = schema_of(&path)?;
                let owner = schema.index_of(table.owner).map_err(other)?;
                let mut writer = Writer::create(&path, schema, table.batch)?;
                for rows in read_file(&path, table.batch, None)? {
                    for row in rows? {
                        if !gone(&row[owner]) {
                            writer.push(row)?;
                        }
                    }
                }
                writer.finish()?;
                tracing::info!(file = %path.display(), "deleted accounts taken out of an archive");
            }
        }
        runtime.block_on(async {
            for user_id in &deleted {
                sqlx::query("DELETE FROM purge_files WHERE kind = 'telemetry' AND user_id = ?")
                    .bind(user_id)
                    .execute(&self.write_pool)
                    .await?;
            }
            Ok(())
        })
    }
}

#[cfg(test)]
mod tests;
