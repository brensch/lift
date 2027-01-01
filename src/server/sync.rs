use super::*;
use crate::db::ledger::LONG_AGO_MS;
use crate::db::{Change, Topic};
use schlift_core::events::{Event, Fact};
use schlift_core::session::shared_with_partners;
use schlift_core::sync::{pack, unpack_push};
use std::collections::HashMap;
use std::time::{Duration, Instant};
use tokio::sync::{broadcast, mpsc};
use tokio_stream::wrappers::ReceiverStream;
use tonic::Streaming;

// ── Sync Service ──
//
// One stream per connected device. It opens with the last seq the device
// holds; down go the account's events after it, in chunks, then every new one
// as it is stored, whichever device it came from. Up go the device's own
// events, which are given their places (once each, by id) and come back down
// with the others, and heartbeats, answered with the head. Also down, on
// connect and whenever they change: the caller's session (who else is in it)
// and requests to join them, whole; on connect the template library, which
// coupled templates follow. And for each session partner, their workout in
// the session as events: the workout so far when they first appear (or it
// first does), then each event of it as they record it, and nothing of any
// other workout of theirs. The phone folds those (schlift_core::session);
// the server keeps nothing of where anyone is up to.

/// Events per message down: a whole account's history arrives in pieces.
const EVENTS_PER_MESSAGE: i64 = 500;

/// How long a stream sends what it is told without asking again whether its
/// login is still good: an expired login sends nothing more after this.
/// (Signing out and deleting the account are told at once, as
/// `Change::SignedOut`.) Short in tests, so expiry can be seen.
/// Besides at its login's expiry, a stream checks it is still signed in at
/// least this often: signing out and deletion are told to it at once, so
/// this only bounds how long anything else that ends a login goes unseen.
/// Every open app's stream does it, so not often. Short in tests.
const RECHECK_SIGNED_IN: Duration = Duration::from_secs(if cfg!(test) { 1 } else { 1800 });

// What one event in a push may hold (the batch's size and event count are
// limited as it is decoded, in schlift_core::sync). Far above anything a
// phone records; past them the push is refused whole.
/// A workout's heart rate is one event: a reading a second for over a day.
const MAX_HEART_RATE_SAMPLES_PER_EVENT: usize = 100_000;
const MAX_IMPORTED_WORKOUTS: usize = 10_000;
const MAX_ID_BYTES: usize = 128;
const MAX_IMPORTED_HEART_RATE_SAMPLES: usize = 2_000_000;

/// Refuse a push larger than any phone makes, or holding an event that
/// would not read back once stored (a number past f32's range reads as
/// infinity, which is stored as `null`): every later read of the account,
/// and each partner's stream, would fail on it.
fn check_push(events: &[Event]) -> ServerResult<()> {
    let too_big = |what: &str, limit: usize| -> ServerResult<()> {
        Err(Status::invalid_argument(format!("push too large: more than {limit} {what}")).into())
    };
    for event in events {
        // Ids are the app's uuids (and a few longer made-up ones): never a
        // phone's choice of size, as they are held, written and logged.
        if event.id.len() > MAX_ID_BYTES
            || event.workout_id().is_some_and(|w| w.len() > MAX_ID_BYTES)
        {
            return Err(Status::invalid_argument("an event's id is too long").into());
        }
        if !event.reads_back() {
            return Err(Status::invalid_argument(format!(
                "event {} holds a number that can't be stored",
                event.id
            ))
            .into());
        }
        if !event.plans_are_sane() {
            return Err(Status::invalid_argument(format!(
                "event {} holds a plan no app makes",
                event.id
            ))
            .into());
        }
        match &event.fact {
            Fact::HeartRateRecorded(recorded)
                if recorded.bpm_changes.len() > MAX_HEART_RATE_SAMPLES_PER_EVENT =>
            {
                return too_big(
                    "heart-rate samples in one event",
                    MAX_HEART_RATE_SAMPLES_PER_EVENT,
                );
            }
            Fact::HistoryImported(import) => {
                if import.workouts.len() > MAX_IMPORTED_WORKOUTS {
                    return too_big("imported workouts", MAX_IMPORTED_WORKOUTS);
                }
                let samples: usize = import.workouts.iter().map(|w| w.heart_rate.len()).sum();
                if samples > MAX_IMPORTED_HEART_RATE_SAMPLES {
                    return too_big(
                        "imported heart-rate samples",
                        MAX_IMPORTED_HEART_RATE_SAMPLES,
                    );
                }
            }
            _ => {}
        }
    }
    Ok(())
}

#[derive(Clone)]
pub struct ServerSyncService {
    pub db: ServerDb,
}

impl ServerSyncService {
    pub fn new(db: ServerDb) -> Self {
        Self { db }
    }
}

type SyncResult = Result<SyncResponse, Status>;

