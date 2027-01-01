//! edit_workout: changes to a workout, as the phone makes them, and what of
//! them stays in the programme.

use super::asks::{kind_of, Asked};
use super::waiting::{still_waiting, weigh, Before};
use super::*;
use schlift_core::api::{name_of_set, set_named, LiveEdits};
use schlift_core::pb::workout_mutation::Mutation as M;
use schlift_core::pb::{
    live_edit::Kind, KeptState, LiftNames, LiveAdd, LiveEdit, LiveGroup, LiveSwap, Measure, SetAsk,
    SetAskOne,
};

/// The most changes one call makes.
const MOST: usize = 50;

fn refused(i: usize, why: &str) -> Failure {
    // The core counts its own: one at a time here.
    let why = why.strip_prefix("changes[0] ").unwrap_or(why);
    let why = why.strip_suffix("; nothing changed").unwrap_or(why);
    Failure::Tool(format!("changes[{i}]: {why}; nothing changed"))
}

/// edit_workout: changes to the workout under way (or a finished one's done
/// sets), with programme edits beside them, sent to wait for their yes.
pub(super) async fn edit_workout(
    ctx: &Ctx<'_>,
    user: &User,
    arguments: &Value,
) -> Result<Value, Failure> {
    check_arguments(arguments)?;
    let changes: &[Value] = arguments
        .get("changes")
        .and_then(Value::as_array)
        .map_or(&[], Vec::as_slice);
    let account = ctx.mcp.db.read_account(&user.id, Clone::clone).await?;
    let replaces = arguments["replaces"].as_str().unwrap_or_default().trim();
    if !replaces.is_empty() {
        still_waiting(ctx, &account, replaces)?;
    }
    let edits = arguments.get("edits").and_then(Value::as_array);
    let edits = edits.map_or(&[][..], Vec::as_slice);
    if changes.is_empty() {
        if edits.is_empty() && !replaces.is_empty() {
            return people::withdraw(ctx.mcp, ctx.caller, user, replaces).await;
        }
        return Err(Failure::Tool(if edits.is_empty() {
            "send `changes`: a list of 1 to 50 changes".into()
        } else {
            "`edits` go with `changes` to the workout: to change the programme alone, set_program"
                .into()
        }));
    }
    let workout_id = workout_of(&account, arguments)?;
    let finished = account
        .workout(&workout_id)
        .is_some_and(|w| w.workout.ended_at_ms > 0);
    for (i, change) in changes.iter().enumerate() {
        let kind = kind_of(change).unwrap_or_default();
        if finished && kind != "fix_set" {
            return Err(refused(
                i,
                "that workout is finished: only fix_set corrects its done sets",
            ));
        }
        // A note has no author: written by someone else it would read, to
        // them and to their own assistant, as their own words.
        if !user.me && kind == "note" {
            return Err(refused(
                i,
                "a workout's notes are their own words, so a note isn't sent to someone else; \
                 say it in `why`, or to your person",
            ));
        }
        if kind == "discard" && changes.len() > 1 {
            return Err(refused(
                i,
                "`discard` is a change of its own: send it alone",
            ));
        }
    }
    let mut sent = people::Sent {
        note: arguments["why"].as_str().unwrap_or_default().trim().into(),
        withdraw: (!replaces.is_empty())
            .then(|| replaces.to_string())
            .into_iter()
            .collect(),
        ..Default::default()
    };
    // These are the workout's own: what goes beside a change to one under
    // way isn't taken here, rather than left out unsaid.
    if finished || kind_of(&changes[0]) == Some("discard") {
        let beside = ["keep", "edits"]
            .into_iter()
            .find(|name| match &arguments[*name] {
                Value::Bool(on) => *on,
                Value::Array(edits) => !edits.is_empty(),
                _ => false,
            });
        if let Some(name) = beside {
            return Err(Failure::Tool(format!(
                "`{name}` goes with changes to a workout under way: send the programme's change \
                 with set_program; nothing changed"
            )));
        }
    }
    if let ("discard", [change]) = (kind_of(&changes[0]).unwrap_or_default(), changes) {
        return discard(ctx, user, &account, change, workout_id, sent).await;
    }
    if finished {
        sent.ops = vec![corrections(ctx, &account, &workout_id, changes)?];
        return people::propose(ctx.mcp, ctx.caller, ctx.client, user, sent).await;
    }
    let made = live(ctx, &account, arguments, workout_id, changes, edits, sent)?;
    let mut out = people::propose(ctx.mcp, ctx.caller, ctx.client, user, made.sent).await?;
    if let (Some(out), Value::Object(said)) = (out.as_object_mut(), made.said) {
        // A friend's own names are in what is said of their workout.
        let marked = said.into_iter().map(|(name, value)| match value {
            // Notes are this server's own words, about the call.
            Value::Array(lines) if !user.me && name != "notes" => {
                let lines = lines.into_iter().map(|line| match line {
                    Value::String(line) => theirs(&line, true),
                    other => other,
                });
                (name, Value::Array(lines.collect()))
            }
            value => (name, value),
        });
        out.extend(marked);
    }
    Ok(out)
}

