//! The live stream: `GET /api/mcp` with `Accept: text/event-stream` and an
//! assistant's bearer token opens MCP's listening stream (Streamable HTTP),
//! and the person's account events come down it as they happen, the way a
//! session partner's phone hears them: each as the phone pushes it
//! (`Change::Live`), and once more when it is placed (`Change::Account`),
//! which this stream doesn't repeat.
//!
//! Each batch is one `notifications/message` (MCP logging), its `data` the
//! events as they are stored, slimmed of what only the planner reads. The
//! server folds nothing for it: the assistant folds the events itself, as
//! the guide's Live section says, or reads the account again with the tools.
//! Nothing is replayed: a stream starts at what happens next, and one that
//! fell behind is told so, once, and pointed at the tools.
//!
//! `?user=` follows one of the person's friends instead (checked as a
//! tool's `user` is, again with each token check, and ended at once by
//! `Change::AccessRemoved`); it carries their training, never the changes
//! or suggestions anyone else sent them, nor who else set their programme
//! or threw a workout away and why.
//!
//! What a stream costs is a broadcast receiver on the person's topic (the
//! one their phones' Sync streams share), a task, a small channel and the
//! hashes of the last few hundred ids it sent. It wakes only for the
//! person's own changes, a keepalive every 25 s and a token check every few
//! minutes. Each person has at most `PER_USER` open (a new one ends the
//! oldest), the server `MAX_STREAMS`; each lasts at most `MAX_LIFE`, and no
//! longer than its token, and the client reconnects with a fresh one.

use std::borrow::Cow;
use std::collections::{HashMap, HashSet, VecDeque};
use std::convert::Infallible;
use std::hash::{Hash, Hasher};
use std::sync::{Arc, Mutex};
use std::time::Duration;

use axum::http::{header, HeaderMap, HeaderValue, StatusCode};
use axum::response::sse::{Event as SseEvent, KeepAlive, Sse};
use axum::response::{IntoResponse, Response};
use futures_util::StreamExt;
use schlift_core::events::{Event, Fact};
use schlift_core::pb::LiftAnswer;
use serde_json::{json, Map, Value};
use tokio::sync::{broadcast, mpsc, watch, Notify};
use tokio::time::Instant;
use tokio_stream::wrappers::ReceiverStream;

use super::Mcp;
use crate::db::{Change, ServerDb, Topic};

/// Open streams, all told: past this a new one is refused (503).
pub const MAX_STREAMS: usize = 10_000;
/// Open streams per person: a new one past this ends their oldest.
pub const PER_USER: usize = 2;
/// A comment this often keeps proxies from timing the stream out, and is
/// how a client gone without closing is noticed (the write fails).
const KEEPALIVE: Duration = Duration::from_secs(25);
/// The longest a stream stays open: then the client reconnects.
const MAX_LIFE: Duration = Duration::from_secs(3600);
/// How often a stream checks its token is still good, besides when the
/// person signs out or revokes a grant (told at once). Short in tests.
const RECHECK: Duration = Duration::from_secs(if cfg!(test) { 1 } else { 300 });
/// The longest an event's JSON may be: past it, only its kind is sent.
pub const MAX_EVENT_BYTES: usize = 4096;
/// What is serialized of an event at most to find out: a bigger one (an
/// import, a program) is truncated without being written out whole.
const MAX_SERIALIZED: usize = 64 * 1024;
/// Events in one notification.
const EVENTS_PER_MESSAGE: usize = 20;
/// New events in one change past which they aren't sent, only counted: a
/// phone syncing a day offline, or an import.
const MAX_EVENTS_PER_CHANGE: usize = 100;
/// The ids a stream remembers having sent, so an event heard live and
/// again placed goes once.
const REMEMBERED: usize = 256;
/// The `retry` (ms) a client is told to wait before reconnecting.
const RETRY: Duration = Duration::from_secs(5);

/// The streams open, by person, and whether the server is stopping.
pub struct Streams {
    open: Mutex<Open>,
    stopping: watch::Sender<bool>,
}

#[derive(Default)]
struct Open {
    total: usize,
    next: u64,
    /// Each person's streams, oldest first: their number and how to end it.
    by_user: HashMap<String, VecDeque<(u64, Arc<Notify>)>>,
}

impl Default for Streams {
    fn default() -> Self {
        Self {
            open: Mutex::default(),
            stopping: watch::channel(false).0,
        }
    }
}

