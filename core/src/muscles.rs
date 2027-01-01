//! Muscle groups, and how far along a week each is.
//!
//! An exercise works small muscles (`program::catalogue::Muscle`), and sets
//! are counted for each of those. A group is only a way to look at them:
//! the account's own list, whichever muscles the person puts together,
//! starting as the twenty standard ones. Changing a group changes no
//! exercise, no programme and nothing recorded.
//!
//! **Completion.** A group has a weekly target (its own, or the
//! programme's). One of its muscles is as complete as its sets this week
//! are of the target's low end, at most all of it; the group is as complete
//! as its muscles are, on average, each weighing its size. So a big muscle
//! left out holds a group back more than a small one, and no muscle makes
//! up for another. Worked through in `docs/architecture/muscles.md`.

use std::collections::{BTreeMap, BTreeSet};

use serde::{Deserialize, Serialize};

use crate::pb;
use crate::program::catalogue::{self, Muscle};
use crate::program::{Band, Program, Region};

/// What the id of a group of the person's own starts with, so none is ever
/// a standard group's or a muscle's, today's or one to come.
pub const OWN_GROUP: &str = "my_";
/// The most groups an account holds.
pub const MAX_GROUPS: usize = 60;
/// How a second group of a name is refused.
const SAME_NAME: &str = "another group is called";
pub const GROUP_NAME_MAX: usize = 40;
pub const GROUP_SHORT_NAME_MAX: usize = 12;

/// A group: which muscles, and whether and how it is shown and aimed at.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct MuscleGroup {
    /// Never changes, and is never used again once removed.
    pub id: String,
    pub name: String,
    pub short_name: String,
    /// Shown on Home, with a target the suggestion aims at.
    pub on_home: bool,
    /// Its own sets a week; none: the programme's (`volume`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub target: Option<Band>,
    /// Muscles' ids.
    pub muscles: Vec<String>,
}

impl MuscleGroup {
    pub fn holds(&self, muscle: &str) -> bool {
        self.muscles.iter().any(|m| m == muscle)
    }

    /// The muscles an exercise works that is said to work the group: all it
    /// holds, but for a standard one's small helpers
    /// ([`catalogue::helpers`]).
    pub fn main(&self) -> Vec<String> {
        let helpers = catalogue::helpers(&self.id);
        let main = self.muscles.iter().filter(|m| !helpers.contains(m));
        let main: Vec<String> = main.cloned().collect();
        if main.is_empty() {
            self.muscles.clone()
        } else {
            main
        }
    }

    /// Its sets a week: its own target, else `program`'s.
    pub fn band(&self, program: &Program) -> (i32, i32) {
        self.target.map_or(
            (program.volume.target_low, program.volume.target_high),
            |t| (t.low, t.high),
        )
    }

    /// The standard group it is, as the app has it.
    pub fn standard(&self) -> Option<&'static MuscleGroup> {
        standard(&self.id)
    }

    /// Where most of it is, by size.
    pub fn region(&self) -> Region {
        let mut sizes: BTreeMap<&str, (u32, Region)> = BTreeMap::new();
        for m in self.known() {
            sizes.entry(m.region.key()).or_insert((0, m.region)).0 += m.size;
        }
        let most = sizes.values().max_by_key(|(size, _)| *size);
        most.map_or(Region::Core, |(_, region)| *region)
    }

    fn known(&self) -> impl Iterator<Item = &'static Muscle> + '_ {
        self.muscles.iter().filter_map(|id| catalogue::muscle(id))
    }

    /// What a set that counts `amounts` for its muscles counts for the
    /// group: the most any one of them gets.
    pub fn credit(&self, amounts: &BTreeMap<String, f32>) -> f32 {
        let of = self.muscles.iter().filter_map(|m| amounts.get(m));
        of.copied().fold(0.0, f32::max)
    }

    /// How much of its week `sets` (by muscle) are, 0 to 1.
    pub fn completion(&self, program: &Program, sets: &BTreeMap<String, f32>) -> f32 {
        let (low, _) = self.band(program);
        let (mut done, mut all) = (0.0, 0.0);
        for m in self.known() {
            let size = m.size as f32;
            all += size;
            done += size * complete(sets.get(&m.id).copied().unwrap_or(0.0), low);
        }
        if all > 0.0 {
            done / all
        } else {
            0.0
        }
    }

    /// When as much as half of it, by size, has rested, given when each of
    /// its muscles has (ms; absent or 0: rested).
    pub fn rested_at(&self, muscle_at: impl Fn(&str) -> i64) -> i64 {
        half_rested(self.known().map(|m| (muscle_at(&m.id), m.size)))
    }
}