/// The call's own arguments, each known and of its type.
fn check_arguments(arguments: &Value) -> Result<(), Failure> {
    let bad = |why: &str| Err(Failure::Tool(format!("{why}; nothing changed")));
    for (name, value) in arguments.as_object().into_iter().flatten() {
        let fine = match name.as_str() {
            "changes" | "edits" => value.is_array(),
            "keep" => value.is_boolean(),
            "user" | "workout_id" | "why" | "replaces" => value.is_string(),
            _ => {
                return bad(&format!(
                    "edit_workout doesn't take `{name}`: it takes user, changes, keep, why, \
                     edits, replaces and workout_id"
                ))
            }
        };
        if !fine && !value.is_null() {
            return bad(&format!("`{name}` is the wrong type"));
        }
    }
    let changes = arguments.get("changes").and_then(Value::as_array);
    if changes.is_some_and(|c| c.len() > MOST) {
        return bad("send 1 to 50 changes");
    }
    Ok(())
}

fn workout_of(account: &Account, arguments: &Value) -> Result<String, Failure> {
    match arguments["workout_id"].as_str().map(str::trim) {
        Some(id) if !id.is_empty() => match account.workout(id) {
            Some(_) => Ok(id.to_string()),
            None => Err(Failure::Tool(format!(
                "no workout {id:?}: get_history gives their ids"
            ))),
        },
        _ => account
            .active_workout()
            .map(|w| w.workout.id.clone())
            .ok_or_else(|| {
                Failure::Tool(
                    "no workout is under way: edit_workout changes one they are doing now (or, with workout_id, corrects a finished one's done sets)".into(),
                )
            }),
    }
}

/// The workout thrown away, as if it never happened; what waits to be done
/// to it goes too.
async fn discard(
    ctx: &Ctx<'_>,
    user: &User,
    account: &Account,
    change: &Value,
    workout_id: String,
    mut sent: people::Sent,
) -> Result<Value, Failure> {
    if change["discard"].as_bool() != Some(true) {
        return Err(refused(0, "`discard` is true to throw the workout away"));
    }
    let before = Before::of(ctx, account);
    let mut withdrawn = None;
    if before.workout.is_some() {
        if before.program.is_some() || !before.weights.is_empty() {
            withdrawn = Some(format!(
                "your change {} went with the workout, what it did to their programme too: send \
                 that with set_program if it was meant to stay",
                before.id
            ));
        }
        if !sent.withdraw.contains(&before.id) {
            sent.withdraw.push(before.id);
        }
    }
    sent.ops = vec![ChangeOp::Discard { workout_id }];
    let mut out = people::propose(ctx.mcp, ctx.caller, ctx.client, user, sent).await?;
    if let Some(withdrawn) = withdrawn {
        out["withdrawn"] = json!(withdrawn);
    }
    Ok(out)
}

/// A finished workout's done sets corrected.
fn corrections(
    ctx: &Ctx<'_>,
    account: &Account,
    workout_id: &str,
    changes: &[Value],
) -> Result<ChangeOp, Failure> {
    let mut mutations = Vec::new();
    for (i, change) in changes.iter().enumerate() {
        let made = Asked::read(change, ctx.mcp.set_options)
            .and_then(|asked| fixed(account, workout_id, &asked))
            .map_err(|why| refused(i, &why))?;
        mutations.push(WorkoutMutation {
            mutation: Some(made),
        });
    }
    Ok(ChangeOp::Workout {
        workout_id: workout_id.to_string(),
        mutations,
    })
}

/// What a call makes: the change to send, and what to say of it.
struct Made {
    sent: people::Sent,
    said: Value,
}

