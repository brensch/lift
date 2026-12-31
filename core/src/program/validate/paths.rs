//! Where a problem is, in words: the path of what serde stopped at, and
//! paths by key and name rather than position.

use super::*;

/// Exercises and workouts named in a path by key and id, not position:
/// `exercises[jefferson_squat].settings`, `workouts[upper_a].exercises`, the
/// paths an assistant's edits use, so a problem points at the edit that
/// fixes it. A position stays where the key or id is missing, malformed or
/// used twice, since then it is the only way to say which one.
pub fn name_paths(p: &Program, problems: &mut [Problem]) {
    let names = |list: &str| -> Vec<Option<String>> {
        let all: Vec<&str> = match list {
            "exercises" => p.exercises.iter().map(|e| e.key.as_str()).collect(),
            "phases" => p.phases.iter().map(|ph| ph.id.as_str()).collect(),
            _ => p.workouts.iter().map(|w| w.id.as_str()).collect(),
        };
        all.iter()
            .map(|n| {
                (is_path_name(n) && all.iter().filter(|m| *m == n).count() == 1)
                    .then(|| n.to_string())
            })
            .collect()
    };
    let muscles: Vec<Option<String>> = p
        .muscles
        .iter()
        .map(|m| {
            (is_path_name(&m.key) && p.muscles.iter().filter(|o| o.key == m.key).count() == 1)
                .then(|| m.key.clone())
        })
        .collect();
    let lists = [
        ("exercises", names("exercises")),
        ("workouts", names("workouts")),
        ("phases", names("phases")),
        ("muscle_groups", muscles.clone()),
        ("muscles", muscles),
    ];
    for problem in problems.iter_mut() {
        for (list, named) in &lists {
            let Some(rest) = problem
                .path
                .strip_prefix(list)
                .and_then(|r| r.strip_prefix('['))
            else {
                continue;
            };
            let Some((index, tail)) = rest.split_once(']') else {
                continue;
            };
            if let Some(Some(name)) = index.parse::<usize>().ok().and_then(|i| named.get(i)) {
                problem.path = format!("{list}[{name}]{tail}");
            }
        }
    }
}

/// A key or id that can stand in a path: no brackets, dots or spaces, and
/// not all digits (which would read as a position).
pub fn is_path_name(name: &str) -> bool {
    !name.is_empty()
        && !name.chars().all(|c| c.is_ascii_digit())
        && !name
            .chars()
            .any(|c| matches!(c, '[' | ']' | '.') || c.is_whitespace())
}

/// A path as serde_ignored gives it, as the problems write one:
/// `defaults.reps`, `exercises[3].name`.
pub(super) fn path_of(at: &serde_ignored::Path) -> String {
    use serde_ignored::Path;
    match at {
        Path::Root => String::new(),
        Path::Seq { parent, index } => format!("{}[{index}]", path_of(parent)),
        Path::Map { parent, key } => join(&path_of(parent), key),
        Path::Some { parent }
        | Path::NewtypeStruct { parent }
        | Path::NewtypeVariant { parent } => path_of(parent),
    }
}

/// Where a value that didn't read is, as an edit names it: a list's item
/// by its key or id when it has one, else its position.
pub(super) fn error_path(value: &Value, at: &serde_path_to_error::Path) -> String {
    use serde_path_to_error::Segment;
    let mut out = String::new();
    let mut here = Some(value);
    for seg in at.iter() {
        match seg {
            Segment::Map { key } => {
                out = join(&out, key);
                here = here.and_then(|v| v.get(key));
            }
            Segment::Seq { index } => {
                let item = here.and_then(|v| v.get(*index));
                let name = item
                    .and_then(|i| i.get("key").or_else(|| i.get("id")))
                    .and_then(Value::as_str)
                    .filter(|n| is_path_name(n));
                match name {
                    Some(n) => out.push_str(&format!("[{n}]")),
                    None => out.push_str(&format!("[{index}]")),
                }
                here = item;
            }
            Segment::Enum { .. } | Segment::Unknown => {}
        }
    }
    out
}

fn join(path: &str, key: &str) -> String {
    if path.is_empty() {
        key.to_string()
    } else {
        format!("{path}.{key}")
    }
}
