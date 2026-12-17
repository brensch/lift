//! One account in memory: the events it holds unwritten, where its
//! snapshot is, and what is on show of its workouts for partners.

use super::*;

/// How long an account keeps the ids it just wrote in memory: a push may
/// land after the write of the same events, sent again on a new stream
/// that opened before it.
const WRITTEN_LATELY: Duration = Duration::from_secs(300);

/// One account, in memory.
#[derive(Default)]
pub(super) struct Log {
    pub(super) loaded: bool,
    /// The account exists (a push to one deleted, or never made, fails).
    pub(super) exists: bool,
    /// The last seq written: the snapshot's.
    pub(super) head: i64,
    /// The id of the event at `head`.
    pub(super) last_id: String,
    /// Its snapshot is by these rules (else it is folded again from the
    /// files when next needed).
    pub(super) snapshot_ours: bool,
    /// Pushed, not yet written: in order.
    pub(super) unacked: Vec<Arc<Event>>,
    /// Taken by the write under way, before everything in `unacked`: still
    /// the account's, so that a read meanwhile doesn't miss them.
    pub(super) writing: Vec<Arc<Event>>,
    /// The ids of both.
    pub(super) unacked_ids: HashSet<String>,
    /// The ids written within `WRITTEN_LATELY`, and when the last were.
    pub(super) lately: HashSet<String>,
    pub(super) lately_at: Option<Instant>,
    /// Bytes `unacked` holds, roughly.
    pub(super) bytes: usize,
    /// The workout under way (its id, or empty): from the snapshot, then
    /// the events held. While there is one, the account waits for its end.
    pub(super) active: String,
    /// When the oldest unacked event came.
    pub(super) since: Option<Instant>,
    /// Writes waiting on this account's next write (a write no phone holds).
    pub(super) waiters: Vec<oneshot::Sender<Vec<Event>>>,
    /// Workouts written recently whose owner is in a session: what a
    /// partner who appears later is sent of them, until `SHOWN_FOR_MS`.
    pub(super) shown: Vec<(String, i64, Vec<Arc<Event>>)>,
    pub(super) last_used: Option<Instant>,
}

impl Log {
    /// Whether the account has it, as far as memory knows.
    pub(super) fn has(&self, id: &str) -> bool {
        self.unacked_ids.contains(id) || self.lately.contains(id)
    }

    /// Lets go of the ids written a while ago.
    pub(super) fn forget_lately(&mut self) {
        if self
            .lately_at
            .is_some_and(|at| at.elapsed() > WRITTEN_LATELY)
        {
            self.lately = HashSet::new();
            self.lately_at = None;
        }
    }

    /// Every event not known to be written, in order.
    pub(super) fn held(&self) -> impl Iterator<Item = &Arc<Event>> {
        self.writing.iter().chain(&self.unacked)
    }

    /// The shared events of a workout, from those held unacked and shown;
    /// None when what is shown of it doesn't reach back to its start (the
    /// server started since, or it was written before its owner was in a
    /// session), so the rest is in the files.
    pub(super) fn workout(&self, workout_id: &str) -> Option<Vec<Event>> {
        let shown = self.shown.iter().find(|(w, _, _)| w == workout_id);
        let started = |e: &Arc<Event>| e.id == workout_id;
        let whole = shown.is_some_and(|(_, _, events)| events.iter().any(started))
            || self.held().any(started);
        if !whole {
            return None;
        }
        let mut events: Vec<Event> = shown
            .into_iter()
            .flat_map(|(_, _, e)| e.iter().map(|e| (**e).clone()))
            .collect();
        events.extend(
            self.held()
                .filter(|e| e.workout_id() == Some(workout_id) && shared_with_partners(&e.fact))
                .map(|e| (**e).clone()),
        );
        Some(events)
    }

    /// Of events just written, each workout's shared ones added to what is
    /// shown of it (a workout under way is written in pieces: whenever
    /// something else of the account must be written at once).
    pub(super) fn show(&mut self, written: &[Event], now: i64) {
        for event in written {
            let Some(workout) = event.workout_id() else {
                continue;
            };
            if !shared_with_partners(&event.fact) {
                continue;
            }
            let event = Arc::new(event.clone());
            match self.shown.iter_mut().find(|(w, _, _)| w == workout) {
                Some((_, until, events)) => {
                    *until = now + SHOWN_FOR_MS;
                    if !events.iter().any(|e| e.id == event.id) {
                        events.push(event);
                    }
                }
                None => self
                    .shown
                    .push((workout.to_string(), now + SHOWN_FOR_MS, vec![event])),
            }
        }
    }

    /// A workout's shared events as the files hold them (`written`, read
    /// with this log unlocked), joined with what was shown of it (some
    /// perhaps written since the files were read), shown from now on; then
    /// those held unacked.
    pub(super) fn found(&mut self, workout_id: &str, written: Vec<Event>, now: i64) -> Vec<Event> {
        let mut events: Vec<Arc<Event>> = written.into_iter().map(Arc::new).collect();
        if let Some(at) = self.shown.iter().position(|(w, _, _)| w == workout_id) {
            let (_, _, shown) = self.shown.remove(at);
            for event in shown {
                if !events.iter().any(|e| e.id == event.id) {
                    events.push(event);
                }
            }
        }
        events.sort_by_key(|e| e.seq);
        self.shown
            .push((workout_id.to_string(), now + SHOWN_FOR_MS, events.clone()));
        self.workout(workout_id).unwrap_or_else(|| {
            // No start in the files either (the workout isn't this
            // account's): what there is.
            events.iter().map(|e| (**e).clone()).collect()
        })
    }
}
