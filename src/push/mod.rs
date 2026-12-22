//! Notifications sent to people's phones, straight to each platform's push
//! service: Apple's (APNs) for an iPhone, Google's (FCM) for Android. No
//! one else's service sits between.
//!
//! A [Notification] is what happened, in words for the person told; a
//! [Channel] takes one to a phone by its token, for one [Platform]. A new
//! kind of notification is a new [Notification] variant and what decides
//! to send it (like [events_taken] for a friend starting and for changes
//! someone sent being used, and [changes_sent] for changes waiting for
//! someone's yes); a new platform is a new [Channel].
//!
//! Each notification carries one JSON payload the app reads when it is
//! tapped (`app/lib/services/push_service.dart` reads it), so a new kind
//! can be built from what the app already does, without a new app:
//!
//! ```json
//! {
//!   "v": 1,
//!   "kind": "join_request",          // what it is about (for logs)
//!   "group": "join-…",               // the notification it is on the phone
//!   "expires_at_ms": 1765100000000,  // after this, opening it says it's over
//!   "show_in_app": false,            // not shown while the app is open
//!   "open": "/route",                // a page to open when tapped
//!   "prompt": {                      // or a question to ask when tapped
//!     "title": "…", "body": "…",
//!     "actions": [{"label": "Join", "do": "respond_join_request",
//!                  "args": {"request_id": "…", "accept": true},
//!                  "primary": true}]
//!   },
//!   "dismiss": ["join-…"],           // a silent message: take these away
//!   "change_id": "…",                // change_sent / change_used: the change
//!   "from_id": "…",                  // change_sent: who sent it
//!   "owner_id": "…"                  // change_used: who used it
//! }
//! ```
//!
//! Every field but `v` may be left out. An action's `do` is one the app
//! knows: `respond_join_request`, `join_invite` (`token`), `open` (`path`),
//! `dismiss`. One it doesn't know is left off the prompt.
//!
//! Each platform is set up from the environment at startup ([init]):
//! `APNS_KEY_PATH`, `APNS_KEY_ID` and `APNS_TEAM_ID` for Apple (and
//! `APNS_TOPIC`, the app's bundle id); `FCM_SERVICE_ACCOUNT`, a Google
//! service account's key file, for Android. One not set up sends nothing.
//! Nothing waits on a push service: each send is its own task, and one
//! that fails is logged and dropped.

mod apns;
mod fcm;
mod https;
mod jwt;
#[cfg(test)]
mod tests;

use std::collections::HashMap;
use std::future::Future;
use std::pin::Pin;
use std::sync::{Arc, OnceLock};

use schlift_core::events::{Event, Fact};

use crate::db::ServerDb;

/// A platform's push service, which a phone's token is from.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum Platform {
    Apns,
    /// Apple's development service: a build run from Xcode.
    ApnsSandbox,
    Fcm,
}

impl Platform {
    /// As stored (`push_tokens.platform`).
    pub fn as_str(self) -> &'static str {
        match self {
            Platform::Apns => "apns",
            Platform::ApnsSandbox => "apns-sandbox",
            Platform::Fcm => "fcm",
        }
    }

    pub fn parse(stored: &str) -> Option<Self> {
        match stored {
            "apns" => Some(Platform::Apns),
            "apns-sandbox" => Some(Platform::ApnsSandbox),
            "fcm" => Some(Platform::Fcm),
            _ => None,
        }
    }
}

/// What a person can be told of a friend, as stored
/// (`friend_alerts.kind`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Alert {
    /// They start a workout.
    Started,
}

impl Alert {
    pub fn as_str(self) -> &'static str {
        match self {
            Alert::Started => "started",
        }
    }
}

