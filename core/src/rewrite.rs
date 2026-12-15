//! The one-time move of stored events to 2.0: each event as it was stored
//! (JSON) to the event it is now. Run once by the server over every
//! account's events (`src/db/ledger`), and by a phone over the events it
//! still holds unsent (`app/native`'s store). See
//! `docs/plans/programme-2.md`.
//!
//! - A program's classes, named progressions and per-lift `params` become
//!   settings (`crate::program::Settings`): the programme's `defaults` are
//!   what the class most of its lifts were in did, and each lift's usual
//!   settings are where it did otherwise — its class's reps, rest and
//!   warmups, its rule (with its params) written out, the rule's sets and
//!   reps, its scheme. So every lift plans as it did. `sets.override_sets`
//!   is `override_sets`; a program gets the built-in `deload`.
//! - An exercise outside a program (a workout's rules, a lift added
//!   mid-workout) loses its class and rule, which nothing there read.
//! - A workout loses `from_library`, which nothing read.
//! - A suggestion's edits are moved the same way; an edit to a class or a
//!   named progression, which no longer exist, is dropped.
//! - A decision loses the progression's name (its kind stays).
//! - A field at its default is no longer written: an event is read into
//!   its type and written again.
//!
//! An event already in the 2.0 shape reads as it is.

use serde_json::{json, Map, Value};

use crate::events::Event;

/// The schema of a program before 2.0.
const SCHEMA_1: &str = "schlift.program/v1";

/// The 2.0 event of one stored before it; None if it no longer reads
/// (one that never folded, and never will).
pub fn event(stored: &Value) -> Option<Event> {
    let mut value = stored.clone();
    move_event(&mut value);
    serde_json::from_value(value).ok()
}

/// An account's stored events, in order, as 2.0 events: those that read,
/// numbered from 1 in the same order.
pub fn account(stored: &[Value]) -> Vec<Event> {
    stored
        .iter()
        .filter_map(event)
        .enumerate()
        .map(|(n, mut event)| {
            event.seq = n as i64 + 1;
            event
        })
        .collect()
}

fn move_event(value: &mut Value) {
    let Some(object) = value.as_object_mut() else {
        return;
    };
    // The one key that isn't the envelope's is the fact.
    let Some(kind) = object
        .keys()
        .find(|k| !matches!(k.as_str(), "seq" | "id" | "at_ms"))
        .cloned()
    else {
        return;
    };
    let Some(fact) = object.get_mut(&kind).and_then(Value::as_object_mut) else {
        return;
    };
    match kind.as_str() {
        "ProgramSet" => {
            if let Some(program) = fact.get_mut("program").and_then(Value::as_object_mut) {
                program_to_2(program);
            }
        }
        "WorkoutStarted" => {
            if let Some(rules) = fact.get_mut("rules").and_then(Value::as_object_mut) {
                each(rules.get_mut("exercises"), lone_exercise);
            }
        }
        "ExercisesAdded" => each(fact.get_mut("definitions"), lone_exercise),
        "Onboarded" => each(fact.get_mut("workouts"), workout),
        "ProgramEdited" => {
            if let Some(edit) = fact.get_mut("edit").and_then(Value::as_object_mut) {
                for (_, body) in edit.iter_mut() {
                    if let Some(body) = body.as_object_mut() {
                        if let Some(w) = body.get_mut("workout").and_then(Value::as_object_mut) {
                            workout(w);
                        }
                        each(body.get_mut("workouts"), workout);
                    }
                }
            }
        }
        // Every programme a change holds is reached, as a `ProgramSet`'s.
        "ChangeProposed" => {
            if let Some(Value::Array(ops)) = fact.get_mut("ops") {
                for op in ops.iter_mut() {
                    if let Some(program) = op
                        .get_mut("SetProgram")
                        .and_then(|o| o.get_mut("program"))
                        .and_then(Value::as_object_mut)
                    {
                        program_to_2(program);
                    }
                }
            }
        }
        // What an accepted change carries is moved as the events it is.
        "ChangeAnswered" => {
            if let Some(Value::Array(facts)) = fact.get_mut("facts") {
                facts.iter_mut().for_each(move_event);
            }
        }
        "ProgramSuggested" => {
            if let Some(Value::Array(edits)) = fact.get_mut("edits") {
                edits.retain_mut(suggested_edit);
            }
        }
        _ => {}
    }
}

