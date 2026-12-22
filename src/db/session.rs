use super::*;
use rusqlite::OptionalExtension;
use std::collections::HashMap;
use std::sync::{Arc, Mutex, Weak};

use schlift_core::events::{Event, Fact};
use schlift_core::session::SHOWN_FOR_MS;

/// A user's row in the session they're in.
struct Membership {
    session_id: String,
    joined_at_ms: i64,
    /// Their workout in it; empty until they train.
    workout_id: String,
}

/// How long a request to join stays answerable.
pub const JOIN_REQUEST_TTL_MS: i64 = 120_000;

/// How often one person may ask another to train: once in this long.
pub const ASK_INTERVAL_MS: i64 = 30 * 60 * 1000;

/// Requests to join someone. They are answerable for two minutes, so they
/// live in memory: a restart drops at most a question someone asks again.
/// Beside them, when each person last asked each other one (for
/// [ASK_INTERVAL_MS]).
#[derive(Default)]
pub(super) struct JoinRequests(
    Mutex<HashMap<String, JoinRequest>>,
    Mutex<HashMap<(String, String), i64>>,
);

/// Why someone can't ask another to train just now.
#[derive(Debug, PartialEq, Eq)]
pub enum AskRefused {
    /// Their last ask is still waiting for an answer.
    Waiting,
    /// They asked within [ASK_INTERVAL_MS]: they may again at this time
    /// (unix ms).
    TooSoon { again_at_ms: i64 },
}

/// What someone shared with one person they trained with
/// ([`ServerDb::trained_with`]).
#[derive(Debug, Default)]
pub struct TrainedWith {
    pub sessions: std::collections::HashSet<String>,
    /// Their own workouts in those sessions, as far as the rows know.
    pub workouts: std::collections::HashSet<String>,
    /// When the two were first in a session together (unix ms).
    pub first_at_ms: i64,
}

struct JoinRequest {
    from: String,
    to: String,
    created_at_ms: i64,
}

/// A lock for each account someone else is sending a change to, or
/// whose access to it is being taken away, held across deciding and
/// placing: two sends can't both pass the core's caps, and a send decided
/// before access goes is placed before the withdrawal that follows it
/// (then withdrawn with the rest), or refused. Held weakly: an entry goes
/// once no one holds or waits for its lock.
#[derive(Default)]
pub(super) struct OwnerLocks(Mutex<HashMap<String, Weak<tokio::sync::Mutex<()>>>>);

impl JoinRequests {
    fn lock(&self) -> std::sync::MutexGuard<'_, HashMap<String, JoinRequest>> {
        self.0.lock().expect("join requests lock")
    }

    fn asked(&self) -> std::sync::MutexGuard<'_, HashMap<(String, String), i64>> {
        self.1.lock().expect("join asks lock")
    }
}

impl ServerDb {
    // ── Invite tokens ──

    /// The user's invite token: every user has one from sign-up.
    pub async fn get_invite_token(&self, user_id: &str) -> DbResult<Option<String>> {
        let token = sqlx::query_scalar("SELECT invite_token FROM users WHERE id = ?")
            .bind(user_id)
            .fetch_optional(&self.read_pool)
            .await?;
        Ok(token)
    }

    pub async fn lookup_user_by_invite_token(
        &self,
        invite_token: &str,
    ) -> DbResult<Option<String>> {
        let user_id = sqlx::query_scalar("SELECT id FROM users WHERE invite_token = ?")
            .bind(invite_token)
            .fetch_optional(&self.read_pool)
            .await?;
        Ok(user_id)
    }

    // ── Sessions ──

