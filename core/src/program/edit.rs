//! Changing a program by edits instead of rewriting it: what an assistant
//! sends over MCP (see `docs/plans/mcp-edits.md`). An edit names a path,
//! the validator's path syntax, with exercises and workouts by key and id:
//!
//! - `{ "set": "exercises[squat].settings.rest_seconds", "value": 150 }`
//! - `{ "unset": "workouts[upper_a].lifts.squat" }`
//! - `{ "remove": "workouts[b]" }`
//! - `{ "move": "workouts[upper_b]", "before": "workouts[lower_a]" }`
//!
//! `set` makes the objects on the way that aren't there yet (a lift's
//! first setting in a workout); `unset` takes a setting back to the level
//! under it, and drops what it leaves empty.
//!
//! The edits apply in order to a copy of the program; one that can't apply
//! stops them all and says which. The result is a whole document, checked
//! and recorded as any other: nothing about edits reaches the log.
//!
//! The account's muscle groups are edited the same way, as
//! `muscle_groups[back]` beside the programme ([`apply_all`]): they aren't
//! in it, and are kept apart from it.
//!
//! `unset` goes back a level: a lift's setting to the programme's default,
//! a field of a built-in exercise (`exercises[squat].trains`), or the whole
//! of it (`exercises[squat]`), to the app's, and a standard muscle group the
//! same way.
//!
//! In a programme of the schema before, the built-in exercises are the same
//! in every program, so an assistant is shown only the ones a program adds or changes ([`compact`]) and a
//! document sent without them gets them back ([`complete`]).

use std::collections::{BTreeMap, BTreeSet};

use serde_json::Value;

use super::{catalogue, search, ExerciseDef, Held, Program};
use crate::muscles::{standard, MuscleGroup, MuscleGroups};

mod names;

pub use names::{muscles_meant, trained, trains_meant};

/// The most edits one call applies.
pub const MAX_EDITS: usize = 200;

/// How what is wrong with an edit to a programme's own muscles, from before
/// they were small ones, begins.
pub(crate) const NO_MUSCLES: &str = "a programme has no muscles";

/// Why the edit at `index` (from 0) couldn't apply.
#[derive(Clone, Debug, PartialEq)]
pub struct EditError {
    pub index: usize,
    pub path: String,
    pub message: String,
}

#[derive(Clone, Debug, PartialEq)]
enum Seg {
    Field(String),
    /// The item of a list of objects whose `key` (exercises) or `id`
    /// (workouts) is this.
    Named(String),
    Index(usize),
}

fn parse_path(path: &str) -> Result<Vec<Seg>, String> {
    if path.trim().is_empty() {
        return Err("the path is empty".into());
    }
    let mut segs = Vec::new();
    for part in path.split('.') {
        let (field, mut rest) = match part.find('[') {
            Some(i) => (&part[..i], &part[i..]),
            None => (part, ""),
        };
        if field.is_empty() && segs.is_empty() {
            return Err(format!(
                "{path:?} starts with a bracket; name the list first"
            ));
        }
        if !field.is_empty() {
            segs.push(Seg::Field(field.to_string()));
        } else if rest.is_empty() {
            return Err(format!("{path:?} has an empty part"));
        }
        while !rest.is_empty() {
            let Some(inner) = rest.strip_prefix('[') else {
                return Err(format!("{path:?}: text after a ]"));
            };
            let Some((name, after)) = inner.split_once(']') else {
                return Err(format!("{path:?}: a [ without its ]"));
            };
            if name.is_empty() {
                return Err(format!("{path:?}: empty brackets"));
            }
            segs.push(match name.parse::<usize>() {
                Ok(i) => Seg::Index(i),
                Err(_) => Seg::Named(name.to_string()),
            });
            rest = after;
        }
    }
    Ok(segs)
}

/// The field naming an item of a list: exercises by `key`, workouts (and
/// anything else) by `id`.
fn name_field(list: &[Value]) -> &'static str {
    if list.iter().any(|v| v.get("key").is_some()) {
        "key"
    } else {
        "id"
    }
}

/// An item by name: an object by its key or id, a name in a list of
/// names (a workout's lifts) by itself.
fn find_named(list: &[Value], name: &str) -> Option<usize> {
    let field = name_field(list);
    list.iter().position(|v| match v {
        Value::String(s) => s == name,
        v => v.get(field).and_then(Value::as_str) == Some(name),
    })
}

fn describe(segs: &[Seg]) -> String {
    let mut out = String::new();
    for s in segs {
        match s {
            Seg::Field(f) => {
                if !out.is_empty() {
                    out.push('.');
                }
                out.push_str(f);
            }
            Seg::Named(n) => out.push_str(&format!("[{n}]")),
            Seg::Index(i) => out.push_str(&format!("[{i}]")),
        }
    }
    out
}

/// The value at `segs`, for changing.
fn walk<'a>(mut at: &'a mut Value, segs: &[Seg]) -> Result<&'a mut Value, String> {
    for (i, seg) in segs.iter().enumerate() {
        let here = describe(&segs[..=i]);
        at = match (seg, at) {
            (Seg::Field(f), Value::Object(map)) => map
                .get_mut(f)
                .ok_or_else(|| format!("{here}: there is no such field"))?,
            (Seg::Named(n), Value::Array(list)) => {
                let i = find_named(list, n)
                    .ok_or_else(|| format!("{here}: there is none named {n:?}"))?;
                &mut list[i]
            }
            (Seg::Index(i), Value::Array(list)) => {
                let len = list.len();
                list.get_mut(*i)
                    .ok_or_else(|| format!("{here}: the list has {len}"))?
            }
            (Seg::Field(_), _) => return Err(format!("{here}: not an object")),
            (_, _) => return Err(format!("{here}: not a list")),
        };
    }
    Ok(at)
}

