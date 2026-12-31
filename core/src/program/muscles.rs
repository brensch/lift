//! Muscle groups: what people pick, count and set targets for, and what a
//! lift's weights name. Each is a set of the body's parts.
//!
//! The parts (`programs/muscle_parts.json`) are one fixed list, the small
//! muscles the figure is drawn from. An id is permanent: it is never
//! renamed, taken away or given to another muscle
//! (`tests/testdata/muscle_part_ids.txt`). Nobody edits a part, and no lift
//! names one.
//!
//! The built-in groups' parts (`programs/muscle_groups.json`) are the
//! app's: they are filled in as a programme is read and never stored. A
//! group of the person's own stores its parts, and none is allowed: one made
//! before parts existed has none.

use std::collections::{BTreeMap, BTreeSet};
use std::sync::OnceLock;

use serde::{Deserialize, Serialize};

use super::{Band, ExerciseDef, Program, Region, DEFAULT_JSON};

const PARTS_JSON: &str = include_str!("../../programs/muscle_parts.json");
const GROUPS_JSON: &str = include_str!("../../programs/muscle_groups.json");

/// The built-in shoulders, which `front_delts` and `side_delts` split: its
/// parts are theirs.
pub const SHOULDERS: &str = "shoulders";
const SHOULDERS_SPLIT: [&str; 2] = ["front_delts", "side_delts"];

/// One small muscle of the figure.
#[derive(Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Part {
    pub id: String,
    pub name: String,
    pub anatomical_name: String,
    /// Under others: not seen from outside.
    #[serde(default)]
    pub deep: bool,
}

/// Every part, in the order they are listed.
pub fn parts() -> &'static [Part] {
    static PARTS: OnceLock<Vec<Part>> = OnceLock::new();
    PARTS.get_or_init(|| serde_json::from_str(PARTS_JSON).expect("muscle_parts.json reads"))
}

/// Whether `id` is a part's.
pub fn is_part(id: &str) -> bool {
    static IDS: OnceLock<BTreeSet<&str>> = OnceLock::new();
    IDS.get_or_init(|| parts().iter().map(|p| p.id.as_str()).collect())
        .contains(id)
}

/// A built-in group as `muscle_groups.json` has it.
#[derive(Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct BuiltinGroup {
    pub key: String,
    pub name: String,
    pub short_name: String,
    pub region: Region,
    pub tracked: bool,
    pub recovery_hours: i64,
    pub parts: Vec<String>,
}

/// The built-in groups, in Home's order.
pub fn builtin_groups() -> &'static [BuiltinGroup] {
    static GROUPS: OnceLock<Vec<BuiltinGroup>> = OnceLock::new();
    GROUPS.get_or_init(|| serde_json::from_str(GROUPS_JSON).expect("muscle_groups.json reads"))
}

/// What a group with a built-in key takes when the programme doesn't say.
struct Known {
    name: String,
    short_name: String,
    parts: Vec<String>,
    /// Its names are left out when stored, as they are these. Only for the
    /// keys every app has always known: an older app reads any other
    /// without a name as nameless, and refuses the programme.
    named_everywhere: bool,
}

/// The built-in keys: the groups', and the one two of them split.
fn known() -> &'static BTreeMap<String, Known> {
    static KNOWN: OnceLock<BTreeMap<String, Known>> = OnceLock::new();
    KNOWN.get_or_init(|| {
        let mut known: BTreeMap<String, Known> = builtin_groups()
            .iter()
            .map(|g| {
                let known = Known {
                    name: g.name.clone(),
                    short_name: g.short_name.clone(),
                    parts: g.parts.clone(),
                    named_everywhere: false,
                };
                (g.key.clone(), known)
            })
            .collect();
        let split_parts = || {
            let split = |g: &&BuiltinGroup| SHOULDERS_SPLIT.contains(&g.key.as_str());
            let groups = builtin_groups().iter().filter(split);
            groups.flat_map(|g| g.parts.clone()).collect()
        };
        // From the document itself: the built-in program is made of these.
        let program: serde_json::Value =
            serde_json::from_str(DEFAULT_JSON).expect("the default program reads");
        for m in program["muscles"].as_array().into_iter().flatten() {
            let text = |field: &str| m[field].as_str().unwrap_or_default().to_string();
            let key = text("key");
            let parts = match known.remove(&key) {
                Some(group) => group.parts,
                None if key == SHOULDERS => split_parts(),
                None => Vec::new(),
            };
            known.insert(
                key,
                Known {
                    name: text("name"),
                    short_name: text("short_name"),
                    parts,
                    named_everywhere: true,
                },
            );
        }
        known
    })
}

/// The parts of the built-in group `key`; None when it isn't one.
pub fn builtin_parts(key: &str) -> Option<&'static [String]> {
    known().get(key).map(|k| k.parts.as_slice())
}

/// One muscle group the program counts: its weekly sets against a band, and its
/// recovery after a workout that trained it.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(from = "StoredMuscle", into = "StoredMuscle")]
pub struct MuscleDef {
    /// Lowercase letters, digits and underscores: how exercises' weights
    /// name it. Never changes meaning.
    pub key: String,
    /// A built-in muscle's are the built-in program's, unless the person
    /// named it: only theirs is stored ([StoredMuscle]).
    pub name: String,
    /// What Home's volume rows show.
    pub short_name: String,
    pub region: Region,
    /// Counted on Home and by the suggestion. One not tracked is still
    /// trained, and still recovers, but nothing aims at it.
    pub tracked: bool,
    /// None: `recovery.default_hours`.
    pub recovery_hours: Option<i64>,
    /// Its weekly band in sets. None: `volume.target_low`–`target_high`.
    pub target: Option<Band>,
    /// The parts it is made of ([`parts`]). A built-in group's are the
    /// app's, filled in as it is read; none for a group from before parts.
    pub parts: Vec<String>,
    /// One of the person's own: who it is, wherever it goes. The key only
    /// names it within its programme, so two people's may be the same. Empty
    /// for a built-in group, and for one from before ids.
    pub id: String,
}