    /// Put the user in `session_id`. A session they were in before is left,
    /// and they're off show there. Coming back to a session they left
    /// counts as joining it now, with no workout in it yet; one they're
    /// still in is left as it was.
    pub async fn join_session(&self, session_id: &str, user_id: &str) -> DbResult<()> {
        let now = now_ms();
        let mut tx = self.write_pool.begin().await?;
        let left: Option<String> = sqlx::query_scalar(
            "UPDATE session_members SET left_at_ms = ?, ended_at_ms = 0
             WHERE user_id = ? AND left_at_ms = 0 AND session_id != ?
             RETURNING session_id",
        )
        .bind(now)
        .bind(user_id)
        .bind(session_id)
        .fetch_optional(&mut *tx)
        .await?;
        let already_in: bool = sqlx::query_scalar(
            "SELECT COUNT(*) > 0 FROM session_members
             WHERE session_id = ? AND user_id = ? AND left_at_ms = 0",
        )
        .bind(session_id)
        .bind(user_id)
        .fetch_one(&mut *tx)
        .await?;
        // Already in it, nothing is new: someone removed while in it isn't
        // a friend again for that.
        if !already_in {
            befriend_session(&mut tx, session_id, user_id, now).await?;
        }
        sqlx::query(
            "INSERT INTO session_members (session_id, user_id, joined_at_ms, left_at_ms)
             VALUES (?, ?, ?, 0)
             ON CONFLICT (session_id, user_id) DO UPDATE SET
               joined_at_ms = CASE WHEN left_at_ms = 0 THEN joined_at_ms ELSE excluded.joined_at_ms END,
               workout_id = CASE WHEN left_at_ms = 0 THEN workout_id ELSE '' END,
               left_at_ms = 0, ended_at_ms = 0",
        )
        .bind(session_id)
        .bind(user_id)
        .bind(now)
        .execute(&mut *tx)
        .await?;
        tx.commit().await?;
        if let Some(left) = left {
            self.notify(Topic::Session(left), Change::Session);
        }
        self.notify(Topic::User(user_id.to_string()), Change::Membership);
        self.notify(Topic::Session(session_id.to_string()), Change::Session);
        Ok(())
    }

    /// The user's workout ended: they're out of the session, their final
    /// state on show to the others a while (`SHOWN_FOR_MS`).
    pub async fn end_session(&self, session_id: &str, user_id: &str) -> DbResult<()> {
        self.stamp_left(session_id, user_id, "left_at_ms = ?1, ended_at_ms = ?1")
            .await
    }

    /// The user left the session: out of it and off show at once.
    pub async fn leave_session(&self, session_id: &str, user_id: &str) -> DbResult<()> {
        self.stamp_left(session_id, user_id, "left_at_ms = ?1")
            .await
    }

    async fn stamp_left(&self, session_id: &str, user_id: &str, set: &str) -> DbResult<()> {
        sqlx::query(sqlx::AssertSqlSafe(format!(
            "UPDATE session_members SET {set}
             WHERE session_id = ?2 AND user_id = ?3 AND left_at_ms = 0"
        )))
        .bind(now_ms())
        .bind(session_id)
        .bind(user_id)
        .execute(&self.write_pool)
        .await?;
        self.notify(Topic::User(user_id.to_string()), Change::Membership);
        self.notify(Topic::Session(session_id.to_string()), Change::Session);
        Ok(())
    }

    /// The session the user is in, while they still are: their workout in
    /// it, or before they have one their joining, is within
    /// `SHOWN_FOR_MS`. One they walked off from without ending, or
    /// joined and never trained in, they leave here, when it is first
    /// noticed, so nothing they do later is put in it.
    pub async fn get_user_current_session(&self, user_id: &str) -> DbResult<Option<String>> {
        let Some(member) = self.membership(user_id).await? else {
            return Ok(None);
        };
        let mut last = member.joined_at_ms;
        if !member.workout_id.is_empty() {
            let workout = self.workout_events(user_id, &member.workout_id).await?;
            last = last.max(workout.last().map_or(0, |e| e.at_ms));
        }
        if last > now_ms() - SHOWN_FOR_MS {
            return Ok(Some(member.session_id));
        }
        self.leave_session(&member.session_id, user_id).await?;
        Ok(None)
    }

    /// The session the user is in, idle or not: what leaving has to clean up.
    pub async fn get_user_session_pointer(&self, user_id: &str) -> DbResult<Option<String>> {
        Ok(self.membership(user_id).await?.map(|m| m.session_id))
    }

