//! edit_workout: changes to a workout, as the phone makes them.

use super::*;

/// edit_workout: changes to the workout under way (or a finished one's
/// done sets), sent to wait for their yes.
pub(super) async fn edit_workout(
    ctx: &Ctx<'_>,
    user: &User,
    arguments: &Value,
) -> Result<Value, Failure> {
    let (mcp, now) = (ctx.mcp, ctx.now);
    let changes = workout_change_list(arguments)?;
    let mut account = mcp.db.read_account(&user.id, Clone::clone).await?;
    let workout_id = match arguments
        .get("workout_id")
        .and_then(Value::as_str)
        .map(str::trim)
        .filter(|w| !w.is_empty())
    {
        Some(id) => {
            if account.workout(id).is_none() {
                return Err(Failure::Tool(format!(
                    "no workout {id:?}: get_history gives their ids"
                )));
            }
            id.to_string()
        }
        None => account
            .active_workout()
            .map(|w| w.workout.id.clone())
            .ok_or_else(|| {
                Failure::Tool(
                    "no workout is under way: edit_workout changes one they are doing now (or, with workout_id, corrects a finished one's done sets)".into(),
                )
            })?,
    };
    let finished = account
        .workout(&workout_id)
        .is_some_and(|w| w.workout.ended_at_ms > 0);
    let kind = |c: &Value| KINDS.into_iter().find(|k| c.get(*k).is_some());
    // Thrown away, as if it never happened: alone, not a change to the
    // workout but the end of it.
    if let [only] = changes.as_slice() {
        if only.get("discard").and_then(Value::as_bool) == Some(true) {
            if finished {
                return Err(Failure::Tool(
                    "that workout is finished: discard_workout throws it away".into(),
                ));
            }
            return make(ctx, user, ChangeOp::Discard { workout_id }).await;
        }
    }
    for (i, change) in changes.iter().enumerate() {
        let k = kind(change).unwrap_or_default();
        if finished && k != "fix_set" {
            return Err(Failure::Tool(format!(
                "changes[{i}]: that workout is finished: only fix_set corrects its done sets; nothing changed"
            )));
        }
        // A note has no author: written by someone else it would read, to
        // them and to their own assistant, as their own words.
        if !user.me && k == "note" {
            return Err(Failure::Tool(format!(
                "changes[{i}]: a workout's notes are their own words, so a note isn't sent to someone else; say it in set_program's note, or to your person; nothing changed"
            )));
        }
    }
    // Sent before and not answered yet: not in the workout these are read
    // against.
    let from = format!("person:{}", ctx.caller);
    let unanswered = account.changes.iter().any(|c| {
        c.answer.is_none()
            && c.proposed.from == from
            && c.proposed
                .ops
                .iter()
                .any(|op| matches!(op, ChangeOp::Workout { workout_id: w, .. } if *w == workout_id))
    });
    let waiting = if unanswered {
        " (changes you sent to it are still waiting for their yes, and aren't in it until then)"
    } else {
        ""
    };
    // One at a time, each read against the workout as the ones before it
    // left it, so a change that can't apply is said, not skipped: then
    // nothing is recorded.
    let mut mutations = Vec::with_capacity(changes.len());
    let mut call = Call::new(&mut account, now, uuid::Uuid::new_v4().to_string());
    let mut new = NewSets::of(call.account, &workout_id);
    for (i, change) in changes.iter().enumerate() {
        let mut mutation =
            workout_change(call.account, &workout_id, i, change).map_err(|e| match e {
                Failure::Tool(why) => Failure::Tool(format!("{why}{waiting}")),
                e => e,
            })?;
        let before = call.events.len();
        let refused = call
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![mutation.clone()],
            })
            .err()
            .map(|e| e.to_string());
        if refused.is_some() || call.events.len() == before {
            return Err(Failure::Tool(format!(
                "changes[{i}] can't apply to the workout as it stands{}; nothing changed",
                refused.map(|r| format!(" ({r})")).unwrap_or_default() + waiting
            )));
        }
        if let Some(m) = &mut mutation.mutation {
            new.to_names(m, true);
        }
        new.applied(call.account, &workout_id);
        mutations.push(mutation);
    }
    let op = ChangeOp::Workout {
        workout_id,
        mutations,
    };
    make(ctx, user, op).await
}

