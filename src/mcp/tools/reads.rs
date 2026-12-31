//! What the tools read: the profile, the history, progress, the programme's
//! parts, the exercises and the library.

use super::*;

/// A program as an assistant sees it ([`edit::compact`]), with a word on
/// what was left out.
pub(super) fn shown(program: &Program) -> (Value, Value) {
    let (doc, left_out) = edit::compact(program);
    let note = json!(format!(
        "{left_out} built-in exercises, unchanged, aren't shown; list_exercises finds them, and any key can go in a workout"
    ));
    (doc, note)
}

/// A planned set in a few characters: `top 5 @ 100%`, `drop @ 64%`,
/// `amrap 8+ @ 90%`, `working 5 every 60s`.
fn planned_set(p: &schlift_core::pb::PlannedSet, lift_reps: i32) -> String {
    let role = match SetRole::try_from(p.role) {
        Ok(SetRole::Unspecified) | Err(_) => "working".to_string(),
        Ok(r) => r
            .as_str_name()
            .trim_start_matches("SET_ROLE_")
            .to_lowercase(),
    };
    let reps = if p.reps > 0 { p.reps } else { lift_reps };
    let mut out = format!(
        "{role} {reps}{} @ {}%",
        if p.role() == SetRole::Amrap { "+" } else { "" },
        (if p.fraction > 0.0 { p.fraction } else { 1.0 } * 100.0).round()
    );
    if p.every_seconds > 0 {
        out.push_str(&format!(" every {}s", p.every_seconds));
    }
    out
}

pub(super) fn plan(d: &ExerciseDecision) -> Value {
    let measure = match schlift_core::pb::Measure::try_from(d.measure) {
        Ok(schlift_core::pb::Measure::Seconds) => "seconds",
        Ok(schlift_core::pb::Measure::Metres) => "metres",
        _ => "reps",
    };
    json!({
        "sets": d.sets,
        "reps": d.reps,
        "measure": measure,
        "per_side": d.per_side,
        "tempo": d.tempo,
        "scheme": if d.scheme.is_empty() { "straight" } else { d.scheme.as_str() },
        "sets_one_by_one": d.scheme_sets.iter().map(|p| planned_set(p, d.reps)).collect::<Vec<_>>(),
        "group": d.group,
        "hint": d.hint,
        "answers": d.answers.map(|a| json!({ "easy": a.easy, "perfect": a.perfect, "hard": a.hard })),
        "weight_lb": round(d.weight),
        "rest_seconds": d.rest_seconds,
        "warmups": d.warmups,
        "calibration_ramp": d.calibration,
        "kind": d.progression_kind,
        "phase": if d.phase_id.is_empty() { Value::Null } else { json!(d.phase_id) },
        "scale": if d.scale == 0.0 || d.scale == 1.0 { Value::Null } else { json!(round(d.scale)) },
        "estimated_max": round(d.max),
        "why": d.reasons.iter().map(|r| {
            let kind = PlanReasonKind::try_from(r.kind)
                .map(|k| k.as_str_name().trim_start_matches("PLAN_REASON_KIND_").to_lowercase())
                .unwrap_or_default();
            if r.text.is_empty() { kind } else { format!("{kind}: {}", r.text) }
        }).collect::<Vec<_>>(),
    })
}

/// What a step of a change does, in lines: the core's, then what its
/// programme changes.
pub fn does(step: &ChangeStep) -> Vec<String> {
    let mut lines = step.lines.clone();
    for workout in &step.in_workouts {
        let from_now_on = |line: &String| format!("From now on, in {}: {line}", workout.name);
        lines.extend(workout.lines.iter().map(from_now_on));
    }
    let Some(diff) = &step.diff else {
        return lines;
    };
    lines.extend(diff.workouts.iter().map(|w| {
        let verb = match ChangeVerb::try_from(w.verb) {
            Ok(ChangeVerb::Add) => "Added",
            Ok(ChangeVerb::Remove) => "Removed",
            _ => "Changed",
        };
        let with = w.exercises_done.join("; ");
        if with.is_empty() {
            format!("{}: {verb}", w.name)
        } else {
            format!("{}: {verb}, {with}", w.name)
        }
    }));
    // One a workout's own lines say already is not said again.
    let said = |name: &str| {
        let its = format!("{name}: ");
        let mut lines = step.in_workouts.iter().flat_map(|w| &w.lines);
        lines.any(|line| line.starts_with(&its))
    };
    lines.extend(
        diff.lifts
            .iter()
            .filter(|l| !said(&l.name))
            .map(|l| format!("{}: Sets, rest or progression changed", l.name)),
    );
    lines.extend(
        diff.numbers
            .iter()
            .map(|n| format!("{}: {} → {}", n.path, n.before, n.after)),
    );
    lines
}