#[tonic::async_trait]
impl SyncService for ServerSyncService {
    type SyncStream = Pin<Box<dyn futures_util::Stream<Item = SyncResult> + Send>>;

    async fn sync(
        &self,
        request: Request<Streaming<SyncRequest>>,
    ) -> Result<Response<Self::SyncStream>, Status> {
        // The inbound stream can't be held across an await (it isn't Sync):
        // authenticate on the headers alone.
        let (metadata, extensions, inbound) = request.into_parts();
        let headers = Request::from_parts(metadata, extensions, ());
        // The login found good here stands until it expires or the stream is
        // told it ended: the open doesn't check it again.
        let (user_id, valid_until) = authed_login(&headers, &self.db).await?;
        let token = session_token(&headers).unwrap_or_default().to_string();
        info!(rpc = "Sync", %user_id, "open");
        // Watching before the first send, so nothing between is missed.
        let changes = self.db.watch(Topic::User(user_id.clone()));
        // Boxed: the channel's slots are allocated up front, 32 of them,
        // and a response is 176 bytes; a million idle streams hold the slots.
        let (tx, rx) = mpsc::channel::<Box<SyncResult>>(16);
        let db = self.db.clone();
        tokio::spawn(async move {
            let mut stream = Stream {
                db,
                user_id,
                token,
                tx,
                session: None,
                partners: HashMap::new(),
                workouts: HashMap::new(),
                sent: 0,
                last_session: None,
                last_requests: None,
                checked: Instant::now(),
                valid_until,
                caught_up: Default::default(),
                by_events: false,
                pushed: false,
                untold: Default::default(),
            };
            if let Err(error) = stream.run(inbound, changes).await {
                let _ = stream.tx.send(Box::new(Err(error.into()))).await;
            }
            info!(rpc = "Sync", user_id = %stream.user_id, "closed");
        });
        Ok(Response::new(Box::pin(Unboxed(ReceiverStream::new(rx)))))
    }
}

/// A stream's responses, out of the boxes they were queued in.
struct Unboxed(ReceiverStream<Box<SyncResult>>);

impl futures_util::Stream for Unboxed {
    type Item = SyncResult;

    fn poll_next(
        mut self: Pin<&mut Self>,
        cx: &mut std::task::Context<'_>,
    ) -> std::task::Poll<Option<SyncResult>> {
        match futures_util::StreamExt::poll_next_unpin(&mut self.0, cx) {
            std::task::Poll::Ready(Some(queued)) => std::task::Poll::Ready(Some(*queued)),
            std::task::Poll::Ready(None) => std::task::Poll::Ready(None),
            std::task::Poll::Pending => std::task::Poll::Pending,
        }
    }
}

struct Stream {
    db: ServerDb,
    user_id: String,
    /// The session the stream was opened with: signing out, expiry or
    /// deleting the account ends it, and the stream with it: checked as
    /// soon as a sign-out or deletion is told, and otherwise at most
    /// `RECHECK_SIGNED_IN` before anything is taken or sent.
    token: String,
    tx: mpsc::Sender<Box<SyncResult>>,
    /// The session the user's pointer named when the session was last sent,
    /// and its changes: the only session whose changes concern this stream.
    session: Option<(String, broadcast::Receiver<Change>)>,
    /// The partners in that session, and their accounts' changes: whose
    /// workout events go down this stream.
    partners: HashMap<String, broadcast::Receiver<Change>>,
    /// Each partner's workout in the session (empty before they have one):
    /// the only one of theirs whose events go down this stream.
    workouts: HashMap<String, String>,
    /// The last seq sent down.
    sent: i64,
    /// What was last sent, so an unchanged view isn't sent again.
    last_session: Option<Session>,
    last_requests: Option<GetJoinRequestsResponse>,
    /// When the login was last found good.
    checked: Instant,
    /// When its login expires (Unix seconds), as last checked.
    valid_until: i64,
    /// The ids of the events this stream sent the device as it caught up:
    /// placed already, so the device's push of one (it lost the ack, and
    /// pushed before it heard them all) is turned away here, however far
    /// back the ledger's own check reaches.
    caught_up: std::collections::HashSet<String>,
    /// Catches up on events from the files, not on the account whole: an
    /// app folding by other rules than this server's (a release on its way
    /// out, or on its way in), which folds them itself.
    by_events: bool,
    /// The device has pushed on this stream, or opened current: what it
    /// pushes from here needs no check against what was written while it
    /// was away.
    pushed: bool,
    /// The ids the device pushed on this stream that it hasn't been told
    /// are placed. The account sent whole covers those written meanwhile,
    /// and passes over their own message: it names them, or the device would
    /// keep them waiting and send them again once no one remembers them.
    untold: std::collections::HashSet<String>,
}

/// The most events a stream has waiting that are surely among the latest ids
/// a snapshot keeps (2,000) once written; past it every id is looked at.
const UNTOLD_IN_LATEST: usize = 1_000;