/// Something to tell a person.
#[derive(Clone, Debug, PartialEq)]
pub enum Notification {
    /// A friend has started a workout.
    FriendStarted {
        friend_id: String,
        friend: String,
        workout_id: String,
        workout: String,
    },
    /// A friend asks them to train together: tapped, it asks whether to
    /// join, until `expires_at_ms`.
    JoinRequest {
        request_id: String,
        from_id: String,
        from: String,
        expires_at_ms: i64,
    },
    /// Their own assistant, a friend or that friend's assistant
    /// sent them changes, waiting for their yes (`ChangeProposed`). One a
    /// sender at a time: a newer one replaces it on the phone.
    ChangeSent {
        change_id: String,
        from_id: String,
        /// The sender, as [`sender`] says it.
        from: String,
    },
    /// The person they sent changes to used them: told quietly, no sound.
    ChangeUsed {
        change_id: String,
        owner_id: String,
        owner: String,
    },
    /// The owner answered a bug or feature request they sent, or closed it.
    TicketAnswered {
        ticket_id: i64,
        title: String,
        /// What was said; "" when it was only closed.
        body: String,
        closed: bool,
    },
    /// The motivational quote they suggested was accepted, or wasn't.
    QuoteDecided {
        quote_id: i64,
        text: String,
        accepted: bool,
    },
    /// A gym bro's words while they train. The app shows its own banner
    /// while it's open.
    Motivated {
        from_id: String,
        /// The gym bro's name and emoji.
        from: String,
        emoji: String,
        text: String,
    },
    /// Take these notifications away (answered, or over): a silent
    /// message, which only the app hears.
    Dismiss { groups: Vec<String> },
}

/// The group a request to join shows in on the phone.
pub fn join_group(request_id: &str) -> String {
    format!("join-{request_id}")
}

/// The group one sender's changes show in on the phone.
pub fn changes_group(from_id: &str) -> String {
    format!("changes-{from_id}")
}

