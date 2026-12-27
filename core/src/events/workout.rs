//! The facts of a workout that hold a part of its program: its start, and
//! lifts added to it. The rest are their messages (`events.proto`).

use super::wire::{document, read_document, AsMessage};
use crate::pb;
use crate::pb::ExerciseDecision;
use crate::program::{ExerciseDef, Rules};

/// A workout began, its id the event's: each lift's decision, in order,
/// planned when it started. Everything it needs to fold is in its own
/// events — its name and unit too — so a session partner's phone folds it
/// from those alone.
#[derive(Clone, Debug, PartialEq, Default)]
pub struct WorkoutStarted {
    /// The template's name then, or "Workout" without one.
    pub name: String,
    /// The unit it was planned in (`crate::pb::WeightUnit`).
    pub unit: i32,
    pub started_at_ms: i64,
    pub template_id: String,
    pub decisions: Vec<ExerciseDecision>,
    /// The workout's motivational quote, as picked at the start.
    pub motivation: String,
    /// Who came up with it, by username.
    pub motivation_by: String,
    /// What laying its sets out reads, as that program had it; None for the
    /// built-in rules.
    pub rules: Option<Box<Rules>>,
    /// Its last set done is the one recorded last, whatever the clock said,
    /// and a calibration rung settles once.
    pub done_in_order: bool,
}

impl AsMessage for WorkoutStarted {
    type Message = pb::WorkoutStarted;

    fn to_message(&self) -> pb::WorkoutStarted {
        let WorkoutStarted {
            name,
            unit,
            started_at_ms,
            template_id,
            decisions,
            motivation,
            motivation_by,
            rules,
            done_in_order,
        } = self;
        pb::WorkoutStarted {
            name: name.clone(),
            unit: *unit,
            started_at_ms: *started_at_ms,
            template_id: template_id.clone(),
            decisions: decisions.clone(),
            motivation: motivation.clone(),
            motivation_by: motivation_by.clone(),
            rules_json: rules.as_deref().map(document).unwrap_or_default(),
            done_in_order: *done_in_order,
        }
    }

    fn from_message(message: pb::WorkoutStarted) -> Result<Self, String> {
        let pb::WorkoutStarted {
            name,
            unit,
            started_at_ms,
            template_id,
            decisions,
            motivation,
            motivation_by,
            rules_json,
            done_in_order,
        } = message;
        Ok(WorkoutStarted {
            name,
            unit,
            started_at_ms,
            template_id,
            decisions,
            motivation,
            motivation_by,
            rules: match rules_json.as_str() {
                "" => None,
                json => Some(Box::new(read_document(json)?)),
            },
            done_in_order,
        })
    }
}

/// Lifts added to a workout under way, each planned when added, in order.
#[derive(Clone, Debug, PartialEq, Default)]
pub struct ExercisesAdded {
    pub workout_id: String,
    pub decisions: Vec<ExerciseDecision>,
    /// The added lifts as the program defined them, for laying them out.
    pub definitions: Vec<ExerciseDef>,
}

impl AsMessage for ExercisesAdded {
    type Message = pb::ExercisesAdded;

    fn to_message(&self) -> pb::ExercisesAdded {
        let ExercisesAdded {
            workout_id,
            decisions,
            definitions,
        } = self;
        pb::ExercisesAdded {
            workout_id: workout_id.clone(),
            decisions: decisions.clone(),
            definitions_json: definitions.iter().map(document).collect(),
        }
    }

    fn from_message(message: pb::ExercisesAdded) -> Result<Self, String> {
        let pb::ExercisesAdded {
            workout_id,
            decisions,
            definitions_json,
        } = message;
        Ok(ExercisesAdded {
            workout_id,
            decisions,
            definitions: definitions_json
                .iter()
                .map(|json| read_document(json))
                .collect::<Result<_, _>>()?,
        })
    }
}