    /// The user's row in the session they're in, idle or not.
    async fn membership(&self, user_id: &str) -> DbResult<Option<Membership>> {
        self.reader.read(|c| {
            c.prepare_cached(
                "SELECT session_id, joined_at_ms, workout_id FROM session_members
                 WHERE user_id = ? AND left_at_ms = 0",
            )?
            .query_row([user_id], |r| {
                Ok(Membership {
                    session_id: r.get(0)?,
                    joined_at_ms: r.get(1)?,
                    workout_id: r.get(2)?,
                })
            })
            .optional()
        })
    }

    /// What a member's stored events say of their part in their session,
    /// which is one workout: the first they train in (start, put in the
    /// session, or do a set of) within `SHOWN_FOR_MS` of joining. Only
    /// that workout's events reach the others. Ending it takes the member
    /// out with it on show; throwing it away, or starting another, takes
    /// them out. One who first trains later than that is out of it first.
    /// A workout left open from earlier (nothing in it for
    /// `SHOWN_FOR_MS` before it is put in the session, ended or thrown
    /// away) stays the member's own: it is not under way, so it neither
    /// becomes theirs in the session nor takes them out of it.
    pub(super) async fn follow_session(&self, user_id: &str, events: &[Event]) -> DbResult<()> {
        let Some(mut member) = self.membership(user_id).await? else {
            return Ok(());
        };
        for event in events {
            let Some(workout) = event.workout_id() else {
                continue;
            };
            if member.workout_id.is_empty() {
                let trains = match &event.fact {
                    Fact::SessionSet(f) => f.session_id == member.session_id,
                    Fact::WorkoutStarted(_)
                    | Fact::SetStarted(_)
                    | Fact::SetCompleted(_)
                    | Fact::WorkoutEnded(_)
                    | Fact::WorkoutDiscarded(_) => true,
                    _ => false,
                };
                if !trains || !self.under_way(user_id, workout, event).await? {
                    continue;
                }
                if member.joined_at_ms <= now_ms() - SHOWN_FOR_MS {
                    return self.leave_session(&member.session_id, user_id).await;
                }
                self.put_workout_in_session(&member.session_id, user_id, workout)
                    .await?;
                member.workout_id = workout.to_string();
            }
            match &event.fact {
                _ if workout != member.workout_id => {
                    if matches!(event.fact, Fact::WorkoutStarted(_)) {
                        return self.leave_session(&member.session_id, user_id).await;
                    }
                }
                Fact::WorkoutEnded(_) => {
                    return self.end_session(&member.session_id, user_id).await;
                }
                Fact::WorkoutDiscarded(_) => {
                    return self.leave_session(&member.session_id, user_id).await;
                }
                _ => {}
            }
        }
        Ok(())
    }

    /// Whether `workout` is under way at `event`: a start or a set is, and
    /// otherwise its last event before `event`, putting it in a session
    /// aside, is within `SHOWN_FOR_MS` of it.
    async fn under_way(&self, user_id: &str, workout: &str, event: &Event) -> DbResult<bool> {
        if matches!(
            event.fact,
            Fact::WorkoutStarted(_) | Fact::SetStarted(_) | Fact::SetCompleted(_)
        ) {
            return Ok(true);
        }
        let events = self.workout_events(user_id, workout).await?;
        let last = events
            .iter()
            .take_while(|e| e.id != event.id)
            .filter(|e| !matches!(e.fact, Fact::SessionSet(_)))
            .last()
            .map_or(i64::MIN, |e| e.at_ms);
        Ok(last > event.at_ms - SHOWN_FOR_MS)
    }

    pub(crate) async fn put_workout_in_session(
        &self,
        session_id: &str,
        user_id: &str,
        workout_id: &str,
    ) -> DbResult<()> {
        sqlx::query(
            "UPDATE session_members SET workout_id = ?
             WHERE session_id = ? AND user_id = ? AND left_at_ms = 0 AND workout_id = ''",
        )
        .bind(workout_id)
        .bind(session_id)
        .bind(user_id)
        .execute(&self.write_pool)
        .await?;
        self.notify(Topic::Session(session_id.to_string()), Change::Session);
        Ok(())
    }