/// The phone hung up.
struct Closed;

/// What a stream woke for.
enum Woke {
    Up(Result<Option<SyncRequest>, Status>),
    Mine(Result<Change, broadcast::error::RecvError>),
    Session(Result<Change, broadcast::error::RecvError>),
    Partner(String, Result<Change, broadcast::error::RecvError>),
}

impl Stream {
    async fn run(
        &mut self,
        mut inbound: Streaming<SyncRequest>,
        mut changes: broadcast::Receiver<Change>,
    ) -> ServerResult<()> {
        // Boxed, as is each wake's work below: a stream spends nearly all
        // its life waiting, and an unboxed future is as large as its
        // largest await (reading the account, a session, a push: kilobytes),
        // held by every idle stream. Boxed, that is allocated only while
        // the work runs, and an idle stream holds just the wait.
        if Box::pin(self.open(&mut inbound)).await?.is_err() {
            return Ok(());
        }
        loop {
            // In order: the account's own changes before its session's, so
            // what was told first is sent first (its events, then the view
            // they changed), then the phone.
            let woke = tokio::select! {
                biased;
                change = changes.recv() => Woke::Mine(change),
                change = async {
                    match &mut self.session {
                        Some((_, session)) => session.recv().await,
                        None => std::future::pending().await,
                    }
                } => Woke::Session(change),
                (partner, change) = async {
                    if self.partners.is_empty() {
                        return std::future::pending().await;
                    }
                    let heard = self.partners.iter_mut().map(|(partner, changes)| {
                        Box::pin(async move { (partner.clone(), changes.recv().await) })
                    });
                    futures_util::future::select_all(heard).await.0
                } => Woke::Partner(partner, change),
                up = inbound.message() => Woke::Up(up),
            };
            if Box::pin(self.answer(woke)).await?.is_err() {
                return Ok(());
            }
        }
    }

    /// The device says what it holds; it gets the rest.
    async fn open(
        &mut self,
        inbound: &mut Streaming<SyncRequest>,
    ) -> ServerResult<Result<(), Closed>> {
        let open = match inbound.message().await {
            Ok(Some(SyncRequest {
                kind: Some(sync_request::Kind::Open(open)),
            })) => open,
            Ok(Some(_)) => {
                return Err(Status::invalid_argument("the stream opens with open").into())
            }
            Ok(None) | Err(_) => return Ok(Err(Closed)),
        };
        // An app folding by other rules than this server's can't read the
        // account whole (a snapshot is this core's), but folds events like
        // any: it gets those. `MIN_APP_VERSION` is what turns an old app
        // away.
        let other_rules = open.fold != schlift_core::FOLD;
        self.by_events = other_rules;
        self.sent = open.after_seq.max(0);
        let (head, last_id) = self
            .db
            .last_written(&self.user_id)
            .await
            .map_err(internal_error)?;
        if self.by_events {
            // The events it lacks, from the files.
            if self.sent > head {
                let message = schlift::workout::v1::Events {
                    packed: Vec::new(),
                    head,
                };
                let _ = self.send(sync_response::Kind::Events(message)).await;
                return Ok(Err(Closed));
            }
            // One holding another event where this server has its last
            // (the account was put back from elsewhere) can only start
            // again from the account whole, which it can't read: it
            // updates.
            if self.sent > 0 && !open.last_id.is_empty() {
                let held = if self.sent == head {
                    last_id
                } else {
                    self.db
                        .events_after(&self.user_id, self.sent - 1, 1)
                        .await
                        .map_err(internal_error)?
                        .first()
                        .map(|e| e.id.clone())
                        .unwrap_or_default()
                };
                if held != open.last_id {
                    return Err(Status::failed_precondition("app_update_required").into());
                }
            }
            if let Err(closed) = self.send_events(true).await? {
                return Ok(Err(closed));
            }
        } else {
            // Where it is: current (the same last event), or not, when it
            // gets the account whole and which of its pending the account
            // holds already. Nothing is read from the event files.
            let current = self.sent == head
                && (head == 0 || open.last_id.is_empty() || open.last_id == last_id);
            // A device current at the open holds the head: nothing it has
            // pending can have been written (that would be past its head),
            // so its first push isn't checked against what was.
            self.pushed = current;
            let sent = if current {
                let message = schlift::workout::v1::Events {
                    packed: Vec::new(),
                    head,
                };
                self.send(sync_response::Kind::Events(message)).await
            } else {
                // One that opens from nothing with events waiting may have
                // brought them in from an export, of any age.
                self.send_account(&open.pending_ids, self.sent == 0).await?
            };
            if let Err(closed) = sent {
                return Ok(Err(closed));
            }
        }
        match self.send_session().await? {
            Ok(()) => self.send_requests().await,
            closed => Ok(closed),
        }
    }

