//! Two phones change a programme, one of them away: the one deletes a lift,
//! the other puts it in a workout. Each was right on its phone, but together
//! they name what isn't there, and nothing more could be changed. Once an
//! account counts by small muscles, whatever an event leaves named and
//! missing is brought back as the log last had it, or the name is dropped.
//!
//! A lift the log never had is one only a newer app knows: its name stays
//! until this one knows it too (`program::check_folded`).

use super::*;
use crate::program::{check_folded, percent_too_high, ExerciseDef, Problem, Settings, STRAIGHT};

/// The most schemes brought back beside a programme's own: what one may
/// hold (`program::validate`).
const MAX_SCHEMES: usize = 50;

impl Account {
    /// An own exercise as the log last had it: as it was when it was taken
    /// away, else in the last programme that held it.
    fn last_had(&self, key: &str) -> Option<ExerciseDef> {
        if let Some(gone) = self.gone_exercises.iter().find(|e| e.key == key) {
            return Some(gone.clone());
        }
        let held = |program: &ProgramRef| {
            let own = |p: &Program| p.exercises.get(key).filter(|e| !e.builtin).cloned();
            if program.small() {
                return own(program);
            }
            program.exercises.get(key)?;
            own(&before::converted(program, program).program)
        };
        self.programs.iter().rev().find_map(|v| held(&v.program))
    }

    /// Those of `named` the programme lacks, brought back where the log has
    /// them.
    fn bring_back(&mut self, named: impl IntoIterator<Item = String>) {
        for key in named {
            if self.program.knows(&key) {
                continue;
            }
            let Some(exercise) = self.last_had(&key) else {
                continue;
            };
            self.gone_exercises.retain(|e| e.key != key);
            let program = Arc::make_mut(&mut self.program.0);
            program.exercises.edit(|list| list.push(exercise));
        }
    }

    /// The lifts its workouts and phases name.
    fn named_lifts(&self) -> BTreeSet<String> {
        let program = &self.program;
        let workouts = program.workouts.iter().flat_map(|w| w.exercises.iter());
        let phases = program.phases.iter().flat_map(|p| p.lifts.keys());
        workouts.chain(phases).cloned().collect()
    }

    /// After `event`: a lift taken away on one phone, whenever that was, that
    /// another went on to do is there again.
    pub(super) fn mend_lifts(&mut self, event: &Event) {
        if !self.edited_small {
            return;
        }
        let named: BTreeSet<String> = match &event.fact {
            Fact::HeartRateRecorded(_) => return,
            Fact::OverrideSet(set) => [set.exercise.clone()].into(),
            Fact::Onboarded(_) | Fact::HistoryImported(_) => self.exercises_used(),
            _ => {
                let record = event.workout_id().and_then(|id| self.workout(id));
                let sets = record.iter().flat_map(|r| &r.proposed_sets);
                let missing = sets.filter(|s| !self.program.knows(&s.exercise));
                missing.map(|s| s.exercise.clone()).collect()
            }
        };
        let missing = named.iter().any(|key| !self.program.knows(key));
        // A lift edited to say one is easier or harder that has gone.
        let edited = matches!(event.fact, Fact::ExerciseEdited(_));
        if !missing && !edited {
            return;
        }
        self.bring_back(named);
        self.mend_hints();
        // A lift's new scheme comes after it (`api::Call::record_small`), so
        // none is dropped here.
        self.bring_back_schemes();
    }

    /// Whether `edited` is of a lift that has gone: it is made to the lift as
    /// it is kept, which comes back with it if it does.
    pub(super) fn edit_gone(&mut self, edited: &crate::pb::ExerciseEdited) -> bool {
        let key = &edited.exercise;
        if edited.builtin || edited.create || self.program.knows(key) {
            return false;
        }
        let Some(had) = self.last_had(key) else {
            return false;
        };
        let mut with = (*self.program).clone();
        with.exercises.edit(|list| list.push(had));
        with.edit_exercise(edited);
        self.gone_exercises.retain(|e| e.key != *key);
        self.gone_exercises.extend(with.exercises.get(key).cloned());
        true
    }

    /// The account's programme with its workouts changed to `program`'s, each
    /// name in it of something there; an error, and nothing changed, if it
    /// isn't sound then.
    pub(super) fn mend_edited(&mut self, program: Program) -> Result<(), Problem> {
        let was = (self.program.clone(), self.gone_exercises.clone());
        self.program = ProgramRef::new(program);
        self.bring_back(self.named_lifts());
        self.mend_hints();
        self.bring_back_schemes();
        // A lift's own may name one still to come.
        drop_schemes(Arc::make_mut(&mut self.program.0), false);
        let mut checked = (*self.program).clone();
        drop_schemes(&mut checked, true);
        let problem = check_folded(&checked).into_iter().find(|p| p.error);
        problem.map_or(Ok(()), |problem| {
            (self.program, self.gone_exercises) = was;
            Err(problem)
        })
    }

