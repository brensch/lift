//! What an assistant can do over MCP: read the guide, the program, the
//! person's history and where each lift stands; check and run a draft
//! program; send changes. Reads fold the account as the website does (the
//! core's `View`); a write is sent to wait for a yes on the phone of the
//! person whose account it is (`people::propose`), their own assistant's too.

use serde_json::{json, Value};

use super::people::{self, User};
use super::Mcp;
use crate::db::MAX_FEEDBACK_CHARS;
use schlift_core::account::Account;
use schlift_core::api::{Call, LiveEdits, View};
use schlift_core::events::{ChangeOp, OverrideSet};
use schlift_core::history::done_set_ids;
use schlift_core::muscles::MuscleGroups;
use schlift_core::pb::{
    AnswerLiftRequest, AnswerRungRequest, ApplyLibraryPlanRequest, ChangeState, CompleteSetRequest,
    DeleteCompletedSetRequest, EditCompletedSetRequest, EndWorkoutRequest, ExerciseDecision,
    GetProgramVersionRequest, LiftAnswer, PlanReasonKind, PlanSetsRequest, RepsLeft, SetPlan,
    SetRole, SetStyle, SimulateProgramRequest, SimulatedEffort, StartSetRequest,
    ValidateProgramRequest, WorkoutMutation, WriteWorkoutNoteRequest,
};
use schlift_core::plan::Planner;
use schlift_core::program::{edit, Context, Program, ProgramRef, GUIDE};
use schlift_core::weight_units::{kg_to_pounds, pounds_to_kg};
use schlift_core::workout::lift_asks;

mod asks;
mod drafts;
mod edit_workout;
mod guide;
mod listing;
mod marks;
mod muscles;
mod reads;
mod simulate;
mod waiting;

use drafts::Drafted;
pub use drafts::Drafts;
use drafts::{base_of, source};
use edit_workout::edit_workout;
use guide::{full_guide, guide_section};
pub use guide::{instructions, ERROR_FEEDBACK, THEN_FEEDBACK};
pub use listing::list;
use listing::{tools, WRITES};
pub use marks::theirs;
use marks::{answered, last_field, lift_name, mark_words, unmark};
use reads::{
    changes, exercises, library, profile, program_part, progress, scheme, sets_done, unsorted,
};
use reads::{history, percent, plan, problems, shown};
pub use schlift_core::api::does;
use simulate::simulate;
use waiting::{still_waiting, weigh, Before};

pub enum Failure {
    Unknown,
    /// Shown to the assistant as the tool's error.
    Tool(String),
    Server(String),
}

impl<E: std::fmt::Display> From<E> for Failure {
    fn from(error: E) -> Self {
        Failure::Server(error.to_string())
    }
}

/// The tools about the tools themselves, for no one's account: `user` is
/// refused on them.
const NOBODYS: &[&str] = &["read_guide", "send_feedback"];

/// The most lifts set_program starts at a weight: a change does 20 things.
const MAX_STARTING_WEIGHTS: usize = 15;

/// Told to the assistant when a programme change leaves the workouts to
/// come as they are. `phase`: the one running whose settings are why.
pub fn changes_nothing(phase: &str) -> String {
    let mut out = String::from(
        "as it stands, their workouts to come are planned exactly as before: your person would see no difference. ",
    );
    if phase.is_empty() {
        out += "Tell them, or check that the edits are where you meant them (get_program with part exercises[<key>] says where each of a lift's settings comes from).";
    } else {
        out += &format!(
            "They are in the phase {phase:?}, and a phase's settings win over a lift's own: these come into effect only once it ends. To change what they do now, edit that phase (phases[<id>].settings, or phases[<id>].lifts.<key> for one lift); get_program with part exercises[<key>] says where each setting comes from."
        );
    }
    out
}

fn int(arguments: &Value, name: &str, default: i64, lo: i64, hi: i64) -> i32 {
    arguments
        .get(name)
        .and_then(Value::as_i64)
        .unwrap_or(default)
        .clamp(lo, hi) as i32
}

/// A day as `2026-11-22` (UTC).
/// A unix ms time's UTC date.
fn date(at_ms: i64) -> String {
    // Days to civil date (Howard Hinnant's algorithm).
    let z = at_ms.div_euclid(86_400_000) + 719_468;
    let era = z.div_euclid(146_097);
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let day = doy - (153 * mp + 2) / 5 + 1;
    let month = if mp < 10 { mp + 3 } else { mp - 9 };
    let year = yoe + era * 400 + i64::from(month <= 2);
    format!("{year:04}-{month:02}-{day:02}")
}