    /// What a wake calls for: sent down, or the phone gone.
    async fn answer(&mut self, woke: Woke) -> ServerResult<Result<(), Closed>> {
        // A login that expired since it was last checked sends nothing
        // more: not the account's other devices' events, nor a
        // partner's. (Signing out is heard at once, as a change, unless
        // the stream fell behind and missed it.)
        let stale = self.signed_in_stale();
        if matches!(woke, Woke::Mine(Err(_))) || (stale && !matches!(woke, Woke::Up(_))) {
            self.ensure_signed_in().await?;
        }
        Ok(match woke {
            Woke::Up(Ok(Some(up))) => self.receive(up).await?,
            // The phone closed its side, or the link died.
            Woke::Up(Ok(None) | Err(_)) => Err(Closed),
            Woke::Mine(Ok(change)) => self.changed(&change).await?,
            // Missed some: send everything again.
            Woke::Mine(Err(_)) if !self.by_events => match self.send_account(&[], false).await? {
                Ok(()) => match self.send_session().await? {
                    Ok(()) => self.send_requests().await?,
                    closed => closed,
                },
                closed => closed,
            },
            Woke::Mine(Err(_)) => match self.send_events(false).await? {
                Ok(()) => match self.send_session().await? {
                    Ok(()) => self.send_requests().await?,
                    closed => closed,
                },
                closed => closed,
            },
            Woke::Session(change) => {
                if change.is_err() {
                    // Missed some, or (never, while watched) no longer
                    // told: watch afresh and send it whole.
                    self.session = None;
                }
                self.send_session().await?
            }
            // A partner's events as they push them, before they're
            // stored; stored, they were sent already.
            Woke::Partner(partner, Ok(Change::Live(events))) => {
                self.send_partner(&partner, &events, false).await
            }
            Woke::Partner(_, Ok(_)) => Ok(()),
            // Missed some of theirs: their workout so far, again.
            Woke::Partner(partner, Err(_)) => {
                self.partners
                    .insert(partner.clone(), self.db.watch(Topic::User(partner.clone())));
                self.send_partner_whole(&partner).await?
            }
        })
    }

    /// The account whole, as written, and which of the device's `pending`
    /// events, and of those it pushed on this stream, it holds already
    /// (`any`: however long ago they were written); events placed after it
    /// follow.
    async fn send_account(
        &mut self,
        pending: &[String],
        any: bool,
    ) -> ServerResult<Result<(), Closed>> {
        let (snapshot, seq, last_id) = self
            .db
            .snapshot_now(&self.user_id)
            .await
            .map_err(internal_error)?;
        let mut asked = pending.to_vec();
        let named: std::collections::HashSet<&String> = pending.iter().collect();
        asked.extend(self.untold.iter().filter(|id| !named.contains(id)).cloned());
        let any = any || self.untold.len() > UNTOLD_IN_LATEST;
        let placed_ids = self
            .db
            .written_among(&self.user_id, &asked, any)
            .await
            .map_err(internal_error)?;
        for id in &placed_ids {
            self.untold.remove(id);
        }
        self.sent = seq;
        let message = AccountState {
            snapshot,
            seq,
            placed_ids,
            last_id,
        };
        if let Err(closed) = self.send(sync_response::Kind::Account(message)).await {
            return Ok(Err(closed));
        }
        // Then the head, as events: a phone takes the account as caught up,
        // and its stream as one it may send on, only on hearing events (an
        // app before 1.0.1 never does on the account alone, and waits on
        // its first open until the stream is opened again).
        let head = schlift::workout::v1::Events {
            packed: Vec::new(),
            head: seq,
        };
        Ok(self.send(sync_response::Kind::Events(head)).await)
    }

    async fn send(&self, kind: sync_response::Kind) -> Result<(), Closed> {
        self.tx
            .send(Box::new(Ok(SyncResponse { kind: Some(kind) })))
            .await
            .map_err(|_| Closed)
    }

    /// Due a check that its login is still good: past its expiry, or not
    /// checked for `RECHECK_SIGNED_IN`.
    fn signed_in_stale(&self) -> bool {
        self.checked.elapsed() > RECHECK_SIGNED_IN || now_unix() >= self.valid_until
    }

    /// `ensure_signed_in`, when due (`signed_in_stale`): before anything is
    /// taken or sent. A sign-out or deletion is told to the stream at once.
    async fn recheck_signed_in(&mut self) -> ServerResult<()> {
        if self.signed_in_stale() {
            self.ensure_signed_in().await?;
        }
        Ok(())
    }

    /// Ends the stream once its session is signed out, expired or deleted.
    async fn ensure_signed_in(&mut self) -> ServerResult<()> {
        let signed_in = self
            .db
            .validate_auth_session_until(&self.token)
            .await
            .map_err(internal_error)?;
        match signed_in {
            Some((user_id, until)) if user_id == self.user_id => {
                self.checked = Instant::now();
                self.valid_until = until;
                Ok(())
            }
            _ => Err(Status::unauthenticated("Invalid session token").into()),
        }
    }

