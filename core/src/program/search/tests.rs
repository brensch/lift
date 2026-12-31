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

/// The first few of what `wanted` finds.
fn first(wanted: &Search, most: usize) -> Vec<String> {
    let program = &Program::builtin_small();
    let found = search(program, standard_groups(), wanted);
    let found = found.iter().take(most);
    found.map(|f| f.exercise.key.clone()).collect()
}

/// What a group is short of is found by what gives it, not by what most
/// people do: a back short only of its rotator cuff has rows enough.
#[test]
fn what_is_missing_leads_by_what_gives_it() {
    let short_of = |short: &[(&str, f32)], words: &str| Search {
        words: words.into(),
        short_of: short.iter().map(|(id, n)| (id.to_string(), *n)).collect(),
        ..Default::default()
    };
    let cuff = [
        ("subscapularis", 10.0),
        ("infraspinatus", 10.0),
        ("teres_minor", 10.0),
    ];
    let found = first(&short_of(&cuff, ""), 8);
    assert_eq!(found[0], "cable_external_rotation");
    assert!(found.contains(&"cable_internal_rotation".to_string()));
    for row in ["barbell_row", "pull_up", "lat_pulldown"] {
        assert!(!found.contains(&row.to_string()), "{row}: {found:?}");
    }
    // Only what nears nothing of it is left out, and words narrow it.
    let upper = [("pectoralis_major_clavicular", 7.0)];
    let found = first(&short_of(&upper, ""), 2);
    assert_eq!(found, ["incline_dumbbell_press", "incline_bench_press"]);
    let found = first(&short_of(&upper, "cable"), 1);
    assert_eq!(found, ["low_cable_fly"]);
    // The more is missing of one, the more what gives it counts.
    let arms = |biceps, triceps| [("biceps_brachii_long", biceps), ("triceps_long", triceps)];
    let curls = first(&short_of(&arms(10.0, 1.0), ""), 1);
    let extensions = first(&short_of(&arms(1.0, 10.0), ""), 1);
    assert!(curls[0].contains("curl"), "{curls:?}");
    assert_eq!(extensions, ["skull_crusher"]);
}

/// The whole of what is typed a muscle or a group: what works it most is
/// first, before what only begins with the words.
#[test]
fn a_muscle_typed_alone_finds_what_works_it() {
    for (typed, wanted) in [
        ("side delts", "lateral_raise"),
        ("rear delts", "rear_delt_fly"),
        ("calves", "calf_raise"),
        ("rotator cuff", "cable_external_rotation"),
        ("biceps", "dumbbell_curl"),
        ("chest", "bench_press"),
        ("hamstrings", "romanian_deadlift"),
        ("inner thigh", "hip_adduction"),
        ("upper chest", "incline_dumbbell_press"),
        ("obliques", "russian_twist"),
        ("hip flexors", "hanging_leg_raise"),
    ] {
        assert_eq!(found(typed)[0], wanted, "{typed}");
    }
    let side = found("side delts");
    let at = |key: &str| side.iter().position(|k| k == key).unwrap();
    assert!(at("machine_lateral_raise") < at("side_lying_rear_delt_fly"));
    // A muscle filtered by: what works it most, however few do it.
    let program = &Program::builtin_small();
    let soleus = Search {
        muscle: "soleus".into(),
        ..Default::default()
    };
    let soleus = search(program, standard_groups(), &soleus);
    let amounts: Vec<f32> = soleus.iter().map(|f| f.exercise.trains["soleus"]).collect();
    assert!(amounts.is_sorted_by(|a, b| a >= b), "{amounts:?}");
}

