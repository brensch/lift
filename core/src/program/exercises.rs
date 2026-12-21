//! A programme's lifts: a list in the picker's order, found by key without
//! walking it.
//!
//! The list and its index live together and change only through the
//! methods here, so the index can't fall out of step with the list. Reading
//! is the list's own (`Deref` to a slice): `iter`, `len`, `[n]`. Copies
//! share the index until one of them changes.

use std::ops::Deref;
use std::sync::Arc;

use serde::{Deserialize, Deserializer, Serialize, Serializer};

use super::ExerciseDef;
use crate::collections::FastMap;

/// The lifts, in order, with each key's place in the list. A key named
/// twice (which [`super::validate`] refuses) finds the first, as a walk
/// would.
#[derive(Clone, Debug, Default)]
pub struct Exercises {
    list: Vec<ExerciseDef>,
    places: Arc<FastMap<String, usize>>,
}

impl Exercises {
    /// The lift named `key`.
    pub fn get(&self, key: &str) -> Option<&ExerciseDef> {
        self.position(key).map(|n| &self.list[n])
    }

    /// Where the lift named `key` is in the list.
    pub fn position(&self, key: &str) -> Option<usize> {
        self.places.get(key).copied()
    }

    /// Adds `lift` at the end.
    pub fn push(&mut self, lift: ExerciseDef) {
        let next = self.list.len();
        Arc::make_mut(&mut self.places)
            .entry(lift.key.clone())
            .or_insert(next);
        self.list.push(lift);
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
        Some(self.edit(|list| change(&mut list[n])))
    }

    /// Changes the list as a whole (every lift, their order, which there
    /// are); the index is made again after.
    pub fn edit<R>(&mut self, change: impl FnOnce(&mut Vec<ExerciseDef>) -> R) -> R {
        let out = change(&mut self.list);
        self.places = index(&self.list);
        out
    }

    /// The lifts, as a list.
    pub fn into_vec(self) -> Vec<ExerciseDef> {
        self.list
    }
}

fn index(list: &[ExerciseDef]) -> Arc<FastMap<String, usize>> {
    let mut places = FastMap::with_capacity_and_hasher(list.len(), Default::default());
    for (n, lift) in list.iter().enumerate() {
        places.entry(lift.key.clone()).or_insert(n);
    }
    Arc::new(places)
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
        let places = index(&list);
        Exercises { list, places }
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

/// Stored as the list alone.
impl Serialize for Exercises {
    fn serialize<S: Serializer>(&self, serializer: S) -> Result<S::Ok, S::Error> {
        self.list.serialize(serializer)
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

    #[test]
    fn finds_what_a_walk_would_after_every_change() {
        let mut lifts: Exercises = vec![lift("squat"), lift("bench"), lift("squat")].into();
        assert_eq!(lifts.position("squat"), Some(0));
        lifts.push(lift("row"));
        assert_eq!(lifts.position("row"), Some(3));
        lifts.remove(0);
        assert_eq!(lifts.position("squat"), Some(1));
        assert_eq!(lifts.position("bench"), Some(0));
        lifts.update("bench", |e| e.key = "press".into());
        assert_eq!(lifts.get("bench"), None);
        assert_eq!(lifts.position("press"), Some(0));
        lifts.edit(|list| list.reverse());
        for (n, e) in lifts.iter().enumerate() {
            assert_eq!(
                lifts.iter().position(|x| x.key == e.key),
                lifts.position(&e.key),
                "{n}"
            );
        }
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
