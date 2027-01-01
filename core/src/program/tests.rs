use super::*;

fn default_json() -> serde_json::Value {
    serde_json::from_str(DEFAULT_JSON).unwrap()
}

fn problems_of(value: &serde_json::Value) -> Vec<Problem> {
    validate(&value.to_string()).1
}

fn errors(problems: &[Problem]) -> Vec<String> {
    problems
        .iter()
        .filter(|p| p.error)
        .map(|p| format!("{}: {}", p.path, p.message))
        .collect()
}

/// The built-in program is a program like any other: it reads, checks out
/// with no error, and writes back as it reads.
#[test]
fn the_builtin_program_is_valid_and_round_trips() {
    let (program, problems) = validate(DEFAULT_JSON);
    assert_eq!(errors(&problems), Vec::<String>::new());
    let program = program.unwrap();
    assert_eq!(program, *Program::builtin_before());
    let again = Program::parse(&program.to_json()).unwrap();
    assert_eq!(again, program);
    assert!(program.exercises.len() >= 76);
    assert!(program.workouts.is_empty(), "onboarding gives the workouts");
}

/// A field the program doesn't have is named, not dropped silently.
#[test]
fn an_unknown_field_is_an_error() {
    let mut v = default_json();
    v["volume"]["target_lo"] = 8.into();
    v["exercises"][0]["colour"] = "red".into();
    let errs = errors(&problems_of(&v));
    assert!(
        errs.iter().any(|e| e.starts_with("volume.target_lo")),
        "{errs:?}"
    );
    assert!(
        errs.iter()
            .any(|e| e.starts_with("exercises[squat].colour")),
        "{errs:?}"
    );
}

/// One dumbbell is a dumbbell lift's to say: on a barbell lift it is
/// warned of and means nothing.
#[test]
fn one_dumbbell_is_for_dumbbell_lifts() {
    let program = Program::builtin();
    assert!(program.one_dumbbell("goblet_squat"));
    assert!(!program.one_dumbbell("dumbbell_bench_press"));
    let mut v = default_json();
    v["exercises"][0]["one_dumbbell"] = true.into();
    let problems = problems_of(&v);
    assert_eq!(errors(&problems), Vec::<String>::new());
    assert!(
        problems
            .iter()
            .any(|p| !p.error && p.path == "exercises[squat].one_dumbbell"),
        "{problems:?}"
    );
    let squat: Program = serde_json::from_value(v).unwrap();
    assert!(!squat.one_dumbbell("squat"));
}

#[test]
fn names_resolve_and_numbers_are_in_range() {
    let mut v = default_json();
    v["exercises"][0]["settings"]["scheme"] = "nope".into();
    v["exercises"][1]["settings"]["reps"] = serde_json::json!([8, 2]);
    v["defaults"]["sets"] = 0.into();
    v["equipment"]["plates"]["lb"] = serde_json::json!([45.0, 45.0]);
    v["workouts"] = serde_json::json!([
        {"id": "a", "name": "A", "exercises": ["squat", "squat", "nope"], "rotation": true, "notes": ""}
    ]);
    let errs = errors(&problems_of(&v));
    for path in [
        "exercises[squat].settings.scheme",
        "exercises[bench_press].settings.reps",
        "defaults.sets",
        "equipment.plates.lb[1]",
        "workouts[a].exercises[1]",
        "workouts[a].exercises[2]",
    ] {
        assert!(errs.iter().any(|e| e.starts_with(path)), "{path}: {errs:?}");
    }
}

/// A custom exercise is just another entry: a new key, its muscles and
/// how it loads.
#[test]
fn a_custom_exercise_checks_out() {
    let mut v = default_json();
    v["exercises"]
        .as_array_mut()
        .unwrap()
        .push(serde_json::json!({
            "key": "jefferson_squat", "name": "Jefferson Squat", "short_name": "Jefferson",
            "equipment": "barbell", "weights": {"quads": 1, "glutes": 0.5, "core": 0.5},
            "settings": {"reps": [5, 8], "rest_seconds": 180, "warmups": true},
            "description": "The bar between the legs."
        }));
    assert_eq!(errors(&problems_of(&v)), Vec::<String>::new());
    let mut dup = v.clone();
    dup["exercises"][0]["key"] = "jefferson_squat".into();
    assert!(errors(&problems_of(&dup))
        .iter()
        .any(|e| e.contains("named twice")));
    let mut bad = v.clone();
    bad["exercises"][0]["key"] = "Jefferson Squat".into();
    assert!(errors(&problems_of(&bad))
        .iter()
        .any(|e| e.starts_with("exercises[0].key")));
}

