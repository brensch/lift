//! A hold climbs by its `rep_step`: seconds at a time, not one.

use super::*;
use schlift_core::program::{Measure, Program, Progression, Reps, Settings};

#[test]
fn a_double_climbs_by_its_step() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let mut p: Program = (*app.account.program).clone();
    for e in p.exercises.iter_mut().filter(|e| e.key == "plank") {
        e.measure = Measure::Seconds;
        e.settings = Settings {
            sets: Some(3),
            reps: Some(Reps::Range(30, 60)),
            progression: Some(Progression::Double {
                increment_lb: 0.0,
                rep_step: 5,
            }),
            ..Default::default()
        };
    }
    app.call()
        .set_program(SetProgramRequest {
            program_json: p.to_json(),
            note: "holds".into(),
            author: "test".into(),
            ..Default::default()
        })
        .unwrap();
    import_session(&mut app, "plank", 0.0, 30, &[30, 30, 30], NOW - 2 * DAY);
    assert_eq!(plan(&app, "plank").reps, 35);
}