/// The changes sent to an account: for the person, those waiting for them,
/// from anyone, and what became of their own assistants'; for a friend,
/// only those the caller sent (`sent_by`), never anyone else's.
pub(super) fn changes(account: &Account, now: i64, me: bool, sent_by: &str) -> Value {
    let all = View::new(account, now).changes();
    let list: Vec<Value> = all
        .iter()
        .filter(|c| c.from == sent_by || (me && c.state == ChangeState::Unspecified as i32))
        .map(|c| {
            let state = match ChangeState::try_from(c.state) {
                Ok(ChangeState::Accepted) => "accepted",
                Ok(ChangeState::Declined) => "declined",
                Ok(ChangeState::Withdrawn) => "withdrawn",
                _ if c.lapsed => "lapsed",
                _ => "waiting",
            };
            let other = c.from != sent_by;
            let mut out = json!({
                "id": c.id,
                "sent_on": date(c.at_ms),
                "state": state,
                // What the core says it does, from the account's own data
                // and the sender's (a programme's names).
                "does": c.steps.iter().flat_map(does).map(|l| theirs(&l, other || !me)).collect::<Vec<_>>(),
                // Written by whoever sent it.
                "title": theirs(&c.title, other),
                "note": theirs(&c.note, other),
            });
            if me {
                out["from"] = if other { theirs(&c.from_name, true) } else { json!("me") };
                if !c.via.is_empty() {
                    out["via"] = theirs(&c.via, other);
                }
            }
            if !c.problem.is_empty() {
                out["no_longer_applies"] = json!(c.problem);
            }
            if c.nothing_new && !other {
                out["changes_nothing"] = json!(changes_nothing(&c.held_by_phase));
            }
            if c.answered_at_ms > 0 {
                out["answered_on"] = json!(date(c.answered_at_ms));
            }
            out
        })
        .collect();
    json!(list)
}

