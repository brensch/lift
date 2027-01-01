use super::*;
use crate::program::Exercises;

/// The programme as it was in the app's first weeks: ten muscle groups, and
/// each built-in exercise of then as it first shipped.
fn first_shipped() -> Program {
    let mut document = (*Program::builtin_before()).clone();
    document
        .muscles
        .retain(|m| !["traps", "rear_delts", "forearms", "adductors"].contains(&m.key.as_str()));
    let read: Shipped = serde_json::from_str(SHIPPED_JSON).unwrap();
    let mut seen = BTreeSet::new();
    let first = read
        .first
        .into_iter()
        .filter(|e| seen.insert(e.key.clone()));
    let whole = first.map(|e| {
        let now = document.exercise(&e.key).unwrap().clone();
        let weights = e.weights.clone().unwrap();
        ExerciseDef {
            weights,
            ..e.over(now)
        }
    });
    let whole: Vec<ExerciseDef> = whole.collect();
    document.exercises = Exercises::from(whole);
    document
}

/// An account from then never chose any of it: nothing of it is a change of
/// theirs, and they get the groups as they are now.
#[test]
fn what_the_app_once_shipped_is_nobodys_change() {
    let document = first_shipped();
    assert_eq!(document.exercise("shrug").unwrap().weights["back"], 1.0);
    let read = converted(&document, &document);
    assert_eq!(read.changed_muscles, Vec::<String>::new());
    assert!(read.program.exercises.is_empty());
    assert_eq!(read.groups, MuscleGroups::default());
    assert!(read.hours.is_empty() && read.own_groups.is_empty());
    let now = Program::builtin_before();
    let read = converted(&now, &now);
    assert!(read.program.exercises.is_empty());
}

/// Every way every built-in exercise shipped, on its own, is no change.
#[test]
fn every_way_an_exercise_shipped_is_known() {
    let now = Program::builtin_before();
    let read: Shipped = serde_json::from_str(SHIPPED_JSON).unwrap();
    for way in read.first.into_iter().chain(read.later) {
        let mut document = (*now).clone();
        let key = way.key.clone();
        let weights = way.weights.clone().unwrap();
        let whole = ExerciseDef {
            weights,
            settings: Default::default(),
            ..way.over(document.exercise(&key).unwrap().clone())
        };
        document.exercises.update(&key, |e| {
            let settings = e.settings.clone();
            *e = ExerciseDef { settings, ..whole };
        });
        let read = converted(&document, &document);
        assert!(read.changed_muscles.is_empty(), "{key}");
    }
}

/// One they did change, on a programme from then, is changed from what it was
/// then: only the muscle they moved moves.
#[test]
fn a_change_on_an_old_default_is_that_change() {
    let mut document = first_shipped();
    document.exercises.update("shrug", |e| {
        e.weights.insert("biceps".into(), 0.25);
    });
    let read = converted(&document, &document);
    assert_eq!(read.changed_muscles, ["shrug"]);
    let apps = &catalogue::exercise("shrug").unwrap().trains;
    let mut wanted = apps.clone();
    for m in &standard("biceps").unwrap().muscles {
        wanted.insert(m.clone(), 0.25);
    }
    assert_eq!(read.program.exercise("shrug").unwrap().trains, wanted);
}

/// In a programme of ten groups the back is the traps' middle and lower part
/// too, and the shoulders all three heads.
#[test]
fn ten_groups_hold_what_later_ones_split() {
    let mut document = first_shipped();
    document.exercises.push(ExerciseDef {
        key: "my_row".into(),
        name: "My Row".into(),
        weights: [("back".to_string(), 1.0), ("shoulders".to_string(), 0.5)].into(),
        ..document.exercise("squat").unwrap().clone()
    });
    let read = converted(&document, &document);
    let trains = &read.program.exercise("my_row").unwrap().trains;
    assert_eq!(trains["trapezius_middle"], 1.0);
    assert_eq!(trains["deltoid_posterior"], 0.5);
    assert!(!trains.contains_key("trapezius_upper"));
}

/// Light work of their own (a stretch at a quarter of a set) stays as it was,
/// and their programme can still be changed and saved.
#[test]
fn light_exercises_of_their_own_are_no_fault() {
    let mut document = (*Program::builtin_before()).clone();
    for (key, amount) in [("my_stretch", 0.25), ("my_rehab", 0.1)] {
        document.exercises.push(ExerciseDef {
            key: key.into(),
            name: key.into(),
            weights: [("core".to_string(), amount)].into(),
            ..document.exercise("plank").unwrap().clone()
        });
    }
    let program = converted(&document, &document).program;
    let faults: Vec<_> = crate::program::check(&program)
        .into_iter()
        .filter(|p| p.error)
        .collect();
    assert_eq!(faults, []);
    let edits = [
        serde_json::json!({ "set": "exercises[my_rehab].name", "value": "Rehab" }),
        serde_json::json!({ "set": "defaults.rest_seconds", "value": 100 }),
    ];
    let edited = |edits: &[serde_json::Value]| crate::program::edit::apply(&program, edits);
    let (saved, problems) = crate::program::validate(&edited(&edits).unwrap().to_string());
    assert!(problems.iter().all(|p| !p.error), "{problems:?}");
    let rehab = saved.unwrap().exercise("my_rehab").unwrap().trains.clone();
    assert!(rehab.values().all(|amount| *amount == 0.1));
    // Said anew, it is asked of.
    let odd = serde_json::json!({ "set": "exercises[my_rehab].trains", "value": { "core": 0.3 } });
    let why = edited(&[odd]).unwrap_err().message;
    assert!(why.contains("1, 0.5 or 0.25"), "{why}");
    let light =
        serde_json::json!({ "set": "exercises[my_rehab].trains", "value": { "core": 0.25 } });
    let why = edited(&[light]).unwrap_err().message;
    assert!(why.contains("at least half a set"), "{why}");
}

/// Every muscle a person's programme could count is on the figure, so none of
/// their week is missing from it before their account counts by small ones.
#[test]
fn every_muscle_of_a_programme_before_is_on_the_figure() {
    let before = Program::builtin_before();
    assert!(!before.small() && !before.muscles.is_empty());
    for m in &before.muscles {
        let on = shown_on(&before, m);
        assert!(!on.is_empty(), "{} is nowhere", m.key);
        for id in &on {
            assert!(catalogue::muscle(id).is_some(), "{}: no {id}", m.key);
        }
    }
}
