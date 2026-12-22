//! The facts that hold a program, or a part of one: set, edited, and
//! sign-up's workouts.

use super::*;

/// The account's program, whole, as validated when it was set: every
/// exercise, workout, progression and number the planner reads. The
/// latest one plans; workouts started under an earlier one keep it.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct ProgramSet {
    pub program: ProgramRef,
    /// Who set it: `app`, `builtin`, `person:<name>` for a change they sent
    /// (their own assistant's too), or `mcp:<client>`, an assistant's from
    /// before its changes waited for a yes.
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub author: String,
    /// Their one line on why.
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub note: String,
}

/// One change to the program's workouts, made in the app (the template
/// editor, the rotation, the library). It applies to whatever program is
/// current when it folds, so an edit made offline lands on a program set
/// meanwhile instead of undoing it. One that would leave the program
/// invalid (a workout of lifts it no longer has) folds as nothing.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct ProgramEdited {
    pub edit: WorkoutsEdit,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(tag = "op", rename_all = "snake_case")]
pub enum WorkoutsEdit {
    /// The workout as given: in its place when the program has its id,
    /// at the end when not.
    Save {
        workout: WorkoutDef,
    },
    Delete {
        workout_id: String,
    },
    /// The workouts in this order (any not named after, as they were);
    /// with `rotation_count`, those named in the first that many places are
    /// the rotation and the others named are reserves.
    Reorder {
        workout_ids: Vec<String>,
        rotation_count: Option<i32>,
    },
    /// Copies (of library entries) at the end; one whose id the program
    /// has already is skipped.
    Add {
        workouts: Vec<WorkoutDef>,
    },
}

/// Sign-up's choices: the unit, a starting weight per lift, and the
/// workouts picked (library copies, the rotation), which join the program
/// when it has none yet.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct Onboarded {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub unit: i32,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub starting_weights: Vec<ExerciseWeight>,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workouts: Vec<WorkoutDef>,
}