/// The exercises `list_exercises` finds, filtered as `arguments` say.
/// The lifts an import made that are waiting to be sorted, each with what
/// was done and the lifts it may be.
/// `mark`: for someone else, the names they gave marked as theirs.
pub(super) fn unsorted(account: &Account, mark: bool) -> Value {
    let program = &account.program;
    let words = |name: &str| -> Vec<String> {
        name.to_lowercase()
            .split(|c: char| !c.is_alphanumeric())
            .filter(|w| w.len() > 2)
            .map(str::to_string)
            .collect()
    };
    let lifts: Vec<Value> = program
        .exercises
        .iter()
        .filter(|e| e.unsorted)
        .map(|e| {
            let v = serde_json::to_value(e).unwrap_or(Value::Null);
            let mut workouts = 0;
            let (mut first, mut last) = (i64::MAX, 0);
            let mut sets: Vec<(i64, f32, i32)> = Vec::new();
            for r in &account.workouts {
                let ids: Vec<&str> = r
                    .proposed_sets
                    .iter()
                    .filter(|s| s.exercise == e.key)
                    .map(|s| s.id.as_str())
                    .collect();
                if ids.is_empty() {
                    continue;
                }
                workouts += 1;
                first = first.min(r.workout.started_at_ms);
                last = last.max(r.workout.started_at_ms);
                sets.extend(
                    r.completed_sets
                        .iter()
                        .filter(|c| ids.contains(&c.proposed_set_id.as_str()))
                        .map(|c| (r.workout.started_at_ms, c.actual_weight, c.actual_reps)),
                );
            }
            let heaviest = sets
                .iter()
                .max_by(|a, b| a.1.total_cmp(&b.1))
                .map(|s| json!({ "weight_lb": round(s.1), "reps": s.2, "on": date(s.0) }));
            let latest: Vec<Value> = sets
                .iter()
                .rev()
                .take(5)
                .map(|s| json!({ "weight_lb": round(s.1), "reps": s.2, "on": date(s.0) }))
                .collect();
            let own = words(&e.name);
            let maybe: Vec<Value> = program
                .all_exercises()
                .into_iter()
                .filter(|o| !o.unsorted && o.measure == e.measure)
                .filter(|o| words(&o.name).iter().any(|w| own.contains(w)))
                .take(8)
                .map(|o| json!({ "key": o.key, "name": lift_name(&o.key, &o.name, mark), "equipment": serde_json::to_value(o).unwrap_or(Value::Null)["equipment"] }))
                .collect();
            json!({
                "key": e.key,
                "name": theirs(&e.name, mark),
                "equipment": v["equipment"],
                "measure": v.get("measure").cloned().unwrap_or(json!("reps")),
                "weights_guessed": program.weights(&e.key).into_iter().map(|(m, w)| (m, json!(round(w)))).collect::<serde_json::Map<_, _>>(),
                "workouts": workouts,
                "sets": sets.len(),
                "from": if workouts > 0 { date(first) } else { String::new() },
                "to": if workouts > 0 { date(last) } else { String::new() },
                "heaviest": heaviest,
                "latest": latest,
                "may_be": maybe,
            })
        })
        .collect();
    if program.small() {
        return json!({ "waiting": lifts.len(), "lifts": lifts });
    }
    json!({
        "waiting": lifts.len(),
        "lifts": lifts,
        "muscles": program.muscles.iter().map(|m| m.key.clone()).collect::<Vec<_>>(),
    })
}

/// `mark`: for someone else, the names they gave marked as theirs.
pub(super) fn exercises(program: &Program, arguments: &Value, mark: bool) -> Value {
    let builtin = edit::builtin_keys();
    let get = |name: &str| arguments.get(name).and_then(Value::as_str);
    let query = get("query").map(str::to_lowercase);
    let keys: Option<Vec<&str>> = arguments
        .get("keys")
        .and_then(Value::as_array)
        .map(|k| k.iter().filter_map(Value::as_str).collect());
    let primary_only = arguments
        .get("primary_only")
        .and_then(Value::as_bool)
        .unwrap_or(false);
    let limit = int(arguments, "limit", 30, 1, 100) as usize;
    let equipment: Option<Vec<String>> = match arguments.get("equipment") {
        Some(Value::String(one)) => Some(vec![one.clone()]),
        Some(Value::Array(_)) => strings(arguments, "equipment"),
        _ => None,
    };
    let matching: Vec<Value> = program
        .exercises
        .iter()
        .map(|e| (e, serde_json::to_value(e).unwrap_or(Value::Null)))
        .filter(|(e, _)| keys.as_ref().is_none_or(|k| k.contains(&e.key.as_str())))
        .filter(|(e, _)| {
            query.as_ref().is_none_or(|q| {
                e.name.to_lowercase().contains(q.as_str()) || e.key.contains(q.as_str())
            })
        })
        .filter(|(_, v)| {
            equipment
                .as_ref()
                .is_none_or(|eq| eq.iter().any(|e| v["equipment"] == *e))
        })
        .filter(|(e, _)| {
            get("muscle").is_none_or(|m| {
                let weights = program.weights(&e.key);
                if primary_only {
                    weights.first().is_some_and(|(f, _)| f == m)
                } else {
                    weights.iter().any(|(f, _)| f == m)
                }
            })
        })
        .map(|(e, v)| {
            let weights: serde_json::Map<String, Value> = program
                .weights(&e.key)
                .into_iter()
                .map(|(m, w)| (m, json!(round(w))))
                .collect();
            let mut out = json!({
                "key": e.key,
                "name": lift_name(&e.key, &e.name, mark),
                "equipment": v["equipment"],
                "weights": weights,
                "built_in": builtin.contains(&e.key),
            });
            // Only what the lift sets: the rest is the programme's.
            let workouts: Vec<String> = program
                .workouts
                .iter()
                .filter(|w| w.exercises.contains(&e.key))
                .map(|w| w.id.clone())
                .collect();
            if !workouts.is_empty() {
                out["in_workouts"] = json!(workouts);
            }
            if !e.settings.is_empty() {
                out["settings"] = json!(e.settings);
            }
            if v["measure"] != "reps" {
                out["measure"] = v["measure"].clone();
            }
            if e.per_side {
                out["per_side"] = json!(true);
            }
            if e.one_dumbbell {
                out["one_dumbbell"] = json!(true);
            }
            if !e.tempo.is_empty() {
                out["tempo"] = json!(e.tempo);
            }
            out
        })
        .collect();
    let total = matching.len();
    json!({
        "found": total,
        "shown": total.min(limit),
        "exercises": matching.into_iter().take(limit).collect::<Vec<_>>(),
        "muscles": program.muscles.iter().map(|m| json!({
            "key": m.key, "name": m.name, "tracked": m.tracked,
        })).collect::<Vec<_>>(),
    })
}

