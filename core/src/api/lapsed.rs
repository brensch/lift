//! When a change to a workout can't be made any more: its moment has passed.

use super::*;

/// The workout a change to one names.
pub(super) fn mutation_workout(m: &workout_mutation::Mutation) -> &str {
    use workout_mutation::Mutation as M;
    match m {
        M::CompleteSet(r) => &r.workout_id,
        M::DeleteCompletedSet(r) => &r.workout_id,
        M::EndWorkout(r) => &r.workout_id,
        M::AddExercises(r) => &r.workout_id,
        M::AdjustExerciseWeight(r) => &r.workout_id,
        M::RemoveExercise(r) => &r.workout_id,
        M::ReorderExercises(r) => &r.workout_id,
        M::EditCompletedSet(r) => &r.workout_id,
        M::StartSet(r) => &r.workout_id,
        M::SkipWarmups(r) => &r.workout_id,
        M::SetSession(r) => &r.workout_id,
        M::AnswerRung(r) => &r.workout_id,
        M::AnswerEffort(r) => &r.workout_id,
        M::AnswerLift(r) => &r.workout_id,
        M::WriteNote(r) => &r.workout_id,
        M::PlanSets(r) => &r.workout_id,
        M::GroupExercises(r) => &r.workout_id,
        M::UngroupExercises(r) => &r.workout_id,
    }
}

/// Why throwing away a workout, sent at `sent_ms`, no longer applies: it
/// is gone, under way, or was finished since (a workout sent to be thrown
/// away while under way that they went on to finish is theirs to keep).
pub(super) fn discard_lapsed(account: &Account, workout_id: &str, sent_ms: i64) -> Option<String> {
    let Some(workout) = account.workout(workout_id) else {
        return Some("The workout it throws away is gone already".into());
    };
    let ended = workout.workout.ended_at_ms;
    if ended > sent_ms {
        Some("The workout it throws away was finished since".into())
    } else {
        None
    }
}

/// Why changes to a workout have lapsed, or None: the workout is gone, or
/// it isn't the one under way any more (a correction to done sets alone
/// still applies to a finished workout).
pub(super) fn lapsed(
    account: &Account,
    workout_id: &str,
    mutations: &[WorkoutMutation],
) -> Option<String> {
    if account.workout(workout_id).is_none() {
        return Some("The workout it changes is gone".into());
    }
    let only_corrections = mutations.iter().all(|m| {
        matches!(
            m.mutation,
            Some(workout_mutation::Mutation::EditCompletedSet(_))
        )
    });
    (account.active_workout_id != workout_id && !only_corrections)
        .then(|| "The workout it changes is over".into())
}

/// Whether [change] is to a workout it can't be made to any more.
pub(super) fn workout_over(account: &Account, change: &crate::account::Change) -> bool {
    change.proposed.ops.iter().any(|op| match op {
        ChangeOp::Workout {
            workout_id,
            mutations,
        } => lapsed(account, workout_id, mutations).is_some(),
        ChangeOp::Discard { workout_id } => {
            discard_lapsed(account, workout_id, change.at_ms).is_some()
        }
        _ => false,
    })
}

