//! simulate_program: a draft run over the sessions to come.

use super::*;

/// The most lifts in a simulated workout, and the most of them over a run
/// (sixty sessions of twenty): what a run costs grows faster than either.
const MAX_SIMULATED_LIFTS: usize = 40;

const MAX_LIFT_SESSIONS: usize = 1_200;

/// The lifts in the longest workout a run could pick.
fn most_lifts(account: &Account, request: &SimulateProgramRequest) -> usize {
    let parsed = Program::parse(&request.program_json).ok();
    let program = parsed.as_ref().unwrap_or(&account.program);
    if !request.exercises.is_empty() {
        let known: std::collections::HashSet<&String> = request
            .exercises
            .iter()
            .filter(|key| program.knows(key))
            .collect();
        return known.len();
    }
    if let Some(workout) = program.workout(&request.template_id) {
        return workout.exercises.len();
    }
    let planned = program.workouts.iter().map(|w| w.exercises.len()).max();
    // With no workout to pick, it runs the lifts of the last one done.
    planned.unwrap_or_else(|| {
        let mut lifts = std::collections::HashSet::new();
        if let Some(last) = account.workouts.last() {
            lifts.extend(last.proposed_sets.iter().map(|s| &s.exercise));
        }
        lifts.len()
    })
}

/// simulate_program: the draft run (or, with `sessions: 0`, only checked)
/// against `user`'s account, and kept for the caller.
pub(super) async fn simulate(
    ctx: &Ctx<'_>,
    user: &User,
    arguments: &Value,
) -> Result<Value, Failure> {
    let now = ctx.now;
    let effort = match arguments.get("effort").and_then(Value::as_str) {
        None | Some("all_hit") => SimulatedEffort::AllHit,
        Some("last_set_short") => SimulatedEffort::LastSetShort,
        Some("all_short") => SimulatedEffort::AllShort,
        Some("miss_every") => SimulatedEffort::MissEvery,
        Some(other) => return Err(Failure::Tool(format!("no effort {other:?}"))),
    };
    let maxes = maxes(arguments)?;
    let account = std::sync::Arc::new(ctx.mcp.db.read_account(&user.id, Clone::clone).await?);
    let drafted = source(ctx, user, &account, arguments, false).await?;
    let keep = |drafted: &Drafted| {
        let base = base_of(&account, &drafted.standing_on);
        ctx.mcp.drafts.keep(ctx.caller, &user.id, base, drafted)
    };
    let mut out = if arguments.get("sessions").and_then(Value::as_i64) == Some(0) {
        // Only checked.
        // With no draft, their programme as it is.
        let same = drafted.doc.is_empty();
        let program_json = if same {
            account.program.to_json()
        } else {
            drafted.doc.clone()
        };
        let checked =
            View::new(&account, now).validate_program(ValidateProgramRequest { program_json })?;
        let ok = !checked.problems.iter().any(|p| p.error);
        let mut out = json!({
            "ok": ok,
            "applied": drafted.applied,
            "problems": problems(&checked.problems),
            "checked_only": "sessions: 0 only checks the draft; give sessions to run it",
        });
        if same {
            out["no_draft"] =
                json!("no source or edits were sent: this is their programme as it is");
        } else if ok {
            out["draft"] = json!(keep(&drafted));
        }
        out
    } else {
        let request = SimulateProgramRequest {
            program_json: drafted.doc.clone(),
            sessions: int(arguments, "sessions", 6, 0, 60),
            every_days: int(arguments, "every_days", 2, 1, 14),
            effort: effort as i32,
            miss_every: int(arguments, "miss_every", 3, 1, 60),
            template_id: arguments
                .get("template_id")
                .and_then(Value::as_str)
                .unwrap_or_default()
                .to_string(),
            history: int(arguments, "history", 6, 0, 60),
            exercises: strings(arguments, "exercises").unwrap_or_default(),
        };
        let lifts = most_lifts(&account, &request);
        if lifts > MAX_SIMULATED_LIFTS {
            return Err(Failure::Tool(format!(
                "a run takes workouts of at most {MAX_SIMULATED_LIFTS} lifts; this has one of {lifts}. Name fewer with exercises"
            )));
        }
        let most = MAX_LIFT_SESSIONS / lifts.max(1);
        if usize::try_from(request.sessions).unwrap_or(0) > most {
            return Err(Failure::Tool(format!(
                "that run is too long: with {lifts} lifts in a workout, ask for at most {most} sessions"
            )));
        }
        ctx.mcp.simulations.take(ctx.caller).map_err(|wait| {
            Failure::Tool(format!(
                "Too many simulations in a short time: wait {} seconds, then carry on",
                wait.as_secs() + 1
            ))
        })?;
        let maxes_given: Vec<String> = maxes.keys().cloned().collect();
        // Seconds of work at its longest: off the threads that answer
        // everyone, a couple at a time.
        let turn = ctx.mcp.simulating.clone().acquire_owned().await;
        let simulated_account = account.clone();
        let (run, details) = tokio::task::spawn_blocking(move || {
            let (account, _turn) = (simulated_account, turn);
            schlift_core::simulate::simulate_detailed(&account, now, &request, &maxes)
        })
        .await
        .map_err(|e| Failure::Server(format!("a simulation: {e}")))?;
        if run.problems.iter().any(|p| p.error) {
            return Err(Failure::Tool(
                serde_json::to_string_pretty(&json!({
                    "applied": drafted.applied,
                    "problems": problems(&run.problems),
                }))
                .unwrap_or_default(),
            ));
        }
        let id = (!drafted.doc.is_empty()).then(|| keep(&drafted));
        simulated(arguments, &run, &details, &maxes_given, drafted.applied, id)
    };
    if let Some(note) = &drafted.note {
        out["source"] = json!(note);
    }
    muscles::said_with(
        &mut out,
        muscles::effects(&account, now, &drafted, !user.me),
    );
    if !drafted.replacing.is_empty() && !drafted.anew {
        out["builds_on"] = json!(drafted.replacing);
    }
    drafts::waiting_said(ctx, user, &account, &drafted, &mut out);
    let asked = |name: &str| arguments.get(name).is_some_and(|v| !v.is_null());
    let short = arguments["summary"].as_bool().unwrap_or_default();
    let checked_only = arguments["sessions"].as_i64() == Some(0);
    if account.program.small() && (short || checked_only || asked("muscles")) {
        out["normal_week"] =
            muscles::normal_week(&account, &drafted, arguments, !user.me).map_err(Failure::Tool)?;
    }
    Ok(out)
}

