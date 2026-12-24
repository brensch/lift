//! What a run of changes to one workout comes to, in words: a lift changed
//! twice is said once, as it ends up, and one added then taken out again not
//! at all.

use super::change_lines::{layout_words, weight_text};
use super::set_words::{pace_words, sets_words};
use super::*;
use crate::pb::{PlannedSet, ProposedSet};
use crate::weight_units::AppWeightUnit;

/// One line of a change, and what it is about.
pub(super) struct Said {
    pub about: About,
    pub line: String,
    /// How a lift comes in: "Added", "In place of Squat"; "" for one there.
    pub place: String,
    /// Whether it asks for a rest: one a new lift merely comes with isn't
    /// said.
    pub rest: bool,
}

#[derive(Clone)]
pub(super) enum About {
    /// A lift's own sets; the lift it took the place of, if one.
    Lift(String, Option<String>),
    /// A lift's warmups: said beside its sets.
    Warmups(String),
    Removed(String),
    Order(Vec<String>),
    /// Lifts put in a superset, or taken out of one.
    Groups(Vec<String>),
    Other,
}

/// `said`, each lift's changes put together where there are several:
/// `before` is the workout before any of them, `after` as they leave it.
pub(super) fn together(
    said: Vec<Said>,
    before: &WorkoutRecord,
    after: &WorkoutRecord,
    lift: &dyn Fn(&str) -> String,
    unit: AppWeightUnit,
) -> Vec<String> {
    let (had, has) = (lifts(before), lifts(after));
    let gone = |key: &String| !has.contains(key);
    // A new superset's line has the rests in it.
    let in_new_group = |key: &String| {
        said.iter().any(|s| match &s.about {
            About::Groups(keys) => keys.contains(key) && grouped_now(after, keys, lift).is_some(),
            _ => false,
        })
    };
    let only_rests = |s: &Said| {
        let its = |key| s.line.starts_with(&format!("{}: Rest ", lift(key)));
        s.rest && matches!(&s.about, About::Lift(key, _) if its(key) && in_new_group(key))
    };
    let times = |key: &String| {
        let of_it = |s: &&Said| match &s.about {
            About::Lift(k, _) | About::Removed(k) => k == key,
            _ => false,
        };
        said.iter().filter(of_it).filter(|s| !only_rests(s)).count()
    };
    // Put in again in the course of these.
    let back = |key: &String| {
        said.iter().any(|s| match &s.about {
            About::Removed(k) => k == key,
            About::Lift(k, _) => k == key && s.place != "Added",
            _ => false,
        })
    };
    // In the place of one they never had: just added.
    let for_new =
        |about: &About| matches!(about, About::Lift(_, Some(from)) if !had.contains(from));
    let orders = said
        .iter()
        .filter(|s| matches!(s.about, About::Order(_)))
        .count();
    // Groups are read off the workout where one change to them could have
    // undone another.
    let regrouped = said
        .iter()
        .filter(|s| matches!(s.about, About::Groups(_)))
        .count();
    let stale = |s: &Said| matches!(&s.about, About::Groups(keys) if keys.iter().any(gone));
    let read_groups = regrouped > 1 || said.iter().any(stale);

    let mut lines = Vec::new();
    let mut told: Vec<String> = Vec::new();
    let (mut orders_seen, mut groups_said) = (0, false);
    for s in &said {
        match &s.about {
            _ if only_rests(s) => {}
            About::Lift(key, _) | About::Removed(key) if told.contains(key) => {}
            About::Lift(key, _) | About::Removed(key) if gone(key) => {
                told.push(key.clone());
                let replaced = said.iter().any(
                    |s| matches!(&s.about, About::Lift(to, Some(from)) if from == key && !gone(to)),
                );
                if had.contains(key) && !replaced {
                    lines.push(format!("{}: Removed", lift(key)));
                }
            }
            // Some done, and the rest of it taken out.
            About::Removed(key)
                if had.contains(key) && to_do(before, key) && !to_do(after, key) =>
            {
                told.push(key.clone());
                lines.push(format!("{}: Stops here, what's done stays", lift(key)));
            }
            // Laid out only once its weight is found: what it starts with is
            // a test, whatever sets were asked for.
            About::Lift(key, from) if !had.contains(key) && finding(after, key) => {
                told.push(key.clone());
                let place = match from {
                    Some(from) if !had.contains(from) || !gone(from) => "Added",
                    _ => s.place.as_str(),
                };
                let then = after.decision(key).map(|d| {
                    let sets = sets_words(d.sets, &d.reps.to_string(), d.measure);
                    let asked = s.rest && !in_new_group(key);
                    let rest = asked.then(|| format!(", rest {} s", d.rest_seconds));
                    format!(", then {sets}{}", rest.unwrap_or_default())
                });
                let then = then.unwrap_or_default();
                lines.push(format!(
                    "{}: {place}, finds your weight first{then}",
                    lift(key)
                ));
                // Its rest changed since, which its test has too.
                let rests = said.iter().filter(|other| {
                    let its = matches!(&other.about, About::Lift(k, _) if k == key);
                    let only_it = other.line.starts_with(&format!("{}: Rest ", lift(key)));
                    its && only_it && !in_new_group(key) && !std::ptr::eq(*other, s)
                });
                lines.extend(rests.map(|s| s.line.clone()));
            }
            // One there all along, taken out and put back to change it, still
            // to be tested.
            About::Lift(key, _) if had.contains(key) && finding(after, key) && back(key) => {
                told.push(key.clone());
                let of = |record: &WorkoutRecord| {
                    let d = record.decision(key)?;
                    Some((d.sets, d.reps, d.measure, d.rest_seconds))
                };
                let (was, now) = (of(before), of(after));
                let Some((sets, reps, measure, rest)) = now else {
                    continue;
                };
                let same = was.is_some_and(|(s, r, m, _)| (s, r, m) == (sets, reps, measure));
                let rest_asked = s.rest && !in_new_group(key);
                if !same || rest_asked {
                    let rest = rest_asked.then(|| format!(", rest {rest} s"));
                    lines.push(format!(
                        "{}: finds your weight first, then {}{}",
                        lift(key),
                        sets_words(sets, &reps.to_string(), measure),
                        rest.unwrap_or_default()
                    ));
                }
            }
            About::Lift(key, _) | About::Removed(key)
                if times(key) > 1 || for_new(&s.about) || !had.contains(key) || back(key) =>
            {
                told.push(key.clone());
                let new = !had.contains(key);
                let in_place_of = said.iter().find_map(|s| match &s.about {
                    About::Lift(to, Some(from)) if to == key => Some(from),
                    _ => None,
                });
                let how = match in_place_of {
                    Some(from) if new && had.contains(from) && gone(from) => {
                        vec![format!("In place of {}", lift(from))]
                    }
                    None if new && !s.place.is_empty() => vec![s.place.clone()],
                    _ if new => vec!["Added".to_string()],
                    _ => Vec::new(),
                };
                let rest = said.iter().any(|s| {
                    s.rest
                        && !in_new_group(key)
                        && matches!(&s.about, About::Lift(k, _) if k == key)
                });
                match sets_now(before, after, key, rest, unit) {
                    Some((words, from)) => {
                        let all: Vec<String> = how.into_iter().chain(words).collect();
                        if !all.is_empty() {
                            lines.push(format!("{}: {}{from}", lift(key), all.join(", ")));
                        }
                    }
                    // Its sets aren't laid out yet: each as it was asked.
                    None => lines.extend(
                        said.iter()
                            .filter(|s| matches!(&s.about, About::Lift(k, _) if k == key))
                            .map(|s| s.line.clone()),
                    ),
                }
            }
            About::Lift(key, _) => {
                told.push(key.clone());
                lines.push(s.line.clone());
            }
            About::Warmups(key) if gone(key) => {}
            About::Order(keys) => {
                orders_seen += 1;
                if orders_seen == orders {
                    lines.push(if keys.iter().any(gone) {
                        let names: Vec<String> = has.iter().map(|k| lift(k)).collect();
                        format!("Order: {}", names.join(", "))
                    } else {
                        s.line.clone()
                    });
                }
            }
            About::Groups(_) if read_groups => {
                if !groups_said {
                    groups_said = true;
                    lines.extend(group_lines(before, after, lift));
                }
            }
            About::Groups(keys) => {
                lines.push(grouped_now(after, keys, lift).unwrap_or_else(|| s.line.clone()))
            }
            _ => lines.push(s.line.clone()),
        }
    }
    // Taken out for one that is itself gone again.
    let missing = had.iter().filter(|k| gone(k) && !told.contains(k));
    for key in missing {
        let replaced = said
            .iter()
            .any(|s| matches!(&s.about, About::Lift(to, Some(from)) if from == key && !gone(to)));
        if !replaced {
            lines.push(format!("{}: Removed", lift(key)));
        }
    }
    lines
}

