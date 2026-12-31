//! What the app knows of the body and of exercises, compiled in: the small
//! muscles (`programs/muscle_parts.json`), the standard groups
//! (`programs/muscle_groups.json`) and the built-in exercises
//! (`programs/exercises.json`), each linked straight to the muscles it
//! works. A programme names a built-in exercise by key and holds none of
//! them.
//!
//! An exercise in the file either says everything, or names the one it is
//! a variation of and says only what differs: its muscles laid over the
//! base's (0 takes one away), a settings field null to take the base's
//! away. One level deep. Here each is read whole.

use std::collections::{BTreeMap, HashMap};
use std::sync::OnceLock;

use serde::Deserialize;

use crate::muscles::MuscleGroup;

use super::{EquipmentStyle, ExerciseDef, Exercises, Measure, Region, Settings};

const PARTS_JSON: &str = include_str!("../../programs/muscle_parts.json");
const GROUPS_JSON: &str = include_str!("../../programs/muscle_groups.json");
const EXERCISES_JSON: &str = include_str!("../../programs/exercises.json");

/// A small muscle. Its id is stored in exercises and groups, so it never
/// changes and is never dropped.
#[derive(Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Muscle {
    pub id: String,
    /// What people call it.
    pub name: String,
    pub anatomical_name: String,
    /// Under other muscles: not seen on the figure.
    #[serde(default)]
    pub deep: bool,
    pub region: Region,
    /// How big it is, about ten cubic centimetres each (one side): what it
    /// weighs in a group's completion. Where each number is from:
    /// `docs/architecture/muscles.md`.
    pub size: u32,
    pub recovery_hours: i64,
}

/// An exercise as the file writes it.
#[derive(Deserialize, Clone, Debug)]
#[serde(deny_unknown_fields)]
struct Written {
    key: String,
    name: String,
    short_name: String,
    #[serde(default)]
    variation_of: String,
    equipment: Option<EquipmentStyle>,
    #[serde(default)]
    trains: BTreeMap<String, f32>,
    #[serde(default)]
    settings: serde_json::Map<String, serde_json::Value>,
    measure: Option<Measure>,
    per_side: Option<bool>,
    one_dumbbell: Option<bool>,
    description: String,
    form: Option<Vec<String>>,
    /// What a loaded one is first tried at, under what its equipment opens
    /// with (pounds): for one done far lighter than others with the same.
    #[serde(default)]
    opener_lb: Option<f32>,
    #[serde(default)]
    also_called: Vec<String>,
    #[serde(default)]
    easier: String,
    #[serde(default)]
    harder: String,
}

/// The small muscles, in the order lists show them.
pub fn muscles() -> &'static [Muscle] {
    static MUSCLES: OnceLock<Vec<Muscle>> = OnceLock::new();
    MUSCLES.get_or_init(|| serde_json::from_str(PARTS_JSON).expect("muscle_parts.json reads"))
}

/// The small muscle with this id.
pub fn muscle(id: &str) -> Option<&'static Muscle> {
    static PLACES: OnceLock<HashMap<&'static str, &'static Muscle>> = OnceLock::new();
    PLACES
        .get_or_init(|| muscles().iter().map(|m| (m.id.as_str(), m)).collect())
        .get(id)
        .copied()
}

/// The standard groups, in their order.
pub fn standard_groups() -> &'static [MuscleGroup] {
    static GROUPS: OnceLock<Vec<MuscleGroup>> = OnceLock::new();
    GROUPS.get_or_init(|| {
        let mut all: Vec<serde_json::Value> =
            serde_json::from_str(GROUPS_JSON).expect("muscle_groups.json reads");
        for group in all.iter_mut().filter_map(|g| g.as_object_mut()) {
            group.remove("helpers");
        }
        serde_json::from_value(all.into()).expect("muscle_groups.json holds groups")
    })
}

/// The muscles of a standard group that saying the group for an exercise
/// doesn't mean: small ones in it that the lifts for the group seldom work
/// hard (the gluteus minimus, of the glutes). Judgement, from how the app's
/// own exercises work each.
pub fn helpers(group: &str) -> &'static [String] {
    #[derive(Deserialize)]
    struct Helped {
        id: String,
        #[serde(default)]
        helpers: Vec<String>,
    }
    static HELPERS: OnceLock<Vec<Helped>> = OnceLock::new();
    let all = HELPERS
        .get_or_init(|| serde_json::from_str(GROUPS_JSON).expect("muscle_groups.json reads"));
    all.iter()
        .find(|g| g.id == group)
        .map_or(&[], |g| &g.helpers)
}