fn round(x: f32) -> f64 {
    (f64::from(x) * 10.0).round() / 10.0
}

/// Who is calling, and when: what every tool reads but never takes an
/// account from (that is the `user` resolved for the call).
struct Ctx<'a> {
    pub mcp: &'a Mcp,
    /// The assistant's person: whose drafts, who sends a change.
    pub caller: &'a str,
    pub client: &'a str,
    pub now: i64,
}

/// Whether there is a tool of this name.
pub fn named(name: &str) -> bool {
    tools(true, true).iter().any(|t| t["name"] == name)
}

pub async fn call(
    mcp: &Mcp,
    caller: &str,
    client_name: &str,
    name: &str,
    arguments: &Value,
) -> Result<Value, Failure> {
    if let Some(renamed) = people::retired(name) {
        return Err(Failure::Tool(renamed.into()));
    }
    // The argument the reading tools took before `user`: never ignored,
    // or the answer would be your own person's.
    if arguments.get("person").is_some() {
        return Err(Failure::Tool(
            "person is renamed: use user (\"me\", or a friend's id or username)".into(),
        ));
    }
    mcp.calls.take(caller).map_err(|wait| {
        Failure::Tool(format!(
            "Too many calls in a short time: wait {} seconds, then carry on",
            wait.as_secs() + 1
        ))
    })?;
    let ctx = Ctx {
        mcp,
        caller,
        client: client_name,
        now: crate::time::now_ms(),
    };
    if NOBODYS.contains(&name) {
        if arguments.get("user").is_some_and(|u| !u.is_null()) {
            return Err(Failure::Tool(format!(
                "{name} is about these tools, not anyone's account: send it without user"
            )));
        }
        return about_the_tools(&ctx, name, arguments).await;
    }
    if !named(name) {
        return Err(Failure::Unknown);
    }
    // Whose account: checked on every call, so a friend who removes
    // the person in is refused from the next one.
    let user = people::resolve(
        &mcp.db,
        caller,
        arguments.get("user"),
        WRITES.contains(&name),
    )
    .await?;
    let answer = run(&ctx, &user, name, arguments).await?;
    Ok(answered(&user, answer))
}

/// read_guide and send_feedback: for no one's account.
async fn about_the_tools(ctx: &Ctx<'_>, name: &str, arguments: &Value) -> Result<Value, Failure> {
    if name == "read_guide" {
        let guide = full_guide(ctx.mcp.set_options, ctx.mcp.small_for(ctx.caller).await);
        let text = match arguments.get("section").and_then(Value::as_str) {
            Some(section) if !section.trim().is_empty() => guide_section(guide, section),
            _ => guide.to_string(),
        };
        return Ok(json!({ "content": [{ "type": "text", "text": text }] }));
    }
    let feedback = arguments
        .get("text")
        .and_then(Value::as_str)
        .unwrap_or_default()
        .trim();
    let length = feedback.chars().count();
    if length == 0 || length > MAX_FEEDBACK_CHARS {
        return Err(Failure::Tool(format!(
            "text is 1 to {MAX_FEEDBACK_CHARS} characters; this is {length}"
        )));
    }
    let tool: String = arguments
        .get("tool")
        .and_then(Value::as_str)
        .unwrap_or_default()
        .trim()
        .chars()
        .take(40)
        .collect();
    let trouble = arguments["trouble"].as_bool().unwrap_or_default();
    ctx.mcp
        .db
        .record_assistant_feedback(ctx.caller, ctx.client, &tool, feedback, trouble)
        .await?;
    let thanks = json!({ "thanks": "Noted. It goes to the people who make these tools." });
    Ok(json!({
        "content": [{ "type": "text", "text": thanks.to_string() }],
        "structuredContent": thanks,
    }))
}

