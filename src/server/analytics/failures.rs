//! What went wrong in people's apps: what they send, checked; how the admin
//! page is given it; and the owner told of what is new or spreading.

use std::collections::HashMap;
use std::time::Duration;

use super::*;
use crate::db::failures::{Alert, Day, Stat, What, DAY_MS, MORE, NEW};
use crate::db::DbResult;
use crate::discord::{self, Failing};
use crate::server::support::version_below;

/// Different failures in one upload; an app holds no more
/// (app/lib/services/failure_reporter.dart).
const MAX_PER_BATCH: usize = 50;
const MAX_TAG: usize = 32;
const MAX_NAME: usize = 80;
/// The longest log line kept, in characters; the app cuts there too.
const MAX_LOG: usize = 6_000;
const MAX_COUNT: i32 = 1_000_000;
/// The failures one person's apps may record: far more than an app that
/// isn't broken has. Past it they are dropped, as page views are.
static FAILURES: std::sync::LazyLock<crate::rate::Limiter> =
    std::sync::LazyLock::new(|| crate::rate::Limiter::new(300, Duration::from_secs(120)));

/// The failures shown on the admin page.
const MAX_SHOWN: usize = 1_000;

/// `value` with anything but letters, digits and `also` made a space.
fn words(value: &str, also: &[char], max_len: usize) -> String {
    let plain: String = value
        .chars()
        .take(max_len)
        .map(|c| {
            if c.is_ascii_alphanumeric() || also.contains(&c) {
                c
            } else {
                ' '
            }
        })
        .collect();
    plain.trim().to_string()
}

/// "services/quote_book.dart", or nothing.
fn source_file(value: &str) -> bool {
    value.len() <= MAX_NAME
        && value.strip_suffix(".dart").is_some_and(|name| {
            name.chars()
                .all(|c| c.is_ascii_alphanumeric() || matches!(c, '_' | '/'))
        })
}

/// Keeps the failures worth storing, each part bounded. What names a failure
/// is plain words, in which nothing can be a link or a mention; its log line
/// is kept as sent, for the admin page to show as text.
pub(super) fn sanitize(failures: Vec<AppFailure>, now_ms: i64) -> Vec<AppFailure> {
    failures
        .into_iter()
        .take(MAX_PER_BATCH)
        .filter(|f| {
            f.count > 0
                && f.last_at_ms <= now_ms + MAX_CLOCK_SKEW_MS
                && f.last_at_ms >= now_ms - MAX_VIEW_AGE_MS
        })
        .map(|f| {
            let ours = source_file(&f.file);
            AppFailure {
                tag: words(&f.tag, &['_', '-'], MAX_TAG),
                message: words(&f.message, &['_', '-', '.', ',', '\''], MAX_NAME),
                kind: words(&f.kind, &['_', '-', '.', ':'], MAX_NAME),
                line: if ours { f.line.max(0) } else { 0 },
                file: if ours { f.file } else { String::new() },
                expected: f.expected,
                count: f.count.min(MAX_COUNT),
                first_at_ms: f.first_at_ms.clamp(now_ms - MAX_VIEW_AGE_MS, f.last_at_ms),
                last_at_ms: f.last_at_ms,
                log: f
                    .log
                    .chars()
                    .filter(|c| !c.is_control() || matches!(c, '\n' | '\t'))
                    .take(MAX_LOG)
                    .collect(),
            }
        })
        .filter(|f| !f.tag.is_empty() && !f.message.is_empty())
        .collect()
}

/// As many of `failures` as `user_id` may still record.
pub(super) fn allowed(user_id: &str, mut failures: Vec<AppFailure>) -> Vec<AppFailure> {
    let allowed = FAILURES.up_to(user_id, failures.len());
    if allowed < failures.len() {
        tracing::warn!(%user_id, "more failures than any app has: dropped");
        failures.truncate(allowed);
    }
    failures
}

/// Whether no version before `app_version` had it.
fn is_new(what: &What, app_version: &str, versions: &HashMap<What, Vec<String>>) -> bool {
    !versions
        .get(what)
        .is_some_and(|seen| seen.iter().any(|v| version_below(v, app_version)))
}

/// `a` against `b`, the newer version first.
fn newer_first(a: &str, b: &str) -> std::cmp::Ordering {
    if version_below(b, a) {
        std::cmp::Ordering::Less
    } else if version_below(a, b) {
        std::cmp::Ordering::Greater
    } else {
        a.cmp(b)
    }
}

/// The admin page's rows: the newest version first, and in each the most
/// people first.
pub(super) fn failure_stats(
    mut stats: Vec<Stat>,
    versions: &HashMap<What, Vec<String>>,
) -> Vec<FailureStat> {
    stats.sort_by(|a, b| {
        newer_first(&a.app_version, &b.app_version)
            .then(b.people.cmp(&a.people))
            .then(b.last_at_ms.cmp(&a.last_at_ms))
    });
    stats
        .into_iter()
        .take(MAX_SHOWN)
        .map(|s| FailureStat {
            is_new: is_new(&s.what, &s.app_version, versions),
            app_version: s.app_version,
            tag: s.what.tag,
            message: s.what.message,
            kind: s.what.kind,
            file: s.what.file,
            line: s.line as i32,
            expected: s.expected,
            platforms: s.platforms.split(',').map(str::to_string).collect(),
            people: s.people,
            count: s.count,
            first_at_ms: s.first_at_ms,
            last_at_ms: s.last_at_ms,
        })
        .collect()
}

