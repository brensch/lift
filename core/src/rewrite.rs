//! The move of stored events to today's shapes: each event as it was stored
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
//! - A decision loses the progression's name (its kind stays).
//! - A field at its default is no longer written: an event is read into
//!   its type and written again.
//! - A built-in muscle's names are stored only when the person gave it
//!   others (`program::MuscleDef`): one still named as the built-in
//!   program names it now, or once did ([RENAMED]), loses its names.
//! - A target of reps left in the tank (26.51.8, when nothing had one any
//!   more) goes: in a program it becomes the hint of the lifts that had it
//!   ([hints_now]), on a set already planned it is dropped, and a formula
//!   that read `last.rir` reads the -1 it had when nobody had answered.
//! - A step or set that was `amrap` beside its role has the role `amrap`.
//! - A program from before how a lift went was asked (no `answers` among
//!   its defaults) asks, and what it did after every rep hit is what
//!   "perfect", and no answer, do: one step; easy two and hard none.
//!
//! - A change that set a lift's weight (`SetByHand`, until 26.52) is a
//!   `SetWeight`.
//!
//! An event already in today's shapes reads as it is.

use serde_json::{json, Map, Value};

use crate::events::Event;

/// The schema of a program before 2.0.
const SCHEMA_1: &str = "schlift.program/v1";

/// Names the built-in program once gave a muscle, by key: name and short
/// name.
const RENAMED: &[(&str, &str, &str)] = &[("glutes", "Glutes", "Glutes")];

/// The 2.0 event of one stored before it; None if it no longer reads
/// (one that never folded, and never will).
pub fn event(stored: &Value) -> Option<Event> {
    read(stored.clone()).ok()
}

/// An event in any shape it was ever stored or sent in, as it is now.
pub fn read(mut value: Value) -> serde_json::Result<Event> {
    move_event(&mut value);
    serde_json::from_value(value)
}

/// Events as JSON, so that the version before 26.51.8 reads them: it knows
/// no role `amrap`, and would refuse a program with one, so such a step or
/// set is sent as it was then, a working one that is `amrap`. [read] moves
/// it back.
pub(crate) fn readable_before(json: Vec<u8>) -> Vec<u8> {
    let role = format!("\"role\":{}", crate::pb::SetRole::Amrap as i32);
    let has = |what: &str| json.windows(what.len()).any(|w| w == what.as_bytes());
    if !has("\"role\":\"amrap\"") && !has(&role) {
        return json;
    }
    let Ok(mut value) = serde_json::from_slice::<Value>(&json) else {
        return json;
    };
    sets_before(&mut value);
    serde_json::to_vec(&value).unwrap_or(json)
}

fn sets_before(value: &mut Value) {
    match value {
        Value::Array(items) => items.iter_mut().for_each(sets_before),
        Value::Object(object) => {
            let plain = match object.get("role") {
                Some(Value::String(role)) if role == "amrap" => Some(Value::from("working")),
                Some(role) if role.as_i64() == Some(crate::pb::SetRole::Amrap as i64) => {
                    Some(Value::from(crate::pb::SetRole::Unspecified as i32))
                }
                _ => None,
            };
            if let Some(plain) = plain {
                object.insert("role".into(), plain);
                object.insert("amrap".into(), true.into());
            }
            object.values_mut().for_each(sets_before);
        }
        _ => {}
    }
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
    move_fact(value);
    // After the programs, whose reps left become hints first.
    sets_now(value);
}

fn move_fact(value: &mut Value) {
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
                program_now(program);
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
                    if let Some(set) = op.as_object_mut().and_then(|o| o.remove("SetByHand")) {
                        op["SetWeight"] = set;
                    }
                    if let Some(program) = op
                        .get_mut("SetProgram")
                        .and_then(|o| o.get_mut("program"))
                        .and_then(Value::as_object_mut)
                    {
                        program_now(program);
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
        _ => {}
    }
}

/// A program as it was stored, in today's shape.
pub fn program_now(program: &mut Map<String, Value>) {
    program_to_2(program);
    names_now(program);
    hints_now(program);
    if let Some(defaults) = program.get_mut("defaults").and_then(Value::as_object_mut) {
        defaults
            .entry("answers")
            .or_insert_with(|| json!({ "easy": 2, "perfect": 1, "hard": 0 }));
    }
    program.values_mut().for_each(sets_now);
}

/// Each place that names a scheme whose steps aimed at reps left in the
/// tank, with a hint saying so beside it; one that names another scheme,
/// under a hint that would show through, with an empty one.
fn hints_now(program: &mut Map<String, Value>) {
    let hints: Map<String, Value> = program
        .get("schemes")
        .and_then(Value::as_object)
        .into_iter()
        .flatten()
        .filter_map(|(name, scheme)| Some((name.clone(), hint_of(scheme)?.into())))
        .collect();
    if hints.is_empty() {
        return;
    }
    let mut hinted = false;
    let mut settle = |settings: Option<&mut Value>| {
        let Some(settings) = settings.and_then(Value::as_object_mut) else {
            return;
        };
        let Some(scheme) = settings.get("scheme").and_then(Value::as_str) else {
            return;
        };
        if let Some(hint) = hints.get(scheme).cloned() {
            settings.entry("hint").or_insert(hint);
            hinted = true;
        } else if hinted {
            settings.entry("hint").or_insert_with(|| "".into());
        }
    };
    // From the widest level in, so a narrower one knows what is under it.
    settle(program.get_mut("defaults"));
    each(program.get_mut("exercises"), |e| {
        settle(e.get_mut("settings"))
    });
    each(program.get_mut("phases"), |p| settle(p.get_mut("settings")));
    for list in ["phases", "workouts"] {
        each(program.get_mut(list), |level| {
            if let Some(lifts) = level.get_mut("lifts").and_then(Value::as_object_mut) {
                lifts.values_mut().for_each(|s| settle(Some(s)));
            }
        });
    }
}