/// A formula is parsed, its names checked and its results tried on a
/// spread of histories before it is accepted.
#[test]
fn formulas_are_checked_before_they_are_set() {
    let with = |reps: &str, weight: &str| {
        let mut v = default_json();
        v["exercises"][0]["settings"]["progression"] = serde_json::json!({
            "kind": "formula", "let": {"top": "10"}, "sets": null,
            "reps": reps, "weight": weight, "rest_seconds": null, "note": ""
        });
        errors(&problems_of(&v))
    };
    assert_eq!(
        with("min(last.reps + 1, top)", "last.weight"),
        Vec::<String>::new()
    );
    let errs = with("last.repz + 1", "last.weight");
    assert!(
        errs.iter().any(|e| e.contains("no variable last.repz")),
        "{errs:?}"
    );
    let errs = with("5", "last.weight / last.reps");
    assert!(errs.iter().any(|e| e.contains("never done")), "{errs:?}");
    let errs = with("last.reps - 20", "last.weight");
    assert!(errs.iter().any(|e| e.contains("outside")), "{errs:?}");
    let errs = with("5 +", "last.weight");
    assert!(
        errs.iter()
            .any(|e| e.starts_with("exercises[squat].settings.progression.reps")),
        "{errs:?}"
    );
}

/// An exercise the account has history for must stay.
#[test]
fn a_program_keeps_what_the_account_used() {
    let p = Program::builtin_before();
    let used: std::collections::BTreeSet<String> =
        ["squat".to_string(), "jefferson_squat".to_string()].into();
    let problems = validate_for_account(&p, &used);
    assert_eq!(problems.len(), 1);
    assert!(problems[0].message.contains("jefferson_squat"));
}

/// A program from before a built-in lift existed has it all the same, after
/// its own lifts; not one it has under another key, nor a muscle it took out.
#[test]
fn a_program_gains_the_lifts_added_since() {
    let mut old = (*Program::builtin_before()).clone();
    old.exercises.edit(|list| {
        list.truncate(2);
        for lift in list.iter_mut() {
            lift.weights.remove("adductors");
        }
    });
    old.muscles
        .retain(|m| m.key != "calves" && m.key != "adductors");
    let mut mine = old.exercises[1].clone();
    mine.key = "my_deads".into();
    mine.name = "deadlift".into();
    old.exercises.push(mine);
    let now = old.clone().with_every_builtin();
    assert_eq!(now.exercises[..3], old.exercises[..]);
    assert!(now.knows("farmers_carry"));
    assert!(!now.knows("deadlift"), "theirs is the deadlift");
    assert!(!now.knows("calf_raise"), "it trains nothing they track");
    assert!(now.exercise("lunge").is_some_and(|e| e.weights.len() == 2));
    let errors = errors(&check(&now));
    assert_eq!(errors, Vec::<String>::new());
    assert_eq!(now.clone().with_every_builtin(), now);
}

/// Every built-in lift says what it is or how it's done.
#[test]
fn every_builtin_lift_has_steps() {
    for e in &Program::builtin().exercises {
        let steps = form(e).lines().count();
        assert!((3..=6).contains(&steps), "{}: {steps} steps", e.key);
    }
}

/// The guide describes the document: every field, kind, variable and
/// function is in it, so an assistant reading it can write any of them.
#[test]
fn the_guide_covers_the_document() {
    let v = default_json();
    let mut missing = Vec::new();
    for key in v.as_object().unwrap().keys() {
        if !GUIDE.contains(&format!("`{key}`")) {
            missing.push(key.clone());
        }
    }
    for kind in [
        "estimated_max",
        "fixed",
        "linear",
        "double",
        "cycle",
        "formula",
        "percent_of_max",
    ] {
        if !GUIDE.contains(&format!("`{kind}`")) {
            missing.push(kind.to_string());
        }
    }
    for (name, _) in formula::VARIABLES {
        if !GUIDE.contains(&format!("`{name}`")) {
            missing.push(name.to_string());
        }
    }
    for (name, _, _) in formula::FUNCTIONS {
        if !GUIDE.contains(&format!("`{name}(")) {
            missing.push(format!("{name}("));
        }
    }
    for section in [
        "estimate",
        "defaults",
        "deload",
        "costs",
        "warmups",
        "calibration",
        "volume",
        "recovery",
        "rotation_check",
        "equipment",
    ] {
        for field in v[section].as_object().unwrap().keys() {
            if !GUIDE.contains(&format!("`{field}`")) {
                missing.push(format!("{section}.{field}"));
            }
        }
    }
    assert!(missing.is_empty(), "the guide doesn't mention {missing:?}");
}

mod edits {
    use super::super::edit::{self, EditError};
    use super::*;
    use serde_json::json;

