//! Changes to an exercise as small facts (`pb::ExerciseEdited`): only the
//! fields a change names, laid on the exercise as it is by then.

use serde_json::{Map, Value};

use super::stored::builtin_or_named;
use super::{catalogue, ExerciseDef, Program};
use crate::pb;

/// The most one change to an exercise holds: every text at its longest.
pub const MAX_EXERCISE_JSON_BYTES: usize = 16 * 1024;

/// One step of [`Program::exercise_changes_to`].
#[derive(Clone, Debug, PartialEq)]
pub enum ExerciseChange {
    Edited(pb::ExerciseEdited),
    Removed(String),
}

/// An exercise's every field but its key and whose it is.
fn fields(e: &ExerciseDef) -> Map<String, Value> {
    let whole = crate::with_defaults(|| serde_json::to_value(e)).expect("an exercise serialises");
    let Value::Object(mut fields) = whole else {
        return Map::new();
    };
    for not_one in ["key", "builtin", "weights"] {
        fields.remove(not_one);
    }
    fields
}

/// `changes` made to `to`: null takes a field back to what `back` has.
fn lay(
    to: &mut Map<String, Value>,
    changes: Map<String, Value>,
    back: Option<&Map<String, Value>>,
) {
    for (field, value) in changes {
        let value = if value.is_null() {
            back.and_then(|b| b.get(&field)).cloned()
        } else {
            Some(value)
        };
        match value {
            Some(value) => to.insert(field, value),
            None => to.remove(&field),
        };
    }
}

/// The fields of `now` that aren't as `was` has them; one that is back to
/// `apps` as null.
fn differing(
    was: &Map<String, Value>,
    now: &Map<String, Value>,
    apps: Option<&Map<String, Value>>,
) -> Map<String, Value> {
    let null = Value::Null;
    let of = |m: &Map<String, Value>, k: &str| m.get(k).unwrap_or(&null).clone();
    let mut names: Vec<&String> = was.keys().chain(now.keys()).collect();
    names.sort();
    names.dedup();
    names
        .into_iter()
        .filter(|k| of(was, k) != of(now, k))
        .map(|k| {
            let to = of(now, k);
            let back = apps.is_some_and(|a| of(a, k) == to);
            (k.clone(), if back { Value::Null } else { to })
        })
        .collect()
}

fn object(value: Option<&Value>) -> Map<String, Value> {
    value
        .and_then(Value::as_object)
        .cloned()
        .unwrap_or_default()
}

/// What makes `was` into `now`, as `changes_json` says it.
fn changes(was: &ExerciseDef, now: &ExerciseDef) -> Map<String, Value> {
    let apps = catalogue::exercise(&now.key)
        .filter(|_| now.builtin)
        .map(fields);
    let (was, now) = (fields(was), fields(now));
    let mut out = differing(&was, &now, apps.as_ref());
    if out.contains_key("settings") {
        let apps = apps.map(|a| object(a.get("settings")));
        let settings = differing(
            &object(was.get("settings")),
            &object(now.get("settings")),
            apps.as_ref(),
        );
        // None of a setting the app's has isn't back to the app's.
        let none = |m: &Map<String, Value>, k: &str| m.get(k).is_none_or(Value::is_null);
        let set = object(now.get("settings"));
        let without: Vec<Value> = settings
            .keys()
            .filter(|k| none(&set, k) && apps.as_ref().is_some_and(|a| !none(a, k)))
            .map(|k| Value::from(k.clone()))
            .collect();
        if !without.is_empty() {
            out.insert(WITHOUT.into(), Value::Array(without));
        }
        out.insert("settings".into(), Value::Object(settings));
    }
    out
}

/// The settings a change leaves a built-in exercise without, where the
/// app's has one: the programme's defaults decide.
const WITHOUT: &str = "without_settings";