/// A tool on `user`'s account, which every handler reads and writes: never
/// the caller's, unless `user` is them.
async fn run(ctx: &Ctx<'_>, user: &User, name: &str, arguments: &Value) -> Result<Value, Failure> {
    let (mcp, now) = (ctx.mcp, ctx.now);
    let mark = !user.me;
    match name {
        "get_program" => {
            let id = arguments
                .get("id")
                .and_then(Value::as_str)
                .map(str::trim)
                .filter(|s| !s.is_empty())
                .map(str::to_string);
            let part = arguments
                .get("part")
                .and_then(Value::as_str)
                .map(str::trim)
                .filter(|s| !s.is_empty())
                .map(str::to_string);
            if let Some(id) = id {
                let got = mcp
                    .db
                    .read_account(&user.id, move |a| {
                        View::new(a, now).get_program_version(GetProgramVersionRequest { id })
                    })
                    .await?
                    .map_err(|_| {
                        Failure::Tool(
                            "No earlier program has that id (get_program's `earlier`)".into(),
                        )
                    })?;
                let s = got.summary.unwrap_or_default();
                let parsed = Program::parse(&got.program_json);
                let mut out = json!({
                    "id": s.id,
                    "name": theirs(&s.name, mark),
                    "author": s.author,
                    "note": theirs(&s.note, mark),
                    "set_on": date(s.set_at_ms),
                });
                match (&parsed, part) {
                    (Ok(p), Some(path)) => {
                        let mut value = edit::part(p, &path).map_err(Failure::Tool)?;
                        if mark {
                            mark_words(&mut value, Some(last_field(&path)));
                        }
                        out["part"] = json!(path);
                        out["value"] = value;
                    }
                    (Ok(p), None) => {
                        let (mut program, note) = shown(p);
                        if mark {
                            mark_words(&mut program, None);
                        }
                        out["exercises_note"] = note;
                        out["program"] = program;
                    }
                    (Err(_), _) => {
                        let mut program =
                            serde_json::from_str(&got.program_json).unwrap_or(Value::Null);
                        if mark {
                            mark_words(&mut program, None);
                        }
                        out["program"] = program;
                    }
                }
                return Ok(out);
            }
            if let Some(path) = part {
                let field = last_field(&path).to_string();
                let mut part = mcp
                    .db
                    .read_account(&user.id, move |a| program_part(a, &path, now))
                    .await?
                    .map_err(Failure::Tool)?;
                if mark {
                    mark_words(&mut part["value"], Some(&field));
                }
                return Ok(part);
            }
            let (got, (mut program, note)) = mcp
                .db
                .read_account(&user.id, move |a| {
                    (View::new(a, now).get_program(), shown(&a.program))
                })
                .await?;
            if mark {
                mark_words(&mut program, None);
            }
            let summary = |s: &schlift_core::pb::ProgramSummary| json!({ "id": s.id, "name": theirs(&s.name, mark), "author": s.author, "note": theirs(&s.note, mark), "set_on": if s.set_at_ms > 0 { date(s.set_at_ms) } else { String::new() } });
            Ok(json!({
                "current": got.summary.as_ref().map(summary),
                "earlier": got.history.iter().map(summary).collect::<Vec<_>>(),
                "exercises_note": note,
                "program": program,
            }))
        }
        "get_profile" => {
            let sent_by = format!("person:{}", ctx.caller);
            let me = user.me;
            // One change alone: what became of it.
            if let Some(id) = arguments["change"].as_str().map(str::to_string) {
                let all = mcp
                    .db
                    .read_account(&user.id, move |a| changes(a, now, me, &sent_by))
                    .await?;
                let mut all = all.as_array().into_iter().flatten();
                let found = all.find(|c| c["id"] == *id).cloned();
                return found
                    .map(|change| json!({ "change": change }))
                    .ok_or_else(|| {
                        Failure::Tool(format!(
                            "no change {id:?} of yours is kept (the last 20 answered are)"
                        ))
                    });
            }
            let mut out = mcp
                .db
                .read_account(&user.id, move |a| {
                    let mut out = profile(a, now, !me);
                    out["changes"] = changes(a, now, me, &sent_by);
                    out
                })
                .await?;
            if user.me {
                out["people"] = json!(people::people(&mcp.db, ctx.caller).await?);
            }
            Ok(out)
        }
        "get_history" => {
            let exercise = arguments
                .get("exercise")
                .and_then(Value::as_str)
                .map(str::to_string);
            let since = arguments
                .get("since_days")
                .and_then(Value::as_i64)
                .map(|d| now - d.clamp(1, 3650) * 86_400_000);
            let limit = int(arguments, "limit", 20, 1, 200) as usize;
            let history = mcp
                .db
                .read_account(&user.id, move |a| {
                    history(a, exercise.as_deref(), since, limit, now, mark)
                })
                .await?;
            Ok(history)
        }
        "simulate_program" => simulate(ctx, user, arguments).await,
        "set_program" => set_program(ctx, user, arguments).await,
        "edit_workout" => edit_workout(ctx, user, arguments).await,
        "get_progress" => {
            let exercise = arguments
                .get("exercise")
                .and_then(Value::as_str)
                .map(str::to_string);
            let since = arguments
                .get("since_days")
                .and_then(Value::as_i64)
                .map(|d| now - d.clamp(1, 3650) * 86_400_000)
                .unwrap_or(0);
            let progress = mcp
                .db
                .read_account(&user.id, move |a| {
                    progress(a, now, exercise.as_deref(), since)
                })
                .await?;
            Ok(progress)
        }
        "list_exercises" => {
            let args = arguments.clone();
            let found = mcp
                .db
                .read_account(&user.id, move |a| {
                    if a.program.small() {
                        muscles::exercises(a, now, &args, mark)
                    } else {
                        Ok(exercises(&a.program, &args, mark))
                    }
                })
                .await?;
            found.map_err(Failure::Tool)
        }
        "get_muscles" => {
            let everything = arguments["all"].as_bool().unwrap_or_default();
            let group = arguments.get("group").and_then(Value::as_str);
            let group = group.map(str::trim).filter(|g| !g.is_empty());
            let group = group.map(str::to_string);
            let weeks_ago = int(arguments, "weeks_ago", 0, 0, 104);
            let found = mcp
                .db
                .read_account(&user.id, move |a| {
                    let of = muscles::Asked {
                        group,
                        everything,
                        weeks_ago,
                    };
                    muscles::standing(a, now, &of, mark)
                })
                .await?;
            found.map_err(Failure::Tool)
        }
        "list_library" => Ok(library()),
        "list_unsorted_lifts" => {
            let found = mcp
                .db
                .read_account(&user.id, move |a| unsorted(a, mark))
                .await?;
            Ok(found)
        }
        "start_phase" => {
            let phase_id = arguments
                .get("phase")
                .and_then(Value::as_str)
                .unwrap_or_default()
                .to_string();
            let deload = arguments
                .get("deload")
                .and_then(Value::as_bool)
                .unwrap_or(false);
            let op = ChangeOp::StartPhase {
                phase_id,
                deload,
                utc_offset_seconds: None,
            };
            make(ctx, user, op).await
        }
        "discard_workout" => {
            let id = arguments
                .get("workout")
                .and_then(Value::as_str)
                .map(str::trim)
                .filter(|w| !w.is_empty())
                .ok_or_else(|| {
                    Failure::Tool("workout is a finished workout's id, from get_history".into())
                })?
                .to_string();
            let ended = mcp
                .db
                .read_account(&user.id, {
                    let id = id.clone();
                    move |a| a.workout(&id).map(|w| w.workout.ended_at_ms > 0)
                })
                .await?;
            match ended {
                None => Err(Failure::Tool(format!(
                    "no workout {id:?}: get_history gives their ids"
                ))),
                Some(false) => Err(Failure::Tool(
                    "that one is under way: edit_workout's discard throws it away".into(),
                )),
                Some(true) => make(ctx, user, ChangeOp::Discard { workout_id: id }).await,
            }
        }
        "record_body_weight" => {
            let lb = arguments
                .get("weight_lb")
                .and_then(Value::as_f64)
                .ok_or_else(|| Failure::Tool("weight_lb is their weight in pounds".into()))?;
            let op = ChangeOp::BodyWeight {
                weight_kg: pounds_to_kg(lb as f32),
                measured_at_ms: now,
            };
            make(ctx, user, op).await
        }
        "set_weight" => {
            let lift = arguments
                .get("lift")
                .and_then(Value::as_str)
                .map(str::trim)
                .filter(|l| !l.is_empty())
                .ok_or_else(|| Failure::Tool("lift is an exercise's key".into()))?
                .to_string();
            let clear = arguments.get("clear").and_then(Value::as_bool) == Some(true);
            let (weight, reps, sets) = if clear {
                (0.0, 0, None)
            } else {
                let weight = arguments
                    .get("weight_lb")
                    .and_then(Value::as_f64)
                    .ok_or_else(|| Failure::Tool("weight_lb is required, or clear".into()))?;
                let reps = arguments
                    .get("reps")
                    .and_then(Value::as_i64)
                    .filter(|r| (1..=100).contains(r))
                    .ok_or_else(|| Failure::Tool("reps is 1 to 100, or clear".into()))?;
                let sets = match arguments.get("sets").and_then(Value::as_i64) {
                    Some(n) if (1..=20).contains(&n) => Some(n as i32),
                    Some(_) => return Err(Failure::Tool("sets is 1 to 20".into())),
                    None => None,
                };
                (weight as f32, reps as i32, sets)
            };
            let op = ChangeOp::SetWeight(OverrideSet {
                exercise: lift.clone(),
                weight,
                reps,
                sets,
                clear_sets: false,
            });
            make(ctx, user, op).await.map_err(|e| match e {
                Failure::Tool(why) => Failure::Tool(format!("{lift}: {why}")),
                e => e,
            })
        }
        "sort_lift" => {
            let get = |k: &str| {
                arguments
                    .get(k)
                    .and_then(Value::as_str)
                    .map(str::trim)
                    .unwrap_or_default()
                    .to_string()
            };
            let (exercise, into) = (get("exercise"), get("into"));
            let says = arguments.get("trains").or_else(|| arguments.get("weights"));
            let says = says.is_some_and(|w| !w.is_null());
            let wrong = mcp
                .db
                .read_account(&user.id, {
                    let (exercise, into) = (exercise.clone(), into.clone());
                    move |a| {
                        let meant = |key: &str| {
                            let meant = schlift_core::program::search::exercise_meant(&a.program, key);
                            meant.unwrap_or_else(|| "list_exercises finds it by name".into())
                        };
                        let lift = a.program.exercise(&exercise);
                        // One of their own can still turn out to be another.
                        let waits = |e: &schlift_core::program::ExerciseDef| {
                            e.unsorted || !e.builtin && !into.is_empty() && a.program.small()
                        };
                        let Some(lift) = lift.filter(|e| waits(e)) else {
                            return Some(format!(
                                "{exercise:?} is not a lift waiting to be sorted (list_unsorted_lifts)"
                            ));
                        };
                        if !into.is_empty() {
                            let known = a.program.knows(&into);
                            return (!known)
                                .then(|| format!("no exercise has the key {into:?}: {}", meant(&into)));
                        }
                        (a.program.small() && lift.trains.is_empty() && !says).then(|| {
                            format!(
                                "nothing in the name of {exercise:?} says what it works: give `trains`, or `into` if it is one there is already"
                            )
                        })
                    }
                })
                .await?;
            if let Some(wrong) = wrong {
                return Err(Failure::Tool(wrong));
            }
            let weights = arguments
                .get("trains")
                .or_else(|| arguments.get("weights"))
                .filter(|w| into.is_empty() && w.is_object())
                .map(|w| serde_json::from_value(w.clone()))
                .transpose()
                .map_err(|e| Failure::Tool(format!("weights: {e}")))?
                .unwrap_or_default();
            let equipment = if into.is_empty() {
                get("equipment")
            } else {
                String::new()
            };
            let op = ChangeOp::SortLift {
                exercise,
                into,
                weights,
                equipment,
            };
            make(ctx, user, op).await
        }
        _ => Err(Failure::Unknown),
    }
}

