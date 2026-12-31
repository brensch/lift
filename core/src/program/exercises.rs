//! A programme's lifts: a list in the picker's order, found by key without
//! walking it.
//!
//! The list and its index live together and change only through the
//! methods here, so the index can't fall out of step with the list. Reading
//! is the list's own (`Deref` to a slice): `iter`, `len`, `[n]`.

use std::hash::BuildHasher;
use std::ops::Deref;

use hashbrown::hash_table::Entry;
use hashbrown::HashTable;
use serde::{Deserialize, Deserializer, Serialize, Serializer};

use super::stored::StoredExercise;
use super::ExerciseDef;
use crate::collections::Hasher;

/// The lifts, in order, with each key's place in the list. A key named
/// twice (which [`super::validate`] refuses) finds the first, as a walk
/// would.
///
/// The index holds places only, found by hashing the list's own keys: a
/// key is kept once, and copying the lifts copies numbers, not names.
#[derive(Clone, Default)]
pub struct Exercises {
    list: Vec<ExerciseDef>,
    places: HashTable<usize>,
}

impl std::fmt::Debug for Exercises {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        self.list.fmt(f)
    }
}

impl Exercises {
    /// The lift named `key`.
    pub fn get(&self, key: &str) -> Option<&ExerciseDef> {
        self.position(key).map(|n| &self.list[n])
    }

    /// Where the lift named `key` is in the list.
    pub fn position(&self, key: &str) -> Option<usize> {
        let list = &self.list;
        self.places
            .find(hash(key), |&n| list[n].key == key)
            .copied()
    }

    /// Adds `lift` at the end.
    pub fn push(&mut self, lift: ExerciseDef) {
        self.list.push(lift);
        place(&mut self.places, &self.list, self.list.len() - 1);
    }

    /// Takes the lift at `index` out.
    pub fn remove(&mut self, index: usize) -> ExerciseDef {
        self.edit(|list| list.remove(index))
    }

    /// Changes the lift named `key`, if there is one, and says what `change`
    /// returned.
    pub fn update<R>(
        &mut self,
        key: &str,
        change: impl FnOnce(&mut ExerciseDef) -> R,
    ) -> Option<R> {
        let n = self.position(key)?;
        let out = change(&mut self.list[n]);
        // Only a new name moves anything in the index.
        if self.list[n].key != key {
            self.reindex();
        }
        Some(out)
    }

    /// Changes the list as a whole (every lift, their order, which there
    /// are); the index is made again after.
    pub fn edit<R>(&mut self, change: impl FnOnce(&mut Vec<ExerciseDef>) -> R) -> R {
        let out = change(&mut self.list);
        self.reindex();
        out
    }

    /// The lifts, as a list.
    pub fn into_vec(self) -> Vec<ExerciseDef> {
        self.list
    }

    /// The index made again from the list.
    fn reindex(&mut self) {
        self.places = HashTable::with_capacity(self.list.len());
        for n in 0..self.list.len() {
            place(&mut self.places, &self.list, n);
        }
    }
}

fn hash(key: &str) -> u64 {
    Hasher::default().hash_one(key)
}

/// Indexes the lift at place `n`, unless its key has a place already (a
/// key named twice keeps its first).
fn place(places: &mut HashTable<usize>, list: &[ExerciseDef], n: usize) {
    let key = &list[n].key;
    if let Entry::Vacant(slot) = places.entry(
        hash(key),
        |&at| list[at].key == *key,
        |&at| hash(&list[at].key),
    ) {
        slot.insert(n);
    }
}

impl Deref for Exercises {
    type Target = [ExerciseDef];

    fn deref(&self) -> &[ExerciseDef] {
        &self.list
    }
}

impl<'a> IntoIterator for &'a Exercises {
    type Item = &'a ExerciseDef;
    type IntoIter = std::slice::Iter<'a, ExerciseDef>;

    fn into_iter(self) -> Self::IntoIter {
        self.list.iter()
    }
}