/// Changes to the workout under way: the one waiting carried forward, then
/// the programme edits, then each change, against what those before left.
fn live(
    ctx: &Ctx<'_>,
    account: &Account,
    arguments: &Value,
    workout_id: String,
    changes: &[Value],
    edits: &[Value],
    mut sent: people::Sent,
) -> Result<Made, Failure> {
    let set_options = ctx.mcp.set_options;
    let keep = arguments["keep"].as_bool().unwrap_or(false);
    if keep && !set_options {
        return Err(Failure::Tool("`keep` isn't available yet".into()));
    }
    let waiting = Before::of(ctx, account);
    let replacing = sent.withdraw.contains(&waiting.id);
    // Until one change waits at a time, a new one waits beside the last,
    // but where it sets the programme too.
    let goes_on = set_options || !edits.is_empty();
    let before = if replacing || !goes_on {
        Before::default()
    } else {
        waiting.clone()
    };
    if goes_on && !waiting.id.is_empty() {
        sent.replacing.clone_from(&waiting.id);
        sent.withdraw.retain(|id| *id != waiting.id);
    }

    let mut copy = account.clone();
    let mut dropped: Vec<String> = before.lapsed.iter().cloned().collect();
    // The programme it makes, and the edits that alone make it.
    let mut chain = Some(Vec::new());
    let mut programmed = false;
    match before.program.clone() {
        Some((Ok((program, groups)), made_by)) => {
            copy.program = ProgramRef::new(program);
            copy.muscle_groups = groups;
            chain = made_by;
            programmed = true;
        }
        Some((Err(why), _)) => dropped.push(format!("your programme change ({why})")),
        None => {}
    }
    if !edits.is_empty() {
        let mut edits = edits.to_vec();
        edits.iter_mut().for_each(unmark);
        let applied = edit::apply_all(&copy.program, &copy.muscle_groups, &edits);
        let (doc, groups) = applied.map_err(|e| {
            Failure::Tool(format!(
                "edits[{}] ({}): {}; nothing changed",
                e.index, e.path, e.message
            ))
        })?;
        let (program, mut found) =
            schlift_core::program::validate_for(&doc.to_string(), copy.program.small());
        if let Some(program) = &program {
            found.extend(View::new(&copy, ctx.now).exercise_problems(program));
        }
        let program = match (program, found.iter().find(|p| p.error)) {
            (Some(program), None) => program,
            (_, problem) => {
                let why = problem.map_or("it doesn't read".into(), |p| {
                    format!("{}: {}", p.path, p.message)
                });
                return Err(Failure::Tool(format!("edits: {why}; nothing changed")));
            }
        };
        copy.program = ProgramRef::new(program);
        copy.muscle_groups = groups;
        if let Some(chain) = &mut chain {
            chain.extend(edits);
        }
        programmed = true;
    }
    weigh(ctx, &mut copy, &before.weights);

    let mut call = Call::new(&mut copy, ctx.now, uuid::Uuid::new_v4().to_string());
    call.set_options = set_options;
    let mut edits = LiveEdits::new(call, &workout_id).map_err(|e| Failure::Tool(e.to_string()))?;
    if let Some((id, mutations)) = &before.workout {
        if *id == workout_id {
            dropped.extend(edits.carry(mutations));
        } else {
            dropped.push("your changes to the workout before this one".into());
        }
    }
    // Sent before and waiting on its own: not in the workout these are
    // read against.
    let beside = !goes_on && has_workout_change(ctx, account, &workout_id);
    // What the workout is read as, where it isn't as they see it.
    let goes_on_from = if beside {
        " (changes you sent to it are still waiting for their yes, and aren't in it until then)"
            .to_string()
    } else if edits.made() > 0 {
        format!(
            " (this is read after your change still waiting, {id}; to start again without that \
             one, send `replaces`: \"{id}\")",
            id = before.id
        )
    } else {
        String::new()
    };
    let mut notes = Vec::new();
    for (i, change) in changes.iter().enumerate() {
        let made = edits.made();
        Asked::read(change, set_options)
            .and_then(|asked| one_change(&mut edits, &workout_id, &asked, keep, &mut notes))
            .map_err(|why| refused(i, &format!("{why}{goes_on_from}")))?;
        if edits.made() == made {
            notes.push(format!("changes[{i}] is so already in today's workout"));
        }
    }
    let finds_weight: Vec<String> = edits
        .to_test()
        .into_iter()
        .map(|(lift, sets, reps)| {
            format!(
                "{lift} was never done here, so it starts with a test set to find its weight, \
                 then {sets} × {reps}. Tell them so; or, if they know what they lift, send \
                 {{\"adjust\": \"{lift}\", \"weight_lb\": …}} and it is {sets} plain sets"
            )
        })
        .collect();
    let change = edits.finish().map_err(|e| Failure::Tool(e.to_string()))?;
    let kept = change.kept;
    if let Some(program) = kept.program {
        copy.program = ProgramRef::new(program);
        if let Some(chain) = &mut chain {
            chain.extend(kept.edits);
        }
        programmed = true;
    }

    let own = account
        .workout(&workout_id)
        .is_some_and(|w| account.program.workout(&w.workout.template_id).is_some());
    if programmed {
        // Too many together go as the programme they make.
        let chain = chain.filter(|all| all.len() <= edit::MAX_EDITS);
        if chain.is_none() && copy.muscle_groups != account.muscle_groups {
            return Err(Failure::Tool(
                "muscle groups can't change together with a whole programme: send their edits on \
                 their own, with set_program"
                    .into(),
            ));
        }
        sent.ops.push(ChangeOp::SetProgram {
            program: copy.program.clone(),
            edits: chain.unwrap_or_default(),
            note: String::new(),
        });
    }
    let weights = before.with_weights(kept.overrides);
    sent.ops
        .extend(weights.into_iter().map(ChangeOp::SetWeight));
    if !change.mutations.is_empty() {
        sent.ops.push(ChangeOp::Workout {
            workout_id,
            mutations: change.mutations,
        });
    }
    if sent.ops.is_empty() {
        return Err(Failure::Tool(
            "that changes nothing: the workout is so already".into(),
        ));
    }
    sent.note = before.with_note(&sent.note);
    sent.title.clone_from(&before.title);

    let mut said = json!({});
    if !before.id.is_empty() && before.lapsed.is_none() {
        said["builds_on"] = json!(format!(
            "your change {} was still waiting: this one does what it did and what you sent now, and takes its place, so they answer one change",
            before.id
        ));
    }
    if !dropped.is_empty() {
        said["dropped"] = json!(dropped);
    }
    // What the person is told before they save the same on the phone.
    if !kept.lines.is_empty() {
        said["from_now_on"] = json!(kept.lines);
    }
    if !finds_weight.is_empty() {
        said["finds_weight_first"] = json!(finds_weight);
    }
    if !notes.is_empty() {
        said["notes"] = json!(notes);
    }
    let of = |state: KeptState| -> Vec<Value> {
        kept.fields
            .iter()
            .filter(|f| f.state() == state)
            .map(|f| {
                let what = [f.exercise.as_str(), f.field.as_str()];
                let what: Vec<&str> = what.into_iter().filter(|w| !w.is_empty()).collect();
                let what = what.join(": ");
                if f.why.is_empty() {
                    json!(what)
                } else {
                    json!(format!("{what} ({})", f.why))
                }
            })
            .collect()
    };
    if !own && !kept.fields.is_empty() {
        said["just_today"] = json!([
            "all of it: this workout isn't one of their programme's (a friend's, or made up \
             today). To change what their own workouts do from now on, use set_program"
        ]);
    }
    for (name, state) in [
        ("kept", KeptState::Kept),
        ("just_today", KeptState::JustToday),
        ("carries_on", KeptState::CarriesOn),
    ] {
        if !own {
            continue;
        }
        let mut fields = of(state);
        fields.dedup();
        if !fields.is_empty() {
            said[name] = json!(fields);
        }
    }
    Ok(Made { sent, said })
}