    /// The device's own events (placed, stored, and sent back down with
    /// everyone else's) or a heartbeat (answered with the head).
    async fn receive(&mut self, up: SyncRequest) -> ServerResult<Result<(), Closed>> {
        self.recheck_signed_in().await?;
        match up.kind {
            Some(sync_request::Kind::Events(packed)) => {
                let mut events = unpack_push(&packed).map_err(core_status)?;
                check_push(&events)?;
                events.retain(|e| !self.caught_up.contains(&e.id));
                // A stream's first push may resend what was written while
                // the device was away (it lost the ack): told, it lets them
                // go (the account whole, naming them).
                let first = !std::mem::replace(&mut self.pushed, true);
                // So may any push of events from long ago: an export brought
                // in on a device that is current, or open already.
                let long_ago = now_ms() - LONG_AGO_MS;
                let old = events.iter().any(|e| e.at_ms < long_ago);
                let ids: Vec<String> = events.iter().map(|e| e.id.clone()).collect();
                if (first || old) && !self.by_events {
                    let written = self
                        .db
                        .written_among(&self.user_id, &ids, old)
                        .await
                        .map_err(internal_error)?;
                    if !written.is_empty() {
                        events.retain(|e| !written.contains(&e.id));
                        if let Err(closed) = self.send_account(&written, old).await? {
                            return Ok(Err(closed));
                        }
                    }
                }
                // An app catching up by events hears each one: it is sent
                // no account whole.
                if !self.by_events {
                    self.untold.extend(events.iter().map(|e| e.id.clone()));
                }
                self.none_too_new(&events).await?;
                // Held: partners have them now, this device once written.
                self.db
                    .buffer_events(&self.user_id, events, (first || old) && self.by_events)
                    .await
                    .map_err(|e| match e.downcast_ref::<crate::db::ledger::Refused>() {
                        Some(refused) => Status::invalid_argument(refused.0).into(),
                        None => internal_error(e),
                    })?;
                Ok(Ok(()))
            }
            Some(sync_request::Kind::Heartbeat(_)) | None => {
                let head = self.db.head(&self.user_id).await.map_err(internal_error)?;
                Ok(self.send(sync_response::Kind::Head(head)).await)
            }
            Some(sync_request::Kind::Open(_)) => {
                Err(Status::invalid_argument("a stream is opened once").into())
            }
        }
    }

    /// A programme of small muscles for an account that doesn't count by
    /// them is refused: an app that can't read one would refuse every event
    /// that came with it. No app sends one without saying
    /// first that the account counts so.
    async fn none_too_new(&self, events: &[Event]) -> ServerResult<()> {
        let says = events.iter().position(|e| e.fact.marks_small());
        let first = events.iter().find(|e| e.fact.holds_small()).cloned();
        let before = says.unwrap_or(events.len());
        let Some(event) = first.filter(|_| events[..before].iter().any(|e| e.fact.holds_small()))
        else {
            return Ok(());
        };
        let too_new = self
            .db
            .read_account(&self.user_id, move |a| a.too_new_for(&event.fact))
            .await
            .map_err(internal_error)?;
        if too_new {
            return Err(Status::invalid_argument("small muscles aren't counted yet").into());
        }
        Ok(())
    }

    /// The account's events after the last sent, in pieces. With `always`,
    /// at least one message goes, so a device that holds everything hears
    /// the head and knows it has caught up.
    async fn send_events(&mut self, always: bool) -> ServerResult<Result<(), Closed>> {
        let head = self.db.head(&self.user_id).await.map_err(internal_error)?;
        let mut sent_any = false;
        loop {
            // A restore can run for many messages: a login revoked partway
            // through gets no more than one of them.
            if sent_any {
                self.ensure_signed_in().await?;
            }
            let events = self
                .db
                .events_after(&self.user_id, self.sent, EVENTS_PER_MESSAGE)
                .await
                .map_err(internal_error)?;
            let Some(last) = events.last().map(|e| e.seq) else {
                break;
            };
            let full = events.len() as i64 == EVENTS_PER_MESSAGE;
            self.caught_up.extend(events.iter().map(|e| e.id.clone()));
            let message = schlift::workout::v1::Events {
                packed: pack(&events),
                head: head.max(last),
            };
            if let Err(closed) = self.send(sync_response::Kind::Events(message)).await {
                return Ok(Err(closed));
            }
            self.sent = last;
            sent_any = true;
            if !full {
                break;
            }
        }
        if always && !sent_any {
            let message = schlift::workout::v1::Events {
                packed: Vec::new(),
                head,
            };
            return Ok(self.send(sync_response::Kind::Events(message)).await);
        }
        Ok(Ok(()))
    }

