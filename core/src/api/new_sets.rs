//! The sets a change adds, named before they exist: a later part of the same
//! change can be about them.

use super::*;

/// The sets a run of changes to one workout makes (a lift added, a set
/// logged), by what the later ones call them: a set's own id comes from the
/// event that makes it, and that's only written once the person accepts.
/// "new.2.0" is the first set the third change made.
pub struct NewSets {
    known: FastSet<String>,
    /// Each made set's name and id.
    made: Vec<(String, String)>,
    /// The working ones by theirs, "new.2.w0" the first the third change
    /// made: a weight changed again makes warmups anew, and how many is
    /// left to make depends on when.
    working: Vec<(String, String)>,
    changes: usize,
}

impl NewSets {
    /// Before the first change to `workout_id`.
    pub fn of(account: &Account, workout_id: &str) -> Self {
        Self {
            known: Self::ids(account, workout_id).collect(),
            made: Vec::new(),
            working: Vec::new(),
            changes: 0,
        }
    }

    fn ids<'a>(account: &'a Account, workout_id: &str) -> impl Iterator<Item = String> + 'a {
        account.workout(workout_id).into_iter().flat_map(|w| {
            let planned = w.proposed_sets.iter().map(|s| s.id.clone());
            planned.chain(w.completed_sets.iter().map(|s| s.id.clone()))
        })
    }

    /// The next change was made: what it made is named.
    pub fn applied(&mut self, account: &Account, workout_id: &str) {
        let change = self.changes;
        let new: Vec<String> = Self::ids(account, workout_id)
            .filter(|id| !self.known.contains(id))
            .collect();
        let works: Vec<String> = account
            .workout(workout_id)
            .into_iter()
            .flat_map(|w| &w.proposed_sets)
            .filter(|s| s.is_working() && new.contains(&s.id))
            .map(|s| s.id.clone())
            .collect();
        for (n, id) in works.into_iter().enumerate() {
            self.working.push((format!("new.{change}.w{n}"), id));
        }
        for (n, id) in new.into_iter().enumerate() {
            self.known.insert(id.clone());
            self.made.push((format!("new.{change}.{n}"), id));
        }
        self.changes += 1;
    }

    /// Sets called by their ids in `m`, by name instead: a working set by
    /// its place among those, once every app reads that (`set_options`).
    pub fn to_names(&self, m: &mut workout_mutation::Mutation, set_options: bool) {
        if set_options {
            Self::swap(&self.working, m, |(name, id)| (id, name));
        }
        Self::swap(&self.made, m, |(name, id)| (id, name));
    }

    /// Sets called by name in `m`, by their ids.
    pub(super) fn to_ids(&self, m: &mut workout_mutation::Mutation) {
        Self::swap(&self.working, m, |(name, id)| (name, id));
        Self::swap(&self.made, m, |(name, id)| (name, id));
    }

    fn swap<'a>(
        made: &'a [(String, String)],
        m: &mut workout_mutation::Mutation,
        way: impl Fn(&'a (String, String)) -> (&'a String, &'a String),
    ) {
        for id in named_sets(m) {
            if let Some((_, to)) = made.iter().map(&way).find(|(from, _)| *from == id) {
                id.clone_from(to);
            }
        }
    }
}

/// Every set a change to a workout names.
fn named_sets(m: &mut workout_mutation::Mutation) -> Vec<&mut String> {
    use workout_mutation::Mutation as M;
    match m {
        M::CompleteSet(r) => vec![&mut r.proposed_set_id],
        M::StartSet(r) => vec![&mut r.proposed_set_id],
        M::SkipWarmups(r) => vec![&mut r.proposed_set_id],
        M::AnswerRung(r) => vec![&mut r.proposed_set_id],
        M::AnswerEffort(r) => vec![&mut r.proposed_set_id],
        M::EditCompletedSet(r) => vec![&mut r.completed_set_id],
        M::DeleteCompletedSet(r) => vec![&mut r.completed_set_id],
        M::WriteNote(r) => vec![&mut r.set_id],
        M::PlanSets(r) => r.sets.iter_mut().map(|s| &mut s.proposed_set_id).collect(),
        M::AddExercises(_)
        | M::AnswerLift(_)
        | M::AdjustExerciseWeight(_)
        | M::RemoveExercise(_)
        | M::ReorderExercises(_)
        | M::GroupExercises(_)
        | M::UngroupExercises(_)
        | M::SetSession(_)
        | M::EndWorkout(_) => Vec::new(),
    }
}