/// The workout library and its plans, as `list_library` gives them.
pub(super) fn library() -> Value {
    json!({
        "workouts": schlift_core::template_library::library().iter().map(|t| json!({
            "library_id": t.id, "name": t.name, "group": t.group_label, "blurb": t.blurb, "exercises": t.exercises,
        })).collect::<Vec<_>>(),
        "plans": schlift_core::template_library::plans().iter().map(|p| json!({
            "id": p.id, "name": p.name, "blurb": p.blurb, "workouts": p.library_ids,
        })).collect::<Vec<_>>(),
    })
}

pub(super) fn problems(problems: &[schlift_core::pb::ProgramProblem]) -> Vec<Value> {
    problems
        .iter()
        .map(|p| json!({ "path": p.path, "message": p.message, "error": p.error }))
        .collect()
}

/// A share as a whole number out of a hundred.
pub(super) fn percent(share: f32) -> i64 {
    (f64::from(share) * 100.0).round() as i64
}

/// Where the person stands, for an assistant.
/// One path of the program; a lift with its settings as they are now,
/// where each comes from, and each workout's own way of doing it.
pub(super) fn program_part(account: &Account, path: &str, now: i64) -> Result<Value, String> {
    let program = &account.program;
    if program.small() && path.starts_with("muscle") {
        return Err(
            "get_muscles gives the muscles and the groups: they aren't in the programme".into(),
        );
    }
    let value = edit::part(program, path)?;
    let Some(key) = path
        .strip_prefix("exercises[")
        .and_then(|rest| rest.strip_suffix(']'))
    else {
        return Ok(json!({ "value": value }));
    };
    let phase = schlift_core::phase::at(account, program, now).map(|at| at.phase);
    let at = |workout| Context {
        workout,
        phase: phase.as_ref(),
    };
    let resolved = |workout| {
        let r = program.resolve(key, at(workout));
        json!({
            "sets": r.sets,
            "reps": if r.rep_low == r.rep_high { json!(r.rep_low) } else { json!([r.rep_low, r.rep_high]) },
            "rest_seconds": r.rest_seconds,
            "warmups": r.warmups,
            "progression": r.progression,
            "scheme": r.scheme,
            "answers": r.answers.map_or(json!("none"), |a| json!(a)),
            "hint": r.hint,
        })
    };
    let from = |workout| -> serde_json::Map<String, Value> {
        program
            .sources(key, at(workout))
            .into_iter()
            .map(|(field, path)| (field.to_string(), json!(path)))
            .collect()
    };
    let in_workouts: Vec<Value> = program
        .workouts
        .iter()
        .filter(|w| w.lifts.contains_key(key))
        .map(|w| json!({ "workout": w.id, "resolved": resolved(Some(&w.id)), "from": from(Some(&w.id)) }))
        .collect();
    Ok(json!({
        "value": value,
        "phase": phase.as_ref().map(|p| &p.id),
        "resolved": resolved(None),
        "from": from(None),
        "in_workouts": in_workouts,
    }))
}