    /// Each member's workout in a session, by member: empty for one who
    /// has none in it yet.
    pub async fn session_workouts(&self, session_id: &str) -> DbResult<HashMap<String, String>> {
        let rows =
            sqlx::query("SELECT user_id, workout_id FROM session_members WHERE session_id = ?")
                .bind(session_id)
                .fetch_all(&self.read_pool)
                .await?;
        Ok(rows
            .into_iter()
            .map(|r| (r.get("user_id"), r.get("workout_id")))
            .collect())
    }

    /// Who is on show in a session, first to join first: (user, joined_at_ms,
    /// ended_at_ms). Those in it, and those whose workout ended it for them
    /// within `SHOWN_FOR_MS`. Whether each has gone idle, their phones
    /// work out from what they last recorded.
    pub async fn session_roster(&self, session_id: &str) -> DbResult<Vec<(String, i64, i64)>> {
        let rows = sqlx::query(
            "SELECT user_id, joined_at_ms, ended_at_ms FROM session_members
             WHERE session_id = ? AND (left_at_ms = 0 OR ended_at_ms > ?)
             ORDER BY joined_at_ms",
        )
        .bind(session_id)
        .bind(now_ms() - SHOWN_FOR_MS)
        .fetch_all(&self.read_pool)
        .await?;
        Ok(rows
            .into_iter()
            .map(|r| {
                (
                    r.get("user_id"),
                    r.get("joined_at_ms"),
                    r.get("ended_at_ms"),
                )
            })
            .collect())
    }

    /// When the member left the session; 0 while they're in it.
    #[cfg(test)]
    pub async fn session_member_left_at(&self, session_id: &str, user_id: &str) -> DbResult<i64> {
        let left = sqlx::query_scalar(
            "SELECT left_at_ms FROM session_members WHERE session_id = ? AND user_id = ?",
        )
        .bind(session_id)
        .bind(user_id)
        .fetch_one(&self.read_pool)
        .await?;
        Ok(left)
    }

    /// Something about a session's members changed that isn't their
    /// membership (a profile): its streams send it again.
    pub fn session_changed(&self, session_id: &str) {
        self.notify(Topic::Session(session_id.to_string()), Change::Session);
    }

    /// Push a member's joining `ms` into the past: idle tests.
    #[cfg(test)]
    pub async fn age_session_member(&self, user_id: &str, ms: i64) -> DbResult<()> {
        sqlx::query("UPDATE session_members SET joined_at_ms = joined_at_ms - ? WHERE user_id = ?")
            .bind(ms)
            .bind(user_id)
            .execute(&self.write_pool)
            .await?;
        Ok(())
    }

    /// `a` and `b` trained together once, a session both have left: they
    /// are friends.
    #[cfg(test)]
    pub async fn befriend(&self, a: &str, b: &str) -> DbResult<()> {
        let session = uuid::Uuid::new_v4().to_string();
        let now = now_ms();
        let mut tx = self.write_pool.begin().await?;
        for user in [a, b] {
            sqlx::query(
                "INSERT INTO session_members (session_id, user_id, joined_at_ms, left_at_ms)
                 VALUES (?1, ?2, ?3, ?3)",
            )
            .bind(&session)
            .bind(user)
            .bind(now)
            .execute(&mut *tx)
            .await?;
        }
        sqlx::query(
            "INSERT INTO friendships (user_a, user_b, made_at_ms)
             VALUES (MIN(?1, ?2), MAX(?1, ?2), ?3) ON CONFLICT DO NOTHING",
        )
        .bind(a)
        .bind(b)
        .bind(now)
        .execute(&mut *tx)
        .await?;
        tx.commit().await?;
        Ok(())
    }

    // ── Who trained together ──

