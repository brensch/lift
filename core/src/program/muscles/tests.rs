use serde_json::{json, Value};

use super::super::{check, edit, validate};
use super::*;

/// Every id that has ever been a part's, and the muscle it is: only added
/// to.
const EVERY_ID: &str = include_str!("../../../tests/testdata/muscle_part_ids.txt");

fn builtin() -> Program {
    (*Program::builtin()).clone()
}

/// The built-in program counting the sixteen groups, by the name the
/// document will have for them, with a group of the person's own.
fn new_shape() -> Value {
    let mut doc = serde_json::to_value(builtin()).unwrap();
    let map = doc.as_object_mut().unwrap();
    map.remove("muscles");
    let mut groups: Vec<Value> = builtin_groups()
        .iter()
        .map(|g| {
            json!({"key": g.key, "region": g.region, "tracked": g.tracked,
                   "recovery_hours": g.recovery_hours})
        })
        .collect();
    groups.push(json!({
        "key": "upper_chest", "name": "Upper chest", "short_name": "Upper chest",
        "region": "chest", "id": "0b7c", "parts": ["pectoralis_major_clavicular"]
    }));
    map.insert("muscle_groups".into(), groups.into());
    for lift in map["exercises"].as_array_mut().unwrap() {
        let weights = lift["weights"].as_object_mut().unwrap();
        if let Some(amount) = weights.remove(SHOULDERS) {
            weights.insert("front_delts".into(), amount);
        }
    }
    doc
}

fn errors(program: &Program) -> Vec<String> {
    let problems = check(program).into_iter().filter(|p| p.error);
    problems.map(|p| p.path).collect()
}

/// A part keeps its id for good, and an id its muscle.
#[test]
fn a_parts_id_is_never_taken_away_or_reused() {
    let ever: Vec<(&str, &str)> = EVERY_ID
        .lines()
        .map(|line| line.split_once('\t').unwrap())
        .collect();
    let now: Vec<(&str, &str)> = parts()
        .iter()
        .map(|p| (p.id.as_str(), p.anatomical_name.as_str()))
        .collect();
    for part in &ever {
        assert!(now.contains(part), "{part:?} is gone, or another muscle");
    }
    for part in &now {
        assert!(ever.contains(part), "add {part:?} to muscle_part_ids.txt");
    }
    let ids: BTreeSet<&str> = now.iter().map(|(id, _)| *id).collect();
    assert_eq!(ids.len(), now.len(), "an id twice");
    assert_eq!(ids.len(), ever.len(), "an id twice, once");
}

#[test]
fn the_built_in_groups_are_sound_and_share_no_part() {
    let mut seen = BTreeSet::new();
    let mut keys = BTreeSet::new();
    for group in builtin_groups() {
        assert!(keys.insert(&group.key), "{} twice", group.key);
        assert!(!group.parts.is_empty(), "{}", group.key);
        for part in &group.parts {
            assert!(is_part(part), "{}: {part}", group.key);
            assert!(seen.insert(part), "{}: {part} is another's too", group.key);
        }
    }
    for part in parts() {
        assert!(super::super::validate::valid_key(&part.id), "{}", part.id);
        assert!(!part.name.trim().is_empty() && !part.anatomical_name.trim().is_empty());
    }
}

/// The fourteen everyone has are written as they always were, and each has
/// its parts once read.
#[test]
fn todays_muscles_are_written_as_before_and_read_with_parts() {
    let program = builtin();
    let mut seen = BTreeSet::new();
    for m in &program.muscles {
        assert!(!m.parts.is_empty(), "{}", m.key);
        for part in &m.parts {
            assert!(seen.insert(part.clone()), "{part} counts twice");
        }
        if let Some(group) = builtin_groups().iter().find(|g| g.key == m.key) {
            assert_eq!(
                (&group.name, &group.short_name, group.region, group.tracked),
                (&m.name, &m.short_name, m.region, m.tracked)
            );
            assert_eq!(Some(group.recovery_hours), m.recovery_hours);
            assert_eq!(group.parts, m.parts);
        }
    }
    for written in [
        serde_json::to_string(&program).unwrap(),
        crate::with_defaults(|| serde_json::to_string(&program).unwrap()),
        program.to_json(),
    ] {
        for new in ["\"parts\"", "\"muscle_groups\"", "deltoid"] {
            assert!(!written.contains(new), "{new}");
        }
    }
}