/// A stream's place among the open ones, given up when it ends.
struct Slot {
    streams: Arc<Streams>,
    user_id: String,
    id: u64,
    /// Told when a newer stream of the person's takes its place.
    ended: Arc<Notify>,
}

impl Streams {
    /// Ends every stream, and refuses new ones: the server is stopping.
    pub fn stop(&self) {
        let _ = self.stopping.send(true);
    }

    /// How many are open.
    #[cfg(test)]
    pub fn count(&self) -> usize {
        self.open.lock().unwrap_or_else(|e| e.into_inner()).total
    }

    /// A place for a new stream of the person's, ending their oldest if
    /// they have `PER_USER`; None when the server has `MAX_STREAMS` or is
    /// stopping.
    fn take(self: &Arc<Self>, user_id: &str) -> Option<Slot> {
        if *self.stopping.borrow() {
            return None;
        }
        let mut open = self.open.lock().unwrap_or_else(|e| e.into_inner());
        let mine = open.by_user.get(user_id).map_or(0, VecDeque::len);
        if mine < PER_USER && open.total >= MAX_STREAMS {
            return None;
        }
        open.next += 1;
        let id = open.next;
        let ended = Arc::new(Notify::new());
        let theirs = open.by_user.entry(user_id.to_string()).or_default();
        let mut gone = 0;
        while theirs.len() >= PER_USER {
            if let Some((_, oldest)) = theirs.pop_front() {
                // Kept for it if it isn't waiting just now.
                oldest.notify_one();
                gone += 1;
            }
        }
        theirs.push_back((id, ended.clone()));
        open.total = open.total + 1 - gone;
        Some(Slot {
            streams: self.clone(),
            user_id: user_id.to_string(),
            id,
            ended,
        })
    }
}

impl Drop for Slot {
    fn drop(&mut self) {
        let mut open = self.streams.open.lock().unwrap_or_else(|e| e.into_inner());
        let Some(theirs) = open.by_user.get_mut(&self.user_id) else {
            return;
        };
        // Not there when a newer one ended it (and counted it gone).
        let Some(at) = theirs.iter().position(|(id, _)| *id == self.id) else {
            return;
        };
        theirs.remove(at);
        if theirs.is_empty() {
            open.by_user.remove(&self.user_id);
        }
        open.total -= 1;
    }
}

/// Whether a GET asks for the stream: its Accept lists text/event-stream.
pub fn wants_stream(headers: &HeaderMap) -> bool {
    headers
        .get_all(header::ACCEPT)
        .iter()
        .filter_map(|v| v.to_str().ok())
        .any(|v| v.contains("text/event-stream"))
}

/// Opens a stream of `owner`'s account for the person (`user_id`),
/// signed in with `token` (checked already, as the access to `owner` is).
pub async fn open(mcp: &Mcp, user_id: String, owner: super::people::User, token: &str) -> Response {
    let expires_at = match mcp.db.assistant_token(token).await {
        Ok(Some((holder, expires_at))) if holder == user_id => expires_at,
        Ok(_) => return super::unauthorized(mcp),
        Err(error) => {
            tracing::error!(%error, "opening an assistant's live stream");
            return StatusCode::INTERNAL_SERVER_ERROR.into_response();
        }
    };
    let Some(slot) = mcp.live.take(&user_id) else {
        return (
            StatusCode::SERVICE_UNAVAILABLE,
            [(header::RETRY_AFTER, "60")],
            "Too many live streams are open; try again later.",
        )
            .into_response();
    };
    // Watching before the reply, so nothing after it is missed.
    let changes = mcp.db.watch(Topic::User(owner.id.clone()));
    let (tx, rx) = mpsc::channel::<SseEvent>(8);
    let left = Duration::from_secs(
        u64::try_from(expires_at - crate::time::now_unix()).unwrap_or_default(),
    );
    // What a programme or a discarded workout says of its author when the
    // person sent it: `person:<their name>` (the core's `author_from`).
    let author = match mcp.db.get_user(&user_id).await {
        Ok(user) => user.map(|u| format!("person:{}", u.name)),
        Err(error) => {
            tracing::error!(%error, "opening an assistant's live stream");
            return StatusCode::INTERNAL_SERVER_ERROR.into_response();
        }
    }
    .unwrap_or_default();
    let stream = Follow {
        db: mcp.db.clone(),
        token: token.to_string(),
        user_id,
        author,
        owner,
        until: Instant::now() + left.min(MAX_LIFE),
        sent: Recent::default(),
        tx,
    };
    let stopping = mcp.live.stopping.subscribe();
    tokio::spawn(stream.run(changes, slot, stopping));
    let mut response = Sse::new(ReceiverStream::new(rx).map(Ok::<_, Infallible>))
        .keep_alive(KeepAlive::new().interval(KEEPALIVE))
        .into_response();
    // Passed on as written: no proxy buffers or compresses it.
    let headers = response.headers_mut();
    headers.insert(
        header::CACHE_CONTROL,
        HeaderValue::from_static("no-cache, no-transform"),
    );
    headers.insert("x-accel-buffering", HeaderValue::from_static("no"));
    response
}