impl Notification {
    /// As a phone shows it.
    pub fn message(&self) -> Message {
        match self {
            Notification::FriendStarted {
                friend_id,
                friend,
                workout_id,
                workout,
            } => {
                // One a friend at a time: a newer start replaces theirs.
                let group = format!("started-{friend_id}");
                Message {
                    title: format!("{friend} is training"),
                    body: if workout.is_empty() {
                        format!("{friend} just started a workout.")
                    } else {
                        format!("{friend} just started {workout}.")
                    },
                    channel: "friends",
                    silent: false,
                    quiet: false,
                    payload: serde_json::json!({
                        "v": 1,
                        "kind": "friend_started",
                        "group": group,
                        "friend_id": friend_id,
                        "workout_id": workout_id,
                    }),
                    group,
                }
            }
            Notification::JoinRequest {
                request_id,
                from_id,
                from,
                expires_at_ms,
            } => {
                let group = join_group(request_id);
                let answer = |label: &str, accept: bool| {
                    serde_json::json!({
                        "label": label,
                        "do": "respond_join_request",
                        "args": { "request_id": request_id, "accept": accept },
                        "primary": accept,
                    })
                };
                Message {
                    title: format!("{from} wants to train"),
                    body: "Tap to join their workout.".into(),
                    channel: "requests",
                    silent: false,
                    quiet: false,
                    payload: serde_json::json!({
                        "v": 1,
                        "kind": "join_request",
                        "group": group,
                        "from_id": from_id,
                        "expires_at_ms": expires_at_ms,
                        // The app shows its own banner while it's open.
                        "show_in_app": false,
                        "prompt": {
                            "title": format!("Train with {from}?"),
                            "body": format!("{from} asked you to join their workout."),
                            "actions": [answer("Not now", false), answer("Join", true)],
                        },
                    }),
                    group,
                }
            }
            Notification::ChangeSent {
                change_id,
                from_id,
                from,
            } => {
                let group = changes_group(from_id);
                let from = if from.is_empty() { "A friend" } else { from };
                Message {
                    title: format!("{from} sent you changes"),
                    body: "Nothing changes until you say yes. Tap to have a look.".into(),
                    channel: "changes",
                    silent: false,
                    quiet: false,
                    payload: serde_json::json!({
                        "v": 1,
                        "kind": "change_sent",
                        "group": group,
                        // The app shows the change itself while it's open.
                        "show_in_app": false,
                        "change_id": change_id,
                        "from_id": from_id,
                    }),
                    group,
                }
            }
            Notification::ChangeUsed {
                change_id,
                owner_id,
                owner,
            } => {
                let group = format!("change-used-{owner_id}");
                let owner = if owner.is_empty() {
                    "Your friend"
                } else {
                    owner
                };
                Message {
                    title: format!("{owner} used your changes"),
                    body: String::new(),
                    channel: "changes",
                    silent: false,
                    quiet: true,
                    payload: serde_json::json!({
                        "v": 1,
                        "kind": "change_used",
                        "group": group,
                        "change_id": change_id,
                        "owner_id": owner_id,
                    }),
                    group,
                }
            }
            Notification::TicketAnswered {
                ticket_id,
                title,
                body,
                closed,
            } => {
                let group = format!("ticket-{ticket_id}");
                Message {
                    title: if *closed {
                        format!("Ticket #{ticket_id} is closed")
                    } else {
                        format!("A reply on ticket #{ticket_id}")
                    },
                    // Its start: a push holds 4 KB, and a phone shows a few
                    // lines. The page has it all.
                    body: if body.is_empty() { title } else { body }
                        .chars()
                        .take(240)
                        .collect(),
                    channel: "replies",
                    silent: false,
                    quiet: false,
                    payload: serde_json::json!({
                        "v": 1,
                        "kind": "ticket_answered",
                        "group": group,
                        // An app without the list of tickets opens the page
                        // that sends one.
                        "open": format!("/report-bug?ticket={ticket_id}"),
                    }),
                    group,
                }
            }
            Notification::QuoteDecided {
                quote_id,
                text,
                accepted,
            } => {
                let group = format!("quote-{quote_id}");
                Message {
                    title: if *accepted {
                        "This is so motivational".into()
                    } else {
                        "This is not motivational enough, denied.".into()
                    },
                    body: text.clone(),
                    channel: "replies",
                    silent: false,
                    quiet: false,
                    payload: serde_json::json!({
                        "v": 1,
                        "kind": "quote_decided",
                        "group": group,
                        "open": "/quotes",
                    }),
                    group,
                }
            }
            Notification::Motivated {
                from_id,
                from,
                emoji,
                text,
            } => {
                // One a gym bro at a time: newer words replace theirs.
                let group = format!("motivated-{from_id}");
                let from = if from.is_empty() { "A gym bro" } else { from };
                Message {
                    title: format!("{emoji} From {from}").trim().to_string(),
                    body: text.clone(),
                    channel: "friends",
                    silent: false,
                    quiet: false,
                    payload: serde_json::json!({
                        "v": 1,
                        "kind": "motivated",
                        "group": group,
                        "from_id": from_id,
                        "show_in_app": false,
                    }),
                    group,
                }
            }
            Notification::Dismiss { groups } => Message {
                title: String::new(),
                body: String::new(),
                group: String::new(),
                channel: "friends",
                silent: true,
                quiet: false,
                payload: serde_json::json!({ "v": 1, "kind": "dismiss", "dismiss": groups }),
            },
        }
    }
}

/// A notification as sent: what the phone shows, and the payload the app
/// reads (the module's doc says its fields).
#[derive(Clone, Debug, PartialEq)]
pub struct Message {
    pub title: String,
    pub body: String,
    /// Notifications of one group replace each other on the phone.
    pub group: String,
    /// The Android notification channel it shows in, one the app makes
    /// (`app/lib/services/notification_kinds.dart`). A phone without it (an
    /// older app) shows it in "friends", the manifest's default.
    pub channel: &'static str,
    /// Nothing is shown: only the app hears it (to take notifications
    /// away).
    pub silent: bool,
    /// Shown without a sound or a wake of the screen.
    pub quiet: bool,
    pub payload: serde_json::Value,
}

