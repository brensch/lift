//! A programme of the schema before (`SCHEMA_BEFORE`), read as one whose
//! exercises work small muscles, and the account's muscle groups out of it.
//!
//! It held every exercise whole, built-in ones too, so which of them the
//! person had changed isn't written: a field is theirs when it is none of
//! what the app ever shipped for that exercise
//! (`programs/shipped_before.json`, frozen). Nothing recorded is rewritten:
//! this is how such a document reads, for as long as any is stored.

use std::collections::{BTreeMap, BTreeSet, HashMap};
use std::sync::OnceLock;

use serde::Deserialize;

use super::stored::StoredExercise;
use super::{catalogue, same_name, ExerciseDef, MuscleDef, Program, SCHEMA};
use crate::muscles::{standard, MuscleGroup, MuscleGroups, FEW_LIFTS, OWN_GROUP};

const SHIPPED_JSON: &str = include_str!("../../programs/shipped_before.json");

/// The groups a weight could name that no longer are one of the standard
/// ones, or aren't the same muscles.
const SHOULDERS: &str = "shoulders";
const TRAPS: &str = "traps";
const REAR_DELTS: &str = "rear_delts";
const BACK: &str = "back";

#[derive(Deserialize)]
struct Shipped {
    /// Every way each of the first built-in exercises shipped.
    first: Vec<StoredExercise>,
    /// And those that came later: a document from before them may have an
    /// exercise of the person's own by the same key.
    later: Vec<StoredExercise>,
}

struct ShippedByKey {
    ways: HashMap<String, Vec<StoredExercise>>,
    later: BTreeSet<String>,
}

fn shipped() -> &'static ShippedByKey {
    static SHIPPED: OnceLock<ShippedByKey> = OnceLock::new();
    SHIPPED.get_or_init(|| {
        let read: Shipped = serde_json::from_str(SHIPPED_JSON).expect("shipped_before.json reads");
        let later = read.later.iter().map(|e| e.key.clone()).collect();
        let mut ways: HashMap<String, Vec<StoredExercise>> = HashMap::new();
        for e in read.first.into_iter().chain(read.later) {
            ways.entry(e.key.clone()).or_default().push(e);
        }
        ShippedByKey { ways, later }
    })
}

/// How a group of the person's own became small muscles.
#[derive(Clone, Debug, PartialEq)]
pub struct OwnGroup {
    pub key: String,
    pub name: String,
    /// The id it has now.
    pub id: String,
    pub muscles: Vec<String>,
    /// By its name; else all there is where it was filed.
    pub by_name: bool,
}

/// A programme converted, its groups, and what there is to say about it.
#[derive(Clone, Debug, PartialEq)]
pub struct Converted {
    pub program: Program,
    pub groups: MuscleGroups,
    pub own_groups: Vec<OwnGroup>,
    /// Exercises of a built-in key taken as the person's own.
    pub own_by_name: Vec<String>,
    /// Built-in exercises whose muscles the person had changed.
    pub changed_muscles: Vec<String>,
    /// Hours the person set for a group, now its muscles': (muscle, hours).
    pub hours: Vec<(String, i64)>,
}

/// The muscles a weight for the built-in group `key` was about in
/// `document`. The first programmes had ten groups: the back held the traps
/// (their middle and lower parts are what its lifts work) and the shoulders
/// the rear delts.
pub fn muscles_of(document: &Program, key: &str) -> Option<Vec<String>> {
    let of = |id: &str| standard(id).map(|g| g.muscles.clone()).unwrap_or_default();
    let middle_and_lower = ["trapezius_middle", "trapezius_lower"];
    let has = |key: &str| document.muscle(key).is_some();
    Some(match key {
        SHOULDERS => {
            let mut all = [of("front_delts"), of("side_delts")].concat();
            if !has(REAR_DELTS) {
                all.extend(of(REAR_DELTS));
            }
            all
        }
        TRAPS => {
            let mut all = of(TRAPS);
            all.extend(middle_and_lower.map(String::from));
            all
        }
        BACK => {
            let mut all = of(BACK);
            all.retain(|m| !has(TRAPS) || !middle_and_lower.contains(&m.as_str()));
            all
        }
        // Later than any of these programmes: one with its key is theirs.
        _ if FEW_LIFTS.contains(&key) => return None,
        _ => standard(key)?.muscles.clone(),
    })
}

/// The small muscles the figure shows `m` of `document` on: what it will be
/// counted as, so the body looks the same once the account is.
pub fn shown_on(document: &Program, m: &MuscleDef) -> Vec<String> {
    muscles_of(document, &m.key).unwrap_or_else(|| own_group(m).muscles)
}

