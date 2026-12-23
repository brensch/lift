//! What a workout's working sets are called: "squat:3", the third not taken
//! out. The card, an assistant's history and its changes all use these.

use super::*;

/// The lift's working sets not taken out, in order.
fn working<'a>(record: &'a WorkoutRecord, exercise: &'a str) -> impl Iterator<Item = &'a str> {
    record
        .proposed_sets
        .iter()
        .filter(move |s| s.exercise == exercise && s.is_working() && !s.cancelled)
        .map(|s| s.id.as_str())
}

/// The place of the set `id` among its lift's working sets, from 1; None
/// for a warmup, a rung or one taken out.
pub(super) fn place(record: &WorkoutRecord, id: &str) -> Option<usize> {
    let set = record.proposed_sets.iter().find(|s| s.id == id)?;
    let at = working(record, &set.exercise).position(|s| s == id)?;
    Some(at + 1)
}

/// The set `id`'s name.
pub fn name_of_set(record: &WorkoutRecord, id: &str) -> Option<String> {
    let set = record.proposed_sets.iter().find(|s| s.id == id)?;
    Some(format!("{}:{}", set.exercise, place(record, id)?))
}

/// The planned set `name` calls: "squat:3", "squat:last", or its own id.
/// The error lists the ones there are.
pub fn set_named(record: &WorkoutRecord, name: &str) -> Result<String, CoreError> {
    if record.proposed_sets.iter().any(|s| s.id == name) {
        return Ok(name.to_string());
    }
    let refused = |why: String| Err(CoreError::InvalidArgument(why));
    let Some((lift, which)) = name.split_once(':') else {
        return refused(format!(
            "no set `{name}` in this workout: a set is `<lift>:<n>`, `<lift>:last` or \
             get_history's id"
        ));
    };
    let sets: Vec<&str> = working(record, lift).collect();
    let found = match which {
        "last" => sets.last(),
        n => n
            .parse::<usize>()
            .ok()
            .and_then(|n| n.checked_sub(1))
            .and_then(|i| sets.get(i)),
    };
    match found {
        Some(id) => Ok((*id).to_string()),
        None if sets.is_empty() => refused(format!("`{lift}` has no working sets in this workout")),
        None => refused(format!(
            "no set `{name}`: {lift} has {}",
            (1..=sets.len())
                .map(|n| format!("{lift}:{n}"))
                .collect::<Vec<_>>()
                .join(", ")
        )),
    }
}