/// Why a phone wasn't sent a notification.
#[derive(Debug, PartialEq)]
pub enum SendError {
    /// The service says the token is no longer good: the app was removed,
    /// or the phone has a new one. It is dropped.
    Gone,
    Failed(String),
}

type Sending<'a> = Pin<Box<dyn Future<Output = Result<(), SendError>> + Send + 'a>>;

/// A platform's push service.
pub trait Channel: Send + Sync {
    fn send<'a>(&'a self, token: &'a str, message: &'a Message) -> Sending<'a>;
}

/// The platforms set up, each by its channel.
#[derive(Clone, Default)]
pub struct Notifier {
    channels: HashMap<Platform, Arc<dyn Channel>>,
}

impl Notifier {
    pub fn with(mut self, platform: Platform, channel: Arc<dyn Channel>) -> Self {
        self.channels.insert(platform, channel);
        self
    }

    fn from_env() -> Self {
        let mut notifier = Notifier::default();
        match apns::Key::from_env() {
            Ok(Some(key)) => {
                let key = Arc::new(key);
                notifier = notifier
                    .with(
                        Platform::Apns,
                        Arc::new(apns::Apns::new(key.clone(), false)),
                    )
                    .with(Platform::ApnsSandbox, Arc::new(apns::Apns::new(key, true)));
            }
            Ok(None) => {}
            Err(error) => {
                tracing::warn!(%error, "APNs not set up: iPhones won't be sent notifications")
            }
        }
        match fcm::Fcm::from_env() {
            Ok(Some(fcm)) => notifier = notifier.with(Platform::Fcm, Arc::new(fcm)),
            Ok(None) => {}
            Err(error) => {
                tracing::warn!(%error, "FCM not set up: Android phones won't be sent notifications")
            }
        }
        notifier
    }

    /// Tell `user_id` `notification` on each of their phones whose platform
    /// is set up. A token its service says is gone is dropped.
    pub async fn tell(&self, db: &ServerDb, user_id: &str, notification: &Notification) {
        let tokens = match db.push_tokens(user_id).await {
            Ok(tokens) => tokens,
            Err(error) => {
                tracing::warn!(%error, %user_id, "reading push tokens");
                return;
            }
        };
        let message = notification.message();
        for token in tokens {
            let Some(channel) =
                Platform::parse(&token.platform).and_then(|p| self.channels.get(&p))
            else {
                continue;
            };
            match channel.send(&token.token, &message).await {
                Ok(()) => tracing::info!(%user_id, platform = %token.platform, "notification sent"),
                Err(SendError::Gone) => {
                    tracing::info!(%user_id, platform = %token.platform, "push token gone: dropped");
                    if let Err(error) = db.drop_push_token(&token.token).await {
                        tracing::warn!(%error, "dropping a push token");
                    }
                }
                Err(SendError::Failed(error)) => {
                    tracing::warn!(%error, %user_id, platform = %token.platform, "notification not sent");
                }
            }
        }
    }
}

static NOTIFIER: OnceLock<Notifier> = OnceLock::new();

/// Set up the platforms from the environment, once, at startup.
pub fn init() {
    let notifier = Notifier::from_env();
    let mut platforms: Vec<&str> = notifier.channels.keys().map(|p| p.as_str()).collect();
    platforms.sort_unstable();
    tracing::info!(?platforms, "push services");
    let _ = NOTIFIER.set(notifier);
}

/// A start longer ago than this is old news (a phone that was offline
/// sending what it recorded): no one is told of it.
const FRESH_MS: i64 = 15 * 60 * 1000;

