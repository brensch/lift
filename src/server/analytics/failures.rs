//! What went wrong in people's apps: what they send, checked; how the admin
//! page is given it; and the owner told of what is new or spreading.

use std::collections::HashMap;
use std::time::Duration;

use super::*;
use crate::db::failures::{Alert, Day, Recent, Stat, What, DAY_MS, DIGEST, MORE, NEW};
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

/// Every version released, from changes/ (build.rs).
const RELEASED: &[&str] = include!(concat!(env!("OUT_DIR"), "/releases.rs"));

/// What an app calls the system it runs on.
pub(super) fn known_platform(platform: &str) -> bool {
    matches!(platform, "android" | "ios" | "linux" | "macos" | "windows")
}

fn released(version: &str) -> bool {
    RELEASED.contains(&version)
}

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

/// Whether no version released before `app_version` had it: what a version
/// is, is only what the app says.
fn is_new(what: &What, app_version: &str, versions: &HashMap<What, Vec<String>>) -> bool {
    !versions.get(what).is_some_and(|seen| {
        seen.iter()
            .any(|v| released(v) && version_below(v, app_version))
    })
}

/// `a` against `b`, the newer version first, and one never released (a build
/// of our own, or made up) after every one that was.
fn newer_first(a: &str, b: &str) -> std::cmp::Ordering {
    if released(a) != released(b) {
        released(b).cmp(&released(a))
    } else if version_below(b, a) {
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

/// New, and told at once: it has hit this many people. Fewer wait for the
/// day's digest.
const AT_ONCE: i64 = 3;
/// "Many more people": at least this many in a day, today or yesterday, and
/// this many times the most on any day before it (or that the owner was told
/// since).
const MANY: i64 = 5;
const TIMES_MORE: i64 = 3;

/// A day for these: a little less, so that each hour's look finds the
/// digest due at the hour it went the day before.
const A_DAY_MS: i64 = DAY_MS - 1_800_000;
/// Messages a day, at most four: one digest, and these told at once, the
/// last of them kept for what hits many more people.
const MESSAGES_AT_ONCE: usize = 3;
const PER_MESSAGE: usize = 5;

/// Every hour the owner is told of what newly fails and what suddenly fails
/// for many more people; every day what is old is forgotten.
pub fn watch(db: ServerDb) {
    tokio::spawn(async move {
        let mut wait = FIRST;
        let mut cleaned = 0;
        loop {
            tokio::time::sleep(wait).await;
            wait = EVERY;
            let now = now_ms();
            let today = now.div_euclid(DAY_MS);
            if cleaned != today {
                match db.forget_old_failures(now).await {
                    Ok(()) => cleaned = today,
                    Err(error) => tracing::error!(%error, "forgetting the app's old failures"),
                }
            }
            if discord::failures_heard() {
                if let Err(error) = tell(&db, now, discord::failures).await {
                    tracing::error!(%error, "looking through the app's failures; tried again later");
                }
            }
        }
    });
}

/// Tell the owner what they should hear now. What `say` couldn't deliver
/// isn't told, and comes again.
async fn tell<Said>(db: &ServerDb, now_ms: i64, say: impl Fn(String) -> Said) -> DbResult<()>
where
    Said: std::future::Future<Output = Result<(), String>>,
{
    let week = now_ms.div_euclid(DAY_MS) - 7;
    let recent = db.recent_failures(week).await?;
    let days = db.failure_days(week).await?;
    let told = db.failure_alerts().await?;
    for (alerts, text) in messages(&recent, &days, &told, now_ms) {
        match say(text).await {
            Ok(()) => db.record_failure_alerts(&alerts).await?,
            Err(error) => tracing::warn!(%error, "the owner not told of failures; again later"),
        }
    }
    Ok(())
}

/// The messages to send now, each with what it tells.
fn messages(
    recent: &[Recent],
    days: &[Day],
    told: &[Alert],
    now_ms: i64,
) -> Vec<(Vec<Alert>, String)> {
    let mut found = worth_telling(recent, days, told, now_ms);
    let sent = |digest: bool| {
        told.iter()
            .filter(|a| a.told_at_ms > now_ms - A_DAY_MS && (a.about == DIGEST) == digest)
            .map(|a| a.told_at_ms)
            .collect::<std::collections::BTreeSet<_>>()
            .len()
    };
    let mut out = Vec::new();

    // First those hitting many more people: the last message is theirs.
    let more = found.iter().any(|alert| alert.about == MORE);
    let room = MESSAGES_AT_ONCE - usize::from(!more);
    if sent(false) < room {
        let mut now: Vec<Alert> = found
            .extract_if(.., |a| a.about == MORE || a.people >= AT_ONCE)
            .collect();
        let rest = now.split_off(now.len().min(PER_MESSAGE));
        if !now.is_empty() {
            let (text, said) = discord::failures_text(&failing(&now, recent), false);
            now.truncate(said);
            out.push((now, text));
        }
        found.extend(rest);
    }

    // The day's one digest: everything else, and first what there was no
    // message left for.
    if sent(true) == 0 && !found.is_empty() {
        found.sort_by_key(most_first);
        let (text, said) = discord::failures_text(&failing(&found, recent), true);
        // Those past what it lists are said by number, which will do for
        // what hit one or two people; the others come again.
        let mut listed = 0..found.len();
        found.retain(|a| listed.next().is_some_and(|n| n < said) || a.people < AT_ONCE);
        for alert in &mut found {
            alert.about = DIGEST.to_string();
        }
        out.push((found, text));
    }
    out
}

/// For many more people first, and then by how many people it hit.
fn most_first(alert: &Alert) -> (bool, std::cmp::Reverse<i64>) {
    (alert.about != MORE, std::cmp::Reverse(alert.people))
}

/// What the owner hasn't heard of and should, [`most_first`].
fn worth_telling(recent: &[Recent], days: &[Day], told: &[Alert], now_ms: i64) -> Vec<Alert> {
    let today = now_ms.div_euclid(DAY_MS);
    let mut found: Vec<Alert> = recent
        .iter()
        .filter_map(|failure| {
            let what = &failure.what;
            let before = || told.iter().filter(|a| a.what == *what);
            // How many people it hit on `day`, if that is many more than on
            // any day before it, or than the owner was told since.
            let surge = |day: i64, since_ms: i64| {
                let of = |d: &&Day| d.what == *what;
                let hit = days.iter().filter(of).find(|d| d.epoch_day == day)?.people;
                let days_before = days.iter().filter(of).filter(|d| d.epoch_day < day);
                let told_since = before().filter(|a| a.told_at_ms > since_ms);
                let most = days_before
                    .map(|d| d.people)
                    .chain(told_since.map(|a| a.people))
                    .max()
                    .unwrap_or(0);
                (hit >= MANY && hit >= TIMES_MORE * most).then_some(hit)
            };
            // Yesterday too: it can come late in the day, or on one with no
            // message left.
            let more = || {
                surge(today, now_ms - DAY_MS).or_else(|| surge(today - 1, (today - 1) * DAY_MS - 1))
            };
            // Told of it in any version, older or newer, it isn't new; but
            // told when it had hit one or two, it is still to be heard of
            // when it hits more.
            let (about, people) = if before().next().is_none() {
                (NEW, failure.people)
            } else if let Some(people) = more() {
                (MORE, people)
            } else if failure.people >= AT_ONCE && before().all(|a| a.people < AT_ONCE) {
                (NEW, failure.people)
            } else {
                return None;
            };
            Some(Alert {
                what: what.clone(),
                about: about.to_string(),
                app_version: newest(&failure.app_versions),
                people,
                told_at_ms: now_ms,
            })
        })
        .collect();
    found.sort_by_key(most_first);
    found
}

fn newest(versions: &str) -> String {
    let newest = versions.split(',').min_by(|a, b| newer_first(a, b));
    newest.unwrap_or_default().to_string()
}

/// `alerts` as a message says them.
fn failing(alerts: &[Alert], recent: &[Recent]) -> Vec<Failing> {
    alerts
        .iter()
        .map(|alert| Failing {
            more: alert.about == MORE,
            what: format!("{}: {}", alert.what.tag, alert.what.message),
            kind: alert.what.kind.clone(),
            app_version: alert.app_version.clone(),
            platforms: recent
                .iter()
                .find(|r| r.what == alert.what)
                .map_or_else(String::new, |r| r.platforms.replace(',', ", ")),
            people: alert.people,
        })
        .collect()
}

#[cfg(test)]
mod tests;