/// What is stored of them, to the letter: no name, as every app knows it.
#[test]
fn todays_muscles_are_stored_to_the_letter() {
    let stored = serde_json::to_string(&builtin().muscles[..2]).unwrap();
    assert_eq!(
        stored,
        r#"[{"key":"chest","region":"chest","recovery_hours":48},{"key":"back","region":"back","recovery_hours":48}]"#
    );
}

/// A document as it will be: read, kept whole, and sound; written back it
/// names every group an older app doesn't know.
#[test]
fn the_new_shape_reads_and_nothing_of_it_is_lost() {
    let doc = new_shape().to_string();
    let (program, problems) = validate(&doc);
    assert!(!problems.iter().any(|p| p.error), "{problems:?}");
    let program = program.unwrap();
    let side = program.muscle("side_delts").unwrap();
    assert_eq!(side.name, "Side delts");
    assert_eq!(side.parts, ["deltoid_lateral", "supraspinatus"]);
    let own = program.muscle("upper_chest").unwrap();
    assert_eq!((own.id.as_str(), own.parts.len()), ("0b7c", 1));

    let written = serde_json::to_value(&program).unwrap();
    let groups = written["muscles"].as_array().unwrap();
    let find = |key: &str| groups.iter().find(|g| g["key"] == key).unwrap();
    assert_eq!(find("side_delts")["name"], "Side delts");
    assert_eq!(find("side_delts").get("parts"), None);
    assert_eq!(find("chest").get("name"), None);
    assert_eq!(
        find("upper_chest")["parts"],
        json!(["pectoralis_major_clavicular"])
    );
    assert_eq!(Program::parse(&written.to_string()).unwrap(), program);
}

/// One of the person's own that has a built-in group's key keeps its name
/// where it's stored: an app from before the group would find none.
#[test]
fn a_group_older_apps_dont_know_is_stored_with_its_name() {
    let own = json!({"key": "lower_back", "name": "Lower back", "short_name": "Low back",
                     "region": "back"});
    let m: MuscleDef = serde_json::from_value(own).unwrap();
    assert_eq!(m.parts, builtin_parts("lower_back").unwrap());
    let stored = serde_json::to_value(&m).unwrap();
    assert_eq!(
        (&stored["name"], &stored["short_name"]),
        (&json!("Lower back"), &json!("Low back"))
    );
}

#[test]
fn parts_and_ids_are_checked() {
    let mut p = builtin();
    let own = |key: &str, parts: &[&str], id: &str| MuscleDef {
        key: key.into(),
        name: key.into(),
        short_name: key.into(),
        region: Region::Chest,
        tracked: true,
        recovery_hours: None,
        target: None,
        parts: parts.iter().map(ToString::to_string).collect(),
        id: id.into(),
    };
    p.muscles.extend([
        own("fine", &["soleus"], "a-1"),
        own("none", &[], ""),
        own("unknown", &["soleus", "spleen"], "b"),
        own("twice", &["soleus", "soleus"], "b"),
        own("odd", &["soleus"], "No spaces"),
    ]);
    p.muscles[0].parts.pop();
    p.muscles[1].id = "mine".into();
    assert_eq!(
        errors(&p),
        [
            "muscles[chest].parts",
            "muscles[back].id",
            "muscles[unknown].parts[1]",
            "muscles[twice].parts[1]",
            "muscles[twice].id",
            "muscles[odd].id",
        ]
    );
}

/// An edit reaches the groups by either name, in a document of either.
#[test]
fn an_edit_names_the_groups_either_way() {
    let target = json!({"low": 3, "high": 6});
    for name in ["muscles", "muscle_groups"] {
        let edits = [
            json!({"set": format!("{name}[chest].target"), "value": target}),
            json!({"set": format!("{name}[grip]"), "value": {"name": "Grip", "region": "arms"}}),
            json!({"move": format!("{name}[grip]"), "before": format!("{name}[chest]")}),
        ];
        let doc = edit::apply(&builtin(), &edits).unwrap();
        let (program, problems) = validate(&doc.to_string());
        assert!(!problems.iter().any(|p| p.error), "{problems:?}");
        let program = program.unwrap();
        assert_eq!(program.band("chest"), (3, 6));
        assert_eq!(program.muscles[0].key, "grip");
        assert!(edit::part(&program, &format!("{name}[grip]")).is_ok());
        assert_eq!(
            edit::names_muscle_groups(&edits[2]),
            name == "muscle_groups"
        );
    }
}