/// A new exercise counted in seconds or metres climbs through a range of
/// them, a step at a time, and then gets heavier, where nothing else is said:
/// the default 8 to 12 are reps, and a max can't be told from a hold.
fn held_or_carried(map: &mut serde_json::Map<String, Value>) {
    let range = match map.get("measure").and_then(Value::as_str) {
        Some("seconds") => [20, 60],
        Some("metres") => [20, 40],
        _ => return,
    };
    let equipment = map.get("equipment").and_then(Value::as_str);
    let carried = range == [20, 40] && !matches!(equipment, Some("bodyweight" | "band") | None);
    let settings = map
        .entry("settings")
        .or_insert_with(|| serde_json::json!({}));
    if let Value::Object(settings) = settings {
        let said = |settings: &serde_json::Map<String, Value>, field: &str| {
            settings.get(field).is_some_and(|v| !v.is_null())
        };
        if !said(settings, "reps") {
            settings.insert("reps".into(), serde_json::json!(range));
        }
        if !said(settings, "rest_seconds") {
            settings.insert("rest_seconds".into(), 90.into());
        }
        if !said(settings, "progression") && !said(settings, "scheme") {
            // Something carried goes ten metres further, then a little
            // heavier, as the app's own carries do.
            let (increment_lb, rep_step) = if carried { (5.0, 10) } else { (0.0, 5) };
            let climbs = serde_json::json!({
                "kind": "double", "increment_lb": increment_lb, "rep_step": rep_step
            });
            settings.insert("progression".into(), climbs);
        }
    }
}

/// `short_name` made from the name, where none is given: as many of its first
/// words as fit in 12 characters.
fn short_name(map: &mut serde_json::Map<String, Value>) {
    let given = map.get("short_name").and_then(Value::as_str);
    if given.is_some_and(|short| !short.trim().is_empty()) {
        return;
    }
    let name = map.get("name").and_then(Value::as_str).unwrap_or_default();
    let mut short = String::new();
    for word in name.split_whitespace() {
        let longer = format!("{short} {word}").trim().to_string();
        if longer.chars().count() > 12 {
            break;
        }
        short = longer;
    }
    if short.is_empty() {
        short = name.trim().chars().take(12).collect();
    }
    map.insert("short_name".into(), Value::String(short));
}

/// A new exercise, muscle or workout's optional fields, filled in.
fn with_defaults(list_name: Option<&str>, mut value: Value) -> Value {
    let Value::Object(map) = &mut value else {
        return value;
    };
    match list_name {
        Some("workouts") => {
            map.entry("rotation").or_insert(Value::Bool(true));
            map.entry("notes")
                .or_insert_with(|| Value::String(String::new()));
        }
        Some("muscles" | "muscle_groups") => {
            if list_name == Some("muscle_groups") {
                map.entry("on_home").or_insert(Value::Bool(true));
            }
            short_name(map);
        }
        Some("exercises") => {
            short_name(map);
            map.entry("description")
                .or_insert_with(|| Value::String(String::new()));
            held_or_carried(map);
        }
        _ => {}
    }
    value
}

/// The value at `segs`, making each object on the way that isn't there.
fn walk_making<'a>(mut at: &'a mut Value, segs: &[Seg]) -> Result<&'a mut Value, String> {
    for (i, seg) in segs.iter().enumerate() {
        at = match (seg, at) {
            (Seg::Field(f), Value::Object(map)) => map
                .entry(f.clone())
                .or_insert_with(|| Value::Object(Default::default())),
            (seg, at) => walk(at, std::slice::from_ref(seg))
                .map_err(|e| format!("{}{}", describe(&segs[..i]), e))?,
        };
        if at.is_null() {
            *at = Value::Object(Default::default());
        }
    }
    Ok(at)
}

fn set(doc: &mut Value, segs: &[Seg], value: Value) -> Result<(), String> {
    let (last, parent_segs) = segs.split_last().expect("a path has a segment");
    // An item keeps its name, however it's found: workouts done name
    // their workout, phases are counted from theirs.
    if let (Seg::Field(f), Some(Seg::Named(_) | Seg::Index(_))) = (last, parent_segs.last()) {
        if f == "id" || f == "key" {
            return Err(format!(
                "{}: an item's {f} stays; to rename, remove it and set the new one",
                describe(segs)
            ));
        }
    }
    let list_name = match parent_segs.last() {
        Some(Seg::Field(f)) => Some(f.as_str()),
        _ => None,
    };
    let parent = walk_making(doc, parent_segs)?;
    let here = describe(segs);
    match (last, parent) {
        (Seg::Field(f), Value::Object(map)) => {
            map.insert(f.clone(), value);
        }
        // A name in a list of names (a workout's lifts): there, or added
        // at the end.
        (Seg::Named(n), Value::Array(list))
            if value.is_string() && list.iter().all(Value::is_string) =>
        {
            if value.as_str() != Some(n.as_str()) {
                return Err(format!("{here}: the value is the name, {n:?}"));
            }
            if find_named(list, n).is_none() {
                list.push(value);
            }
        }
        (Seg::Named(n), Value::Array(list)) => {
            let field = if list_name == Some("exercises") {
                "key"
            } else if list_name == Some("workouts") {
                "id"
            } else {
                name_field(list)
            };
            let Value::Object(mut item) = value else {
                return Err(format!("{here}: the value is an object"));
            };
            match item.get(field).and_then(Value::as_str) {
                Some(given) if given != n => {
                    return Err(format!(
                        "{here}: the value's {field} is {given:?}; to rename, remove it and set the new one"
                    ))
                }
                _ => {
                    item.insert(field.to_string(), Value::String(n.clone()));
                }
            }
            let item = Value::Object(item);
            match find_named(list, n) {
                Some(i) => list[i] = item,
                None => list.push(with_defaults(list_name, item)),
            }
        }
        (Seg::Index(i), Value::Array(list)) => {
            if *i < list.len() {
                list[*i] = value;
            } else if *i == list.len() {
                list.push(value);
            } else {
                return Err(format!(
                    "{here}: the list has {}; set [{}] to add one at the end",
                    list.len(),
                    list.len()
                ));
            }
        }
        (Seg::Field(_), _) => return Err(format!("{here}: its parent is not an object")),
        (Seg::Named(n), Value::Object(_)) => {
            let parent = describe(&segs[..segs.len() - 1]);
            return Err(format!("{here}: name it with a dot, {parent}.{n}"));
        }
        (_, _) => return Err(format!("{here}: its parent is not a list")),
    }
    Ok(())
}