/// A write: sent to wait for a yes, from whoever's account it is.
/// Untitled: the app names it by what it does, in the person's words.
async fn make(ctx: &Ctx<'_>, user: &User, op: ChangeOp) -> Result<Value, Failure> {
    let sent = people::Sent {
        ops: vec![op],
        ..Default::default()
    };
    people::propose(ctx.mcp, ctx.caller, ctx.client, user, sent).await
}

/// set_program: the draft sent to be `user`'s programme.
async fn set_program(ctx: &Ctx<'_>, user: &User, arguments: &Value) -> Result<Value, Failure> {
    let account = ctx.mcp.db.read_account(&user.id, Clone::clone).await?;
    let replaces = arguments["replaces"].as_str().unwrap_or_default().trim();
    if !replaces.is_empty() {
        still_waiting(ctx, &account, replaces)?;
        // Nothing in its place: only taken back, whatever kind it is.
        let says = [
            "edits",
            "draft",
            "program",
            "plan",
            "from_user",
            "starting_weights",
        ];
        let nothing = |v: &Value| match v {
            Value::Null => true,
            Value::Array(list) => list.is_empty(),
            Value::String(text) => text.trim().is_empty(),
            _ => false,
        };
        if says.iter().all(|k| nothing(&arguments[*k])) {
            return people::withdraw(ctx.mcp, ctx.caller, user, replaces).await;
        }
    }
    let drafted = source(ctx, user, &account, arguments, true).await?;
    if drafted.doc.is_empty() {
        return Err(Failure::Tool(
            "send a source (draft, program, plan or from_user) or edits to set".into(),
        ));
    }
    // What waits is taken back only by name: the sender may not know of it
    // (another conversation of theirs made it).
    let going = drafts::goes_on_from(ctx, user, &account, &drafted);
    if drafted.anew && replaces != drafted.replacing {
        return Err(Failure::Tool(
            serde_json::to_string_pretty(&json!({
                "sent": false,
                "problem": "a programme change from here is still waiting for their yes, and this draft starts again without it. Send `edits` alone to go on from it (the two become one), or this draft with `replaces`: its id to put this in its place; set_program with `replaces` alone only takes it back. If you didn't make it, ask your person first",
                "waiting": going,
            }))
            .unwrap_or_default(),
        ));
    }
    let note = arguments
        .get("note")
        .and_then(Value::as_str)
        .unwrap_or_default()
        .to_string();
    let checked = View::new(&account, ctx.now).validate_program(ValidateProgramRequest {
        program_json: drafted.doc.clone(),
    })?;
    let effects = muscles::effects(&account, ctx.now, &drafted, !user.me);
    if checked.problems.iter().any(|p| p.error) {
        return Err(Failure::Tool(
            serde_json::to_string_pretty(&json!({
                "sent": false,
                "applied": drafted.applied,
                "problems": problems(&checked.problems),
            }))
            .unwrap_or_default(),
        ));
    }
    let (Some(program), _) =
        schlift_core::program::validate_for(&drafted.doc, account.program.small())
    else {
        return Err(Failure::Tool("the program doesn't read".into()));
    };
    // A programme of another name is a new one, called by it; the same
    // programme changed is named by the app from what it does.
    let title = if program.name == account.program.name {
        String::new()
    } else {
        program.name.clone()
    };
    let weights = starting_weights(arguments)?;
    // What else the change waiting does goes on with it.
    let before = Before::of(ctx, &account);
    let program = ProgramRef::new(program);
    let (workout, dropped) = carried(ctx, &account, &before, &program);
    let mut ops = vec![ChangeOp::SetProgram {
        program,
        edits: drafted.edits.unwrap_or_default(),
        note: String::new(),
    }];
    let weights = before.with_weights(weights);
    ops.extend(weights.into_iter().map(ChangeOp::SetWeight));
    ops.extend(workout);
    // It leaves things as they are: what waited is taken back, and nothing
    // is put in its place.
    let same = matches!(&ops[..], [ChangeOp::SetProgram { program, .. }] if *program == account.program)
        && drafted
            .groups
            .as_ref()
            .is_none_or(|g| *g == account.muscle_groups);
    if same && !drafted.replacing.is_empty() {
        return people::withdraw(ctx.mcp, ctx.caller, user, &drafted.replacing).await;
    }
    let sent = people::Sent {
        ops,
        note: if drafted.anew {
            note
        } else {
            before.with_note(&note)
        },
        title,
        replacing: drafted.replacing.clone(),
        ..Default::default()
    };
    let carries = before.workout.is_some() || !before.weights.is_empty();
    let mut out = people::propose(ctx.mcp, ctx.caller, ctx.client, user, sent).await?;
    if before.lapsed.is_some() || !dropped.is_empty() {
        let lapsed = before.lapsed.iter().map(|why| json!(why));
        let dropped: Vec<Value> = lapsed
            .chain(dropped.iter().map(|d| theirs(d, !user.me)))
            .collect();
        out["dropped"] = json!(dropped);
    }
    if let Some(source) = drafted.note {
        out["source"] = json!(source);
    }
    muscles::said_with(&mut out, effects);
    if before.lapsed.is_some() {
        // Said already, and nothing of it is in this one.
    } else if drafted.anew {
        let rest = if carries {
            "What it did to the workout under way and to their weights is in this one still"
        } else {
            "Anything it did that this one doesn't is gone; send it again if it was meant to stay"
        };
        out["replaced"] = json!(format!(
            "your programme change {} was still waiting and is withdrawn: this one's programme started again without it. {rest}",
            drafted.replacing
        ));
    } else if !drafted.replacing.is_empty() {
        out["builds_on"] = json!(format!(
            "your change {} was still waiting: this one does what it did and what you sent now, and takes its place, so they answer one change",
            drafted.replacing
        ));
        if let Some(going) = going {
            out["it_did"] = going["does"].clone();
        }
    }
    Ok(out)
}