/// A lift from a program that has the shoulders whole counts where they are
/// split, and back.
#[test]
fn a_lift_counts_by_the_groups_the_program_has() {
    let old = builtin();
    let new = Program::parse(&new_shape().to_string()).unwrap();
    let lift = |name: &str, weights: &[(&str, f32)]| {
        let mut lift = old.exercises[0].clone();
        lift.name = name.into();
        lift.weights = weights.iter().map(|(k, w)| (k.to_string(), *w)).collect();
        lift
    };
    let here = |p: &Program, lift: &ExerciseDef| -> Vec<(String, f32)> {
        p.weights_here(lift).into_iter().collect()
    };
    let press = lift(
        "Log press",
        &[("shoulders", 1.0), ("back", 0.5), ("grip", 1.0)],
    );
    let front = ("front_delts".to_string(), 1.0);
    assert_eq!(here(&new, &press), [("back".into(), 0.5), front]);
    let raise = lift("Lateral Raise", &[("shoulders", 1.0)]);
    assert_eq!(here(&new, &raise), [("side_delts".into(), 1.0)]);
    let split = lift(
        "Clean",
        &[
            ("front_delts", 0.5),
            ("side_delts", 1.0),
            ("lower_back", 1.0),
            ("back", 0.5),
        ],
    );
    assert_eq!(
        here(&old, &split),
        [("back".into(), 1.0), ("shoulders".into(), 1.0)]
    );
    assert_eq!(here(&new, &split).len(), 4);
}

mod counted_once {
    use super::*;

    fn with(groups: &[(&str, &[&str])]) -> Program {
        let mut p = builtin();
        for (key, parts) in groups {
            p.muscles.push(MuscleDef {
                key: key.to_string(),
                parts: parts.iter().map(ToString::to_string).collect(),
                ..p.muscles[0].clone()
            });
        }
        p
    }

    fn counted(p: &Program, counts: &[(&str, f32)]) -> Vec<bool> {
        let counts: Vec<(String, f32)> = counts.iter().map(|(k, n)| (k.to_string(), *n)).collect();
        p.counted_once(&counts)
    }

    /// Today's muscles share nothing, nor do the sixteen: all count, so
    /// every score is the sum it was.
    #[test]
    fn groups_that_share_nothing_all_count() {
        let new = Program::parse(&new_shape().to_string()).unwrap();
        for p in [&builtin(), &new] {
            let builtin = p.muscles.iter().filter(|m| m.id.is_empty());
            let all: Vec<(String, f32)> = builtin.map(|m| (m.key.clone(), 2.0)).collect();
            assert!(p.counted_once(&all).into_iter().all(|counted| counted));
        }
    }

    #[test]
    fn of_groups_that_share_a_part_the_larger_counts() {
        let p = with(&[
            ("upper_chest", &["pectoralis_major_clavicular"]),
            ("push", &["pectoralis_major_clavicular", "triceps_long"]),
            ("no_parts", &[]),
        ]);
        let two = |a: f32, b: f32| counted(&p, &[("chest", a), ("upper_chest", b)]);
        assert_eq!(two(3.0, 2.0), [true, false]);
        assert_eq!(two(1.0, 2.0), [false, true]);
        assert_eq!(two(2.0, 2.0), [true, false], "Home's order");
        // Push is in both chest's and triceps' way: when it isn't the most,
        // both of those count.
        let three = |push: f32| counted(&p, &[("push", push), ("chest", 3.0), ("triceps", 1.0)]);
        assert_eq!(three(2.0), [false, true, true]);
        assert_eq!(three(4.0), [true, false, false]);
        assert_eq!(
            counted(&p, &[("no_parts", 1.0), ("chest", 1.0)]),
            [true, true]
        );
    }
}