    /// Every session the user has been in, mapped to the others who were in
    /// it, first to join first.
    pub async fn list_session_partner_ids(
        &self,
        user_id: &str,
    ) -> DbResult<HashMap<String, Vec<String>>> {
        let rows = sqlx::query(
            "SELECT m1.session_id, m2.user_id AS partner_id
             FROM session_members m1
             LEFT JOIN session_members m2
               ON m2.session_id = m1.session_id AND m2.user_id != m1.user_id
             WHERE m1.user_id = ?
             ORDER BY m2.joined_at_ms ASC",
        )
        .bind(user_id)
        .fetch_all(&self.read_pool)
        .await?;
        let mut sessions: HashMap<String, Vec<String>> = HashMap::new();
        for row in rows {
            let partners = sessions.entry(row.get("session_id")).or_default();
            if let Some(partner_id) = row.get::<Option<String>, _>("partner_id") {
                partners.push(partner_id);
            }
        }
        Ok(sessions)
    }

    /// The user's friends (`friendships`): (partner_id, sessions together,
    /// when they last started one together). Most recent first.
    pub async fn list_training_partners(&self, user_id: &str) -> DbResult<Vec<(String, i64, i64)>> {
        let rows = sqlx::query(
            "SELECT m2.user_id AS partner_id,
                    COUNT(DISTINCT m1.session_id) AS sessions_together,
                    MAX(m1.joined_at_ms) AS last_trained_at_ms
             FROM session_members m1
             JOIN session_members m2
               ON m2.session_id = m1.session_id AND m2.user_id != m1.user_id
             JOIN friendships f
               ON f.user_a = MIN(m1.user_id, m2.user_id)
              AND f.user_b = MAX(m1.user_id, m2.user_id)
             WHERE m1.user_id = ?
             GROUP BY m2.user_id
             ORDER BY last_trained_at_ms DESC",
        )
        .bind(user_id)
        .fetch_all(&self.read_pool)
        .await?;
        Ok(rows
            .into_iter()
            .map(|r| {
                (
                    r.get("partner_id"),
                    r.get("sessions_together"),
                    r.get("last_trained_at_ms"),
                )
            })
            .collect())
    }

    /// What `user` shared with each person they trained with, by that
    /// person: the sessions, `user`'s workouts in them, and when the two
    /// were first in one together.
    pub async fn trained_with(&self, user_id: &str) -> DbResult<HashMap<String, TrainedWith>> {
        let rows = sqlx::query(
            "SELECT m2.user_id AS partner_id, m1.session_id, m1.workout_id,
                    MAX(m1.joined_at_ms, m2.joined_at_ms) AS together_at_ms
             FROM session_members m1
             JOIN session_members m2
               ON m2.session_id = m1.session_id AND m2.user_id != m1.user_id
             WHERE m1.user_id = ?",
        )
        .bind(user_id)
        .fetch_all(&self.read_pool)
        .await?;
        let mut partners: HashMap<String, TrainedWith> = HashMap::new();
        for row in rows {
            let with = partners.entry(row.get("partner_id")).or_default();
            let at: i64 = row.get("together_at_ms");
            if with.first_at_ms == 0 || at < with.first_at_ms {
                with.first_at_ms = at;
            }
            with.sessions.insert(row.get("session_id"));
            let workout: String = row.get("workout_id");
            if !workout.is_empty() {
                with.workouts.insert(workout);
            }
        }
        Ok(partners)
    }

    /// A gym bro's words to `to`, for their phones' open streams now:
    /// kept nowhere, so a phone that isn't connected hears it only as a
    /// notification.
    pub fn send_motivation(&self, to: &str, motivation: schlift_core::pb::Motivation) {
        self.notify(
            Topic::User(to.to_string()),
            Change::Motivated(Arc::new(motivation)),
        );
    }

