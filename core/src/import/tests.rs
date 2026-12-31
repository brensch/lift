use std::collections::HashMap;

use super::formats::strong::zone_offset;
use super::*;
use crate::account::Account;
use crate::api::Call;
use crate::collections::FastSet;
use crate::events::Event;
use crate::pb::{
    EquipmentKind, ImportFileRequest, MuscleWeight, PreviewImportRequest, SortExerciseRequest,
    WeightUnit,
};

/// Strong, as an iPhone writes it: no units, durations in words, a warmup,
/// a rest timer row and a note row, an exercise of its own.
const STRONG: &str = "\
Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE
2024-03-04 18:00:00,\"Push, heavy\",1h 5m,Bench Press (Barbell),W,95,5,0,0,,,
2024-03-04 18:00:00,\"Push, heavy\",1h 5m,Bench Press (Barbell),1,185,5,0,0,,,8
2024-03-04 18:00:00,\"Push, heavy\",1h 5m,Bench Press (Barbell),2,185,5,0,0,\"felt \"\"good\"\"\",,
2024-03-04 18:00:00,\"Push, heavy\",1h 5m,Bench Press (Barbell),Rest Timer,0,0,0,90,,,
2024-03-04 18:00:00,\"Push, heavy\",1h 5m,Lateral Raise (Dumbbell),1,20,12,0,0,,,
2024-03-04 18:00:00,\"Push, heavy\",1h 5m,Walrus Press,1,70,10,0,0,,,
2024-03-04 18:00:00,\"Push, heavy\",1h 5m,Plank,1,0,0,0,60,,,
2024-03-04 18:00:00,\"Push, heavy\",1h 5m,Note,Note,0,0,0,0,,,
2024-03-06 07:30:00,Legs,45m,Squat (Barbell),1,225,5,0,0,,,
2024-03-06 07:30:00,Legs,45m,Squat (Barbell),D,135,10,0,0,,,
";

/// Hevy: weights in kilograms, its own date format, set types.
const HEVY: &str = "\
title,start_time,end_time,description,exercise_title,superset_id,exercise_notes,set_index,set_type,weight_kg,reps,distance_km,duration_seconds,rpe
Upper,\"01 Aug 2024, 18:23\",\"01 Aug 2024, 19:30\",,Bench Press (Barbell),,,0,warmup,40,8,,,
Upper,\"01 Aug 2024, 18:23\",\"01 Aug 2024, 19:30\",,Bench Press (Barbell),,,1,normal,100,5,,,
Upper,\"01 Aug 2024, 18:23\",\"01 Aug 2024, 19:30\",,Pull Up,,,0,normal,0,8,,,
Upper,\"01 Aug 2024, 18:23\",\"01 Aug 2024, 19:30\",,Pull Up (Assisted),,,0,normal,-20,8,,,
Upper,\"01 Aug 2024, 18:23\",\"01 Aug 2024, 19:30\",,Bicep Curl (Dumbbell),,,0,failure,15,10,,,
";

fn lb() -> AppWeightUnit {
    AppWeightUnit::Lb
}

#[test]
fn csv_quotes_and_delimiters() {
    let rows = parse_csv("a,\"b,c\",\"d \"\"e\"\"\"\r\n1,2,3\n", ',');
    assert_eq!(rows, vec![vec!["a", "b,c", "d \"e\""], vec!["1", "2", "3"]]);
    let rows = parse_csv("a;\"b;c\"\n\"line\nbreak\";x", ';');
    assert_eq!(rows, vec![vec!["a", "b;c"], vec!["line\nbreak", "x"]]);
}

#[test]
fn times_as_the_exports_write_them() {
    let at = 1_709_575_200; // 2024-03-04 18:00:00 UTC
    assert_eq!(local_time("2024-03-04 18:00:00", 0), Some(at));
    assert_eq!(local_time("2024-03-04 18:00", 0), Some(at));
    assert_eq!(local_time("2024-03-04T18:00:00Z", 3600), Some(at));
    assert_eq!(local_time("2024-03-04T19:00:00+01:00", 0), Some(at));
    assert_eq!(local_time("04 Mar 2024, 18:00", 0), Some(at));
    assert_eq!(local_time("Mar 4, 2024, 6:00 PM", 0), Some(at));
    // A no-break space before the time, as some phones write it.
    assert_eq!(local_time("Mar 4, 2024,\u{a0}18:00", 0), Some(at));
    assert_eq!(local_time("4 Mar 2024 \u{610}18:00", 0), None);
    // Local times east of UTC are earlier in UTC.
    assert_eq!(local_time("2024-03-04 18:00:00", 3600), Some(at - 3600));
    assert_eq!(local_time("yesterday", 0), None);
    assert_eq!(local_time("", 0), None);
    assert_eq!(seconds_of("1h 5m"), 3900);
    assert_eq!(seconds_of("45m"), 2700);
    assert_eq!(seconds_of("3600"), 3600);
    assert_eq!(seconds_of("01:02:00"), 3720);
}

#[test]
fn a_length_no_workout_has_is_not_read() {
    assert_eq!(seconds_of("24h"), 86_400);
    for absurd in [
        "25h",
        "222222222222222m",
        "9223372036854775807h 9m",
        "1e300",
    ] {
        assert_eq!(seconds_of(absurd), 0, "{absurd}");
    }
}