// ── Telling the owner ──

const EVERY: Duration = Duration::from_secs(3600);
/// The first look after a start: a deploy starts the server again, and days
/// of many deploys would otherwise never get to one.
const FIRST: Duration = Duration::from_secs(300);

/// Messages in 24 hours, whatever happens, and the failures in each. What
/// there was no room for is told when there is.
const MAX_MESSAGES: usize = 4;
const MAX_PER_MESSAGE: usize = 5;

/// "Many more people": at least this many in a day, and this many times the
/// most on any day of the week before (or since the owner was last told).
const MANY: i64 = 5;
const TIMES_MORE: i64 = 3;

/// Every hour: what is old forgotten, and the owner told of what newly fails
/// and what suddenly fails for many more people.
pub fn watch(db: ServerDb) {
    tokio::spawn(async move {
        let mut wait = FIRST;
        loop {
            tokio::time::sleep(wait).await;
            wait = EVERY;
            if let Err(error) = pass(&db, now_ms()).await {
                tracing::error!(%error, "looking through the app's failures; tried again later");
            }
        }
    });
}

async fn pass(db: &ServerDb, now_ms: i64) -> DbResult<()> {
    db.forget_old_failures(now_ms).await?;
    if discord::failures_heard() {
        let (failing, last) = tell(db, now_ms).await?;
        if !failing.is_empty() {
            discord::failures(&failing, last);
        }
    }
    Ok(())
}

/// What to tell the owner now, noted as told; and whether it is the last
/// they are told for a while.
async fn tell(db: &ServerDb, now_ms: i64) -> DbResult<(Vec<Failing>, bool)> {
    let told = db.failure_alerts().await?;
    let mut messages: Vec<i64> = told
        .iter()
        .map(|a| a.told_at_ms)
        .filter(|at| *at > now_ms - DAY_MS)
        .collect();
    messages.sort_unstable();
    messages.dedup();
    if messages.len() >= MAX_MESSAGES {
        return Ok((Vec::new(), true));
    }
    let today = now_ms.div_euclid(DAY_MS);
    // Yesterday's too: what came in just before midnight.
    let recent = db.failure_stats(today - 1).await?;
    let days = db.failure_days(today - 7).await?;
    let versions = db.failure_versions().await?;
    let found = worth_telling(&recent, &days, &versions, &told, now_ms);
    let alerts: Vec<Alert> = found.iter().map(|(alert, _)| alert.clone()).collect();
    if !alerts.is_empty() {
        db.record_failure_alerts(&alerts).await?;
    }
    Ok((
        found.into_iter().map(|(_, failing)| failing).collect(),
        messages.len() + 1 == MAX_MESSAGES,
    ))
}

/// The failures the owner should hear of and hasn't, those that hit the most
/// people first, as many as one message holds.
fn worth_telling(
    recent: &[Stat],
    days: &[Day],
    versions: &HashMap<What, Vec<String>>,
    told: &[Alert],
    now_ms: i64,
) -> Vec<(Alert, Failing)> {
    let today = now_ms.div_euclid(DAY_MS);
    let mut found: Vec<(Alert, Failing)> = Vec::new();
    let mut stats: Vec<&Stat> = recent.iter().filter(|s| !s.expected).collect();
    // One failure once, in its newest version and on the line most hit.
    stats.sort_by(|a, b| newer_first(&a.app_version, &b.app_version).then(b.people.cmp(&a.people)));
    for stat in stats {
        if found.iter().any(|(alert, _)| alert.what == stat.what) {
            continue;
        }
        let new = is_new(&stat.what, &stat.app_version, versions)
            && !told.iter().any(|a| {
                a.about == NEW && a.what == stat.what && a.app_version == stat.app_version
            });
        let of_day = |day: &Day| day.what == stat.what && day.epoch_day == today;
        let people_today = days.iter().find(|d| of_day(d)).map_or(0, |d| d.people);
        let most_before = days
            .iter()
            .filter(|d| d.what == stat.what && d.epoch_day < today)
            .map(|d| d.people)
            .chain(
                told.iter()
                    .filter(|a| a.what == stat.what && a.told_at_ms > now_ms - DAY_MS)
                    .map(|a| a.people),
            )
            .max()
            .unwrap_or(0);
        let more = people_today >= MANY && people_today >= TIMES_MORE * most_before;
        if !new && !more {
            continue;
        }
        let people = if new { stat.people } else { people_today };
        found.push((
            Alert {
                what: stat.what.clone(),
                about: if new { NEW } else { MORE }.to_string(),
                app_version: stat.app_version.clone(),
                people,
                told_at_ms: now_ms,
            },
            Failing {
                more: !new,
                what: format!("{}: {}", stat.what.tag, stat.what.message),
                kind: stat.what.kind.clone(),
                app_version: stat.app_version.clone(),
                platforms: stat.platforms.replace(',', ", "),
                people,
            },
        ));
    }
    found.sort_by_key(|(alert, _)| std::cmp::Reverse(alert.people));
    found.truncate(MAX_PER_MESSAGE);
    found
}

#[cfg(test)]
mod tests;
