//! JSON, written by hand: stable key order, rounded numbers; and the names
//! the page shows.

use super::*;

// ── JSON, written by hand: stable key order, rounded numbers ──

pub(super) enum J {
    Null,
    Bool(bool),
    Int(i64),
    Num(f64),
    Str(String),
    Arr(Vec<J>),
    Obj(Vec<(&'static str, J)>),
}

pub(super) fn num(x: f32) -> J {
    J::Num((x as f64 * 10.0).round() / 10.0)
}

pub(super) fn s(x: impl Into<String>) -> J {
    J::Str(x.into())
}

impl J {
    fn flat(&self) -> bool {
        match self {
            J::Arr(v) => v.iter().all(J::scalar),
            J::Obj(v) => v.iter().all(|(_, j)| j.scalar()),
            _ => true,
        }
    }

    fn scalar(&self) -> bool {
        !matches!(self, J::Arr(_) | J::Obj(_))
    }

    pub(super) fn write(&self, out: &mut String, indent: usize) {
        match self {
            J::Null => out.push_str("null"),
            J::Bool(b) => out.push_str(if *b { "true" } else { "false" }),
            J::Int(i) => out.push_str(&i.to_string()),
            J::Num(x) => {
                let x = if *x == 0.0 { 0.0 } else { *x };
                out.push_str(&format!("{x}"));
            }
            J::Str(text) => {
                out.push('"');
                for c in text.chars() {
                    match c {
                        '"' => out.push_str("\\\""),
                        '\\' => out.push_str("\\\\"),
                        '\n' => out.push_str("\\n"),
                        c => out.push(c),
                    }
                }
                out.push('"');
            }
            J::Arr(v) if v.is_empty() => out.push_str("[]"),
            J::Obj(v) if v.is_empty() => out.push_str("{}"),
            J::Arr(v) => self.write_items(out, indent, '[', ']', v.iter().map(|j| (None, j))),
            J::Obj(v) => {
                self.write_items(out, indent, '{', '}', v.iter().map(|(k, j)| (Some(*k), j)))
            }
        }
    }

    fn write_items<'a>(
        &self,
        out: &mut String,
        indent: usize,
        open: char,
        close: char,
        items: impl Iterator<Item = (Option<&'a str>, &'a J)>,
    ) {
        let flat = self.flat();
        out.push(open);
        for (n, (key, value)) in items.enumerate() {
            if n > 0 {
                out.push(',');
                if flat {
                    out.push(' ');
                }
            }
            if !flat {
                out.push('\n');
                out.push_str(&"  ".repeat(indent + 1));
            }
            if let Some(key) = key {
                J::Str(key.to_string()).write(out, 0);
                out.push_str(": ");
            }
            value.write(out, indent + 1);
        }
        if !flat {
            out.push('\n');
            out.push_str(&"  ".repeat(indent));
        }
        out.push(close);
    }
}

// ── Running a scenario ──

/// The lift as the snapshot names it: its key in capitals.
pub(super) fn name(ex: &str) -> String {
    ex.to_uppercase()
}

pub(super) fn reason_kind(kind: i32) -> PlanReasonKind {
    PlanReasonKind::try_from(kind).unwrap_or(PlanReasonKind::Unspecified)
}

pub(super) fn reason_name(kind: i32) -> String {
    let k = reason_kind(kind);
    k.as_str_name()
        .strip_prefix("PLAN_REASON_KIND_")
        .unwrap_or(k.as_str_name())
        .to_string()
}

/// A rung's answer, as the explorer prints it; empty when unanswered.
pub(super) fn reps_left_name(reps_left: i32) -> &'static str {
    match RepsLeft::try_from(reps_left).unwrap_or(RepsLeft::Unspecified) {
        RepsLeft::ZeroToOne => "0–1",
        RepsLeft::TwoToFour => "2–4",
        RepsLeft::FivePlus => "5+",
        RepsLeft::JustRight => "just right",
        RepsLeft::Unspecified => "",
    }
}

/// Human name for an exercise, derived from its key — e.g.
/// `incline_bench_press` → `Incline Bench Press`. A few common lifts get
/// their colloquial short forms.
pub(super) fn exercise_display_name(exercise: &str) -> String {
    match exercise {
        "overhead_press" => "OHP".to_string(),
        "romanian_deadlift" => "RDL".to_string(),
        "bulgarian_split_squat" => "BSS".to_string(),
        other => prettify_exercise_name(&other.to_uppercase()),
    }
}

fn prettify_exercise_name(str_name: &str) -> String {
    let trimmed = str_name.strip_prefix("EXERCISE_").unwrap_or(str_name);
    if trimmed.is_empty() {
        return "Unknown".to_string();
    }
    trimmed
        .split('_')
        .map(|word| {
            let mut chars = word.chars();
            match chars.next() {
                Some(first) => {
                    first.to_uppercase().collect::<String>() + &chars.as_str().to_lowercase()
                }
                None => String::new(),
            }
        })
        .collect::<Vec<_>>()
        .join(" ")
}

pub(super) fn cause_name(cause: i32) -> String {
    let c = WeightChangeCause::try_from(cause).unwrap_or(WeightChangeCause::Unspecified);
    c.as_str_name()
        .strip_prefix("WEIGHT_CHANGE_CAUSE_")
        .unwrap_or(c.as_str_name())
        .to_string()
}

pub(super) fn date(t: i64) -> String {
    // Civil date from days since the epoch (Howard Hinnant's algorithm).
    let z = t.div_euclid(DAY) + 719_468;
    let era = z.div_euclid(146_097);
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = if mp < 10 { mp + 3 } else { mp - 9 };
    let y = yoe + era * 400 + i64::from(m <= 2);
    format!("{y:04}-{m:02}-{d:02}")
}