impl From<Vec<ExerciseDef>> for Exercises {
    fn from(list: Vec<ExerciseDef>) -> Self {
        let mut lifts = Exercises {
            list,
            ..Exercises::default()
        };
        lifts.reindex();
        lifts
    }
}

impl FromIterator<ExerciseDef> for Exercises {
    fn from_iter<I: IntoIterator<Item = ExerciseDef>>(iter: I) -> Self {
        iter.into_iter().collect::<Vec<_>>().into()
    }
}

impl Extend<ExerciseDef> for Exercises {
    fn extend<I: IntoIterator<Item = ExerciseDef>>(&mut self, iter: I) {
        for lift in iter {
            self.push(lift);
        }
    }
}

/// Two programmes' lifts are the same when their lists are.
impl PartialEq for Exercises {
    fn eq(&self, other: &Self) -> bool {
        self.list == other.list
    }
}

/// Stored as the list alone, a built-in lift as what the person changed of
/// it.
impl Serialize for Exercises {
    fn serialize<S: Serializer>(&self, serializer: S) -> Result<S::Ok, S::Error> {
        serializer.collect_seq(self.list.iter().map(StoredAs))
    }
}

struct StoredAs<'a>(&'a ExerciseDef);

impl Serialize for StoredAs<'_> {
    fn serialize<S: Serializer>(&self, serializer: S) -> Result<S::Ok, S::Error> {
        match StoredExercise::changes(self.0) {
            Some(changes) => changes.serialize(serializer),
            None => self.0.serialize(serializer),
        }
    }
}

impl<'de> Deserialize<'de> for Exercises {
    fn deserialize<D: Deserializer<'de>>(deserializer: D) -> Result<Self, D::Error> {
        Vec::<ExerciseDef>::deserialize(deserializer).map(Exercises::from)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn lift(key: &str) -> ExerciseDef {
        ExerciseDef {
            key: key.into(),
            ..crate::program::unknown_exercise().clone()
        }
    }

    /// Every key, and one not there, found where a walk finds it.
    fn finds_as_a_walk(lifts: &Exercises, step: &str) {
        for key in lifts.iter().map(|e| e.key.as_str()).chain(["absent"]) {
            let walked = lifts.iter().position(|e| e.key == key);
            assert_eq!(lifts.position(key), walked, "{key} after {step}");
            assert_eq!(
                lifts.get(key).map(|e| &e.key),
                walked.map(|n| &lifts[n].key)
            );
        }
    }

    #[test]
    fn finds_what_a_walk_would_after_every_change() {
        let mut lifts: Exercises = vec![lift("squat"), lift("bench"), lift("squat")].into();
        finds_as_a_walk(&lifts, "from");
        lifts.push(lift("row"));
        finds_as_a_walk(&lifts, "push");
        lifts.push(lift("bench"));
        finds_as_a_walk(&lifts, "push of a key it has");
        // The first squat out: the second is found now.
        lifts.remove(0);
        finds_as_a_walk(&lifts, "remove");
        assert_eq!(lifts.position("squat"), Some(1));
        lifts.update("row", |e| e.description = "slow".into());
        finds_as_a_walk(&lifts, "update");
        lifts.update("bench", |e| e.key = "press".into());
        finds_as_a_walk(&lifts, "update that renames");
        assert_eq!(
            lifts.position("bench"),
            Some(3),
            "the other bench, now first"
        );
        lifts.extend([lift("curl"), lift("press")]);
        finds_as_a_walk(&lifts, "extend");
        lifts.edit(|list| list.reverse());
        finds_as_a_walk(&lifts, "edit");
    }

    #[test]
    fn stored_as_the_list() {
        let lifts: Exercises = vec![lift("squat")].into();
        let json = serde_json::to_string(&lifts).unwrap();
        assert_eq!(json, serde_json::to_string(&vec![lift("squat")]).unwrap());
        let back: Exercises = serde_json::from_str(&json).unwrap();
        assert_eq!(back, lifts);
        assert_eq!(back.position("squat"), Some(0));
    }
}