    /// The built-in program with two workouts, as an account would have.
    fn program() -> Program {
        let mut v = default_json();
        v["workouts"] = json!([
            {"id": "a", "name": "A", "exercises": ["squat", "bench_press"], "rotation": true, "notes": ""},
            {"id": "b", "name": "B", "exercises": ["deadlift"], "rotation": true, "notes": ""}
        ]);
        serde_json::from_value(v).unwrap()
    }

    fn apply(edits: serde_json::Value) -> Result<Program, EditError> {
        let doc = edit::apply(&program(), edits.as_array().unwrap())?;
        Ok(serde_json::from_value(doc).unwrap())
    }

    fn fails(edits: serde_json::Value) -> EditError {
        edit::apply(&program(), edits.as_array().unwrap()).unwrap_err()
    }

    /// How Home picks, the schedule and a muscle's own band, as an
    /// assistant writes them, and validated.
    #[test]
    fn next_schedule_and_targets() {
        let p = apply(json!([
            {"set": "next", "value": "schedule"},
            {"set": "schedule", "value": {"mon": "a", "thu": "b"}},
            {"set": "muscles[shoulders].target", "value": {"low": 16, "high": 24}}
        ]))
        .unwrap();
        assert_eq!(p.next, Next::Schedule);
        assert_eq!(p.schedule.get(&Weekday::Thu).map(String::as_str), Some("b"));
        assert_eq!(p.band("shoulders"), (16, 24));
        let problems = |p: &Program| {
            validate::validate(&serde_json::to_string(p).unwrap())
                .1
                .into_iter()
                .filter(|x| x.error)
                .map(|x| x.path)
                .collect::<Vec<String>>()
        };
        assert!(problems(&p).is_empty(), "{:?}", problems(&p));

        let bad = apply(json!([
            {"set": "next", "value": "schedule"},
            {"set": "schedule", "value": {"mon": "nope"}},
            {"set": "muscles[chest].target", "value": {"low": 12, "high": 8}}
        ]))
        .unwrap();
        let paths = problems(&bad);
        assert!(paths.contains(&"schedule.mon".to_string()), "{paths:?}");
        assert!(
            paths.contains(&"muscles[chest].target.high".to_string()),
            "{paths:?}"
        );
    }

    #[test]
    fn set_reaches_fields_maps_and_named_items() {
        let p = apply(json!([
            {"set": "name", "value": "Size"},
            {"set": "defaults.rest_seconds", "value": 150},
            {"set": "workouts[a].rotation", "value": false},
            {"set": "exercises[squat].settings.progression", "value": {
                "kind": "linear", "increment_lb": 5, "deload_after_fails": 3, "deload_factor": 0.9}},
            {"set": "workouts[a].lifts.squat.reps", "value": 20},
            {"set": "time_off[0].days", "value": 50}
        ]))
        .unwrap();
        assert_eq!(p.name, "Size");
        assert_eq!(p.defaults.rest_seconds, 150);
        assert!(!p.workout("a").unwrap().rotation);
        assert_eq!(
            p.exercise("squat")
                .unwrap()
                .settings
                .progression
                .as_ref()
                .map(Progression::kind),
            Some("linear")
        );
        // Made on the way: the workout's settings for the lift.
        assert_eq!(
            p.workout("a").unwrap().lifts["squat"].reps,
            Some(crate::program::Reps::One(20))
        );
        assert_eq!(p.time_off[0].days, 50);
        assert_eq!(errors(&check(&p)), Vec::<String>::new());
    }

    /// A new workout or exercise takes its name from the path and its
    /// optional fields from their defaults.
    #[test]
    fn set_adds_a_named_item_with_defaults() {
        let p = apply(json!([
            {"set": "workouts[upper_a]", "value": {"name": "Upper A", "exercises": ["bench_press", "barbell_row"]}},
            {"set": "exercises[jefferson_squat]", "value": {
                "name": "Jefferson Squat", "equipment": "barbell", "weights": {"quads": 1, "glutes": 0.5}}}
        ]))
        .unwrap();
        let w = p.workouts.last().unwrap();
        assert_eq!(
            (w.id.as_str(), w.rotation, w.notes.as_str()),
            ("upper_a", true, "")
        );
        let e = p.exercises.last().unwrap();
        assert_eq!(
            (e.key.as_str(), e.short_name.as_str()),
            ("jefferson_squat", "Jefferson")
        );
        assert_eq!(errors(&check(&p)), Vec::<String>::new());
    }