/// A device's events, as taken: anyone who asked to be told when this
/// user starts a workout is, for one started just now.
pub fn events_taken(db: &ServerDb, user_id: &str, events: &[Event]) {
    let Some(notifier) = NOTIFIER.get() else {
        return;
    };
    if notifier.channels.is_empty() {
        return;
    }
    if events
        .iter()
        .any(|e| matches!(&e.fact, Fact::ChangeAnswered(a) if !a.withdrawn))
    {
        let (db, notifier, user_id, events) = (
            db.clone(),
            notifier.clone(),
            user_id.to_string(),
            events.to_vec(),
        );
        tokio::spawn(async move {
            tell_changes_answered(&db, &notifier, &user_id, &events).await;
        });
    }
    for event in events {
        let Fact::WorkoutStarted(started) = &event.fact else {
            continue;
        };
        if started.started_at_ms < crate::time::now_ms() - FRESH_MS {
            continue;
        }
        let (db, notifier) = (db.clone(), notifier.clone());
        let (user_id, workout_id, workout) =
            (user_id.to_string(), event.id.clone(), started.name.clone());
        tokio::spawn(async move {
            friend_started(&db, &notifier, &user_id, &workout_id, &workout).await;
        });
    }
}

/// How often one sender's changes are told to one person at most.
const CHANGES_TOLD_EVERY: std::time::Duration = std::time::Duration::from_secs(10 * 60);

/// When each (person, sender) was last told of changes.
static CHANGES_TOLD: std::sync::Mutex<Option<HashMap<(String, String), std::time::Instant>>> =
    std::sync::Mutex::new(None);

/// `user_id` answered `from_id`: the next change is told at once. Whether
/// they were told of the last one lately.
fn answered_changes(user_id: &str, from_id: &str) -> bool {
    CHANGES_TOLD
        .lock()
        .unwrap_or_else(std::sync::PoisonError::into_inner)
        .as_mut()
        .is_some_and(|told| {
            told.remove(&(user_id.to_string(), from_id.to_string()))
                .is_some()
        })
}

/// Whether `user_id` may be told of `from_id`'s changes now (and if so,
/// counted as told): once a sender in `CHANGES_TOLD_EVERY`, until they
/// answer.
fn may_tell_changes(user_id: &str, from_id: &str) -> bool {
    let mut told = CHANGES_TOLD
        .lock()
        .unwrap_or_else(std::sync::PoisonError::into_inner);
    let told = told.get_or_insert_with(HashMap::new);
    told.retain(|_, at| at.elapsed() < CHANGES_TOLD_EVERY);
    let key = (user_id.to_string(), from_id.to_string());
    if told.contains_key(&key) {
        return false;
    }
    told.insert(key, std::time::Instant::now());
    true
}

/// Events the server placed in `user_id`'s account: changes someone sent
/// them are told to their phones, at most once a sender in ten minutes
/// while they go unanswered.
pub fn changes_sent(db: &ServerDb, user_id: &str, events: &[Event]) {
    let Some(notifier) = NOTIFIER.get().filter(|n| !n.channels.is_empty()) else {
        return;
    };
    let (db, notifier, user_id, events) = (
        db.clone(),
        notifier.clone(),
        user_id.to_string(),
        events.to_vec(),
    );
    tokio::spawn(async move {
        tell_changes_sent(&db, &notifier, &user_id, &events).await;
    });
}

/// The owner answered something they sent (a ticket, a quote): they are
/// told.
pub fn answered(db: &ServerDb, user_id: &str, answered: Notification) {
    let Some(notifier) = NOTIFIER.get().filter(|n| !n.channels.is_empty()) else {
        return;
    };
    let (db, notifier, user_id) = (db.clone(), notifier.clone(), user_id.to_string());
    tokio::spawn(async move { notifier.tell(&db, &user_id, &answered).await });
}

pub async fn tell_changes_sent(
    db: &ServerDb,
    notifier: &Notifier,
    user_id: &str,
    events: &[Event],
) {
    for event in events {
        let Fact::ChangeProposed(c) = &event.fact else {
            continue;
        };
        let from_id = c.from.strip_prefix("person:").unwrap_or(&c.from);
        if !may_tell_changes(user_id, from_id) {
            continue;
        }
        let notification = Notification::ChangeSent {
            change_id: event.id.clone(),
            from_id: from_id.to_string(),
            from: sender(c, from_id == user_id),
        };
        notifier.tell(db, user_id, &notification).await;
    }
}