/// A run as simulate_program shows it: in full, or with `summary` a line
/// a session per lift.
fn simulated(
    arguments: &Value,
    run: &schlift_core::pb::SimulateProgramResponse,
    details: &[schlift_core::simulate::ForwardDetail],
    maxes_given: &[String],
    applied: usize,
    id: Option<String>,
) -> Value {
    // The forward workouts are the last ones, in order.
    let first_forward = run.workouts.len() - details.len();
    let detail = |i: usize| i.checked_sub(first_forward).and_then(|i| details.get(i));
    let only: Option<Vec<String>> = strings(arguments, "lifts");
    let shown = |key: &str| only.as_ref().is_none_or(|o| o.iter().any(|k| k == key));
    let notes = run_notes(details, maxes_given);
    if arguments
        .get("summary")
        .and_then(Value::as_bool)
        .unwrap_or(false)
    {
        let ramped = details
            .iter()
            .flat_map(|d| &d.lifts)
            .any(|l| !l.ramp.is_empty() && !maxes_given.contains(&l.exercise));
        let mut out = json!({
            "applied": applied,
            "draft": id,
            "workouts": run.workouts.iter().enumerate().filter_map(|(i, w)| detail(i).map(|d| {
                format!("{} {} · {} min", date(w.at_ms), w.name, d.minutes)
            })).collect::<Vec<_>>(),
            "lifts": summary(&run.workouts, details, &shown),
            "problems": problems(&run.problems),
        });
        if !notes.is_empty() {
            out["notes"] = json!(notes);
        }
        if ramped {
            out["ramp_note"] = json!(RAMP_NOTE);
        }
        return out;
    }
    let workouts: Vec<Value> = run
        .workouts
        .iter()
        .enumerate()
        .map(|(i, w)| {
            json!({
                "date": date(w.at_ms),
                "past": w.past,
                "workout": w.name,
                "minutes": detail(i).map(|d| d.minutes),
                "lifts": w.lifts.iter().filter(|l| shown(&l.exercise)).map(|l| json!({
                    "exercise": l.exercise,
                    "plan": l.decision.as_ref().map(plan),
                    "planned_then": l.recorded.as_ref().map(|d| json!({ "sets": d.sets, "reps": d.reps, "weight_lb": round(d.weight) })),
                    "done": { "weight_lb": round(l.done_weight), "reps": l.done_reps, "every_rep": l.hit },
                    "done_sets": detail(i).and_then(|d| d.lifts.iter().find(|x| x.exercise == l.exercise)).map(|x| json!({
                        "ramp": x.ramp.iter().map(|(w, r)| format!("{r} @ {}", round(*w))).collect::<Vec<_>>(),
                        "working": sets_done(&x.working),
                    })),
                })).collect::<Vec<_>>(),
            })
        })
        .collect();
    let mut out = json!({
        "applied": applied,
        "draft": id,
        "workouts": workouts,
        "problems": problems(&run.problems),
    });
    if !notes.is_empty() {
        out["notes"] = json!(notes);
    }
    out
}