fn remove(doc: &mut Value, segs: &[Seg], builtin: &BTreeSet<String>) -> Result<(), String> {
    let (last, parent_segs) = segs.split_last().expect("a path has a segment");
    let in_exercises = parent_segs == [Seg::Field("exercises".into())];
    let parent = walk(doc, parent_segs)?;
    let here = describe(segs);
    match (last, parent) {
        (Seg::Field(f), Value::Object(map)) => {
            map.remove(f)
                .ok_or_else(|| format!("{here}: there is no such field"))?;
        }
        (Seg::Named(n), Value::Array(list)) => {
            if in_exercises && builtin.contains(n) {
                return Err(format!(
                    "{here}: a built-in exercise can't be removed; leave it out of the workouts instead"
                ));
            }
            let i =
                find_named(list, n).ok_or_else(|| format!("{here}: there is none named {n:?}"))?;
            list.remove(i);
        }
        (Seg::Index(i), Value::Array(list)) => {
            if *i >= list.len() {
                return Err(format!("{here}: the list has {}", list.len()));
            }
            // The same guard as removing by name: a built-in exercise can't be
            // removed by its index either.
            if in_exercises {
                let key = list[*i].get(name_field(list)).and_then(Value::as_str);
                if let Some(key) = key {
                    if builtin.contains(key) {
                        return Err(format!(
                            "{here}: a built-in exercise ({key:?}) can't be removed; leave it out of the workouts instead"
                        ));
                    }
                }
            }
            list.remove(*i);
        }
        (Seg::Field(_), _) => return Err(format!("{here}: its parent is not an object")),
        (Seg::Named(n), Value::Object(_)) => {
            let parent = describe(&segs[..segs.len() - 1]);
            return Err(format!("{here}: name it with a dot, {parent}.{n}"));
        }
        (_, _) => return Err(format!("{here}: its parent is not a list")),
    }
    Ok(())
}

/// The workout (its path) and lift a `remove` of one of a workout's
/// lifts takes out: `workouts[a].exercises[squat]` or `…exercises[0]`.
fn lift_taken_out(doc: &mut Value, segs: &[Seg]) -> Option<(Vec<Seg>, String)> {
    let [Seg::Field(list), w, Seg::Field(field), _] = segs else {
        return None;
    };
    if list != "workouts" || field != "exercises" || matches!(w, Seg::Field(_)) {
        return None;
    }
    let key = walk(doc, segs).ok()?.as_str()?.to_string();
    Some((segs[..2].to_vec(), key))
}

/// What a workout says of a lift it no longer does, gone with it: its
/// settings there, and its place in a group (a group left with one lift is
/// no group).
fn forget_lift(doc: &mut Value, workout: &[Seg], key: &str) {
    let Ok(Value::Object(w)) = walk(doc, workout) else {
        return;
    };
    let still = w
        .get("exercises")
        .and_then(Value::as_array)
        .is_some_and(|l| l.iter().any(|v| v.as_str() == Some(key)));
    if still {
        return;
    }
    if let Some(Value::Object(lifts)) = w.get_mut("lifts") {
        lifts.remove(key);
    }
    if let Some(Value::Array(groups)) = w.get_mut("groups") {
        for g in groups.iter_mut() {
            if let Some(Value::Array(l)) = g.get_mut("exercises") {
                l.retain(|v| v.as_str() != Some(key));
            }
        }
        groups.retain(|g| {
            g.get("exercises")
                .and_then(Value::as_array)
                .is_some_and(|l| l.len() > 1)
        });
    }
}

/// A field taken out, if it's there, and each object it leaves empty on
/// the way back up (a lift's settings in a workout with nothing left in
/// them).
fn unset(doc: &mut Value, segs: &[Seg]) -> Result<(), String> {
    let here = describe(segs);
    let Some((Seg::Field(field), parent_segs)) = segs.split_last() else {
        return Err(format!(
            "{here}: unset names a field; remove takes an item out of a list"
        ));
    };
    // Every lift starts from the defaults: each is there, to be changed.
    if matches!(parent_segs, [Seg::Field(d)] if d == "defaults") {
        return Err(format!(
            "{here}: a default is always set; set it to another value"
        ));
    }
    let Ok(Value::Object(map)) = walk(doc, parent_segs) else {
        return Ok(());
    };
    map.remove(field);
    if map.is_empty() && matches!(parent_segs.last(), Some(Seg::Field(_))) {
        unset(doc, parent_segs)?;
    }
    Ok(())
}

