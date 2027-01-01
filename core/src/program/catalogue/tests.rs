use std::collections::BTreeSet;

use super::*;
use crate::program::{name_key, validate::valid_key, Program};

const IDS: &str = include_str!("../../../tests/testdata/muscle_part_ids.txt");
const KEYS: &str = include_str!("../../../tests/testdata/exercise_keys.txt");
const REVIEWED: &str = include_str!("../../../tests/testdata/reviewed_group_credits.json");
const DIFFERENCES: &str = include_str!("../../../tests/testdata/group_credit_differences.json");
const TRAINS: &str = include_str!("../../../tests/testdata/exercise_muscles.txt");

/// Compares with a file kept beside the tests; `UPDATE_CATALOGUE=1` writes
/// it again, for a change someone means and then reads.
fn kept(name: &str, was: &str, now: &str) {
    if std::env::var_os("UPDATE_CATALOGUE").is_some() {
        let path = format!("{}/tests/testdata/{name}", env!("CARGO_MANIFEST_DIR"));
        std::fs::write(path, now).unwrap();
        return;
    }
    let (was, now): (BTreeSet<_>, BTreeSet<_>) = (was.lines().collect(), now.lines().collect());
    let gone: Vec<_> = was.difference(&now).collect();
    let new: Vec<_> = now.difference(&was).collect();
    assert!(
        gone.is_empty() && new.is_empty(),
        "{name} says otherwise. Gone: {gone:#?}\nNew: {new:#?}\nIf you mean it: \
         UPDATE_CATALOGUE=1 cargo test -p schlift-core catalogue, and read the diff"
    );
}

#[test]
fn a_muscles_id_is_permanent() {
    let now: Vec<String> = muscles()
        .iter()
        .map(|m| format!("{}\t{}", m.id, m.anatomical_name))
        .collect();
    let was: BTreeSet<&str> = IDS.lines().collect();
    let gone: Vec<&&str> = was
        .iter()
        .filter(|w| !now.iter().any(|n| n == **w))
        .collect();
    assert!(
        gone.is_empty(),
        "stored, so it never means another: {gone:?}"
    );
    assert_eq!(
        now.len(),
        was.len(),
        "a new one goes in muscle_part_ids.txt"
    );
    assert!(muscles().iter().all(|m| m.size > 0 && m.recovery_hours > 0));
}

/// Keys are recorded on every set: one is added to the list when it
/// ships, and none is ever taken out of it or of the file.
#[test]
fn an_exercises_key_is_permanent() {
    let now: BTreeSet<&str> = exercises().iter().map(|e| e.key.as_str()).collect();
    assert_eq!(now.len(), exercises().len(), "a key twice");
    let keys: String = exercises().iter().map(|e| format!("{}\n", e.key)).collect();
    if std::env::var_os("UPDATE_CATALOGUE").is_none() {
        for key in KEYS.lines() {
            assert!(now.contains(key), "{key} shipped: retire it, never drop it");
        }
    }
    kept("exercise_keys.txt", KEYS, &keys);
    // Every key the app had before this file is still here.
    for lift in &Program::builtin_before().exercises {
        assert!(now.contains(lift.key.as_str()), "{}", lift.key);
    }
}

#[test]
fn no_group_is_called_what_a_muscle_is() {
    for group in standard_groups() {
        assert!(muscle(&group.id).is_none(), "{}", group.id);
        assert!(!group.muscles.is_empty());
        for id in &group.muscles {
            assert!(muscle(id).is_some(), "{}: no muscle {id:?}", group.id);
        }
    }
}

#[test]
fn every_exercise_is_sound() {
    let mut names = BTreeSet::new();
    for e in exercises() {
        let key = &e.key;
        assert!(valid_key(key), "{key}");
        assert!(names.insert(name_key(&e.name)), "{key}: {:?} twice", e.name);
        assert!((1..=60).contains(&e.name.chars().count()), "{key}: name");
        assert!(
            (1..=12).contains(&e.short_name.chars().count()),
            "{key}: short name"
        );
        assert!(e.description.chars().count() <= 500, "{key}: description");
        assert!(!e.form.trim().is_empty(), "{key}: no cues");
        assert!(e.form.chars().count() <= 500, "{key}: form");
        assert!(!e.one_dumbbell || e.equipment == EquipmentStyle::Dumbbell);
        for (id, amount) in &e.trains {
            assert!(muscle(id).is_some(), "{key}: no muscle {id:?}");
            assert!([0.25, 0.5, 1.0].contains(amount), "{key}: {id} {amount}");
        }
        assert!(
            e.trains.values().any(|n| *n >= 0.5),
            "{key}: works nothing at half a set or more"
        );
        for other in [&e.easier, &e.harder] {
            assert!(
                other.is_empty() || exercise(other).is_some(),
                "{key}: {other}"
            );
        }
    }
}

/// Each exercise's muscles, whole: a change to a base shows every
/// variation it moves.
#[test]
fn what_each_exercise_works_is_written_down() {
    let mut out = String::new();
    for e in exercises() {
        let mut works: Vec<_> = e.trains.iter().collect();
        works.sort_by(|a, b| b.1.total_cmp(a.1).then(a.0.cmp(b.0)));
        let works: Vec<String> = works.iter().map(|(m, n)| format!("{m} {n}")).collect();
        out.push_str(&format!("{}: {}\n", e.key, works.join(", ")));
    }
    kept("exercise_muscles.txt", TRAINS, &out);
}