    /// A list a program has none of yet is still a list to add to by
    /// name and to read: the first phase, a lift's first other name.
    #[test]
    fn the_first_item_of_an_empty_list_is_added_by_name() {
        assert!(program().phases.is_empty());
        let p = apply(json!([
            {"set": "phases[volume]", "value": {"name": "Volume", "weeks": 4, "settings": {"reps": [8, 12]}}},
            {"set": "phases[volume].lifts.squat.sets", "value": 5},
            {"set": "exercises[squat].also_called[0]", "value": "Back Squat"}
        ]))
        .unwrap();
        assert_eq!(p.phases[0].id, "volume");
        assert_eq!(p.phases[0].lifts["squat"].sets, Some(5));
        assert_eq!(p.exercise("squat").unwrap().also_called, ["Back Squat"]);
        assert_eq!(errors(&check(&p)), Vec::<String>::new());
        assert_eq!(edit::part(&program(), "phases").unwrap(), json!([]));
        assert_eq!(
            edit::part(&program(), "workouts[a].lifts").unwrap(),
            json!({})
        );
    }

    /// A value of the wrong kind is said where it is, a list's item by
    /// its name, so the edit that put it there is found.
    #[test]
    fn a_value_of_the_wrong_kind_says_where() {
        for (edit, path) in [
            (
                json!({"set": "defaults.sets", "value": "3"}),
                "defaults.sets",
            ),
            (
                json!({"set": "workouts[a].lifts.squat.reps", "value": "five"}),
                "workouts[a].lifts.squat.reps",
            ),
            (
                json!({"set": "exercises[squat].per_side", "value": 2}),
                "exercises[squat].per_side",
            ),
        ] {
            let doc = edit::apply(&program(), &[edit]).unwrap();
            let (program, problems) = validate(&doc.to_string());
            assert!(program.is_none());
            assert_eq!(problems[0].path, path, "{:?}", problems[0]);
        }
        let doc = edit::apply(
            &program(),
            &[json!({"set": "defaults.reps", "value": "five"})],
        )
        .unwrap();
        let (_, problems) = validate(&doc.to_string());
        assert!(problems[0].message.contains("[6, 10]"), "{:?}", problems[0]);
    }

    /// A workout's lifts by their keys: added, moved and taken out by name;
    /// one taken out takes its settings there and its place in a group.
    #[test]
    fn a_workouts_lifts_by_name() {
        let p = apply(json!([
            {"set": "workouts[a].exercises[barbell_row]", "value": "barbell_row"},
            {"move": "workouts[a].exercises[bench_press]", "before": "workouts[a].exercises[squat]"},
            {"set": "workouts[a].lifts.squat.reps", "value": 3},
            {"set": "workouts[a].groups", "value": [{"exercises": ["squat", "barbell_row"]}]}
        ]))
        .unwrap();
        let a = p.workout("a").unwrap();
        assert_eq!(a.exercises, ["bench_press", "squat", "barbell_row"]);
        assert_eq!(a.groups.len(), 1);
        let p = apply(json!([
            {"set": "workouts[a].lifts.squat.reps", "value": 3},
            {"set": "workouts[a].groups", "value": [{"exercises": ["squat", "bench_press"]}]},
            {"remove": "workouts[a].exercises[squat]"}
        ]))
        .unwrap();
        let a = p.workout("a").unwrap();
        assert_eq!(a.exercises, ["bench_press"]);
        assert!(a.lifts.is_empty() && a.groups.is_empty(), "{a:?}");
        assert_eq!(errors(&check(&p)), Vec::<String>::new());
    }

    /// An id or key is how the rest finds an item: changed in place, it
    /// is refused, said how to rename.
    #[test]
    fn a_default_is_changed_not_taken_away() {
        let e = apply(json!([{"unset": "defaults.sets"}])).unwrap_err();
        assert!(e.message.contains("always set"), "{}", e.message);
    }

    #[test]
    fn an_items_id_is_not_set_in_place() {
        for path in ["workouts[a].id", "exercises[squat].key", "workouts[0].id"] {
            let e = apply(json!([{"set": path, "value": "other"}])).unwrap_err();
            assert!(
                e.message.contains("remove it and set the new one"),
                "{path}: {}",
                e.message
            );
        }
    }

    #[test]
    fn remove_and_move() {
        let p = apply(json!([
            {"set": "workouts[c]", "value": {"name": "C", "exercises": ["squat"]}},
            {"move": "workouts[c]", "before": "workouts[a]"},
            {"remove": "workouts[b]"},
            {"remove": "muscles[chest].recovery_hours"}
        ]))
        .unwrap();
        let ids: Vec<&str> = p.workouts.iter().map(|w| w.id.as_str()).collect();
        assert_eq!(ids, ["c", "a"]);
        assert_eq!(p.recovery_hours("chest"), p.recovery.default_hours);
        let p = apply(json!([{"move": "workouts[a]", "before": null}])).unwrap();
        let ids: Vec<&str> = p.workouts.iter().map(|w| w.id.as_str()).collect();
        assert_eq!(ids, ["b", "a"]);
    }