/// Whether a lift has sets left to do, its warmups aside.
fn to_do(record: &WorkoutRecord, key: &str) -> bool {
    let done = crate::history::done_set_ids(&record.completed_sets);
    let its = |s: &&ProposedSet| s.exercise == key && !s.warmup && !s.cancelled;
    let mut sets = record.proposed_sets.iter().filter(its);
    sets.any(|s| !done.contains(s.id.as_str()))
}

/// Whether a lift is still to find its weight in `record`.
pub(super) fn finding(record: &WorkoutRecord, key: &str) -> bool {
    let its = |s: &&ProposedSet| s.exercise == key && !s.cancelled;
    let mut sets = record.proposed_sets.iter().filter(its);
    sets.any(|s| s.calibration)
        && !record
            .proposed_sets
            .iter()
            .filter(its)
            .any(|s| s.is_working())
}

/// The lifts in a workout, in order.
fn lifts(record: &WorkoutRecord) -> Vec<String> {
    let mut lifts: Vec<String> = Vec::new();
    for s in record.proposed_sets.iter().filter(|s| !s.cancelled) {
        if !lifts.contains(&s.exercise) {
            lifts.push(s.exercise.clone());
        }
    }
    lifts
}

/// A lift's sets still to do as `after` has them, saying what `before`
/// didn't; and which set that is from, when some are done. None while they
/// aren't laid out.
fn sets_now(
    before: &WorkoutRecord,
    after: &WorkoutRecord,
    key: &str,
    rest_asked: bool,
    unit: AppWeightUnit,
) -> Option<(Vec<String>, String)> {
    let done = crate::history::done_set_ids(&after.completed_sets);
    let all = |record: &WorkoutRecord| -> Vec<ProposedSet> {
        let of_it = |s: &&ProposedSet| s.exercise == key && s.is_working() && !s.cancelled;
        record.proposed_sets.iter().filter(of_it).cloned().collect()
    };
    let to_do = |sets: &[ProposedSet]| -> Vec<ProposedSet> {
        let left = sets.iter().filter(|s| !done.contains(s.id.as_str()));
        left.cloned().collect()
    };
    let whole = all(after);
    let (was, now) = (to_do(&all(before)), to_do(&whole));
    if now.is_empty() {
        return None;
    }
    let mut words = Vec::new();
    let weights = one_of(&now, |s| s.target_weight);
    let had = one_of(&was, |s| s.target_weight);
    if let Some(w) = weights.filter(|w| *w > 0.0 && had != Some(*w)) {
        words.push(match had.filter(|w| *w > 0.0) {
            Some(had) => {
                let had = weight_text(had, unit);
                let had = had.split(' ').next().unwrap_or(&had).to_string();
                format!("{had} → {}", weight_text(w, unit))
            }
            None => weight_text(w, unit),
        });
    }
    // Said of each set only where they aren't all the same.
    let pace = one_of(&now, |s| s.rep_ms);
    let rest = one_of(&now, |s| s.rest_seconds);
    let planned = |sets: &[ProposedSet]| -> Vec<PlannedSet> {
        sets.iter()
            .map(|s| PlannedSet {
                fraction: 0.0,
                on_miss: None,
                reps: s.target_reps,
                measure: Some(s.measure),
                role: s.role,
                style: s.style,
                every_seconds: s.every_seconds,
                weight: if weights.is_some() {
                    0.0
                } else {
                    s.target_weight
                },
                rep_ms: pace.is_none().then_some(s.rep_ms),
                rest_seconds: if rest.is_some() { 0 } else { s.rest_seconds },
            })
            .collect()
    };
    if planned(&was) != planned(&now) {
        words.extend(layout_words(&planned(&now), 0, &|lb| weight_text(lb, unit)));
    }
    let had_pace = one_of(&was, |s| s.rep_ms).unwrap_or_default();
    if let Some(ms) = pace.filter(|ms| *ms != had_pace) {
        words.push(pace_words(ms));
    }
    let had_rest = one_of(&was, |s| s.rest_seconds);
    if let Some(rest) = rest.filter(|r| rest_asked && had_rest != Some(*r)) {
        words.push(format!("rest {rest} s"));
    }
    // Some done already: how many there are in all, not how many are left.
    if whole.len() > now.len() {
        if let Some((reps, measure)) = one_of(&now, |s| (s.target_reps.to_string(), s.measure)) {
            let left = sets_words(now.len() as i32, &reps, measure);
            for word in words.iter_mut().filter(|w| **w == left) {
                let all = sets_words(whole.len() as i32, &reps, measure);
                *word = format!("{all} in all");
            }
        }
    }
    let from = match whole.len() - now.len() {
        0 => String::new(),
        _ if words.is_empty() => String::new(),
        n => format!(" from set {}", n + 1),
    };
    Some((words, from))
}