impl Program {
    /// One change to an exercise. One to an exercise of the person's own
    /// that has gone since changes nothing; so does one that no longer reads
    /// (a newer app's, of a field this one hasn't).
    pub fn edit_exercise(&mut self, edit: &pb::ExerciseEdited) {
        let held = self.exercises.get(&edit.exercise).cloned();
        let base = match held {
            Some(held) => held,
            None if edit.builtin => builtin_or_named(&edit.exercise),
            None if edit.create => ExerciseDef {
                key: edit.exercise.clone(),
                ..super::unknown_exercise().clone()
            },
            None => return,
        };
        let Ok(Value::Object(mut changes)) = serde_json::from_str(&edit.changes_json) else {
            return;
        };
        let apps = base
            .builtin
            .then(|| fields(&builtin_or_named(&edit.exercise)));
        let mut whole = fields(&base);
        let without = changes.remove(WITHOUT);
        let without = without.as_ref().and_then(Value::as_array);
        if let Some(Value::Object(settings)) = changes.remove("settings") {
            let mut to = object(whole.get("settings"));
            let back = apps.as_ref().map(|a| object(a.get("settings")));
            lay(&mut to, settings, back.as_ref());
            for name in without.into_iter().flatten().filter_map(Value::as_str) {
                to.remove(name);
            }
            whole.insert("settings".into(), Value::Object(to));
        }
        lay(&mut whole, changes, apps.as_ref());
        whole.insert("key".into(), Value::String(edit.exercise.clone()));
        whole.insert("builtin".into(), Value::Bool(base.builtin));
        let Ok(changed) = serde_json::from_value::<ExerciseDef>(Value::Object(whole)) else {
            return;
        };
        if super::validate::exercise_folds(self, &changed) {
            self.put_exercise(changed);
        }
    }

    /// `change` made to the exercise of `key`, if there is one: a built-in one
    /// is held from then on as the person's change to it.
    pub fn change_exercise(&mut self, key: &str, change: impl FnOnce(&mut ExerciseDef)) {
        if !self.small() {
            self.exercises.update(key, change);
            return;
        }
        if let Some(mut e) = self.exercise(key).cloned() {
            change(&mut e);
            self.put_exercise(e);
        }
    }

    /// `e` in place of the one of its key; a built-in one as the app has it
    /// isn't held at all.
    pub fn put_exercise(&mut self, e: ExerciseDef) {
        let as_shipped = e.builtin && catalogue::exercise(&e.key) == Some(&e);
        self.exercises.edit(|list| {
            let at = list.iter().position(|held| held.key == e.key);
            match at {
                Some(i) if as_shipped => {
                    list.remove(i);
                }
                Some(i) => list[i] = e,
                None if as_shipped => {}
                None => list.push(e),
            }
        });
    }

    /// The changes that make this programme's exercises `now`'s.
    pub fn exercise_changes_to(&self, now: &Program) -> Vec<ExerciseChange> {
        let mut out = Vec::new();
        let edited = |was: &ExerciseDef, now: &ExerciseDef, create: bool| {
            ExerciseChange::Edited(pb::ExerciseEdited {
                exercise: now.key.clone(),
                builtin: now.builtin,
                create,
                changes_json: Value::Object(changes(was, now)).to_string(),
            })
        };
        for e in now.exercises.iter() {
            let blank;
            let (was, create) = match self.exercises.get(&e.key) {
                Some(was) if was.builtin == e.builtin => (was, false),
                _ if e.builtin => {
                    blank = builtin_or_named(&e.key);
                    (&blank, false)
                }
                _ => {
                    blank = ExerciseDef {
                        key: e.key.clone(),
                        ..super::unknown_exercise().clone()
                    };
                    (&blank, true)
                }
            };
            if was != e {
                out.push(edited(was, e, create));
            }
        }
        for e in self.exercises.iter() {
            if now.exercises.get(&e.key).is_some() {
                continue;
            }
            if e.builtin {
                let apps = builtin_or_named(&e.key);
                if *e != apps {
                    out.push(edited(e, &apps, false));
                }
            } else {
                out.push(ExerciseChange::Removed(e.key.clone()));
            }
        }
        out
    }
}
