//! Checking a program before it is set: its shape (every field there, no
//! field it doesn't have), every number in range, every name resolving,
//! every formula parsing and giving a sane answer on a spread of
//! histories. Each problem names where it is (`exercises[squat].settings.reps`).
//! A program with an error is refused; warnings are only said.

use std::collections::{BTreeMap, BTreeSet};

use serde_json::Value;

use super::*;

mod formulas;
mod lifts;
mod numbers;
mod paths;
mod workouts;

pub use paths::name_paths;

use formulas::check_progression;
use lifts::{
    check_defaults, check_exercise, check_exercises, check_lifts, check_muscles, check_pace,
    check_percent_of_max, check_settings,
};
use numbers::check_numbers;
use paths::{error_path, path_of};
use workouts::{check_phases, check_schemes, check_workouts, scheme_known};

#[derive(Clone, Debug, PartialEq)]
pub struct Problem {
    pub path: String,
    pub message: String,
    pub error: bool,
}

impl Problem {
    fn error(path: impl Into<String>, message: impl Into<String>) -> Self {
        Self {
            path: path.into(),
            message: message.into(),
            error: true,
        }
    }

    fn warning(path: impl Into<String>, message: impl Into<String>) -> Self {
        Self {
            path: path.into(),
            message: message.into(),
            error: false,
        }
    }
}

/// The most a program holds: past these it is not a program anyone
/// trains from, and folding it on every device would cost.
pub const MAX_EXERCISES: usize = 500;
/// The most exercises of the person's own, beside those they changed of the
/// app's (as many as it has).
pub const MAX_OWN_EXERCISES: usize = 500;
pub const MAX_WORKOUTS: usize = 100;
pub const MAX_PHASES: usize = 12;
pub const MAX_JSON_BYTES: usize = 512 * 1024;

/// [`validate`], for an account that counts by small muscles or doesn't: a
/// program of the new schema is no account's that doesn't, until every one
/// is, and the schema a wrong one is told to have is the account's own.
pub fn validate_for(json: &str, small: bool) -> (Option<Program>, Vec<Problem>) {
    let (program, mut problems) = validate(json);
    let own = if small { SCHEMA } else { SCHEMA_BEFORE };
    for problem in problems.iter_mut().filter(|p| p.path == "schema") {
        problem.message = format!("must be {own:?}");
    }
    problems.extend(program.as_ref().and_then(|p| schema_too_new(p, small)));
    (program, problems)
}

/// What is wrong with setting `program` for an account that counts by small
/// muscles or doesn't: an app from before them can't read one of theirs, nor
/// anything that comes with it.
pub fn not_yet_small(program: &Program, small: bool) -> Vec<Problem> {
    if let Some(problem) = schema_too_new(program, small) {
        return vec![problem];
    }
    let doc = serde_json::to_value(program).unwrap_or_default();
    let mut problems: Vec<Problem> = super::fields::newer_fields(&doc)
        .into_iter()
        .map(newer_field)
        .collect();
    name_paths(program, &mut problems);
    problems
}

fn schema_too_new(program: &Program, small: bool) -> Option<Problem> {
    let refused = program.schema == SCHEMA && !small && !small_muscles();
    refused.then(|| Problem::error("schema", format!("must be {SCHEMA_BEFORE:?}")))
}

fn newer_field(path: String) -> Problem {
    Problem::error(path, "not a field of a program")
}

/// A draft as JSON: parsed, then checked. The program comes back when it
/// parsed, whatever else is wrong with it.
pub fn validate(json: &str) -> (Option<Program>, Vec<Problem>) {
    if json.len() > MAX_JSON_BYTES {
        return (
            None,
            vec![Problem::error(
                "",
                format!("over {} KB", MAX_JSON_BYTES / 1024),
            )],
        );
    }
    let value: Value = match serde_json::from_str(json) {
        Ok(v) => v,
        Err(e) => return (None, vec![Problem::error("", format!("not JSON: {e}"))]),
    };
    // Keys the program doesn't have: a typo, or a field from another
    // schema, which would otherwise be dropped silently.
    let mut problems = Vec::new();
    let mut not_a_field = |at: serde_ignored::Path| {
        problems.push(Problem::error(path_of(&at), "not a field of a program"));
    };
    let newer = super::fields::newer_fields(&value);
    let unknown = serde_ignored::Deserializer::new(value.clone(), &mut not_a_field);
    let mut program: Program = match serde_path_to_error::deserialize(unknown) {
        Ok(p) => p,
        Err(e) => {
            let path = error_path(&value, e.path());
            return (None, vec![Problem::error(path, in_words(&e.into_inner()))]);
        }
    };
    problems.extend(newer.into_iter().map(newer_field));
    name_paths(&program, &mut problems);
    if program.small() {
        // Said, but as the app has it: nothing of it is changed.
        let as_shipped = |e: &ExerciseDef| catalogue::exercise(&e.key) == Some(e);
        let list = &mut program.exercises;
        list.edit(|list| list.retain(|e| !as_shipped(e)));
    }
    problems.extend(check(&program));
    name_paths(&program, &mut problems);
    (Some(program), problems)
}

struct Checker {
    out: Vec<Problem>,
    /// Folding what was recorded: a newer app may have named an exercise, a
    /// muscle or a settings value this version doesn't have, and it is kept.
    folding: bool,
}

impl Checker {
    fn err(&mut self, path: impl Into<String>, message: impl Into<String>) {
        self.out.push(Problem::error(path, message));
    }

