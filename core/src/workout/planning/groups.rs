//! Supersets and circuits: lifts grouped mid-workout, and ungrouped.

use super::*;

/// Whether a set ends its lift's round: the lift's next set is a main one
/// (not a drop or a mini-set), or it has none.
fn ends_round(sets: &[ProposedSet], k: usize) -> bool {
    let set = &sets[k];
    sets[k + 1..]
        .iter()
        .find(|s| s.exercise == set.exercise && !s.cancelled)
        .is_none_or(|next| {
            !matches!(
                crate::pb::SetRole::try_from(next.role),
                Ok(crate::pb::SetRole::Drop | crate::pb::SetRole::Mini)
            )
        })
}

/// The given lifts' undone sets moved together, each lift's in a block
/// and the lifts in the given order, to where the first of them is.
fn gather(workout_ref: &mut WorkoutRecord, exercises: &[String], done: &FastSet<String>) {
    let moved = |s: &ProposedSet| exercises.contains(&s.exercise) && !done.contains(&s.id);
    let Some(first) = workout_ref.proposed_sets.iter().position(moved) else {
        return;
    };
    let mut taken: Vec<ProposedSet> = Vec::new();
    let mut kept: Vec<ProposedSet> = Vec::new();
    for (i, set) in workout_ref.proposed_sets.drain(..).enumerate() {
        if i >= first && moved(&set) {
            taken.push(set);
        } else {
            kept.push(set);
        }
    }
    taken.sort_by_key(|s| exercises.iter().position(|e| *e == s.exercise));
    // Everything before the first moved set was kept.
    kept.splice(first..first, taken);
    workout_ref.proposed_sets = kept;
}

/// The group the lifts' sets not laid out yet will be in: the ones that
/// follow a ramp take it from the lift's decision.
fn decide_group(workout_ref: &mut WorkoutRecord, exercises: &[String], group: &str) {
    for log in &mut workout_ref.exercise_logs {
        if let Some(decision) = &mut log.decision {
            if exercises.contains(&decision.exercise) {
                decision.group = group.to_string();
            }
        }
    }
}

/// The given lifts made one group: their undone sets alternate, round by
/// round, where the first of them is. Each lift's round ends on the
/// program's transition rest, the last lift's on the group's rest (or its
/// own). A lift without sets to do, or fewer than two lifts, is refused.
pub fn apply_group_exercises(
    workout_ref: &mut WorkoutRecord,
    req: &ExercisesGrouped,
) -> Result<(), WorkoutError> {
    require_open_workout(workout_ref)?;
    let mut exercises: Vec<String> = Vec::new();
    for e in &req.exercises {
        if !exercises.contains(e) {
            exercises.push(e.clone());
        }
    }
    if exercises.len() < 2 {
        return Err(WorkoutError::FailedPrecondition(
            "A group is two lifts or more",
        ));
    }
    if !(0..=3600).contains(&req.rest_seconds) {
        return Err(WorkoutError::FailedPrecondition("Out of range"));
    }
    let done = done_set_ids(&workout_ref.completed_sets);
    let undone = |s: &ProposedSet| !s.cancelled && !done.contains(&s.id);
    for e in &exercises {
        if !workout_ref
            .proposed_sets
            .iter()
            .any(|s| s.exercise == *e && undone(s))
        {
            return Err(WorkoutError::FailedPrecondition(
                "A lift with no sets to do",
            ));
        }
    }
    // Out of any group they were in first, then in this one.
    apply_ungroup_exercises(
        workout_ref,
        &ExercisesUngrouped {
            workout_id: req.workout_id.clone(),
            exercises: exercises.clone(),
            sets_to_come: req.sets_to_come,
        },
    )?;
    let used: FastSet<String> = workout_ref
        .proposed_sets
        .iter()
        .map(|s| s.group.clone())
        .collect();
    let id = (1..)
        .map(|n| format!("g{n}"))
        .find(|g| !used.contains(g))
        .unwrap_or_default();
    if req.sets_to_come {
        decide_group(workout_ref, &exercises, &id);
    }
    let transition = workout_ref.program.transition_seconds;
    gather(workout_ref, &exercises, &done);
    for (m, exercise) in exercises.iter().enumerate() {
        let own = workout_ref
            .decision(exercise)
            .map(|d| d.rest_seconds)
            .unwrap_or(0);
        let round_rest = if m + 1 < exercises.len() {
            transition
        } else if req.rest_seconds > 0 {
            req.rest_seconds
        } else {
            own
        };
        for k in 0..workout_ref.proposed_sets.len() {
            let set = &workout_ref.proposed_sets[k];
            if set.exercise != *exercise || done.contains(&set.id) || set.cancelled {
                continue;
            }
            let round_end = set.is_working() && ends_round(&workout_ref.proposed_sets, k);
            let set = &mut workout_ref.proposed_sets[k];
            set.group = id.clone();
            if round_end && !set.rest_fixed {
                set.rest_seconds = round_rest;
            }
        }
    }
    workout_ref.renumber_sets();
    Ok(())
}