/// What to do in its place: the plainest with each other kind of equipment
/// first.
#[test]
fn the_plainest_with_other_equipment_is_offered_first() {
    let program = Program::builtin_small();
    for (key, ways) in [
        (
            "bench_press",
            "dumbbell_bench_press machine_chest_press cable_chest_press push_up",
        ),
        ("dumbbell_bench_press", "bench_press machine_chest_press"),
        ("push_up", "bench_press dumbbell_bench_press"),
        (
            "machine_chest_press",
            "bench_press dumbbell_bench_press cable_chest_press",
        ),
        (
            "incline_bench_press",
            "incline_dumbbell_press incline_machine_press",
        ),
        (
            "incline_dumbbell_press",
            "incline_bench_press incline_machine_press",
        ),
        (
            "overhead_press",
            "dumbbell_shoulder_press machine_shoulder_press cable_shoulder_press",
        ),
        (
            "dumbbell_shoulder_press",
            "overhead_press machine_shoulder_press",
        ),
        ("squat", "goblet_squat leg_press bodyweight_squat"),
        ("leg_press", "squat goblet_squat"),
        ("front_squat", "dumbbell_front_squat hack_squat"),
        ("deadlift", "dumbbell_deadlift trap_bar_deadlift"),
        (
            "romanian_deadlift",
            "dumbbell_romanian_deadlift smith_machine_romanian_deadlift",
        ),
        ("barbell_row", "dumbbell_row machine_row seated_cable_row"),
        ("dumbbell_row", "barbell_row machine_row seated_cable_row"),
        ("seated_cable_row", "barbell_row dumbbell_row machine_row"),
        ("pull_up", "lat_pulldown assisted_pull_up"),
        ("lat_pulldown", "pull_up assisted_pull_up"),
        ("barbell_curl", "dumbbell_curl"),
        ("dumbbell_curl", "barbell_curl"),
        ("hammer_curl", "rope_hammer_curl band_hammer_curl"),
        (
            "preacher_curl",
            "dumbbell_preacher_curl machine_preacher_curl",
        ),
        ("lateral_raise", "cable_lateral_raise machine_lateral_raise"),
        ("rear_delt_fly", "reverse_pec_deck cable_rear_delt_fly"),
        ("dumbbell_fly", "pec_deck cable_fly"),
        ("cable_fly", "dumbbell_fly pec_deck"),
        ("tricep_pushdown", "machine_tricep_extension"),
        (
            "skull_crusher",
            "ez_bar_skull_crusher dumbbell_skull_crusher",
        ),
        ("tricep_dip", "machine_dip bench_dip"),
        ("hip_thrust", "dumbbell_hip_thrust machine_hip_thrust"),
        ("leg_extension", "dumbbell_leg_extension"),
        ("leg_curl", "seated_leg_curl dumbbell_leg_curl"),
        ("bulgarian_split_squat", "barbell_bulgarian_split_squat"),
        (
            "calf_raise",
            "barbell_calf_raise standing_calf_raise_machine",
        ),
        ("crunch", "machine_crunch cable_crunch"),
        ("shrug", "dumbbell_shrug machine_shrug"),
        // A variation has what the lift it varies has, and that lift.
        ("pause_bench_press", "bench_press dumbbell_bench_press"),
    ] {
        let found = other_ways(&program, key);
        let first: Vec<&str> = ways.split(' ').collect();
        assert_eq!(found[..first.len()], first, "{key}");
    }
}

/// Every row is of exercises there are, each once; and nothing is offered in
/// its own place, or twice.
#[test]
fn every_way_is_an_exercise() {
    for row in &known().ways {
        let mut once = row.clone();
        once.sort();
        once.dedup();
        assert_eq!(once.len(), row.len(), "{row:?}");
        assert!(row.iter().all(|k| catalogue::exercise(k).is_some()));
    }
    let program = Program::builtin_small();
    for e in catalogue::exercises() {
        let ways = other_ways(&program, &e.key);
        assert!(!ways.contains(&e.key), "{}", e.key);
        let mut once = ways.clone();
        once.sort();
        once.dedup();
        assert_eq!(once.len(), ways.len(), "{}", e.key);
    }
    // One of their own: what is most like it.
    let mut own = program.exercise("bench_press").unwrap().clone();
    own.key = "my_bench".into();
    own.name = "Garage Bench".into();
    own.builtin = false;
    let mut program = (*program).clone();
    program.put_exercise(own);
    let ways = other_ways(&program, "my_bench");
    assert_eq!(ways[0], "bench_press", "{ways:?}");
}