/// The changes to the workout under way that waited, on the programme this
/// makes: those that still apply, and why any other doesn't.
fn carried(
    ctx: &Ctx<'_>,
    account: &Account,
    before: &Before,
    program: &ProgramRef,
) -> (Option<ChangeOp>, Vec<String>) {
    let Some((workout_id, mutations)) = &before.workout else {
        return (None, Vec::new());
    };
    let mut copy = account.clone();
    copy.program = program.clone();
    weigh(ctx, &mut copy, &before.weights);
    let mut call = Call::new(&mut copy, ctx.now, uuid::Uuid::new_v4().to_string());
    call.set_options = ctx.mcp.set_options;
    let (made, mut dropped) = match LiveEdits::new(call, workout_id) {
        Ok(mut edits) => {
            let dropped = edits.carry(mutations);
            (edits.finish().map(|c| c.mutations), dropped)
        }
        Err(e) => (Err(e), Vec::new()),
    };
    match made {
        Ok(mutations) if mutations.is_empty() => (None, dropped),
        Ok(mutations) => (
            Some(ChangeOp::Workout {
                workout_id: workout_id.clone(),
                mutations,
            }),
            dropped,
        ),
        Err(e) => {
            dropped.push(format!("your changes to the workout ({e})"));
            (None, dropped)
        }
    }
}