/// What every set has the same of, if they do.
fn one_of<T: PartialEq>(sets: &[ProposedSet], of: impl Fn(&ProposedSet) -> T) -> Option<T> {
    let first = of(sets.first()?);
    sets.iter().all(|s| of(s) == first).then_some(first)
}

/// A superset as it is now, with the rests in it: from one lift to the next,
/// and after a round. None where these lifts aren't one.
fn grouped_now(
    record: &WorkoutRecord,
    keys: &[String],
    lift: &dyn Fn(&str) -> String,
) -> Option<String> {
    let done = crate::history::done_set_ids(&record.completed_sets);
    // Its superset, and its rest where all its sets have the same: a lift
    // still finding its weight rests as its sets will.
    let of = |key: &String| -> Option<(String, Option<i32>)> {
        let sets = record.proposed_sets.iter();
        let its = sets.filter(|s| s.exercise == *key && !s.warmup && !s.cancelled);
        let its = its.filter(|s| !done.contains(s.id.as_str()));
        let left: Vec<ProposedSet> = its.cloned().collect();
        let group = one_of(&left, |s| s.group.clone()).filter(|g| !g.is_empty())?;
        let rest = if finding(record, key) {
            record.decision(key).map(|d| d.rest_seconds)
        } else {
            one_of(&left, |s| s.rest_seconds)
        };
        Some((group, rest))
    };
    let lifts: Vec<(String, Option<i32>)> = keys.iter().map(of).collect::<Option<_>>()?;
    let ((group, round), between) = lifts.split_last()?;
    if between.iter().any(|(g, _)| g != group) {
        return None;
    }
    let first = between.first()?.1;
    let between = first.filter(|_| between.iter().all(|(_, rest)| *rest == first));
    let names: Vec<String> = keys.iter().map(|k| lift(k)).collect();
    let kind = if keys.len() > 2 {
        "Circuit"
    } else {
        "Superset"
    };
    let rest = |s: i32| match s {
        0 => "no rest".to_string(),
        s => format!("{s} s"),
    };
    let rests = match (between, *round) {
        (Some(0), Some(0)) => ", no rest".to_string(),
        (Some(b), Some(r)) => format!(", {} between, {} after each round", rest(b), rest(r)),
        _ => String::new(),
    };
    Some(format!("{kind}: {}{rests}", names.join(" + ")))
}