/// Where they stand; `mark`: for someone else, whose words are marked.
pub(super) fn profile(account: &Account, now: i64, mark: bool) -> Value {
    let view = View::new(account, now);
    let home = view.home();
    let program_summary = view.program_summary();
    let planner = Planner::new(account, now);
    let program = &account.program;
    let unit = match account.unit() {
        schlift_core::weight_units::AppWeightUnit::Kg => "kg",
        schlift_core::weight_units::AppWeightUnit::Lb => "lb",
    };
    let lifts: Vec<Value> = home
        .plans
        .iter()
        .filter(|p| p.last_performed_at_ms > 0)
        .filter_map(|p| {
            let d = p.decision.as_ref()?;
            let walk = planner.walk(&d.exercise);
            Some(json!({
                "exercise": d.exercise,
                "name": program.exercise(&d.exercise).map_or_else(|| json!(""), |e| lift_name(&e.key, &e.name, mark)),
                "sessions": walk.points.len(),
                "last_done": date(p.last_performed_at_ms),
                "estimated_max": walk.max.map(round),
                "last": walk.last.as_ref().map(|l| json!({ "weight_lb": round(l.weight), "reps": l.reps, "sets": l.sets })),
                "next": plan(d),
                "weight_set": p.overridden,
            }))
        })
        .collect();
    json!({
        "unit": unit,
        "weights_are": "pounds, whatever the unit",
        "program": json!({ "name": theirs(&program_summary.name, mark), "author": program_summary.author, "note": theirs(&program_summary.note, mark) }),
        "phase": home.phase.as_ref().map(|p| json!({
            "id": p.phase_id, "name": theirs(&p.name, mark), "week": p.week, "weeks": p.weeks,
            "scale": p.scale, "deload_now": p.detour, "next": theirs(&p.next_name, mark),
        })),
        "workouts": home.templates.iter().map(|t| json!({
            "id": t.id, "name": theirs(&t.name, mark), "exercises": t.exercises, "rotation": t.in_rotation,
        })).collect::<Vec<_>>(),
        "suggested_next": home.suggested_template_id,
        "finished_workouts": view.finished().len(),
        "starting_weights_lb": account.starting_weights,
        "body_weight_lb": account.body_weights.last().map(|b| round(kg_to_pounds(b.weight_kg))),
        "weights_set": account.overrides.iter().map(|(k, o)| json!({
            "exercise": k, "weight_lb": round(o.weight), "reps": o.reps, "sets": o.sets, "on": date(o.at_ms),
        })).collect::<Vec<_>>(),
        "this_week": if program.small() { home.groups.iter().map(|g| json!({
            "group": g.id,
            "done_percent": percent(g.completion),
            "target_sets": g.target,
        })).collect::<Vec<_>>() } else { home.volume.iter().map(|v| json!({
            "muscle": v.key, "hard_sets": round(v.completed_sets_7d), "target": [v.target_low, v.target_high],
        })).collect::<Vec<_>>() },
        "recovering": if program.small() { home.groups.iter().filter(|g| g.hours_left > 0).map(|g| json!({
            "group": g.id, "hours_left": g.hours_left,
        })).collect::<Vec<_>>() } else { home.recovery.iter().filter(|r| !r.recovered).map(|r| json!({
            "muscle": r.key, "hours_left": r.hours_remaining,
        })).collect::<Vec<_>>() },
        "lifts": lifts,
    })
}

