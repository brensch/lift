//! How long each call the app makes into the core takes, on accounts of
//! realistic size: the event logs `fuzz` writes (`--dump-dir`), each a
//! person's months of workouts. Every call goes through `api::call` with
//! proto bytes, as the phone makes it.
//!
//! ```text
//! make bench-core
//! cargo run --release -p schlift-bench -- --accounts <dir>
//! ```
//!
//! Prints each call's median time per account, in microseconds. Compare two
//! builds by running both on the same accounts.

use std::path::PathBuf;
use std::time::{Duration, Instant};

use clap::Parser;
use prost::Message;
use schlift_core::account::Account;
use schlift_core::api::{call, Call};
use schlift_core::events::Event;
use schlift_core::pb::{GetHomeRequest, GetWorkoutRequest, StartWorkoutRequest};
use schlift_core::snapshot;

#[derive(Parser)]
struct Args {
    /// A directory of event logs (JSON arrays of events), one per account.
    #[arg(long)]
    accounts: PathBuf,
    /// How long to spend timing each call on each account.
    #[arg(long, default_value_t = 200)]
    millis: u64,
}

/// One read the app makes: its method and request.
struct Read {
    name: &'static str,
    method: &'static str,
    request: fn(&Account) -> Vec<u8>,
}

fn empty(_: &Account) -> Vec<u8> {
    Vec::new()
}

fn home(_: &Account) -> Vec<u8> {
    GetHomeRequest::default().encode_to_vec()
}

/// The latest workout: the one a person opens most.
fn last_workout(account: &Account) -> Vec<u8> {
    GetWorkoutRequest {
        workout_id: account
            .workouts
            .last()
            .map(|r| r.workout.id.clone())
            .unwrap_or_default(),
    }
    .encode_to_vec()
}

const READS: &[Read] = &[
    Read {
        name: "home",
        method: "GetHome",
        request: home,
    },
    Read {
        name: "workout",
        method: "GetWorkout",
        request: last_workout,
    },
    Read {
        name: "history",
        method: "ListWorkoutSummaries",
        request: empty,
    },
    Read {
        name: "lift progress",
        method: "GetExerciseProgress",
        request: empty,
    },
    Read {
        name: "programme",
        method: "GetProgram",
        request: empty,
    },
    Read {
        name: "lifts",
        method: "ListExercises",
        request: empty,
    },
];

/// The median of timing `run` for about `budget`.
fn median(budget: Duration, mut run: impl FnMut()) -> Duration {
    let mut times = Vec::new();
    let start = Instant::now();
    while times.len() < 5 || (start.elapsed() < budget && times.len() < 10_000) {
        let t = Instant::now();
        run();
        times.push(t.elapsed());
    }
    times.sort();
    times[times.len() / 2]
}

fn main() {
    let args = Args::parse();
    let budget = Duration::from_millis(args.millis);
    let mut paths: Vec<PathBuf> = std::fs::read_dir(&args.accounts)
        .expect("accounts directory reads")
        .map(|e| e.expect("entry reads").path())
        .filter(|p| p.extension().is_some_and(|x| x == "json"))
        .collect();
    paths.sort();
    assert!(
        !paths.is_empty(),
        "no event logs in {}",
        args.accounts.display()
    );

    let names = ["replay", "open", "save", "start workout"]
        .into_iter()
        .chain(READS.iter().map(|r| r.name));
    let mut totals = vec![Duration::ZERO; READS.len() + 4];
    for path in &paths {
        let events: Vec<Event> =
            serde_json::from_str(&std::fs::read_to_string(path).expect("log reads"))
                .expect("log is events");
        totals[0] += median(budget, || {
            std::hint::black_box(Account::fold(&events));
        });
        let mut account = Account::fold(&events);
        let now_ms = events.last().map_or(0, |e| e.at_ms) + 60_000;
        // What the phone opens the account from, and writes it back as.
        let saved = snapshot::snapshot(&account, 0);
        totals[1] += median(budget, || {
            std::hint::black_box(snapshot::restore(&saved).expect("snapshot reads"));
        });
        totals[2] += median(budget, || {
            std::hint::black_box(snapshot::snapshot(&account, 0));
        });
        // A write: the first workout of the rotation, planned and begun, on
        // a copy of the account so each run starts from the same one.
        if let Some(template) = account.program.workouts.first() {
            let request = StartWorkoutRequest {
                started_at_ms: now_ms,
                template_id: template.id.clone(),
                ..Default::default()
            }
            .encode_to_vec();
            totals[3] += median(budget, || {
                let mut copy = account.clone();
                let mut c = Call::new(&mut copy, now_ms, "bench");
                std::hint::black_box(call(&mut c, "StartWorkout", &request).expect("starts"));
            });
        }
        for (n, read) in READS.iter().enumerate() {
            let request = (read.request)(&account);
            totals[n + 4] += median(budget, || {
                let mut c = Call::new(&mut account, now_ms, "bench");
                std::hint::black_box(call(&mut c, read.method, &request).expect("read answers"));
            });
        }
    }

    println!(
        "{} accounts; median per call, averaged over them:",
        paths.len()
    );
    for (name, total) in names.zip(&totals) {
        println!(
            "{name:>14}  {:>9.1} µs",
            total.as_secs_f64() * 1e6 / paths.len() as f64
        );
    }
}
