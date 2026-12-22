//! How long each call the app makes into the core takes, on accounts of
//! realistic size: the event logs `fuzz` writes (`--dump-dir`), each a
//! person's months of workouts. Every screen's call goes through
//! `api::call` with proto bytes, as the phone makes it; replaying, opening
//! and saving the account call the core's own functions the same way the
//! phone's store does.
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
use schlift_core::events::{wire, Event};
use schlift_core::pb::{GetHomeRequest, GetWorkoutRequest, StartWorkoutRequest};
use schlift_core::snapshot;

#[derive(Parser)]
struct Args {
    /// A directory of event logs (`EventBatch`es), one per account.
    #[arg(long)]
    accounts: PathBuf,
    /// How long to spend timing each call on each account.
    #[arg(long, default_value_t = 200)]
    millis: u64,
    /// Time only the case of this name (to profile it).
    #[arg(long)]
    only: Option<String>,
}

/// One account, as the cases find it.
struct Fixture {
    events: Vec<Event>,
    account: Account,
    /// What the phone opens the account from, and writes it back as.
    saved: Vec<u8>,
    now_ms: i64,
}

impl Fixture {
    fn new(events: Vec<Event>) -> Self {
        let account = Account::fold(&events);
        let saved = snapshot::snapshot(&account, 0);
        let now_ms = events.last().map_or(0, |e| e.at_ms) + 60_000;
        Fixture {
            events,
            account,
            saved,
            now_ms,
        }
    }

    /// The app's call `method` with `request`, as a read.
    fn read(&mut self, method: &str, request: &[u8]) {
        let mut c = Call::new(&mut self.account, self.now_ms, "bench");
        std::hint::black_box(call(&mut c, method, request).expect("read answers"));
    }
}

/// One thing timed: its name, and one run of it.
struct Case {
    name: &'static str,
    run: fn(&mut Fixture),
}

/// A write: the first workout of the rotation, planned and begun, on a copy
/// of the account so each run starts from the same one.
fn start_workout(f: &mut Fixture) {
    let Some(template) = f.account.program.workouts.first() else {
        return;
    };
    let request = StartWorkoutRequest {
        started_at_ms: f.now_ms,
        template_id: template.id.clone(),
        ..Default::default()
    }
    .encode_to_vec();
    let mut copy = f.account.clone();
    let mut c = Call::new(&mut copy, f.now_ms, "bench");
    std::hint::black_box(call(&mut c, "StartWorkout", &request).expect("starts"));
}

/// The latest workout: the one a person opens most.
fn workout(f: &mut Fixture) {
    let request = GetWorkoutRequest {
        workout_id: f
            .account
            .workouts
            .last()
            .map(|r| r.workout.id.clone())
            .unwrap_or_default(),
    }
    .encode_to_vec();
    f.read("GetWorkout", &request);
}

const CASES: &[Case] = &[
    Case {
        name: "replay",
        run: |f| {
            std::hint::black_box(Account::fold(&f.events));
        },
    },
    Case {
        name: "open",
        run: |f| {
            std::hint::black_box(snapshot::restore(&f.saved).expect("snapshot reads"));
        },
    },
    Case {
        name: "save",
        run: |f| {
            std::hint::black_box(snapshot::snapshot(&f.account, 0));
        },
    },
    Case {
        name: "start workout",
        run: start_workout,
    },
    Case {
        name: "home",
        run: |f| f.read("GetHome", &GetHomeRequest::default().encode_to_vec()),
    },
    Case {
        name: "workout",
        run: workout,
    },
    Case {
        name: "history",
        run: |f| f.read("ListWorkoutSummaries", &[]),
    },
    Case {
        name: "lift progress",
        run: |f| f.read("GetExerciseProgress", &[]),
    },
    Case {
        name: "programme",
        run: |f| f.read("GetProgram", &[]),
    },
    Case {
        name: "lifts",
        run: |f| f.read("ListExercises", &[]),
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
        .filter(|p| p.extension().is_some_and(|x| x == "pb"))
        .collect();
    paths.sort();
    assert!(
        !paths.is_empty(),
        "no event logs in {}",
        args.accounts.display()
    );
    let cases: Vec<&Case> = CASES
        .iter()
        .filter(|c| args.only.as_ref().is_none_or(|only| c.name == only))
        .collect();
    assert!(!cases.is_empty(), "no case named {:?}", args.only);

    let mut totals = vec![Duration::ZERO; cases.len()];
    for path in &paths {
        let batch = std::fs::read(path).expect("log reads");
        let events: Vec<Event> = wire::split(&batch)
            .map(|e| wire::decode(e.expect("log is a batch")).expect("log is events"))
            .collect();
        let mut fixture = Fixture::new(events);
        for (case, total) in cases.iter().zip(&mut totals) {
            *total += median(budget, || (case.run)(&mut fixture));
        }
    }

    println!(
        "{} accounts; median per call, averaged over them:",
        paths.len()
    );
    for (case, total) in cases.iter().zip(&totals) {
        println!(
            "{:>14}  {:>9.1} µs",
            case.name,
            total.as_secs_f64() * 1e6 / paths.len() as f64
        );
    }
}