/// Words in the name of a group of someone's own, and the muscles they
/// mean. The first that is there says it.
const NAMED: &[(&[&str], &[&str])] = &[
    (
        &["grip", "finger", "crush"],
        &[
            "flexor_digitorum_superficialis",
            "flexor_digitorum_profundus",
            "flexor_pollicis_longus",
            "flexor_carpi_radialis",
            "flexor_carpi_ulnaris",
            "palmaris_longus",
        ],
    ),
    (
        &["neck"],
        &[
            "sternocleidomastoid",
            "scalenes",
            "splenius",
            "semispinalis_capitis",
            "levator_scapulae",
        ],
    ),
    (
        &["hip flexor", "psoas", "iliopsoas"],
        &["iliacus", "psoas_major", "rectus_femoris", "sartorius"],
    ),
    (
        &["abductor", "glute med", "side glute", "hip abduct"],
        &["gluteus_medius", "gluteus_minimus", "tensor_fasciae_latae"],
    ),
    (&["serratus"], &["serratus_anterior"]),
    (
        &["rotator", "cuff"],
        &[
            "supraspinatus",
            "infraspinatus",
            "teres_minor",
            "subscapularis",
        ],
    ),
    (&["oblique"], &["external_oblique", "internal_oblique"]),
    (
        &["lower back", "low back", "erector", "spinal"],
        &[
            "erector_spinae",
            "deep_spinal_muscles",
            "quadratus_lumborum",
        ],
    ),
    (&["upper chest"], &["pectoralis_major_clavicular"]),
    (&["lower chest"], &["pectoralis_major_abdominal"]),
    (
        &["shin", "tibialis"],
        &[
            "tibialis_anterior",
            "extensor_digitorum_longus",
            "extensor_hallucis_longus",
        ],
    ),
    (
        &["upper back", "mid back", "middle back", "rhomboid"],
        &["rhomboids", "trapezius_middle", "trapezius_lower"],
    ),
    (&["lats", "lat "], &["latissimus_dorsi", "teres_major"]),
    (&["soleus"], &["soleus"]),
    (&["brachialis"], &["brachialis"]),
    (&["brachioradialis"], &["brachioradialis"]),
    (&["side delt", "lateral delt"], &["deltoid_lateral"]),
    (&["front delt", "anterior delt"], &["deltoid_anterior"]),
    (&["rear delt", "posterior delt"], &["deltoid_posterior"]),
];

/// The muscles a group of the person's own means, by its name.
fn muscles_named(name: &str) -> Option<Vec<String>> {
    let said = name.trim().to_lowercase();
    let one = catalogue::muscles()
        .iter()
        .find(|m| m.name.to_lowercase() == said || m.anatomical_name.to_lowercase() == said);
    if let Some(m) = one {
        return Some(vec![m.id.clone()]);
    }
    let padded = format!("{said} ");
    let named = NAMED
        .iter()
        .find(|(words, _)| words.iter().any(|w| padded.contains(w)));
    if let Some((_, muscles)) = named {
        return Some(muscles.iter().map(ToString::to_string).collect());
    }
    let group = catalogue::standard_groups()
        .iter()
        .find(|g| said.contains(&g.name.to_lowercase()) || said == g.id.replace('_', " "));
    group.map(|g| g.muscles.clone())
}

fn own_group(m: &MuscleDef) -> OwnGroup {
    let by_name = muscles_named(&m.name);
    let found = by_name.is_some();
    let muscles = by_name.unwrap_or_else(|| {
        let there = catalogue::standard_groups()
            .iter()
            .filter(|g| g.region() == m.region && !FEW_LIFTS.contains(&g.id.as_str()));
        there.flat_map(|g| g.muscles.clone()).collect()
    });
    OwnGroup {
        key: m.key.clone(),
        name: m.name.clone(),
        id: format!("{OWN_GROUP}{}", m.key).chars().take(48).collect(),
        muscles,
        by_name: found,
    }
}

