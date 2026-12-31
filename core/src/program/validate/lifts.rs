//! The program's muscles and lifts: the settings every lift takes, at each
//! level they are set, and what each lift trains.

use super::*;

/// The settings every lift starts from: each as any level's.
pub(super) fn check_defaults(p: &Program, c: &mut Checker) {
    let d = &p.defaults;
    let as_settings = Settings {
        sets: Some(d.sets),
        reps: Some(d.reps),
        rest_seconds: Some(d.rest_seconds),
        warmups: Some(d.warmups),
        progression: Some(d.progression.clone()),
        scheme: Some(d.scheme.clone()),
        answers: Some(d.answers),
        hint: Some(d.hint.clone()),
        rep_seconds: Some(d.rep_seconds),
    };
    check_settings(p, "defaults", &as_settings, c);
    c.int("deload.weeks", p.deload.weeks.into(), 1, 4);
    c.above("deload.scale", p.deload.scale, 0.0, 1.0);
    if p.deload.scale >= 1.0 {
        c.err("deload.scale", "under 1: a deload is lighter");
    }
}

/// One level's settings: numbers in range, a scheme the program has, a
/// sound progression.
pub(super) fn check_settings(p: &Program, at: &str, s: &Settings, c: &mut Checker) {
    if let Some(sets) = s.sets {
        c.int(&format!("{at}.sets"), sets.into(), 1, 20);
    }
    if let Some(reps) = s.reps {
        c.int(&format!("{at}.reps"), reps.low().into(), 1, 100);
        c.int(&format!("{at}.reps"), reps.high().into(), 1, 100);
        if reps.high() < reps.low() {
            c.err(
                format!("{at}.reps"),
                "the top of the range is under the bottom",
            );
        }
    }
    if let Some(rest) = s.rest_seconds {
        c.int(&format!("{at}.rest_seconds"), rest.into(), 0, 1800);
    }
    if let Some(pace) = s.rep_seconds {
        check_pace(&format!("{at}.rep_seconds"), pace, c);
    }
    if let Some(name) = &s.scheme {
        if !scheme_known(p, name) {
            c.err(format!("{at}.scheme"), format!("no scheme {name:?}"));
        }
    }
    if let Some(steps) = s.answers.and_then(Answers::steps) {
        for (name, n) in [
            ("easy", steps.easy),
            ("perfect", steps.perfect),
            ("hard", steps.hard),
        ] {
            c.int(&format!("{at}.answers.{name}"), n.into(), -5, 10);
        }
    }
    if s.hint
        .as_ref()
        .is_some_and(|h| h.chars().count() > MAX_HINT)
    {
        c.err(
            format!("{at}.hint"),
            format!("at most {MAX_HINT} characters"),
        );
    }
    if let Some(rule) = &s.progression {
        check_progression(&format!("{at}.progression"), rule, c);
    }
}

/// A pace: none (0), or 1 to 30 seconds a rep, by halves.
pub(super) fn check_pace(at: &str, seconds: f32, c: &mut Checker) {
    if seconds == 0.0 {
        return;
    }
    c.num(at, seconds, 1.0, 30.0);
    if (seconds * 2.0).fract() != 0.0 {
        c.err(at, "whole or half seconds");
    }
}

/// A lift on a percent of its max does reps someone can do at it: by the
/// program's estimate, no more than a little past a true max (90% of max
/// is about 3 reps, not 10). Checked as each lift resolves in each workout
/// and each phase, since the share and the reps may be set at two levels.
pub(super) fn check_percent_of_max(p: &Program, c: &mut Checker) {
    let mut seen = BTreeSet::new();
    let phases: Vec<Option<&Phase>> = std::iter::once(None)
        .chain(p.phases.iter().map(Some))
        .collect();
    for e in &p.exercises {
        let workouts: Vec<Option<&str>> = std::iter::once(None)
            .chain(
                p.workouts
                    .iter()
                    .filter(|w| w.exercises.contains(&e.key))
                    .map(|w| Some(w.id.as_str())),
            )
            .collect();
        for phase in &phases {
            for workout in &workouts {
                let r = p.resolve(
                    &e.key,
                    Context {
                        workout: *workout,
                        phase: *phase,
                    },
                );
                let Progression::PercentOfMax { fraction } = r.progression else {
                    continue;
                };
                let asks = fraction * (1.0 + r.rep_low as f32 / p.estimate.divisor);
                if asks > PERCENT_MOST && seen.insert((e.key.clone(), r.rep_low)) {
                    let at = match (workout, phase) {
                        (Some(w), _) => format!("workouts[{w}].lifts.{}", e.key),
                        (None, Some(ph)) => format!("phases[{}]", ph.id),
                        (None, None) => format!("exercises[{}].settings", e.key),
                    };
                    c.err(
                        at,
                        format!(
                            "{} reps at {:.0}% of max is more than anyone can do: fewer reps or a lower share",
                            r.rep_low,
                            fraction * 100.0
                        ),
                    );
                }
            }
        }
    }
}