    /// One edit that can't apply stops them all, and says which and why.
    #[test]
    fn a_bad_edit_names_itself() {
        let e = fails(json!([
            {"set": "name", "value": "fine"},
            {"set": "workouts[nope].rotation", "value": false}
        ]));
        assert_eq!((e.index, e.path.as_str()), (1, "workouts[nope].rotation"));
        assert!(e.message.contains("none named \"nope\""), "{}", e.message);
        assert!(fails(json!([{"remove": "exercises[squat]"}]))
            .message
            .contains("built-in"));
        // Removing a built-in by its index is refused the same way.
        assert!(fails(json!([{"remove": "exercises[0]"}]))
            .message
            .contains("built-in"));
        assert!(fails(json!([{"set": "x", "value": 1, "remove": "y"}]))
            .message
            .contains("exactly one"));
        assert!(fails(json!([{"set": "name"}]))
            .message
            .contains("needs a value"));
        assert!(fails(json!([{"set": "time_off[9]", "value": {}}]))
            .message
            .contains("the list has"));
        assert!(fails(json!([{"set": "workouts[a]", "value": {"id": "z"}}]))
            .message
            .contains("rename"));
        assert!(fails(json!([])).message.contains("no edits"));
    }

    /// What an edit gets wrong in the program, not the path, is the
    /// validator's, at the path the edit used.
    #[test]
    fn the_result_is_checked_at_the_edits_paths() {
        let p =
            apply(json!([{"set": "workouts[a].exercises", "value": ["squat", "nope"]}])).unwrap();
        let errs = errors(&check(&p));
        assert!(
            errs.iter()
                .any(|e| e.starts_with("workouts[a].exercises[1]")),
            "{errs:?}"
        );
    }

    /// The built-in exercises (and the fields written for older apps)
    /// leave the assistant's view and come back on the way in; a changed
    /// one stays in view, and wins on the way back.
    #[test]
    fn compact_and_complete_round_trip() {
        let builtin = Program::builtin_before().exercises.len();
        let (doc, left_out) = edit::compact(&program());
        assert_eq!(left_out, builtin);
        assert_eq!(doc["exercises"], json!([]));
        let back: Program = serde_json::from_value(edit::complete(doc)).unwrap();
        assert_eq!(back, program());

        let changed = apply(json!([
            {"set": "exercises[squat].settings.rest_seconds", "value": 90},
            {"set": "exercises[jefferson_squat]", "value": {
                "name": "Jefferson Squat", "equipment": "barbell", "weights": {"quads": 1}}}
        ]))
        .unwrap();
        let (doc, left_out) = edit::compact(&changed);
        assert_eq!(left_out, builtin - 1);
        let keys: Vec<&str> = doc["exercises"]
            .as_array()
            .unwrap()
            .iter()
            .map(|e| e["key"].as_str().unwrap())
            .collect();
        assert_eq!(keys, ["squat", "jefferson_squat"]);
        let back: Program = serde_json::from_value(edit::complete(doc)).unwrap();
        assert_eq!(back, changed);
        assert!(
            doc_size(&edit::compact(&program()).0) * 3
                < doc_size(&serde_json::to_value(program()).unwrap())
        );
    }

    fn doc_size(v: &serde_json::Value) -> usize {
        v.to_string().len()
    }

    /// The guide's editing example is real: it applies to a program with
    /// workouts `a` and `b`, and the result checks out.
    #[test]
    fn the_guides_editing_example_applies() {
        let section = &GUIDE[GUIDE.find("## Editing").unwrap()..];
        let block = &section[section.find("```json").unwrap() + 7..];
        let example: serde_json::Value =
            serde_json::from_str(&block[..block.find("```").unwrap()]).unwrap();
        let p = apply(example).unwrap();
        assert_eq!(errors(&check(&p)), Vec::<String>::new());
        let ids: Vec<&str> = p.workouts.iter().map(|w| w.id.as_str()).collect();
        assert_eq!(ids, ["upper_a", "a"]);
    }

    #[test]
    fn part_reads_one_path() {
        assert_eq!(
            edit::part(&program(), "workouts[b].exercises").unwrap(),
            json!(["deadlift"])
        );
        assert!(edit::part(&program(), "defaults.nope").is_err());
    }
}

/// Settings in layers: each field from the first level that sets it.
mod layers {
    use super::*;
    use crate::program::{Context, Phase, Reps, Settings};
    use serde_json::json;