/// Finished workouts, newest first. `mark`: for someone else, whose
/// words (workout names, notes) are marked as theirs.
pub(super) fn history(
    account: &Account,
    exercise: Option<&str>,
    since: Option<i64>,
    limit: usize,
    now: i64,
    mark: bool,
) -> Value {
    let view = View::new(account, 0);
    let program = &account.program;
    // The workout under way first, as far as it has got: the set just done
    // is in it (the server folds what the phone sent a moment ago).
    let workouts: Vec<Value> = account
        .active_workout()
        .into_iter()
        .chain(view.finished())
        .filter(|r| since.is_none_or(|s| r.workout.started_at_ms >= s))
        .filter(|r| exercise.is_none_or(|e| r.proposed_sets.iter().any(|s| s.exercise == e)))
        .take(limit)
        .map(|r| {
            let mut keys: Vec<&str> = Vec::new();
            for s in &r.proposed_sets {
                if !keys.contains(&s.exercise.as_str()) && exercise.is_none_or(|e| e == s.exercise) {
                    keys.push(&s.exercise);
                }
            }
            let under_way = r.workout.ended_at_ms == 0;
            let end = if under_way { now } else { r.workout.ended_at_ms };
            json!({
                "id": r.workout.id,
                "date": date(r.workout.started_at_ms),
                "name": theirs(&r.workout.name, mark),
                "under_way": under_way,
                "minutes": (end - r.workout.started_at_ms) / 60_000,
                // The rest running now, in seconds left, while one is.
                "resting_seconds_left": under_way
                    .then(|| r.completed_sets.iter().filter(|c| c.ended_at_ms > 0).max_by_key(|c| c.ended_at_ms))
                    .flatten()
                    .map(|c| (c.rest_until_ms - now) / 1000)
                    .filter(|left| *left > 0),
                // How long since the last set this server has: a phone
                // offline holds what it has logged since.
                "last_set_minutes_ago": under_way
                    .then(|| r.completed_sets.iter().map(|c| c.ended_at_ms).filter(|t| *t > 0).max())
                    .flatten()
                    .map(|t| (now - t) / 60_000),
                "workout_id": r.workout.template_id,
                // What they wrote: on the workout, or a set (its id).
                "notes": r.workout.notes.iter().filter(|n| !n.draft).map(|n| {
                    let mut note = json!({ "text": theirs(&n.text, mark) });
                    if under_way {
                        note["id"] = json!(n.id);
                    }
                    if !n.set_id.is_empty() {
                        note["set"] = json!(n.set_id);
                    }
                    note
                }).collect::<Vec<_>>(),
                "lifts": keys.iter().map(|key| {
                    let planned = r.decision(key);
                    let done_ids = done_set_ids(&r.completed_sets);
                    // A lift still being done (a set left to do) shows its
                    // taken-out sets, marked, so one can be put back
                    // (cancel: false); a lift taken out doesn't.
                    let going = under_way
                        && r.proposed_sets.iter().any(|s| {
                            s.exercise == *key && !s.cancelled && !done_ids.contains(&s.id)
                        });
                    let sets: Vec<Value> = r.proposed_sets.iter()
                        .filter(|s| s.exercise == *key && (!s.cancelled || going))
                        .map(|s| {
                            let done = r.completed_sets.iter().find(|c| c.proposed_set_id == s.id && c.ended_at_ms > 0);
                            let unit = unit_of(s.measure());
                            let mut set = json!({
                                "kind": if s.calibration { "ramp" } else if s.warmup { "warmup" } else { "working" },
                                "target": format!("{}{unit} × {}", s.target_reps, round(s.target_weight)),
                                "done": done.map(|c| format!("{}{unit} × {}", c.actual_reps, round(c.actual_weight))),
                            });
                            // The ids the live stream's events name, for
                            // the workout it is following.
                            // What edit_workout's fix_set names, finished
                            // or not.
                            if let Some(c) = done {
                                set["done_id"] = json!(c.id);
                            }
                            if done.is_some() && !s.is_working() {
                                set["not_counted"] = json!(if s.calibration {
                                    "it finds what they can lift"
                                } else {
                                    "warmup"
                                });
                            } else if done.is_some() && s.is_partial() {
                                set["counts_as_sets"] = json!(round(program.volume.partial_credit));
                            }
                            if s.rep_ms > 0 {
                                set["rep_seconds"] = json!(f64::from(s.rep_ms) / 1000.0);
                            }
                            if s.every_seconds > 0 {
                                set["every_seconds"] = json!(s.every_seconds);
                            }
                            match s.style() {
                                SetStyle::Pulse => set["style"] = json!("pulse"),
                                SetStyle::OneAndQuarter => set["style"] = json!("one_and_quarter"),
                                SetStyle::Unspecified => {}
                            }
                            if under_way {
                                set["id"] = json!(s.id);
                                if let Some(name) = edit_workout::set_name(r, &s.id) {
                                    set["name"] = json!(name);
                                }
                                set["rest_seconds"] = json!(s.rest_seconds);
                                if !s.group.is_empty() {
                                    set["group"] = json!(s.group);
                                }
                                if s.skipped {
                                    set["skipped"] = json!(true);
                                }
                                if s.cancelled {
                                    set["taken_out"] = json!(true);
                                }
                                if s.role() == SetRole::Amrap {
                                    set["amrap"] = json!(true);
                                }
                                if !s.tempo.is_empty() {
                                    set["tempo"] = json!(s.tempo);
                                }
                            }
                            set
                        })
                        .collect();
                    let mut lift = json!({ "exercise": key, "plan": planned.map(plan), "sets": sets });
                    match r.lift_answer(key) {
                        LiftAnswer::Easy => lift["went"] = json!("easy"),
                        LiftAnswer::Perfect => lift["went"] = json!("perfect"),
                        LiftAnswer::Hard => lift["went"] = json!("hard"),
                        LiftAnswer::Unspecified => {}
                    }
                    lift
                }).collect::<Vec<_>>(),
            })
        })
        .collect();
    json!({ "weights_are": "pounds", "workouts": workouts })
}