/// How far past a true max percent-of-max work may ask (by the estimate):
/// a little, since estimates are rough.
const PERCENT_MOST: f32 = 1.05;

/// Settings for named lifts: each a lift the program has.
pub(super) fn check_lifts(
    p: &Program,
    at: &str,
    lifts: &BTreeMap<String, Settings>,
    c: &mut Checker,
) {
    for (key, settings) in lifts {
        let at = format!("{at}.{key}");
        if !p.knows(key) {
            c.err(&at, format!("no exercise {key:?}"));
        }
        if settings.is_empty() {
            c.warn(&at, "sets nothing: leave it out");
        }
        check_settings(p, &at, settings, c);
    }
}

/// The most muscles a program counts.
pub const MAX_MUSCLES: usize = 40;

pub(super) fn check_muscles(p: &Program, c: &mut Checker) {
    if p.muscles.len() > MAX_MUSCLES {
        c.err("muscles", format!("more than {MAX_MUSCLES}"));
    }
    let mut keys = BTreeSet::new();
    let mut ids = BTreeSet::new();
    for (i, m) in p.muscles.iter().enumerate() {
        let at = format!("muscles[{i}]");
        if !valid_key(&m.key) {
            c.err(
                format!("{at}.key"),
                format!(
                    "{:?}: lowercase letters, digits and underscores, starting with a letter, at most 48",
                    m.key
                ),
            );
        }
        if !keys.insert(m.key.as_str()) {
            c.err(format!("{at}.key"), format!("{:?} is named twice", m.key));
        }
        if m.name.trim().is_empty() || m.name.chars().count() > 40 {
            c.err(format!("{at}.name"), "1 to 40 characters");
        }
        if m.short_name.trim().is_empty() || m.short_name.chars().count() > 12 {
            c.err(format!("{at}.short_name"), "1 to 12 characters");
        }
        if let Some(hours) = m.recovery_hours {
            c.int(&format!("{at}.recovery_hours"), hours, 0, 240);
        }
        if let Some(band) = m.target {
            c.int(&format!("{at}.target.low"), band.low.into(), 0, 100);
            c.int(&format!("{at}.target.high"), band.high.into(), 0, 100);
            if band.high < band.low {
                c.err(format!("{at}.target.high"), "under low");
            }
        }
        check_parts(m, &at, c);
        if !m.id.is_empty() {
            if muscles::builtin_parts(&m.key).is_some() {
                c.err(
                    format!("{at}.id"),
                    "a built-in muscle group's key is its id",
                );
            } else if !valid_group_id(&m.id) {
                c.err(
                    format!("{at}.id"),
                    "1 to 64 lowercase letters, digits, dashes and underscores",
                );
            } else if !ids.insert(m.id.as_str()) {
                c.err(format!("{at}.id"), format!("{:?} is used twice", m.id));
            }
        }
    }
}

fn valid_group_id(id: &str) -> bool {
    id.len() <= 64
        && id
            .chars()
            .all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '-' || c == '_')
}