/// set_program's `starting_weights`: what the person lifts now, by lift.
fn starting_weights(arguments: &Value) -> Result<Vec<OverrideSet>, Failure> {
    let bad = |lift: &str, why: &str| {
        Failure::Tool(format!("starting_weights.{lift}: {why}; nothing was sent"))
    };
    let given = match arguments.get("starting_weights") {
        None | Some(Value::Null) => return Ok(Vec::new()),
        Some(Value::Object(given)) => given,
        Some(_) => {
            return Err(Failure::Tool(
                "starting_weights is by lift: {\"squat\": {\"weight_lb\": 185, \"reps\": 5}}"
                    .into(),
            ))
        }
    };
    if given.len() > MAX_STARTING_WEIGHTS {
        return Err(Failure::Tool(format!(
            "starting_weights takes {MAX_STARTING_WEIGHTS} lifts at most: the rest find their weight, or set_weight"
        )));
    }
    let mut weights = Vec::with_capacity(given.len());
    for (lift, set) in given {
        let fields = set
            .as_object()
            .ok_or_else(|| bad(lift, "an object, with weight_lb and reps"))?;
        if let Some(odd) = fields
            .keys()
            .find(|k| !["weight_lb", "reps", "sets"].contains(&k.as_str()))
        {
            return Err(bad(
                lift,
                &format!("it doesn't take `{odd}`: weight_lb, reps and sets"),
            ));
        }
        let weight = set["weight_lb"]
            .as_f64()
            .ok_or_else(|| bad(lift, "weight_lb is what they lift now, in pounds"))?;
        let reps = set["reps"]
            .as_i64()
            .filter(|r| (1..=100).contains(r))
            .ok_or_else(|| bad(lift, "reps is 1 to 100, at that weight"))?;
        let sets = match fields.get("sets") {
            None => None,
            Some(n) => Some(
                n.as_i64()
                    .filter(|n| (1..=20).contains(n))
                    .ok_or_else(|| bad(lift, "sets is 1 to 20"))? as i32,
            ),
        };
        weights.push(OverrideSet {
            exercise: lift.clone(),
            weight: weight as f32,
            reps: reps as i32,
            sets,
            clear_sets: false,
        });
    }
    Ok(weights)
}

/// A list of strings argument, or None when it isn't given.
fn strings(arguments: &Value, name: &str) -> Option<Vec<String>> {
    arguments.get(name).and_then(Value::as_array).map(|a| {
        a.iter()
            .filter_map(Value::as_str)
            .map(str::to_string)
            .collect()
    })
}