/// Who sent a change, to the person it is for (`own`: their own
/// assistant did): "Your Claude", "Sam's Claude"
/// or, sent in the app, "Sam".
fn sender(c: &schlift_core::events::ChangeProposed, own: bool) -> String {
    if c.via.is_empty() {
        return c.from_name.clone();
    }
    let whose = if own {
        "Your".to_string()
    } else if c.from_name.is_empty() {
        "A friend's".to_string()
    } else {
        format!("{}'s", c.from_name)
    };
    format!("{whose} {}", c.via)
}

/// `owner_id`'s events, as taken: the notification of each change they
/// answered goes from their phones, and each one they accepted is told,
/// quietly, to whoever sent it, if that's someone else.
pub async fn tell_changes_answered(
    db: &ServerDb,
    notifier: &Notifier,
    owner_id: &str,
    events: &[Event],
) {
    let ids: Vec<String> = events
        .iter()
        .filter_map(|e| match &e.fact {
            Fact::ChangeAnswered(a) if !a.withdrawn => Some(a.change_id.clone()),
            _ => None,
        })
        .collect();
    if ids.is_empty() {
        return;
    }
    let senders = match db
        .read_account(owner_id, move |a| {
            a.changes
                .iter()
                .filter(|c| ids.contains(&c.id))
                .filter_map(|c| {
                    let from = c.proposed.from.strip_prefix("person:")?;
                    // Accepted as folded: an accept that came after the
                    // change was withdrawn folded as nothing, and used
                    // nothing.
                    let used = matches!(
                        c.answer,
                        Some((schlift_core::account::ChangeAnswer::Accepted, _))
                    );
                    Some((c.id.clone(), from.to_string(), used))
                })
                .collect::<Vec<_>>()
        })
        .await
    {
        Ok(senders) => senders,
        Err(error) => {
            tracing::warn!(%error, %owner_id, "reading who sent changes");
            return;
        }
    };
    let groups: Vec<String> = senders
        .iter()
        .filter(|(_, sender, _)| answered_changes(owner_id, sender))
        .map(|(_, sender, _)| changes_group(sender))
        .collect();
    if !groups.is_empty() {
        notifier
            .tell(db, owner_id, &Notification::Dismiss { groups })
            .await;
    }
    let owner = match db.get_user(owner_id).await {
        Ok(Some(user)) => user.name,
        _ => return,
    };
    for (change_id, sender, used) in senders {
        if !used || sender == owner_id {
            continue;
        }
        let notification = Notification::ChangeUsed {
            change_id,
            owner_id: owner_id.to_string(),
            owner: owner.clone(),
        };
        notifier.tell(db, &sender, &notification).await;
    }
}

/// `friend_id` started `workout`: tell each person who asked to hear it,
/// unless they're training together now (they know).
pub async fn friend_started(
    db: &ServerDb,
    notifier: &Notifier,
    friend_id: &str,
    workout_id: &str,
    workout: &str,
) {
    let watchers = match db.alerted_of(friend_id, Alert::Started.as_str()).await {
        Ok(watchers) if !watchers.is_empty() => watchers,
        Ok(_) => return,
        Err(error) => {
            tracing::warn!(%error, %friend_id, "reading who is told of a start");
            return;
        }
    };
    let friend = match db.get_user(friend_id).await {
        Ok(Some(user)) => user.name,
        _ => return,
    };
    let notification = Notification::FriendStarted {
        friend_id: friend_id.to_string(),
        friend,
        workout_id: workout_id.to_string(),
        workout: workout.to_string(),
    };
    for watcher in watchers {
        if db
            .in_same_session(&watcher, friend_id)
            .await
            .unwrap_or(false)
        {
            continue;
        }
        notifier.tell(db, &watcher, &notification).await;
    }
}