/// Whether the caller has changes to this workout waiting already.
fn has_workout_change(ctx: &Ctx<'_>, account: &Account, workout_id: &str) -> bool {
    let from = format!("person:{}", ctx.caller);
    account.changes.iter().any(|c| {
        c.answer.is_none()
            && c.proposed.from == from
            && c.proposed
                .ops
                .iter()
                .any(|op| matches!(op, ChangeOp::Workout { workout_id: w, .. } if w == workout_id))
    })
}

fn said(e: impl std::fmt::Display) -> String {
    e.to_string()
}

/// One change made to the workout as the ones before it left it.
fn one_change(
    edits: &mut LiveEdits<'_>,
    workout_id: &str,
    asked: &Asked<'_>,
    keep: bool,
    notes: &mut Vec<String>,
) -> Result<(), String> {
    let own = asked.flag("keep")?;
    let mut ask = |edits: &mut LiveEdits<'_>, kind: Kind| {
        let edit = LiveEdit {
            keep: own,
            kind: Some(kind),
        };
        edits.edit(&edit, keep).map_err(said)
    };
    match asked.kind {
        "add" => {
            let before = asked.text("before")?.to_string();
            for exercise in asked.lifts()? {
                let measure = measure_in(edits.account(), workout_id, &exercise);
                let lift = asked.lift(&exercise, measure, false)?;
                ask(
                    edits,
                    Kind::Add(LiveAdd {
                        lift: Some(lift),
                        before: before.clone(),
                    }),
                )?;
            }
            Ok(())
        }
        "swap" => {
            let from = asked.named()?;
            let to = asked.text("with")?;
            if to.is_empty() {
                return Err("`swap` takes `with`: the lift that takes its place".into());
            }
            if !edits.set_options() {
                return Err("`swap` isn't available yet: add the new one and remove this".into());
            }
            let measure = measure_in(edits.account(), workout_id, to);
            let lift = asked.lift(to, measure, false)?;
            ask(
                edits,
                Kind::Swap(LiveSwap {
                    exercise: from,
                    lift: Some(lift),
                }),
            )
        }
        "adjust" => {
            let exercise = asked.named()?;
            let measure = measure_in(edits.account(), workout_id, &exercise);
            let mixed = edits
                .account()
                .workout(workout_id)
                .into_iter()
                .flat_map(|w| &w.proposed_sets)
                .any(|s| s.exercise == exercise && s.is_working() && s.measure != measure as i32);
            let mut lift = asked.lift(&exercise, measure, mixed)?;
            // Told its weight, a lift not yet tested has nothing to test: it
            // is its sets at that weight.
            let weighed = lift.all.as_ref().is_some_and(|all| all.weight.is_some());
            if weighed && lift.sets.is_none() && lift.each.is_empty() {
                lift.sets = edits
                    .sets_after_test(&exercise)
                    .filter(|_| edits.set_options());
            }
            let fewer = lift.sets.is_some() || !lift.each.is_empty();
            let was_cut = edits.cut_short(&exercise);
            ask(edits, Kind::Adjust(lift))?;
            if fewer && !was_cut && !own.unwrap_or(keep) && edits.cut_short(&exercise) {
                notes.push(format!(
                    "{exercise} has fewer sets than planned, which counts as stopping early: its \
                     weight stays the same next time however they go. Tell them if they would mind"
                ));
            }
            Ok(())
        }
        "remove" => ask(edits, Kind::Remove(asked.named()?)),
        "skip_warmups" => ask(edits, Kind::WarmupsOff(asked.named()?)),
        "order" => ask(
            edits,
            Kind::Order(LiftNames {
                exercises: asked.lifts()?,
            }),
        ),
        "ungroup" => ask(
            edits,
            Kind::Ungroup(LiftNames {
                exercises: asked.lifts()?,
            }),
        ),
        "group" => {
            let exercises = asked.lifts()?;
            let round = asked.int("rest_seconds")?;
            // No rest at all is none on the way to the next lift either.
            let between = asked
                .int("between_seconds")?
                .or(round.filter(|rest| *rest == 0));
            ask(
                edits,
                Kind::Group(LiveGroup {
                    exercises: exercises.clone(),
                    rest_seconds: round.unwrap_or(0),
                    between_seconds: between,
                }),
            )?;
            let none = round.filter(|rest| *rest == 0);
            edits.rest_in_group(&exercises, None, none).map_err(said)?;
            if own.unwrap_or(keep) && (between.is_some() || none.is_some()) {
                notes.push(
                    "the superset is kept, but not a rest of none after a round or the rest \
                     between its lifts: those are for today"
                        .into(),
                );
            }
            Ok(())
        }
        "set" => one_set(edits, workout_id, asked, (own, keep), notes, &mut ask),
        "rest" => rests(
            edits,
            workout_id,
            asked,
            own.unwrap_or(keep),
            notes,
            &mut ask,
        ),
        _ => {
            let m = as_done(edits.account(), workout_id, asked)?;
            edits.mutation(m).map_err(said)
        }
    }
}

