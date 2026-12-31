//! Finding an exercise by what someone calls it: the one search the app and
//! an assistant both use.
//!
//! Every word asked for must be there, in any order: in its name, its short
//! name, the other names it goes by, what loads it or a muscle it works.
//! The gym's abbreviations are read out first ("db" is dumbbell). Those the
//! words begin the name of come first, then those with them all in the name,
//! then the rest; within each, the person's own, then the exercises others
//! are variations of, then the shorter names. Only when nothing has them is one wrong
//! letter a word let through.

use std::collections::{BTreeMap, HashMap};
use std::sync::OnceLock;

use super::{catalogue, EquipmentStyle, ExerciseDef, Program};
use crate::muscles::MuscleGroups;

/// What to look for: all of it that is said.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Search {
    pub words: String,
    /// Works this for half a set or more: a muscle's id, or a group's.
    pub muscle: String,
    /// Loaded by one of these; none said: by anything.
    pub equipment: Vec<EquipmentStyle>,
    /// Works a muscle of this part of the body for half a set or more.
    pub region: String,
    /// Is a variation of this exercise, or is it.
    pub family: String,
}

/// An exercise found.
#[derive(Clone, Debug)]
pub struct Found<'a> {
    pub exercise: &'a ExerciseDef,
    /// How many of the app's are variations of it.
    pub variations: usize,
}

/// What is said short, and what it is.
const SHORT: &[(&str, &str)] = &[
    ("db", "dumbbell"),
    ("dbs", "dumbbell"),
    ("bb", "barbell"),
    ("kb", "kettlebell"),
    ("bw", "bodyweight"),
    ("rdl", "romanian deadlift"),
    ("sldl", "stiff leg deadlift"),
    ("dl", "deadlift"),
    ("ohp", "overhead press"),
    ("bp", "bench press"),
    ("cgbp", "close grip bench press"),
    ("ghr", "glute ham raise"),
    ("bss", "bulgarian split squat"),
    ("tri", "tricep"),
    ("tris", "tricep"),
    ("bi", "bicep"),
    ("bis", "bicep"),
    ("pullup", "pull up"),
    ("pullups", "pull up"),
    ("pushup", "push up"),
    ("pushups", "push up"),
    ("chinup", "chin up"),
    ("chinups", "chin up"),
    ("situp", "sit up"),
    ("situps", "sit up"),
    ("pushdowns", "pushdown"),
    ("flye", "fly"),
    ("flyes", "fly"),
    ("flies", "fly"),
    ("flys", "fly"),
];

/// Lowercase words, abbreviations read out, one of several as one.
fn words(text: &str) -> Vec<String> {
    let lower = text.to_lowercase();
    let split = lower
        .split(|c: char| !c.is_alphanumeric())
        .filter(|w| !w.is_empty());
    let mut out = Vec::new();
    for word in split {
        match SHORT.iter().find(|(short, _)| *short == word) {
            Some((_, long)) => out.extend(long.split(' ').map(String::from)),
            None => out.push(singular(word)),
        }
    }
    out
}

fn singular(word: &str) -> String {
    let one = word.strip_suffix('s').filter(|w| {
        w.chars().count() > 1 && !w.ends_with('s') && !w.ends_with('u') && !w.ends_with('i')
    });
    one.unwrap_or(word).to_string()
}

/// The words an exercise is found by, each list one text with a space
/// between: there are a thousand of these held.
struct Text {
    name: String,
    /// What stands for a word of its name.
    said_too: &'static str,
    also: String,
}