/// A program as it was stored, in the 2.0 shape; one already in it is
/// left as it is.
pub fn program_to_2(program: &mut Map<String, Value>) {
    if program.get("schema").and_then(Value::as_str) != Some(SCHEMA_1) {
        return;
    }
    let classes = take_object(program, "classes");
    let rules = take_object(program, "progressions");
    let sets = take_object(program, "sets");
    let per_lift = sets.get("per_lift").and_then(Value::as_i64).unwrap_or(3);
    let override_sets = sets
        .get("override_sets")
        .and_then(Value::as_i64)
        .unwrap_or(5);
    let old = Old {
        classes: &classes,
        rules: &rules,
        per_lift,
    };
    // The class most lifts are in (the first by name of those as many) is
    // the programme's defaults; the first class by name is what a lift in
    // none read as.
    let mut counts: Vec<(String, usize)> = classes.keys().map(|k| (k.clone(), 0)).collect();
    if let Some(Value::Array(exercises)) = program.get("exercises") {
        for e in exercises {
            let class = e.get("class").and_then(Value::as_str).unwrap_or_default();
            if let Some((_, n)) = counts.iter_mut().find(|(k, _)| k == class) {
                *n += 1;
            }
        }
    }
    let most = counts
        .iter()
        .max_by(|a, b| a.1.cmp(&b.1).then(b.0.cmp(&a.0)))
        .map(|(k, _)| k.clone())
        .unwrap_or_default();
    let defaults = old.settings(&most, &Map::new());
    if let Some(Value::Array(exercises)) = program.get_mut("exercises") {
        for e in exercises.iter_mut().filter_map(Value::as_object_mut) {
            let class = e
                .get("class")
                .and_then(Value::as_str)
                .filter(|c| classes.contains_key(*c))
                .map(str::to_string)
                .unwrap_or_else(|| classes.keys().next().cloned().unwrap_or_default());
            let whole = old.settings(&class, e);
            let own: Map<String, Value> = whole
                .into_iter()
                .filter(|(field, value)| defaults.get(field) != Some(value))
                .collect();
            lone_exercise(e);
            if !own.is_empty() {
                e.insert("settings".into(), Value::Object(own));
            }
        }
    }
    each(program.get_mut("workouts"), workout);
    program.insert("schema".into(), crate::program::SCHEMA.into());
    program.insert("defaults".into(), Value::Object(defaults));
    program.insert("deload".into(), json!({ "weeks": 1, "scale": 0.6 }));
    program.insert("override_sets".into(), override_sets.into());
}

/// A program's classes and named rules, as they were.
struct Old<'a> {
    classes: &'a Map<String, Value>,
    rules: &'a Map<String, Value>,
    per_lift: i64,
}

impl Old<'_> {
    /// Every setting of a lift in `class` with `exercise`'s own rule,
    /// params and scheme, as the planner read them before 2.0.
    fn settings(&self, class: &str, exercise: &Map<String, Value>) -> Map<String, Value> {
        let class = self.classes.get(class).cloned().unwrap_or_default();
        let field = |object: &Value, key: &str| object.get(key).cloned();
        let rule_name = exercise
            .get("progression")
            .and_then(Value::as_str)
            .or_else(|| class.get("progression").and_then(Value::as_str))
            .unwrap_or_default();
        let mut rule = self
            .rules
            .get(rule_name)
            .cloned()
            .unwrap_or_else(|| json!({ "kind": "estimated_max" }));
        if let Some(params) = exercise.get("params").and_then(Value::as_object) {
            tune(&mut rule, params);
        }
        let rule = rule.as_object_mut().expect("a rule is an object");
        let kind = rule
            .get("kind")
            .and_then(Value::as_str)
            .unwrap_or_default()
            .to_string();
        // Sets and reps leave the rule for the settings.
        let sets = rule.remove("sets").and_then(|s| s.as_i64());
        let reps = rule.remove("reps");
        let rep_low = rule.remove("rep_low");
        let rep_high = rule.remove("rep_high");
        let reps = match kind.as_str() {
            "fixed" | "linear" => reps.unwrap_or(Value::from(5)),
            "double" => range(rep_low, rep_high),
            _ => range(field(&class, "rep_low"), field(&class, "rep_high")),
        };
        let scheme = exercise
            .get("scheme")
            .and_then(Value::as_str)
            .or_else(|| class.get("scheme").and_then(Value::as_str))
            .unwrap_or(crate::program::STRAIGHT);
        let mut out = Map::new();
        out.insert("sets".into(), sets.unwrap_or(self.per_lift).into());
        out.insert("reps".into(), reps);
        out.insert(
            "rest_seconds".into(),
            field(&class, "rest_seconds").unwrap_or(Value::from(120)),
        );
        out.insert(
            "warmups".into(),
            field(&class, "warmups").unwrap_or(Value::Bool(false)),
        );
        out.insert("progression".into(), Value::Object(rule.clone()));
        out.insert("scheme".into(), scheme.into());
        out
    }
}