/// `document`, a programme of the schema before as it was set, with the
/// workouts and rules of `current` (the same one, as edited since).
pub fn converted(document: &Program, current: &Program) -> Converted {
    let own_groups: Vec<OwnGroup> = document
        .muscles
        .iter()
        .filter(|m| muscles_of(document, &m.key).is_none())
        .map(own_group)
        .collect();
    let muscles_in = |group: &str| -> Vec<String> {
        muscles_of(document, group)
            .or_else(|| {
                let own = own_groups.iter().find(|g| g.key == group);
                own.map(|g| g.muscles.clone())
            })
            .unwrap_or_default()
    };

    let all = shipped();
    let later_held = document
        .exercises
        .iter()
        .filter(|e| all.later.contains(&e.key))
        .count();
    let has_later = later_held * 2 >= all.later.len();
    let mut exercises = Vec::new();
    let mut own_by_name = Vec::new();
    let mut changed_muscles = Vec::new();
    for e in document.exercises.iter() {
        let ways = all.ways.get(&e.key).filter(|ways| {
            let theirs = !has_later
                && all.later.contains(&e.key)
                && !ways
                    .iter()
                    .any(|w| w.name.as_deref().is_some_and(|n| same_name(n, &e.name)));
            if theirs {
                own_by_name.push(e.key.clone());
            }
            !theirs
        });
        match ways.zip(catalogue::exercise(&e.key)) {
            None => exercises.push(own_exercise(e, muscles_in)),
            Some((ways, apps)) => {
                let changes = changed(e, ways, apps, document, muscles_in);
                if changes.trains.is_some() {
                    changed_muscles.push(e.key.clone());
                }
                if !changes.is_empty() {
                    exercises.push(changes.over(apps.clone()));
                }
            }
        }
    }

    let hours = hours_set(document, muscles_in);
    let mut program = current.clone();
    program.schema = SCHEMA.into();
    program.muscles = Vec::new();
    program.exercises = exercises.into();
    if program.notes == Program::builtin_before().notes {
        program.notes = super::NOTES.into();
    }
    program.recovery.hours = hours.iter().cloned().collect();
    Converted {
        program,
        groups: groups(document, &own_groups),
        own_groups,
        own_by_name,
        changed_muscles,
        hours,
    }
}

/// One of the person's own: a weight for a group is one for each of its
/// muscles, which counts for the group what it did.
fn own_exercise(e: &ExerciseDef, muscles_in: impl Fn(&str) -> Vec<String>) -> ExerciseDef {
    let mut trains: BTreeMap<String, f32> = BTreeMap::new();
    // An import whose name said nothing was guessed to be for the core: no
    // one said so, and it counts for nothing until it is sorted.
    let only_core = e.weights.len() == 1 && e.weights.get("core") == Some(&1.0);
    let guessed = e.unsorted && only_core && crate::import::says_no_muscle(&e.name);
    let weights = e.weights.iter().filter(|_| !guessed);
    for (group, weight) in weights.filter(|(_, w)| **w > 0.0) {
        for muscle in muscles_in(group) {
            let most = trains.entry(muscle).or_insert(0.0);
            *most = most.max(*weight);
        }
    }
    ExerciseDef {
        builtin: false,
        trains,
        weights: BTreeMap::new(),
        ..e.clone()
    }
}

/// What the person changed of a built-in exercise: every field that isn't
/// as any of `ways` had it.
fn changed(
    e: &ExerciseDef,
    ways: &[StoredExercise],
    apps: &ExerciseDef,
    document: &Program,
    muscles_in: impl Fn(&str) -> Vec<String>,
) -> StoredExercise {
    fn own<T: PartialEq + Clone + Default>(
        theirs: &T,
        ways: &[StoredExercise],
        of: impl Fn(&StoredExercise) -> &Option<T>,
    ) -> Option<T> {
        let shipped = ways.iter().any(|w| {
            of(w)
                .as_ref()
                .map_or(*theirs == T::default(), |v| v == theirs)
        });
        (!shipped).then(|| theirs.clone())
    }
    let equipment = !ways.iter().any(|w| w.equipment == Some(e.equipment));
    // A group the person took out of their programme took its weights with it.
    let counted = |weights: &BTreeMap<String, f32>| -> BTreeMap<String, f32> {
        weights
            .iter()
            .filter(|(m, w)| **w > 0.0 && document.muscle(m).is_some())
            .map(|(m, w)| (m.clone(), *w))
            .collect()
    };
    let theirs = counted(&e.weights);
    let shipped: Vec<BTreeMap<String, f32>> = ways
        .iter()
        .filter_map(|w| w.weights.as_ref().map(counted))
        .collect();
    let trains = (!shipped.contains(&theirs)).then(|| {
        // Changed from the one of them most like it, the latest of those.
        let differs = |way: &&BTreeMap<String, f32>| {
            let of = |m: &MuscleDef| way.get(&m.key) != theirs.get(&m.key);
            document.muscles.iter().filter(|m| of(m)).count()
        };
        let last = shipped.iter().rev().min_by_key(differs);
        let last = last.cloned().unwrap_or_default();
        let mut trains = apps.trains.clone();
        for m in &document.muscles {
            let weight = theirs.get(&m.key).copied().unwrap_or(0.0);
            if weight == last.get(&m.key).copied().unwrap_or(0.0) {
                continue;
            }
            for muscle in muscles_in(&m.key) {
                if weight > 0.0 {
                    trains.insert(muscle, weight);
                } else {
                    trains.remove(&muscle);
                }
            }
        }
        trains
    });
    StoredExercise {
        key: e.key.clone(),
        builtin: true,
        name: own(&e.name, ways, |w| &w.name),
        short_name: own(&e.short_name, ways, |w| &w.short_name),
        equipment: equipment.then_some(e.equipment),
        held: None,
        one_dumbbell: own(&e.one_dumbbell, ways, |w| &w.one_dumbbell),
        weights: None,
        trains: trains.filter(|t| *t != apps.trains),
        settings: own(&e.settings, ways, |w| &w.settings),
        description: own(&e.description, ways, |w| &w.description),
        form: own(&e.form, ways, |w| &w.form),
        measure: own(&e.measure, ways, |w| &w.measure),
        per_side: own(&e.per_side, ways, |w| &w.per_side),
        tempo: own(&e.tempo, ways, |w| &w.tempo),
        unsorted: own(&e.unsorted, ways, |w| &w.unsorted),
        also_called: own(&e.also_called, ways, |w| &w.also_called),
        easier: own(&e.easier, ways, |w| &w.easier),
        harder: own(&e.harder, ways, |w| &w.harder),
    }
}