    fn program() -> Program {
        let mut p = (*Program::builtin()).clone();
        p.workouts = vec![WorkoutDef {
            id: "light".into(),
            name: "Light".into(),
            exercises: vec!["squat".into()],
            rotation: true,
            notes: String::new(),
            groups: Vec::new(),
            lifts: [(
                "squat".to_string(),
                Settings {
                    sets: Some(1),
                    reps: Some(Reps::One(20)),
                    progression: Some(Progression::PercentOfMax { fraction: 0.5 }),
                    ..Default::default()
                },
            )]
            .into(),
            settings: Default::default(),
        }];
        p.phases = vec![Phase {
            id: "strength".into(),
            name: "Strength".into(),
            weeks: 3,
            scale: 1.0,
            settings: Settings {
                reps: Some(Reps::One(3)),
                ..Default::default()
            },
            lifts: [(
                "squat".to_string(),
                Settings {
                    sets: Some(5),
                    ..Default::default()
                },
            )]
            .into(),
        }];
        p
    }

    #[test]
    fn each_field_comes_from_the_first_level_that_sets_it() {
        let p = program();
        let strength = p.phase("strength");
        let usual = p.resolve("squat", Context::default());
        assert_eq!((usual.sets, usual.rep_low, usual.rep_high), (3, 5, 8));
        assert_eq!((usual.rest_seconds, usual.warmups), (180, true));
        // The phase: its lift's sets, its reps for every lift.
        let phased = p.resolve(
            "squat",
            Context {
                workout: None,
                phase: strength,
            },
        );
        assert_eq!((phased.sets, phased.rep_low, phased.rep_high), (5, 3, 3));
        assert_eq!(phased.phase.as_deref(), Some("strength"));
        // The workout's own way wins over both; what it doesn't set comes
        // from below.
        let light = p.resolve(
            "squat",
            Context {
                workout: Some("light"),
                phase: strength,
            },
        );
        assert_eq!(
            (light.sets, light.rep_low, light.rest_seconds),
            (1, 20, 180)
        );
        assert_eq!(light.progression.kind(), "percent_of_max");
        // Another lift: the phase's reps, the programme's sets.
        let curl = p.resolve(
            "barbell_curl",
            Context {
                workout: None,
                phase: strength,
            },
        );
        assert_eq!((curl.sets, curl.rep_low), (3, 3));
    }

    #[test]
    fn each_field_names_the_level_it_comes_from() {
        let p = program();
        let strength = p.phase("strength");
        let from: std::collections::BTreeMap<_, _> = p
            .sources(
                "squat",
                Context {
                    workout: Some("light"),
                    phase: strength,
                },
            )
            .into_iter()
            .collect();
        assert_eq!(from["sets"], "workouts[light].lifts.squat");
        assert_eq!(from["progression"], "workouts[light].lifts.squat");
        assert_eq!(from["rest_seconds"], "exercises[squat].settings");
        assert_eq!(from["scheme"], "defaults");
        let from: std::collections::BTreeMap<_, _> = p
            .sources(
                "squat",
                Context {
                    workout: None,
                    phase: strength,
                },
            )
            .into_iter()
            .collect();
        assert_eq!(from["sets"], "phases[strength].lifts.squat");
        assert_eq!(from["reps"], "phases[strength].settings");
    }

    #[test]
    fn unset_goes_back_a_level_and_drops_what_it_empties() {
        let p = program();
        let doc = edit::apply(&p, &[json!({"unset": "workouts[light].lifts.squat.sets"})]).unwrap();
        let after: Program = serde_json::from_value(doc).unwrap();
        assert_eq!(after.workout("light").unwrap().lifts["squat"].sets, None);
        let doc = edit::apply(
            &p,
            &[
                json!({"unset": "workouts[light].lifts.squat.sets"}),
                json!({"unset": "workouts[light].lifts.squat.reps"}),
                json!({"unset": "workouts[light].lifts.squat.progression"}),
            ],
        )
        .unwrap();
        let after: Program = serde_json::from_value(doc).unwrap();
        assert!(after.workout("light").unwrap().lifts.is_empty());
        // Nothing there: nothing to do.
        assert!(edit::apply(&p, &[json!({"unset": "exercises[squat].settings.sets"})]).is_ok());
    }