#[test]
fn strong_reads() {
    let export = read(STRONG, Weights::AsStated(lb()), 0).unwrap();
    assert_eq!(export.source.key, "strong");
    assert!(export.stated_unit.is_none());
    assert_eq!(export.sessions.len(), 2);
    let push = &export.sessions[0];
    assert_eq!(push.name, "Push, heavy");
    assert_eq!(push.end - push.start, 3_900_000);
    // The rest timer and the note aren't sets.
    assert_eq!(push.rows.len(), 6);
    assert_eq!(push.rows[0].kind, Kind::Warmup);
    assert_eq!(push.rows[1].weight_lb, 185.0);
    assert_eq!(push.rows[5].seconds, 60);
    assert_eq!(export.sessions[1].rows[1].kind, Kind::Drop);
}

#[test]
fn strong_on_android_and_with_units() {
    let csv = "Date;Workout Name;Duration (sec);Exercise Name;Set Order;Weight (kg);Reps;Distance (m);Seconds;Notes;Workout Notes;RPE\n\
               2024-03-04 18:00:00;Push;3900;Bench Press (Barbell);1;100;5;0;0;;;\n";
    let export = read(csv, Weights::AsStated(lb()), 0).unwrap();
    assert!(export.stated_unit.is_some());
    let s = &export.sessions[0];
    assert_eq!(s.end - s.start, 3_900_000);
    assert!((s.rows[0].weight_lb - 220.462).abs() < 0.01);
}

/// Strong's export since 2025: other column names, the workout's length
/// in seconds, a set's time in `Duration (s)`, each row's own offset.
#[test]
fn strong_since_2025() {
    let csv = "Date,Timezone,Workout,Workout Duration (s),Group,Exercise,Set,Weight (lb),Reps,RPE,Distance (m),Duration (s),Rest Timer (s),Workout Notes,Exercise Notes\r\n\
               2018-08-22 01:28:49,America/Los_Angeles (-07:00) [device],Back and Biceps,3027,,Deadlift (Barbell),W,88.18,6,,,,,,\r\n\
               2018-08-22 01:28:49,America/Los_Angeles (-07:00) [device],Back and Biceps,3027,A,Deadlift (Barbell),1,176.37,5,,,,120,,On machine\r\n\
               2018-11-13 19:06:31,America/Los_Angeles (-08:00) [device],Evening Workout,4054,,Plank,1,,,,,108,,,\r\n";
    // The phone's own offset is not the one used.
    let export = read(csv, Weights::AsStated(AppWeightUnit::Kg), 3600).unwrap();
    assert_eq!(export.source.key, "strong");
    assert!(export.stated_unit.is_some());
    assert_eq!(export.sessions.len(), 2);
    let back = &export.sessions[0];
    assert_eq!(back.name, "Back and Biceps");
    // 2018-08-22 01:28:49 at -07:00 is 08:28:49 UTC.
    assert_eq!(back.start, 1_534_926_529_000);
    assert_eq!(back.end - back.start, 3_027_000);
    assert_eq!(back.rows.len(), 2);
    assert_eq!(back.rows[0].kind, Kind::Warmup);
    assert_eq!(back.rows[1].weight_lb, 176.37);
    let plank = &export.sessions[1];
    // 19:06:31 at -08:00 is 03:06:31 UTC the next day.
    assert_eq!(plank.start, 1_542_164_791_000);
    assert_eq!(plank.rows[0].seconds, 108);
}

/// Names Strong uses that are a built-in lift.
#[test]
fn strongs_other_names_for_presses() {
    let p = Program::builtin();
    let reps = LiftMeasure::Reps;
    assert_eq!(
        match_exercise(&p, "Strict Military Press (Barbell)", reps).as_deref(),
        Some("overhead_press")
    );
    assert_eq!(
        match_exercise(&p, "Seated Overhead Press (Dumbbell)", reps).as_deref(),
        Some("dumbbell_shoulder_press")
    );
}