    /// Something named that isn't there.
    fn missing(&mut self, path: impl Into<String>, message: impl Into<String>) {
        if self.folding {
            self.warn(path, message);
        } else {
            self.err(path, message);
        }
    }

    fn warn(&mut self, path: impl Into<String>, message: impl Into<String>) {
        self.out.push(Problem::warning(path, message));
    }

    fn int(&mut self, path: &str, v: i64, lo: i64, hi: i64) {
        if !(lo..=hi).contains(&v) {
            self.err(path, format!("{v} is outside {lo}..={hi}"));
        }
    }

    fn num(&mut self, path: &str, v: f32, lo: f32, hi: f32) {
        if !v.is_finite() || v < lo || v > hi {
            self.err(path, format!("{v} is outside {lo}..={hi}"));
        }
    }

    /// Over `lo` (not equal), at most `hi`.
    fn above(&mut self, path: &str, v: f32, lo: f32, hi: f32) {
        if !v.is_finite() || v <= lo || v > hi {
            self.err(path, format!("{v} must be over {lo} and at most {hi}"));
        }
    }
}

/// Two workouts of [after] sharing a name ([`same_name`]) that didn't in
/// [before]: what a new write may not do. Not a [check]: accounts from
/// before the rule may hold such a pair, and their stored edits fold as
/// they always have.
pub fn names_doubled(before: &Program, after: &Program) -> Vec<Problem> {
    let doubled = |p: &Program| {
        let mut seen = BTreeSet::new();
        p.workouts
            .iter()
            .map(|w| name_key(&w.name))
            .filter(|n| !seen.insert(n.clone()))
            .collect::<BTreeSet<_>>()
    };
    let was = doubled(before);
    after
        .workouts
        .iter()
        .filter(|w| {
            let n = name_key(&w.name);
            !was.contains(&n)
                && after
                    .workouts
                    .iter()
                    .filter(|o| name_key(&o.name) == n)
                    .count()
                    > 1
        })
        .map(|w| {
            Problem::error(
                format!("workouts[{}].name", w.id),
                format!(
                    "{:?} is another workout's name: each has its own",
                    w.name.trim()
                ),
            )
        })
        .collect()
}

/// A workout's name as names are told apart: trimmed, case aside.
pub fn name_key(name: &str) -> String {
    name.trim().to_lowercase()
}

/// Two workouts' names are the same ([`name_key`]).
pub fn same_name(a: &str, b: &str) -> bool {
    name_key(a) == name_key(b)
}

/// Why something didn't read, without this code's own names for things.
pub(super) fn in_words(error: &serde_json::Error) -> String {
    let said = error.to_string();
    let Some((before, after)) = said.split_once("struct ") else {
        return said;
    };
    let name = after.split(|c: char| !c.is_alphanumeric()).next();
    format!("{before}an object{}", &after[name.map_or(0, str::len)..])
}

/// Every check on a parsed program, paths by name ([`name_paths`]).
pub fn check(p: &Program) -> Vec<Problem> {
    let mut out = check_positions(p, false);
    name_paths(p, &mut out);
    out
}

/// [`check`], for a program an event leaves: of the new schema, one naming
/// what only a newer app has is no error, and is kept until this one has it
/// too. What is written is checked whole before it is recorded.
pub fn check_folded(p: &Program) -> Vec<Problem> {
    let mut out = check_positions(p, p.small());
    name_paths(p, &mut out);
    out
}

/// Whether `e` can be one of `p`'s exercises, by the same rules.
pub(super) fn exercise_folds(p: &Program, e: &ExerciseDef) -> bool {
    let mut c = Checker {
        out: Vec::new(),
        folding: true,
    };
    check_exercise(p, e, "", &mut c);
    // Its scheme may come after it, with the programme; without one it's
    // laid out straight.
    let later = |problem: &Problem| problem.path.ends_with("settings.scheme");
    !c.out.iter().any(|problem| problem.error && !later(problem))
}

fn check_positions(p: &Program, folding: bool) -> Vec<Problem> {
    let mut c = Checker {
        out: Vec::new(),
        folding,
    };
    if ![SCHEMA, SCHEMA_BEFORE].contains(&p.schema.as_str()) {
        c.err("schema", format!("must be {SCHEMA:?}"));
    }
    if p.name.trim().is_empty() {
        c.warn("name", "a program with a name is easier to tell apart");
    }
    check_defaults(p, &mut c);
    check_muscles(p, &mut c);
    check_schemes(p, &mut c);
    check_exercises(p, &mut c);
    check_workouts(p, &mut c);
    check_phases(p, &mut c);
    check_percent_of_max(p, &mut c);
    check_numbers(p, &mut c);
    c.out
}

/// A key or a name: lowercase letters, digits and underscores, starting
/// with a letter, at most 48.
pub fn valid_key(key: &str) -> bool {
    let mut chars = key.chars();
    chars.next().is_some_and(|c| c.is_ascii_lowercase())
        && chars.all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '_')
        && key.len() <= 48
}

/// The checks that need the account: a program may not drop an exercise
/// the account has done, set by hand or starts from. `used` is every
/// exercise the account names. (Ids aren't changed in place: an edit
/// refuses it; a workout or phase taken away and another added is that.)
pub fn validate_for_account(p: &Program, used: &BTreeSet<String>) -> Vec<Problem> {
    let mut out = Vec::new();
    for key in used {
        if !p.knows(key) {
            out.push(Problem::error(
                "exercises",
                format!(
                    "{key:?} has history in this account, so it must stay (rename it, or leave it out of the workouts)"
                ),
            ));
        }
    }
    out
}
