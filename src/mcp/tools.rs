//! What an assistant can do over MCP: read the guide, the program, the
//! person's history and where each lift stands; check and run a draft
//! program; set one. Reads fold the account as the website does (the
//! core's `View`); the write is the core's `Call`, recorded by the server
//! and streamed to the person's phones like any event they made.

use serde_json::{json, Value};

use super::at_once;
use super::people::{self, User};
use super::Mcp;
use crate::db::MAX_FEEDBACK_CHARS;
use schlift_core::account::Account;
use schlift_core::api::{Call, NewSets, View};
use schlift_core::events::{ChangeOp, OverrideSet};
use schlift_core::history::done_set_ids;
use schlift_core::pb::{
    workout_mutation, AddExercisesRequest, AdjustExerciseWeightRequest, AnswerEffortRequest,
    AnswerRungRequest, AppendWorkoutMutationsRequest, ApplyLibraryPlanRequest, ChangeState,
    ChangeStep, ChangeVerb, CompleteSetRequest, DeleteCompletedSetRequest, EditCompletedSetRequest,
    EndWorkoutRequest, ExerciseDecision, GetProgramVersionRequest, GroupExercisesRequest,
    PlanReasonKind, PlanSetsRequest, RemoveExerciseRequest, ReorderExercisesRequest, RepsLeft,
    SetPlan, SimulateProgramRequest, SimulatedEffort, SkipWarmupsRequest, StartSetRequest,
    UngroupExercisesRequest, ValidateProgramRequest, WorkoutMutation, WriteWorkoutNoteRequest,
};
use schlift_core::plan::Planner;
use schlift_core::program::{edit, Context, Program, ProgramRef, GUIDE};
use schlift_core::weight_units::{kg_to_pounds, pounds_to_kg};

mod drafts;
mod edit_workout;
mod guide;
mod listing;
mod marks;
mod reads;
mod simulate;

pub(super) use drafts::Drafted;
pub use drafts::Drafts;
use drafts::{base_of, source};
use edit_workout::edit_workout;
pub use guide::INSTRUCTIONS;
use guide::{guide_section, FULL_GUIDE};
pub use listing::list;
use listing::{tools, WRITES};
use marks::{answered, last_field, lift_name, mark_words, theirs, unmark};
use reads::{
    changes, exercises, library, profile, program_part, progress, scheme, sets_done, unsorted,
};
pub(super) use reads::{history, plan, problems, shown};
use simulate::simulate;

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

/// Told to the assistant when a programme change leaves the workouts to
/// come as they are. `phase`: the one running whose settings are why.
pub(super) fn changes_nothing(phase: &str) -> String {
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

pub(super) fn round(x: f32) -> f64 {
    (f64::from(x) * 10.0).round() / 10.0
}

/// Who is calling, and when: what every tool reads but never takes an
/// account from (that is the `user` resolved for the call).
pub(super) struct Ctx<'a> {
    pub mcp: &'a Mcp,
    /// The assistant's person: whose drafts, who sends a change.
    pub caller: &'a str,
    pub client: &'a str,
    pub now: i64,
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
    if !tools().iter().any(|t| t["name"] == name) {
        return Err(Failure::Unknown);
    }
    // Whose account: checked on every call, so a friend who stops letting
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
        let text = match arguments.get("section").and_then(Value::as_str) {
            Some(section) if !section.trim().is_empty() => {
                guide_section(&at_once::worded(ctx.mcp, &FULL_GUIDE), section)
            }
            _ => at_once::worded(ctx.mcp, &FULL_GUIDE).into_owned(),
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
    ctx.mcp
        .db
        .record_assistant_feedback(ctx.caller, ctx.client, &tool, feedback)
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
                .read_account(&user.id, move |a| exercises(&a.program, &args, mark))
                .await?;
            Ok(found)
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
        "set_by_hand" => {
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
            let op = ChangeOp::SetByHand(OverrideSet {
                exercise: lift,
                weight,
                reps,
                sets,
            });
            make(ctx, user, op).await
        }
        "sort_lift" => {
            if let Some(why) = at_once::not_sorted(mcp, user) {
                return Err(Failure::Tool(why));
            }
            let get = |k: &str| {
                arguments
                    .get(k)
                    .and_then(Value::as_str)
                    .map(str::trim)
                    .unwrap_or_default()
                    .to_string()
            };
            let (exercise, into) = (get("exercise"), get("into"));
            let waits = mcp
                .db
                .read_account(&user.id, {
                    let exercise = exercise.clone();
                    move |a| a.program.exercise(&exercise).is_some_and(|e| e.unsorted)
                })
                .await?;
            if !waits {
                return Err(Failure::Tool(format!(
                    "{exercise:?} is not a lift waiting to be sorted (list_unsorted_lifts)"
                )));
            }
            let weights = arguments
                .get("weights")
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
    if at_once::applies(ctx.mcp, user) {
        return at_once::make(ctx, user, op).await;
    }
    let sent = people::Sent {
        op,
        note: String::new(),
        title: String::new(),
        replacing: String::new(),
    };
    people::propose(ctx.mcp, ctx.caller, ctx.client, user, sent).await
}

/// set_program: the draft sent to be `user`'s programme.
async fn set_program(ctx: &Ctx<'_>, user: &User, arguments: &Value) -> Result<Value, Failure> {
    let account = ctx.mcp.db.read_account(&user.id, Clone::clone).await?;
    let drafted = source(ctx, user, &account, arguments, true).await?;
    if drafted.doc.is_empty() {
        return Err(Failure::Tool(
            "send a source (draft, program, plan or from_user) or edits to set".into(),
        ));
    }
    let note = arguments
        .get("note")
        .and_then(Value::as_str)
        .unwrap_or_default()
        .to_string();
    if at_once::applies(ctx.mcp, user) {
        return at_once::set_program(ctx, user, account, drafted, note).await;
    }
    let checked = View::new(&account, ctx.now).validate_program(ValidateProgramRequest {
        program_json: drafted.doc.clone(),
    })?;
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
    let (Some(program), _) = schlift_core::program::validate(&drafted.doc) else {
        return Err(Failure::Tool("the program doesn't read".into()));
    };
    // A programme of another name is a new one, called by it; the same
    // programme changed is named by the app from what it does.
    let title = if program.name == account.program.name {
        String::new()
    } else {
        program.name.clone()
    };
    let sent = people::Sent {
        op: ChangeOp::SetProgram {
            program: ProgramRef::new(program),
            edits: drafted.edits.unwrap_or_default(),
            note: String::new(),
        },
        note,
        title,
        replacing: drafted.replacing.clone(),
    };
    let mut out = people::propose(ctx.mcp, ctx.caller, ctx.client, user, sent).await?;
    if let Some(source) = drafted.note {
        out["source"] = json!(source);
    }
    if drafted.anew {
        out["replaced"] = json!(format!(
            "your programme change {} was still waiting and is withdrawn: this one started again without it. Anything it did that this one doesn't is gone; send it again if it was meant to stay",
            drafted.replacing
        ));
    } else if !drafted.replacing.is_empty() {
        out["builds_on"] = json!(format!(
            "your programme change {} was still waiting: this one does what it did and what you sent now, and takes its place, so they answer one change",
            drafted.replacing
        ));
    }
    Ok(out)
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