/// What a lift counts, in this workout or on its own.
fn measure_in(account: &Account, workout_id: &str, exercise: &str) -> Measure {
    let planned = account
        .workout(workout_id)
        .and_then(|w| w.decision(exercise))
        .map(|d| d.measure());
    planned.unwrap_or_else(|| {
        account
            .program
            .exercise(exercise)
            .map_or(Measure::Unspecified, |e| e.measure.to_proto())
    })
}

/// One set still to do: what it is asked to be, then whether it is skipped,
/// taken out or put back.
fn one_set(
    edits: &mut LiveEdits<'_>,
    workout_id: &str,
    asked: &Asked<'_>,
    (own_keep, keep): (Option<bool>, bool),
    notes: &mut Vec<String>,
    ask: &mut impl FnMut(&mut LiveEdits<'_>, Kind) -> Result<(), String>,
) -> Result<(), String> {
    let name = asked.named()?;
    let record = workout(edits.account(), workout_id)?;
    let id = set_named(record, &name).map_err(said)?;
    let now = record
        .proposed_sets
        .iter()
        .find(|s| s.id == id)
        .map(|s| (s.exercise.clone(), s.measure()));
    let (exercise, now) = now.unwrap_or_default();
    let measure = measure_in(edits.account(), workout_id, &exercise);
    let set = asked.set(measure, now)?;
    let own = SetPlan {
        proposed_set_id: id.clone(),
        tempo: asked
            .has("tempo")
            .then(|| asked.text("tempo").map(str::to_string))
            .transpose()?,
        skipped: asked.flag("skipped")?,
        cancelled: asked.flag("cancel")?,
        ..Default::default()
    };
    let nothing = SetPlan {
        proposed_set_id: id.clone(),
        ..Default::default()
    };
    if set == SetAsk::default() && own == nothing {
        return Err(
            "`set` changes nothing: give what changes (weight_lb, reps, seconds, rest_seconds, amrap, skipped, cancel and so on)"
                .into(),
        );
    }
    if own != nothing && own_keep.unwrap_or(keep) {
        let why = "a set skipped, taken out or put back is just for today: `adjust` its lift's \
                   `sets` to change how many it has from now on";
        if own_keep == Some(true) {
            return Err(why.into());
        }
        notes.push(format!("{name}: {why}"));
    }
    let own = |edits: &mut LiveEdits<'_>| {
        if own == nothing {
            return Ok(());
        }
        plan_sets(edits, workout_id, vec![own.clone()])
    };
    // Put back first: a set taken out has nothing to change.
    let back = asked.flag("cancel")? == Some(false);
    if back {
        own(edits)?;
    }
    if set != SetAsk::default() {
        ask(
            edits,
            Kind::Set(SetAskOne {
                proposed_set_id: id,
                ask: Some(set),
            }),
        )?;
    }
    if back {
        Ok(())
    } else {
        own(edits)
    }
}