/// The supersets there are now and weren't, and the lifts out of one.
fn group_lines(
    before: &WorkoutRecord,
    after: &WorkoutRecord,
    lift: &dyn Fn(&str) -> String,
) -> Vec<String> {
    let groups = |record: &WorkoutRecord| -> Vec<Vec<String>> {
        let mut groups: Vec<(String, Vec<String>)> = Vec::new();
        let grouped = |s: &&ProposedSet| !s.cancelled && !s.group.is_empty();
        for s in record.proposed_sets.iter().filter(grouped) {
            match groups.iter_mut().find(|(id, _)| *id == s.group) {
                Some((_, keys)) if keys.contains(&s.exercise) => {}
                Some((_, keys)) => keys.push(s.exercise.clone()),
                None => groups.push((s.group.clone(), vec![s.exercise.clone()])),
            }
        }
        let all = groups.into_iter().map(|(_, keys)| keys);
        all.filter(|keys| keys.len() > 1).collect()
    };
    let (was, now) = (groups(before), groups(after));
    let names = |keys: &[String], with: &str| {
        let names: Vec<String> = keys.iter().map(|k| lift(k)).collect();
        names.join(with)
    };
    let mut lines: Vec<String> = now
        .iter()
        .filter(|g| !was.contains(g))
        .map(|g| grouped_now(after, g, lift).unwrap_or_else(|| names(g, " + ")))
        .collect();
    let alone: Vec<String> = lifts(after)
        .into_iter()
        .filter(|k| was.iter().any(|g| g.contains(k)) && !now.iter().any(|g| g.contains(k)))
        .collect();
    if !alone.is_empty() {
        lines.push(format!("Ungroup: {}", names(&alone, ", ")));
    }
    lines
}