    /// Events just stored: sent as they are when they follow what was sent,
    /// read from the log when some were missed.
    async fn send_new(&mut self, events: &[Event]) -> ServerResult<Result<(), Closed>> {
        let (Some(first), Some(last)) = (events.first(), events.last()) else {
            return Ok(Ok(()));
        };
        if last.seq <= self.sent {
            return Ok(Ok(()));
        }
        if first.seq != self.sent + 1 {
            // Missed some: an app from before snapshots reads them from the
            // files; any other gets the account whole.
            if self.by_events {
                return self.send_events(false).await;
            }
            return self.send_account(&[], false).await;
        }
        let message = schlift::workout::v1::Events {
            packed: pack(events),
            head: last.seq,
        };
        self.sent = last.seq;
        for event in events {
            self.untold.remove(&event.id);
        }
        Ok(self.send(sync_response::Kind::Events(message)).await)
    }

    /// A partner's events, of those just stored: those of their workout in
    /// the session are what the caller sees of them. Nothing of a workout
    /// before or after it, nor anything else of their account.
    async fn send_partner(
        &self,
        partner: &str,
        events: &[Event],
        whole: bool,
    ) -> Result<(), Closed> {
        let workout = self.workouts.get(partner).map_or("", String::as_str);
        let shared: Vec<Event> = events
            .iter()
            .filter(|e| {
                !workout.is_empty()
                    && e.workout_id() == Some(workout)
                    && shared_with_partners(&e.fact)
            })
            .cloned()
            .collect();
        if shared.is_empty() && !whole {
            return Ok(());
        }
        let message = PartnerEvents {
            user_id: partner.to_string(),
            packed: pack(&shared),
            whole,
        };
        self.send(sync_response::Kind::PartnerEvents(message)).await
    }

    /// A partner's workout in the session so far (all of it, once it has
    /// ended), replacing what the phone had: nothing before they have one.
    async fn send_partner_whole(&self, partner: &str) -> ServerResult<Result<(), Closed>> {
        let events = match self.workouts.get(partner) {
            Some(workout) if !workout.is_empty() => self
                .db
                .workout_events(partner, workout)
                .await
                .map_err(internal_error)?,
            _ => Vec::new(),
        };
        Ok(self.send_partner(partner, &events, true).await)
    }

    async fn changed(&mut self, change: &Change) -> ServerResult<Result<(), Closed>> {
        match change {
            Change::Account(events) => self.send_new(events).await,
            // Not yet placed: for partners; this device hears them placed.
            Change::Live(_) => Ok(Ok(())),
            Change::JoinRequests => self.send_requests().await,
            Change::Membership | Change::Session => self.send_session().await,
            Change::SignedOut => self.ensure_signed_in().await.map(Ok),
            // An assistant's stream's business, not a device's.
            Change::AccessRemoved(_) => Ok(Ok(())),
            Change::Motivated(motivation) => {
                self.recheck_signed_in().await?;
                Ok(self
                    .send(sync_response::Kind::Motivation((**motivation).clone()))
                    .await)
            }
        }
    }

    async fn send_session(&mut self) -> ServerResult<Result<(), Closed>> {
        self.recheck_signed_in().await?;
        // Which session (one left idle is left here), then its changes
        // watched, then it read: the pointer is written before its change is
        // announced, so a change that follows is never missed.
        let current = self
            .db
            .get_user_current_session(&self.user_id)
            .await
            .map_err(internal_error)?;
        if self.session.as_ref().map(|(id, _)| id) != current.as_ref() {
            self.session = current.clone().map(|id| {
                let changes = self.db.watch(Topic::Session(id.clone()));
                (id, changes)
            });
        }
        let session = session_view(&self.db, &self.user_id, current).await?;
        if self.last_session.as_ref() != Some(&session) {
            self.last_session = Some(session.clone());
            if let Err(closed) = self
                .send(sync_response::Kind::Session(session.clone()))
                .await
            {
                return Ok(Err(closed));
            }
        }
        // Each partner watched, before their workout so far is read, so
        // nothing they record between is missed (the phone skips an event
        // it already has). Sent whole when they first appear, and again
        // once their workout in the session is known.
        let members: Vec<String> = session
            .members
            .iter()
            .filter_map(|m| m.user.as_ref().map(|u| u.id.clone()))
            .collect();
        let mut workouts = if session.session_id.is_empty() {
            HashMap::new()
        } else {
            self.db
                .session_workouts(&session.session_id)
                .await
                .map_err(internal_error)?
        };
        self.partners.retain(|partner, _| members.contains(partner));
        self.workouts.retain(|partner, _| members.contains(partner));
        for partner in members {
            let workout = workouts.remove(&partner).unwrap_or_default();
            if self.workouts.get(&partner) == Some(&workout) {
                continue;
            }
            if !self.partners.contains_key(&partner) {
                self.partners
                    .insert(partner.clone(), self.db.watch(Topic::User(partner.clone())));
            }
            self.workouts.insert(partner.clone(), workout);
            if let Err(closed) = self.send_partner_whole(&partner).await? {
                return Ok(Err(closed));
            }
        }
        Ok(Ok(()))
    }