fn moved(doc: &mut Value, segs: &[Seg], before: Option<&[Seg]>) -> Result<(), String> {
    let here = describe(segs);
    let (Some(Seg::Named(n)), parent_segs) = (segs.last(), &segs[..segs.len() - 1]) else {
        return Err(format!(
            "{here}: move names an item, like workouts[upper_a]"
        ));
    };
    if let Some(b) = before {
        if b.len() != segs.len() || b[..b.len() - 1] != *parent_segs {
            return Err(format!(
                "{here}: before is an item of the same list, like {}[name]",
                describe(parent_segs)
            ));
        }
    }
    let Value::Array(list) = walk(doc, parent_segs)? else {
        return Err(format!("{here}: its parent is not a list"));
    };
    let from = find_named(list, n).ok_or_else(|| format!("{here}: there is none named {n:?}"))?;
    let item = list.remove(from);
    let to = match before.and_then(|b| b.last()) {
        None => list.len(),
        Some(Seg::Named(m)) if m == n => {
            list.insert(from, item);
            return Ok(());
        }
        Some(Seg::Named(m)) => match find_named(list, m) {
            Some(i) => i,
            None => {
                list.insert(from, item);
                return Err(format!("{here}: there is none named {m:?} to go before"));
            }
        },
        Some(_) => {
            list.insert(from, item);
            return Err(format!(
                "{here}: before names an item, like workouts[lower_a]"
            ));
        }
    };
    list.insert(to, item);
    Ok(())
}

fn apply_one(
    doc: &mut Value,
    edit: &Value,
    builtin: &BTreeSet<String>,
    small: bool,
) -> Result<(), (String, String)> {
    let Value::Object(e) = edit else {
        return Err((
            String::new(),
            "an edit is an object: set, unset, remove or move".into(),
        ));
    };
    let path_of = |key: &str| e.get(key).and_then(Value::as_str);
    let ops: Vec<&str> = ["set", "unset", "remove", "move"]
        .into_iter()
        .filter(|k| e.contains_key(*k))
        .collect();
    let [op] = ops[..] else {
        return Err((
            String::new(),
            "an edit has exactly one of set, unset, remove or move".into(),
        ));
    };
    let path =
        path_of(op).ok_or_else(|| (String::new(), format!("{op} is a path, as a string")))?;
    let fail = |m: String| (path.to_string(), m);
    let segs = parse_path(path).map_err(fail)?;
    let allowed: &[&str] = match op {
        "set" => &["set", "value"],
        "unset" => &["unset"],
        "remove" => &["remove"],
        _ => &["move", "before"],
    };
    if let Some(extra) = e.keys().find(|k| !allowed.contains(&k.as_str())) {
        return Err(fail(format!("{op} doesn't take {extra:?}")));
    }
    if small {
        if let Some(done) = in_small(doc, op, &segs, e.get("value")) {
            return done.map_err(fail);
        }
    }
    match op {
        "set" => {
            let value = e
                .get("value")
                .cloned()
                .ok_or_else(|| fail("set needs a value".into()))?;
            set(doc, &segs, value).map_err(fail)
        }
        "unset" => unset(doc, &segs).map_err(fail),
        "remove" => {
            let taken = lift_taken_out(doc, &segs);
            remove(doc, &segs, builtin).map_err(fail)?;
            if let Some((workout, key)) = taken {
                forget_lift(doc, &workout, &key);
            }
            Ok(())
        }
        _ => {
            let before = match e.get("before") {
                None | Some(Value::Null) => None,
                Some(Value::String(b)) => Some(parse_path(b).map_err(fail)?),
                Some(_) => return Err(fail("before is a path, or null for the end".into())),
            };
            moved(doc, &segs, before.as_deref()).map_err(fail)
        }
    }
}

