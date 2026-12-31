//! What a programme change does to each of its workouts from now on, in the
//! words its card shows: a lift's sets, pace or rest there, lifts added,
//! taken out, reordered or grouped.

use super::change_lines::weight_text;
use super::set_words::settings_words;
use super::*;
use crate::pb::WorkoutLines;
use crate::program::{Context, Progression, Resolved};
use crate::weight_units::AppWeightUnit;

/// Each workout in both programmes that changes, and how.
pub(super) fn in_workouts(
    before: &Program,
    after: &Program,
    unit: AppWeightUnit,
) -> Vec<WorkoutLines> {
    let workouts = after.workouts.iter().filter_map(|now| {
        let was = before.workout(&now.id).filter(|was| *was != now)?;
        let mut lines = lines(before, after, was, now, unit);
        if was.name != now.name {
            lines.insert(0, format!("Name: {}", now.name));
        }
        (!lines.is_empty()).then(|| WorkoutLines {
            name: now.name.clone(),
            lines,
        })
    });
    workouts.chain(in_phases(before, after, unit)).collect()
}

/// What the workouts' own lines leave out, each lift by name: the sets of
/// one in no workout, and any lift's cues and muscles.
pub(super) fn elsewhere(before: &Program, after: &Program, unit: AppWeightUnit) -> Vec<String> {
    if before.small() {
        return settings_elsewhere(before, after, unit);
    }
    let trained = |key: &String| {
        let mut workouts = after.workouts.iter().chain(&before.workouts);
        workouts.any(|w| w.exercises.contains(key))
    };
    after
        .exercises
        .iter()
        .filter_map(|e| {
            let was = before.exercise(&e.key).filter(|was| *was != e)?;
            let trained = trained(&e.key);
            let mut words = changed_words(
                (before, &before.resolve(&e.key, Context::default())),
                (after, &after.resolve(&e.key, Context::default())),
                &e.key,
                unit,
            );
            if trained || was.settings == e.settings {
                words.clear();
            }
            if was.name != e.name {
                words.insert(0, format!("was {}", was.name));
            }
            if was.form != e.form || was.description != e.description || was.tempo != e.tempo {
                words.push("its form cues".into());
            }
            if was.weights != e.weights {
                words.push("its muscles".into());
            }
            if words.is_empty() && !trained {
                words.push("details changed".into());
            }
            (!words.is_empty()).then(|| format!("{}: {}", e.name, words.join(", ")))
        })
        .collect()
}

/// The same of a programme whose exercises are changed one by one: the
/// settings of those in no workout. What else of an exercise changes is a
/// step of its own (`View::exercise_steps`).
fn settings_elsewhere(before: &Program, after: &Program, unit: AppWeightUnit) -> Vec<String> {
    let in_one = |key: &String| {
        let mut workouts = after.workouts.iter().chain(&before.workouts);
        workouts.any(|w| w.exercises.contains(key))
    };
    let mut keys: Vec<&String> = before
        .exercises
        .iter()
        .chain(&after.exercises)
        .map(|e| &e.key)
        .filter(|key| !in_one(key))
        .collect();
    keys.sort();
    keys.dedup();
    keys.into_iter()
        .filter_map(|key| {
            let (was, now) = (before.exercise(key)?, after.exercise(key)?);
            if was.settings == now.settings {
                return None;
            }
            let words = changed_words(
                (before, &before.resolve(key, Context::default())),
                (after, &after.resolve(key, Context::default())),
                key,
                unit,
            );
            (!words.is_empty()).then(|| format!("{}: {}", now.name, words.join(", ")))
        })
        .collect()
}

/// What each phase changes of its lifts, which is in every workout done
/// while it runs.
fn in_phases<'a>(
    before: &'a Program,
    after: &'a Program,
    unit: AppWeightUnit,
) -> impl Iterator<Item = WorkoutLines> + 'a {
    after.phases.iter().filter_map(move |now| {
        let was = before.phase(&now.id)?;
        let lifts = after.all_exercises().into_iter().filter(|e| {
            was.lifts.get(&e.key) != now.lifts.get(&e.key) && before.exercise(&e.key).is_some()
        });
        let lines: Vec<String> = lifts
            .filter_map(|e| {
                let during = |phase| Context {
                    workout: None,
                    phase: Some(phase),
                };
                let changed = changed_words(
                    (before, &before.resolve(&e.key, during(was))),
                    (after, &after.resolve(&e.key, during(now))),
                    &e.key,
                    unit,
                );
                (!changed.is_empty()).then(|| format!("{}: {}", e.name, changed.join(", ")))
            })
            .collect();
        (!lines.is_empty()).then(|| WorkoutLines {
            name: format!("every {} workout", now.name),
            lines,
        })
    })
}