/// One open stream.
struct Follow {
    db: ServerDb,
    token: String,
    /// The person the assistant is for: whose slot it holds.
    user_id: String,
    /// The person as an author: `person:<name>`.
    author: String,
    /// Whose account it follows: the person's, or one of whose friends they are.
    owner: super::people::User,
    /// When it ends: `MAX_LIFE` after it opened, or its token's expiry.
    until: Instant,
    sent: Recent,
    tx: mpsc::Sender<SseEvent>,
}

impl Follow {
    async fn run(
        mut self,
        mut changes: broadcast::Receiver<Change>,
        slot: Slot,
        mut stopping: watch::Receiver<bool>,
    ) {
        let hello = SseEvent::default()
            .comment("schlift live: account events as they happen")
            .retry(RETRY);
        if self.tx.send(hello).await.is_err() {
            return;
        }
        let mut recheck = tokio::time::interval_at(Instant::now() + RECHECK, RECHECK);
        loop {
            let going = tokio::select! {
                () = slot.ended.notified() => false,
                () = async {
                    let _ = stopping.wait_for(|s| *s).await;
                } => false,
                () = tokio::time::sleep_until(self.until) => false,
                () = self.tx.closed() => false,
                _ = recheck.tick() => self.signed_in().await,
                change = changes.recv() => match change {
                    Ok(Change::Live(events) | Change::Account(events)) => self.send(&events).await,
                    Ok(Change::SignedOut) => self.signed_in().await,
                    // The owner stopped letting the person in: over now.
                    Ok(Change::AccessRemoved(editor)) => editor != self.user_id,
                    Ok(_) => true,
                    Err(broadcast::error::RecvError::Lagged(_)) => self.missed().await,
                    Err(broadcast::error::RecvError::Closed) => false,
                },
            };
            if !going {
                break;
            }
        }
        drop(slot);
    }

    /// Whether its token is still the person's and good, and the owner
    /// still has them as a friend. A failed check leaves it open: the next one
    /// decides.
    async fn signed_in(&self) -> bool {
        let token = match self.db.assistant_token(&self.token).await {
            Ok(Some((holder, _))) => holder == self.user_id,
            Ok(None) => false,
            Err(error) => {
                tracing::warn!(%error, "checking a live stream's token");
                true
            }
        };
        token
            && self
                .db
                .can_act_for(&self.user_id, &self.owner.id)
                .await
                .unwrap_or(true)
    }