/// StrongLifts 5x5: a row per exercise, its sets across the row; a set not
/// done is blank, and a workout can run past midnight.
const STRONGLIFTS: &str = "\
Date (yyyy/mm/dd),Workout,Workout Name,Program Name,Body Weight (KG),Exercise,SetsxReps,SetsxTime,Top Set Reps x KG,e1RM  (KG),Reps,Volume (KG),Workout Volume (KG),Duration (hours),Start Time (h:mm),End Time (h:mm),Notes,Set 1 (Reps), Set 1 (KG),Set 2 (Reps), Set 2 (KG),Set 3 (Reps), Set 3 (KG),Set 4 (Reps), Set 4 (KG),Set 5 (Reps), Set 5 (KG)
\"2017/01/09\",\"3\",\"Workout A\",\"\",\"75\",\"Squat\",\"5×5\",\"\",\"5x145\",\"178.8\",\"25\",\"3625\",\"9675\",\"1\",\"11:30 PM\",\"12:30 AM\",\"\",\"5\",\"145\",\"5\",\"145\",\"5\",\"145\",\"5\",\"145\",\"5\",\"145\"
\"2017/01/09\",\"3\",\"Workout A\",\"\",\"75\",\"Bench Press\",\"5/5/5/4/3\",\"\",\"5x150\",\"173.8\",\"22\",\"3300\",\"9675\",\"1\",\"11:30 PM\",\"12:30 AM\",\"\",\"5\",\"150\",\"5\",\"150\",\"5\",\"150\",\"4\",\"150\",\"3\",\"150\"
\"2017/01/09\",\"3\",\"Workout A\",\"\",\"75\",\"Dips\",\"0/0/0\",\"\",\"0x0\",\"\",\"0\",\"0\",\"9675\",\"1\",\"11:30 PM\",\"12:30 AM\",\"\",\"\",\"0\",\"\",\"0\",\"\",\"0\",\"\",\"\",\"\",\"\"
\"2017/01/10\",\"4\",\"Workout B\",\"\",\"75\",\"Deadlift\",\"1×5\",\"\",\"5x155\",\"191.1\",\"5\",\"775\",\"6275\",\"1\",\"12:54 AM\",\"1:54 AM\",\"\",\"5\",\"155\",\"\",\"\",\"\",\"\",\"\",\"\",\"\",\"\"
\"2017/01/10\",\"4\",\"Workout B\",\"\",\"75\",\"Chinups\",\"3×10\",\"\",\"10x0\",\"0\",\"30\",\"0\",\"6275\",\"1\",\"12:54 AM\",\"1:54 AM\",\"\",\"10\",\"0\",\"10\",\"0\",\"10\",\"0\",\"\",\"\",\"\",\"\"
";

#[test]
fn stronglifts_reads() {
    let export = read(STRONGLIFTS, Weights::AsStated(lb()), 0).unwrap();
    assert_eq!(export.source.key, "stronglifts");
    // Its header says KG whatever the weights are: the person says.
    assert!(export.stated_unit.is_none());
    assert!(export.problems.is_empty(), "{:?}", export.problems);
    assert_eq!(export.sessions.len(), 2);
    let a = &export.sessions[0];
    assert_eq!(a.name, "Workout A");
    assert_eq!(a.start, local_time("2017-01-09 23:30", 0).unwrap() * 1000);
    // Past midnight: the next day's half past twelve, an hour on.
    assert_eq!(a.end - a.start, 3_600_000);
    // Five squats, five benches (the last two short), no dips: none done.
    assert_eq!(a.rows.len(), 10);
    assert!(a.rows.iter().all(|r| r.exercise != "Dips"));
    assert_eq!(a.rows[0].exercise, "Squat");
    assert_eq!(a.rows[0].weight_lb, 145.0);
    let kg = read(STRONGLIFTS, Weights::AsStated(AppWeightUnit::Kg), 0).unwrap();
    assert!((kg.sessions[0].rows[0].weight_lb - 145.0 * AppWeightUnit::Kg.to_lb(1.0)).abs() < 0.01);
    let reps: Vec<i32> = a.rows[5..].iter().map(|r| r.reps).collect();
    assert_eq!(reps, [5, 5, 5, 4, 3]);
    let b = &export.sessions[1];
    assert_eq!(b.end - b.start, 3_600_000);
    // One deadlift set; three chin-ups of bodyweight.
    assert_eq!(b.rows.len(), 4);
    assert_eq!(b.rows[1].exercise, "Chinups");
    assert_eq!(b.rows[1].weight_lb, 0.0);
}

/// What StrongLifts calls the lifts of its programs and their extras.
#[test]
fn stronglifts_names() {
    let p = Program::builtin();
    let m = |name: &str| match_exercise(&p, name, LiftMeasure::Reps);
    for (name, key) in [
        ("Squat", "squat"),
        ("Bench Press", "bench_press"),
        ("Barbell Row", "barbell_row"),
        ("Overhead Press", "overhead_press"),
        ("Deadlift", "deadlift"),
        ("Pull Ups", "pull_up"),
        ("Chinups", "chin_up"),
        ("Dips", "chest_dip"),
        ("Standing Calf Raises", "calf_raise"),
        ("Seated Calf Raises", "seated_calf_raise"),
        ("shrugs", "shrug"),
    ] {
        assert_eq!(m(name).as_deref(), Some(key), "{name}");
    }
    // A name's own s stays: still the press, not a "pres"; "presses",
    // "crunches" and "flies" are one each.
    assert_eq!(
        said("Biceps Curls (Dumbbell)"),
        said("bicep curl (dumbbell)")
    );
    assert_eq!(said("Overhead Presses"), said("overhead press"));
    assert_eq!(said("Crunches"), said("crunch"));
    assert_eq!(said("Flies"), said("fly"));
}

/// Each app's export is read by its own format and no other's, and no
/// two formats share a key.
#[test]
fn each_export_is_its_own_apps() {
    for (csv, key) in [
        (STRONG, "strong"),
        (HEVY, "hevy"),
        (STRONGLIFTS, "stronglifts"),
    ] {
        let header: Vec<String> = parse_csv(csv, ',')[0]
            .iter()
            .map(|h| h.trim().to_string())
            .collect();
        let columns = Columns::new(&header);
        let readers: Vec<&str> = formats::FORMATS
            .iter()
            .filter(|f| f.reads(&columns))
            .map(|f| f.source().key)
            .collect();
        assert_eq!(readers, [key]);
    }
    let mut keys: Vec<&str> = formats::FORMATS.iter().map(|f| f.source().key).collect();
    keys.sort_unstable();
    keys.dedup();
    assert_eq!(keys.len(), formats::FORMATS.len());
}