struct Catalogue {
    exercises: Exercises,
    /// By a variation's key, its base's.
    bases: HashMap<String, String>,
    /// By key, what one is first tried at, for those that say.
    openers: HashMap<String, f32>,
}

fn catalogue() -> &'static Catalogue {
    static CATALOGUE: OnceLock<Catalogue> = OnceLock::new();
    CATALOGUE.get_or_init(|| read(EXERCISES_JSON).expect("exercises.json reads"))
}

/// Every built-in exercise, whole, in the file's order.
pub fn exercises() -> &'static Exercises {
    &catalogue().exercises
}

/// The built-in exercise with this key.
pub fn exercise(key: &str) -> Option<&'static ExerciseDef> {
    exercises().get(key)
}

/// The exercise a built-in one is a variation of; None for one that is
/// its own, and for one not built in.
pub fn variation_of(key: &str) -> Option<&'static str> {
    catalogue().bases.get(key).map(String::as_str)
}

/// What a built-in exercise is first tried at (pounds), when that is lighter
/// than its equipment opens with.
pub fn opener_lb(key: &str) -> Option<f32> {
    catalogue().openers.get(key).copied()
}

fn read(json: &str) -> Result<Catalogue, String> {
    let written: Vec<Written> = serde_json::from_str(json).map_err(|e| e.to_string())?;
    let by_key: HashMap<&str, &Written> = written.iter().map(|w| (w.key.as_str(), w)).collect();
    let mut exercises = Vec::with_capacity(written.len());
    let mut bases = HashMap::new();
    let mut openers = HashMap::new();
    for w in &written {
        openers.extend(w.opener_lb.map(|lb| (w.key.clone(), lb)));
        let base = match w.variation_of.as_str() {
            "" => None,
            key => {
                let base = by_key.get(key).ok_or_else(|| {
                    format!("{}: a variation of {key:?}, which isn't here", w.key)
                })?;
                if !base.variation_of.is_empty() {
                    return Err(format!("{}: {key:?} is itself a variation", w.key));
                }
                bases.insert(w.key.clone(), key.to_string());
                Some(*base)
            }
        };
        exercises.push(whole(w, base)?);
    }
    Ok(Catalogue {
        exercises: exercises.into(),
        bases,
        openers,
    })
}

/// `w` with what it leaves out taken from `base`.
fn whole(w: &Written, base: Option<&Written>) -> Result<ExerciseDef, String> {
    let mut trains = base.map(|b| b.trains.clone()).unwrap_or_default();
    trains.extend(w.trains.iter().map(|(m, n)| (m.clone(), *n)));
    trains.retain(|_, n| *n > 0.0);
    let mut settings = base.map(|b| b.settings.clone()).unwrap_or_default();
    settings.extend(w.settings.iter().map(|(k, v)| (k.clone(), v.clone())));
    settings.retain(|_, v| !v.is_null());
    let settings: Settings =
        serde_json::from_value(settings.into()).map_err(|e| format!("{}: settings: {e}", w.key))?;
    Ok(ExerciseDef {
        held: super::Held::Usual,
        key: w.key.clone(),
        builtin: true,
        name: w.name.clone(),
        short_name: w.short_name.clone(),
        equipment: w
            .equipment
            .or(base.and_then(|b| b.equipment))
            .ok_or_else(|| format!("{}: no equipment", w.key))?,
        one_dumbbell: w
            .one_dumbbell
            .or(base.and_then(|b| b.one_dumbbell))
            .unwrap_or_default(),
        trains,
        weights: BTreeMap::new(),
        settings,
        description: w.description.clone(),
        form: w
            .form
            .as_ref()
            .or(base.and_then(|b| b.form.as_ref()))
            .map(|lines| lines.join("\n"))
            .unwrap_or_default(),
        measure: w
            .measure
            .or(base.and_then(|b| b.measure))
            .unwrap_or_default(),
        per_side: w
            .per_side
            .or(base.and_then(|b| b.per_side))
            .unwrap_or_default(),
        tempo: String::new(),
        unsorted: false,
        also_called: w.also_called.clone(),
        easier: w.easier.clone(),
        harder: w.harder.clone(),
    })
}

#[cfg(test)]
mod tests;