/// `from_id` asked `to_id` to train (`request_id`, answerable until
/// `expires_at_ms`): tell them, and once it runs out unanswered, take it
/// away again.
pub fn join_requested(
    db: &ServerDb,
    request_id: &str,
    from_id: &str,
    to_id: &str,
    expires_at_ms: i64,
) {
    let Some(notifier) = NOTIFIER.get().filter(|n| !n.channels.is_empty()) else {
        return;
    };
    let (db, notifier) = (db.clone(), notifier.clone());
    let (request_id, from_id, to_id) = (
        request_id.to_string(),
        from_id.to_string(),
        to_id.to_string(),
    );
    tokio::spawn(async move {
        tell_join_request(&db, &notifier, &request_id, &from_id, &to_id, expires_at_ms).await;
        let wait = (expires_at_ms - crate::time::now_ms()).max(0) as u64;
        tokio::time::sleep(std::time::Duration::from_millis(wait)).await;
        expire_join_request(&db, &notifier, &request_id, &to_id).await;
    });
}

/// A gym bro's words to `to_id`: on each of their phones.
pub fn motivated(db: &ServerDb, to_id: &str, motivation: &schlift_core::pb::Motivation) {
    let Some(notifier) = NOTIFIER.get().filter(|n| !n.channels.is_empty()) else {
        return;
    };
    let from = motivation.from.clone().unwrap_or_default();
    let notification = Notification::Motivated {
        from_id: from.id,
        from: from.name,
        emoji: from.profile_emoji,
        text: motivation.text.clone(),
    };
    let (db, notifier, to_id) = (db.clone(), notifier.clone(), to_id.to_string());
    tokio::spawn(async move { notifier.tell(&db, &to_id, &notification).await });
}

/// `to_id` answered `request_id`: take it off each of their phones.
pub fn join_request_closed(db: &ServerDb, to_id: &str, request_id: &str) {
    let Some(notifier) = NOTIFIER.get().filter(|n| !n.channels.is_empty()) else {
        return;
    };
    let (db, notifier) = (db.clone(), notifier.clone());
    let (to_id, request_id) = (to_id.to_string(), request_id.to_string());
    tokio::spawn(async move {
        dismiss_join_request(&db, &notifier, &to_id, &request_id).await;
    });
}

pub async fn tell_join_request(
    db: &ServerDb,
    notifier: &Notifier,
    request_id: &str,
    from_id: &str,
    to_id: &str,
    expires_at_ms: i64,
) {
    let from = match db.get_user(from_id).await {
        Ok(Some(user)) if !user.name.is_empty() => user.name,
        Ok(Some(_)) => "A friend".into(),
        _ => return,
    };
    let notification = Notification::JoinRequest {
        request_id: request_id.to_string(),
        from_id: from_id.to_string(),
        from,
        expires_at_ms,
    };
    notifier.tell(db, to_id, &notification).await;
}

/// `request_id`'s time is up: if no one answered it, it goes, from the
/// server and from the phones.
pub async fn expire_join_request(
    db: &ServerDb,
    notifier: &Notifier,
    request_id: &str,
    to_id: &str,
) {
    match db.get_join_request(request_id, i64::MIN).await {
        Ok(Some(_)) => {}
        // Answered (and so already taken away), or gone.
        _ => return,
    }
    if let Err(error) = db.delete_join_request(request_id).await {
        tracing::warn!(%error, "dropping an expired join request");
    }
    dismiss_join_request(db, notifier, to_id, request_id).await;
}

pub async fn dismiss_join_request(
    db: &ServerDb,
    notifier: &Notifier,
    to_id: &str,
    request_id: &str,
) {
    let notification = Notification::Dismiss {
        groups: vec![join_group(request_id)],
    };
    notifier.tell(db, to_id, &notification).await;
}
