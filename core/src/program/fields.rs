//! The fields a programme of the schema before small muscles may hold: those
//! every app let in reads (`programs/fields_before.txt`, a path a line:
//! `[]` each of a list, `{}` each of a map). What isn't there, an app from
//! before refuses, and with it every event it came with; so whatever was
//! added since is refused here first, by not being in the list.

use std::collections::HashSet;
use std::sync::OnceLock;

use serde_json::Value;

use super::{ExerciseDef, Held, Program, SCHEMA_BEFORE};

fn read_before() -> &'static HashSet<&'static str> {
    static FIELDS: OnceLock<HashSet<&'static str>> = OnceLock::new();
    let list = include_str!("../../programs/fields_before.txt");
    FIELDS.get_or_init(|| list.lines().collect())
}

/// Calls `newer` with each field in `value`, at `path` of a programme (`of`
/// in the list's words), that apps from before don't read, and leaves out
/// those it answers false for.
fn each_newer(value: &mut Value, path: &str, of: &str, newer: &mut dyn FnMut(String) -> bool) {
    match value {
        Value::Array(list) => {
            let of = format!("{of}[]");
            for (n, one) in list.iter_mut().enumerate() {
                each_newer(one, &format!("{path}[{n}]"), &of, newer);
            }
        }
        Value::Object(map) => {
            let any = format!("{of}{{}}");
            let any = read_before().contains(any.as_str()).then_some(any);
            map.retain(|field, value| {
                let under = |at: &str| match at {
                    "" => field.clone(),
                    at => format!("{at}.{field}"),
                };
                let (path, of) = (under(path), any.clone().unwrap_or_else(|| under(of)));
                if !read_before().contains(of.as_str()) {
                    return newer(path);
                }
                each_newer(value, &path, &of, newer);
                true
            });
        }
        _ => {}
    }
}

fn newer_in(mut value: Value, of: &str) -> Vec<String> {
    let mut out = Vec::new();
    each_newer(&mut value, of, of, &mut |path| {
        out.push(path);
        true
    });
    out
}

/// The fields of a programme's document that apps from before don't read,
/// for one of the schema before; none for one of small muscles.
pub(super) fn newer_fields(doc: &Value) -> Vec<String> {
    if doc["schema"] != SCHEMA_BEFORE {
        return Vec::new();
    }
    newer_in(doc.clone(), "")
}

/// A programme's document with every field written, those at their default
/// too: what edits are made to, and parts read from.
pub fn whole(program: &Program) -> Value {
    let mut doc =
        crate::with_defaults(|| serde_json::to_value(program)).expect("a program serialises");
    if !program.small() {
        each_newer(&mut doc, "", "", &mut |_| false);
    }
    doc
}

/// Whether an exercise says something apps from before don't read.
pub fn exercise_is_newer(e: &ExerciseDef) -> bool {
    let doc = serde_json::to_value(e).unwrap_or_default();
    !newer_in(doc, "exercises[]").is_empty()
}

impl Program {
    /// Whether an app from before small muscles can't read it: it is of
    /// their schema, or holds a field added since.
    pub fn is_newer(&self) -> bool {
        self.small() || !newer_fields(&serde_json::to_value(self).unwrap_or_default()).is_empty()
    }

    /// One of the schema before without what small muscles brought, if it
    /// says any of it: a build between took that, and a workout from such a
    /// programme can't be recorded. None is taken any more ([`newer_fields`]).
    pub(crate) fn as_before(&self) -> Option<Program> {
        let newer = |e: &ExerciseDef| e.builtin || !e.trains.is_empty() || e.held != Held::Usual;
        let usual = &Program::builtin_before().recovery;
        let recovery = &self.recovery;
        if self.small()
            || !self.exercises.iter().any(newer)
                && recovery.hours.is_empty()
                && recovery.min_sets == usual.min_sets
        {
            return None;
        }
        let mut out = self.clone();
        out.recovery.hours.clear();
        out.recovery.min_sets = usual.min_sets;
        out.exercises.edit(|list| {
            for e in list.iter_mut().filter(|e| newer(e)) {
                e.builtin = false;
                e.held = Held::Usual;
                e.trains.clear();
                if e.weights.is_empty() {
                    let apps = Program::builtin_before();
                    let apps = apps.exercises.get(&e.key);
                    e.weights = apps.map(|apps| apps.weights.clone()).unwrap_or_default();
                }
            }
        });
        Some(out)
    }
}
