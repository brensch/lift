//! One event as a phone syncs it: it reads or is refused, what reads writes
//! the same bytes again, and what a push would take folds.
#![no_main]

use libfuzzer_sys::fuzz_target;
use schlift_core::account::Account;
use schlift_core::events::wire;

fuzz_target!(|input: &[u8]| {
    for event in wire::split(input).flatten() {
        let _ = wire::decode(event);
    }
    let _ = schlift_core::sync::unpack_push(input);
    let Ok(event) = wire::decode(input) else {
        return;
    };
    // By its bytes: an event may hold a NaN, which is never equal to itself
    // (`reads_back` is what refuses one).
    let again = wire::encode(&event);
    let read = wire::decode(&again).expect("reads back");
    assert_eq!(wire::encode(&read), again, "same bytes");
    if event.reads_back() && event.plans_are_sane() && !event.fact.is_unknown() {
        let _ = Account::default().replay(&event);
    }
});