/// The amounts people reviewed, by group, for the first 235: the most an
/// exercise gives any muscle of a group is what was reviewed, but where a
/// difference is written down with its reason.
#[test]
fn each_groups_largest_amount_is_as_reviewed() {
    #[derive(Deserialize)]
    struct Difference {
        exercise: String,
        group: String,
        reviewed: f32,
        now: f32,
        why: String,
    }
    let reviewed: BTreeMap<String, BTreeMap<String, f32>> = serde_json::from_str(REVIEWED).unwrap();
    let mut meant: BTreeMap<(String, String), Difference> =
        serde_json::from_str::<Vec<Difference>>(DIFFERENCES)
            .unwrap()
            .into_iter()
            .map(|d| ((d.exercise.clone(), d.group.clone()), d))
            .collect();
    assert_eq!(reviewed.len(), 235);
    for (key, credits) in &reviewed {
        let e = exercise(key).unwrap();
        // Nobody was asked about the groups that came after.
        let asked = |g: &&MuscleGroup| !crate::muscles::FEW_LIFTS.contains(&g.id.as_str());
        for group in standard_groups().iter().filter(asked) {
            let was = credits.get(&group.id).copied().unwrap_or(0.0);
            let amounts = group.muscles.iter().filter_map(|m| e.trains.get(m));
            let now = amounts.copied().fold(0.0, f32::max);
            match meant.remove(&(key.clone(), group.id.clone())) {
                Some(d) => {
                    assert_eq!((d.reviewed, d.now), (was, now), "{key} {}", group.id);
                    assert!(!d.why.is_empty() && was != now, "{key} {}", group.id);
                }
                None => assert_eq!(was, now, "{key} {}: say why in the list", group.id),
            }
        }
    }
    assert!(meant.is_empty(), "differences that aren't");
}

/// The seven of the first 235 filed under another base since, each with the
/// base it has now ("": it is one itself). No other moves.
const MOVED: [(&str, &str); 7] = [
    ("side_plank", ""),
    ("reverse_plank", ""),
    ("swiss_ball_leg_curl", ""),
    ("reverse_crunch", ""),
    ("pike_push_up", ""),
    ("smith_machine_incline_press", "bench_press"),
    ("smith_machine_shoulder_press", "overhead_press"),
];

/// Those of the first 235 that go up by distance or time and then by weight:
/// from an estimated max, which metres and seconds say nothing of, a second
/// session of a farmer's carry fell from 65 lb to 12.5.
const BY_STEPS: [(&str, f32, i32); 6] = [
    ("farmers_carry", 5.0, 10),
    ("suitcase_carry", 5.0, 10),
    ("overhead_carry", 0.0, 5),
    ("sled_push", 10.0, 10),
    ("sled_pull", 10.0, 10),
    ("plate_pinch", 0.0, 5),
];

/// What people's sessions were done by stays as it was for each of the first
/// 235: what loads it, what it counts, each side or one dumbbell, its
/// settings and its base. What it is called and how it is described may be
/// put better. (Its muscles: `what_each_exercise_works_is_written_down`.)
#[test]
fn the_first_235_load_and_count_as_they_did() {
    for was in &Program::builtin_before().exercises {
        let now = exercise(&was.key).unwrap_or_else(|| panic!("{} is gone", was.key));
        assert_eq!(now.equipment, was.equipment, "{}: equipment", was.key);
        assert_eq!(now.measure, was.measure, "{}: measure", was.key);
        assert_eq!(now.per_side, was.per_side, "{}: per_side", was.key);
        assert_eq!(now.one_dumbbell, was.one_dumbbell, "{}: dumbbells", was.key);
        let mut settings = was.settings.clone();
        if let Some((_, increment_lb, rep_step)) = BY_STEPS.iter().find(|(key, ..)| *key == was.key)
        {
            settings.progression = Some(crate::program::Progression::Double {
                increment_lb: *increment_lb,
                rep_step: *rep_step,
            });
        }
        assert_eq!(now.settings, settings, "{}: settings", was.key);
    }
    let bases = include_str!("../../../tests/testdata/first_exercise_bases.txt");
    assert_eq!(bases.lines().count(), 235);
    for line in bases.lines() {
        let (key, was) = line.split_once('\t').unwrap();
        let now = variation_of(key).unwrap_or("");
        let moved = MOVED.contains(&(key, now));
        assert!(now == was || moved, "{key}: from {was:?} to {now:?}");
    }
}

#[test]
fn a_variation_says_only_what_differs() {
    let base = r#"{"key":"a","name":"A","short_name":"A","equipment":"barbell",
        "trains":{"soleus":1,"gracilis":0.5},"settings":{"reps":[5,8],"warmups":true},
        "per_side":true,"description":"","form":["One.","Two."]}"#;
    let varied = r#"{"key":"b","name":"B","short_name":"B","variation_of":"a",
        "trains":{"soleus":0.5,"gracilis":0,"sartorius":1},"settings":{"warmups":null},
        "description":"Mine."}"#;
    let read_both = |second: &str| read(&format!("[{base},{second}]"));
    let c = read_both(varied).unwrap();
    let b = c.exercises.get("b").unwrap();
    assert_eq!(
        b.trains,
        [("soleus".to_string(), 0.5), ("sartorius".into(), 1.0)].into()
    );
    assert_eq!(b.settings.warmups, None);
    assert!(b.settings.reps.is_some() && b.per_side);
    assert_eq!(
        (b.form.as_str(), b.description.as_str()),
        ("One.\nTwo.", "Mine.")
    );
    assert_eq!(c.bases.get("b").map(String::as_str), Some("a"));

    let unknown = varied.replace(r#""variation_of":"a""#, r#""variation_of":"z""#);
    assert!(read_both(&unknown).is_err());
    let itself = varied.replace(r#""variation_of":"a""#, r#""variation_of":"b""#);
    assert!(read_both(&itself).is_err(), "one level deep");
}
