//! What this build makes of accounts another wrote: a line for each log in a
//! folder (its events, packed). `scripts/released_reads.sh` runs it in the
//! core of a released app too, and the two must say the same, so only what
//! every build has is asked for here.

use schlift_core::account::Account;
use schlift_core::sync::unpack_raw;

fn main() {
    let dir = std::env::args().nth(1).expect("the folder of logs");
    let mut logs: Vec<_> = std::fs::read_dir(dir)
        .expect("the folder is read")
        .map(|entry| entry.expect("its entries are").path())
        .collect();
    logs.sort();
    for path in logs {
        let name = path.file_name().unwrap_or_default().display().to_string();
        let packed = std::fs::read(&path).expect("the log is read");
        // One event a build can't read, and it takes none of the push.
        let events = match unpack_raw(&packed) {
            Ok(events) => events,
            Err(e) => {
                println!("{name}: REFUSED WHOLE: {e:?}");
                continue;
            }
        };
        let mut account = Account::default();
        let dropped = events
            .iter()
            .filter(|(_, event)| account.replay(event).is_some())
            .count();
        let sets: usize = account
            .workouts
            .iter()
            .map(|w| w.completed_sets.len())
            .sum();
        println!(
            "{name}: {} events, {dropped} with no place, {} workouts, {sets} sets, {} programmes, \
             {} changes, {}",
            events.len(),
            account.workouts.len(),
            account.programs.len(),
            account.changes.len(),
            account.program.name,
        );
    }
}