fn lines(
    before: &Program,
    after: &Program,
    was: &WorkoutDef,
    now: &WorkoutDef,
    unit: AppWeightUnit,
) -> Vec<String> {
    let name = |key: &str| after.exercise_or_unknown(key).name.clone();
    let names =
        |keys: &[String], with: &str| keys.iter().map(|k| name(k)).collect::<Vec<_>>().join(with);
    let mut lines = Vec::new();
    for lift in &now.exercises {
        let settings = after.resolve(lift, at(now));
        if !was.exercises.contains(lift) {
            let words = settings_words(after, lift, &settings).join(", ");
            let how = match in_place_of(was, now, lift) {
                Some(gone) => format!("In place of {}", name(gone)),
                None => "Added".into(),
            };
            lines.push(format!("{}: {how}, {words}", name(lift)));
            continue;
        }
        if was.lifts.get(lift) == now.lifts.get(lift) && was.settings == now.settings {
            continue;
        }
        let changed = changed_words(
            (before, &before.resolve(lift, at(was))),
            (after, &settings),
            lift,
            unit,
        );
        if !changed.is_empty() {
            lines.push(format!("{}: {}", name(lift), changed.join(", ")));
        }
    }
    let replaced: Vec<&String> = now
        .exercises
        .iter()
        .filter_map(|l| in_place_of(was, now, l))
        .collect();
    let gone = was
        .exercises
        .iter()
        .filter(|l| !now.exercises.contains(l) && !replaced.contains(l));
    lines.extend(gone.map(|l| format!("{}: Removed", name(l))));
    let kept = |of: &WorkoutDef, other: &WorkoutDef| -> Vec<String> {
        let both = of.exercises.iter().filter(|l| other.exercises.contains(l));
        both.cloned().collect()
    };
    if kept(was, now) != kept(now, was) {
        lines.push(format!("Order: {}", names(&now.exercises, ", ")));
    }
    for group in now.groups.iter().filter(|g| !was.groups.contains(g)) {
        let kind = if group.exercises.len() > 2 {
            "Circuit"
        } else {
            "Superset"
        };
        lines.push(format!("{kind}: {}", names(&group.exercises, " + ")));
    }
    let grouped =
        |of: &WorkoutDef, lift: &String| of.groups.iter().any(|g| g.exercises.contains(lift));
    let parted: Vec<String> = now
        .exercises
        .iter()
        .filter(|l| grouped(was, l) && !grouped(now, l))
        .cloned()
        .collect();
    if !parted.is_empty() {
        lines.push(format!("Ungroup: {}", names(&parted, ", ")));
    }
    lines
}

/// The lift `new` took the place of: gone, from after the same one.
fn in_place_of<'a>(was: &'a WorkoutDef, now: &WorkoutDef, new: &String) -> Option<&'a String> {
    let before = |all: &[String], lift: &String| {
        let at = all.iter().position(|l| l == lift)?;
        Some(at.checked_sub(1).map(|i| all[i].clone()))
    };
    if was.exercises.contains(new) {
        return None;
    }
    let place = before(&now.exercises, new)?;
    was.exercises.iter().find(|gone| {
        !now.exercises.contains(gone) && before(&was.exercises, gone) == Some(place.clone())
    })
}

fn at(workout: &WorkoutDef) -> Context<'_> {
    Context {
        workout: Some(&workout.id),
        phase: None,
    }
}

/// What differs between two ways of doing a lift, as the second has it.
fn changed_words(
    (before, was): (&Program, &Resolved),
    (after, now): (&Program, &Resolved),
    lift: &str,
    unit: AppWeightUnit,
) -> Vec<String> {
    let mut words = settings_words(after, lift, now);
    if words == settings_words(before, lift, was) {
        words.clear();
    } else if was.rep_ms > 0 && now.rep_ms == 0 {
        words.push("no pace".into());
    }
    if was.rest_seconds != now.rest_seconds {
        words.push(format!("rest {} s", now.rest_seconds));
    }
    if was.warmups != now.warmups {
        words.push(
            if now.warmups {
                "warm-ups"
            } else {
                "no warm-ups"
            }
            .into(),
        );
    }
    if was.progression != now.progression {
        words.push(match &now.progression {
            Progression::Fixed { weight_lb } if *weight_lb > 0.0 => {
                format!("stays at {}", weight_text(*weight_lb, unit))
            }
            Progression::Fixed { .. } => "stays as it is".into(),
            _ => "its progression".into(),
        });
    }
    if was.hint != now.hint {
        words.push("its hint".into());
    }
    words
}