/// Why one change to a workout under way has nothing left to change, or
/// None: the set it names is done or gone, or its lift is. Without this it
/// could be refused in the reducer's words, or land where it wasn't meant.
pub(super) fn moment_passed(
    record: &WorkoutRecord,
    m: &workout_mutation::Mutation,
) -> Option<String> {
    use workout_mutation::Mutation as M;
    let lift = |key: &str| {
        record
            .program
            .exercise(key)
            .map_or_else(|| key.to_string(), |e| e.name.clone())
    };
    let done_of = |set: &str| {
        record
            .completed_sets
            .iter()
            .find(|c| c.proposed_set_id == set && c.ended_at_ms > 0)
    };
    // A set still to do: not, why.
    let to_do = |id: &str| -> Option<String> {
        let set = record.proposed_sets.iter().find(|s| s.id == id);
        match set {
            Some(s) if done_of(id).is_some() => Some(format!(
                "{} is already done",
                set_name(record, &s.id, &lift)
            )),
            Some(s) if !s.cancelled => None,
            _ => Some("That set isn't in the workout any more".into()),
        }
    };
    let here = |key: &str| {
        record
            .proposed_sets
            .iter()
            .any(|s| s.exercise == key && !s.cancelled)
    };
    let gone =
        |key: &str| (!here(key)).then(|| format!("{} isn't in the workout any more", lift(key)));
    let finished = |key: &str| {
        record
            .proposed_sets
            .iter()
            .filter(|s| s.exercise == key && !s.cancelled && !s.warmup)
            .all(|s| done_of(&s.id).is_some())
            .then(|| format!("{} is already done", lift(key)))
    };
    let done_id = |id: &str| {
        (!record.completed_sets.iter().any(|c| c.id == id))
            .then(|| "That set isn't done any more".to_string())
    };
    match m {
        M::StartSet(r) => to_do(&r.proposed_set_id),
        M::CompleteSet(r) => to_do(&r.proposed_set_id),
        M::EditCompletedSet(r) => done_id(&r.completed_set_id),
        M::DeleteCompletedSet(r) => done_id(&r.completed_set_id),
        M::AnswerRung(AnswerRungRequest {
            proposed_set_id, ..
        })
        | M::AnswerEffort(AnswerEffortRequest {
            proposed_set_id, ..
        }) => match done_of(proposed_set_id) {
            Some(c) if c.reps_left != RepsLeft::Unspecified as i32 || c.jump_lb > 0.0 => {
                Some("That set is already answered".into())
            }
            Some(_) => None,
            None => Some("That set isn't done any more".into()),
        },
        M::AnswerLift(r) => (!lift_asks(record, &r.exercise))
            .then(|| format!("{} isn't asking how it went", lift(&r.exercise))),
        M::AddExercises(r) => r
            .exercises
            .iter()
            .all(|key| here(key))
            .then(|| "It's already in the workout".into()),
        M::RemoveExercise(r) => gone(&r.exercise).or_else(|| finished(&r.exercise)),
        // More sets than are done gives it some to do again.
        M::AdjustExerciseWeight(r) => gone(&r.exercise).or_else(|| {
            let done = record
                .proposed_sets
                .iter()
                .filter(|s| s.exercise == r.exercise && s.is_working() && done_of(&s.id).is_some())
                .count();
            (r.sets as usize <= done)
                .then(|| finished(&r.exercise))
                .flatten()
        }),
        M::GroupExercises(r) => r.exercises.iter().find_map(|key| gone(key)),
        M::UngroupExercises(r) => r.exercises.iter().find_map(|key| gone(key)),
        M::SkipWarmups(r) if r.proposed_set_id.is_empty() => {
            gone(&r.exercise).or_else(|| finished(&r.exercise))
        }
        M::SkipWarmups(r) => to_do(&r.proposed_set_id),
        M::PlanSets(r) if r.sets.is_empty() => None,
        M::PlanSets(r) => {
            let last = last_done(record).map(|c| c.proposed_set_id.as_str());
            let over = r.sets.iter().all(|p| {
                // A done set's own rest can change while it runs.
                done_of(&p.proposed_set_id).is_some()
                    && (last != Some(p.proposed_set_id.as_str())
                        || !record.workout.lifting_set_id.is_empty())
            });
            let only_rest = |p: &SetPlan| {
                *p == SetPlan {
                    proposed_set_id: p.proposed_set_id.clone(),
                    rest_seconds: p.rest_seconds,
                    ..Default::default()
                }
            };
            match r.sets.iter().find(|p| !only_rest(p)) {
                // Taken out, it can be put back.
                Some(p) if p.cancelled == Some(false) => done_of(&p.proposed_set_id).map(|c| {
                    format!(
                        "{} is already done",
                        set_name(record, &c.proposed_set_id, &lift)
                    )
                }),
                Some(p) => to_do(&p.proposed_set_id),
                None => over.then(|| "That rest is over".into()),
            }
        }
        M::WriteNote(r) => (!r.note_id.is_empty()
            && !record.workout.notes.iter().any(|n| n.id == r.note_id))
        .then(|| "That note is gone".into()),
        M::ReorderExercises(_) | M::EndWorkout(_) | M::SetSession(_) => None,
    }
}

/// The set done last.
fn last_done(record: &WorkoutRecord) -> Option<&CompletedSet> {
    record
        .completed_sets
        .iter()
        .filter(|c| c.ended_at_ms > 0)
        .max_by_key(|c| c.ended_at_ms)
}

/// A set done or a workout ended, sent a while before it is accepted, isn't
/// timed before a set done in between, nor before its own start.
pub(super) fn not_before_the_last_set(record: &WorkoutRecord, m: &mut workout_mutation::Mutation) {
    use workout_mutation::Mutation as M;
    let last = last_done(record).map_or(0, |c| c.ended_at_ms);
    match m {
        M::CompleteSet(r) if r.completed_at_ms > 0 => {
            let started = if record.workout.lifting_set_id == r.proposed_set_id {
                record.workout.lifting_started_at_ms
            } else {
                0
            };
            r.completed_at_ms = r.completed_at_ms.max(last).max(started);
        }
        M::EndWorkout(r) if r.ended_at_ms > 0 => r.ended_at_ms = r.ended_at_ms.max(last),
        _ => {}
    }
}