/// When as much as half of some muscles, by size, has rested: `each` is when
/// one has (0: it has) and its size.
pub fn half_rested(each: impl Iterator<Item = (i64, u32)>) -> i64 {
    let mut at: Vec<(i64, u32)> = each.collect();
    at.sort_unstable();
    let all: u32 = at.iter().map(|(_, size)| size).sum();
    let mut so_far = 0;
    for (when, size) in at {
        so_far += size;
        if so_far * 2 >= all {
            return when;
        }
    }
    0
}

/// How much of `target` sets `sets` are, at most all of it. A target of
/// nothing is always met.
pub fn complete(sets: f32, target: i32) -> f32 {
    if target <= 0 {
        1.0
    } else {
        (sets / target as f32).min(1.0)
    }
}

/// How complete a week is, 0 to 1, as every screen and an assistant say it:
/// a whole number out of a hundred, never 100 before it is all done, nor 0
/// once there is something. (The app's `percentText` says it alike.)
pub fn percent_done(completion: f32) -> i32 {
    if completion >= 0.9999 {
        100
    } else if completion <= 0.0 {
        0
    } else {
        ((f64::from(completion) * 100.0).round() as i32).clamp(1, 99)
    }
}

/// The standard groups few lifts are for: there so that every muscle an
/// exercise works is in a group. They came after the other sixteen, and
/// change nothing for anyone who leaves them alone: they start off Home, an
/// exercise isn't found by their names' words ("shoulder" is a press), and a
/// group from before whose name said nothing doesn't mean them
/// (`program::before`).
pub const FEW_LIFTS: [&str; 4] = [
    "hip_flexors",
    "shoulder_stabilisers",
    "neck",
    "shins_and_feet",
];

/// The standard group with this id.
pub fn standard(id: &str) -> Option<&'static MuscleGroup> {
    catalogue::standard_groups().iter().find(|g| g.id == id)
}

/// An account's groups, in the order shown.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(transparent)]
pub struct MuscleGroups(pub Vec<MuscleGroup>);

/// The groups an account starts with.
pub fn standard_groups() -> &'static MuscleGroups {
    static GROUPS: std::sync::OnceLock<MuscleGroups> = std::sync::OnceLock::new();
    GROUPS.get_or_init(MuscleGroups::default)
}

impl Default for MuscleGroups {
    fn default() -> Self {
        Self(catalogue::standard_groups().to_vec())
    }
}