/// What the file says is only what the weights start in: the person's
/// pick holds over it, as for Hevy's kilograms read as pounds.
#[test]
fn the_unit_picked_holds_over_the_files() {
    let stated = read(HEVY, Weights::AsStated(lb()), 0).unwrap();
    assert_eq!(stated.stated_unit, Some(AppWeightUnit::Kg));
    assert_eq!(stated.unit, AppWeightUnit::Kg);
    let bench = |e: &Export| e.sessions[0].rows[1].weight_lb;
    assert!((bench(&stated) - 100.0 * AppWeightUnit::Kg.to_lb(1.0)).abs() < 0.01);
    let picked = read(HEVY, Weights::In(lb()), 0).unwrap();
    assert_eq!(picked.stated_unit, Some(AppWeightUnit::Kg));
    assert_eq!(picked.unit, AppWeightUnit::Lb);
    assert_eq!(bench(&picked), 100.0);
}

#[test]
fn strong_zone_offsets() {
    assert_eq!(
        zone_offset("America/Los_Angeles (-07:00) [device]"),
        Some(-25_200)
    );
    assert_eq!(zone_offset("Asia/Kolkata (+05:30)"), Some(19_800));
    assert_eq!(zone_offset("Europe/London"), None);
    assert_eq!(zone_offset(""), None);
}

#[test]
fn hevy_reads() {
    let export = read(HEVY, Weights::AsStated(lb()), 0).unwrap();
    assert_eq!(export.source.key, "hevy");
    assert!(export.stated_unit.is_some());
    let s = &export.sessions[0];
    assert_eq!(s.end - s.start, 67 * 60_000);
    assert_eq!(s.rows.len(), 5);
    assert_eq!(s.rows[0].kind, Kind::Warmup);
    // Help on an assisted lift isn't weight added.
    assert_eq!(s.rows[3].weight_lb, 0.0);
    assert_eq!(s.rows[4].kind, Kind::Working);
}

#[test]
fn not_an_export() {
    assert!(read("", Weights::AsStated(lb()), 0).is_err());
    assert!(read("a,b,c\n1,2,3\n", Weights::AsStated(lb()), 0).is_err());
    let only_bad =
        "Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps\nnope,A,1h,Squat,1,100,5\n";
    let err = read(only_bad, Weights::AsStated(lb()), 0).unwrap_err();
    assert!(err.0.contains("line 2"), "{err:?}");
}

#[test]
fn names_match_the_builtin_lifts() {
    let p = Program::builtin();
    let m = |name: &str| match_exercise(&p, name, LiftMeasure::Reps);
    assert_eq!(m("Bench Press (Barbell)").as_deref(), Some("bench_press"));
    assert_eq!(
        m("Bench Press (Dumbbell)").as_deref(),
        Some("dumbbell_bench_press")
    );
    assert_eq!(m("Squat (Barbell)").as_deref(), Some("squat"));
    assert_eq!(m("Bicep Curl (Dumbbell)").as_deref(), Some("dumbbell_curl"));
    assert_eq!(m("Lat Pulldown (Cable)").as_deref(), Some("lat_pulldown"));
    assert_eq!(m("Pull Up").as_deref(), Some("pull_up"));
    assert_eq!(m("Pull Up (Weighted)").as_deref(), Some("pull_up"));
    assert_eq!(
        m("Romanian Deadlift (Barbell)").as_deref(),
        Some("romanian_deadlift")
    );
    assert_eq!(m("Leg Press").as_deref(), Some("leg_press"));
    // Assisted, or loaded another way, isn't the lift.
    assert_eq!(m("Pull Up (Assisted)"), None);
    assert_eq!(
        m("Squat (Smith Machine)").as_deref(),
        Some("smith_machine_squat")
    );
    assert_eq!(m("Walrus Press"), None);
    // A plank held for time is the plank only if the plank is timed.
    let plank = p.exercise("plank").unwrap().measure;
    assert_eq!(match_exercise(&p, "Plank", plank).as_deref(), Some("plank"));
}

/// A name that says nothing about what it trains still makes a lift the
/// program takes: one without muscles turned a whole Strong import away.
#[test]
fn a_draft_for_a_name_that_says_nothing() {
    let p = Program::builtin_before();
    for name in [
        "Kettle bell tilt",
        "prayo",
        "Side step",
        "21",
        "Rotator cuff cable",
    ] {
        let row = Row {
            exercise: name.into(),
            kind: Kind::Working,
            weight_lb: 20.0,
            reps: 10,
            seconds: 0,
            metres: 0,
        };
        let d = draft_for(&p, name, &[&row], &FastSet::default());
        assert!(!d.weights.is_empty(), "{name}");
        let mut program = (*p).clone();
        program.exercises.push(exercise_from_draft(&p, &d));
        let errors: Vec<_> = crate::program::check(&program)
            .into_iter()
            .filter(|p| p.error)
            .collect();
        assert!(errors.is_empty(), "{name}: {errors:?}");
    }
    let curls = draft_for(&p, "21", &[], &FastSet::default());
    assert_eq!(curls.weights[0].muscle, "biceps");
    let cuff = draft_for(&p, "Rotator cuff cable", &[], &FastSet::default());
    assert_eq!(cuff.weights[0].muscle, "shoulders");
}