    /// `event` as this stream may carry it, if at all. A friend's carries
    /// their training and their own words, and of what others sent them
    /// only what the person sent: someone else's change or answer
    /// to one is left out, and a programme set or workout thrown
    /// away from someone else's change comes without who or why.
    async fn for_this_stream<'a>(&self, event: &'a Event) -> Option<Cow<'a, Event>> {
        // One that only says the account counts by small muscles is nothing
        // they did.
        if matches!(&event.fact, Fact::MuscleGroupsOrdered(o) if o.ids.is_empty()) {
            return None;
        }
        if self.owner.me {
            return Some(Cow::Borrowed(event));
        }
        let from = format!("person:{}", self.user_id);
        let sent_by_them = match &event.fact {
            Fact::ChangeProposed(c) => c.from == from,
            Fact::ChangeAnswered(a) => {
                let id = a.change_id.clone();
                self.read_owner(move |account| {
                    account
                        .changes
                        .iter()
                        .any(|c| c.id == id && c.proposed.from == from)
                })
                .await
            }
            Fact::ProgramSet(set) if self.someone_elses(&set.author) => {
                let mut event = event.clone();
                if let Fact::ProgramSet(set) = &mut event.fact {
                    set.author.clear();
                    set.note.clear();
                }
                return Some(Cow::Owned(event));
            }
            Fact::WorkoutDiscarded(discarded) if self.someone_elses(&discarded.author) => {
                let mut event = event.clone();
                if let Fact::WorkoutDiscarded(discarded) = &mut event.fact {
                    discarded.author.clear();
                }
                return Some(Cow::Owned(event));
            }
            _ => true,
        };
        sent_by_them.then_some(Cow::Borrowed(event))
    }

    /// Whether an author is a third person: neither the owner (the app,
    /// their own assistants) nor the person this stream is for.
    fn someone_elses(&self, author: &str) -> bool {
        author
            .strip_prefix("person:")
            .is_some_and(|id| id != self.owner.id && author != self.author)
    }

    async fn read_owner(
        &self,
        read: impl FnOnce(&schlift_core::account::Account) -> bool + Send + 'static,
    ) -> bool {
        self.db
            .read_account(&self.owner.id, read)
            .await
            .unwrap_or(false)
    }

    /// The events it hasn't sent, in notifications; whether it's still open.
    async fn send(&mut self, events: &[Event]) -> bool {
        let mut new: Vec<Cow<Event>> = Vec::new();
        for event in events {
            if !self.sent.add(&event.id) {
                continue;
            }
            if let Some(event) = self.for_this_stream(event).await {
                new.push(event);
            }
        }
        if new.is_empty() {
            return true;
        }
        if new.len() > MAX_EVENTS_PER_CHANGE {
            let note = format!(
                "{} events arrived at once (a phone syncing after a while offline, or an import); \
                 they aren't listed. Read where things stand with get_history and get_profile.",
                new.len()
            );
            return self
                .notify("info", json!({ "events": [], "note": note }))
                .await;
        }
        for batch in new.chunks(EVENTS_PER_MESSAGE) {
            let events: Vec<Value> = batch.iter().map(|e| event_json(e)).collect();
            if !self.notify("info", json!({ "events": events })).await {
                return false;
            }
        }
        true
    }

    /// Told it fell behind: some events weren't sent.
    async fn missed(&mut self) -> bool {
        let note = "Some events were missed (this stream fell behind). Read where things stand \
                    again with get_history (the workout under way is first) and get_profile.";
        self.notify("warning", json!({ "missed": true, "note": note }))
            .await
    }

    async fn notify(&self, level: &str, mut data: Value) -> bool {
        // Whose account, as every tool's answer says.
        data["user"] = self.owner.json();
        let message = json!({
            "jsonrpc": "2.0",
            "method": "notifications/message",
            "params": { "level": level, "logger": "schlift.events", "data": data },
        });
        let event = SseEvent::default().data(message.to_string());
        self.tx.send(event).await.is_ok()
    }
}

/// The ids last sent, as hashes: a few KB, however long the stream.
#[derive(Default)]
struct Recent {
    order: VecDeque<u64>,
    held: HashSet<u64>,
}

impl Recent {
    /// Whether the id is new (and now remembered).
    fn add(&mut self, id: &str) -> bool {
        let mut hasher = std::hash::DefaultHasher::new();
        id.hash(&mut hasher);
        let hash = hasher.finish();
        if !self.held.insert(hash) {
            return false;
        }
        self.order.push_back(hash);
        if self.order.len() > REMEMBERED {
            if let Some(old) = self.order.pop_front() {
                self.held.remove(&old);
            }
        }
        true
    }
}

/// One event as the stream sends it: `{id, at_ms, kind, text?, fact}`, the
/// fact as stored less what only the planner reads; past
/// `MAX_EVENT_BYTES`, `truncated: true` instead of the fact.
pub fn event_json(event: &Event) -> Value {
    let kind = event.fact.name();
    let mut out = Map::new();
    out.insert("id".into(), json!(event.id));
    out.insert("at_ms".into(), json!(event.at_ms));
    out.insert("kind".into(), json!(kind));
    if let Some(text) = text(&event.fact) {
        out.insert("text".into(), json!(text));
    }
    // The fact's message as JSON (one member, named for the kind); a huge
    // one isn't written out only to be found too big.
    let message = event.fact.to_message();
    let fact = match (prost::Message::encoded_len(&message) <= MAX_SERIALIZED)
        .then(|| schlift_core::pb::ToJson::to_json(&message))
    {
        Some(Value::Object(whole)) => whole.into_iter().next().map(|(_, fact)| fact),
        _ => None,
    }
    .map(|mut fact| {
        slim(kind, &mut fact);
        fact
    })
    .filter(|fact| fact.to_string().len() <= MAX_EVENT_BYTES);
    match fact {
        Some(fact) => {
            out.insert("fact".into(), fact);
        }
        None => {
            out.insert("truncated".into(), json!(true));
        }
    }
    Value::Object(out)
}