/// What a scheme's reps left to aim for say as a line to read, if it has
/// any: one line when every set aims at the same, else step by step.
fn hint_of(scheme: &Value) -> Option<String> {
    let steps = scheme.get("steps")?.as_array()?;
    let aims: Vec<Option<i64>> = steps
        .iter()
        .map(|s| s.get("rir").and_then(Value::as_i64))
        .collect();
    let first = aims.iter().flatten().next()?;
    let reps = |n: i64| match n {
        1 => "1 rep".to_string(),
        n => format!("{n} reps"),
    };
    if aims.iter().all(|a| a.as_ref() == Some(first)) {
        return Some(format!(
            "Aim to leave {} in the tank on each set.",
            reps(*first)
        ));
    }
    let name = |role: Option<&str>| match role {
        Some("top") => "the top set",
        Some("backoff") => "the back-offs",
        Some("drop") => "the drops",
        Some("mini") => "the mini sets",
        _ => "the working sets",
    };
    let aimed: Vec<(&str, i64)> = steps
        .iter()
        .zip(&aims)
        .filter_map(|(step, aim)| Some((name(step.get("role").and_then(Value::as_str)), (*aim)?)))
        .collect();
    let mut names: Vec<&str> = aimed.iter().map(|(name, _)| *name).collect();
    names.dedup();
    let line = if names.len() == aimed.len() {
        // Each kind of set has its own.
        let rest: String = aimed[1..]
            .iter()
            .map(|(name, aim)| format!(", {aim} on {name}"))
            .collect();
        format!(
            "Aim to leave {} in the tank on {}{rest}.",
            reps(aimed[0].1),
            aimed[0].0
        )
    } else {
        let each: Vec<String> = aimed.iter().map(|(_, aim)| aim.to_string()).collect();
        format!("Reps to leave in the tank: {}.", each.join(", then "))
    };
    Some(line.chars().take(crate::program::MAX_HINT).collect())
}

/// Every set and step in `value`, however deep, as they are now: one that
/// was `amrap` has that role, and none aims at reps left. A change to a set
/// (`SetPlanned`, `SetPlan`) still says `amrap` of it.
fn sets_now(value: &mut Value) {
    match value {
        Value::Array(items) => items.iter_mut().for_each(sets_now),
        Value::Object(object) => {
            if object.contains_key("proposed_set_id") {
                object.remove("target_rir");
            } else {
                if let Some(amrap) = object.get("amrap").and_then(Value::as_bool) {
                    object.remove("amrap");
                    if amrap {
                        // A step names its role; a set numbers it.
                        let role = if object.contains_key("count") {
                            Value::from("amrap")
                        } else {
                            Value::from(crate::pb::SetRole::Amrap as i32)
                        };
                        object.insert("role".into(), role);
                    }
                }
                if object.contains_key("fraction") || object.contains_key("role") {
                    object.remove("rir");
                    object.remove("target_rir");
                }
            }
            if object.get("kind").and_then(Value::as_str) == Some("formula") {
                formula_now(object);
            }
            object.values_mut().for_each(sets_now);
        }
        _ => {}
    }
}

/// A formula without `last.rir`, which read -1 once nothing was asked.
fn formula_now(rule: &mut Map<String, Value>) {
    let told = |source: &mut Value| {
        if let Value::String(text) = source {
            *text = text.replace("last.rir", "(-1)");
        }
    };
    for field in ["sets", "reps", "weight", "rest_seconds"] {
        if let Some(source) = rule.get_mut(field) {
            told(source);
        }
    }
    if let Some(lets) = rule.get_mut("let").and_then(Value::as_object_mut) {
        lets.values_mut().for_each(told);
    }
}

/// A program as it was stored, in the 2.0 shape; one already in it is
/// left as it is.
fn program_to_2(program: &mut Map<String, Value>) {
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

/// A program's built-in muscles named as the built-in program once named
/// them, without those names: they are named as it names them now.
fn names_now(program: &mut Map<String, Value>) {
    each(program.get_mut("muscles"), |muscle| {
        let text = |field: &str| {
            muscle
                .get(field)
                .and_then(Value::as_str)
                .unwrap_or_default()
        };
        let old = RENAMED.iter().any(|(key, name, short)| {
            text("key") == *key && text("name") == *name && text("short_name") == *short
        });
        if old {
            muscle.remove("name");
            muscle.remove("short_name");
        }
    });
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