#[test]
fn a_draft_for_what_no_lift_is() {
    let p = Program::builtin_before();
    let row = Row {
        exercise: "Walrus Press".into(),
        kind: Kind::Working,
        weight_lb: 70.0,
        reps: 10,
        seconds: 0,
        metres: 0,
    };
    let d = draft_for(&p, "Walrus Press", &[&row], &FastSet::default());
    assert_eq!(d.key, "walrus_press");
    // Done by the programme's defaults; a heavy barbell lift like the squat.
    assert_eq!(d.like, "");
    let row_bar = Row {
        exercise: "Zercher Squat (Barbell)".into(),
        ..row.clone()
    };
    let zercher = draft_for(
        &p,
        "Zercher Squat (Barbell)",
        &[&row_bar],
        &FastSet::default(),
    );
    assert_eq!(zercher.like, "squat");
    assert_eq!(
        exercise_from_draft(&p, &zercher).settings,
        p.exercise("squat").unwrap().settings
    );
    assert_eq!(d.weights[0].muscle, "chest");
    let taken: FastSet<String> = ["walrus_press".to_string()].into_iter().collect();
    assert_eq!(
        draft_for(&p, "Walrus Press", &[&row], &taken).key,
        "walrus_press_2"
    );
    let d = draft_for(&p, "Squat (Smith Machine)", &[&row], &FastSet::default());
    assert_eq!(d.key, "squat_smith_machine");
    assert_eq!(d.equipment, EquipmentKind::Machine as i32);
    assert_eq!(d.weights[0].muscle, "quads");
    // Every draft makes a lift the program takes.
    let mut program = (*p).clone();
    program.exercises.push(exercise_from_draft(&p, &d));
    let errors: Vec<_> = crate::program::check(&program)
        .into_iter()
        .filter(|p| p.error)
        .collect();
    assert!(errors.is_empty(), "{errors:?}");
}

fn call(account: &mut Account, n: usize) -> Call<'_> {
    Call::new(account, 1_800_000_000_000, format!("import-{n}"))
}

#[test]
fn import_through_the_api() {
    let mut account = Account::default();
    let preview = call(&mut account, 0)
        .view()
        .preview_import(PreviewImportRequest {
            csv: STRONG.into(),
            unit: WeightUnit::Lb as i32,
            utc_offset_seconds: 0,
            unit_chosen: false,
        })
        .unwrap();
    assert_eq!(preview.source, "strong");
    assert_eq!(preview.workouts, 2);
    assert_eq!(preview.already_here, 0);
    let names: Vec<(&str, &str)> = preview
        .exercises
        .iter()
        .map(|e| (e.name.as_str(), e.exercise.as_str()))
        .collect();
    assert_eq!(
        names,
        vec![
            ("Bench Press (Barbell)", "bench_press"),
            ("Lateral Raise (Dumbbell)", "lateral_raise"),
            ("Walrus Press", ""),
            (
                "Plank",
                if Program::builtin().exercise("plank").unwrap().measure == LiftMeasure::Seconds {
                    "plank"
                } else {
                    ""
                }
            ),
            ("Squat (Barbell)", "squat"),
        ]
    );
    // Take every match, add the walrus press as its own lift.
    let walrus = preview.exercises[2].draft.clone().unwrap();
    let mut chosen: HashMap<String, String> = preview
        .exercises
        .iter()
        .filter(|e| !e.exercise.is_empty())
        .map(|e| (e.name.clone(), e.exercise.clone()))
        .collect();
    chosen.insert("Walrus Press".into(), walrus.key.clone());
    let request = ImportFileRequest {
        csv: STRONG.into(),
        unit: WeightUnit::Lb as i32,
        utc_offset_seconds: 0,
        unit_chosen: false,
        exercises: chosen,
        new_exercises: vec![walrus.clone()],
    };
    let mut c = call(&mut account, 1);
    let done = c.import_file(request.clone()).unwrap();
    let events: Vec<Event> = std::mem::take(&mut c.events);
    assert_eq!(done.workouts, 2);
    assert_eq!(done.already_here, 0);
    assert!(account.program.knows(&walrus.key));
    assert_eq!(account.workouts.len(), 2);
    let push = &account.workouts[0];
    assert_eq!(push.workout.name, "Push, heavy");
    let bench: Vec<_> = push
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == "bench_press")
        .collect();
    assert_eq!(bench.len(), 3);
    assert!(bench[0].warmup);
    assert_eq!(bench[1].target_weight, 185.0);
    // The planner reads them as sessions.
    let outcome = crate::exercise_progress::session_outcome(push, "bench_press").unwrap();
    assert_eq!(outcome.sets.len(), 2);
    assert!(outcome.all_hit());

    // Folding the events again makes the same account.
    let mut again = Account::default();
    for (i, e) in events.iter().enumerate() {
        let mut e = e.clone();
        e.seq = i as i64 + 1;
        again.apply(&e).unwrap();
    }
    assert_eq!(again.workouts.len(), 2);
    assert_eq!(again.workouts[0].workout.id, push.workout.id);

    // Importing it again adds nothing; the lift is now the account's own
    // and matches by name.
    let preview = call(&mut account, 2)
        .view()
        .preview_import(PreviewImportRequest {
            csv: STRONG.into(),
            unit: WeightUnit::Lb as i32,
            utc_offset_seconds: 0,
            unit_chosen: false,
        })
        .unwrap();
    assert_eq!(preview.workouts, 0);
    assert_eq!(preview.already_here, 2);
    let mut request = request;
    request.new_exercises.clear();
    let done = call(&mut account, 3).import_file(request).unwrap();
    assert_eq!((done.workouts, done.already_here), (0, 2));
    assert_eq!(account.workouts.len(), 2);
}