    /// Work no one can do at a share of their max is refused where it is
    /// set, whichever level set the share and the reps.
    #[test]
    fn percent_of_max_asks_for_reps_someone_can_do() {
        let mut p = program();
        assert_eq!(errors(&check(&p)), Vec::<String>::new(), "half of max × 20");
        let light = p.workouts[0].lifts.get_mut("squat").unwrap();
        light.progression = Some(Progression::PercentOfMax { fraction: 0.9 });
        light.reps = Some(Reps::One(10));
        let errs = errors(&check(&p));
        assert!(
            errs.iter()
                .any(|e| e.starts_with("workouts[light].lifts.squat")),
            "{errs:?}"
        );
        let light = p.workouts[0].lifts.get_mut("squat").unwrap();
        light.reps = Some(Reps::One(3));
        assert_eq!(errors(&check(&p)), Vec::<String>::new(), "90% × 3");
    }

    #[test]
    fn phases_and_workout_lifts_are_checked() {
        let mut p = program();
        p.phases.push(Phase {
            id: "strength".into(),
            name: String::new(),
            weeks: 0,
            scale: 1.5,
            settings: Settings::default(),
            lifts: [("nope".to_string(), Settings::default())].into(),
        });
        p.workouts[0]
            .lifts
            .insert("deadlift".into(), Settings::default());
        let errs = errors(&check(&p));
        for path in [
            "phases[1].id",
            "phases[1].name",
            "phases[1].weeks",
            "phases[1].scale",
            "phases[1].lifts.nope",
            "workouts[light].lifts.deadlift",
        ] {
            assert!(errs.iter().any(|e| e.starts_with(path)), "{path}: {errs:?}");
        }
    }
}

mod muscles {
    use super::*;
    use serde_json::json;

    /// The built-in program checks clean, every lift weighted.
    #[test]
    fn the_builtin_program_checks() {
        let p = Program::builtin();
        assert!(p.exercises.iter().all(|e| !e.weights.is_empty()));
        assert_eq!(errors(&check(&p)), Vec::<String>::new());
    }

    /// A lift's weights name the program's muscles, at most a whole set
    /// each, one over nothing; a muscle is named once, with a band that
    /// reads.
    #[test]
    fn weights_and_muscles_are_checked() {
        let mut p = Program::clone(&Program::builtin_before());
        p.change_exercise("squat", |squat| {
            squat.weights = BTreeMap::from([("quads".into(), 1.5), ("lats".into(), 0.5)]);
        });
        p.change_exercise("bench_press", |bench| {
            bench.weights = BTreeMap::from([("chest".into(), 0.0)]);
        });
        p.muscles[1].key = "chest".into();
        p.muscles[2].target = Some(Band { low: 9, high: 3 });
        let errs = errors(&check(&p));
        for path in [
            "exercises[squat].weights.quads",
            "exercises[squat].weights.lats",
            "exercises[bench_press].weights",
            "muscles[1].key",
            "muscles[traps].target.high",
        ] {
            assert!(
                errs.iter().any(|e| e.starts_with(&format!("{path}:"))),
                "{path} in {errs:?}"
            );
        }
    }

    /// A field from before 1.0 is no longer one: `recovery.hours` is each
    /// muscle's `recovery_hours`, a lift's `muscles` its `weights`.
    #[test]
    fn a_field_from_before_is_not_one() {
        let mut doc = serde_json::to_value(&*Program::builtin_before()).unwrap();
        doc["recovery"]["hours"] = json!({ "chest": 99 });
        doc["exercises"][0]["muscles"] = json!(["quads"]);
        let (_, problems) = validate(&doc.to_string());
        for path in ["recovery.hours", "exercises[squat].muscles"] {
            assert!(
                problems.iter().any(|p| p.path == path && p.error),
                "{path}: {problems:?}"
            );
        }
    }

    fn errors(problems: &[Problem]) -> Vec<String> {
        problems
            .iter()
            .filter(|p| p.error)
            .map(|p| format!("{}: {}", p.path, p.message))
            .collect()
    }
}

/// A write that leaves two workouts with one name (case and spaces
/// aside) is refused; a program that already had the pair (from before
/// the rule) is still a program, and keeps it.
#[test]
fn workouts_have_names_of_their_own() {
    let builtin = (*Program::builtin_before()).clone();
    let lift = builtin.exercises[0].key.clone();
    let workout = |id: &str, name: &str| WorkoutDef {
        id: id.into(),
        name: name.into(),
        exercises: vec![lift.clone()],
        rotation: true,
        notes: String::new(),
        lifts: Default::default(),
        groups: Vec::new(),
        settings: Default::default(),
    };
    let one = builtin.with_workouts(vec![workout("a", "Day A")]);
    let two = builtin.with_workouts(vec![workout("a", "Day A"), workout("b", "  day a")]);
    let doubled = super::names_doubled(&one, &two);
    assert!(
        doubled
            .iter()
            .all(|x| x.error && x.message.contains("another workout's name"))
            && !doubled.is_empty(),
        "{doubled:?}"
    );
    assert!(check(&two).iter().all(|x| !x.error), "the fold takes it");
    let three = builtin.with_workouts(vec![
        workout("a", "Day A"),
        workout("b", "day a"),
        workout("c", "Day C"),
    ]);
    assert!(super::names_doubled(&two, &three).is_empty());
}