    /// After a programme is set, `document` as it came: every name in it, and
    /// every lift they have done, is of something there.
    pub(super) fn mend_program(&mut self, document: &Program) {
        self.bring_back(self.named_lifts());
        self.bring_back(self.exercises_used());
        self.mend_hints();
        self.bring_back_schemes();
        drop_schemes(Arc::make_mut(&mut self.program.0), true);
        // A lift's share of their max from the one phone, and its reps in a
        // workout or a phase from the other: how it goes on is as the
        // programme that came has it, which was sound, and so are its own
        // reps, where those are what is too many.
        let came = |key: &str| document.exercise(key).map(|e| e.settings.clone());
        for key in percent_too_high(&self.program) {
            let came = came(&key).unwrap_or_default();
            self.change_settings(&key, |s| s.progression = came.progression);
        }
        for key in percent_too_high(&self.program) {
            let came = came(&key).unwrap_or_default();
            self.change_settings(&key, |s| s.reps = came.reps);
        }
        drop_schemes(Arc::make_mut(&mut self.program.0), true);
    }

    fn change_settings(&mut self, key: &str, change: impl FnOnce(&mut Settings)) {
        let program = Arc::make_mut(&mut self.program.0);
        program.change_exercise(key, |e| change(&mut e.settings));
    }

    /// An easier or harder lift that was taken away is only a suggestion:
    /// it isn't brought back for that.
    pub(super) fn mend_hints(&mut self) {
        let gone =
            |to: &str| !to.is_empty() && !self.program.knows(to) && self.last_had(to).is_some();
        let lifts: Vec<(String, bool, bool)> = self
            .program
            .exercises
            .iter()
            .map(|e| (e.key.clone(), gone(&e.easier), gone(&e.harder)))
            .filter(|(_, easier, harder)| *easier || *harder)
            .collect();
        let program = Arc::make_mut(&mut self.program.0);
        for (key, easier, harder) in lifts {
            program.change_exercise(&key, |e| {
                if easier {
                    e.easier.clear();
                }
                if harder {
                    e.harder.clear();
                }
            });
        }
    }

    /// Schemes the settings name and the programme lacks, as the last
    /// programme that had each has it.
    fn bring_back_schemes(&mut self) {
        for name in missing_schemes(&self.program) {
            let had = self.programs.iter().rev();
            let Some(had) = had.filter_map(|v| v.program.schemes.get(&name)).next() else {
                continue;
            };
            let program = Arc::make_mut(&mut self.program.0);
            let full = program.schemes.values().filter(|s| s.like.is_empty());
            if had.like.is_empty() && full.count() >= MAX_SCHEMES {
                continue;
            }
            let mut scheme = had.clone();
            // A version is of one that is there and isn't a version itself.
            let root = program.schemes.get(&scheme.like);
            if root.is_none_or(|root| !root.like.is_empty())
                || program.schemes.values().any(|s| s.like == name)
            {
                scheme.like.clear();
            }
            program.schemes.insert(name, scheme);
        }
    }
}

/// The schemes settings name that the programme lacks.
fn missing_schemes(program: &Program) -> BTreeSet<String> {
    all_settings(program)
        .filter_map(|s| s.scheme.clone())
        .filter(|name| name != STRAIGHT && !program.schemes.contains_key(name))
        .collect()
}

/// Names of schemes that aren't there, dropped: those sets are laid out as
/// the lift's are otherwise. Of the lifts' own settings too, or not.
fn drop_schemes(program: &mut Program, lifts_too: bool) {
    let missing = missing_schemes(program);
    if missing.is_empty() {
        return;
    }
    let drop = |s: &mut Settings| {
        if s.scheme.as_ref().is_some_and(|name| missing.contains(name)) {
            s.scheme = None;
        }
    };
    if lifts_too {
        let keys: Vec<String> = program.exercises.iter().map(|e| e.key.clone()).collect();
        for key in keys {
            program.change_exercise(&key, |e| drop(&mut e.settings));
        }
    }
    for w in &mut program.workouts {
        drop(&mut w.settings);
        w.lifts.values_mut().for_each(drop);
    }
    for p in &mut program.phases {
        drop(&mut p.settings);
        p.lifts.values_mut().for_each(drop);
    }
}

/// Every settings of a programme that may name a scheme, but its defaults,
/// which come with the schemes.
fn all_settings(p: &Program) -> impl Iterator<Item = &Settings> {
    let lifts = p.exercises.iter().map(|e| &e.settings);
    let workouts = p.workouts.iter();
    let workouts = workouts.flat_map(|w| w.lifts.values().chain([&w.settings]));
    let phases = p.phases.iter();
    let phases = phases.flat_map(|p| p.lifts.values().chain([&p.settings]));
    lifts.chain(workouts).chain(phases)
}
