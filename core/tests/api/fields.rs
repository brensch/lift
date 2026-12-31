//! What a programme of the schema before small muscles may hold: the fields
//! the apps let in read (`programs/fields_before.txt`), and nothing since.
//! One more in it and such an app refuses the whole push, or reads another
//! programme.
//!
//! The fields there are now are read off the types themselves, so a new one
//! is tried here by being there.

use std::collections::{BTreeMap, BTreeSet};

use super::*;
use schlift_core::events::{ChangeOp, ChangeProposed, ExercisesAdded, ProgramSet};
use schlift_core::program::{edit, validate_for, ExerciseDef, Program, ProgramRef};
use serde_json::{json, Value};

/// The types a programme is made of.
const SOURCES: [&str; 3] = [
    include_str!("../../src/program/mod.rs"),
    include_str!("../../src/program/settings.rs"),
    include_str!("../../src/program/loading.rs"),
];

const FIELDS_BEFORE: &str = include_str!("../../programs/fields_before.txt");

/// A type's fields, by name, each with its type: a struct's, or those of an
/// enum's every variant.
type Fields = Vec<(String, String)>;

/// The fields of each type written in `source`.
fn types(source: &str) -> BTreeMap<String, Fields> {
    let mut out = BTreeMap::new();
    let mut inside: Option<(String, Fields)> = None;
    let (mut renamed, mut tag) = (None, None);
    for line in source.lines() {
        if let Some((_, rest)) = line.split_once("#[serde(tag = \"") {
            tag = rest
                .split('"')
                .next()
                .map(|tag| (tag.to_string(), "String".to_string()));
        }
        if let Some(rest) = line
            .strip_prefix("pub struct ")
            .or_else(|| line.strip_prefix("pub enum "))
        {
            if let Some((name, _)) = rest.split_once(" {") {
                inside = Some((name.to_string(), tag.take().into_iter().collect()));
            }
            continue;
        }
        let Some((_, fields)) = &mut inside else {
            continue;
        };
        if line == "}" {
            out.extend(inside.take());
            continue;
        }
        let line = line.trim();
        if let Some((_, rest)) = line.split_once("rename = \"") {
            renamed = rest.split('"').next().map(str::to_string);
        }
        if line.starts_with(['/', '#']) {
            continue;
        }
        // "Fixed { weight_lb: f32 }" and "Formula(Formula)" too.
        let line = line.split_once("{ ").map_or(line, |(_, fields)| fields);
        let line = line.trim_end_matches([',', '}', ' ']);
        if let Some((name, of)) = line.split_once(": ") {
            let name = name.trim_start_matches("pub ").to_string();
            fields.push((renamed.take().unwrap_or(name), of.to_string()));
        } else if let Some((_, of)) = line.trim_end_matches(')').split_once('(') {
            fields.push((String::new(), of.to_string()));
        }
    }
    out
}

/// Every field at and under `at`, a value of the type `of`: `[]` is each of
/// a list, `{}` each of a map.
fn under(types: &BTreeMap<String, Fields>, of: &str, at: &str, out: &mut Fields) {
    let inner = |of: &'_ str, outer: &str| {
        let inner = of.strip_prefix(outer)?.strip_suffix('>')?;
        Some(inner.to_string())
    };
    if let Some(of) = inner(of, "Option<") {
        return under(types, &of, at, out);
    }
    if let Some(of) = inner(of, "Vec<") {
        return under(types, &of, &format!("{at}[]"), out);
    }
    if let Some(of) = inner(of, "BTreeMap<") {
        let (_, of) = of.split_once(", ").expect("a map's two types");
        let at = format!("{at}{{}}");
        out.push((at.clone(), of.to_string()));
        return under(types, of, &at, out);
    }
    if of == "Exercises" {
        return under(types, "Vec<ExerciseDef>", at, out);
    }
    for (name, of) in types.get(of).into_iter().flatten() {
        if name.is_empty() {
            if of.starts_with(char::is_uppercase) {
                under(types, of, at, out);
            }
            continue;
        }
        let here = if at.is_empty() {
            name.clone()
        } else {
            format!("{at}.{name}")
        };
        out.push((here.clone(), of.clone()));
        under(types, of, &here, out);
    }
}

