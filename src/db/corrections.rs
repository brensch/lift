//! Accounts' own programmes put right where the app shipped a built-in lift
//! counting the wrong thing (`schlift_core::program`, `corrections`).

use schlift_core::account::Account;
use schlift_core::events::{Event, Fact, ProgramSet};
use schlift_core::program::ProgramRef;

use super::{DbResult, ServerDb};
use crate::time::now_ms;

/// The correction, by name: its event's id is made from it and the
/// account's, so an account is put right once, and a lift someone then sets
/// back stays as they set it.
const CORRECTION: &str = "timed-planks";
const CORRECTED_WITHIN: std::time::Duration = std::time::Duration::from_secs(20);
const NOTE: &str = "Planks and mountain climbers are timed, and one-sided lifts say each side";

impl ServerDb {
    /// Put right every account's programme that holds those lifts as they
    /// shipped, each with a `ProgramSet` its phones are sent as any other.
    /// Run at each start: an app from before the fix may still set them.
    /// How many were.
    pub async fn correct_programs(&self) -> DbResult<usize> {
        let users: Vec<String> = sqlx::query_scalar("SELECT user_id FROM account_snapshots")
            .fetch_all(&self.read_pool)
            .await?;
        let mut corrected = 0;
        for user in users {
            // One that can't be written is waited for no longer than this.
            let corrected_in = tokio::time::timeout(CORRECTED_WITHIN, self.correct_program(&user));
            let done = corrected_in.await;
            match done.unwrap_or_else(|_| Err("not written in time".into())) {
                Ok(done) => corrected += usize::from(done),
                Err(error) => tracing::error!(%user, %error, "correcting an account's programme"),
            }
        }
        Ok(corrected)
    }

    async fn correct_program(&self, user: &str) -> DbResult<bool> {
        let id = schlift_core::ids::derived_id(&format!("{CORRECTION}:{user}"), 0);
        let event_id = id.clone();
        let Some(program) = self
            .read_account(user, move |account| to_set(account, &event_id))
            .await?
        else {
            return Ok(false);
        };
        let event = Event {
            seq: 0,
            id,
            at_ms: now_ms(),
            fact: Fact::ProgramSet(ProgramSet {
                program,
                author: "migration".into(),
                note: NOTE.into(),
            }),
        };
        Ok(!self.push_events(user, vec![event]).await?.is_empty())
    }
}

/// The programme to set for `account`, or None when it needs nothing: it
/// was put right before, is right, or isn't set up yet. One that never set a
/// programme plans by the one built into its phone's app, which may be from
/// before the fix: it is set the one built in here.
fn to_set(account: &Account, id: &str) -> Option<ProgramRef> {
    // Counted by small muscles, the app's exercises are read as they are now,
    // whatever was set.
    if account.program.small() || account.programs.iter().any(|v| v.id == id) {
        return None;
    }
    match account.programs.last() {
        Some(_) => account.program.corrected().map(ProgramRef::new),
        None if account.onboarded || !account.workouts.is_empty() => Some(account.program.clone()),
        None => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use schlift_core::events::Onboarded;
    use schlift_core::program::{Measure, Program};

    fn set(id: &str, program: Program) -> Event {
        Event {
            seq: 0,
            id: id.into(),
            at_ms: now_ms(),
            fact: Fact::ProgramSet(ProgramSet {
                program: ProgramRef::new(program),
                author: "app".into(),
                note: String::new(),
            }),
        }
    }

    fn reps(measure: Measure) -> Program {
        let mut program = (*Program::builtin_before()).clone();
        program.exercises.update("plank", |e| e.measure = measure);
        program
    }

    async fn plank(db: &ServerDb, user: &str) -> (Measure, usize) {
        db.read_account(user, |a| {
            (
                a.program.exercise("plank").unwrap().measure,
                a.programs.len(),
            )
        })
        .await
        .unwrap()
    }

    #[tokio::test]
    async fn each_account_is_put_right_once() {
        let dir = std::env::temp_dir().join(format!("corrections-{}", uuid::Uuid::new_v4()));
        let db = ServerDb::new_in_dir(&dir).await.unwrap();
        for user in ["own", "none", "right", "new"] {
            sqlx::query(
                "INSERT INTO users (id, username, invite_token, created_at, emoji, color_hex) \
                 VALUES (?1, ?1, ?1, 0, '', '')",
            )
            .bind(user)
            .execute(&db.write_pool)
            .await
            .unwrap();
        }
        db.push_events("own", vec![set("a", reps(Measure::Reps))])
            .await
            .unwrap();
        db.push_events("right", vec![set("b", reps(Measure::Seconds))])
            .await
            .unwrap();
        let onboarded = Event {
            seq: 0,
            id: "c".into(),
            at_ms: now_ms(),
            fact: Fact::Onboarded(Onboarded::default()),
        };
        db.push_events("none", vec![onboarded]).await.unwrap();

        if crate::server::small_muscles() {
            assert_eq!(db.switch_to_small_muscles().await.unwrap().told, 4);
            // Counted by small muscles, the app's exercises are read as they
            // are now: right with nothing set.
            assert_eq!(db.correct_programs().await.unwrap(), 0);
            for user in ["own", "none", "right", "new"] {
                assert_eq!(plank(&db, user).await.0, Measure::Seconds, "{user}");
            }
            assert_eq!(db.correct_programs().await.unwrap(), 0);
            return;
        }
        assert_eq!(db.correct_programs().await.unwrap(), 2);
        assert_eq!(plank(&db, "own").await, (Measure::Seconds, 2));
        assert_eq!(plank(&db, "none").await, (Measure::Seconds, 1));
        assert_eq!(plank(&db, "right").await, (Measure::Seconds, 1));
        assert_eq!(plank(&db, "new").await, (Measure::Seconds, 0));
        assert_eq!(db.correct_programs().await.unwrap(), 0);

        // Set back to reps by the person: theirs, and left so.
        db.push_events("own", vec![set("d", reps(Measure::Reps))])
            .await
            .unwrap();
        assert_eq!(db.correct_programs().await.unwrap(), 0);
        assert_eq!(plank(&db, "own").await, (Measure::Reps, 3));
        let _ = std::fs::remove_dir_all(dir);
    }
}