/// What only the planner (or a chart) reads, left out: the rules a start
/// lays its sets out by, why each lift was planned as it was, added lifts'
/// definitions, the heart rate's readings.
fn slim(kind: &str, fact: &mut Value) {
    let Some(fact) = fact.as_object_mut() else {
        return;
    };
    match kind {
        "WorkoutStarted" | "ExercisesAdded" => {
            fact.remove("rules");
            fact.remove("definitions");
            if let Some(decisions) = fact.get_mut("decisions").and_then(Value::as_array_mut) {
                for decision in decisions.iter_mut().filter_map(Value::as_object_mut) {
                    decision.remove("reasons");
                }
            }
        }
        "HeartRateRecorded" => {
            fact.remove("gaps_ms");
            fact.remove("bpm_changes");
        }
        _ => {}
    }
}

/// Pounds, as people say them: `185`, `22.5`.
fn lb(weight: f32) -> String {
    let rounded = (weight * 10.0).round() / 10.0;
    if rounded == 0.0 {
        "bodyweight".into()
    } else {
        format!("{rounded} lb")
    }
}

fn reps_left(reps_left: i32) -> &'static str {
    match reps_left {
        1 => "0–1 reps left",
        2 => "2–4 reps left",
        3 => "5+ reps left",
        4 => "just right",
        _ => "not answered",
    }
}

/// Each lift's plan in a few words: `bench_press 3×5 @ 185 lb`.
fn plans(decisions: &[schlift_core::pb::ExerciseDecision]) -> String {
    decisions
        .iter()
        .map(|d| format!("{} {}×{} @ {}", d.exercise, d.sets, d.reps, lb(d.weight)))
        .collect::<Vec<_>>()
        .join(", ")
}