impl Text {
    fn of(e: &ExerciseDef) -> Text {
        let mut also = words(&e.short_name);
        for name in &e.also_called {
            also.extend(words(name));
        }
        also.extend(words(match e.equipment {
            EquipmentStyle::Barbell => "barbell",
            EquipmentStyle::Dumbbell => "dumbbell",
            EquipmentStyle::Machine => "machine",
            EquipmentStyle::Cable => "cable",
            EquipmentStyle::Bodyweight => "bodyweight",
            EquipmentStyle::Band => "band",
        }));
        for (id, _) in e.trains.iter().filter(|(_, amount)| **amount >= 0.5) {
            if let Some(m) = catalogue::muscle(id) {
                also.extend(words(&m.name));
                also.extend(words(&m.anatomical_name));
            }
        }
        let name = words(&e.name);
        let mut said_too = "";
        for g in catalogue::standard_groups() {
            let credit = g.credit(&e.trains);
            if credit >= 0.5 {
                also.extend(words(&g.name));
            }
            // "Incline bench": any press for the chest is called that.
            if g.id == "chest" && credit >= 1.0 && name.iter().any(|w| w == "press") {
                said_too = "bench";
            }
        }
        also.sort();
        also.dedup();
        Text {
            name: name.join(" "),
            said_too,
            also: also.join(" "),
        }
    }
}

/// The app's exercises' words, worked out once.
fn texts() -> &'static HashMap<&'static str, Text> {
    static TEXTS: OnceLock<HashMap<&'static str, Text>> = OnceLock::new();
    TEXTS.get_or_init(|| {
        let all = catalogue::exercises().iter();
        all.map(|e| (e.key.as_str(), Text::of(e))).collect()
    })
}

/// How many of the app's exercises are variations of each.
pub fn variations() -> &'static BTreeMap<&'static str, usize> {
    static COUNTS: OnceLock<BTreeMap<&'static str, usize>> = OnceLock::new();
    COUNTS.get_or_init(|| {
        let mut out = BTreeMap::new();
        for e in catalogue::exercises() {
            if let Some(base) = catalogue::variation_of(&e.key) {
                *out.entry(base).or_insert(0) += 1;
            }
        }
        out
    })
}

/// Whether `a` is `b`, give or take one letter wrong, missing or extra:
/// for words of four letters or more.
fn nearly(a: &str, b: &str) -> bool {
    let (a, b): (Vec<char>, Vec<char>) = (a.chars().collect(), b.chars().collect());
    if a.len().min(b.len()) < 4 || a.len().abs_diff(b.len()) > 1 {
        return false;
    }
    let same = a.iter().zip(&b).take_while(|(x, y)| x == y).count();
    let (x, y) = (&a[same..], &b[same..]);
    let swapped = x.len() > 1 && x.len() == y.len() && x[0] == y[1] && x[1] == y[0];
    match x.len().cmp(&y.len()) {
        std::cmp::Ordering::Equal => {
            x.is_empty() || x[1..] == y[1..] || (swapped && x[2..] == y[2..])
        }
        std::cmp::Ordering::Less => *x == y[1..],
        std::cmp::Ordering::Greater => x[1..] == *y,
    }
}

/// How well `text` answers `asked`: lower is better, None not at all.
fn rank(asked: &[String], text: &Text, typo: bool) -> Option<u8> {
    let is = |word: &String, there: &str| {
        there.starts_with(word.as_str()) || (typo && nearly(word, there))
    };
    let name = || text.name.split(' ');
    let in_name = |w: &String| name().any(|t| is(w, t)) || is(w, text.said_too);
    let length = name().count();
    let begins = asked.len() <= length && asked.iter().zip(name()).all(|(w, t)| is(w, t));
    if begins && asked.len() == length {
        return Some(0);
    }
    if begins {
        return Some(1);
    }
    if asked.iter().all(in_name) {
        return Some(2);
    }
    let anywhere = |w: &String| in_name(w) || text.also.split(' ').any(|t| is(w, t));
    asked.iter().all(anywhere).then_some(3)
}

