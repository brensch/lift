//! Bytes from anywhere, read as events: every stored event
//! (`tests/testdata/stored_events.pb`) cut short, flipped, spliced and
//! nested deep, and bytes at random, through `wire::decode`, `wire::split`
//! and `sync::unpack`. Nothing may panic or hang; whatever reads writes the
//! same bytes again and reads the same, and is either refused by a push or
//! sane enough to fold. A failure prints the seed to run again.
//!
//! `make fuzz-decode` (long), `make fuzz-decode-ci` (a fixed seed).

use clap::Parser;
use prost::Message;
use rand::rngs::StdRng;
use rand::{Rng, SeedableRng};
use schlift_core::account::Account;
use schlift_core::events::wire;
use schlift_core::pb;

const STORED: &[u8] = include_bytes!("../tests/testdata/stored_events.pb");

#[derive(Parser)]
struct Args {
    /// How many inputs to try.
    #[arg(long, default_value_t = 200_000)]
    iterations: u64,
    #[arg(long, default_value_t = 0xDEC0DE)]
    seed: u64,
}

fn main() {
    let args = Args::parse();
    let mut rng = StdRng::seed_from_u64(args.seed);
    let stored: Vec<Vec<u8>> = wire::split(STORED)
        .map(|e| e.expect("stored_events.pb splits").to_vec())
        .collect();
    let (mut read, mut refused) = (0u64, 0u64);
    for n in 0..args.iterations {
        let input = mutate(&mut rng, &stored);
        let outcome = std::panic::catch_unwind(|| check(&input));
        match outcome {
            Ok(true) => read += 1,
            Ok(false) => refused += 1,
            Err(_) => {
                eprintln!(
                    "input {n} of seed {} panicked ({} bytes): {:02x?}",
                    args.seed,
                    input.len(),
                    &input[..input.len().min(64)]
                );
                std::process::exit(1);
            }
        }
    }
    println!("{} inputs: {read} read, {refused} refused", args.iterations);
}

/// One input through every reader; whether it read as an event.
fn check(input: &[u8]) -> bool {
    // As a batch, split and packed as sync sends it.
    for event in wire::split(input).flatten() {
        let _ = wire::decode(event);
    }
    let packed = zstd::encode_all(input, 1).expect("zstd");
    let _ = schlift_core::sync::unpack(&packed);
    let _ = schlift_core::sync::unpack_push(&packed);
    let Ok(event) = wire::decode(input) else {
        return false;
    };
    let again = wire::encode(&event);
    assert_eq!(wire::decode(&again).as_ref(), Ok(&event), "reads back");
    assert_eq!(
        wire::encode(&wire::decode(&again).unwrap()),
        again,
        "same bytes"
    );
    // What a push takes folds without panicking.
    if event.reads_back() && event.plans_are_sane() && !event.fact.is_unknown() {
        let mut account = Account::default();
        let _ = account.replay(&event);
    }
    true
}

fn mutate(rng: &mut StdRng, stored: &[Vec<u8>]) -> Vec<u8> {
    let pick = |rng: &mut StdRng| stored[rng.gen_range(0..stored.len())].clone();
    match rng.gen_range(0..7) {
        // Random bytes.
        0 => (0..rng.gen_range(0..256)).map(|_| rng.gen()).collect(),
        // Cut short.
        1 => {
            let mut e = pick(rng);
            let at = rng.gen_range(0..=e.len());
            e.truncate(at);
            e
        }
        // Bits flipped.
        2 => {
            let mut e = pick(rng);
            for _ in 0..rng.gen_range(1..8) {
                if !e.is_empty() {
                    let at = rng.gen_range(0..e.len());
                    e[at] ^= 1 << rng.gen_range(0..8);
                }
            }
            e
        }
        // Two spliced.
        3 => {
            let (a, b) = (pick(rng), pick(rng));
            let (x, y) = (rng.gen_range(0..=a.len()), rng.gen_range(0..=b.len()));
            [&a[..x], &b[y..]].concat()
        }
        // Several as a batch.
        4 => wire::raw_batch((0..rng.gen_range(0..5)).map(|_| pick(rng)).collect()),
        // Answers nested in answers, deeper than any app writes.
        5 => nested(rng.gen_range(1..200)),
        // A stored event with a field no version knows.
        _ => {
            let mut e = pick(rng);
            let field = rng.gen_range(40..10_000u32);
            prost::encoding::encode_key(field, prost::encoding::WireType::LengthDelimited, &mut e);
            prost::encoding::encode_varint(3, &mut e);
            e.extend_from_slice(b"new");
            e
        }
    }
}

/// An event whose answer holds an answer, `depth` deep.
fn nested(depth: usize) -> Vec<u8> {
    let mut fact = pb::Fact {
        kind: Some(pb::fact::Kind::WorkoutDiscarded(pb::WorkoutDiscarded {
            workout_id: "w".into(),
            author: String::new(),
        })),
    };
    for _ in 0..depth {
        fact = pb::Fact {
            kind: Some(pb::fact::Kind::ChangeAnswered(pb::ChangeAnswered {
                change_id: "c".into(),
                accepted: true,
                withdrawn: false,
                facts: vec![fact],
                replaced_by: String::new(),
                said: vec!["Pull: Added".into()],
            })),
        };
    }
    let event = pb::Event {
        seq: 1,
        id: "deep".into(),
        at_ms: 1,
        fact: Some(fact),
    };
    event.encode_to_vec()
}
