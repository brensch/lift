use super::*;
use crate::db::bug_reports::BugReport;
use crate::db::ServerDb;
use crate::time::now_unix;

const DAY: i64 = 86_400_000;

struct Rig {
    db: ServerDb,
    archive: Arc<Archive>,
}

impl Rig {
    /// A server with ann and bob, whose telemetry is from 20 months ago to
    /// today; bob hasn't been seen for 15.
    async fn new() -> Self {
        let dir = std::env::temp_dir().join(format!("lift-archive-{}", uuid::Uuid::new_v4()));
        let db = ServerDb::new_in_dir(&dir).await.unwrap();
        let archive = Archive::new(&dir, db.reader.clone(), db.write_pool.clone());
        let rig = Self { db, archive };
        for user in ["ann", "bob"] {
            rig.db.create_user_with_id(user, user).await.unwrap();
        }
        for day in 0..600 {
            rig.view("ann", day).await;
            if day > 450 {
                rig.view("bob", day).await;
            }
            rig.attempt(&format!("login-{day}"), day).await;
        }
        rig.attempt("ann", 599).await;
        rig.attempt("bob", 598).await;
        for (user, day) in [("ann", 591), ("bob", 590), ("bob", 588), ("ann", 3)] {
            let at = now_ms() - day * DAY;
            rig.run(&format!(
                "INSERT INTO tool_calls (user_id, client_name, tool, outcome, for_friend,
                     duration_ms, answer_bytes, called_at_ms)
                 VALUES ('{user}', 'Claude', 'get_history', 'answered', 0, 12, 3400, {at})"
            ))
            .await;
        }
        for (user, day) in [("ann", 590), ("bob", 589), ("ann", 2)] {
            let report = BugReport {
                user_id: user,
                title: "Timer \"stuck\"",
                body: "It’s at 0:12\n🏋",
                logs: &"a log line\n".repeat(1_000),
                app_version: "1.0.0",
                platform: "ios",
                photo: b"",
            };
            let id = rig.db.record_bug_report(&report).await.unwrap().unwrap();
            let at = now_ms() - day * DAY;
            rig.run(&format!(
                "UPDATE bug_reports SET created_at_ms = {at} WHERE id = {id}"
            ))
            .await;
        }
        rig
    }

    async fn run(&self, sql: &str) {
        sqlx::raw_sql(sqlx::AssertSqlSafe(sql))
            .execute(&self.db.write_pool)
            .await
            .unwrap();
    }

    async fn view(&self, user: &str, days_ago: i64) {
        let at = now_ms() - days_ago * DAY;
        self.run(&format!(
            "INSERT INTO page_views VALUES
             ('{user}', 's{}', {days_ago}, '/settings', {at}, {days_ago}, 'ios', '1.0.0')",
            days_ago / 7
        ))
        .await;
    }

    async fn attempt(&self, id: &str, days_ago: i64) {
        let at = now_unix() - days_ago * 86_400;
        self.run(&format!(
            "INSERT INTO auth_attempts VALUES
             ('{id}', 'login', {at}, {at}, 'rejected', 'expired', 'ios', '1.0.0')"
        ))
        .await;
    }

    async fn pass(&self) -> DbResult<()> {
        self.archive.clone().pass(now_ms()).await
    }

    /// The table's rows in SQLite, in its order.
    fn held(&self, table: &Table) -> Vec<Row> {
        let sql = format!(
            "SELECT {} FROM {} ORDER BY {}",
            table.columns().join(", "),
            table.name,
            table.order
        );
        let texts = table.text.len();
        let row = |r: &rusqlite::Row| {
            (0..table.columns().len())
                .map(|i| {
                    Ok(if i < texts {
                        Value::Text(r.get(i)?)
                    } else {
                        Value::Int(r.get(i)?)
                    })
                })
                .collect()
        };
        self.db
            .reader
            .read(|c| c.prepare(&sql)?.query_map([], row)?.collect())
            .unwrap()
    }

    fn files(&self, table: &Table) -> Vec<PathBuf> {
        let Ok(dir) = std::fs::read_dir(self.archive.dir.join(table.name)) else {
            return Vec::new();
        };
        let mut files: Vec<PathBuf> = dir.map(|e| e.unwrap().path()).collect();
        files.sort();
        files
    }

    fn archived(&self, table: &Table) -> Vec<Row> {
        self.files(table)
            .iter()
            .flat_map(|path| read_file(path, 100, None).unwrap())
            .flat_map(|rows| rows.unwrap())
            .collect()
    }

    fn bytes(&self, table: &Table) -> Vec<Vec<u8>> {
        let files = self.files(table);
        files.iter().map(|f| std::fs::read(f).unwrap()).collect()
    }
}