/// The hours of recovery the person set on a group, on each of its muscles;
/// the longer where two groups they set share one.
fn hours_set(document: &Program, muscles_in: impl Fn(&str) -> Vec<String>) -> Vec<(String, i64)> {
    let builtin = Program::builtin_before();
    let mut hours: BTreeMap<String, i64> = BTreeMap::new();
    for m in &document.muscles {
        let theirs = document.recovery_hours(&m.key);
        if builtin.muscle(&m.key).is_some() && theirs == builtin.recovery_hours(&m.key) {
            continue;
        }
        for muscle in muscles_in(&m.key) {
            let most = hours.entry(muscle).or_insert(0);
            *most = (*most).max(theirs);
        }
    }
    hours.retain(|id, h| catalogue::muscle(id).is_some_and(|m| m.recovery_hours != *h));
    hours.into_iter().collect()
}

/// Whether its groups are the ten the first programmes had, none of them
/// touched: nobody chose to leave out those that came later.
fn as_first_shipped(document: &Program) -> bool {
    const FIRST: [&str; 10] = [
        "chest",
        BACK,
        SHOULDERS,
        "biceps",
        "triceps",
        "quads",
        "hamstrings",
        "glutes",
        "calves",
        "core",
    ];
    let builtin = Program::builtin_before();
    document.muscles.len() == FIRST.len()
        && document.muscles.iter().zip(FIRST).all(|(m, key)| {
            let first = builtin.muscle(key);
            m.key == key
                && m.tracked
                && m.target.is_none()
                && first.is_some_and(|b| b.name == m.name || m.name.eq_ignore_ascii_case(key))
        })
}

/// The account's groups: the programme's in its order, each with the
/// target, the name and the place on Home it had, and the rest of the
/// standard ones after, off Home.
fn groups(document: &Program, own: &[OwnGroup]) -> MuscleGroups {
    let builtin = Program::builtin_before();
    if as_first_shipped(document) {
        return MuscleGroups::default();
    }
    let mut out: Vec<MuscleGroup> = Vec::new();
    let mut push = |g: MuscleGroup| {
        if !out.iter().any(|o| o.id == g.id) {
            out.push(g);
        }
    };
    for m in &document.muscles {
        let theirs = builtin.muscle(&m.key).is_none_or(|b| b.name != m.name);
        let from = |id: &str| MuscleGroup {
            on_home: m.tracked,
            target: m.target,
            ..standard(id).cloned().expect("a standard group")
        };
        if let Some(group) = own.iter().find(|g| g.key == m.key) {
            push(MuscleGroup {
                id: group.id.clone(),
                name: m.name.clone(),
                short_name: m.short_name.clone(),
                on_home: m.tracked,
                target: m.target,
                muscles: group.muscles.clone(),
            });
        } else if m.key == SHOULDERS {
            if theirs {
                push(MuscleGroup {
                    id: format!("{OWN_GROUP}{SHOULDERS}"),
                    name: m.name.clone(),
                    short_name: m.short_name.clone(),
                    on_home: m.tracked,
                    target: m.target,
                    muscles: muscles_of(document, SHOULDERS).unwrap_or_default(),
                });
            }
            push(MuscleGroup {
                on_home: false,
                ..from("front_delts")
            });
            push(MuscleGroup {
                on_home: m.tracked && !theirs,
                ..from("side_delts")
            });
        } else {
            let mut g = from(&m.key);
            if theirs {
                g.name.clone_from(&m.name);
                g.short_name.clone_from(&m.short_name);
            }
            push(g);
            if m.key == BACK {
                push(standard("lower_back").cloned().expect("a standard group"));
            }
        }
    }
    for g in catalogue::standard_groups() {
        push(MuscleGroup {
            on_home: false,
            ..g.clone()
        });
    }
    MuscleGroups(out)
}

#[cfg(test)]
mod tests;
