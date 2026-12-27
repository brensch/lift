//! The owner's Discord channels, through webhooks: bug reports from the app
//! and what newly fails in it in one (`DISCORD_BUGS_WEBHOOK`), and in the other new sign-ups and
//! finished workouts (`DISCORD_STATS_WEBHOOK`). Either unset, its messages
//! aren't sent. Each goes in its own task: nothing waits on Discord, and a
//! message it refuses is logged and dropped (a bug report is kept in the
//! database whatever happens to its message).

use std::collections::BTreeSet;
use std::sync::{Arc, OnceLock};

use schlift_core::events::{Event, Fact};
use url::Url;

use crate::db::ServerDb;
use crate::mcp::cimd::Https;

struct Channels {
    bugs: Option<Url>,
    stats: Option<Url>,
    https: Https,
}

static CHANNELS: OnceLock<Arc<Channels>> = OnceLock::new();

/// Read the webhooks from the environment, once, at startup.
pub fn init() {
    let hook = |name: &str| match std::env::var(name) {
        Ok(value) if !value.trim().is_empty() => match Url::parse(value.trim()) {
            Ok(url) if url.scheme() == "https" => Some(url),
            _ => {
                tracing::warn!(%name, "not an https URL: its messages won't be sent");
                None
            }
        },
        _ => None,
    };
    let channels = Channels {
        bugs: hook("DISCORD_BUGS_WEBHOOK"),
        stats: hook("DISCORD_STATS_WEBHOOK"),
        https: Https::new(),
    };
    tracing::info!(
        bugs = channels.bugs.is_some(),
        stats = channels.stats.is_some(),
        "discord webhooks"
    );
    let _ = CHANNELS.set(Arc::new(channels));
}

/// The message body Discord takes: the text, and no one pinged by anything
/// in it (a name like "@everyone" stays words).
fn message_json(content: &str) -> serde_json::Value {
    serde_json::json!({ "content": content, "allowed_mentions": { "parse": [] } })
}

/// Words someone typed, shown as typed: Discord's formatting characters
/// escaped.
fn plain(text: &str) -> String {
    let mut out = String::with_capacity(text.len());
    for c in text.chars() {
        if matches!(
            c,
            '\\' | '*' | '_' | '~' | '`' | '|' | '>' | '#' | '[' | ']'
        ) {
            out.push('\\');
        }
        out.push(c);
    }
    out
}

fn send(pick: fn(&Channels) -> Option<&Url>, content_type: String, body: Vec<u8>) {
    let Some(channels) = CHANNELS.get().cloned() else {
        return;
    };
    if pick(&channels).is_none() {
        return;
    }
    tokio::spawn(async move {
        let Some(url) = pick(&channels) else { return };
        if let Err(error) = channels.https.post(url, &content_type, body).await {
            tracing::warn!(%error, "discord message not sent");
        }
    });
}

fn say(pick: fn(&Channels) -> Option<&Url>, content: String) {
    send(
        pick,
        "application/json".into(),
        message_json(&content).to_string().into_bytes(),
    );
}

fn stats_channel(c: &Channels) -> Option<&Url> {
    c.stats.as_ref()
}

fn bugs_channel(c: &Channels) -> Option<&Url> {
    c.bugs.as_ref()
}

fn enabled(pick: fn(&Channels) -> Option<&Url>) -> bool {
    CHANNELS.get().is_some_and(|c| pick(c).is_some())
}

/// Someone signed up.
pub fn new_user(db: &ServerDb, username: &str) {
    if !enabled(stats_channel) {
        return;
    }
    let (db, username) = (db.clone(), username.to_string());
    tokio::spawn(async move {
        let total = db.count_users().await.unwrap_or(0);
        say(
            stats_channel,
            format!(
                "🆕 **{}** signed up. That's {total} people.",
                plain(&username)
            ),
        );
    });
}

/// A bug report, its log attached as a file.
pub struct Report {
    pub id: i64,
    pub username: String,
    pub title: String,
    pub body: String,
    pub app_version: String,
    pub platform: String,
    pub logs: String,
    /// A photo came with it: kept on the server, not sent here.
    pub photo: bool,
}

