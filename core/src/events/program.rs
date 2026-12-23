//! The facts that hold a program, or a part of one: set, edited, and
//! sign-up's workouts. The rest are their messages (`events.proto`).

use super::wire::{document, read_document, AsMessage};
use crate::pb;
use crate::pb::program_edited::{AddWorkouts, DeleteWorkout, Edit, ReorderWorkouts, SaveWorkout};
use crate::pb::ExerciseWeight;
use crate::program::{ProgramRef, WorkoutDef};

/// The account's program, whole, as validated when it was set: every
/// exercise, workout, progression and number the planner reads. The
/// latest one plans; workouts started under an earlier one keep it.
#[derive(Clone, Debug, PartialEq)]
pub struct ProgramSet {
    pub program: ProgramRef,
    /// Who set it: `app`, `builtin`, `person:<name>` for a change they sent
    /// (their own assistant's too), or `mcp:<client>`, an assistant's from
    /// before its changes waited for a yes.
    pub author: String,
    /// Their one line on why.
    pub note: String,
}

impl AsMessage for ProgramSet {
    type Message = pb::ProgramSet;

    fn to_message(&self) -> pb::ProgramSet {
        let ProgramSet {
            program,
            author,
            note,
        } = self;
        pb::ProgramSet {
            program_json: document(&**program),
            author: author.clone(),
            note: note.clone(),
        }
    }

    fn from_message(message: pb::ProgramSet) -> Result<Self, String> {
        let pb::ProgramSet {
            program_json,
            author,
            note,
        } = message;
        Ok(ProgramSet {
            program: ProgramRef::new(read_document(&program_json)?),
            author,
            note,
        })
    }
}

/// One change to the program's workouts, made in the app (the template
/// editor, the rotation, the library). It applies to whatever program is
/// current when it folds, so an edit made offline lands on a program set
/// meanwhile instead of undoing it. One that would leave the program
/// invalid (a workout of lifts it no longer has) folds as nothing.
#[derive(Clone, Debug, PartialEq)]
pub struct ProgramEdited {
    pub edit: WorkoutsEdit,
}

#[derive(Clone, Debug, PartialEq)]
pub enum WorkoutsEdit {
    /// The workout as given: in its place when the program has its id,
    /// at the end when not.
    Save {
        workout: Box<WorkoutDef>,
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

impl AsMessage for ProgramEdited {
    type Message = pb::ProgramEdited;

    fn to_message(&self) -> pb::ProgramEdited {
        let ProgramEdited { edit } = self;
        pb::ProgramEdited {
            edit: Some(match edit {
                WorkoutsEdit::Save { workout } => Edit::Save(SaveWorkout {
                    workout_json: document(workout),
                }),
                WorkoutsEdit::Delete { workout_id } => Edit::Delete(DeleteWorkout {
                    workout_id: workout_id.clone(),
                }),
                WorkoutsEdit::Reorder {
                    workout_ids,
                    rotation_count,
                } => Edit::Reorder(ReorderWorkouts {
                    workout_ids: workout_ids.clone(),
                    rotation_count: *rotation_count,
                }),
                WorkoutsEdit::Add { workouts } => Edit::Add(AddWorkouts {
                    workouts_json: workouts.iter().map(document).collect(),
                }),
            }),
        }
    }

    fn from_message(message: pb::ProgramEdited) -> Result<Self, String> {
        let pb::ProgramEdited { edit } = message;
        let edit = match edit.ok_or("an edit of the program that says no edit")? {
            Edit::Save(SaveWorkout { workout_json }) => WorkoutsEdit::Save {
                workout: Box::new(read_document(&workout_json)?),
            },
            Edit::Delete(DeleteWorkout { workout_id }) => WorkoutsEdit::Delete { workout_id },
            Edit::Reorder(ReorderWorkouts {
                workout_ids,
                rotation_count,
            }) => WorkoutsEdit::Reorder {
                workout_ids,
                rotation_count,
            },
            Edit::Add(AddWorkouts { workouts_json }) => WorkoutsEdit::Add {
                workouts: workouts_json
                    .iter()
                    .map(|json| read_document(json))
                    .collect::<Result<_, _>>()?,
            },
        };
        Ok(ProgramEdited { edit })
    }
}

/// Sign-up's choices: the unit, a starting weight per lift, and the
/// workouts picked (library copies, the rotation), which join the program
/// when it has none yet.
#[derive(Clone, Debug, PartialEq, Default)]
pub struct Onboarded {
    pub unit: i32,
    pub starting_weights: Vec<ExerciseWeight>,
    pub workouts: Vec<WorkoutDef>,
}

impl AsMessage for Onboarded {
    type Message = pb::Onboarded;

    fn to_message(&self) -> pb::Onboarded {
        let Onboarded {
            unit,
            starting_weights,
            workouts,
        } = self;
        pb::Onboarded {
            unit: *unit,
            starting_weights: starting_weights.clone(),
            workouts_json: workouts.iter().map(document).collect(),
        }
    }

    fn from_message(message: pb::Onboarded) -> Result<Self, String> {
        let pb::Onboarded {
            unit,
            starting_weights,
            workouts_json,
        } = message;
        Ok(Onboarded {
            unit,
            starting_weights,
            workouts: workouts_json
                .iter()
                .map(|json| read_document(json))
                .collect::<Result<_, _>>()?,
        })
    }
}
