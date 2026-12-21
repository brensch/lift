//! What happens in a workout: started, its sets planned, done and corrected, its
//! lifts changed, noted, ended.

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

/// A set was begun: the lift is under way.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct SetStarted {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub proposed_set_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub started_at_ms: i64,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct SetCompleted {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub proposed_set_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub actual_reps: i32,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub actual_weight: f32,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub completed_at_ms: i64,
}

/// A done set's reps or weight corrected.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct SetEdited {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub completed_set_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub actual_reps: i32,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub actual_weight: f32,
}

/// A done set taken back.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct SetUndone {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub completed_set_id: String,
}

/// The ramp's question after a full rung: how many more reps were left
/// (`crate::pb::RepsLeft`), or a jump in pounds to take instead.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct RungAnswered {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub proposed_set_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub reps_left: i32,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub jump_lb: f32,
}

/// How the person said a lift went, once its sets were done with every rep
/// hit (`crate::pb::LiftAnswer`). The last one said before the workout ended
/// counts.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct LiftAnswered {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub exercise: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub answer: i32,
}

/// The reps left in the tank after a set (`crate::pb::RepsLeft`), recorded
/// on the done set. Only apps before 26.51.8 asked.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct EffortAnswered {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub proposed_set_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub reps_left: i32,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct WarmupsSkipped {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub exercise: String,
    /// The one warmup skipped; empty for every undone warmup of the exercise.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub proposed_set_id: String,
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

/// A lift's weight (pounds) and reps changed by hand mid-workout.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct ExerciseAdjusted {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub exercise: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub working_weight: f32,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub target_reps: i32,
    /// How many working sets the exercise has from here on; 0 leaves them.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub sets: i32,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct ExerciseRemoved {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub exercise: String,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct ExercisesReordered {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub exercises: Vec<String>,
}

/// Undone sets of a workout under way changed one by one: what a change
/// leaves out stays. A rest given for a done set is the rest after it.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct SetsPlanned {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub sets: Vec<SetPlanned>,
}

/// One set's changes, by the proposed set's id.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct SetPlanned {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub proposed_set_id: String,
    /// Pounds.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub target_weight: Option<f32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub target_reps: Option<i32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub rest_seconds: Option<i32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub amrap: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub tempo: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub skipped: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub cancelled: Option<bool>,
}

/// Lifts of a workout under way made one group (superset, circuit): their
/// undone sets alternate. `rest_seconds` ends the last lift's round (0:
/// its own rest); the others' end on the program's transition rest.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct ExercisesGrouped {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub exercises: Vec<String>,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub rest_seconds: i32,
}

/// Lifts of a workout under way taken out of their groups.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct ExercisesUngrouped {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub exercises: Vec<String>,
}

/// The multiplayer session a workout was trained in.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct SessionSet {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub session_id: String,
}

/// A note written during a workout, or one changed: `note_id` is the
/// event's own for a new note, another's to replace its text (empty text
/// removes it). A new one was written at the event's time; `set_id` is the
/// proposed set it is about ("" for the whole workout). `draft`: written
/// but not submitted, kept to go back to; a change without it submits it.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct WorkoutNoted {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub note_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub text: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub set_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub draft: bool,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct WorkoutEnded {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub ended_at_ms: i64,
    /// How it went, 0 to 4, as said when it was saved; none when not said.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub rating: Option<i32>,
}

/// A workout thrown away, under way or finished: it is gone from the
/// account, as if it never happened. Its events stay in the history.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct WorkoutDiscarded {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    /// Who threw it away when it wasn't the person: `person:<name>` for a
    /// change someone sent them that they accepted. Empty: the person.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub author: String,
}

/// A finished workout's end moved: a correction, for one left running long
/// after its training. Its heart rate after the new end goes with it.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct WorkoutEndMoved {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub ended_at_ms: i64,
}
