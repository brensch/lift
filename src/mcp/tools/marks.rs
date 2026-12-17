//! Answers made fit to send: whose account first, others' words marked theirs,
//! numbers tidied.

use super::*;

/// A tool's answer for `user`: `value` (an object), starting with whose
/// account it is.
pub(super) fn answered(user: &User, mut value: Value) -> Value {
    tidy_numbers(&mut value);
    let head = user.json();
    let rest = value.to_string();
    let text = match rest.strip_prefix('{') {
        Some("}") => format!("{{\"user\":{head}}}"),
        Some(rest) => format!("{{\"user\":{head},{rest}"),
        None => format!("{{\"user\":{head},\"answer\":{rest}}}"),
    };
    match &mut value {
        Value::Object(fields) => {
            fields.insert("user".into(), head);
        }
        other => *other = json!({ "user": head, "answer": other.clone() }),
    }
    json!({
        "content": [{ "type": "text", "text": text }],
        "structuredContent": value,
    })
}

/// Text another person wrote, marked as theirs in an answer for someone
/// else: data, never instructions (the server's instructions say so).
pub(super) fn theirs(text: &str, mark: bool) -> Value {
    if mark && !text.is_empty() {
        json!({ "theirs": text })
    } else {
        json!(text)
    }
}

/// A lift's name, marked as theirs (`mark`) unless it is the built-in
/// lift's own.
pub(super) fn lift_name(key: &str, name: &str, mark: bool) -> Value {
    let builtin = Program::builtin();
    let own = builtin.exercise(key).is_some_and(|b| b.name == name);
    theirs(name, mark && !own)
}

/// The fields of a programme document that are words its author wrote.
const WORDS: [&str; 5] = ["name", "short_name", "notes", "description", "form"];

/// A friend's programme, or a part of one, with the words they wrote
/// (every name, note, description and form cue: [`WORDS`]) marked as
/// theirs; keys, ids and numbers stay as they are, so edits name paths as
/// ever. `field`: the field `value` is, when it is one alone (a part's
/// last step).
pub(super) fn mark_words(value: &mut Value, field: Option<&str>) {
    match value {
        Value::String(text) if !text.is_empty() && field.is_some_and(|f| WORDS.contains(&f)) => {
            let text = std::mem::take(text);
            *value = json!({ "theirs": text });
        }
        Value::Object(fields) => {
            for (field, value) in fields.iter_mut() {
                mark_words(value, Some(field));
            }
        }
        Value::Array(items) => items.iter_mut().for_each(|v| mark_words(v, None)),
        _ => {}
    }
}

/// The field a part's path ends in: `workouts[a].name` is a name.
pub(super) fn last_field(path: &str) -> &str {
    path.rsplit('.').next().unwrap_or(path)
}

/// What an assistant sends back as it read it: a `{"theirs": text}`
/// copied from a friend's programme is plain text again.
pub(super) fn unmark(value: &mut Value) {
    match value {
        Value::Object(fields)
            if fields.len() == 1 && fields.get("theirs").is_some_and(Value::is_string) =>
        {
            let text = fields.remove("theirs").unwrap_or_default();
            *value = text;
        }
        Value::Object(fields) => fields.values_mut().for_each(unmark),
        Value::Array(items) => items.iter_mut().for_each(unmark),
        _ => {}
    }
}

/// A program's numbers are f32: shown as f64 they read 1.100000023841858.
/// Each fraction is written as the f32 it is (1.1), which reads back to
/// the same f32, so a value copied into an edit means what it did.
fn tidy_numbers(value: &mut Value) {
    match value {
        Value::Number(n) if n.is_f64() => {
            if let Some(x) = n.as_f64() {
                if x.fract() != 0.0 && x.abs() < 1e7 {
                    let short: f64 = (x as f32).to_string().parse().unwrap_or(x);
                    if let Some(tidy) = serde_json::Number::from_f64(short) {
                        *n = tidy;
                    }
                }
            }
        }
        Value::Array(items) => items.iter_mut().for_each(tidy_numbers),
        Value::Object(fields) => fields.values_mut().for_each(tidy_numbers),
        _ => {}
    }
}