/// A group's parts: ones there are, each once, and a built-in group's its
/// own.
fn check_parts(m: &MuscleDef, at: &str, c: &mut Checker) {
    let builtin = muscles::builtin_parts(&m.key);
    if builtin.is_some_and(|parts| parts != m.parts) {
        c.err(
            format!("{at}.parts"),
            "a built-in muscle group's parts are fixed: make a group of your own with the parts you want",
        );
        return;
    }
    let mut seen = BTreeSet::new();
    for (i, part) in m.parts.iter().enumerate() {
        if !muscles::is_part(part) {
            c.err(format!("{at}.parts[{i}]"), format!("no part {part:?}"));
        } else if !seen.insert(part) {
            c.err(
                format!("{at}.parts[{i}]"),
                format!("{part:?} is named twice"),
            );
        }
    }
}

pub(super) fn check_exercises(p: &Program, c: &mut Checker) {
    if p.exercises.is_empty() {
        c.err("exercises", "a program needs exercises");
    }
    if p.exercises.len() > MAX_EXERCISES {
        c.err("exercises", format!("more than {MAX_EXERCISES}"));
    }
    let mut keys = BTreeSet::new();
    for (i, e) in p.exercises.iter().enumerate() {
        let at = format!("exercises[{i}]");
        if !valid_key(&e.key) {
            c.err(
                format!("{at}.key"),
                format!(
                    "{:?}: lowercase letters, digits and underscores, starting with a letter, at most 48",
                    e.key
                ),
            );
        }
        if !keys.insert(e.key.as_str()) {
            c.err(format!("{at}.key"), format!("{:?} is named twice", e.key));
        }
        if e.name.trim().is_empty() || e.name.chars().count() > 60 {
            c.err(format!("{at}.name"), "1 to 60 characters");
        }
        if e.short_name.trim().is_empty() || e.short_name.chars().count() > 12 {
            c.err(format!("{at}.short_name"), "1 to 12 characters");
        }
        if e.description.chars().count() > 500 {
            c.err(format!("{at}.description"), "at most 500 characters");
        }
        if e.also_called.len() > crate::import::MAX_ALSO_CALLED {
            c.err(
                format!("{at}.also_called"),
                format!("at most {}", crate::import::MAX_ALSO_CALLED),
            );
        }
        for (j, name) in e.also_called.iter().enumerate() {
            if name.trim().is_empty() || name.chars().count() > 60 {
                c.err(format!("{at}.also_called[{j}]"), "1 to 60 characters");
            }
        }
        if e.form.chars().count() > 500 {
            c.err(format!("{at}.form"), "at most 500 characters");
        }
        check_weights(p, e, &at, c);
        check_settings(p, &format!("{at}.settings"), &e.settings, c);
        if e.tempo.chars().count() > 20 {
            c.err(format!("{at}.tempo"), "at most 20 characters");
        }
        for (field, to) in [("easier", &e.easier), ("harder", &e.harder)] {
            if to.is_empty() {
                continue;
            }
            if *to == e.key {
                c.err(format!("{at}.{field}"), "the lift itself");
            } else if !p.knows(to) {
                c.err(format!("{at}.{field}"), format!("no exercise {to:?}"));
            }
        }
        if e.one_dumbbell && e.equipment != EquipmentStyle::Dumbbell {
            c.warn(
                format!("{at}.one_dumbbell"),
                "only a dumbbell lift is done with one dumbbell: it says nothing here",
            );
        }
    }
}

/// What a lift trains: `weights` naming the program's muscles, each at
/// most a whole set, at least one over nothing.
fn check_weights(p: &Program, e: &ExerciseDef, at: &str, c: &mut Checker) {
    let known = |key: &str| p.muscles.iter().any(|m| m.key == key);
    if e.weights.is_empty() {
        c.err(
            format!("{at}.weights"),
            "it trains at least one muscle: give weights, like {\"quads\": 1, \"glutes\": 0.5}",
        );
        return;
    }
    for (key, weight) in &e.weights {
        if !known(key) {
            c.err(
                format!("{at}.weights.{key}"),
                format!("no muscle {key:?} in `muscles`"),
            );
        }
        c.num(&format!("{at}.weights.{key}"), *weight, 0.0, 1.0);
    }
    if !e.weights.values().any(|w| *w > 0.0) {
        c.err(format!("{at}.weights"), "at least one muscle over 0");
    }
}