/// What is different of a programme whose exercises work small muscles:
/// None when nothing is, and the edit is made as any other.
fn in_small(
    doc: &mut Value,
    op: &str,
    segs: &[Seg],
    value: Option<&Value>,
) -> Option<Result<(), String>> {
    let is = |seg: &Seg, name: &str| matches!(seg, Seg::Field(f) if f == name);
    let here = describe(segs);
    match segs {
        [first, ..] if is(first, "muscles") => Some(Err(format!(
            "{here}: {NO_MUSCLES}; groups are `muscle_groups[id]`, and a muscle's \
             own recovery is `recovery.hours.<muscle id>`"
        ))),
        // One there isn't: nothing of it can be set or put back.
        [list, Seg::Named(key), rest @ ..]
            if is(list, "exercises")
                && !(rest.is_empty() && op == "set")
                && catalogue::exercise(key).is_none()
                && walk(doc, &segs[..2]).is_err() =>
        {
            let at = describe(&segs[..2]);
            let meant = exercise_meant(doc, key);
            Some(Err(format!("{at}: there is none named {key:?}: {meant}")))
        }
        [list, Seg::Named(id), rest @ ..]
            if is(list, "muscle_groups")
                && !(rest.is_empty() && op == "set")
                && walk(doc, &segs[..2]).is_err() =>
        {
            let at = describe(&segs[..2]);
            let held = doc["muscle_groups"].as_array().into_iter().flatten();
            let held = held.filter_map(|g| Some((g["id"].as_str()?, g["name"].as_str()?)));
            let ids: Vec<&str> = held.clone().map(|(id, _)| id).collect();
            let meant = search::did_you_mean(id, held)
                .unwrap_or_else(|| format!("there are {}", ids.join(", ")));
            Some(Err(format!("{at}: there is none named {id:?}: {meant}")))
        }
        // Recovery is a muscle's: a group has its muscles'.
        [first, hours, Seg::Field(said)]
            if is(first, "recovery")
                && is(hours, "hours")
                && op == "set"
                && catalogue::muscle(said).is_none() =>
        {
            let groups = doc["muscle_groups"].clone();
            let groups: MuscleGroups = serde_json::from_value(groups).unwrap_or_default();
            Some(Err(match muscles_meant(said, &groups) {
                Ok(all) if all.len() > 1 => format!(
                    "{here}: hours are for one muscle, and {said:?} is a group: set those of its \
                     muscles, {}",
                    all.join(", ")
                ),
                Ok(all) => format!("{here}: name the muscle by its id, {}", all.join(", ")),
                Err(why) => why,
            }))
        }
        [list, Seg::Named(key)] if is(list, "exercises") => {
            let apps = catalogue::exercise(key).is_some();
            let held = walk(doc, segs).ok();
            let own = held.is_some_and(|e| e.get("builtin") != Some(&Value::Bool(true)));
            let says_builtin = value.and_then(|v| v.get("builtin")) == Some(&Value::Bool(true));
            match op {
                "unset" if apps && !own => Some(remove_named(doc, "exercises", key)),
                "remove" if apps && !own => Some(Err(format!(
                    "{here}: a built-in exercise can't be removed; leave it out of the workouts, \
                     or put it back as the app has it with {{\"unset\": {here:?}}}"
                ))),
                // One read whole and sent back says it is the app's.
                "set" if apps && !own && !says_builtin => Some(Err(format!(
                    "{here}: the app has {key:?} already ({}): use it as it is, change a field \
                     of it ({here}.trains, {here}.settings.reps), or give yours another key",
                    catalogue::exercise(key).map_or("", |e| &e.name),
                ))),
                "set" => (says_builtin && (own || !apps)).then(|| {
                    Err(format!(
                        "{here}: the app has no exercise {key:?}: leave `builtin` out"
                    ))
                }),
                _ => None,
            }
        }
        [list] if is(list, "muscle_groups") && op == "unset" => {
            doc["muscle_groups"] = groups_doc(&MuscleGroups::default());
            Some(Ok(()))
        }
        [list, Seg::Named(id), rest @ ..] if is(list, "muscle_groups") && op == "unset" => {
            let apps = standard(id);
            let group = match walk(doc, &segs[..2]) {
                Ok(group) => group,
                Err(e) => return Some(Err(e)),
            };
            match (rest, apps) {
                ([], None) => Some(Err(format!(
                    "{here}: one of their own has nothing to go back to; remove takes it away"
                ))),
                ([], Some(apps)) => {
                    *group = group_doc(apps);
                    Some(Ok(()))
                }
                ([Seg::Field(f)], _) if f == "target" => {
                    group["target"] = Value::Null;
                    Some(Ok(()))
                }
                ([Seg::Field(f)], Some(apps)) => {
                    group[f] = group_doc(apps)[f].clone();
                    Some(Ok(()))
                }
                _ => None,
            }
        }
        [list, Seg::Named(id)] if is(list, "muscle_groups") && op == "remove" => {
            standard(id).map(|_| {
                Err(format!(
                    "{here}: a standard group can't be removed; not to aim for it, set \
                     {here}.on_home to false"
                ))
            })
        }
        _ => None,
    }
}

fn remove_named(doc: &mut Value, list: &str, name: &str) -> Result<(), String> {
    if let Some(Value::Array(items)) = doc.get_mut(list) {
        if let Some(i) = find_named(items, name) {
            items.remove(i);
        }
    }
    Ok(())
}

fn group_doc(group: &MuscleGroup) -> Value {
    serde_json::to_value(group).expect("a group serialises")
}

fn groups_doc(groups: &MuscleGroups) -> Value {
    serde_json::to_value(groups).expect("groups serialise")
}

/// The path an edit names, whatever else is wrong with it.
fn path_said(edit: Option<&Value>) -> String {
    let ops = ["set", "unset", "remove", "move"].into_iter();
    let mut said = ops.filter_map(|op| edit?.get(op)?.as_str());
    said.next().unwrap_or_default().to_string()
}

/// The exercises an edited document has, and the app's: what one named may
/// have been meant to be.
fn exercise_meant(doc: &Value, key: &str) -> String {
    let held = doc["exercises"].as_array().into_iter().flatten();
    let held = held.filter_map(|e| Some((e["key"].as_str()?, e["name"].as_str().unwrap_or(""))));
    let apps = catalogue::exercises().iter();
    let apps = apps.map(|e| (e.key.as_str(), e.name.as_str()));
    search::did_you_mean(key, held.chain(apps)).unwrap_or_else(|| {
        "find it by name with list_exercises, or `set` it whole to add it".into()
    })
}

/// The keys of the exercises `edits` name in their paths.
fn exercises_named(edits: &[Value]) -> BTreeSet<String> {
    let paths = edits.iter().flat_map(|e| {
        let ops = ["set", "unset", "remove", "move", "before"].into_iter();
        ops.filter_map(move |op| e.get(op)?.as_str())
    });
    paths
        .filter_map(|p| parse_path(p).ok())
        .filter_map(|segs| match &segs[..] {
            [Seg::Field(list), Seg::Named(key), ..] if list == "exercises" => Some(key.clone()),
            _ => None,
        })
        .collect()
}