pub fn bug_report(report: Report) {
    if !enabled(bugs_channel) {
        return;
    }
    let content = report_text(&report);
    let boundary = format!("schlift-{}", uuid::Uuid::new_v4().simple());
    let mut body = Vec::new();
    let mut part = |headers: &str, data: &[u8]| {
        body.extend_from_slice(format!("--{boundary}\r\n{headers}\r\n\r\n").as_bytes());
        body.extend_from_slice(data);
        body.extend_from_slice(b"\r\n");
    };
    part(
        "Content-Disposition: form-data; name=\"payload_json\"\r\nContent-Type: application/json",
        message_json(&content).to_string().as_bytes(),
    );
    part(
        &format!(
            "Content-Disposition: form-data; name=\"files[0]\"; filename=\"bug-{}-logs.txt\"\r\nContent-Type: text/plain; charset=utf-8",
            report.id
        ),
        report.logs.as_bytes(),
    );
    body.extend_from_slice(format!("--{boundary}--\r\n").as_bytes());
    send(
        bugs_channel,
        format!("multipart/form-data; boundary={boundary}"),
        body,
    );
}

/// Someone suggested a motivational quote.
pub fn quote_suggested(username: &str, text: &str) {
    if enabled(bugs_channel) {
        say(
            bugs_channel,
            format!("💬 **{}** suggests: {}", plain(username), plain(text)),
        );
    }
}

/// Whether anyone hears [`failures`].
pub fn failures_heard() -> bool {
    enabled(bugs_channel)
}

/// Something failing in the app, worth telling the owner: what it is and how
/// many people it hits, never whose it is or what the log says.
#[derive(Clone, Debug, PartialEq)]
pub struct Failing {
    /// Failing for many more people than before, rather than new in this
    /// version.
    pub more: bool,
    /// "Notification: scheduleTimer failed"
    pub what: String,
    pub kind: String,
    pub app_version: String,
    pub platforms: String,
    pub people: i64,
}

/// [`Failing`], in one message; `last` when no other will come for a day.
pub fn failures(failing: &[Failing], last: bool) {
    say(bugs_channel, failures_text(failing, last));
}

fn failures_text(failing: &[Failing], last: bool) -> String {
    // Between backticks nothing is formatted, linked or a mention.
    let code = |text: &str| format!("`{}`", text.replace(['`', '\n'], " "));
    let mut lines: Vec<String> = failing
        .iter()
        .map(|f| {
            let when = if f.more { "today" } else { "so far" };
            let people = if f.people == 1 { "person" } else { "people" };
            let kind = if f.kind.is_empty() {
                String::new()
            } else {
                format!(" {}", code(&f.kind))
            };
            format!(
                "{} {}{kind}: {} {people} {when}, on {} {}",
                if f.more {
                    "📈 **Failing for many more people**"
                } else {
                    "⚠️ **New failure**"
                },
                code(&f.what),
                f.people,
                code(&f.platforms),
                code(&f.app_version),
            )
        })
        .collect();
    lines.push("The log lines are on the stats page.".into());
    if last {
        lines.push("Nothing more about failures for a day, so look there.".into());
    }
    lines.join("\n")
}

fn report_text(report: &Report) -> String {
    let mut text = format!(
        "🐛 **{}** — from **{}**",
        plain(&report.title),
        plain(&report.username)
    );
    if !report.app_version.is_empty() || !report.platform.is_empty() {
        text.push_str(&format!(
            " ({} {})",
            plain(&report.platform),
            plain(&report.app_version)
        ));
    }
    if !report.body.trim().is_empty() {
        for line in report.body.trim().lines() {
            text.push_str(&format!("\n> {}", plain(line)));
        }
    }
    text.push_str(&format!(
        "\nReport #{}; the app's last 5 minutes attached.",
        report.id
    ));
    if report.photo {
        text.push_str(" It has a photo, on the server.");
    }
    text
}

/// A device's new events (each once): any that ends a workout is told,
/// with the workout's numbers and the person's.
pub fn events_taken(db: &ServerDb, user_id: &str, events: &[Event]) {
    if !enabled(stats_channel) {
        return;
    }
    for event in events {
        let Fact::WorkoutEnded(ended) = &event.fact else {
            continue;
        };
        let (db, user_id, workout_id) = (db.clone(), user_id.to_string(), ended.workout_id.clone());
        tokio::spawn(async move {
            let name = match db.get_user(&user_id).await {
                Ok(Some(user)) => user.name,
                _ => return,
            };
            let lines = db
                .read_account(&user_id, move |account| workout_lines(account, &workout_id))
                .await;
            match lines {
                Ok(Some(lines)) => say(
                    stats_channel,
                    format!("🏋️ **{}** finished {lines}", plain(&name)),
                ),
                Ok(None) => {}
                Err(error) => tracing::warn!(%error, "reading a finished workout for discord"),
            }
        });
    }
}