/// Told with a summary whose new lifts ramped with no `maxes`.
const RAMP_NOTE: &str = "Lifts marked `ramp` were never done: their first session ramps up to find a working weight. With no `maxes` for them the simulated lifter is a stand-in (two rungs in full, the third one rep short), so the weights after the ramp say nothing about this person. Give `maxes` (estimated one-rep max, lb) to see where they'd settle, or judge only the ramp and the progression after it.";

/// A simulation per lift: one line a session and where it starts and ends,
/// for `simulate_program`'s `summary`. A forward session says each set as
/// done; a new lift's first one, its ramp.
fn summary(
    workouts: &[schlift_core::pb::SimulatedWorkout],
    details: &[schlift_core::simulate::ForwardDetail],
    shown: &dyn Fn(&str) -> bool,
) -> Vec<Value> {
    let mut lifts: Vec<(String, Vec<String>, Vec<String>)> = Vec::new();
    // A lift whose number isn't reps, and what it counts.
    let mut measures: Vec<(String, &str)> = Vec::new();
    for (i, w) in workouts.iter().enumerate() {
        for l in w.lifts.iter().filter(|l| shown(&l.exercise)) {
            let Some(d) = l.decision.as_ref() else {
                continue;
            };
            match schlift_core::pb::Measure::try_from(d.measure) {
                Ok(schlift_core::pb::Measure::Seconds) => {
                    measures.push((l.exercise.clone(), "seconds"))
                }
                Ok(schlift_core::pb::Measure::Metres) => {
                    measures.push((l.exercise.clone(), "metres"))
                }
                _ => {}
            }
            let done = i
                .checked_sub(workouts.len() - details.len())
                .and_then(|i| details.get(i))
                .and_then(|f| f.lifts.iter().find(|x| x.exercise == l.exercise));
            let mut planned = if d.calibration {
                "ramp".to_string()
            } else {
                scheme(d.sets, d.reps, d.weight)
            };
            if !d.scheme.is_empty() && d.scheme != "straight" {
                planned.push_str(&format!(" ({})", d.scheme));
            }
            let mut line = format!(
                "{} {}{planned}",
                date(w.at_ms),
                if w.past { "(past) " } else { "" }
            );
            if d.max > 0.0 && !d.calibration {
                line.push_str(&format!(" · max {}", round(d.max)));
            }
            if let Some(then) = l.recorded.as_ref() {
                let then = scheme(then.sets, then.reps, then.weight);
                if then != planned {
                    line.push_str(&format!(" · was {then}"));
                }
            }
            match done {
                Some(x) => {
                    if !x.ramp.is_empty() {
                        let rungs: Vec<String> = x
                            .ramp
                            .iter()
                            .map(|(w, r)| format!("{r} @ {}", round(*w)))
                            .collect();
                        line.push_str(&format!(" {} → settled", rungs.join(", ")));
                    } else {
                        line.push_str(" · did");
                    }
                    line.push_str(&format!(
                        " {} {}",
                        sets_done(&x.working),
                        if l.hit { "hit" } else { "short" }
                    ));
                }
                None => line.push_str(&format!(
                    " · did {} @ {} {}",
                    l.done_reps,
                    round(l.done_weight),
                    if l.hit { "hit" } else { "short" }
                )),
            }
            match lifts.iter_mut().find(|(k, _, _)| *k == l.exercise) {
                Some((_, lines, plans)) => {
                    lines.push(line);
                    plans.push(planned);
                }
                None => lifts.push((l.exercise.clone(), vec![line], vec![planned])),
            }
        }
    }
    lifts
        .into_iter()
        .map(|(exercise, sessions, plans)| {
            let mut out = json!({
                "exercise": exercise,
                "from": plans.first(),
                "to": plans.last(),
                "sessions": sessions,
            });
            if let Some((_, measure)) = measures.iter().find(|(k, _)| *k == exercise) {
                out["counts"] = json!(measure);
            }
            out
        })
        .collect()
}