/// The STRONG export brought in with the walrus press as a lift of its
/// own: the account, and every event it took.
fn with_walrus() -> (Account, Vec<Event>, String) {
    let mut account = Account::default();
    let preview = call(&mut account, 0)
        .view()
        .preview_import(PreviewImportRequest {
            csv: STRONG.into(),
            unit: WeightUnit::Lb as i32,
            utc_offset_seconds: 0,
            unit_chosen: false,
        })
        .unwrap();
    let walrus = preview.exercises[2].draft.clone().unwrap();
    let mut chosen: HashMap<String, String> = preview
        .exercises
        .iter()
        .filter(|e| !e.exercise.is_empty())
        .map(|e| (e.name.clone(), e.exercise.clone()))
        .collect();
    chosen.insert("Walrus Press".into(), walrus.key.clone());
    let mut c = call(&mut account, 1);
    c.import_file(ImportFileRequest {
        csv: STRONG.into(),
        unit: WeightUnit::Lb as i32,
        utc_offset_seconds: 0,
        unit_chosen: false,
        exercises: chosen,
        new_exercises: vec![walrus.clone()],
    })
    .unwrap();
    let events = std::mem::take(&mut c.events);
    (account, events, walrus.key)
}

fn fold(events: &[Event]) -> Account {
    let mut account = Account::default();
    for (i, e) in events.iter().enumerate() {
        let mut e = e.clone();
        e.seq = i as i64 + 1;
        account.apply(&e).unwrap();
    }
    account
}

/// An import's own lift is held until sorted; kept, it is held no more.
#[test]
fn an_imported_lift_kept_as_its_own() {
    let (mut account, mut events, key) = with_walrus();
    assert!(account.program.exercise(&key).unwrap().unsorted);
    let listed = call(&mut account, 2).view().list_exercises();
    assert!(listed.exercises.iter().any(|e| e.key == key && e.unsorted));
    assert!(!listed
        .exercises
        .iter()
        .any(|e| e.key == "squat" && e.unsorted));
    let mut c = call(&mut account, 3);
    let done = c
        .sort_exercise(SortExerciseRequest {
            exercise: key.clone(),
            into: String::new(),
        })
        .unwrap();
    events.append(&mut c.events);
    assert_eq!(done.workouts, 0);
    assert!(!account.program.exercise(&key).unwrap().unsorted);
    assert!(!fold(&events).program.exercise(&key).unwrap().unsorted);
}

/// Sorted into another lift, its workouts count for that lift, on every
/// phone that folds them, and it leaves the program.
#[test]
fn an_imported_lift_sorted_into_another() {
    let (mut account, mut events, key) = with_walrus();
    let before = account.workouts.len();
    let sets = account.workouts[0].completed_sets.len();
    let mut c = call(&mut account, 2);
    let done = c
        .sort_exercise(SortExerciseRequest {
            exercise: key.clone(),
            into: "overhead_press".into(),
        })
        .unwrap();
    events.append(&mut c.events);
    assert_eq!(done.workouts, 1);
    for account in [&account, &fold(&events)] {
        assert!(!account.program.knows(&key));
        // It remembers the import's name: the next import of it is it.
        let press = account.program.exercise("overhead_press").unwrap();
        assert_eq!(press.also_called.last().unwrap(), "Walrus Press");
        assert_eq!(
            match_exercise(&account.program, "walrus press", LiftMeasure::Reps).as_deref(),
            Some("overhead_press")
        );
        assert_eq!(account.workouts.len(), before);
        let push = &account.workouts[0];
        assert_eq!(push.workout.name, "Push, heavy");
        assert!(!push.proposed_sets.iter().any(|s| s.exercise == key));
        let pressed: Vec<_> = push
            .proposed_sets
            .iter()
            .filter(|s| s.exercise == "overhead_press")
            .collect();
        assert_eq!(pressed.len(), 1);
        assert_eq!(pressed[0].target_weight, 70.0);
        assert_eq!(push.completed_sets.len(), sets);
        assert!(!account.exercises_used().contains(&key));
    }
    // A lift that counts something else isn't it; nor is one not there.
    let (mut account, _, key) = with_walrus();
    assert!(call(&mut account, 4)
        .sort_exercise(SortExerciseRequest {
            exercise: key.clone(),
            into: "nope".into(),
        })
        .is_err());
    assert!(account.program.knows(&key));
}