    async fn send_requests(&mut self) -> ServerResult<Result<(), Closed>> {
        self.recheck_signed_in().await?;
        let requests = join_requests(&self.db, &self.user_id).await?;
        if self.last_requests.as_ref() == Some(&requests) {
            return Ok(Ok(()));
        }
        self.last_requests = Some(requests.clone());
        Ok(self.send(sync_response::Kind::JoinRequests(requests)).await)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn event(fact: Fact) -> Event {
        Event {
            seq: 0,
            id: "e".to_string(),
            at_ms: 1,
            fact,
        }
    }

    fn heart_rate(samples: usize) -> Event {
        let readings: Vec<schlift_core::pb::WorkoutHeartRatePoint> = (0..samples)
            .map(|n| schlift_core::pb::WorkoutHeartRatePoint {
                sampled_at_ms: n as i64 * 1_000,
                bpm: 120.0,
            })
            .collect();
        event(Fact::HeartRateRecorded(
            schlift_core::events::HeartRateRecorded::new("w", &readings),
        ))
    }

    #[test]
    fn a_push_past_the_limits_is_refused() {
        assert!(check_push(&[heart_rate(MAX_HEART_RATE_SAMPLES_PER_EVENT)]).is_ok());
        let error = check_push(&[heart_rate(MAX_HEART_RATE_SAMPLES_PER_EVENT + 1)]).err();
        let status = Status::from(error.unwrap());
        assert_eq!(status.code(), tonic::Code::InvalidArgument);
    }

    #[test]
    fn a_large_import_is_allowed() {
        let workout = ImportedWorkout {
            heart_rate: vec![WorkoutHeartRatePoint::default(); 200],
            completed_sets: vec![CompletedSet::default(); 30],
            ..Default::default()
        };
        let import = event(Fact::HistoryImported(
            schlift_core::events::HistoryImported {
                workouts: vec![workout; 500],
                ..Default::default()
            },
        ));
        assert!(check_push(&[import]).is_ok());
    }

    /// A number that isn't one (infinity, NaN) can't be stored to read
    /// again as itself: the push is refused whole.
    #[test]
    fn a_push_with_a_number_that_cant_be_stored_is_refused() {
        let pushed = |weight: f32| -> Vec<Event> {
            vec![
                event(Fact::WorkoutDiscarded(
                    schlift_core::events::WorkoutDiscarded {
                        workout_id: "t".into(),
                        author: String::new(),
                    },
                )),
                event(Fact::SetCompleted(schlift_core::events::SetCompleted {
                    workout_id: "w".into(),
                    proposed_set_id: "s".into(),
                    actual_reps: 5,
                    actual_weight: weight,
                    completed_at_ms: 1,
                })),
            ]
        };
        assert!(check_push(&pushed(3.4e38)).is_ok());
        let error = check_push(&pushed(f32::INFINITY)).err();
        let status = Status::from(error.unwrap());
        assert_eq!(status.code(), tonic::Code::InvalidArgument);
        let not_a_number = event(Fact::SetCompleted(schlift_core::events::SetCompleted {
            actual_weight: f32::NAN,
            ..Default::default()
        }));
        assert!(check_push(&[not_a_number]).is_err());
    }

    /// A plan folds on the server and every partner's phone, so one no app
    /// makes (far too many lifts, sets or pounds) is turned away; what an app
    /// plans goes through.
    #[test]
    fn a_push_with_a_plan_no_app_makes_is_refused() {
        use schlift_core::events::WorkoutStarted;
        use schlift_core::pb::ExerciseDecision;
        let started = |count: usize, sets: i32, weight: f32| {
            event(Fact::WorkoutStarted(WorkoutStarted {
                decisions: vec![
                    ExerciseDecision {
                        sets,
                        weight,
                        ..Default::default()
                    };
                    count
                ],
                ..Default::default()
            }))
        };
        assert!(check_push(&[started(76, 20, 8_700.0)]).is_ok());
        assert!(check_push(&[started(101, 3, 135.0)]).is_err());
        assert!(check_push(&[started(1, 10_000, 135.0)]).is_err());
        assert!(check_push(&[started(1, 3, 2.1e9)]).is_err());
    }
}

#[cfg(test)]
mod stream_tests {
    use super::*;
    use schlift_core::events::{Fact, WorkoutDiscarded};