/// What the channel is told of a finished workout, from the account it is
/// in; None when the account has no such workout ended.
fn workout_lines(account: &schlift_core::account::Account, workout_id: &str) -> Option<String> {
    let record = account.workout(workout_id)?;
    let workout = &record.workout;
    if workout.ended_at_ms == 0 {
        return None;
    }
    let warmups: BTreeSet<&str> = record
        .proposed_sets
        .iter()
        .filter(|p| p.warmup)
        .map(|p| p.id.as_str())
        .collect();
    let working: Vec<_> = record
        .completed_sets
        .iter()
        .filter(|c| !warmups.contains(c.proposed_set_id.as_str()))
        .collect();
    let exercises: BTreeSet<&str> = record
        .proposed_sets
        .iter()
        .filter(|p| working.iter().any(|c| c.proposed_set_id == p.id))
        .map(|p| p.exercise.as_str())
        .collect();
    let off: BTreeSet<&str> = record
        .proposed_sets
        .iter()
        .filter(|p| p.off_measure)
        .map(|p| p.id.as_str())
        .collect();
    let volume_lb: f64 = working
        .iter()
        .filter(|c| !off.contains(c.proposed_set_id.as_str()))
        .map(|c| f64::from(c.actual_weight) * f64::from(c.actual_reps))
        .sum();
    let minutes = (workout.ended_at_ms - workout.started_at_ms).max(0) / 60_000;
    let finished = account
        .workouts
        .iter()
        .filter(|w| w.workout.ended_at_ms != 0)
        .count();
    let name = if workout.name.trim().is_empty() {
        "a workout".to_string()
    } else {
        format!("**{}**", plain(&workout.name))
    };
    Some(format!(
        "{name}: {minutes} min, {} working sets over {} lifts, {} lb moved. Workout #{finished} for them.",
        working.len(),
        exercises.len(),
        volume_lb.round() as i64,
    ))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn typed_words_stay_words() {
        assert_eq!(
            plain("*bold* _x_ @everyone"),
            "\\*bold\\* \\_x\\_ @everyone"
        );
        let json = message_json("@everyone hi");
        assert_eq!(json["allowed_mentions"]["parse"], serde_json::json!([]));
    }

    #[test]
    fn a_report_reads_as_sent() {
        let text = report_text(&Report {
            id: 7,
            username: "ann".into(),
            title: "Timer stuck".into(),
            body: "It stopped.\nThen it went.".into(),
            app_version: "1.0.0".into(),
            platform: "android".into(),
            logs: String::new(),
            photo: true,
        });
        assert_eq!(
            text,
            "🐛 **Timer stuck** — from **ann** (android 1.0.0)\n> It stopped.\n> Then it went.\nReport #7; the app's last 5 minutes attached. It has a photo, on the server."
        );
    }

    #[test]
    fn a_failure_is_told_without_anything_it_could_do() {
        let failing = Failing {
            more: false,
            what: "Notification: scheduleTimer failed".into(),
            kind: "PlatformException:invalid_sound".into(),
            app_version: "26.52.1".into(),
            platforms: "android".into(),
            people: 3,
        };
        assert_eq!(
            failures_text(std::slice::from_ref(&failing), false),
            "⚠️ **New failure** `Notification: scheduleTimer failed` `PlatformException:invalid_sound`: \
             3 people so far, on `android` `26.52.1`\nThe log lines are on the stats page."
        );
        let hostile = Failing {
            more: true,
            what: "` @everyone [x](https://x.test)\n# hi".into(),
            people: 1,
            ..failing
        };
        let text = failures_text(&[hostile], true);
        assert!(text.starts_with(
            "📈 **Failing for many more people** `  @everyone [x](https://x.test) # hi` "
        ));
        assert!(text.ends_with("so look there."));
    }
}