fn plan_sets(
    edits: &mut LiveEdits<'_>,
    workout_id: &str,
    sets: Vec<SetPlan>,
) -> Result<(), String> {
    edits
        .mutation(M::PlanSets(PlanSetsRequest {
            workout_id: workout_id.to_string(),
            sets,
            lifts: Vec::new(),
        }))
        .map_err(said)
}

/// The rest after every set still to do of a lift, or of them all: sets on
/// an interval have none, so "all" leaves those alone.
fn rests(
    edits: &mut LiveEdits<'_>,
    workout_id: &str,
    asked: &Asked<'_>,
    keep: bool,
    notes: &mut Vec<String>,
    ask: &mut impl FnMut(&mut LiveEdits<'_>, Kind) -> Result<(), String>,
) -> Result<(), String> {
    let which = asked.named()?;
    let rest = asked
        .int("rest_seconds")?
        .ok_or("`rest` needs `rest_seconds`")?;
    let lifts = edits.lifts();
    let all = which == "all";
    if !all && !lifts.contains(&which) {
        return Err(format!(
            "`{which}` isn't in this workout (it has {})",
            lifts.join(", ")
        ));
    }
    let record = workout(edits.account(), workout_id)?;
    let on_interval: Vec<String> = lifts
        .iter()
        .filter(|l| {
            let mut sets = record.proposed_sets.iter();
            sets.any(|s| s.exercise == **l && !s.cancelled && s.every_seconds > 0)
        })
        .cloned()
        .collect();
    let of = |l: &String| {
        if all {
            !on_interval.contains(l)
        } else {
            *l == which
        }
    };
    let to_do = |record: &schlift_core::history::WorkoutRecord| -> Vec<SetPlan> {
        let done = done_set_ids(&record.completed_sets);
        let sets = record.proposed_sets.iter();
        sets.filter(|s| of(&s.exercise) && !s.cancelled && !done.contains(&s.id))
            .map(|s| SetPlan {
                proposed_set_id: s.id.clone(),
                rest_seconds: Some(rest).filter(|r| *r != s.rest_seconds),
                every_seconds: (s.every_seconds > 0).then_some(0),
                ..Default::default()
            })
            .collect()
    };
    let mut sets = to_do(record);
    if sets.is_empty() {
        return Err("no sets left to do there".into());
    }
    if all && !on_interval.is_empty() {
        notes.push(format!(
            "the rest of {} is left alone: its sets start on an interval (every_seconds)",
            on_interval.join(", ")
        ));
    }
    if keep {
        for exercise in lifts.iter().filter(|l| of(l)) {
            let lift = schlift_core::pb::LiftAsk {
                exercise: exercise.clone(),
                all: Some(SetAsk {
                    rest_seconds: Some(rest),
                    ..Default::default()
                }),
                ..Default::default()
            };
            ask(edits, Kind::Adjust(lift))?;
        }
        sets = to_do(workout(edits.account(), workout_id)?);
    }
    // Warmups, and a lift's drops, with them.
    sets.retain(|s| s.rest_seconds.is_some() || s.every_seconds.is_some());
    if sets.is_empty() {
        return Ok(());
    }
    plan_sets(edits, workout_id, sets)
}

fn workout<'a>(
    account: &'a Account,
    workout_id: &str,
) -> Result<&'a schlift_core::history::WorkoutRecord, String> {
    account
        .workout(workout_id)
        .ok_or_else(|| format!("no workout {workout_id:?}: get_history gives their ids"))
}

