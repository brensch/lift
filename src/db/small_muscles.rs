//! The switch to counting by small muscles. Each account says in its own
//! events that it counts so, and folds by that wherever it is read: once
//! the server is switched (`crate::server::small_muscles`) it writes that
//! event into every account it has, and into each new one as it is made.

use std::time::Duration;

use futures_util::StreamExt;
use schlift_core::events::{Event, Fact, SettingUpdated};
use schlift_core::ids::derived_id;
use schlift_core::pb::{user_setting, BodyFigureConfig, UserSetting};
use schlift_core::rewrite::SMALL_MUSCLES;

use super::{DbResult, ServerDb};
use crate::time::{now_ms, now_unix};

/// Accounts written at a time, so that they share a write.
const AT_ONCE: usize = 64;

/// How long one account may take to be told. A write is waited for until it
/// is made, and an account that can't be written would be for ever.
const TOLD_WITHIN: Duration = Duration::from_secs(20);

/// The same while someone signs up, who waits for it.
const TOLD_AT_SIGN_UP_WITHIN: Duration = Duration::from_secs(3);

/// What a pass over the accounts did.
#[derive(Debug, Default)]
pub struct Switched {
    /// Told now.
    pub told: usize,
    /// Told before.
    pub already: usize,
    /// Not told, each with why: the next start tries again.
    pub left: Vec<(String, String)>,
}

impl ServerDb {
    /// Whether this database has been switched, whatever the settings say
    /// now: beside the moves of events, so that no build from before is put
    /// on it either (`deploy/puller/release.sh`).
    pub async fn small_muscles_kept(&self) -> DbResult<bool> {
        let kept =
            sqlx::query_scalar("SELECT EXISTS (SELECT 1 FROM ledger_rewrites WHERE name = ?)");
        Ok(kept.bind(SMALL_MUSCLES).fetch_one(&self.read_pool).await?)
    }

    /// Keeps that it is, from before any account is told.
    pub async fn keep_small_muscles(&self) -> DbResult<()> {
        sqlx::query("INSERT OR IGNORE INTO ledger_rewrites (name, done_at) VALUES (?, ?)")
            .bind(SMALL_MUSCLES)
            .bind(now_unix())
            .execute(&self.write_pool)
            .await?;
        Ok(())
    }

    /// Every account that doesn't count by small muscles yet does from here
    /// on; its devices are sent the event as any other. Run at each start of
    /// a switched server: one stopped partway goes on.
    pub async fn switch_to_small_muscles(&self) -> DbResult<Switched> {
        self.switch_within(TOLD_WITHIN).await
    }

    pub(super) async fn switch_within(&self, each: Duration) -> DbResult<Switched> {
        self.keep_small_muscles().await?;
        let users: Vec<String> = sqlx::query_scalar("SELECT id FROM users ORDER BY id")
            .fetch_all(&self.read_pool)
            .await?;
        let told = futures_util::stream::iter(users).map(|user| async move {
            let told = self.tell_within(&user, each).await;
            (user, told)
        });
        let mut told = told.buffer_unordered(AT_ONCE);
        let mut out = Switched::default();
        while let Some((user, told)) = told.next().await {
            match told {
                Ok(true) => out.told += 1,
                Ok(false) => out.already += 1,
                Err(error) => {
                    tracing::error!(%user, %error, "an account isn't switched to small muscles");
                    out.left.push((user, error.to_string()));
                }
            }
        }
        Ok(out)
    }

    /// What a new account is told before anything is done in it. One it
    /// couldn't be written to in time is told at the server's next start.
    pub async fn begin_account(&self, user: &str) {
        if crate::server::small_muscles() {
            self.begin_small(user, TOLD_AT_SIGN_UP_WITHIN).await;
        }
    }

    pub(super) async fn begin_small(&self, user: &str, within: Duration) {
        if let Err(error) = self.tell_within(user, within).await {
            tracing::error!(%user, %error, "a new account isn't switched to small muscles");
        }
    }

