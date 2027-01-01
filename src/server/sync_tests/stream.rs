//! The Sync stream over a real server on a local port.

use super::*;

mod devices;
mod open;
mod partners;
mod switch;

/// A real server on a free local port with sync and multiplayer.
async fn serve(db: ServerDb) -> Channel {
    let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap();
    tokio::spawn(
        tonic::transport::Server::builder()
            .add_service(SyncServiceServer::new(ServerSyncService { db: db.clone() }))
            .add_service(MultiplayerServiceServer::new(ServerMultiplayerService {
                db,
            }))
            .serve_with_incoming(tokio_stream::wrappers::TcpListenerStream::new(listener)),
    );
    Channel::from_shared(format!("http://{addr}"))
        .unwrap()
        .connect()
        .await
        .unwrap()
}

fn authed<T>(token: &str, msg: T) -> Request<T> {
    let mut req = Request::new(msg);
    req.metadata_mut()
        .insert("x-session-token", token.parse().unwrap());
    req
}

/// An open Sync stream: send up, read down.
struct Link {
    up: mpsc::Sender<SyncRequest>,
    down: tonic::Streaming<SyncResponse>,
    /// What came down that a wait passed over, in order: the next wait
    /// looks there first. Changes may come in any order (a session
    /// moves when a push arrives, its events are acked when stored),
    /// as a phone takes them.
    skipped: std::collections::VecDeque<sync_response::Kind>,
}

impl Link {
    /// A device holding the account up to `after_seq` that takes it as
    /// events (one folding by other rules than the server's).
    async fn open_after(channel: Channel, token: &str, after_seq: i64) -> Self {
        Self::open_with(
            channel,
            token,
            SyncOpen {
                after_seq,
                fold: "other rules".into(),
                ..Default::default()
            },
        )
        .await
    }

    /// A device opening as the app does: where it is, its rules, and the
    /// ids of what it has waiting.
    async fn open_with(channel: Channel, token: &str, open: SyncOpen) -> Self {
        let (up, rx) = mpsc::channel(8);
        up.send(SyncRequest {
            kind: Some(sync_request::Kind::Open(open)),
        })
        .await
        .unwrap();
        let down = SyncServiceClient::new(channel)
            .sync(authed(token, ReceiverStream::new(rx)))
            .await
            .unwrap()
            .into_inner();
        Self {
            up,
            down,
            skipped: Default::default(),
        }
    }

    async fn open(channel: Channel, token: &str) -> Self {
        Self::open_after(channel, token, 0).await
    }

    async fn push(&self, events: Vec<Event>) {
        self.up
            .send(SyncRequest {
                kind: Some(sync_request::Kind::Events(pack(&events))),
            })
            .await
            .unwrap();
    }

    /// The next message that matches, within a few seconds.
    async fn next<T>(&mut self, mut pick: impl FnMut(sync_response::Kind) -> Option<T>) -> T {
        for n in 0..self.skipped.len() {
            if let Some(found) = pick(self.skipped[n].clone()) {
                self.skipped.remove(n);
                return found;
            }
        }
        let (down, skipped) = (&mut self.down, &mut self.skipped);
        tokio::time::timeout(Duration::from_secs(5), async {
            loop {
                let kind = down
                    .message()
                    .await
                    .unwrap()
                    .expect("stream open")
                    .kind
                    .unwrap();
                if let Some(found) = pick(kind.clone()) {
                    return found;
                }
                skipped.push_back(kind);
            }
        })
        .await
        .expect("it arrives")
    }

    /// Events down until the device holds `seq`: everything it was sent.
    async fn events_through(&mut self, seq: i64) -> Vec<Event> {
        let mut events = Vec::new();
        while events.last().map_or(0, |e: &Event| e.seq) < seq {
            let packed = self
                .next(|kind| match kind {
                    sync_response::Kind::Events(e) => Some(e.packed),
                    _ => None,
                })
                .await;
            if !packed.is_empty() {
                events.extend(unpack(&packed).unwrap());
            }
        }
        events
    }

    /// The head the server says it holds, in the next message that says.
    async fn head(&mut self) -> i64 {
        self.next(|kind| match kind {
            sync_response::Kind::Events(e) => Some(e.head),
            sync_response::Kind::Head(head) => Some(head),
            _ => None,
        })
        .await
    }

    /// The next session view that satisfies `want`.
    async fn session(&mut self, mut want: impl FnMut(&Session) -> bool) -> Session {
        self.next(|kind| match kind {
            sync_response::Kind::Session(session) if want(&session) => Some(session),
            _ => None,
        })
        .await
    }

    /// A partner as this phone folds them, once it satisfies `want`:
    /// their workout's events, as they come (`held`, kept across calls).
    async fn partner(
        &mut self,
        partner: &str,
        held: &mut Vec<Event>,
        mut want: impl FnMut(&ParticipantStatus) -> bool,
    ) -> ParticipantStatus {
        loop {
            let status = schlift_core::session::partner_status(held, 0, 0, now_ms());
            if let Some(status) = status.filter(|s| want(s)) {
                return status;
            }
            let (whole, events) = self
                .next(|kind| match kind {
                    sync_response::Kind::PartnerEvents(p) if p.user_id == partner => {
                        Some((p.whole, unpack(&p.packed).unwrap()))
                    }
                    _ => None,
                })
                .await;
            if whole {
                held.clear();
            }
            for event in events {
                if !held.iter().any(|e| e.id == event.id) {
                    held.push(event);
                }
            }
        }
    }
}