/// A done set by its done id, its planned one's or its name.
fn done_set(
    record: &schlift_core::history::WorkoutRecord,
    name: &str,
) -> Result<schlift_core::pb::CompletedSet, String> {
    let done = |f: &dyn Fn(&schlift_core::pb::CompletedSet) -> bool| {
        let mut all = record.completed_sets.iter();
        all.find(|c| c.ended_at_ms > 0 && f(c)).cloned()
    };
    if let Some(c) = done(&|c| c.id == name) {
        return Ok(c);
    }
    let id = set_named(record, name)
        .map_err(|_| format!("no done set `{name}` in this workout (get_history's done_id)"))?;
    done(&|c| c.proposed_set_id == id).ok_or_else(|| format!("`{name}` isn't done yet"))
}

fn fixed(account: &Account, workout_id: &str, asked: &Asked<'_>) -> Result<M, String> {
    let record = workout(account, workout_id)?;
    let done = done_set(record, &asked.named()?)?;
    let set = record
        .proposed_sets
        .iter()
        .find(|s| s.id == done.proposed_set_id);
    let reps = asked.count(set.map_or(Measure::Unspecified, |s| s.measure()))?;
    let weight = asked.number("weight_lb")?;
    if reps.is_none() && weight.is_none() {
        return Err("`fix_set` changes nothing: give the reps, seconds or weight_lb done".into());
    }
    Ok(M::EditCompletedSet(EditCompletedSetRequest {
        workout_id: workout_id.to_string(),
        completed_set_id: done.id,
        actual_reps: reps.map_or(done.actual_reps, |r| r.clamp(0, 1000)),
        actual_weight: weight.map_or(done.actual_weight, |w| w.max(0.0) as f32),
    }))
}