    async fn tell_within(&self, user: &str, within: Duration) -> DbResult<bool> {
        tokio::time::timeout(within, self.tell(user))
            .await
            .map_err(|_| format!("not written in {within:?}"))?
    }

    /// Says in `user`'s account that it counts by small muscles, and, where
    /// the body in force has a letter with it, for apps that read only that,
    /// what the body is without one. False where it says so already.
    async fn tell(&self, user: &str) -> DbResult<bool> {
        let head = self.head(user).await?;
        let (told, body) = self
            .read_account(user, |a| (a.edited_small, a.lettered_body().cloned()))
            .await?;
        if told {
            return Ok(false);
        }
        let at_ms = now_ms();
        let event = |n, fact| Event {
            seq: 0,
            id: derived_id(&format!("{SMALL_MUSCLES}:{user}"), n),
            at_ms,
            fact,
        };
        let mut says = vec![event(0, Fact::MuscleGroupsOrdered(Default::default()))];
        says.extend(body.map(|body| event(1, without_letter(body))));
        let placed = self.push_events(user, says).await?;
        // A body set in the moment between is the one they want.
        let (Some(first), Some(Event { fact: ours, .. })) = (placed.first(), placed.get(1)) else {
            return Ok(!placed.is_empty());
        };
        if first.seq > head + 1 {
            let between = self.events_after(user, head, first.seq - head - 1).await?;
            let set = between.iter().rev().find_map(|e| body_in(&e.fact));
            let set = set.map(without_letter).filter(|set| set != ours);
            if let Some(set) = set {
                self.push_events(user, vec![event(2, set)]).await?;
            }
        }
        Ok(true)
    }
}

fn body_in(fact: &Fact) -> Option<BodyFigureConfig> {
    let Fact::SettingUpdated(updated) = fact else {
        return None;
    };
    match updated.setting.as_ref()?.setting.as_ref()? {
        user_setting::Setting::BodyFigure(body) => Some(body.clone()),
        _ => None,
    }
}

