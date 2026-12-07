//! Notifications sent to people's phones, straight to each platform's push
//! service: Apple's (APNs) for an iPhone, Google's (FCM) for Android. No
//! one else's service sits between.
//!
//! A [Notification] is what happened, in words for the person told; a
//! [Channel] takes one to a phone by its token, for one [Platform]. A new
//! kind of notification is a new [Notification] variant and what decides
//! to send it (like [events_taken] for a friend starting); a new platform
//! is a new [Channel].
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
            } => Message {
                title: format!("{friend} is training"),
                body: if workout.is_empty() {
                    format!("{friend} just started a workout.")
                } else {
                    format!("{friend} just started {workout}.")
                },
                // One a friend at a time: a newer start replaces theirs.
                group: format!("started-{friend_id}"),
                channel: "friends",
                data: vec![
                    ("kind".into(), "friend_started".into()),
                    ("friend_id".into(), friend_id.clone()),
                    ("workout_id".into(), workout_id.clone()),
                ],
            },
        }
    }
}

/// A notification as sent: what the phone shows, and what the app reads
/// when it is tapped.
#[derive(Clone, Debug, PartialEq)]
pub struct Message {
    pub title: String,
    pub body: String,
    /// Notifications of one group replace each other on the phone.
    pub group: String,
    /// The Android notification channel it shows in.
    pub channel: &'static str,
    pub data: Vec<(String, String)>,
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