fn sorted(mut rows: Vec<Row>) -> Vec<String> {
    let mut said: Vec<String> = rows.drain(..).map(|r| format!("{r:?}")).collect();
    said.sort();
    said
}

/// Both together: every row once, but for those kept in both.
fn all(rig: &Rig, table: &Table) -> Vec<String> {
    let mut rows = rig.held(table);
    rows.extend(rig.archived(table));
    let mut said = sorted(rows);
    said.dedup();
    said
}

fn is_of(row: &Row, user: &str) -> bool {
    row.contains(&Value::Text(user.into()))
}

#[tokio::test]
async fn old_months_move_to_files_and_nothing_is_lost_or_doubled() {
    let rig = Rig::new().await;
    let before: Vec<Vec<Row>> = TABLES.iter().map(|t| rig.held(t)).collect();
    rig.pass().await.unwrap();
    let mut files = Vec::new();
    for (table, before) in TABLES.iter().zip(before) {
        let before = sorted(before);
        let (held, archived) = (rig.held(table), rig.archived(table));
        assert!(!archived.is_empty() && !held.is_empty(), "{}", table.name);
        assert_eq!(all(&rig, table), before, "{}", table.name);
        // Only bob's latest view is in both.
        let both = usize::from(table.name == "page_views");
        assert_eq!(held.len() + archived.len(), before.len() + both);
        files.push(rig.bytes(table));
    }
    // Again: nothing moves and no file is touched.
    rig.pass().await.unwrap();
    for (table, files) in TABLES.iter().zip(files) {
        assert_eq!(rig.bytes(table), files);
    }
    // Bob is back, so what was his latest view goes; the file had it.
    let views = &TABLES[0];
    let (whole, files) = (all(&rig, views), rig.bytes(views));
    rig.view("bob", 0).await;
    rig.pass().await.unwrap();
    assert_eq!(all(&rig, views).len(), whole.len() + 1);
    assert_eq!(rig.bytes(views), files);
    let bobs = rig.held(views);
    assert_eq!(bobs.iter().filter(|r| is_of(r, "bob")).count(), 1);
}

#[tokio::test]
async fn the_stats_page_reads_the_same_after() {
    let rig = Rig::new().await;
    let read = || async {
        let since = now_unix() / 86_400 * 86_400 - MAX_STATS_WINDOW_DAYS * 86_400;
        let people = rig.db.account_rows().await.unwrap();
        let seen: Vec<_> = people
            .iter()
            .map(|p| (p.last_seen_ms, p.platform.clone(), p.app_version.clone()))
            .collect();
        format!(
            "{:?} {:?} {:?} {:?} {:?} {seen:?}",
            rig.db.page_stats(since * 1000).await.unwrap(),
            rig.db.daily_stats(since * 1000).await.unwrap(),
            rig.db.user_activity(since * 1000).await.unwrap(),
            rig.db.active_users(since * 1000).await.unwrap(),
            rig.db.auth_attempt_stats(since).await.unwrap(),
        )
    };
    let before = read().await;
    rig.pass().await.unwrap();
    assert!(!rig.archived(&TABLES[0]).is_empty());
    assert_eq!(read().await, before);
}

/// Stopped while writing (half a file, under another name), or after a file
/// was placed with none or some of its rows removed.
#[tokio::test]
async fn a_pass_cut_short_is_carried_on() {
    let rig = Rig::new().await;
    let before: Vec<Vec<String>> = TABLES.iter().map(|t| sorted(rig.held(t))).collect();
    for table in &TABLES {
        let name = table.name;
        let (time, unit) = (table.time, table.per_second);
        let (month, start, end): (String, i64, i64) = rig
            .db
            .reader
            .read(|c| {
                c.query_row(
                    &format!(
                        "SELECT strftime('%Y-%m', s, 'unixepoch'),
                             unixepoch(s, 'unixepoch', 'start of month') * {unit},
                             unixepoch(s, 'unixepoch', 'start of month', '+1 month') * {unit}
                         FROM (SELECT min({time}) / {unit} AS s FROM {name})"
                    ),
                    [],
                    |r| Ok((r.get(0)?, r.get(1)?, r.get(2)?)),
                )
            })
            .unwrap();
        let dir = rig.archive.dir.join(name);
        let path = dir.join(format!("{month}.parquet"));
        rig.archive.write_month(table, start, end, &path).unwrap();
        let placed = std::fs::read(&path).unwrap();
        rig.run(&format!(
            "DELETE FROM {name} WHERE rowid IN
             (SELECT rowid FROM {name} WHERE {time} < {end} ORDER BY {time} LIMIT 1)"
        ))
        .await;
        // The month after was being written.
        std::fs::write(dir.join("half.unchecked"), b"PAR1 half").unwrap();
        std::fs::write(dir.join("half.parquet.tmp"), b"PAR1").unwrap();

        rig.pass().await.unwrap();
        assert_eq!(std::fs::read(&path).unwrap(), placed, "{name}");
        std::fs::remove_file(dir.join("half.unchecked")).unwrap();
        std::fs::remove_file(dir.join("half.parquet.tmp")).unwrap();
    }
    for (table, before) in TABLES.iter().zip(before) {
        assert_eq!(all(&rig, table), before, "{}", table.name);
        let mut archived = sorted(rig.archived(table));
        let rows = archived.len();
        archived.dedup();
        assert_eq!(archived.len(), rows, "{}: a row twice", table.name);
    }
}