/// The given lifts out of their groups: their undone sets back to one lift
/// after another, each round's rest the lift's own again. A group left
/// with one lift is no group: it comes out too.
pub fn apply_ungroup_exercises(
    workout_ref: &mut WorkoutRecord,
    req: &ExercisesUngrouped,
) -> Result<(), WorkoutError> {
    require_open_workout(workout_ref)?;
    let done = done_set_ids(&workout_ref.completed_sets);
    let mut lifts: Vec<String> = Vec::new();
    let mut groups: Vec<String> = Vec::new();
    for set in workout_ref.proposed_sets.iter() {
        if req.exercises.contains(&set.exercise) && !set.group.is_empty() && !done.contains(&set.id)
        {
            if !lifts.contains(&set.exercise) {
                lifts.push(set.exercise.clone());
            }
            if !groups.contains(&set.group) {
                groups.push(set.group.clone());
            }
        }
    }
    // A lift left alone in its group comes out with them.
    for group in &groups {
        let mut rest: Vec<String> = Vec::new();
        for set in workout_ref.proposed_sets.iter() {
            if set.group == *group
                && !lifts.contains(&set.exercise)
                && !rest.contains(&set.exercise)
            {
                rest.push(set.exercise.clone());
            }
        }
        if rest.len() == 1 {
            lifts.extend(rest);
        }
    }
    if lifts.is_empty() {
        return Ok(());
    }
    for k in 0..workout_ref.proposed_sets.len() {
        let set = &workout_ref.proposed_sets[k];
        if !lifts.contains(&set.exercise) || set.group.is_empty() {
            continue;
        }
        let round_end = set.is_working() && ends_round(&workout_ref.proposed_sets, k);
        let own = workout_ref.decision(&set.exercise).map(|d| d.rest_seconds);
        let is_done = done.contains(&set.id);
        let set = &mut workout_ref.proposed_sets[k];
        // A done set stays as it was done, in its group; only the rest
        // after it is the lift's own now (the one under way follows it).
        if !is_done {
            set.group.clear();
        }
        if let Some(own) = own.filter(|_| round_end && !set.rest_fixed) {
            set.rest_seconds = own;
        }
    }
    if req.sets_to_come {
        decide_group(workout_ref, &lifts, "");
    }
    // Back in blocks, in the order the lifts come.
    let mut order: Vec<String> = Vec::new();
    for set in workout_ref.proposed_sets.iter() {
        if lifts.contains(&set.exercise)
            && !done.contains(&set.id)
            && !order.contains(&set.exercise)
        {
            order.push(set.exercise.clone());
        }
    }
    gather(workout_ref, &order, &done);
    workout_ref.renumber_sets();
    Ok(())
}