/// What happened, rather than what is to do: a set started, logged,
/// corrected or answered, a note, the rest running, the end. Never kept.
fn as_done(account: &Account, id: &str, asked: &Asked<'_>) -> Result<M, String> {
    let record = workout(account, id)?;
    let workout_id = id.to_string();
    let done_ids = done_set_ids(&record.completed_sets);
    // A set still to do.
    let to_do = |name: &str| {
        let set = set_named(record, name).map_err(said)?;
        let found = record.proposed_sets.iter().find(|s| s.id == set);
        let found = found.filter(|s| !s.cancelled);
        found
            .cloned()
            .ok_or_else(|| format!("`{name}` is taken out of this workout"))
    };
    Ok(match asked.kind {
        "rest_now" => {
            let rest = asked.int("rest_now")?.unwrap_or_default();
            let last = record
                .completed_sets
                .iter()
                .filter(|d| d.ended_at_ms > 0)
                .max_by_key(|d| d.ended_at_ms)
                .ok_or("no set is done yet, so no rest is running")?;
            M::PlanSets(PlanSetsRequest {
                workout_id,
                sets: vec![SetPlan {
                    proposed_set_id: last.proposed_set_id.clone(),
                    rest_seconds: Some(rest),
                    ..Default::default()
                }],
                lifts: Vec::new(),
            })
        }
        "log_set" => {
            let name = asked.named()?;
            let set = to_do(&name)?;
            if done_ids.contains(&set.id) {
                return Err(format!("`{name}` is done already: fix_set corrects it"));
            }
            let reps = asked.count(set.measure())?;
            M::CompleteSet(CompleteSetRequest {
                workout_id,
                actual_reps: reps.map_or(set.target_reps, |r| r.clamp(0, 1000)),
                proposed_set_id: set.id,
                actual_weight: asked
                    .number("weight_lb")?
                    .map_or(set.target_weight, |w| w.max(0.0) as f32),
                completed_at_ms: 0,
            })
        }
        "fix_set" => fixed(account, id, asked)?,
        "undo_set" => M::DeleteCompletedSet(DeleteCompletedSetRequest {
            workout_id,
            completed_set_id: done_set(record, &asked.named()?)?.id,
        }),
        "start_set" => M::StartSet(StartSetRequest {
            workout_id,
            proposed_set_id: to_do(&asked.named()?)?.id,
            started_at_ms: 0,
        }),
        "note" => {
            let text = asked.text("note")?.to_string();
            let note_id = asked.text("note_id")?.to_string();
            if text.is_empty() && note_id.is_empty() {
                return Err("`note` is the note's text; empty, with note_id, takes it out".into());
            }
            if !note_id.is_empty() && !record.workout.notes.iter().any(|n| n.id == note_id) {
                return Err(format!(
                    "no note {note_id:?}: get_history's notes give their ids"
                ));
            }
            let set_id = match asked.text("note_set")? {
                "" => String::new(),
                name => set_named(record, name).map_err(said)?,
            };
            M::WriteNote(WriteWorkoutNoteRequest {
                workout_id,
                note_id,
                text,
                set_id,
                draft: false,
            })
        }
        "end" => {
            if asked.flag("end")? != Some(true) {
                return Err("`end` is true to end the workout".into());
            }
            M::EndWorkout(EndWorkoutRequest {
                workout_id,
                ended_at_ms: 0,
                rating: asked.int("rating")?.map(|r| r.clamp(0, 4)),
            })
        }
        "answer" => return answer(record, workout_id, asked),
        kind => return Err(format!("`{kind}` goes alone")),
    })
}

fn answer(
    record: &schlift_core::history::WorkoutRecord,
    workout_id: String,
    asked: &Asked<'_>,
) -> Result<M, String> {
    let name = asked.named()?;
    if asked.has("went") {
        let answer = match asked.text("went")? {
            "easy" => LiftAnswer::Easy,
            "perfect" => LiftAnswer::Perfect,
            "hard" => LiftAnswer::Hard,
            _ => return Err("`went` is \"easy\", \"perfect\" or \"hard\"".into()),
        } as i32;
        if !lift_asks(record, &name) {
            return Err(format!(
                "{name} isn't asking how it went: it does once its sets are all done with every rep hit, if its plan has `answers`"
            ));
        }
        return Ok(M::AnswerLift(AnswerLiftRequest {
            workout_id,
            exercise: name,
            answer,
        }));
    }
    let set = set_named(record, &name).map_err(said)?;
    let reps_left = match asked.text("reps_left")? {
        "0-1" => RepsLeft::ZeroToOne,
        "2-4" => RepsLeft::TwoToFour,
        "5+" => RepsLeft::FivePlus,
        "perfect" => RepsLeft::JustRight,
        _ => {
            return Err(
                "`answer` needs `reps_left`: \"0-1\", \"2-4\", \"5+\" or \"perfect\"".into(),
            )
        }
    } as i32;
    let mut rungs = record.proposed_sets.iter().filter(|s| s.calibration);
    if !rungs.any(|s| s.id == set) {
        return Err(
            "only a ramp's set is answered with reps_left (get_history's kind `ramp`): a lift takes its key and `went`".into(),
        );
    }
    Ok(M::AnswerRung(AnswerRungRequest {
        workout_id,
        proposed_set_id: set,
        reps_left,
        jump_lb: asked.number("jump_lb")?.unwrap_or(0.0).max(0.0) as f32,
    }))
}

/// The name of a set, for get_history.
pub(super) fn set_name(record: &schlift_core::history::WorkoutRecord, id: &str) -> Option<String> {
    name_of_set(record, id)
}