/// A line saying what the fact says, from the fact alone (nothing of the
/// account is read). Which lift a set is of isn't in its fact: the guide
/// says how to find it.
fn text(fact: &Fact) -> Option<String> {
    Some(match fact {
        Fact::WorkoutStarted(f) => format!("Workout started: {}. {}", f.name, plans(&f.decisions)),
        Fact::SetStarted(_) => "A set started (they're lifting)".into(),
        Fact::SetCompleted(f) => {
            format!("Set done: {} reps @ {}", f.actual_reps, lb(f.actual_weight))
        }
        Fact::SetEdited(f) => format!(
            "A done set corrected to {} reps @ {}",
            f.actual_reps,
            lb(f.actual_weight)
        ),
        Fact::SetUndone(_) => "A done set taken back".into(),
        Fact::RungAnswered(f) if f.jump_lb > 0.0 => {
            format!("Ramp: jump {} next", lb(f.jump_lb))
        }
        Fact::RungAnswered(f) => format!("Ramp rung felt: {}", reps_left(f.reps_left)),
        Fact::EffortAnswered(f) => format!("Effort: {}", reps_left(f.reps_left)),
        Fact::LiftAnswered(f) => format!(
            "{} went: {}",
            f.exercise,
            match LiftAnswer::try_from(f.answer) {
                Ok(LiftAnswer::Easy) => "easy",
                Ok(LiftAnswer::Hard) => "hard",
                _ => "perfect",
            }
        ),
        Fact::WarmupsSkipped(f) => format!("Warmups skipped: {}", f.exercise),
        Fact::ExercisesAdded(f) => format!("Lifts added: {}", plans(&f.decisions)),
        Fact::ExerciseAdjusted(f) => format!(
            "{} changed by hand: {} reps @ {}{}",
            f.exercise,
            f.target_reps,
            lb(f.working_weight),
            if f.sets > 0 {
                format!(", {} working sets", f.sets)
            } else {
                String::new()
            }
        ),
        Fact::ExerciseRemoved(f) => format!("Lift removed: {}", f.exercise),
        Fact::ExercisesReordered(f) => format!("Lifts reordered: {}", f.exercises.join(", ")),
        Fact::SessionSet(_) => "Training together with others".into(),
        Fact::WorkoutEnded(_) => "Workout ended".into(),
        Fact::PhaseStarted(f) if f.resume.is_some() => "A deload started now".into(),
        Fact::PhaseStarted(f) => format!("Phase started: {}", f.phase_id),
        Fact::WorkoutDiscarded(_) => "Workout discarded (as if it never happened)".into(),
        Fact::WorkoutEndMoved(_) => "A finished workout's end moved".into(),
        Fact::WorkoutNoted(f) if f.text.is_empty() => "A workout note removed".into(),
        Fact::WorkoutNoted(f) => {
            let text: String = f.text.chars().take(200).collect();
            format!("Note: {text}")
        }
        Fact::HeartRateRecorded(_) => "The workout's heart rate recorded".into(),
        Fact::ProgramSet(f) => {
            let mut text = String::from("Program set");
            if !f.author.is_empty() {
                text += &format!(" by {}", f.author);
            }
            if !f.note.is_empty() {
                text += &format!(": {}", f.note);
            }
            text
        }
        Fact::ExerciseEdited(f) if f.create => format!("An exercise added: {}", f.exercise),
        Fact::ExerciseEdited(f) => format!("An exercise changed: {}", f.exercise),
        Fact::OwnExerciseRemoved(f) => format!("An exercise removed: {}", f.exercise),
        Fact::MuscleGroupEdited(f) => format!("A muscle group changed: {}", f.id),
        Fact::MuscleGroupRemoved(f) => format!("A muscle group removed: {}", f.id),
        Fact::MuscleGroupsOrdered(_) => "The muscle groups reordered".into(),
        Fact::ProgramEdited(_) => "The program's workouts edited in the app".into(),
        // Who sent it, and what it says, is theirs: not on the stream.
        Fact::ChangeProposed(_) => "A change sent to them, waiting for their answer".into(),
        Fact::ChangeAnswered(f) if f.withdrawn => "A change sent to them withdrawn".into(),
        Fact::ChangeAnswered(f) => format!(
            "A change sent to them {}",
            if f.accepted { "accepted" } else { "declined" }
        ),
        Fact::OverrideSet(_) => "A lift's weight set for next time".into(),
        Fact::SettingUpdated(_) => "A setting changed".into(),
        Fact::HistoryImported(f) => format!("{} workouts imported", f.workouts.len()),
        Fact::Onboarded(_) => "Signed up".into(),
        Fact::BodyWeightMeasured(f) => format!(
            "Body weight {} kg{}",
            (f.weight_kg * 10.0).round() / 10.0,
            if f.from_health { ", from Health" } else { "" }
        ),
        Fact::BodyMeasureAdded(f) => format!("Started measuring {}", f.name),
        Fact::BodyMeasureEdited(f) => format!("A measurement renamed {}", f.name),
        Fact::BodyMeasureRemoved(_) => "A measurement no longer kept".into(),
        Fact::BodyMeasured(f) => format!("{} body measurements taken", f.values.len()),
        Fact::SetsPlanned(f) => {
            let rests: Vec<i32> = f.sets.iter().filter_map(|s| s.rest_seconds).collect();
            match (f.sets.len(), rests.first()) {
                (n, Some(rest)) if rests.len() == n && rests.iter().all(|r| r == rest) => {
                    format!(
                        "Rest set to {rest} s for {n} set{}",
                        if n == 1 { "" } else { "s" }
                    )
                }
                (1, _) => "A set changed by hand".into(),
                (n, _) => format!("{n} sets changed by hand"),
            }
        }
        Fact::ExercisesGrouped(f) => format!(
            "{}: {}",
            if f.exercises.len() > 2 {
                "Circuit"
            } else {
                "Superset"
            },
            f.exercises.join(", ")
        ),
        Fact::ExercisesUngrouped(f) => {
            format!("Out of their superset: {}", f.exercises.join(", "))
        }
        Fact::ChangeReverted(_) => "The last change to the workout undone".into(),
        Fact::Unknown | Fact::Retired(_) => return None,
    })
}
