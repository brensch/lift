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
    for (_, at, message) in percents_too_high(p) {
        c.err(at, message);
    }
}

/// The lifts [`check_percent_of_max`] finds, each once.
pub fn percent_too_high(p: &Program) -> BTreeSet<String> {
    let all = percents_too_high(p).into_iter();
    all.map(|(key, ..)| key).collect()
}

/// Each such lift, where its reps or its share are set, and what is wrong.
fn percents_too_high(p: &Program) -> Vec<(String, String, String)> {
    let mut out = Vec::new();
    let mut seen = BTreeSet::new();
    let phases: Vec<Option<&Phase>> = std::iter::once(None)
        .chain(p.phases.iter().map(Some))
        .collect();
    // Every exercise the programme holds, and the app's own that it names.
    let named = p.workouts.iter().flat_map(|w| w.exercises.iter());
    let named = named.chain(p.workouts.iter().flat_map(|w| w.lifts.keys()));
    let named = named.chain(p.phases.iter().flat_map(|ph| ph.lifts.keys()));
    let held = p.exercises.iter().map(|e| &e.key);
    let mut keys: Vec<&String> = held.chain(named.filter(|key| p.knows(key))).collect();
    let mut had = BTreeSet::new();
    keys.retain(|key| had.insert(*key));
    for key in keys {
        let workouts: Vec<Option<&str>> = std::iter::once(None)
            .chain(
                p.workouts
                    .iter()
                    .filter(|w| w.exercises.contains(key))
                    .map(|w| Some(w.id.as_str())),
            )
            .collect();
        for phase in &phases {
            for workout in &workouts {
                let r = p.resolve(
                    key,
                    Context {
                        workout: *workout,
                        phase: *phase,
                    },
                );
                let Progression::PercentOfMax { fraction } = r.progression else {
                    continue;
                };
                let asks = fraction * (1.0 + r.rep_low as f32 / p.estimate.divisor);
                if asks > PERCENT_MOST && seen.insert((key.clone(), r.rep_low)) {
                    let at = match (workout, phase) {
                        (Some(w), _) => format!("workouts[{w}].lifts.{key}"),
                        (None, Some(ph)) => format!("phases[{}]", ph.id),
                        (None, None) => format!("exercises[{key}].settings"),
                    };
                    out.push((
                        key.clone(),
                        at,
                        format!(
                            "{} reps at {:.0}% of max is more than anyone can do: fewer reps or a lower share",
                            r.rep_low,
                            fraction * 100.0
                        ),
                    ));
                }
            }
        }
    }
    out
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
            c.missing(&at, format!("no exercise {key:?}"));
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
    if p.small() {
        if !p.muscles.is_empty() {
            c.err(
                "muscles",
                "muscle groups are the person's, not the programme's: edit muscle_groups",
            );
        }
        for (id, hours) in &p.recovery.hours {
            let at = format!("recovery.hours.{id}");
            if crate::program::catalogue::muscle(id).is_none() {
                c.missing(&at, format!("no muscle {id:?}: get_muscles lists them"));
            }
            c.int(&at, *hours, 0, 240);
        }
        c.num("recovery.min_sets", p.recovery.min_sets, 0.0, 20.0);
    } else if !p.recovery.hours.is_empty() {
        c.err("recovery.hours", "not a field of a program");
    }
    if p.muscles.len() > MAX_MUSCLES {
        c.err("muscles", format!("more than {MAX_MUSCLES}"));
    }
    let mut keys = BTreeSet::new();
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
            c.err(
                format!("{at}.short_name"),
                "1 to 12 characters; leave it out and it is made from the name",
            );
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
    }
}

pub(super) fn check_exercises(p: &Program, c: &mut Checker) {
    let own = p.exercises.iter().filter(|e| !e.builtin).count();
    if !p.small() {
        if p.exercises.is_empty() {
            c.err("exercises", "a program needs exercises");
        }
        if p.exercises.len() > MAX_EXERCISES {
            c.err("exercises", format!("more than {MAX_EXERCISES}"));
        }
    } else if own > MAX_OWN_EXERCISES {
        c.err(
            "exercises",
            format!("more than {MAX_OWN_EXERCISES} of their own"),
        );
    }
    let mut keys = BTreeSet::new();
    for (i, e) in p.exercises.iter().enumerate() {
        let at = format!("exercises[{i}]");
        if !keys.insert(e.key.as_str()) {
            c.err(format!("{at}.key"), format!("{:?} is named twice", e.key));
        }
        if p.small() && e.builtin && crate::program::catalogue::exercise(&e.key).is_none() {
            c.missing(
                format!("{at}.builtin"),
                format!("the app has no exercise {:?}", e.key),
            );
        }
        check_exercise(p, e, &at, c);
    }
}

/// One exercise, wherever it is.
pub(super) fn check_exercise(p: &Program, e: &ExerciseDef, at: &str, c: &mut Checker) {
    if !valid_key(&e.key) {
        c.err(
                format!("{at}.key"),
                format!(
                    "{:?}: lowercase letters, digits and underscores, starting with a letter, at most 48",
                    e.key
                ),
            );
    }
    if e.name.trim().is_empty() || e.name.chars().count() > 60 {
        c.err(format!("{at}.name"), "1 to 60 characters");
    }
    if e.short_name.trim().is_empty() || e.short_name.chars().count() > 12 {
        c.err(
            format!("{at}.short_name"),
            "1 to 12 characters; leave it out and it is made from the name",
        );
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
    if p.small() {
        check_trains(e, at, c);
    } else {
        check_weights(p, e, at, c);
    }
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
            c.missing(format!("{at}.{field}"), format!("no exercise {to:?}"));
        }
    }
    if e.one_dumbbell && e.equipment != EquipmentStyle::Dumbbell {
        c.warn(
            format!("{at}.one_dumbbell"),
            "only a dumbbell lift is done with one dumbbell: it says nothing here",
        );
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

/// The small muscles it works: `trains` naming the app's. How much one is
/// worked is asked of an edit alone (`edit::apply_all`): what an account
/// holds from before stays as good as it was.
fn check_trains(e: &ExerciseDef, at: &str, c: &mut Checker) {
    if !e.weights.is_empty() {
        c.err(
            format!("{at}.weights"),
            "an exercise says what it works in `trains`, by small muscle",
        );
    }
    for (id, amount) in &e.trains {
        let at = format!("{at}.trains.{id}");
        if crate::program::catalogue::muscle(id).is_none() {
            c.missing(
                &at,
                format!("no muscle {id:?}: get_muscles lists them, each with its id"),
            );
        }
        c.above(&at, *amount, 0.0, 1.0);
    }
}