    fn events(prefix: &str, count: usize, at_ms: i64) -> Vec<Event> {
        (0..count)
            .map(|n| Event {
                seq: 0,
                id: format!("{prefix}{n}"),
                at_ms,
                fact: Fact::WorkoutDiscarded(WorkoutDiscarded {
                    workout_id: "w".into(),
                    ..Default::default()
                }),
            })
            .collect()
    }

    /// "u1"'s open stream, sent what is written up to `sent`.
    fn stream(db: &ServerDb, tx: mpsc::Sender<Box<SyncResult>>, sent: i64) -> Stream {
        Stream {
            db: db.clone(),
            user_id: "u1".into(),
            token: String::new(),
            tx,
            session: None,
            partners: HashMap::new(),
            workouts: HashMap::new(),
            sent,
            last_session: None,
            last_requests: None,
            checked: Instant::now(),
            valid_until: i64::MAX,
            caught_up: Default::default(),
            by_events: false,
            pushed: true,
            untold: Default::default(),
        }
    }

    fn push(events: &[Event]) -> SyncRequest {
        SyncRequest {
            kind: Some(sync_request::Kind::Events(pack(events))),
        }
    }

    /// A programme of small muscles is taken only after the account says it
    /// counts by them: an app from before can't read one, and would refuse
    /// everything it comes with.
    #[tokio::test]
    async fn a_programme_too_new_is_refused_from_a_phone() {
        use schlift_core::program::Program;
        // Told when it was made, where the server is switched.
        let switched = crate::server::small_muscles();
        let dir = std::env::temp_dir().join(format!("lift-stream-test-{}", uuid::Uuid::new_v4()));
        let db = ServerDb::new_in_dir(&dir).await.unwrap();
        db.create_user_with_id("u1", "u1").await.unwrap();
        db.begin_account("u1").await;
        let (tx, _rx) = mpsc::channel(16);
        let mut stream = stream(&db, tx, 0);
        let event = |id: &str, fact: Fact| Event {
            seq: 0,
            id: id.into(),
            at_ms: now_ms(),
            fact,
        };
        let set = |id: &str| {
            event(
                id,
                Fact::ProgramSet(schlift_core::events::ProgramSet {
                    program: Program::builtin_small(),
                    author: "app".into(),
                    note: String::new(),
                }),
            )
        };
        let says = event("says", Fact::MuscleGroupsOrdered(Default::default()));
        let alone = stream.receive(push(&[set("alone")])).await;
        assert_eq!(alone.is_err(), !switched);
        let late = stream.receive(push(&[set("late"), says.clone()])).await;
        assert_eq!(late.is_err(), !switched);
        assert!(stream.receive(push(&[says, set("said")])).await.is_ok());
        assert!(stream.receive(push(&[set("after")])).await.is_ok());
        let taken = db.read_account("u1", |a| a.programs.len()).await.unwrap();
        assert_eq!(taken, if switched { 4 } else { 2 });
    }

    /// The account sent whole partway through a stream (here, because an old
    /// export came up) covers a push written just before, whose own message
    /// is then passed over: the account names those events as placed.
    #[tokio::test]
    async fn the_account_sent_whole_names_what_was_pushed_before_it() {
        for count in [2, 3_000] {
            let dir =
                std::env::temp_dir().join(format!("lift-stream-test-{}", uuid::Uuid::new_v4()));
            let db = ServerDb::new_in_dir(&dir).await.unwrap();
            db.create_user_with_id("u1", "u1").await.unwrap();
            let old = events("old", 5, 1_000);
            db.push_events("u1", old.clone()).await.unwrap();
            let (tx, mut rx) = mpsc::channel(16);
            let mut stream = stream(&db, tx, 5);
            let mut changes = db.watch(Topic::User("u1".into()));
            let recent = events("new", count, now_ms());
            assert!(matches!(stream.receive(push(&recent)).await, Ok(Ok(()))));
            db.flush().await.unwrap();
            // Written, and the stream not yet woken for it.
            assert!(matches!(stream.receive(push(&old)).await, Ok(Ok(()))));
            let mut told = std::collections::HashSet::new();
            while let Ok(change) = changes.try_recv() {
                assert!(matches!(stream.changed(&change).await, Ok(Ok(()))));
            }
            while let Ok(sent) = rx.try_recv() {
                match sent.unwrap().kind {
                    Some(sync_response::Kind::Account(a)) => told.extend(a.placed_ids),
                    Some(sync_response::Kind::Events(e)) if !e.packed.is_empty() => {
                        told.extend(
                            schlift_core::sync::unpack(&e.packed)
                                .unwrap()
                                .into_iter()
                                .map(|e| e.id),
                        );
                    }
                    _ => {}
                }
            }
            for event in recent.iter().chain(&old) {
                assert!(
                    told.contains(&event.id),
                    "{} of {count}: never told",
                    event.id
                );
            }
            assert!(stream.untold.is_empty());
        }
    }
}