    /// `user` and `friend` are friends no more, for both, until they train
    /// together again: neither is on the other's list, sees the other's
    /// training, sends them changes or is told of them, and what either
    /// sent the other that still waits is withdrawn. If they are training
    /// together, `user` leaves. `user`'s invite link is replaced: `friend`
    /// has likely used it, and joining by it would make them friends again
    /// without `user` having a say.
    pub async fn remove_friend(&self, user: &str, friend: &str) -> DbResult<()> {
        // Training together now: the one who removes the other leaves the
        // session, and carries on alone.
        let mine = self.get_user_session_pointer(user).await?;
        if let Some(session) = mine {
            if self.get_user_session_pointer(friend).await?.as_ref() == Some(&session) {
                self.leave_session(&session, user).await?;
            }
        }
        let mut tx = self.write_pool.begin().await?;
        sqlx::query("DELETE FROM friendships WHERE user_a = MIN(?1, ?2) AND user_b = MAX(?1, ?2)")
            .bind(user)
            .bind(friend)
            .execute(&mut *tx)
            .await?;
        sqlx::query(
            "DELETE FROM friend_alerts
             WHERE (user_id = ?1 AND friend_id = ?2) OR (user_id = ?2 AND friend_id = ?1)",
        )
        .bind(user)
        .bind(friend)
        .execute(&mut *tx)
        .await?;
        sqlx::query(
            "DELETE FROM shared_workouts
             WHERE (from_id = ?1 AND to_id = ?2) OR (from_id = ?2 AND to_id = ?1)",
        )
        .bind(user)
        .bind(friend)
        .execute(&mut *tx)
        .await?;
        sqlx::query("UPDATE users SET invite_token = ? WHERE id = ?")
            .bind(uuid::Uuid::new_v4().to_string())
            .bind(user)
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
        self.withdraw_join_requests(user, friend);
        let mine = self.access_removed(user, friend).await;
        let theirs = self.access_removed(friend, user).await;
        mine.and(theirs)
    }

    /// `owner`'s lock for changes others send them, held until the guard
    /// drops ([`OwnerLocks`]).
    pub async fn lock_owner(&self, owner: &str) -> tokio::sync::OwnedMutexGuard<()> {
        let lock = {
            let mut locks = self.owner_locks.0.lock().expect("owner locks");
            match locks.get(owner).and_then(Weak::upgrade) {
                Some(lock) => lock,
                None => {
                    locks.retain(|_, lock| lock.strong_count() > 0);
                    let lock = Arc::new(tokio::sync::Mutex::new(()));
                    locks.insert(owner.to_string(), Arc::downgrade(&lock));
                    lock
                }
            }
        };
        lock.lock_owned().await
    }

    /// `owner` no longer lets `editor` in: what `editor` sent them that
    /// still waits is withdrawn (decided in the core, recorded in the
    /// owner's account), and `editor`'s assistants' streams of the owner
    /// end now, even if the withdrawal failed.
    pub(super) async fn access_removed(&self, owner: &str, editor: &str) -> DbResult<()> {
        let withdrawn = self.withdraw_sent(owner, editor).await;
        self.notify(
            Topic::User(owner.to_string()),
            Change::AccessRemoved(editor.to_string()),
        );
        withdrawn
    }

    /// What `editor` sent `owner` that still waits, withdrawn, under the
    /// owner's lock: a send placed after this was refused.
    async fn withdraw_sent(&self, owner: &str, editor: &str) -> DbResult<()> {
        let _held = self.lock_owner(owner).await;
        let mut account = self.read_account(owner, Clone::clone).await?;
        let mut call = schlift_core::api::Call::new(
            &mut account,
            crate::time::now_ms(),
            uuid::Uuid::new_v4().to_string(),
        );
        let withdrawn = call
            .withdraw_changes(&format!("person:{editor}"))
            .map_err(|e| e.to_string())?;
        if withdrawn > 0 {
            let events = std::mem::take(&mut call.events);
            self.push_events(owner, events).await?;
        }
        Ok(())
    }

    /// Whether `me` may act for `owner`: they are the same person, or
    /// friends ([`Self::are_friends`]). What every assistant tool call and
    /// live stream for someone checks, each time.
    pub async fn can_act_for(&self, me: &str, owner: &str) -> DbResult<bool> {
        if me == owner {
            return Ok(true);
        }
        self.are_friends(owner, me).await
    }

    /// Whether `a` and `b` are friends (`friendships`): each may see the
    /// other's training and send them changes.
    pub async fn are_friends(&self, a: &str, b: &str) -> DbResult<bool> {
        let friends: bool = sqlx::query_scalar(
            "SELECT COUNT(*) > 0 FROM friendships
             WHERE user_a = MIN(?1, ?2) AND user_b = MAX(?1, ?2)",
        )
        .bind(a)
        .bind(b)
        .fetch_one(&self.read_pool)
        .await?;
        Ok(friends)
    }

