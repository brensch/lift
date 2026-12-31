use super::*;
use crate::muscles::standard_groups;

fn found(words: &str) -> Vec<String> {
    let wanted = Search {
        words: words.into(),
        ..Default::default()
    };
    let program = &Program::builtin_small();
    let found = search(program, standard_groups(), &wanted);
    found.iter().map(|f| f.exercise.key.clone()).collect()
}

/// What people type finds the exercise they mean, first.
#[test]
fn what_is_typed_finds_the_exercise() {
    for (typed, key) in [
        ("bench press", "bench_press"),
        ("db incline press", "incline_dumbbell_press"),
        ("incline db bench", "incline_dumbbell_press"),
        ("press overhead", "overhead_press"),
        ("ohp", "overhead_press"),
        ("rdl", "romanian_deadlift"),
        ("pull ups", "pull_up"),
        ("pullup", "pull_up"),
        ("Squats", "squat"),
        ("sqaut", "squat"),
        ("deadlfit", "deadlift"),
    ] {
        let found = found(typed);
        assert_eq!(
            found.first().map(String::as_str),
            Some(key),
            "{typed}: {found:?}"
        );
    }
    assert!(found("no such thing at all").is_empty());
}

/// A muscle or what loads it finds an exercise too, and nothing typed is
/// everything.
#[test]
fn muscles_and_equipment_are_words_too() {
    assert!(found("cable triceps").contains(&"tricep_pushdown".to_string()));
    assert!(found("soleus").contains(&"seated_calf_raise".to_string()));
    assert_eq!(found("").len(), catalogue::exercises().len());
}

/// By muscle, by group, by equipment and by family, each on its own.
#[test]
fn filters_narrow_it() {
    let program = &Program::builtin_small();
    let of = |wanted: &Search| search(program, standard_groups(), wanted);
    let calves = of(&Search {
        muscle: "calves".into(),
        ..Default::default()
    });
    assert!(!calves.is_empty());
    let soleus = of(&Search {
        muscle: "soleus".into(),
        ..Default::default()
    });
    assert!(soleus.iter().all(|f| f.exercise.trains["soleus"] >= 0.5));
    let family = of(&Search {
        family: "bench_press".into(),
        ..Default::default()
    });
    assert_eq!(family[0].exercise.key, "bench_press");
    assert_eq!(family.len(), family[0].variations + 1);
}

/// The person's own come before the app's where the words fit both alike,
/// and one like another is said to be.
#[test]
fn their_own_come_first_and_the_alike_are_named() {
    let mut program = (*Program::builtin_small()).clone();
    let mut own = program.exercise("bench_press").unwrap().clone();
    own.key = "my_bench".into();
    own.name = "Bench Press With Anvils".into();
    own.builtin = false;
    let alike = similar(&program, &own, 3);
    assert_eq!(alike.len(), 3);
    assert!(alike.iter().all(|e| e.name.contains("Bench Press")));
    // A word in common isn't enough: a yoke walk is no crab walk.
    let mut yoke = own.clone();
    yoke.key = "my_yoke_walk".into();
    yoke.name = "Yoke Walk".into();
    yoke.equipment = crate::program::EquipmentStyle::Machine;
    yoke.measure = crate::program::Measure::Metres;
    let quads = standard_groups().get("quads").unwrap().muscles.iter();
    yoke.trains = quads.map(|m| (m.clone(), 1.0)).collect();
    for group in ["lower_back", "glutes", "traps"] {
        let helps = standard_groups().get(group).unwrap().muscles.iter();
        yoke.trains.extend(helps.map(|m| (m.clone(), 0.5)));
    }
    let none = similar(&program, &yoke, 3);
    assert!(none.is_empty(), "{none:?}");
    program.put_exercise(own);
    let wanted = Search {
        words: "bench press with".into(),
        ..Default::default()
    };
    let found = search(&program, standard_groups(), &wanted);
    assert_eq!(found[0].exercise.key, "my_bench");
}

/// One letter wrong, missing, extra or two swapped, in a word of four or
/// more.
#[test]
fn nearly_is_one_letter() {
    for (a, b) in [
        ("squat", "sqaut"),
        ("press", "pres"),
        ("curl", "curll"),
        ("rows", "rowz"),
    ] {
        assert!(nearly(a, b), "{a} {b}");
    }
    for (a, b) in [("row", "raw"), ("squat", "split"), ("press", "dress2")] {
        assert!(!nearly(a, b), "{a} {b}");
    }
}

/// Everything there is, looked through without a word: the lifts most
/// people do come first, as the list has them, and every one of them is an
/// exercise.
#[test]
fn the_everyday_lifts_come_first() {
    let known = known();
    for key in known.common.iter().chain(known.said.keys()) {
        assert!(catalogue::exercise(key).is_some(), "no exercise {key}");
    }
    let mut once = known.common.clone();
    once.sort();
    once.dedup();
    assert_eq!(once.len(), known.common.len(), "one is there twice");
    let program = Program::builtin_small();
    let found = search(&program, standard_groups(), &Search::default());
    let keys: Vec<&str> = found.iter().map(|f| f.exercise.key.as_str()).collect();
    assert_eq!(keys[..known.common.len()], known.common);
    let after = &keys[known.common.len()..];
    let first_base = after.iter().map(|key| catalogue::variation_of(key));
    let bases = first_base.take_while(Option::is_none).count();
    let rest = &after[bases..];
    assert!(rest
        .iter()
        .all(|key| catalogue::variation_of(key).is_some()));
}

/// A lift most people do comes before one whose name only begins with what
/// was typed, and a word before letters of a longer one.
#[test]
fn what_most_do_comes_before_what_begins_alike() {
    for (typed, first) in [
        (
            "dips",
            &["chest_dip", "tricep_dip", "bench_dip", "machine_dip"][..],
        ),
        (
            "push ups",
            &["push_up", "diamond_push_up", "incline_push_up"],
        ),
        (
            "leg raise",
            &["hanging_leg_raise", "hanging_knee_raise", "lying_leg_raise"],
        ),
        ("sled", &["sled_push", "sled_pull"]),
        ("ab machine", &["machine_crunch"]),
        ("hypers", &["back_extension"]),
        ("outer thigh machine", &["hip_abduction"]),
        ("split squat", &["split_squat", "bulgarian_split_squat"]),
    ] {
        let found = found(typed);
        assert_eq!(found[..first.len()], *first, "{typed}");
    }
}

/// A muscle is looked by what it was called before too, and an exercise
/// isn't found by the words that only say where a muscle is.
#[test]
fn a_muscles_old_name_finds_it_still() {
    for (id, words) in &known().muscles {
        assert!(catalogue::muscle(id).is_some(), "no muscle {id}");
        assert!(!words.is_empty(), "{id}");
    }
    assert_eq!(found("little lat"), found("teres major"));
    assert!(!found("knee").contains(&"hack_squat".to_string()));
    assert!(!found("shoulder blade").contains(&"barbell_row".to_string()));
}