/// Every field of a programme, with its type.
fn fields(source: &str) -> Fields {
    let mut out = Vec::new();
    under(&types(source), "Program", "", &mut out);
    out
}

/// The fields there are now that apps from before don't read, each with its
/// type; of those within another, only that one.
fn newer() -> Fields {
    let before: BTreeSet<&str> = FIELDS_BEFORE.lines().collect();
    let now = fields(&SOURCES.join("\n"));
    let gone: Vec<_> = before
        .iter()
        .filter(|path| !now.iter().any(|(now, _)| now == *path))
        .collect();
    assert!(gone.is_empty(), "apps from before still read {gone:?}");
    let mut out: Fields = Vec::new();
    for (path, of) in now {
        let within = |(other, _): &(String, String)| path.starts_with(other.as_str());
        if !before.contains(path.as_str()) && !out.iter().any(within) {
            out.push((path, of));
        }
    }
    out
}

/// Something a field of the type `of` may hold that isn't its default.
fn a_value(path: &str, of: &str) -> Value {
    match of {
        "bool" => json!(true),
        "f32" | "i32" | "i64" => json!(3),
        "String" | "Option<String>" => json!("something"),
        "BTreeMap<String, f32>" => json!({ "gluteus_maximus": 1.0 }),
        "BTreeMap<String, i64>" => json!({ "gluteus_maximus": 30 }),
        "Held" => json!("kettlebell"),
        _ => panic!("say what {path}, a {of}, may hold"),
    }
}

/// `path` at every place in `doc`, as an edit names it: each of a list by
/// its key or id.
fn places(doc: &Value, path: &str) -> Vec<String> {
    let Some((list, rest)) = path.split_once("[].") else {
        return vec![path.to_string()];
    };
    let pointer = format!("/{}", list.replace('.', "/"));
    let each = doc.pointer(&pointer).and_then(Value::as_array);
    let names = each.into_iter().flatten().filter_map(|one| {
        let name = one.get("key").or_else(|| one.get("id"))?.as_str()?;
        Some(format!("{list}[{name}].{rest}"))
    });
    names.collect()
}

/// `doc` with `value` at `place`.
fn with(doc: &Value, place: &str, value: &Value) -> Value {
    let mut doc = doc.clone();
    let (at, field) = place.rsplit_once('.').expect("a field of something");
    let holder = match at.split_once('[') {
        Some((list, name)) => {
            let name = name.trim_end_matches(']');
            let each = doc[list].as_array_mut().expect("a list");
            each.iter_mut().find(|e| e["key"] == name).expect("it")
        }
        None => &mut doc[at],
    };
    holder[field] = value.clone();
    doc
}

/// An account of the build before, with an exercise of its own.
fn of_before() -> App {
    of_build(false)
}

fn of_build(on: bool) -> App {
    let mut app = App::of(on);
    onboard(&mut app, WeightUnit::Lb);
    let mut program = (*app.account.program).clone();
    let squat = program.exercise("squat").expect("it").clone();
    program.exercises.push(ExerciseDef {
        key: "my_lift".into(),
        name: "My lift".into(),
        short_name: "Mine".into(),
        also_called: Vec::new(),
        builtin: false,
        ..squat
    });
    set(&mut app, &program.to_json()).expect("it is taken");
    app
}

/// Sets the programme whole; what is wrong with it, if anything.
fn set(app: &mut App, doc: &str) -> Result<(), Vec<ProgramProblem>> {
    let sent = app.call().set_program(SetProgramRequest {
        program_json: doc.to_string(),
        ..Default::default()
    });
    let wrong = sent.expect("it is answered").problems.into_iter();
    let wrong: Vec<_> = wrong.filter(|p| p.error).collect();
    if wrong.is_empty() {
        Ok(())
    } else {
        Err(wrong)
    }
}

