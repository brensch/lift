//! The switch to counting by small muscles. Each account says in its own
//! events that it counts so, and folds by that wherever it is read: once
//! the server is switched (`crate::server::small_muscles`) it writes that
//! event into every account it has, and into each new one as it is made.

use futures_util::StreamExt;
use schlift_core::events::{Event, Fact};

use super::{DbResult, ServerDb};
use crate::time::now_ms;

/// The event's id is made from this and the account's: written once.
const SWITCH: &str = "small-muscles";

/// Accounts written at a time, so that they share a write.
const AT_ONCE: usize = 64;

impl ServerDb {
    /// Every account that doesn't count by small muscles yet does from here
    /// on; its devices are sent the event as any other. Run at each start of
    /// a switched server: one stopped partway goes on. How many were.
    pub async fn switch_to_small_muscles(&self) -> DbResult<usize> {
        let users: Vec<String> = sqlx::query_scalar("SELECT id FROM users ORDER BY id")
            .fetch_all(&self.read_pool)
            .await?;
        let each = futures_util::stream::iter(users).map(|user| async move {
            match self.count_by_small_muscles(&user).await {
                Ok(done) => usize::from(done),
                Err(error) => {
                    tracing::error!(%user, %error, "switching an account to small muscles");
                    0
                }
            }
        });
        let switched = each.buffer_unordered(AT_ONCE);
        Ok(switched.fold(0, |all, one| async move { all + one }).await)
    }

    /// Says in `user`'s account that it counts by small muscles; false where
    /// it does already.
    pub(super) async fn count_by_small_muscles(&self, user: &str) -> DbResult<bool> {
        if self.read_account(user, |a| a.edited_small).await? {
            return Ok(false);
        }
        let says = Event {
            seq: 0,
            id: schlift_core::ids::derived_id(&format!("{SWITCH}:{user}"), 0),
            at_ms: now_ms(),
            fact: Fact::MuscleGroupsOrdered(Default::default()),
        };
        Ok(!self.push_events(user, vec![says]).await?.is_empty())
    }
}
