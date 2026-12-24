//! One of `edit_workout`'s changes read: which kind it is, every field it
//! gives known and of its type, and what it asks of a lift or a set. A field
//! a kind doesn't take is refused, never ignored.

use super::*;
use schlift_core::pb::{LiftAsk, Measure, SetAsk, SetStyle};

/// What a set may be told; see the guide's Changing it as they go.
const SET: &[&str] = &[
    "weight_lb",
    "reps",
    "seconds",
    "metres",
    "amrap",
    "rest_seconds",
    "every_seconds",
    "rep_seconds",
    "style",
];

/// Each kind of change, named by its key, and the fields it takes beside
/// (`SET`: those of a set, too).
const KINDS: &[(&str, &[&str], bool)] = &[
    ("add", &["sets", "before", "keep"], true),
    ("remove", &["keep"], false),
    ("swap", &["with", "sets", "keep"], true),
    ("adjust", &["sets", "keep"], true),
    ("order", &["keep"], false),
    ("set", &["skipped", "cancel", "tempo", "keep"], true),
    ("rest", &["rest_seconds", "keep"], false),
    ("rest_now", &[], false),
    ("group", &["rest_seconds", "between_seconds", "keep"], false),
    ("ungroup", &["keep"], false),
    ("skip_warmups", &["keep"], false),
    (
        "log_set",
        &["weight_lb", "reps", "seconds", "metres"],
        false,
    ),
    (
        "fix_set",
        &["weight_lb", "reps", "seconds", "metres"],
        false,
    ),
    ("undo_set", &[], false),
    ("note", &["note_set", "note_id"], false),
    ("end", &["rating"], false),
    ("start_set", &[], false),
    ("answer", &["reps_left", "went", "jump_lb"], false),
    ("discard", &[], false),
];

/// One change, its kind known and its fields checked.
#[derive(Clone, Copy)]
pub(super) struct Asked<'a> {
    pub kind: &'static str,
    json: &'a Value,
}

type Read<T> = Result<T, String>;

/// The kind of change `c` is, when it is one.
pub(super) fn kind_of(c: &Value) -> Option<&'static str> {
    let mut named = KINDS.iter().filter(|(k, _, _)| c.get(*k).is_some());
    match (named.next(), named.next()) {
        (Some((k, _, _)), None) => Some(k),
        _ => None,
    }
}

impl<'a> Asked<'a> {
    pub fn read(json: &'a Value, set_options: bool) -> Read<Self> {
        let Some(fields) = json.as_object() else {
            return Err("each change is an object".into());
        };
        let Some(kind) = kind_of(json) else {
            let kinds: Vec<&str> = KINDS.iter().map(|(k, _, _)| *k).collect();
            return Err(format!("each change is one of {}", kinds.join(", ")));
        };
        let (_, own, set) = KINDS
            .iter()
            .find(|(k, _, _)| *k == kind)
            .expect("the kind is one of them");
        if set_options && fields.contains_key("tempo") {
            return Err("`tempo` is gone: use `rep_seconds`, a rep every so many seconds".into());
        }
        let takes = |f: &str| f == kind || own.contains(&f) || (*set && SET.contains(&f));
        if let Some(odd) = fields.keys().find(|f| !takes(f)) {
            let mut all: Vec<&str> = own.to_vec();
            if *set {
                all.extend(SET);
            }
            return Err(format!(
                "`{kind}` doesn't take `{odd}`: it takes {}",
                if all.is_empty() {
                    "nothing else".to_string()
                } else {
                    all.join(", ")
                }
            ));
        }
        Ok(Self { kind, json })
    }

    pub fn has(&self, field: &str) -> bool {
        self.json.get(field).is_some()
    }

    pub fn number(&self, field: &str) -> Read<Option<f64>> {
        number(self.json, field)
    }

    pub fn int(&self, field: &str) -> Read<Option<i32>> {
        int(self.json, field)
    }

    pub fn flag(&self, field: &str) -> Read<Option<bool>> {
        flag(self.json, field)
    }

