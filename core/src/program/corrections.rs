//! Built-in lifts that shipped counting the wrong thing (a plank in reps, a
//! one-arm row without "each side"), put right in a programme that holds
//! them as they shipped. The built-in programme has them right; an account's
//! own copy of it doesn't until it is set again (the server's
//! `correct_programs`).

use super::{Measure, Program};

/// Held or done for time, and shipped counting reps.
const TIMED: &[&str] = &["plank", "mountain_climber"];

/// Done one side at a time, and shipped not saying so.
const PER_SIDE: &[&str] = &[
    "banded_lateral_walk",
    "bulgarian_split_squat",
    "concentration_curl",
    "curtsy_lunge",
    "dumbbell_row",
    "glute_kickback",
    "lunge",
    "single_leg_hip_thrust",
    "step_up",
    "tricep_kickback",
    "walking_lunge",
];

/// Done with one dumbbell, and shipped as a pair.
const ONE_DUMBBELL: &[&str] = &["tricep_kickback"];

/// A range that stops short of this was reps, not seconds; one that
/// reaches it is the person's own hold, kept.
const SHORTEST_HOLD: i32 = 20;

impl Program {
    /// This programme with those lifts right, or None when they are. Only
    /// what was wrong changes: a lift's sets, rest and the rest are theirs.
    pub fn corrected(&self) -> Option<Program> {
        if self.small() {
            return None; // The app's own exercises are right where they are read.
        }
        let builtin = Program::builtin_before();
        let mut program = self.clone();
        let mut changed = false;
        for key in TIMED {
            changed |= program.exercises.update(key, |lift| {
                if lift.measure != Measure::Reps {
                    return false;
                }
                lift.measure = Measure::Seconds;
                if lift.settings.reps.is_none_or(|r| r.high() < SHORTEST_HOLD) {
                    lift.settings.reps = builtin.exercise(key).and_then(|b| b.settings.reps);
                }
                true
            }) == Some(true);
        }
        for key in PER_SIDE {
            changed |= program
                .exercises
                .update(key, |lift| !std::mem::replace(&mut lift.per_side, true))
                == Some(true);
        }
        for key in ONE_DUMBBELL {
            changed |= program
                .exercises
                .update(key, |lift| !std::mem::replace(&mut lift.one_dumbbell, true))
                == Some(true);
        }
        changed.then_some(program)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::program::{check, Reps};

    /// The built-in programme as it shipped until these were put right.
    fn as_shipped() -> Program {
        let mut p = (*Program::builtin_before()).clone();
        for key in TIMED {
            p.exercises.update(key, |e| {
                e.measure = Measure::Reps;
                e.settings.reps = Some(Reps::Range(5, 15));
            });
        }
        for key in PER_SIDE {
            p.exercises.update(key, |e| e.per_side = false);
        }
        for key in ONE_DUMBBELL {
            p.exercises.update(key, |e| e.one_dumbbell = false);
        }
        p
    }

    #[test]
    fn the_built_in_programme_is_right_and_one_as_shipped_becomes_it() {
        let builtin = Program::builtin_before();
        for key in TIMED.iter().chain(PER_SIDE).chain(ONE_DUMBBELL) {
            assert!(builtin.knows(key), "{key}");
        }
        assert_eq!(builtin.corrected(), None);
        let corrected = as_shipped().corrected().unwrap();
        assert_eq!(corrected, *builtin);
        assert_eq!(corrected.corrected(), None);
        assert!(check(&corrected).iter().all(|p| !p.error));
    }

    /// What the person chose stays: a plank already in seconds, a range
    /// that was seconds in all but name, their sets.
    #[test]
    fn what_the_person_chose_stays() {
        let mut p = as_shipped();
        p.exercises.update("plank", |e| {
            e.settings.reps = Some(Reps::Range(30, 60));
            e.settings.sets = Some(4);
        });
        p.exercises.update("mountain_climber", |e| {
            e.measure = Measure::Seconds;
            e.settings.reps = Some(Reps::Range(10, 15));
        });
        let corrected = p.corrected().unwrap();
        let plank = corrected.exercise("plank").unwrap();
        assert_eq!(plank.measure, Measure::Seconds);
        assert_eq!(plank.settings.reps, Some(Reps::Range(30, 60)));
        assert_eq!(plank.settings.sets, Some(4));
        assert_eq!(
            corrected.exercise("mountain_climber"),
            p.exercise("mountain_climber")
        );
    }
}
