pub use crate::events::{
    EffortAnswered, ExerciseAdjusted, ExerciseRemoved, ExercisesGrouped, ExercisesReordered,
    ExercisesUngrouped, LiftAnswered, RungAnswered, SetCompleted, SetEdited, SetPlanned,
    SetStarted, SetUndone, SetsPlanned, WarmupsSkipped,
};
use crate::history::WorkoutRecord;
pub use crate::pb::{
    CompletedSet, GetWorkoutResponse, ProposedSet, StartWorkoutResponse, WorkoutStateSnapshot,
};

pub(crate) mod planning;
mod reducer;

pub use planning::{
    apply_add_exercises, apply_adjust_exercise_weight, apply_group_exercises, apply_plan_sets,
    apply_remove_exercise, apply_reorder_exercises, apply_ungroup_exercises, scaled, share,
};
pub use reducer::{
    apply_answer_effort_to_active, apply_answer_lift_to_active, apply_answer_rung_to_active,
    apply_complete_set_to_active, apply_delete_completed_set_to_active,
    apply_edit_completed_set_to_active, apply_skip_warmups_to_active, apply_start_set_to_active,
    get_workout_response_from_active, lift_asks, lift_done, rest_under_way, rung_append_lifted,
    start_workout_response_from_active,
};

#[derive(Clone, Copy, Debug)]
pub enum WorkoutError {
    FailedPrecondition(&'static str),
}