/// `edits` applied in order to `current`, as a whole document; nothing is
/// changed if one of them can't apply. None may be to the muscle groups:
/// [`apply_all`] makes those too.
pub fn apply(current: &Program, edits: &[Value]) -> Result<Value, EditError> {
    let groups = MuscleGroups::default();
    let (doc, after) = apply_all(current, &groups, edits)?;
    if after != groups {
        return Err(EditError {
            index: 0,
            path: "muscle_groups".into(),
            message: "muscle groups can't be edited here".into(),
        });
    }
    Ok(doc)
}

/// [`apply`], with the account's muscle groups to edit too: the programme's
/// document, and the groups.
pub fn apply_all(
    current: &Program,
    groups: &MuscleGroups,
    edits: &[Value],
) -> Result<(Value, MuscleGroups), EditError> {
    let refused = |index: usize, message: String| EditError {
        index,
        path: path_said(edits.get(index)),
        message,
    };
    if edits.is_empty() {
        return Err(refused(0, "no edits".into()));
    }
    if edits.len() > MAX_EDITS {
        return Err(refused(
            MAX_EDITS,
            format!("at most {MAX_EDITS} edits at once"),
        ));
    }
    let small = current.small();
    let builtin = if small {
        BTreeSet::new()
    } else {
        builtin_keys(current)
    };
    let mut doc = super::fields::whole(current);
    if small {
        doc["muscle_groups"] = groups_doc(groups);
        // A built-in exercise is there to be changed whether or not anything
        // of it has been.
        for key in exercises_named(edits) {
            let Some(apps) = catalogue::exercise(&key) else {
                continue;
            };
            if let Some(Value::Array(list)) = doc.get_mut("exercises") {
                if find_named(list, &key).is_none() {
                    let whole = crate::with_defaults(|| serde_json::to_value(apps));
                    list.push(whole.expect("an exercise serialises"));
                }
            }
        }
    }
    for (index, edit) in edits.iter().enumerate() {
        // Groups as the edits before left them: one just made can be named.
        let made = if small {
            let so_far = read_groups(&doc["muscle_groups"], current).unwrap_or(groups.clone());
            names::written_out(std::slice::from_ref(edit), &so_far)
                .map_err(|(_, message)| refused(index, message))?
        } else {
            vec![edit.clone()]
        };
        for edit in &made {
            apply_one(&mut doc, edit, &builtin, small).map_err(|(path, message)| EditError {
                index,
                path,
                message,
            })?;
        }
    }
    let mut after = groups.clone();
    if let (true, Value::Object(map)) = (small, &mut doc) {
        let given = map.remove("muscle_groups").unwrap_or_default();
        after = read_groups(&given, current).map_err(|(path, message)| EditError {
            index: edits.len() - 1,
            path,
            message,
        })?;
        if let Some((path, message)) = after.problems_since(groups).into_iter().next() {
            return Err(EditError {
                index: edits.len() - 1,
                path,
                message,
            });
        }
    }
    if small {
        amounts_given(current, &doc, edits)?;
    }
    Ok((doc, after))
}

/// What an edit says an exercise works: each muscle for a whole set, half
/// or a quarter, and one of them for half or more. Amounts it had already
/// stay as they are, whatever they are.
fn amounts_given(current: &Program, doc: &Value, edits: &[Value]) -> Result<(), EditError> {
    let list = doc["exercises"].as_array().into_iter().flatten();
    for e in list {
        let key = e["key"].as_str().unwrap_or_default();
        let was = current.exercise(key).map(|was| &was.trains);
        let given: BTreeMap<String, f64> = e["trains"]
            .as_object()
            .into_iter()
            .flatten()
            .filter_map(|(m, amount)| Some((m.clone(), amount.as_f64()?)))
            .collect();
        let held = |m: &String| was.and_then(|was| was.get(m)).copied();
        let same = |(m, amount): (&String, &f64)| held(m) == Some(*amount as f32);
        if was.is_some_and(|was| was.len() == given.len()) && given.iter().all(same) {
            continue;
        }
        let unsorted = e["unsorted"].as_bool().unwrap_or_default();
        let builtin = e["builtin"].as_bool().unwrap_or_default();
        let odd = given
            .iter()
            .find(|(m, amount)| !AMOUNTS.contains(amount) && !same((m, amount)));
        let (path, message) = match odd {
            Some((m, amount)) => (
                format!("exercises[{key}].trains.{m}"),
                format!("{amount}: how much of a set is 1, 0.5 or 0.25 (0 for none)"),
            ),
            None if unsorted
                || given.values().any(|amount| *amount >= 0.5)
                || (builtin && e.get("trains").is_none()) =>
            {
                continue
            }
            None => (
                format!("exercises[{key}].trains"),
                "a set of it counts at least half a set for one muscle: give trains, like {\"vastus_lateralis\": 1, \"gluteus_maximus\": 0.5}".into(),
            ),
        };
        let about = |edit: &Value| exercises_named(std::slice::from_ref(edit)).contains(key);
        return Err(EditError {
            index: edits.iter().rposition(about).unwrap_or(0),
            path,
            message,
        });
    }
    Ok(())
}

/// How much of a set a muscle can be said to get.
const AMOUNTS: [f64; 3] = [1.0, 0.5, 0.25];