/// Every exercise `search` finds among `program`'s, best first.
pub fn search<'a>(program: &'a Program, groups: &MuscleGroups, search: &Search) -> Vec<Found<'a>> {
    let asked = words(&search.words);
    let group = groups.get(&search.muscle);
    let family = if search.family.is_empty() {
        ""
    } else {
        catalogue::variation_of(&search.family).unwrap_or(&search.family)
    };
    let fits = |e: &&ExerciseDef| {
        let works = search.muscle.is_empty()
            || match group {
                Some(g) => g.credit(&e.trains) >= 0.5,
                None => e.trains.get(&search.muscle).is_some_and(|n| *n >= 0.5),
            };
        let in_family = family.is_empty()
            || e.builtin && (e.key == family || catalogue::variation_of(&e.key) == Some(family));
        let in_region = search.region.is_empty()
            || e.trains.iter().any(|(id, n)| {
                let region = catalogue::muscle(id).map(|m| m.region.key());
                *n >= 0.5 && region == Some(search.region.as_str())
            });
        works
            && in_region
            && in_family
            && (search.equipment.is_empty() || search.equipment.contains(&e.equipment))
    };
    let all: Vec<&ExerciseDef> = program.all_exercises().into_iter().filter(fits).collect();
    let ranked = |typo: bool| -> Vec<(u8, &'a ExerciseDef)> {
        let rank_of = |e: &ExerciseDef| {
            let apps = catalogue::exercise(&e.key).filter(|apps| std::ptr::eq(*apps, e));
            match apps.and_then(|_| texts().get(e.key.as_str())) {
                Some(text) => rank(&asked, text, typo),
                None => rank(&asked, &Text::of(e), typo),
            }
        };
        let found = all.iter().filter_map(|e| Some((rank_of(e)?, *e)));
        found.collect()
    };
    let mut found = ranked(false);
    if found.is_empty() {
        found = ranked(true);
    }
    found.sort_by_cached_key(|(rank, e)| {
        let place = match (e.builtin, catalogue::variation_of(&e.key)) {
            (false, _) => 0,
            (true, None) => 1,
            (true, Some(_)) => 2,
        };
        // The plainer first: fewer words.
        let length = e.name.split_whitespace().count();
        (*rank, place, length, e.name.to_lowercase())
    });
    found
        .into_iter()
        .map(|(_, e)| Found {
            exercise: e,
            variations: variations().get(e.key.as_str()).copied().unwrap_or(0),
        })
        .collect()
}

/// The exercises most like one called `name` that works `trains`, to look at
/// before making another: those with most of its words in theirs, and most
/// alike in what they work.
pub fn similar<'a>(program: &'a Program, draft: &ExerciseDef, most: usize) -> Vec<&'a ExerciseDef> {
    let asked = words(&draft.name);
    if asked.is_empty() {
        return Vec::new();
    }
    let alike = |e: &ExerciseDef| -> f32 {
        let keys = draft.trains.keys().chain(e.trains.keys());
        let (mut shared, mut all) = (0.0, 0.0);
        let mut seen = std::collections::BTreeSet::new();
        for k in keys.filter(|k| seen.insert(*k)) {
            let of = |t: &BTreeMap<String, f32>| t.get(k).copied().unwrap_or(0.0);
            shared += of(&draft.trains).min(of(&e.trains));
            all += of(&draft.trains).max(of(&e.trains));
        }
        if all > 0.0 {
            shared / all
        } else {
            0.0
        }
    };
    let mut scored: Vec<(f32, &ExerciseDef)> = program
        .all_exercises()
        .into_iter()
        .filter(|e| e.key != draft.key)
        .filter_map(|e| {
            let theirs = words(&e.name);
            let shared = asked.iter().filter(|w| theirs.contains(w)).count() as f32;
            let of_name = 2.0 * shared / (asked.len() + theirs.len()) as f32;
            (of_name >= 0.5).then(|| (of_name + 0.5 * alike(e), e))
        })
        .collect();
    scored.sort_by(|a, b| b.0.total_cmp(&a.0).then_with(|| a.1.name.cmp(&b.1.name)));
    scored.into_iter().take(most).map(|(_, e)| e).collect()
}

#[cfg(test)]
mod tests;
