//! Edits an assistant sends to a programme, as JSON: applied to the built-in
//! one, checked, and, when nothing is wrong with it, trained for a session.
#![no_main]

use libfuzzer_sys::fuzz_target;
use schlift_core::account::Account;
use schlift_core::pb::SimulateProgramRequest;
use schlift_core::program::{edit, Program};

const NOW_MS: i64 = 1_798_000_000_000;

fuzz_target!(|json: &str| {
    let Ok(edits) = serde_json::from_str::<Vec<serde_json::Value>>(json) else {
        return;
    };
    let Ok(document) = edit::apply(&Program::builtin(), &edits) else {
        return;
    };
    let request = SimulateProgramRequest {
        program_json: document.to_string(),
        sessions: 1,
        every_days: 2,
        ..Default::default()
    };
    let _ = schlift_core::simulate::simulate(&Account::default(), NOW_MS, &request);
});
