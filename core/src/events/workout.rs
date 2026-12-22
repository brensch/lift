//! The facts of a workout that hold a part of its program: its start, and
//! lifts added to it. The rest are their messages (`events.proto`).

use super::*;

/// A workout began, its id the event's: each lift's decision, in order,
/// planned when it started. Everything it needs to fold is in its own
/// events — its name and unit too — so a session partner's phone folds it
/// from those alone.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct WorkoutStarted {
    /// The template's name then, or "Workout" without one.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub name: String,
    /// The unit it was planned in (`crate::pb::WeightUnit`).
    #[serde(skip_serializing_if = "crate::is_default")]
    pub unit: i32,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub started_at_ms: i64,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub template_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub decisions: Vec<ExerciseDecision>,
    /// The workout's motivational quote, as picked at the start.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub motivation: String,
    /// Who came up with it, by username.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub motivation_by: String,
    /// What laying its sets out reads, as that program had it; None for the
    /// built-in rules.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub rules: Option<Box<Rules>>,
}

/// Lifts added to a workout under way, each planned when added, in order.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct ExercisesAdded {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub decisions: Vec<ExerciseDecision>,
    /// The added lifts as the program defined them, for laying them out.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub definitions: Vec<ExerciseDef>,
}