/// A workout suggested to someone who has one by its name arrives under
/// the first name of theirs free ("Push 2"), and is accepted whole.
#[test]
fn a_suggested_workout_takes_a_free_name() {
    let push = |id: &str, name: &str| WorkoutDef {
        id: id.into(),
        name: name.into(),
        exercises: vec!["bench_press".into()],
        rotation: true,
        notes: String::new(),
        lifts: Default::default(),
        groups: Vec::new(),
        settings: Default::default(),
    };
    let mut from = (*Program::builtin()).clone();
    from.workouts.push(push("theirs", "Push"));
    let mut to = (*Program::builtin()).clone();
    to.workouts.push(push("mine", "push"));
    let named = |to: &Program| {
        let edits = edit::workout_suggestion(&from, to, "theirs", "new").unwrap();
        let doc = edit::apply(to, &edits).unwrap();
        let (program, problems) = validate(&doc.to_string());
        assert!(!problems.iter().any(|p| p.error), "{problems:?}");
        program.unwrap().workout("new").unwrap().name.clone()
    };
    assert_eq!(named(&to), "Push 2");
    to.workouts.push(push("mine2", "Push 2"));
    assert_eq!(named(&to), "Push 3");
    assert_eq!(named(&Program::builtin()), "Push");
}

/// A barbell opens at the empty bar but loads lighter by hand or by the
/// planner: under the bar it is a fixed barbell, and stepping down and up
/// crosses the bar on the fixed bars' and the plates' own steps.
#[test]
fn a_barbell_goes_under_the_bar_on_fixed_barbells() {
    let p = Program::builtin();
    let lb = AppWeightUnit::Lb;
    assert_eq!(p.opener_lb("squat", lb), 45.0, "opens at the empty bar");
    assert_eq!(p.snap_lb("squat", 1.0, lb), 10.0, "the lightest fixed bar");
    assert_eq!(p.snap_lb("squat", 23.0, lb), 25.0);
    assert_eq!(p.snap_lb("squat", 41.0, lb), 40.0);
    assert_eq!(p.snap_lb("squat", 44.0, lb), 45.0);
    assert_eq!(p.snap_lb("squat", 137.0, lb), 135.0, "plates as ever");
    // Down from 50: the bar, then the fixed bars, down to the lightest.
    let mut down = vec![50.0];
    while let Some(&w) = down.last() {
        let next = p.snap_down_lb("squat", w - 5.0, lb);
        if next >= w {
            break;
        }
        down.push(next);
    }
    assert_eq!(
        down,
        vec![50.0, 45.0, 40.0, 35.0, 30.0, 25.0, 20.0, 15.0, 10.0]
    );
    // And up again across the bar.
    assert_eq!(p.snap_lb("squat", 40.0 + 5.0, lb), 45.0);
    assert_eq!(p.snap_lb("squat", 45.0 + 5.0, lb), 50.0);
    // Kilograms: 5 to 17.5 kg in 2.5s, then the 20 kg bar.
    let kg = AppWeightUnit::Kg;
    let in_kg = |w: f32| (crate::weight_units::pounds_to_kg(w) * 100.0).round() / 100.0;
    let to = crate::weight_units::kg_to_pounds;
    assert_eq!(in_kg(p.snap_lb("squat", to(1.0), kg)), 5.0);
    assert_eq!(in_kg(p.snap_lb("squat", to(16.5), kg)), 17.5);
    assert_eq!(in_kg(p.snap_lb("squat", to(19.5), kg)), 20.0);
    assert_eq!(in_kg(p.snap_down_lb("squat", to(19.0), kg)), 17.5);
    // Other equipment is as it was.
    assert_eq!(p.snap_lb("dumbbell_bench_press", 12.0, lb), 12.5);
}

/// A kettlebell held upside down opens far lighter than one in the hand,
/// once muscles are small ones.
#[test]
fn a_bottoms_up_carry_opens_light() {
    let p = Program::builtin_small();
    for unit in [AppWeightUnit::Lb, AppWeightUnit::Kg] {
        let light = p.opener_lb("bottoms_up_kettlebell_carry", unit);
        let usual = p.opener_lb("kettlebell_farmers_carry", unit);
        assert!(light > 0.0 && light * 2.0 <= usual, "{light} {usual}");
    }
}