/// The kinds of change `edit_workout` takes, each named by its key.
const KINDS: [&str; 18] = [
    "add",
    "remove",
    "adjust",
    "order",
    "set",
    "rest",
    "rest_now",
    "group",
    "ungroup",
    "skip_warmups",
    "log_set",
    "fix_set",
    "undo_set",
    "note",
    "end",
    "start_set",
    "answer",
    "discard",
];

/// The changes `edit_workout` was sent, checked for their number.
fn workout_change_list(arguments: &Value) -> Result<&Vec<Value>, Failure> {
    let Some(changes) = arguments.get("changes").and_then(Value::as_array) else {
        return Err(Failure::Tool("send `changes`: a list of changes".into()));
    };
    if changes.is_empty() || changes.len() > 50 {
        return Err(Failure::Tool("send 1 to 50 changes".into()));
    }
    Ok(changes)
}

/// One of `edit_workout`'s changes as the app's own workout mutation, on
/// the workout `workout_id` as the changes before it left it. A change
/// naming what the workout doesn't have, or with nothing to do, is refused
/// here with what it got wrong.
fn workout_change(
    account: &Account,
    workout_id: &str,
    i: usize,
    c: &Value,
) -> Result<WorkoutMutation, Failure> {
    use workout_mutation::Mutation as M;
    let Some(workout) = account.workout(workout_id) else {
        return Err(Failure::Tool(format!(
            "no workout {workout_id:?}: get_history gives their ids"
        )));
    };
    let workout_id = workout.workout.id.clone();
    let mut lifts: Vec<String> = Vec::new();
    for s in workout.proposed_sets.iter().filter(|s| !s.cancelled) {
        if !lifts.contains(&s.exercise) {
            lifts.push(s.exercise.clone());
        }
    }
    let bad =
        |i: usize, why: String| Failure::Tool(format!("changes[{i}]: {why}; nothing changed"));
    let lift = |lifts: &[String], i: usize, key: &str| -> Result<String, Failure> {
        if lifts.iter().any(|l| l == key) {
            Ok(key.to_string())
        } else {
            Err(bad(
                i,
                format!(
                    "`{key}` isn't in this workout (it has {})",
                    lifts.join(", ")
                ),
            ))
        }
    };
    let number = |c: &Value, name: &str| c.get(name).and_then(Value::as_f64);
    {
        let named = KINDS
            .into_iter()
            .filter(|k| c.get(*k).is_some())
            .collect::<Vec<_>>();
        if named.len() != 1 {
            return Err(bad(
                i,
                format!("each change is one of {}", KINDS.join(", ")),
            ));
        }
        let mutation = match named[0] {
            "add" => {
                let keys = strings(c, "add").unwrap_or_default();
                if keys.is_empty() {
                    return Err(bad(i, "`add` lists the exercise keys to add".into()));
                }
                if let Some(k) = keys.iter().find(|k| account.program.exercise(k).is_none()) {
                    return Err(bad(
                        i,
                        format!("no exercise `{k}` (list_exercises finds one)"),
                    ));
                }
                M::AddExercises(AddExercisesRequest {
                    workout_id: workout_id.clone(),
                    exercises: keys,
                    lifts: Vec::new(),
                })
            }
            "remove" => M::RemoveExercise(RemoveExerciseRequest {
                workout_id: workout_id.clone(),
                exercise: lift(&lifts, i, c["remove"].as_str().unwrap_or_default())?,
            }),
            "adjust" => {
                let exercise = lift(&lifts, i, c["adjust"].as_str().unwrap_or_default())?;
                if ["weight_lb", "reps", "sets"]
                    .iter()
                    .all(|k| c.get(*k).is_none())
                {
                    return Err(bad(
                        i,
                        "`adjust` changes weight_lb, reps or sets: give one".into(),
                    ));
                }
                // Left out: the weight it's planned at now.
                let weight = match number(c, "weight_lb") {
                    Some(w) if w >= 0.0 => w,
                    Some(_) => return Err(bad(i, "`weight_lb` is 0 or more".into())),
                    // Where it is now: the last change, not the plan.
                    None => match workout.decision(&exercise) {
                        Some(_) => f64::from(workout.planned_weight(&exercise)),
                        None => {
                            return Err(bad(
                                i,
                                format!("{exercise} has no plan to keep; give `weight_lb`"),
                            ))
                        }
                    },
                };
                M::AdjustExerciseWeight(AdjustExerciseWeightRequest {
                    workout_id: workout_id.clone(),
                    exercise,
                    working_weight: weight as f32,
                    target_reps: number(c, "reps").unwrap_or(0.0).clamp(0.0, 1000.0) as i32,
                    sets: number(c, "sets").unwrap_or(0.0).clamp(0.0, 20.0) as i32,
                })
            }
            "order" => {
                let keys = strings(c, "order").unwrap_or_default();
                for k in &keys {
                    lift(&lifts, i, k)?;
                }
                M::ReorderExercises(ReorderExercisesRequest {
                    workout_id: workout_id.clone(),
                    exercises: keys,
                })
            }
            "skip_warmups" => M::SkipWarmups(SkipWarmupsRequest {
                workout_id: workout_id.clone(),
                exercise: lift(&lifts, i, c["skip_warmups"].as_str().unwrap_or_default())?,
                proposed_set_id: String::new(),
            }),
            "set" => {
                let id = c["set"].as_str().unwrap_or_default();
                let Some(set) = workout.proposed_sets.iter().find(|s| s.id == id) else {
                    return Err(bad(
                        i,
                        format!("no set `{id}` in this workout (get_history's id)"),
                    ));
                };
                let int = |name: &str| number(c, name).map(|n| n as i32);
                let plan = SetPlan {
                    proposed_set_id: set.id.clone(),
                    target_weight: number(c, "weight_lb").map(|w| w as f32),
                    target_reps: int("reps"),
                    rest_seconds: int("rest_seconds"),
                    amrap: c.get("amrap").and_then(Value::as_bool),
                    tempo: c.get("tempo").and_then(Value::as_str).map(str::to_string),
                    skipped: c.get("skipped").and_then(Value::as_bool),
                    cancelled: c.get("cancel").and_then(Value::as_bool),
                };
                if plan
                    == (SetPlan {
                        proposed_set_id: set.id.clone(),
                        ..Default::default()
                    })
                {
                    return Err(bad(i, "`set` changes nothing: give what changes (weight_lb, reps, rest_seconds, amrap, tempo, skipped or cancel)".into()));
                }
                M::PlanSets(PlanSetsRequest {
                    workout_id: workout_id.clone(),
                    sets: vec![plan],
                })
            }
            "rest" => {
                let which = c["rest"].as_str().unwrap_or_default();
                if which != "all" {
                    lift(&lifts, i, which)?;
                }
                let Some(rest) = number(c, "rest_seconds").map(|r| r as i32) else {
                    return Err(bad(i, "`rest` needs `rest_seconds`".into()));
                };
                let done = done_set_ids(&workout.completed_sets);
                let sets: Vec<SetPlan> = workout
                    .proposed_sets
                    .iter()
                    .filter(|s| {
                        (which == "all" || s.exercise == which)
                            && !s.cancelled
                            && !done.contains(&s.id)
                    })
                    .map(|s| SetPlan {
                        proposed_set_id: s.id.clone(),
                        rest_seconds: Some(rest),
                        ..Default::default()
                    })
                    .collect();
                if sets.is_empty() {
                    return Err(bad(i, "no sets left to do there".into()));
                }
                M::PlanSets(PlanSetsRequest {
                    workout_id: workout_id.clone(),
                    sets,
                })
            }
            "rest_now" => {
                let rest = number(c, "rest_now").unwrap_or(0.0) as i32;
                let Some(last) = workout
                    .completed_sets
                    .iter()
                    .filter(|d| d.ended_at_ms > 0)
                    .max_by_key(|d| d.ended_at_ms)
                else {
                    return Err(bad(i, "no set is done yet, so no rest is running".into()));
                };
                M::PlanSets(PlanSetsRequest {
                    workout_id: workout_id.clone(),
                    sets: vec![SetPlan {
                        proposed_set_id: last.proposed_set_id.clone(),
                        rest_seconds: Some(rest),
                        ..Default::default()
                    }],
                })
            }
            "group" => {
                let keys = strings(c, "group").unwrap_or_default();
                if keys.len() < 2 {
                    return Err(bad(i, "`group` lists two lifts or more".into()));
                }
                for k in &keys {
                    lift(&lifts, i, k)?;
                }
                M::GroupExercises(GroupExercisesRequest {
                    workout_id: workout_id.clone(),
                    exercises: keys,
                    rest_seconds: number(c, "rest_seconds").unwrap_or(0.0) as i32,
                })
            }
            "ungroup" => {
                let keys = strings(c, "ungroup").unwrap_or_default();
                if keys.is_empty() {
                    return Err(bad(i, "`ungroup` lists the lifts to take out".into()));
                }
                for k in &keys {
                    lift(&lifts, i, k)?;
                }
                M::UngroupExercises(UngroupExercisesRequest {
                    workout_id: workout_id.clone(),
                    exercises: keys,
                })
            }
            "log_set" => {
                let id = c["log_set"].as_str().unwrap_or_default();
                let Some(set) = workout
                    .proposed_sets
                    .iter()
                    .find(|s| s.id == id && !s.cancelled)
                else {
                    return Err(bad(
                        i,
                        format!("no set `{id}` to do in this workout (get_history's id)"),
                    ));
                };
                if done_set_ids(&workout.completed_sets).contains(&set.id) {
                    return Err(bad(
                        i,
                        format!("set `{id}` is done already: fix_set corrects it"),
                    ));
                }
                M::CompleteSet(CompleteSetRequest {
                    workout_id: workout_id.clone(),
                    proposed_set_id: set.id.clone(),
                    actual_reps: number(c, "reps")
                        .map_or(set.target_reps, |r| r.clamp(0.0, 1000.0) as i32),
                    actual_weight: number(c, "weight_lb")
                        .map_or(set.target_weight, |w| w.max(0.0) as f32),
                    completed_at_ms: 0,
                })
            }
            "undo_set" => {
                let id = c["undo_set"].as_str().unwrap_or_default();
                if !workout.completed_sets.iter().any(|d| d.id == id) {
                    return Err(bad(
                        i,
                        format!("no done set `{id}` in this workout (get_history's done_id)"),
                    ));
                }
                M::DeleteCompletedSet(DeleteCompletedSetRequest {
                    workout_id: workout_id.clone(),
                    completed_set_id: id.to_string(),
                })
            }
            "note" => {
                let text = c["note"].as_str().unwrap_or_default().trim().to_string();
                let note_id = c["note_id"].as_str().unwrap_or_default().to_string();
                if text.is_empty() && note_id.is_empty() {
                    return Err(bad(
                        i,
                        "`note` is the note's text; empty, with note_id, takes it out".into(),
                    ));
                }
                if !note_id.is_empty() && !workout.workout.notes.iter().any(|n| n.id == note_id) {
                    return Err(bad(
                        i,
                        format!("no note {note_id:?}: get_history's notes give their ids"),
                    ));
                }
                M::WriteNote(WriteWorkoutNoteRequest {
                    workout_id: workout_id.clone(),
                    note_id,
                    text,
                    set_id: c["note_set"].as_str().unwrap_or_default().to_string(),
                    draft: false,
                })
            }
            "start_set" => {
                let id = c["start_set"].as_str().unwrap_or_default();
                let Some(set) = workout
                    .proposed_sets
                    .iter()
                    .find(|s| s.id == id && !s.cancelled)
                else {
                    return Err(bad(
                        i,
                        format!("no set `{id}` to do in this workout (get_history's id)"),
                    ));
                };
                M::StartSet(StartSetRequest {
                    workout_id: workout_id.clone(),
                    proposed_set_id: set.id.clone(),
                    started_at_ms: 0,
                })
            }
            "answer" if c.get("went").is_some() => {
                let key = lift(&lifts, i, c["answer"].as_str().unwrap_or_default())?;
                let answer = match c["went"].as_str() {
                    Some("easy") => LiftAnswer::Easy,
                    Some("perfect") => LiftAnswer::Perfect,
                    Some("hard") => LiftAnswer::Hard,
                    _ => return Err(bad(i, "`went` is \"easy\", \"perfect\" or \"hard\"".into())),
                } as i32;
                if !lift_asks(workout, &key) {
                    return Err(bad(
                        i,
                        format!(
                            "{key} isn't asking how it went: it does once its sets are all done with every rep hit, if its plan has `answers`"
                        ),
                    ));
                }
                M::AnswerLift(AnswerLiftRequest {
                    workout_id: workout_id.clone(),
                    exercise: key,
                    answer,
                })
            }
            "answer" => {
                let id = c["answer"].as_str().unwrap_or_default();
                let Some(set) = workout.proposed_sets.iter().find(|s| s.id == id) else {
                    return Err(bad(
                        i,
                        format!("no set `{id}` in this workout (get_history's id)"),
                    ));
                };
                let reps_left =
                    match c.get("reps_left").and_then(Value::as_str) {
                        Some("0-1") => RepsLeft::ZeroToOne,
                        Some("2-4") => RepsLeft::TwoToFour,
                        Some("5+") => RepsLeft::FivePlus,
                        Some("perfect") => RepsLeft::JustRight,
                        _ => return Err(bad(
                            i,
                            "`answer` needs `reps_left`: \"0-1\", \"2-4\", \"5+\" or \"perfect\""
                                .into(),
                        )),
                    } as i32;
                if !set.calibration {
                    return Err(bad(
                        i,
                        "only a ramp's set is answered with reps_left (get_history's kind `ramp`): a lift takes its key and `went`".into(),
                    ));
                }
                M::AnswerRung(AnswerRungRequest {
                    workout_id: workout_id.clone(),
                    proposed_set_id: set.id.clone(),
                    reps_left,
                    jump_lb: number(c, "jump_lb").unwrap_or(0.0).max(0.0) as f32,
                })
            }
            "discard" => {
                return Err(bad(
                    i,
                    "`discard` is a change of its own: send it alone".into(),
                ));
            }
            "end" => {
                if c["end"].as_bool() != Some(true) {
                    return Err(bad(i, "`end` is true to end the workout".into()));
                }
                M::EndWorkout(EndWorkoutRequest {
                    workout_id: workout_id.clone(),
                    ended_at_ms: 0,
                    rating: number(c, "rating").map(|r| r.clamp(0.0, 4.0) as i32),
                })
            }
            _ => {
                let id = c["fix_set"].as_str().unwrap_or_default();
                let Some(done) = workout.completed_sets.iter().find(|d| d.id == id) else {
                    return Err(bad(
                        i,
                        format!("no done set `{id}` in this workout (get_history's done_id)"),
                    ));
                };
                M::EditCompletedSet(EditCompletedSetRequest {
                    workout_id: workout_id.clone(),
                    completed_set_id: done.id.clone(),
                    actual_reps: number(c, "reps")
                        .map_or(done.actual_reps, |r| r.clamp(0.0, 1000.0) as i32),
                    actual_weight: number(c, "weight_lb")
                        .map_or(done.actual_weight, |w| w.max(0.0) as f32),
                })
            }
        };
        Ok(WorkoutMutation {
            mutation: Some(mutation),
        })
    }
}