/// What a forward run should tell an assistant beyond its numbers: maxes
/// it gave that nothing used, ramps that ran out of rungs before the max
/// it gave.
fn run_notes(
    details: &[schlift_core::simulate::ForwardDetail],
    maxes_given: &[String],
) -> Vec<String> {
    let mut notes = Vec::new();
    let lifts: Vec<&schlift_core::simulate::LiftDone> =
        details.iter().flat_map(|d| &d.lifts).collect();
    let unused: Vec<&str> = maxes_given
        .iter()
        .filter(|k| {
            !lifts
                .iter()
                .any(|l| l.exercise == **k && !l.ramp.is_empty())
        })
        .map(String::as_str)
        .collect();
    if !unused.is_empty() {
        notes.push(format!(
            "maxes not used for {}: only a lift never done ramps (a bodyweight lift doesn't; it starts at the bottom of its range), and only in a workout the run did",
            unused.join(", ")
        ));
    }
    let mut capped: Vec<&str> = lifts
        .iter()
        .filter(|l| l.ramp_capped && maxes_given.contains(&l.exercise))
        .map(|l| l.exercise.as_str())
        .collect();
    capped.dedup();
    if !capped.is_empty() {
        notes.push(format!(
            "{}: the ramp ran out of rungs (calibration.max_rungs) before the max you gave, and settled where it stopped. The app does the same for this person unless they type a bigger jump on a rung; calibration.rung_factor and max_rungs change it for every new lift",
            capped.join(", ")
        ));
    }
    notes
}

/// `simulate_program`'s `maxes`: exercise key to a max over 0.
fn maxes(arguments: &Value) -> Result<schlift_core::collections::FastMap<String, f32>, Failure> {
    let Some(given) = arguments.get("maxes") else {
        return Ok(Default::default());
    };
    let Some(given) = given.as_object() else {
        return Err(Failure::Tool(
            "maxes is an object: {\"exercise_key\": one-rep max in lb}".into(),
        ));
    };
    given
        .iter()
        .map(|(key, max)| match max.as_f64() {
            Some(m) if m > 0.0 && m < 5000.0 => Ok((key.clone(), m as f32)),
            _ => Err(Failure::Tool(format!(
                "maxes.{key}: a one-rep max in lb (reps for a bodyweight lift), over 0"
            ))),
        })
        .collect()
}