/// A row leaves SQLite only if its file holds just that row.
#[tokio::test]
async fn what_a_file_does_not_hold_stays() {
    let rig = Rig::new().await;
    let attempts = &TABLES[1];
    rig.pass().await.unwrap();
    let files = rig.files(attempts);
    let held = rig.held(attempts).len();

    // One like an archived row, but for its outcome.
    let at = now_unix() - 590 * 86_400;
    rig.run(&format!(
        "INSERT INTO auth_attempts VALUES
         ('login-590', 'login', {at}, {at}, 'ok', 'expired', 'ios', '1.0.0')"
    ))
    .await;
    rig.pass().await.unwrap();
    assert_eq!(rig.held(attempts).len(), held + 1);

    // A file that can't be read: an error, and nothing removed.
    for file in &files {
        std::fs::write(file, b"not Parquet").unwrap();
    }
    assert!(rig.pass().await.is_err());
    assert_eq!(rig.held(attempts).len(), held + 1);
}

#[tokio::test]
async fn a_deleted_account_leaves_the_archives() {
    let rig = Rig::new().await;
    rig.pass().await.unwrap();
    let before: Vec<Vec<Row>> = TABLES.iter().map(|t| rig.archived(t)).collect();
    // One written as the account goes, its rows not yet removed.
    let late = rig.archive.dir.join("page_views/late.parquet");
    let views = &TABLES[0];
    rig.archive
        .write_month(views, now_ms() - 460 * DAY, now_ms(), &late)
        .unwrap();
    rig.db.delete_user_account_and_data("bob").await.unwrap();
    rig.pass().await.unwrap();
    let rows: Vec<Row> = read_file(&late, 100, None)
        .unwrap()
        .flat_map(|rows| rows.unwrap())
        .collect();
    assert!(!rows.is_empty() && !rows.iter().any(|r| is_of(r, "bob")));
    std::fs::remove_file(&late).unwrap();
    for (table, before) in TABLES.iter().zip(before) {
        let (bobs, others): (Vec<Row>, Vec<Row>) =
            before.into_iter().partition(|r| is_of(r, "bob"));
        assert!(!bobs.is_empty(), "{}", table.name);
        assert_eq!(rig.archived(table), others, "{}", table.name);
    }
    let notes: i64 =
        sqlx::query_scalar("SELECT count(*) FROM purge_files WHERE kind = 'telemetry'")
            .fetch_one(&rig.db.read_pool)
            .await
            .unwrap();
    assert_eq!(notes, 0);
}

/// A new column in a table is a new column here.
#[tokio::test]
async fn every_column_is_archived() {
    let rig = Rig::new().await;
    for table in &TABLES {
        let mut columns: Vec<String> =
            sqlx::query_scalar("SELECT name FROM pragma_table_info(?) ORDER BY name")
                .bind(table.name)
                .fetch_all(&rig.db.read_pool)
                .await
                .unwrap();
        columns.sort();
        let mut archived = table.columns();
        archived.sort_unstable();
        assert_eq!(columns, archived, "{}", table.name);
    }
}

#[tokio::test]
async fn a_sign_in_deletes_no_old_attempt() {
    let rig = Rig::new().await;
    let before = rig.held(&TABLES[1]).len();
    rig.db
        .start_auth_attempt("new", "login", "ios", "1.0.0")
        .await
        .unwrap();
    assert_eq!(rig.held(&TABLES[1]).len(), before + 1);
}