/// A muscle as stored: a built-in muscle's names only when the person gave
/// it others, so renaming one in the built-in program renames it in every
/// program that didn't.
#[derive(Serialize, Deserialize)]
struct StoredMuscle {
    key: String,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    name: String,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    short_name: String,
    region: Region,
    #[serde(default = "yes", skip_serializing_if = "is_yes")]
    tracked: bool,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    recovery_hours: Option<i64>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    target: Option<Band>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    parts: Vec<String>,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    id: String,
}

impl From<StoredMuscle> for MuscleDef {
    fn from(m: StoredMuscle) -> Self {
        let builtin = known().get(&m.key);
        let or_builtin = |own: String, pick: fn(&Known) -> &String| {
            if own.is_empty() {
                builtin.map(pick).cloned().unwrap_or_default()
            } else {
                own
            }
        };
        let parts = match builtin {
            Some(b) if m.parts.is_empty() => b.parts.clone(),
            _ => m.parts,
        };
        Self {
            name: or_builtin(m.name, |b| &b.name),
            short_name: or_builtin(m.short_name, |b| &b.short_name),
            key: m.key,
            region: m.region,
            tracked: m.tracked,
            recovery_hours: m.recovery_hours,
            target: m.target,
            parts,
            id: m.id,
        }
    }
}

impl From<MuscleDef> for StoredMuscle {
    fn from(m: MuscleDef) -> Self {
        let builtin = known().get(&m.key);
        let own = |name: String, pick: fn(&Known) -> &String| {
            if crate::skips(builtin.is_some_and(|b| b.named_everywhere && *pick(b) == name)) {
                String::new()
            } else {
                name
            }
        };
        // Said only when they aren't the app's, for the check to refuse.
        let parts = match builtin {
            Some(b) if b.parts == m.parts => Vec::new(),
            _ => m.parts,
        };
        Self {
            name: own(m.name, |b| &b.name),
            short_name: own(m.short_name, |b| &b.short_name),
            key: m.key,
            region: m.region,
            tracked: m.tracked,
            recovery_hours: m.recovery_hours,
            target: m.target,
            parts,
            id: m.id,
        }
    }
}

fn yes() -> bool {
    true
}

fn is_yes(value: &bool) -> bool {
    crate::skips(*value == yes())
}

/// The half of the old shoulders a lift called `name` trains: the side for
/// a lateral raise, the front for everything else.
pub fn half_of_shoulders(name: &str) -> &'static str {
    let name = name.to_lowercase().replace(['-', '_'], " ");
    let side = ["lateral raise", "side raise", "lat raise"];
    if side.iter().any(|words| name.contains(words)) {
        "side_delts"
    } else {
        "front_delts"
    }
}

impl Program {
    /// `lift`'s weights as this program counts them: a built-in lift, or
    /// another account's, may name the shoulders and the back whole where
    /// this has them split, or the other way round. A group it doesn't have
    /// either way is left out.
    pub(crate) fn weights_here(&self, lift: &ExerciseDef) -> BTreeMap<String, f32> {
        let has = |key: &str| self.muscles.iter().any(|m| m.key == key);
        let split = !has(SHOULDERS)
            && ["front_delts", "side_delts", "lower_back"]
                .iter()
                .any(|k| has(k));
        let mut here: BTreeMap<String, f32> = BTreeMap::new();
        for (key, weight) in &lift.weights {
            let key = match key.as_str() {
                key if has(key) => key,
                SHOULDERS if split => half_of_shoulders(&lift.name),
                "front_delts" | "side_delts" if !split => SHOULDERS,
                "lower_back" if !split => "back",
                _ => continue,
            };
            if has(key) {
                let most = here.entry(key.to_string()).or_default();
                *most = most.max(*weight);
            }
        }
        here
    }

    /// Which of `counts` (a group and how much it adds) count when groups
    /// that share a part count once: of two that do, the one adding more, or
    /// the first in Home's order. Groups that share nothing all count.
    pub(crate) fn counted_once(&self, counts: &[(String, f32)]) -> Vec<bool> {
        let of = |key: &str| self.muscles.iter().position(|m| m.key == key);
        let place: Vec<Option<usize>> = counts.iter().map(|(key, _)| of(key)).collect();
        let shares = |a: usize, b: usize| {
            let (Some(a), Some(b)) = (place[a], place[b]) else {
                return false;
            };
            let theirs = &self.muscles[b].parts;
            self.muscles[a].parts.iter().any(|p| theirs.contains(p))
        };
        let mut most_first: Vec<usize> = (0..counts.len()).collect();
        most_first.sort_by(|&a, &b| {
            let more = counts[b].1.total_cmp(&counts[a].1);
            more.then(place[a].cmp(&place[b]))
        });
        let mut counted = vec![false; counts.len()];
        for at in most_first {
            counted[at] = !(0..counts.len()).any(|other| counted[other] && shares(at, other));
        }
        counted
    }
}

#[cfg(test)]
mod tests;
