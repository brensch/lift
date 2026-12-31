//! The change of the sender's still waiting, which their next one goes on
//! from: read as if it were accepted now, and carried whole into the new
//! one, so the person answers one change.

use super::*;
use schlift_core::account::{Change, ChangeAnswer};

/// The programme and muscle groups a change makes, or why it no longer can; and the edits that
/// alone make it.
type ProgramAsked = (Result<(Program, MuscleGroups), String>, Option<Vec<Value>>);

/// What waits, taken apart.
#[derive(Clone, Default)]
pub(super) struct Before {
    /// "": nothing waits, or nothing of it is gone on from.
    pub id: String,
    pub note: String,
    pub title: String,
    /// The programme it makes, or why it no longer can; and the edits that
    /// alone make it.
    pub program: Option<ProgramAsked>,
    /// The weights it sets.
    pub weights: Vec<OverrideSet>,
    /// Its changes to a workout.
    pub workout: Option<(String, Vec<WorkoutMutation>)>,
    /// It was for a workout that is over: all of it lapsed, and none is
    /// gone on from. What to say of that.
    pub lapsed: Option<String>,
}

impl Before {
    /// The one `ctx`'s assistant has waiting on `account` that its next
    /// goes on from. Until every app reads what that takes, only one to
    /// the programme is.
    pub fn of(ctx: &Ctx<'_>, account: &Account) -> Self {
        let from = format!("person:{}", ctx.caller);
        let view = View::new(account, ctx.now);
        let waiting = if ctx.mcp.set_options {
            view.waiting_change(&from, ctx.client)
        } else {
            view.waiting_program(&from, ctx.client)
        };
        let before = waiting.map(|c| Self::read(c, account)).unwrap_or_default();
        // Corrections to done sets alone still go to a finished workout.
        let over = |id: &String, mutations: &[WorkoutMutation]| {
            let corrects = |m: &WorkoutMutation| {
                matches!(
                    m.mutation,
                    Some(schlift_core::pb::workout_mutation::Mutation::EditCompletedSet(_))
                )
            };
            *id != account.active_workout_id && !mutations.iter().all(corrects)
        };
        match &before.workout {
            Some((id, mutations)) if over(id, mutations) => Self {
                lapsed: Some(format!(
                    "your change {} was for a workout that is over, so none of it was made, its \
                     programme part too: send again what should still be",
                    before.id
                )),
                id: before.id,
                ..Self::default()
            },
            _ => before,
        }
    }

    fn read(change: &Change, account: &Account) -> Self {
        let mut before = Self {
            id: change.id.clone(),
            note: change.proposed.note.clone(),
            title: change.proposed.title.clone(),
            program: change
                .program_over(&account.program, &account.muscle_groups)
                .map(|(made, edits)| {
                    (
                        made.map_err(|e| e.to_string()),
                        (!edits.is_empty()).then(|| edits.to_vec()),
                    )
                }),
            ..Default::default()
        };
        for op in &change.proposed.ops {
            match op {
                ChangeOp::SetWeight(set) => before.weights.push(set.clone()),
                ChangeOp::Workout {
                    workout_id,
                    mutations,
                } => before.workout = Some((workout_id.clone(), mutations.clone())),
                _ => {}
            }
        }
        before
    }

    /// `note`, which speaks for all the card does; without one, the note
    /// it had.
    pub fn with_note(&self, note: &str) -> String {
        if note.is_empty() {
            self.note.clone()
        } else {
            note.to_string()
        }
    }

    /// The weights it sets and `more`: the last said of a lift is the one.
    pub fn with_weights(&self, more: Vec<OverrideSet>) -> Vec<OverrideSet> {
        let mut all = self.weights.clone();
        for set in more {
            all.retain(|s| s.exercise != set.exercise || s.clear_sets != set.clear_sets);
            all.push(set);
        }
        all
    }
}

/// The change `id` of the caller's, or how it was answered already.
pub(super) fn still_waiting(ctx: &Ctx<'_>, account: &Account, id: &str) -> Result<(), Failure> {
    let from = format!("person:{}", ctx.caller);
    let change = account
        .changes
        .iter()
        .find(|c| c.id == id && c.proposed.from == from)
        .ok_or_else(|| {
            Failure::Tool(format!(
                "no change {id:?} of yours (get_profile's changes); nothing changed"
            ))
        })?;
    let how = match change.answer {
        None => return Ok(()),
        Some((ChangeAnswer::Accepted, _)) => "accepted: it is made, so go on from it",
        Some((ChangeAnswer::Declined, _)) => "denied",
        Some((ChangeAnswer::Withdrawn, _)) => "withdrawn",
    };
    Err(Failure::Tool(format!(
        "change {id} was answered already: {how}. Nothing changed; send this without `replaces`"
    )))
}

/// `account` with `weights` set, or a lift's by-hand number of sets cleared,
/// where they can be: what a lift added after them is planned from.
pub(super) fn weigh(ctx: &Ctx<'_>, account: &mut Account, weights: &[OverrideSet]) {
    // In the order they are made.
    for set in weights {
        if set.clear_sets {
            if let Some(over) = account.overrides.get_mut(&set.exercise) {
                over.sets = set.sets;
            }
            continue;
        }
        // One that can't be is refused when the change is sent.
        let _ = Call::new(account, ctx.now, uuid::Uuid::new_v4().to_string()).set_override(
            schlift_core::pb::SetOverrideRequest {
                exercise: set.exercise.clone(),
                weight: set.weight,
                reps: set.reps,
                sets: set.sets,
            },
        );
    }
}