fn trains(app: &mut App) {
    start(app, &["squat", "my_lift"]);
}

/// A field added since the schema before is refused in a programme of it, by
/// every way one comes in and wherever it is, and nothing is recorded: not
/// set whole, not sent, not by an edit, not pushed, not with an exercise
/// added to a workout. And the person goes on training.
#[test]
fn a_field_apps_from_before_dont_read_is_taken_nowhere() {
    let newer = newer();
    let names: Vec<&str> = newer.iter().map(|(path, _)| path.as_str()).collect();
    assert!(
        names.contains(&"exercises[].trains") && names.contains(&"recovery.hours"),
        "{names:?}"
    );
    let mut app = of_before();
    let doc: Value = serde_json::from_str(&app.account.program.to_json()).unwrap();
    let logged = app.log.len();
    for (path, of) in &newer {
        let value = a_value(path, of);
        for place in places(&doc, path) {
            let whole = with(&doc, &place, &value);
            let wrong = set(&mut app, &whole.to_string()).expect_err(&place);
            assert!(wrong.iter().any(|p| p.path == place), "{place}: {wrong:?}");

            let typed: Program = serde_json::from_value(whole).unwrap();
            let typed = ProgramRef::new(typed);
            let edit = json!({ "set": place, "value": value });
            // One of the app's, one of their own, and what is no exercise's:
            // the rest are the same list's.
            let tried = place.contains("[squat]") || place.contains("[my_lift]");
            let ways = if tried || !place.contains('[') { 2 } else { 0 };
            for (program, edits) in [
                (typed.clone(), vec![]),
                (app.account.program.clone(), vec![edit]),
            ]
            .into_iter()
            .take(ways)
            {
                let sent = app.call().propose_change(
                    ChangeProposed {
                        ops: vec![ChangeOp::SetProgram {
                            program,
                            edits,
                            note: String::new(),
                        }],
                        from: "person:me".into(),
                        ..Default::default()
                    },
                    "",
                );
                assert!(sent.is_err(), "{place}");
            }
            let pushed = Fact::ProgramSet(ProgramSet {
                program: typed.clone(),
                author: String::new(),
                note: String::new(),
            });
            assert!(app.account.too_new_for(&pushed), "{place}");
            let sent = Fact::ChangeProposed(ChangeProposed {
                ops: vec![ChangeOp::SetProgram {
                    program: typed.clone(),
                    edits: Vec::new(),
                    note: String::new(),
                }],
                ..Default::default()
            });
            assert!(app.account.too_new_for(&sent), "{place}");
            let named = |e: &&ExerciseDef| place.starts_with(&format!("exercises[{}]", e.key));
            if let Some(definition) = typed.exercises.iter().find(named) {
                let with = |definition: &ExerciseDef| {
                    Fact::ExercisesAdded(ExercisesAdded {
                        definitions: vec![definition.clone()],
                        ..Default::default()
                    })
                };
                assert!(app.account.too_new_for(&with(definition)), "{place}");
                let was = app.account.program.exercises.get(&definition.key);
                assert!(!app.account.too_new_for(&with(was.unwrap())), "{place}");
            }
        }
    }
    assert_eq!(app.log.len(), logged, "nothing was recorded");
    trains(&mut app);
}