/// Which of `edits` (their places in it) leave everything as it was: set to
/// what it was already, or unset where nothing was set.
pub fn already_so(current: &Program, groups: &MuscleGroups, edits: &[Value]) -> Vec<usize> {
    let after = |n: usize| {
        if n == 0 {
            return None;
        }
        let (doc, groups) = apply_all(current, groups, &edits[..n]).ok()?;
        Some((serde_json::from_value::<Program>(doc).ok()?, groups))
    };
    let mut was = Some((current.clone(), groups.clone()));
    let mut out = Vec::new();
    for index in 0..edits.len() {
        let now = after(index + 1);
        if now.is_some() && now == was {
            out.push(index);
        }
        was = now;
    }
    out
}

/// `edits` as a change keeps them: every muscle and group named by a name
/// written as muscles' ids, so what it does when it is accepted is what it
/// did when it was sent.
pub fn as_kept(
    current: &Program,
    groups: &MuscleGroups,
    edits: &[Value],
) -> Result<Vec<Value>, String> {
    if !current.small() {
        return Ok(edits.to_vec());
    }
    let mut groups = groups.clone();
    let mut out = Vec::new();
    for edit in edits {
        let made = names::written_out(std::slice::from_ref(edit), &groups).map_err(|(_, m)| m)?;
        if let Ok((_, after)) = apply_all(current, &groups, &made) {
            groups = after;
        }
        out.extend(made);
    }
    Ok(out)
}

/// The program's document for the app's own editors: every exercise in it,
/// so each finds the one it changes. One of the app's the person hasn't
/// changed says only its name, what loads it, how it is done and its
/// settings, and reads back as unchanged.
pub fn for_editors(program: &Program) -> String {
    if !program.small() {
        return program.to_json();
    }
    let mut doc = serde_json::to_value(program).unwrap_or_default();
    let exercises = program.all_exercises().into_iter().map(|e| {
        let held = program.exercises.get(&e.key);
        let mut out = held.map_or_else(
            || serde_json::json!({ "key": e.key, "builtin": true }),
            |held| {
                let one = super::Exercises::from(vec![held.clone()]);
                let list = serde_json::to_value(one).unwrap_or_default();
                list.get(0).cloned().unwrap_or_default()
            },
        );
        out["name"] = e.name.clone().into();
        out["short_name"] = e.short_name.clone().into();
        out["equipment"] = serde_json::to_value(e.equipment).unwrap_or_default();
        out["measure"] = serde_json::to_value(e.measure).unwrap_or_default();
        if e.per_side {
            out["per_side"] = true.into();
        }
        if !e.tempo.is_empty() {
            out["tempo"] = e.tempo.clone().into();
        }
        if !e.settings.is_empty() {
            out["settings"] = serde_json::to_value(&e.settings).unwrap_or_default();
        }
        out
    });
    doc["exercises"] = exercises.collect();
    doc.to_string()
}

/// The groups as an edited document has them. A target with one end given
/// takes the other from the programme.
fn read_groups(doc: &Value, program: &Program) -> Result<MuscleGroups, (String, String)> {
    let list = doc
        .as_array()
        .ok_or_else(|| ("muscle_groups".to_string(), "a list of groups".to_string()))?;
    let mut out = Vec::new();
    for (i, g) in list.iter().enumerate() {
        let mut g = g.clone();
        let id = g.get("id").and_then(Value::as_str).map(str::to_string);
        // One number is both ends.
        if let Some(n) = g.get("target").and_then(Value::as_i64) {
            g["target"] = serde_json::json!({ "low": n, "high": n });
        }
        let odd = g.get("target").filter(|t| !t.is_null() && !t.is_object());
        if let Some(target) = odd {
            return Err((
                format!("muscle_groups[{}].target", id.unwrap_or_default()),
                format!("{target}: a target is {{\"low\": 10, \"high\": 20}}, sets a week, or one number for both"),
            ));
        }
        if let Some(Value::Object(target)) = g.get_mut("target") {
            let (low, high) = (program.volume.target_low, program.volume.target_high);
            let given = |end: &str| target.get(end).and_then(Value::as_i64);
            let low = given("low")
                .unwrap_or_else(|| given("high").map_or(low.into(), |h| h.min(low.into())));
            let high = given("high").unwrap_or_else(|| low.max(high.into()));
            target.entry("low").or_insert(low.into());
            target.entry("high").or_insert(high.into());
        }
        let at = format!("muscle_groups[{}]", id.unwrap_or_else(|| i.to_string()));
        let group = serde_path_to_error::deserialize(g).map_err(
            |e: serde_path_to_error::Error<serde_json::Error>| {
                let field = e.path().to_string();
                let at = if field == "." {
                    at
                } else {
                    format!("{at}.{field}")
                };
                (at, super::validate::in_words(&e.into_inner()))
            },
        )?;
        out.push(group);
    }
    Ok(MuscleGroups(out))
}

fn builtin_exercises() -> Vec<ExerciseDef> {
    Program::builtin_before().exercises.to_vec()
}

/// The key of every exercise the app has for `program`.
pub fn builtin_keys(program: &Program) -> BTreeSet<String> {
    if program.small() {
        let all = catalogue::exercises().iter();
        return all.map(|e| e.key.clone()).collect();
    }
    builtin_exercises().into_iter().map(|e| e.key).collect()
}