#[test]
fn a_new_lift_with_an_error_records_nothing() {
    let mut account = Account::default();
    let mut bad = draft_for(
        &Program::builtin(),
        "Walrus Press",
        &[&Row {
            exercise: "Walrus Press".into(),
            kind: Kind::Working,
            weight_lb: 70.0,
            reps: 10,
            seconds: 0,
            metres: 0,
        }],
        &FastSet::default(),
    );
    bad.weights = vec![MuscleWeight {
        muscle: "no_such_muscle".into(),
        sets: 1.0,
    }];
    let mut c = call(&mut account, 0);
    let result = c.import_file(ImportFileRequest {
        csv: STRONG.into(),
        unit: WeightUnit::Lb as i32,
        utc_offset_seconds: 0,
        unit_chosen: false,
        exercises: [("Walrus Press".to_string(), bad.key.clone())].into(),
        new_exercises: vec![bad],
    });
    assert!(result.is_err());
    assert!(c.events.is_empty());
    drop(c);
    assert!(account.workouts.is_empty());
}

#[test]
fn stronglifts_through_the_api() {
    let mut account = Account::default();
    let preview = call(&mut account, 0)
        .view()
        .preview_import(PreviewImportRequest {
            csv: STRONGLIFTS.into(),
            unit: WeightUnit::Lb as i32,
            utc_offset_seconds: 0,
            unit_chosen: false,
        })
        .unwrap();
    assert_eq!(preview.source, "stronglifts");
    assert_eq!((preview.workouts, preview.sets), (2, 14));
    assert!(!preview.unit_given);
    // The heaviest set as written, whatever unit it was read in.
    assert_eq!(preview.heaviest_exercise, "Deadlift");
    assert_eq!((preview.heaviest_weight, preview.heaviest_reps), (155.0, 5));
    let kg = call(&mut account, 1)
        .view()
        .preview_import(PreviewImportRequest {
            csv: STRONGLIFTS.into(),
            unit: WeightUnit::Kg as i32,
            utc_offset_seconds: 0,
            unit_chosen: false,
        })
        .unwrap();
    assert_eq!(kg.heaviest_weight, 155.0);
    // Picked, the unit holds and the preview says it.
    assert_eq!(preview.unit, WeightUnit::Lb as i32);
    let chosen = call(&mut account, 2)
        .view()
        .preview_import(PreviewImportRequest {
            csv: HEVY.into(),
            unit: WeightUnit::Lb as i32,
            utc_offset_seconds: 0,
            unit_chosen: true,
        })
        .unwrap();
    assert!(chosen.unit_given);
    assert_eq!(chosen.unit, WeightUnit::Lb as i32);
    assert_eq!(chosen.heaviest_weight, 100.0);
    let stated = call(&mut account, 3)
        .view()
        .preview_import(PreviewImportRequest {
            csv: HEVY.into(),
            unit: WeightUnit::Lb as i32,
            utc_offset_seconds: 0,
            unit_chosen: false,
        })
        .unwrap();
    assert_eq!(stated.unit, WeightUnit::Kg as i32);
    let matched: Vec<(&str, &str)> = preview
        .exercises
        .iter()
        .map(|e| (e.name.as_str(), e.exercise.as_str()))
        .collect();
    assert_eq!(
        matched,
        [
            ("Squat", "squat"),
            ("Bench Press", "bench_press"),
            ("Deadlift", "deadlift"),
            ("Chinups", "chin_up"),
        ]
    );
}

/// An export doesn't time its sets: each is a minute's lifting and the
/// rest of the workout is rest between them, never yapping.
#[test]
fn imported_sets_rest_between_them() {
    let export = read(HEVY, Weights::AsStated(lb()), 0).unwrap();
    let p = Program::builtin();
    let chosen: HashMap<String, String> = [
        ("Bench Press (Barbell)", "bench_press"),
        ("Pull Up", "pull_up"),
    ]
    .into_iter()
    .map(|(a, b)| (a.to_string(), b.to_string()))
    .collect();
    let held: Vec<WorkoutRecord> = Vec::new();
    let (out, _) = workouts(&export, &p, &chosen, &held);
    let w = &out[0];
    let summary = crate::progress::compute_workout_summary(
        w.workout.as_ref().unwrap(),
        &w.proposed_sets,
        &w.completed_sets,
    );
    assert_eq!(summary.yapping_ms, 0);
    assert_eq!(summary.lifting_ms, 3 * 60_000);
    // Lifting and resting fill the workout from its first set's start.
    let first = w.completed_sets[0].started_at_ms;
    let end = w.workout.as_ref().unwrap().ended_at_ms;
    assert_eq!(summary.lifting_ms + summary.resting_ms, end - first);
}