impl MuscleGroups {
    pub fn iter(&self) -> std::slice::Iter<'_, MuscleGroup> {
        self.0.iter()
    }

    pub fn get(&self, id: &str) -> Option<&MuscleGroup> {
        self.0.iter().find(|g| g.id == id)
    }

    pub fn on_home(&self) -> impl Iterator<Item = &MuscleGroup> {
        self.0.iter().filter(|g| g.on_home)
    }

    /// Each group an exercise working `amounts` counts for, and how much of
    /// a set, most first.
    pub fn credits(&self, amounts: &BTreeMap<String, f32>) -> Vec<(&MuscleGroup, f32)> {
        let mut out: Vec<(&MuscleGroup, f32)> = self
            .iter()
            .map(|g| (g, g.credit(amounts)))
            .filter(|(_, credit)| *credit > 0.0)
            .collect();
        out.sort_by(|a, b| b.1.total_cmp(&a.1));
        out
    }

    /// The group to name for a muscle: the first on Home that holds it,
    /// else the first that does.
    pub fn of_muscle(&self, muscle: &str) -> Option<&MuscleGroup> {
        let holding = || self.iter().filter(|g| g.holds(muscle));
        holding().find(|g| g.on_home).or_else(|| holding().next())
    }

    /// What `gives` (sets, by muscle) would add to the week's completion of
    /// the groups on Home, given `sets` so far: each muscle once, in the
    /// one group it would move the most, however many hold it. Groups that
    /// share no muscle just add up.
    pub fn worth(
        &self,
        program: &Program,
        sets: &BTreeMap<String, f32>,
        gives: &BTreeMap<String, f32>,
    ) -> f32 {
        let weights: Vec<(&MuscleGroup, i32, f32)> = self
            .on_home()
            .map(|g| {
                let size: u32 = g.known().map(|m| m.size).sum();
                (g, g.band(program).0, size as f32)
            })
            .filter(|(_, _, size)| *size > 0.0)
            .collect();
        gives
            .iter()
            .filter_map(|(id, given)| Some((catalogue::muscle(id)?, given)))
            .map(|(muscle, given)| {
                let so_far = sets.get(&muscle.id).copied().unwrap_or(0.0);
                weights
                    .iter()
                    .filter(|(g, _, _)| g.holds(&muscle.id))
                    .map(|(_, low, size)| {
                        let added = complete(so_far + given, *low) - complete(so_far, *low);
                        added * muscle.size as f32 / size
                    })
                    .fold(0.0, f32::max)
            })
            .sum()
    }

    /// One change ([`pb::MuscleGroupEdited`]) made. One to a group removed
    /// since changes nothing, and so does anything of it that no longer
    /// fits (a muscle this version doesn't know).
    pub fn edit(&mut self, edit: &pb::MuscleGroupEdited) {
        let mut at = self.0.iter().position(|g| g.id == edit.id);
        if at.is_none() && edit.create && self.0.len() < MAX_GROUPS {
            self.0.push(MuscleGroup {
                id: edit.id.clone(),
                name: edit.id.clone(),
                short_name: String::new(),
                on_home: true,
                target: None,
                muscles: Vec::new(),
            });
            at = Some(self.0.len() - 1);
        }
        let Some(group) = at.map(|i| &mut self.0[i]) else {
            return;
        };
        if edit.reset {
            if let Some(standard) = standard(&edit.id) {
                standard.clone_into(group);
            }
        }
        if let Some(name) = &edit.name {
            group.name.clone_from(name);
        }
        if let Some(short) = &edit.short_name {
            group.short_name.clone_from(short);
        }
        if let Some(on_home) = edit.on_home {
            group.on_home = on_home;
        }
        if edit.clear_target {
            group.target = None;
        }
        if let Some(target) = &edit.target {
            group.target = Some(Band {
                low: target.low,
                high: target.high,
            });
        }
        group.muscles.retain(|m| !edit.remove_muscles.contains(m));
        for id in &edit.add_muscles {
            if catalogue::muscle(id).is_some() && !group.holds(id) {
                group.muscles.push(id.clone());
            }
        }
    }

    /// A group of the person's own taken away. A standard one only leaves
    /// Home.
    pub fn remove(&mut self, id: &str) {
        match self.0.iter_mut().find(|g| g.id == id) {
            Some(group) if group.standard().is_some() => group.on_home = false,
            Some(_) => self.0.retain(|g| g.id != id),
            None => {}
        }
    }

    /// In the order of `ids`, any not named after, as they were.
    pub fn order(&mut self, ids: &[String]) {
        let rank = |g: &MuscleGroup| ids.iter().position(|id| *id == g.id);
        self.0.sort_by_key(|g| rank(g).unwrap_or(usize::MAX));
    }

    /// The changes that make these groups `now`, in the order to make them.
    pub fn changes_to(&self, now: &MuscleGroups) -> Vec<GroupChange> {
        let mut out = Vec::new();
        for g in self.iter().filter(|g| now.get(&g.id).is_none()) {
            out.push(GroupChange::Removed(g.id.clone()));
        }
        for g in now.iter() {
            let was = self.get(&g.id);
            let blank = MuscleGroup {
                id: g.id.clone(),
                name: String::new(),
                short_name: String::new(),
                on_home: true,
                target: None,
                muscles: Vec::new(),
            };
            let was_or_blank = was.unwrap_or(&blank);
            if was == Some(g) {
                continue;
            }
            if was.is_some() && g.standard() == Some(g) {
                out.push(GroupChange::Edited(pb::MuscleGroupEdited {
                    id: g.id.clone(),
                    reset: true,
                    ..Default::default()
                }));
                continue;
            }
            let missing = |from: &MuscleGroup, of: &MuscleGroup| -> Vec<String> {
                let not_there = of.muscles.iter().filter(|m| !from.holds(m));
                not_there.cloned().collect()
            };
            out.push(GroupChange::Edited(pb::MuscleGroupEdited {
                id: g.id.clone(),
                create: was.is_none(),
                name: (g.name != was_or_blank.name).then(|| g.name.clone()),
                short_name: (g.short_name != was_or_blank.short_name).then(|| g.short_name.clone()),
                on_home: (was.is_none() || g.on_home != was_or_blank.on_home).then_some(g.on_home),
                target: g
                    .target
                    .filter(|_| g.target != was_or_blank.target)
                    .map(|t| pb::SetBand {
                        low: t.low,
                        high: t.high,
                    }),
                clear_target: g.target.is_none() && was_or_blank.target.is_some(),
                add_muscles: missing(was_or_blank, g),
                remove_muscles: missing(g, was_or_blank),
                reset: false,
            }));
        }
        // Where the changes so far leave them, against where they go.
        let mut left: Vec<&str> = self.iter().map(|g| g.id.as_str()).collect();
        left.retain(|id| now.get(id).is_some());
        left.extend(
            now.iter()
                .map(|g| g.id.as_str())
                .filter(|id| self.get(id).is_none()),
        );
        let order: Vec<&str> = now.iter().map(|g| g.id.as_str()).collect();
        if left != order {
            out.push(GroupChange::Ordered(
                order.into_iter().map(String::from).collect(),
            ));
        }
        out
    }

    /// What is wrong with these groups that isn't with `was`, each as where
    /// it is (`muscle_groups[my_push].name`) and what. One of the app's that
    /// comes later may be called what one of theirs is: both stay as they
    /// are, and it's no reason to refuse what they change next.
    pub fn problems_since(&self, was: &MuscleGroups) -> Vec<(String, String)> {
        // Of two with a name, whichever comes second is told of it.
        let what = |(at, message): &(String, String)| {
            if message.starts_with(SAME_NAME) {
                message.to_lowercase()
            } else {
                format!("{at}: {message}")
            }
        };
        let had: BTreeSet<String> = was.problems().iter().map(what).collect();
        let mut all = self.problems();
        all.retain(|problem| !had.contains(&what(problem)));
        all
    }

    /// What is wrong with these groups, each as where it is and what.
    pub fn problems(&self) -> Vec<(String, String)> {
        let mut out = Vec::new();
        if self.0.len() > MAX_GROUPS {
            out.push(("muscle_groups".into(), format!("more than {MAX_GROUPS}")));
        }
        for g in catalogue::standard_groups() {
            if self.get(&g.id).is_none() {
                out.push((
                    format!("muscle_groups[{}]", g.id),
                    "a standard group stays; to hide it, set its on_home to false".into(),
                ));
            }
        }
        let mut ids = BTreeSet::new();
        let mut names = BTreeSet::new();
        for g in self.iter() {
            let at = format!("muscle_groups[{}]", g.id);
            let mut err = |field: &str, message: String| {
                out.push((format!("{at}{field}"), message));
            };
            if !ids.insert(&g.id) {
                err("", "two groups have this id".into());
            }
            let own = g.id.strip_prefix(OWN_GROUP).is_some_and(|r| !r.is_empty());
            if g.standard().is_none() && !(own && crate::program::valid_key(&g.id)) {
                err(
                    "",
                    format!(
                        "there is no standard group {:?}; one of the person's own has an id starting {OWN_GROUP:?}, like \"{OWN_GROUP}push\" (lowercase letters, digits and underscores, at most 48)",
                        g.id
                    ),
                );
            }
            let name = g.name.trim();
            if name.is_empty() || name.chars().count() > GROUP_NAME_MAX {
                err(".name", format!("1 to {GROUP_NAME_MAX} characters"));
            }
            if !names.insert(name.to_lowercase()) {
                err(".name", format!("{SAME_NAME} {name:?}"));
            }
            let short = g.short_name.trim();
            if short.is_empty() || short.chars().count() > GROUP_SHORT_NAME_MAX {
                err(
                    ".short_name",
                    format!("1 to {GROUP_SHORT_NAME_MAX} characters; leave it out and it is made from the name"),
                );
            }
            if g.muscles.is_empty() {
                err(".muscles", "a group holds at least one muscle".into());
            }
            let mut held = BTreeSet::new();
            for m in &g.muscles {
                if catalogue::muscle(m).is_none() {
                    err(
                        ".muscles",
                        format!("no muscle {m:?}: get_muscles lists them, each with its id"),
                    );
                }
                if !held.insert(m) {
                    err(".muscles", format!("{m:?} is there twice"));
                }
            }
            if let Some(t) = g.target {
                if !(0..=100).contains(&t.low) || !(t.low..=100).contains(&t.high) {
                    err(".target", "low then high, each 0 to 100 sets a week".into());
                }
            }
        }
        out
    }
}

/// Whether an app could have made this edit: folding costs grow with what
/// it holds.
pub fn edit_is_sane(edit: &pb::MuscleGroupEdited) -> bool {
    let short = |text: &Option<String>| text.as_ref().is_none_or(|t| t.len() <= 400);
    let band = edit.target.as_ref();
    (standard(&edit.id).is_some() || edit.id.starts_with(OWN_GROUP))
        && crate::program::valid_key(&edit.id)
        && short(&edit.name)
        && short(&edit.short_name)
        && band.is_none_or(|t| (0..=100).contains(&t.low) && (t.low..=100).contains(&t.high))
        && edit.add_muscles.len() + edit.remove_muscles.len() <= 1000
}

/// One step of [`MuscleGroups::changes_to`].
#[derive(Clone, Debug, PartialEq)]
pub enum GroupChange {
    Removed(String),
    Edited(pb::MuscleGroupEdited),
    Ordered(Vec<String>),
}

#[cfg(test)]
mod tests;