/// `program` as an assistant is shown it: without the built-in exercises
/// it leaves as they are. Returns the document and how many exercises it
/// left out.
pub fn compact(program: &Program) -> (Value, usize) {
    if program.small() {
        // It holds none it doesn't change.
        let changed = program.exercises.iter().filter(|e| e.builtin).count();
        let left_out = catalogue::exercises().len().saturating_sub(changed);
        return (program.document(), left_out);
    }
    let builtin = builtin_exercises();
    let mut doc = program.document();
    let mut left_out = 0;
    if let Some(Value::Array(list)) = doc.get_mut("exercises") {
        list.retain(|v| {
            let same = serde_json::from_value::<ExerciseDef>(v.clone())
                .ok()
                .is_some_and(|e| builtin.contains(&e));
            left_out += usize::from(same);
            !same
        });
    }
    (doc, left_out)
}

/// A document with every built-in exercise it leaves out put back: the
/// built-ins in their order (the document's version of one where it has
/// it), then the document's own. A document that isn't an object, or
/// whose `exercises` isn't a list, is left for the validator to name.
pub fn complete(mut doc: Value) -> Value {
    if doc.get("schema").and_then(Value::as_str) == Some(super::SCHEMA) {
        return doc;
    }
    let Some(Value::Array(given)) = doc.get_mut("exercises").map(std::mem::take) else {
        if let Value::Object(map) = &mut doc {
            if !map.contains_key("exercises") {
                map.insert(
                    "exercises".into(),
                    Value::Array(
                        builtin_exercises()
                            .iter()
                            .map(|e| serde_json::to_value(e).expect("serialises"))
                            .collect(),
                    ),
                );
            }
        }
        return doc;
    };
    let key_of = |v: &Value| v.get("key").and_then(Value::as_str).map(str::to_string);
    let mut out: Vec<Value> = Vec::new();
    let mut used = BTreeSet::new();
    for b in builtin_exercises() {
        match given
            .iter()
            .find(|v| key_of(v).as_deref() == Some(b.key.as_str()))
        {
            Some(v) => out.push(v.clone()),
            None => out.push(serde_json::to_value(&b).expect("serialises")),
        }
        used.insert(b.key);
    }
    out.extend(
        given
            .into_iter()
            .filter(|v| key_of(v).is_none_or(|k| !used.contains(&k))),
    );
    if let Value::Object(map) = &mut doc {
        map.insert("exercises".into(), Value::Array(out));
    }
    doc
}

/// One part of a program by path (`defaults`, `workouts[upper_a]`).
pub fn part(program: &Program, path: &str) -> Result<Value, String> {
    let mut doc = super::fields::whole(program);
    let segs = parse_path(path)?;
    if let [Seg::Field(list), Seg::Named(key), rest @ ..] = &segs[..] {
        // The app's aren't in a document that counts by small muscles.
        let named = program.exercise(key).filter(|_| program.small());
        if let ("exercises", Some(e)) = (list.as_str(), named) {
            let whole = crate::with_defaults(|| serde_json::to_value(e));
            let mut whole = whole.expect("an exercise serialises");
            if let Value::Object(whole) = &mut whole {
                whole.remove("weights");
                if e.held == Held::Usual {
                    whole.remove("held");
                }
            }
            return walk(&mut whole, rest).map(|v| v.clone());
        }
    }
    walk(&mut doc, &segs).map(|v| v.clone())
}

/// The edits that suggest `from`'s workout `workout_id` to someone whose
/// program is `to`: the workout as `new_id` (in the rotation, its groups
/// and lifts' own settings with it), and whatever of `from`'s it needs that
/// `to` lacks: each of its exercises `to` doesn't know, and the schemes
/// they name. What `to` already has is never touched. None when `from` has
/// no such workout.
pub fn workout_suggestion(
    from: &Program,
    to: &Program,
    workout_id: &str,
    new_id: &str,
) -> Option<Vec<Value>> {
    let workout = from.workout(workout_id)?;
    let mut edits = Vec::new();
    let new: Vec<&ExerciseDef> = workout
        .exercises
        .iter()
        .filter(|key| !to.knows(key))
        .filter_map(|key| from.exercise(key))
        .collect();
    let schemes: BTreeSet<&str> = new
        .iter()
        .map(|def| &def.settings)
        .chain(workout.lifts.values())
        .filter_map(|s| s.scheme.as_deref())
        .collect();
    for name in schemes {
        if let (false, Some(scheme)) = (to.schemes.contains_key(name), from.schemes.get(name)) {
            edits.push(serde_json::json!({ "set": format!("schemes.{name}"), "value": scheme }));
        }
    }
    for def in new {
        edits.push(serde_json::json!({ "set": format!("exercises[{}]", def.key), "value": def }));
    }
    // Its name, unless they have a workout called that: then the first of
    // "Push 2", "Push 3"… they don't (each workout's name is its own).
    let taken = |name: &str| to.workouts.iter().any(|w| super::same_name(&w.name, name));
    let name = (1..)
        .map(|n| {
            if n == 1 {
                workout.name.clone()
            } else {
                let tail = format!(" {n}");
                let head: String = workout.name.chars().take(60 - tail.len()).collect();
                format!("{}{tail}", head.trim_end())
            }
        })
        .find(|name| !taken(name))
        .unwrap_or_default();
    edits.push(serde_json::json!({
        "set": format!("workouts[{new_id}]"),
        "value": {
            "name": name,
            "exercises": workout.exercises,
            "rotation": true,
            "notes": workout.notes,
            "groups": workout.groups,
            "lifts": workout.lifts,
        }
    }));
    Some(edits)
}