    /// The workouts `from` has shared with each friend, by the friend.
    pub async fn shared_workouts(&self, from: &str) -> DbResult<HashMap<String, Vec<String>>> {
        let rows: Vec<(String, String)> = sqlx::query_as(
            "SELECT to_id, template_id FROM shared_workouts WHERE from_id = ?
             ORDER BY to_id, at_ms",
        )
        .bind(from)
        .fetch_all(&self.read_pool)
        .await?;
        let mut shared: HashMap<String, Vec<String>> = HashMap::new();
        for (to, template) in rows {
            shared.entry(to).or_default().push(template);
        }
        Ok(shared)
    }

    /// Whether `from` has shared this workout with `to` already.
    pub async fn has_shared(&self, from: &str, to: &str, template_id: &str) -> DbResult<bool> {
        let shared = sqlx::query_scalar(
            "SELECT COUNT(*) > 0 FROM shared_workouts
             WHERE from_id = ? AND to_id = ? AND template_id = ?",
        )
        .bind(from)
        .bind(to)
        .bind(template_id)
        .fetch_one(&self.read_pool)
        .await?;
        Ok(shared)
    }

    /// `from` shared this workout with `to`; nothing if they stopped being
    /// friends meanwhile.
    pub async fn record_shared(&self, from: &str, to: &str, template_id: &str) -> DbResult<()> {
        sqlx::query(
            "INSERT INTO shared_workouts (from_id, to_id, template_id, at_ms)
             SELECT ?1, ?2, ?3, ?4 FROM friendships
             WHERE user_a = MIN(?1, ?2) AND user_b = MAX(?1, ?2)
             ON CONFLICT DO NOTHING",
        )
        .bind(from)
        .bind(to)
        .bind(template_id)
        .bind(now_ms())
        .execute(&self.write_pool)
        .await?;
        Ok(())
    }

    /// The user's friends' ids.
    pub async fn friends_of(&self, user: &str) -> DbResult<Vec<String>> {
        Ok(sqlx::query_scalar(
            "SELECT user_b FROM friendships WHERE user_a = ?1
             UNION ALL
             SELECT user_a FROM friendships WHERE user_b = ?1",
        )
        .bind(user)
        .fetch_all(&self.read_pool)
        .await?)
    }

    /// Whether `a` and `b` are in the same session now (a read: no one
    /// idle is moved out by it).
    pub async fn in_same_session(&self, a: &str, b: &str) -> DbResult<bool> {
        let (Some(a), Some(b)) = (self.membership(a).await?, self.membership(b).await?) else {
            return Ok(false);
        };
        Ok(a.session_id == b.session_id)
    }

    // ── Join requests (request / approve to train together) ──

    /// A request from `from` to `to`, unless one of theirs is still
    /// waiting or they asked within [ASK_INTERVAL_MS]. Returns when it was
    /// made (unix ms).
    pub async fn create_join_request(
        &self,
        request_id: &str,
        from: &str,
        to: &str,
    ) -> DbResult<Result<i64, AskRefused>> {
        let now = now_ms();
        let mut requests = self.join_requests.lock();
        // Expired ones go.
        requests.retain(|_, r| r.created_at_ms >= now - JOIN_REQUEST_TTL_MS);
        if requests.values().any(|r| r.from == from && r.to == to) {
            return Ok(Err(AskRefused::Waiting));
        }
        let mut asked = self.join_requests.asked();
        asked.retain(|_, at| *at >= now - ASK_INTERVAL_MS);
        let pair = (from.to_string(), to.to_string());
        if let Some(at) = asked.get(&pair) {
            return Ok(Err(AskRefused::TooSoon {
                again_at_ms: at + ASK_INTERVAL_MS,
            }));
        }
        asked.insert(pair, now);
        drop(asked);
        requests.insert(
            request_id.to_string(),
            JoinRequest {
                from: from.to_string(),
                to: to.to_string(),
                created_at_ms: now,
            },
        );
        drop(requests);
        self.notify(Topic::User(to.to_string()), Change::JoinRequests);
        Ok(Ok(now))
    }