/// What a set's number is of, after it: nothing for reps.
fn unit_of(measure: schlift_core::pb::Measure) -> &'static str {
    match measure {
        schlift_core::pb::Measure::Seconds => " s",
        schlift_core::pb::Measure::Metres => " m",
        schlift_core::pb::Measure::Unspecified => "",
    }
}

/// `3×8 @ 135`: sets, reps and weight in a few characters.
pub(super) fn scheme(sets: i32, reps: i32, weight: f32) -> String {
    format!("{sets}×{reps} @ {}", round(weight))
}

/// Sets as done, runs of the same weight and reps together:
/// `1×5 @ 185, 3×8 @ 155`.
pub(super) fn sets_done(sets: &[(f32, i32)]) -> String {
    let mut runs: Vec<(i32, f32, i32)> = Vec::new();
    for &(weight, reps) in sets {
        match runs.last_mut() {
            Some((n, w, r)) if *w == weight && *r == reps => *n += 1,
            _ => runs.push((1, weight, reps)),
        }
    }
    runs.iter()
        .map(|(n, w, r)| scheme(*n, *r, *w))
        .collect::<Vec<_>>()
        .join(", ")
}

/// Each lift's sessions over time, for `get_progress`.
pub(super) fn progress(account: &Account, now: i64, exercise: Option<&str>, since: i64) -> Value {
    let all = View::new(account, now).get_exercise_progress();
    let lifts: Vec<Value> = all
        .exercises
        .iter()
        .filter(|e| exercise.is_none_or(|k| k == e.exercise))
        .filter_map(|e| {
            let points: Vec<Value> = e
                .points
                .iter()
                .filter(|p| p.date_ms >= since)
                .map(|p| {
                    json!({
                        "date": date(p.date_ms),
                        "top_set": format!("{} × {}", p.top_reps, round(p.top_weight)),
                        "sets": p.sets,
                        "volume_lb": round(p.volume),
                        "estimated_max": round(p.estimated_max),
                    })
                })
                .collect();
            (!points.is_empty()).then(|| {
                json!({
                    "exercise": e.exercise,
                    "name": e.name,
                    "bodyweight": e.bodyweight,
                    "max_is": if e.bodyweight { "reps" } else { "pounds" },
                    "sessions": points,
                })
            })
        })
        .collect();
    json!({ "workouts": all.workout_count, "lifts": lifts })
}
