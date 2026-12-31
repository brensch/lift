//! Sync end to end: events pushed, placed and folded on the server, and the
//! Sync stream carrying them to every device and one partner's progress to
//! the other — over a real server on a local port.

use super::*;
use schlift::workout::v1::multiplayer_service_client::MultiplayerServiceClient;
use schlift::workout::v1::multiplayer_service_server::MultiplayerServiceServer;
use schlift::workout::v1::sync_service_client::SyncServiceClient;
use schlift::workout::v1::sync_service_server::SyncServiceServer;
use schlift_core::account::Account;
use schlift_core::api::Call;
use schlift_core::events::{Event, Fact};
use schlift_core::sync::{pack, unpack};
use std::time::Duration;
use tokio::sync::mpsc;
use tokio_stream::wrappers::ReceiverStream;
use tonic::transport::Channel;

mod store;
mod stream;

/// A fresh database holding the account `u1`.
async fn db() -> ServerDb {
    let dir = std::env::temp_dir().join(format!("lift-sync-test-{}", Uuid::new_v4()));
    let db = ServerDb::new_in_dir(&dir).await.unwrap();
    db.create_user_with_id("u1", "u1").await.unwrap();
    db
}

/// How many events go before an account's first: one that says it counts by
/// small muscles, from a build that is switched.
const SAID: usize = schlift_core::program::SMALL_MUSCLES as usize;

/// A phone: an account and the events it has recorded.
struct Phone {
    account: Account,
    log: Vec<Event>,
}

impl Phone {
    fn new() -> Self {
        Self {
            account: Account::default(),
            log: Vec::new(),
        }
    }

    /// Make some writes at `now`; returns what they recorded.
    fn write<R>(&mut self, now: i64, f: impl FnOnce(&mut Call) -> R) -> (R, Vec<Event>) {
        let mut call = Call::new(&mut self.account, now, Uuid::new_v4().to_string());
        let out = f(&mut call);
        let events = std::mem::take(&mut call.events);
        self.log.extend(events.iter().cloned());
        (out, events)
    }

    fn start_squats(&mut self, now: i64) -> (StartWorkoutResponse, Vec<Event>) {
        self.write(now, |call| {
            call.start_workout(StartWorkoutRequest {
                exercises: vec!["pull_up".to_string()],
                ..Default::default()
            })
            .unwrap()
        })
    }
}