/// Names people type in Strong for the built-in lifts, from a real export:
/// the equipment among the words and written apart ("dumb bells"), words
/// in any order, position words the lift's name leaves out, a letter off.
/// And what is none of them, or could be two, stays a lift of its own to
/// sort rather than a guess: equipment that loads another way, a position
/// that contradicts, help (assisted), a name several lifts fit.
#[test]
fn names_people_type() {
    let p = Program::builtin();
    let m = |name: &str| match_exercise(&p, name, LiftMeasure::Reps);
    for (name, key) in [
        ("Incline press dumb bells", "incline_dumbbell_press"),
        ("Incline Bench Press (Dumbbell)", "incline_dumbbell_press"),
        ("incline DB press", "incline_dumbbell_press"),
        ("Press, incline, dumbbells", "incline_dumbbell_press"),
        ("Incline Dumbell Press", "incline_dumbbell_press"),
        ("Inclne Dumbbell Press", "incline_dumbbell_press"),
        ("Dumb bell row", "dumbbell_row"),
        ("Bent Over One Arm Row (Dumbbell)", "dumbbell_row"),
        // The seated one is the horizontal one, once the app has it.
        (
            "Seated Leg Press (Machine)",
            if p.small() {
                "horizontal_leg_press"
            } else {
                "leg_press"
            },
        ),
        ("Seated Calf Raise (Plate Loaded)", "seated_calf_raise"),
        ("Standing Calf Raises", "calf_raise"),
        ("Strict Military Press (Barbell)", "overhead_press"),
        ("OHP", "overhead_press"),
        ("RDL", "romanian_deadlift"),
        ("Skull Crushers (EZ Bar)", "skull_crusher"),
        ("Triceps Extension", "overhead_tricep_extension"),
        ("Pull-Ups", "pull_up"),
        ("Chest Flyes (Cable)", "cable_fly"),
        ("Crunches", "crunch"),
        ("Bench Press", "bench_press"),
        (
            "Standing Calf Raise (Machine)",
            "standing_calf_raise_machine",
        ),
        ("Decline Bench Press (Barbell)", "decline_bench_press"),
        ("Seated Leg Curl (Machine)", "seated_leg_curl"),
        ("Lateral Raise (Cable)", "cable_lateral_raise"),
        ("Romanian Deadlift (Dumbbell)", "dumbbell_romanian_deadlift"),
        ("Bicep Curl (EZ Bar)", "barbell_curl"),
    ] {
        assert_eq!(m(name).as_deref(), Some(key), "{name}");
    }
    for name in [
        "Chin Up (Assisted)",
        "Chest Fly",
        "Curl",
        "Row",
        "Rotator cuff dumb Bell",
        "prayo",
        "21",
    ] {
        assert_eq!(m(name), None, "{name}");
    }
    // Exercises of their own once the app has them.
    for (name, key) in [
        ("Lat Pulldown (Machine)", "machine_pulldown"),
        ("Squat (Dumbbell)", "dumbbell_squat"),
    ] {
        assert_eq!(m(name).as_deref(), p.small().then_some(key), "{name}");
    }
}

/// A lift picked in the preview for a name the import gave another (or
/// none) remembers the name, in the program the import records; one it
/// matched anyway learns nothing.
#[test]
fn a_lift_picked_for_a_name_remembers_it() {
    let mut account = Account::default();
    let preview = call(&mut account, 0)
        .view()
        .preview_import(PreviewImportRequest {
            csv: STRONG.into(),
            unit: WeightUnit::Lb as i32,
            utc_offset_seconds: 0,
            unit_chosen: false,
        })
        .unwrap();
    let mut chosen: HashMap<String, String> = preview
        .exercises
        .iter()
        .filter(|e| !e.exercise.is_empty())
        .map(|e| (e.name.clone(), e.exercise.clone()))
        .collect();
    chosen.insert("Walrus Press".into(), "overhead_press".into());
    let mut c = call(&mut account, 1);
    c.import_file(ImportFileRequest {
        csv: STRONG.into(),
        unit: WeightUnit::Lb as i32,
        utc_offset_seconds: 0,
        unit_chosen: false,
        exercises: chosen,
        new_exercises: Vec::new(),
    })
    .unwrap();
    let events = std::mem::take(&mut c.events);
    drop(c);
    for account in [&account, &fold(&events)] {
        let press = account.program.exercise("overhead_press").unwrap();
        assert_eq!(press.also_called.last().unwrap(), "Walrus Press");
        let squat = account.program.exercise("squat").unwrap();
        let apps = Program::builtin();
        assert_eq!(
            squat.also_called,
            apps.exercise("squat").unwrap().also_called
        );
    }
}

/// By small muscles, a lift of their own is guessed by the word of its name
/// few others have; one whose name says nothing counts for nothing.
#[test]
fn small_muscles_are_guessed_only_on_evidence() {
    let account = Account {
        program: crate::program::Program::builtin_small(),
        ..Account::default()
    };
    let program = &account.program;
    let guess = |name: &str| {
        let row = Row {
            exercise: name.into(),
            kind: Kind::Working,
            weight_lb: 70.0,
            reps: 8,
            seconds: 0,
            metres: 0,
        };
        let draft = matching::draft_for(program, name, &[&row], &FastSet::default());
        let weights = draft.weights.into_iter();
        weights
            .map(|w| (w.muscle, w.sets))
            .collect::<HashMap<_, _>>()
    };
    let reps = crate::program::Measure::Reps;
    let first = likely(program, "Viking Shoulder Machine", reps)[0];
    assert_eq!(first.key, "viking_press");
    let viking = guess("Viking Shoulder Machine");
    assert_eq!(viking["deltoid_anterior"], 1.0);
    assert!(!viking.contains_key("core"));
    assert!(guess("Kettle bell tilt").is_empty());
    assert!(likely(program, "Barbell thing", reps).is_empty());
}