fn without_letter(mut body: BodyFigureConfig) -> Fact {
    body.mix = body.from_f_to_m();
    body.figure.clear();
    Fact::SettingUpdated(SettingUpdated {
        setting: Some(UserSetting {
            setting: Some(user_setting::Setting::BodyFigure(body)),
        }),
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use schlift_core::account::Account;

    async fn temp_db() -> ServerDb {
        let dir = std::env::temp_dir().join(format!("lift-switch-{}", uuid::Uuid::new_v4()));
        ServerDb::new_in_dir(&dir).await.unwrap()
    }

    fn body(id: &str, figure: &str, mix: f32, cake: f32) -> Event {
        let body = BodyFigureConfig {
            figure: figure.into(),
            mix,
            cake,
        };
        Event {
            seq: 0,
            id: id.into(),
            at_ms: 1_800_000_000_000,
            fact: Fact::SettingUpdated(SettingUpdated {
                setting: Some(UserSetting {
                    setting: Some(user_setting::Setting::BodyFigure(body)),
                }),
            }),
        }
    }

    async fn read(db: &ServerDb, user: &str) -> Account {
        db.read_account(user, Clone::clone).await.unwrap()
    }

    /// A body that has a letter with it is said again without one, in the
    /// one write that says the account is switched; nothing stored before is
    /// written again.
    #[tokio::test]
    async fn a_body_with_a_letter_is_said_without_it() {
        let db = temp_db().await;
        for (user, figure, mix, cake, now) in [
            ("m", "m", 0.0, 0.5, 1.0),
            ("f", "f", 0.0, 0.0, 0.0),
            ("between", "f", 0.35, 0.0, 0.35),
        ] {
            db.create_user_with_id(user, user).await.unwrap();
            let set = body(&format!("{user}-body"), figure, mix, cake);
            let before = db.push_events(user, vec![set]).await.unwrap();
            let head = db.head(user).await.unwrap();
            assert!(db.tell_within(user, TOLD_WITHIN).await.unwrap());
            let account = read(&db, user).await;
            assert!(account.edited_small);
            assert!(account.lettered_body().is_none());
            assert!((account.body_mix() - now).abs() < f32::EPSILON, "{user}");
            let wrote = db.events_after(user, head, 10).await.unwrap();
            assert_eq!(wrote.len(), 2, "{user}");
            assert!(wrote[0].fact.marks_small());
            let said = body_in(&wrote[1].fact).unwrap();
            assert!((said.cake - cake).abs() < f32::EPSILON);
            let all = db.events_after(user, 0, 10).await.unwrap();
            assert_eq!(all[before[0].seq as usize - 1], before[0]);
            // Once, however often it is asked.
            assert!(!db.tell_within(user, TOLD_WITHIN).await.unwrap());
            assert_eq!(db.head(user).await.unwrap(), head + 2);
            // A phone updated since sends one it set before, with its letter.
            let late = body(&format!("{user}-late"), "m", 0.0, 0.0);
            db.push_events(user, vec![late]).await.unwrap();
            assert!((read(&db, user).await.body_mix() - 1.0).abs() < f32::EPSILON);
        }
    }

    /// Accounts that can't be written are left for the next start, each
    /// said, and everyone after them is told.
    #[tokio::test]
    async fn accounts_that_cant_be_written_stop_nobody_else() {
        let db = temp_db().await;
        // As many as are told at once, and first in their order.
        let stuck: Vec<String> = (0..AT_ONCE).map(|n| format!("a{n:02}")).collect();
        for user in stuck.iter().map(String::as_str).chain(["y", "z"]) {
            db.create_user_with_id(user, user).await.unwrap();
            let set = body(&format!("{user}-body"), "m", 0.0, 0.0);
            db.push_events(user, vec![set]).await.unwrap();
        }
        // Read, and held, but no longer written: its snapshot is garbled.
        for user in &stuck {
            read(&db, user).await;
            sqlx::query("UPDATE account_snapshots SET state = x'ff' WHERE user_id = ?")
                .bind(user)
                .execute(&db.write_pool)
                .await
                .unwrap();
        }
        let done = db.switch_within(Duration::from_millis(800)).await.unwrap();
        let waited = |(_, why): &(String, String)| why.starts_with("not written in");
        assert!(done.left.iter().all(waited), "{:?}", done.left.first());
        let mut left: Vec<String> = done.left.iter().map(|(user, _)| user.clone()).collect();
        left.sort();
        assert_eq!(left, stuck, "{:?}", done.left.first());
        assert_eq!((done.told, done.already), (2, 0));
        for user in ["y", "z"] {
            assert!(read(&db, user).await.edited_small);
        }
    }

    /// Nobody waits long to sign up, whatever holds the database.
    #[tokio::test]
    async fn signing_up_never_waits_for_the_switch() {
        let db = temp_db().await;
        db.create_user_with_id("new", "new").await.unwrap();
        let held = db.write_pool.begin_with("BEGIN IMMEDIATE").await.unwrap();
        let began = std::time::Instant::now();
        db.begin_small("new", Duration::from_millis(300)).await;
        assert!(began.elapsed() < Duration::from_secs(3));
        held.rollback().await.unwrap();
        db.switch_to_small_muscles().await.unwrap();
        assert!(read(&db, "new").await.edited_small);
    }

    /// What says the database was switched is there before any account is
    /// told, done, among the moves no older build knows.
    #[tokio::test]
    async fn the_database_keeps_that_it_was_switched() {
        let db = temp_db().await;
        assert!(!db.small_muscles_kept().await.unwrap());
        db.switch_to_small_muscles().await.unwrap();
        db.switch_to_small_muscles().await.unwrap();
        assert!(db.small_muscles_kept().await.unwrap());
        assert!(schlift_core::rewrite::STEPS.contains(&SMALL_MUSCLES));
    }
}
