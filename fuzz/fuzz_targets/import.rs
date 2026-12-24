//! A file someone picks as another app's export: previewed, then brought in
//! with every exercise taken as the preview suggests.
#![no_main]

use libfuzzer_sys::fuzz_target;
use schlift_core::account::Account;
use schlift_core::api::{Call, View};
use schlift_core::pb::{ImportFileRequest, PreviewImportRequest};

const NOW_MS: i64 = 1_798_000_000_000;

fuzz_target!(|csv: &str| {
    let mut account = Account::default();
    let Ok(preview) = View::new(&account, NOW_MS).preview_import(PreviewImportRequest {
        csv: csv.to_string(),
        ..Default::default()
    }) else {
        return;
    };
    let mut request = ImportFileRequest {
        csv: csv.to_string(),
        ..Default::default()
    };
    for exercise in preview.exercises {
        let key = match exercise.draft {
            Some(draft) if exercise.exercise.is_empty() => {
                let key = draft.key.clone();
                request.new_exercises.push(draft);
                key
            }
            _ => exercise.exercise,
        };
        request.exercises.insert(exercise.name, key);
    }
    let _ = Call::new(&mut account, NOW_MS, "import").import_file(request);
    let _ = View::new(&account, NOW_MS).list_workout_summaries();
});