    /// A string, "" when it isn't given.
    pub fn text(&self, field: &str) -> Read<&'a str> {
        match self.json.get(field) {
            None => Ok(""),
            Some(Value::String(s)) => Ok(s.trim()),
            Some(_) => Err(format!("`{field}` is a string")),
        }
    }

    /// The kind's own: a lift's key, a set.
    pub fn named(&self) -> Read<String> {
        match self.text(self.kind)? {
            "" => Err(format!("`{}` names one", self.kind)),
            s => Ok(s.to_string()),
        }
    }

    /// The kind's own: a list of lifts' keys (or one).
    pub fn lifts(&self) -> Read<Vec<String>> {
        match self.json.get(self.kind) {
            Some(Value::String(s)) if !s.trim().is_empty() => Ok(vec![s.trim().to_string()]),
            Some(Value::Array(a)) if !a.is_empty() && a.iter().all(Value::is_string) => Ok(a
                .iter()
                .filter_map(Value::as_str)
                .map(|s| s.trim().to_string())
                .collect()),
            _ => Err(format!("`{}` lists exercise keys", self.kind)),
        }
    }

    /// What it asks of `exercise`, which counts `measure`; `now`: whether
    /// any of its sets counts something else today.
    pub fn lift(&self, exercise: &str, measure: Measure, mixed: bool) -> Read<LiftAsk> {
        let mut ask = LiftAsk {
            exercise: exercise.to_string(),
            all: Some(set_ask(self.json, measure, mixed)?),
            ..Default::default()
        };
        match self.json.get("sets") {
            None => {}
            Some(Value::Array(each)) => {
                if each.is_empty() {
                    return Err("`sets` is how many, or a list of each set".into());
                }
                for (i, one) in each.iter().enumerate() {
                    let Some(fields) = one.as_object() else {
                        return Err(format!("`sets`[{i}] is an object, like {{\"reps\": 5}}"));
                    };
                    if let Some(odd) = fields.keys().find(|f| !SET.contains(&f.as_str())) {
                        return Err(format!(
                            "`sets`[{i}] doesn't take `{odd}`: it takes {}",
                            SET.join(", ")
                        ));
                    }
                    let own = set_ask(one, measure, mixed || self.other_measure(measure))
                        .map_err(|e| format!("`sets`[{i}]: {e}"))?;
                    ask.each.push(own);
                }
            }
            Some(_) => ask.sets = int(self.json, "sets")?,
        }
        Ok(ask)
    }

    fn other_measure(&self, measure: Measure) -> bool {
        ["reps", "seconds", "metres"]
            .iter()
            .any(|f| self.has(f) && measure_of(f) != measure)
    }

    /// What it asks of one set, which counts `measure` in its lift and
    /// `now` today.
    pub fn set(&self, measure: Measure, now: Measure) -> Read<SetAsk> {
        set_ask(self.json, measure, now != measure)
    }

    /// The reps, seconds or metres done of a set that counts `measure`; its
    /// number may be given as `reps` whatever it counts.
    pub fn count(&self, measure: Measure) -> Read<Option<i32>> {
        let Some((given, n, high)) = counted(self.json)? else {
            return Ok(None);
        };
        if high != 0 {
            return Err("what was done is one number, not a range".into());
        }
        if given != Measure::Unspecified && given != measure {
            let (counts, field) = match measure {
                Measure::Seconds => ("seconds", "seconds"),
                Measure::Metres => ("metres", "metres"),
                Measure::Unspecified => ("reps", "reps"),
            };
            return Err(format!("that set counts {counts}: give `{field}`"));
        }
        Ok(Some(n))
    }
}

fn measure_of(field: &str) -> Measure {
    match field {
        "seconds" => Measure::Seconds,
        "metres" => Measure::Metres,
        _ => Measure::Unspecified,
    }
}

fn number(c: &Value, field: &str) -> Read<Option<f64>> {
    match c.get(field) {
        None => Ok(None),
        Some(v) => v
            .as_f64()
            .map(Some)
            .ok_or_else(|| format!("`{field}` is a number")),
    }
}

fn int(c: &Value, field: &str) -> Read<Option<i32>> {
    match number(c, field)? {
        None => Ok(None),
        Some(n) if n.fract() == 0.0 && n.abs() < 1e6 => Ok(Some(n as i32)),
        Some(_) => Err(format!("`{field}` is a whole number")),
    }
}

fn flag(c: &Value, field: &str) -> Read<Option<bool>> {
    match c.get(field) {
        None => Ok(None),
        Some(Value::Bool(b)) => Ok(Some(*b)),
        Some(_) => Err(format!("`{field}` is true or false")),
    }
}

/// Which of reps, seconds and metres is given, how many, and the top of a
/// range (0: none).
fn counted(c: &Value) -> Read<Option<(Measure, i32, i32)>> {
    let given: Vec<&str> = ["reps", "seconds", "metres"]
        .into_iter()
        .filter(|f| c.get(*f).is_some())
        .collect();
    let field = match given.as_slice() {
        [] => return Ok(None),
        [one] => *one,
        many => {
            return Err(format!(
                "a set counts one thing: {} were both given",
                many.join(" and ")
            ))
        }
    };
    let (low, high) = match &c[field] {
        Value::Array(range) => match range.as_slice() {
            [low, high] => {
                let whole = |v: &Value| v.as_i64().and_then(|n| i32::try_from(n).ok());
                match (whole(low), whole(high)) {
                    (Some(low), Some(high)) => (low, high),
                    _ => return Err(format!("`{field}` is a number, or a range like [8, 12]")),
                }
            }
            _ => return Err(format!("`{field}` is a number, or a range like [8, 12]")),
        },
        _ => (int(c, field)?.unwrap_or_default(), 0),
    };
    Ok(Some((measure_of(field), low, high)))
}

/// `mixed`: a set of the lift counts something else than `measure` now, so
/// what this one counts is said even when it is the lift's own.
fn set_ask(c: &Value, measure: Measure, mixed: bool) -> Read<SetAsk> {
    let off = |field: &str| c.get(field).is_some_and(Value::is_null);
    let counted = counted(c)?;
    let style = match c.get("style") {
        None => None,
        Some(Value::Null) => Some(SetStyle::Unspecified),
        Some(v) => Some(match v.as_str() {
            Some("pulse") => SetStyle::Pulse,
            Some("one_and_quarter") => SetStyle::OneAndQuarter,
            _ => {
                return Err(
                    "`style` is \"pulse\", \"one_and_quarter\", or null for whole reps".into(),
                )
            }
        }),
    };
    Ok(SetAsk {
        weight: number(c, "weight_lb")?.map(|w| w as f32),
        reps: counted.map(|(_, n, _)| n),
        reps_high: counted.map_or(0, |(_, _, high)| high),
        measure: counted
            .filter(|(m, _, _)| mixed || *m != measure)
            .map(|(m, _, _)| m as i32),
        amrap: flag(c, "amrap")?,
        rest_seconds: int(c, "rest_seconds")?,
        every_seconds: if off("every_seconds") {
            Some(0)
        } else {
            int(c, "every_seconds")?
        },
        rep_ms: if off("rep_seconds") {
            Some(0)
        } else {
            number(c, "rep_seconds")?.map(|s| (s * 1000.0).round() as i32)
        },
        style: style.map(|s| s as i32),
    })
}