    /// Requests to `to` made at or after `since` (unix ms):
    /// (request_id, from, created_at_ms), most recent first.
    pub async fn list_incoming_join_requests(
        &self,
        to: &str,
        since: i64,
    ) -> DbResult<Vec<(String, String, i64)>> {
        let mut out: Vec<(String, String, i64)> = self
            .join_requests
            .lock()
            .iter()
            .filter(|(_, r)| r.to == to && r.created_at_ms >= since)
            .map(|(id, r)| (id.clone(), r.from.clone(), r.created_at_ms))
            .collect();
        out.sort_by_key(|(_, _, created_at_ms)| std::cmp::Reverse(*created_at_ms));
        Ok(out)
    }

    /// A request's (from, to), if it was made at or after `since`.
    pub async fn get_join_request(
        &self,
        request_id: &str,
        since: i64,
    ) -> DbResult<Option<(String, String)>> {
        Ok(self
            .join_requests
            .lock()
            .get(request_id)
            .filter(|r| r.created_at_ms >= since)
            .map(|r| (r.from.clone(), r.to.clone())))
    }

    pub async fn delete_join_request(&self, request_id: &str) -> DbResult<()> {
        let removed = self.join_requests.lock().remove(request_id);
        if let Some(request) = removed {
            self.notify(Topic::User(request.to), Change::JoinRequests);
        }
        Ok(())
    }

    /// What either of `a` and `b` asked the other goes.
    fn withdraw_join_requests(&self, a: &str, b: &str) {
        let mut asked = Vec::new();
        self.join_requests.lock().retain(|_, r| {
            let theirs = (r.from == a && r.to == b) || (r.from == b && r.to == a);
            if theirs {
                asked.push(r.to.clone());
            }
            !theirs
        });
        for to in asked {
            self.notify(Topic::User(to), Change::JoinRequests);
        }
    }

    /// Requests a deleted account made or was asked. Those it asked hear
    /// that its requests are gone.
    pub(super) fn forget_join_requests(&self, user_id: &str) {
        let mut asked = Vec::new();
        self.join_requests.lock().retain(|_, r| {
            if r.from == user_id {
                asked.push(r.to.clone());
            }
            r.from != user_id && r.to != user_id
        });
        self.join_requests
            .asked()
            .retain(|(from, to), _| from != user_id && to != user_id);
        for to in asked {
            self.notify(Topic::User(to), Change::JoinRequests);
        }
    }

    /// Push `from`'s last ask of `to` `ms` into the past: interval tests.
    #[cfg(test)]
    pub fn age_ask(&self, from: &str, to: &str, ms: i64) {
        if let Some(at) = self
            .join_requests
            .asked()
            .get_mut(&(from.to_string(), to.to_string()))
        {
            *at -= ms;
        }
    }

    /// Push a join request's creation `ms` into the past: expiry tests.
    #[cfg(test)]
    pub async fn age_join_request(&self, request_id: &str, ms: i64) -> DbResult<()> {
        if let Some(request) = self.join_requests.lock().get_mut(request_id) {
            request.created_at_ms -= ms;
        }
        Ok(())
    }
}

/// `user` joins `session`, at `at_ms`: friends with everyone in it now
/// (again, for any pair that had removed each other). Not with those who
/// left before: the two never trained together.
async fn befriend_session(
    tx: &mut sqlx::Transaction<'_, sqlx::Sqlite>,
    session: &str,
    user: &str,
    at_ms: i64,
) -> DbResult<()> {
    sqlx::query(
        "INSERT INTO friendships (user_a, user_b, made_at_ms)
         SELECT MIN(?1, user_id), MAX(?1, user_id), ?3
         FROM session_members
         WHERE session_id = ?2 AND user_id != ?1 AND left_at_ms = 0
         ON CONFLICT (user_a, user_b) DO NOTHING",
    )
    .bind(user)
    .bind(session)
    .bind(at_ms)
    .execute(&mut **tx)
    .await?;
    Ok(())
}