/// Reps from a low and a high: one number when they're the same.
fn range(low: Option<Value>, high: Option<Value>) -> Value {
    let low = low.and_then(|v| v.as_i64()).unwrap_or(8);
    let high = high.and_then(|v| v.as_i64()).unwrap_or(low);
    if low == high {
        low.into()
    } else {
        json!([low, high])
    }
}

/// A lift's own numbers put into its rule, as `params` did: a formula's
/// `let` of the name, else the rule's field of the name.
fn tune(rule: &mut Value, params: &Map<String, Value>) {
    let formula = rule.get("kind").and_then(Value::as_str) == Some("formula");
    for (name, value) in params {
        let Some(number) = value.as_f64() else {
            continue;
        };
        if formula {
            if let Some(lets) = rule.get_mut("let").and_then(Value::as_object_mut) {
                if lets.contains_key(name) {
                    let text = if number.fract() == 0.0 && number.abs() < 1e15 {
                        format!("{}", number as i64)
                    } else {
                        format!("{number}")
                    };
                    lets.insert(name.clone(), text.into());
                }
            }
        } else if let Some(fields) = rule.as_object_mut() {
            if fields.contains_key(name) {
                let whole = [
                    "sets",
                    "reps",
                    "rep_low",
                    "rep_high",
                    "deload_after_fails",
                    "rep_step",
                ];
                let number = if whole.contains(&name.as_str()) {
                    Value::from(number as i64)
                } else {
                    Value::from(number)
                };
                fields.insert(name.clone(), number);
            }
        }
    }
}

/// An exercise without the class and rule it named.
fn lone_exercise(exercise: &mut Map<String, Value>) {
    for key in ["class", "progression", "params", "scheme"] {
        exercise.remove(key);
    }
}

fn workout(workout: &mut Map<String, Value>) {
    workout.remove("from_library");
}

/// A suggested edit moved, or false to drop it: one naming a class, a
/// named progression or the old set counts, which are gone.
fn suggested_edit(edit: &mut Value) -> bool {
    let Some(edit) = edit.as_object_mut() else {
        return false;
    };
    let path = ["set", "remove", "move"]
        .iter()
        .find_map(|op| edit.get(*op).and_then(Value::as_str))
        .unwrap_or_default()
        .to_string();
    let gone = ["classes", "progressions", "sets"]
        .iter()
        .any(|p| path == *p || path.starts_with(&format!("{p}.")))
        || ["class", "progression", "params", "scheme"]
            .iter()
            .any(|f| path.contains(&format!("].{f}")));
    if gone {
        return false;
    }
    if let Some(value) = edit.get_mut("value").and_then(Value::as_object_mut) {
        if path.starts_with("exercises[") {
            lone_exercise(value);
        } else if path.starts_with("workouts[") {
            workout(value);
        }
    }
    true
}

fn take_object(object: &mut Map<String, Value>, key: &str) -> Map<String, Value> {
    match object.remove(key) {
        Some(Value::Object(map)) => map,
        _ => Map::new(),
    }
}

fn each(list: Option<&mut Value>, mut f: impl FnMut(&mut Map<String, Value>)) {
    if let Some(Value::Array(items)) = list {
        items
            .iter_mut()
            .filter_map(Value::as_object_mut)
            .for_each(&mut f);
    }
}