/// A programme with one in it, which a build between took, is read without
/// it: the person trains by it, and changes it.
#[test]
fn a_programme_that_has_one_already_is_trained_by() {
    let lists = |doc: &Value| doc["exercises"].as_array().unwrap().clone().into_iter();
    for (path, of) in newer() {
        let mut app = of_before();
        let doc: Value = serde_json::from_str(&app.account.program.to_json()).unwrap();
        let place = places(&doc, &path).remove(0);
        let program: Program =
            serde_json::from_value(with(&doc, &place, &a_value(&path, &of))).expect("it reads");
        let event = Event {
            seq: 0,
            id: "between".into(),
            at_ms: app.now_ms,
            fact: Fact::ProgramSet(ProgramSet {
                program: ProgramRef::new(program),
                author: String::new(),
                note: String::new(),
            }),
        };
        app.account.apply(&event).expect("it is read");
        assert!(!app.account.program.is_newer(), "{place}");
        let now: Value = serde_json::from_str(&app.account.program.to_json()).unwrap();
        for (is, was) in lists(&now).zip(lists(&doc)) {
            assert_eq!(is["key"], was["key"], "{place}");
            assert_eq!(is["weights"], was["weights"], "{place}");
        }
        let now = now.to_string();
        set(&mut app, &now).expect("it is taken");
        trains(&mut app);
        // Its log is read by no other build: the one between wrote it.
        std::mem::forget(app);
    }
}

/// A field left out of a programme is refused, or read as apps from before
/// read it: `scripts/released_reads.sh` reads each log these leave.
#[test]
fn a_field_left_out_is_no_trouble_to_apps_from_before() {
    let doc: Value = {
        let app = of_before();
        serde_json::from_str(&app.account.program.to_json()).unwrap()
    };
    let fields = doc.as_object().unwrap().keys().cloned();
    let of_a_lift = doc["exercises"][0].as_object().unwrap().keys().cloned();
    let of_a_lift = of_a_lift.map(|field| (Some(0), field));
    for (lift, field) in fields.map(|field| (None, field)).chain(of_a_lift) {
        let mut app = of_before();
        let mut less = doc.clone();
        let holder = match lift {
            Some(n) => &mut less["exercises"][n],
            None => &mut less,
        };
        holder.as_object_mut().unwrap().remove(&field);
        if set(&mut app, &less.to_string()).is_ok() {
            trains(&mut app);
        }
    }
}

/// Any part of a programme an assistant reads can be sent back as it is, and
/// changes nothing: in the build before small muscles and in the one after.
#[test]
fn a_part_read_can_be_set_back() {
    for on in [false, true] {
        let mut app = of_build(on);
        if on {
            // One the person changed, and one held that isn't a dumbbell.
            for edit in [
                json!({ "set": "exercises[squat].trains.soleus", "value": 0.25 }),
                json!({ "set": "exercises[my_lift].equipment", "value": "other" }),
            ] {
                let made = app.call().edit_program(EditProgramRequest {
                    edits_json: vec![edit.to_string()],
                    check: false,
                });
                assert!(made.unwrap().saved);
            }
        }
        let program = &app.account.program;
        let groups = &app.account.muscle_groups;
        let doc: Value = serde_json::from_str(&program.to_json()).unwrap();
        let mut parts: Vec<String> = doc.as_object().unwrap().keys().cloned().collect();
        let exercises = program.all_exercises();
        parts.extend(exercises.iter().map(|e| format!("exercises[{}]", e.key)));
        let fields = ["name", "equipment", "settings", "description"];
        parts.extend(fields.map(|field| format!("exercises[squat].{field}")));
        let workouts = program.workouts.iter();
        parts.extend(workouts.map(|w| format!("workouts[{}]", w.id)));
        let small = program.small();
        assert_eq!(small, on);
        for path in parts {
            let value = edit::part(program, &path).unwrap();
            let back = json!({ "set": path, "value": value });
            let (doc, _) = edit::apply_all(program, groups, &[back])
                .unwrap_or_else(|e| panic!("{path}: {}", e.message));
            let (after, problems) = validate_for(&doc.to_string(), small);
            let wrong: Vec<_> = problems.iter().filter(|p| p.error).collect();
            assert!(wrong.is_empty(), "{path}: {wrong:?}");
            assert!(
                after.as_ref() == Some(&**program),
                "{path} changed something"
            );
        }
    }
}
