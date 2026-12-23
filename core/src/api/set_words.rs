//! Sets in a few words: "5 × 5, 4 s a rep", "30 s".

use super::*;
use crate::pb::{Measure, SetStyle};
use crate::program::{Resolved, Role, Scheme, StepCount, Style};

/// What a set counts and how many: "8 reps", "30 s", "40 m"; `open`: at
/// least.
pub(super) fn count_words(n: i32, measure: i32, open: bool) -> String {
    let plus = if open { "+" } else { "" };
    match Measure::try_from(measure) {
        Ok(Measure::Seconds) => format!("{n}{plus} s"),
        Ok(Measure::Metres) => format!("{n}{plus} m"),
        _ => format!("{n}{plus} rep{}", if n == 1 && !open { "" } else { "s" }),
    }
}

/// "5 × 5", "3 × 30 s", "1 × 10+".
pub(super) fn sets_words(sets: i32, n: &str, measure: i32) -> String {
    let unit = match Measure::try_from(measure) {
        Ok(Measure::Seconds) => " s",
        Ok(Measure::Metres) => " m",
        _ => "",
    };
    format!("{sets} × {n}{unit}")
}

pub(super) fn pace_words(rep_ms: i32) -> String {
    if rep_ms <= 0 {
        return "no pace".into();
    }
    let seconds = f64::from(rep_ms) / 1000.0;
    format!("{seconds} s a rep")
}

pub(super) fn every_words(seconds: i32) -> String {
    if seconds <= 0 {
        "rest between sets".into()
    } else {
        format!("a set every {seconds} s")
    }
}

pub(super) fn style_words(style: i32) -> &'static str {
    match SetStyle::try_from(style) {
        Ok(SetStyle::Pulse) => "pulses",
        Ok(SetStyle::OneAndQuarter) => "1¼ reps",
        _ => "whole reps",
    }
}

/// How a lift is done, by its settings: "3 × 5, 1 × 5+, 4 s a rep, rest
/// 180 s".
pub(super) fn settings_words(program: &Program, exercise: &str, s: &Resolved) -> Vec<String> {
    let measure = program.exercise_or_unknown(exercise).measure.to_proto() as i32;
    let reps = if s.rep_high > s.rep_low {
        format!("{}–{}", s.rep_low, s.rep_high)
    } else {
        s.rep_low.to_string()
    };
    let mut words = match program.scheme(&s.scheme) {
        Some(scheme) if s.scheme != crate::program::STRAIGHT => {
            scheme_words(scheme, s.sets, &reps, measure)
        }
        _ => vec![sets_words(s.sets, &reps, measure)],
    };
    if s.rep_ms > 0 {
        words.push(pace_words(s.rep_ms));
    }
    words
}

fn scheme_words(scheme: &Scheme, sets: i32, reps: &str, measure: i32) -> Vec<String> {
    let numbered: i32 = scheme
        .steps
        .iter()
        .filter(|s| s.role.is_main())
        .map(|s| match &s.count {
            StepCount::Sets(n) => *n,
            StepCount::Word(_) => 0,
        })
        .sum();
    scheme
        .steps
        .iter()
        .filter_map(|step| {
            let count = match &step.count {
                StepCount::Sets(n) => *n,
                StepCount::Word(_) => sets - numbered,
            };
            if count <= 0 {
                return None;
            }
            let measure = step.measure.map_or(measure, |m| m.to_proto() as i32);
            let mut n = step
                .reps
                .map_or_else(|| reps.to_string(), |r| r.to_string());
            if step.role == Role::Amrap {
                n.push('+');
            }
            let mut said = sets_words(count, &n, measure);
            match step.role {
                Role::Drop => said.push_str(" drops"),
                Role::Mini => said.push_str(" minis"),
                _ => {}
            }
            if step.fraction != 1.0 {
                said.push_str(&format!(" at {}%", (step.fraction * 100.0).round()));
            }
            match step.style {
                Some(Style::Pulse) => said.push_str(" pulses"),
                Some(Style::OneAndQuarter) => said.push_str(" of 1¼ reps"),
                None => {}
            }
            if let Some(every) = step.every_seconds {
                said.push_str(&format!(", {}", every_words(every)));
            }
            if let Some(pace) = step.rep_seconds.filter(|p| *p > 0.0) {
                said.push_str(&format!(", {pace} s a rep"));
            }
            Some(said)
        })
        .collect()
}
