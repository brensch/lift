//! An exercise as a document writes it. One of the person's own says
//! everything. A built-in one (`builtin`) says only what they changed: a
//! field left out is the app's, whatever it says by then, so correcting the
//! app's corrects everyone's who hadn't changed it.

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

use super::{catalogue, name_from_key, EquipmentStyle, ExerciseDef, Held, Measure, Settings};

/// Every field but the key may be left out. What an `ExerciseEdited`
/// holds, too: the fields it changes.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct StoredExercise {
    pub key: String,
    #[serde(skip_serializing_if = "std::ops::Not::not")]
    pub builtin: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub short_name: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub equipment: Option<EquipmentStyle>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub held: Option<Held>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub one_dumbbell: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub weights: Option<BTreeMap<String, f32>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub trains: Option<BTreeMap<String, f32>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub settings: Option<Settings>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub description: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub form: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub measure: Option<Measure>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub per_side: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub tempo: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub unsorted: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub also_called: Option<Vec<String>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub easier: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub harder: Option<String>,
}

impl StoredExercise {
    /// Where `now` isn't `was`: those fields alone.
    pub fn between(was: &ExerciseDef, now: &ExerciseDef) -> StoredExercise {
        fn new<T: PartialEq + Clone>(was: &T, now: &T) -> Option<T> {
            (was != now).then(|| now.clone())
        }
        StoredExercise {
            key: now.key.clone(),
            builtin: now.builtin,
            name: new(&was.name, &now.name),
            short_name: new(&was.short_name, &now.short_name),
            equipment: new(&was.equipment, &now.equipment),
            held: new(&was.held, &now.held),
            one_dumbbell: new(&was.one_dumbbell, &now.one_dumbbell),
            weights: new(&was.weights, &now.weights),
            trains: new(&was.trains, &now.trains),
            settings: new(&was.settings, &now.settings),
            description: new(&was.description, &now.description),
            form: new(&was.form, &now.form),
            measure: new(&was.measure, &now.measure),
            per_side: new(&was.per_side, &now.per_side),
            tempo: new(&was.tempo, &now.tempo),
            unsorted: new(&was.unsorted, &now.unsorted),
            also_called: new(&was.also_called, &now.also_called),
            easier: new(&was.easier, &now.easier),
            harder: new(&was.harder, &now.harder),
        }
    }

    /// A built-in exercise as what was changed of it; None for one stored
    /// whole (the person's own, and any inside [`crate::with_defaults`]).
    pub(super) fn changes(e: &ExerciseDef) -> Option<StoredExercise> {
        let apps = catalogue::exercise(&e.key).filter(|_| e.builtin && crate::skips(true))?;
        Some(StoredExercise::between(apps, e))
    }

    /// Whether it changes nothing.
    pub fn is_empty(&self) -> bool {
        *self
            == StoredExercise {
                key: self.key.clone(),
                builtin: self.builtin,
                ..Default::default()
            }
    }

    /// `under` with what this says laid over it.
    pub fn over(self, under: ExerciseDef) -> ExerciseDef {
        ExerciseDef {
            key: self.key,
            builtin: self.builtin,
            name: self.name.unwrap_or(under.name),
            short_name: self.short_name.unwrap_or(under.short_name),
            equipment: self.equipment.unwrap_or(under.equipment),
            held: self.held.unwrap_or(under.held),
            one_dumbbell: self.one_dumbbell.unwrap_or(under.one_dumbbell),
            weights: self.weights.unwrap_or(under.weights),
            trains: self.trains.unwrap_or(under.trains),
            settings: self.settings.unwrap_or(under.settings),
            description: self.description.unwrap_or(under.description),
            form: self.form.unwrap_or(under.form),
            measure: self.measure.unwrap_or(under.measure),
            per_side: self.per_side.unwrap_or(under.per_side),
            tempo: self.tempo.unwrap_or(under.tempo),
            unsorted: self.unsorted.unwrap_or(under.unsorted),
            also_called: self.also_called.unwrap_or(under.also_called),
            easier: self.easier.unwrap_or(under.easier),
            harder: self.harder.unwrap_or(under.harder),
        }
    }
}

/// What a built-in exercise is before anything is changed of it. One this
/// version of the app doesn't have (a newer app's) still has a name to
/// read, and loads like a machine.
pub fn builtin_or_named(key: &str) -> ExerciseDef {
    catalogue::exercise(key).cloned().unwrap_or_else(|| {
        let name = name_from_key(key);
        ExerciseDef {
            key: key.to_string(),
            builtin: true,
            short_name: name.chars().take(12).collect::<String>().trim().to_string(),
            name,
            ..super::unknown_exercise().clone()
        }
    })
}

impl TryFrom<StoredExercise> for ExerciseDef {
    type Error = String;

    fn try_from(e: StoredExercise) -> Result<Self, String> {
        if e.key.is_empty() {
            return Err("missing field `key`".into());
        }
        if e.builtin {
            let apps = builtin_or_named(&e.key);
            return Ok(e.over(apps));
        }
        let missing = [
            ("name", e.name.is_none()),
            ("short_name", e.short_name.is_none()),
            ("equipment", e.equipment.is_none()),
            ("description", e.description.is_none()),
        ];
        if let Some((field, _)) = missing.iter().find(|(_, missing)| *missing) {
            return Err(format!("missing field `{field}`"));
        }
        Ok(e.over(super::unknown_exercise().clone()))
    }
}
