//! What goes when `ASSISTANTS_ASK` does: the person's own assistant making
//! its changes at once, as it did before they were asked about, and a
//! friend's keeping to the kinds of change 26.51.2 can show. Off, an app
//! from before this release never meets a change it can't read or say.
//!
//! The switch is turned on once `MIN_APP_VERSION` is the app that shows
//! every change (deploy/README.md, "Assistants ask first"). Then
//! this file, its tests (`tests::at_once`), `Mcp::assistants_ask` and the
//! calls below (every `at_once::` in `src/`) are deleted.

use std::borrow::Cow;

use serde_json::{json, Value};

use super::people::User;
use super::tools::{changes_nothing, history, plan, problems, round, shown, Ctx, Drafted, Failure};
use super::Mcp;
use schlift_core::account::Account;
use schlift_core::api::Call;
use schlift_core::events::ChangeOp;
use schlift_core::pb::{
    ApplyLibraryPlanRequest, DiscardWorkoutRequest, RecordBodyWeightRequest, SetOverrideRequest,
    SetProgramRequest, StartPhaseRequest,
};
use schlift_core::weight_units::kg_to_pounds;

/// Whether the server asks about every assistant's changes
/// (`ASSISTANTS_ASK`).
pub fn asked() -> bool {
    matches!(
        std::env::var("ASSISTANTS_ASK").as_deref(),
        Ok("1" | "true" | "on" | "yes")
    )
}

/// Whether a write on `user`'s account is made now, not asked about.
pub fn applies(mcp: &Mcp, user: &User) -> bool {
    user.me && !mcp.assistants_ask
}

/// `op` made on the person's own account, and what the tool answers.
pub(super) async fn make(ctx: &Ctx<'_>, user: &User, op: ChangeOp) -> Result<Value, Failure> {
    let mut account = ctx.mcp.db.read_account(&user.id, Clone::clone).await?;
    let author = format!("mcp:{}", ctx.client);
    let refused = |e: schlift_core::account::CoreError| Failure::Tool(e.to_string());
    let mut call = Call::new(&mut account, ctx.now, uuid::Uuid::new_v4().to_string());
    let mut changed = None;
    let mut out = match op {
        ChangeOp::StartPhase {
            phase_id, deload, ..
        } => {
            let started = call
                .start_phase(StartPhaseRequest {
                    phase_id,
                    deload,
                    utc_offset_seconds: None,
                })
                .map_err(refused)?;
            json!({ "phase": started.phase.map(|p| json!({
                "id": p.phase_id, "name": p.name, "week": p.week, "weeks": p.weeks,
                "scale": p.scale, "deload_now": p.detour, "next": p.next_name,
            })) })
        }
        ChangeOp::Discard { workout_id } => {
            let under_way = call.account.active_workout_id == workout_id;
            call.discard_workout(DiscardWorkoutRequest {
                workout_id: workout_id.clone(),
            })
            .map_err(|e| Failure::Tool(format!("can't discard it ({e})")))?;
            json!({ "discarded": if under_way { json!(true) } else { json!(workout_id) } })
        }
        ChangeOp::BodyWeight {
            weight_kg,
            measured_at_ms,
        } => {
            call.record_body_weight(RecordBodyWeightRequest {
                weight_kg,
                measured_at_ms,
                ..Default::default()
            })
            .map_err(refused)?;
            json!({ "body_weight_lb": round(kg_to_pounds(weight_kg)) })
        }
        ChangeOp::SetByHand(set) => {
            let lift = set.exercise.clone();
            let clear = set.reps == 0 && set.weight == 0.0;
            let answer = call
                .set_override(SetOverrideRequest {
                    exercise: set.exercise,
                    weight: set.weight,
                    reps: set.reps,
                    sets: set.sets,
                })
                .map_err(|e| Failure::Tool(format!("{lift}: {e}")))?;
            let decision = answer.plan.as_ref().and_then(|p| p.decision.as_ref());
            json!({ "lift": lift, "set_by_hand": !clear, "next": decision.map(plan) })
        }
        ChangeOp::SortLift {
            exercise,
            into,
            weights,
            equipment,
        } => {
            let name = call
                .account
                .program
                .exercise(&exercise)
                .map_or_else(String::new, |e| e.name.clone());
            let sorted = call
                .sort_lift(&exercise, &into, &weights, &equipment, &author)
                .map_err(refused)?;
            json!({
                "sorted": true,
                "lift": name,
                "into": if into.is_empty() { Value::Null } else { json!(into) },
                "workouts_moved": sorted.workouts,
            })
        }
        ChangeOp::Workout {
            workout_id,
            mutations,
        } => {
            let count = mutations.len();
            call.run_workout_ops(&workout_id, &mutations)
                .map_err(refused)?;
            changed = Some(workout_id);
            json!({ "changed": count, "weights_are": "pounds" })
        }
        // Set from its draft: `set_program`.
        ChangeOp::SetProgram { .. } => return Err(Failure::Unknown),
    };
    let events = std::mem::take(&mut call.events);
    drop(call);
    ctx.mcp.db.push_events(&user.id, events).await?;
    tracing::info!(user = %user.id, client = ctx.client, "an assistant changed the account");
    if let Some(workout_id) = changed {
        let mut shown = history(&account, None, None, 200, ctx.now, false);
        out["workout"] = shown["workouts"]
            .as_array_mut()
            .and_then(|w| w.iter_mut().find(|w| w["id"] == workout_id.as_str()))
            .map(Value::take)
            .unwrap_or(Value::Null);
    }
    Ok(out)
}

/// Why a change that names a set another of the same batch makes isn't sent
/// to a friend: 26.51.2 can't tell which set it is.
pub(super) fn not_new(mcp: &Mcp, user: &User, names_new: bool) -> Option<&'static str> {
    (names_new && !user.me && !mcp.assistants_ask)
        .then_some("it changes a set another of these adds: send it once they've accepted that one")
}

/// The draft made the person's programme now.
pub(super) async fn set_program(
    ctx: &Ctx<'_>,
    user: &User,
    mut account: Account,
    drafted: Drafted,
    note: String,
) -> Result<Value, Failure> {
    let before = account.clone();
    let mut call = Call::new(&mut account, ctx.now, uuid::Uuid::new_v4().to_string());
    let mut out = if let Some(plan) = &drafted.plan {
        // As choosing it on the phone does.
        call.apply_library_plan(ApplyLibraryPlanRequest {
            plan_id: plan.clone(),
        })
        .map_err(|e| Failure::Tool(e.to_string()))?;
        let (program, left_out) = shown(&call.account.program);
        json!({ "set": true, "plan": plan, "program": program, "left_out": left_out })
    } else {
        let response = call.set_program(SetProgramRequest {
            program_json: drafted.doc,
            note,
            author: format!("mcp:{}", ctx.client),
            utc_offset_seconds: None,
        })?;
        let Some(summary) = response.summary else {
            return Err(Failure::Tool(
                serde_json::to_string_pretty(&json!({
                    "set": false,
                    "applied": drafted.applied,
                    "problems": problems(&response.problems),
                }))
                .unwrap_or_default(),
            ));
        };
        let mut out = json!({
            "set": true,
            "applied": drafted.applied,
            "program": { "id": summary.id, "name": summary.name, "note": summary.note },
            "problems": problems(&response.problems),
        });
        if let Some(source) = drafted.note {
            out["source"] = json!(source);
        }
        out
    };
    let events = std::mem::take(&mut call.events);
    drop(call);
    ctx.mcp.db.push_events(&user.id, events).await?;
    tracing::info!(user = %user.id, client = ctx.client, "an assistant set a program");
    if let Some(same) = schlift_core::plan::nothing_new(&before, &account, ctx.now) {
        out["changes_nothing"] = json!(changes_nothing(&same.phase));
    }
    Ok(out)
}

/// The kinds of `edit_workout` change 26.51.2 can show from a friend.
const SENDABLE: [&str; 9] = [
    "add",
    "remove",
    "adjust",
    "order",
    "set",
    "group",
    "ungroup",
    "skip_warmups",
    "fix_set",
];

/// Why a friend isn't sent one `edit_workout` change (`kind`), or None.
pub fn not_sent(mcp: &Mcp, user: &User, kind: &str, change: &Value) -> Option<String> {
    if user.me || mcp.assistants_ask {
        return None;
    }
    if kind == "discard" {
        return Some("only they can throw away the workout they're doing".into());
    }
    if !SENDABLE.contains(&kind) {
        return Some(format!(
            "{kind} is theirs to do (only {} can be sent to someone else)",
            SENDABLE.join(", ")
        ));
    }
    (kind == "set" && change.get("rest_seconds").is_some())
        .then(|| "rests are theirs to set".into())
}

/// Why a friend isn't asked to sort a lift, or None.
pub fn not_sorted(mcp: &Mcp, user: &User) -> Option<String> {
    (!user.me && !mcp.assistants_ask).then(|| {
        format!(
            "only they can sort their imported lifts: {} sorts their own in the app",
            user.name
        )
    })
}

/// What the tools, the instructions and the guide say with the switch on,
/// and what they say instead with it off.
const WORDS: [(&str, &str); 20] = [
    // The instructions.
    (
        "log, correct or undo a set, a note, the end); with workout_id",
        "log, correct or undo a set, a note, the end), on their phone at once while the app is \
         open, else when it next opens; with workout_id",
    ),
    (
        "Every change is asked about, your own person's too: a tool that changes something \
         sends the change, and it is made when the person whose account it is taps Accept on \
         their phone. The answer says `status: waiting` and the change's id: tell your person \
         it is waiting for them, never that it is done. get_profile's `changes` says what \
         became of it (waiting, accepted, declined, or why it no longer applies); look there \
         before you build on one, and don't send one again while it waits. For someone else \
         every tool reads, simulates and sends the same. ",
        "For someone else every tool reads and simulates the same; a change for them is not \
         made but sent, and waits until they say yes on their phone (the answer says `status: \
         waiting` and the change's id, and `applied`, the count of edits made, is only on a \
         change made at once): tell your person so; get_profile's `changes` show what you sent \
         and what became of it. ",
    ),
    // `user`, on every tool that changes something.
    (
        "It isn't made but sent, and waits for their yes on their phone, your own person's too",
        "For a friend it isn't made but sent, and waits for their yes",
    ),
    // The tools.
    (
        "`changes`: what was sent to the account and waits for a yes, from anyone, and every \
         change your person sent them (waiting, accepted, declined or withdrawn, why one no \
         longer applies, when): look here for what became of yours.",
        "`changes`: for a friend, the changes your person sent them (waiting, accepted, \
         declined or withdrawn, why one no longer applies, when); for your own person, what \
         others sent them that waits for their yes.",
    ),
    (
        "It waits for them to say yes on their phone, then plans every workout from the next \
         one on (none already done changes).",
        "It plans every workout from the next one on (none already done changes), on their \
         phone at once while the app is open, else when it next opens. For a friend it is sent \
         instead and waits for their yes.",
    ),
    (
        " With no source and a programme change of yours still waiting, the edits go on top of \
         that one and the two become one change to answer (the answer's `builds_on`), so nothing \
         you sent is lost; from_user \"me\" starts again from what they have.",
        "",
    ),
    (
        "It comes up on their phone (and their watch) in a second or two while the app is open, \
         mid-set or not, else when it next opens, and is made when they tap Accept. Send what \
         belongs together in one call: they answer it once, and a change still waiting isn't in \
         the workout yet for the next one to name. One whose moment has passed (its set done, \
         the workout over) can't be accepted any more.",
        "It reaches their phone (and their watch) in a second or two while the app is open, \
         mid-set or not; else when it next opens.",
    ),
    (
        "Every change applies or none does. Only while a workout is under way (get_history's \
         first workout, under_way). A note for a friend isn't sent: their notes are their own \
         words.",
        "Every change applies or none does. Comes back with the workout as get_history shows \
         it, with each set's id, rest and group. Only while a workout is under way \
         (get_history's first workout, under_way). For a friend, only what shapes the workout \
         (add, remove, adjust, order, set without rest_seconds, group, ungroup, skip_warmups, \
         fix_set) is sent, and waits for their yes; logging, undoing or starting sets, rests, \
         answers, notes, ending and discarding are theirs.",
    ),
    (
        "(that set done now, when you send it, as if they tapped Done;",
        "(that set done now, as if they tapped Done;",
    ),
    (
        "(they're lifting it, the clock running from when they say yes)",
        "(they're lifting it now, the clock running, as a tap on its circle)",
    ),
    (
        "(the workout over and saved, as of when you send it;",
        "(the workout over and saved;",
    ),
    (
        "Only lifts that are waiting can be sorted.",
        "Only lifts that are waiting can be sorted, and only for your own person: a friend \
         sorts their own.",
    ),
    // The guide.
    (
        "the next workout plans from it once they accept it. To\n",
        "the next workout plans from it. To\n",
    ),
    (
        "`edits` on top. Every change, your own person's too, waits until the\n   person whose \
         account it is taps Accept on their phone: the answer says\n   `status: waiting` and the \
         change's id, and `get_profile`'s `changes` what\n   became of it. Say it is waiting, \
         not done. `edits` sent while your last\n   programme change still waits go on top of \
         it, as one change to answer.\n",
        "`edits` on top.\n",
    ),
    (
        "every call of the task. They read, simulate and send the same.\n",
        "every call of the task. They read and simulate the same; a change for\n   them waits \
         until they say yes on their phone: the answer says\n   `status: waiting` and the \
         change's id, and nothing is `applied` yet\n   (`get_profile`'s `changes` show what \
         became of it).\n",
    ),
    (
        "`simulate_program` says how many `applied`;\n  `set_program` says `status: waiting`, \
         until they say yes.",
        "Each says how many `applied` (a programme sent\n  to a friend says `status: waiting` \
         instead, until they say yes).",
    ),
    // The guide's Live section.
    (
        "start one, answer a ramp's or effort target's question, write,\nrewrite or take out a \
         note (on the workout or a set), end it, or throw it\naway. Each waits for their yes: it \
         comes up on their phone in a second or\ntwo while the app is open, mid-set or not \
         (else when it next opens), and\nonce they tap Accept it comes back down this stream, \
         `ChangeAnswered` and\nthen the same facts their phone records",
        "start one, answer a ramp's or effort target's question, write,\nrewrite or take out a \
         note (on the workout or a set), end it, or throw it\naway (for a friend, only what \
         shapes the workout: lifts, their order,\nweights, reps and sets, supersets, warmups, \
         and correcting done sets; it\nwaits for their yes). It reaches their phone in a second \
         or two while the app is open,\nmid-set or not (else when it next opens), and comes back \
         down this stream as the same facts their\nphone records",
    ),
    (
        "the app shows what would change, not your reasons.",
        "the app shows the new plan, not your reasons.",
    ),
    (
        "(changes sent to them by you, a friend or a friend's assistant, waiting\nfor their yes)",
        "(changes someone sent them, waiting\nfor their yes)",
    ),
    // What the consent page says an assistant can do.
    (
        "Suggest changes to your program, workouts, weights and what you train now: each waits for your yes",
        "Read and set your program: your workouts, exercises and how each progresses",
    ),
];

/// `text` as it reads with the switch as it is.
pub fn worded<'a>(mcp: &Mcp, text: &'a str) -> Cow<'a, str> {
    let mut text = Cow::Borrowed(text);
    if !mcp.assistants_ask {
        for (on, off) in WORDS {
            if text.contains(on) {
                text = Cow::Owned(text.replace(on, off));
            }
        }
    }
    text
}

/// Every string in `value`, [`worded`].
pub fn reword(mcp: &Mcp, value: &mut Value) {
    match value {
        Value::String(text) => {
            if let Cow::Owned(other) = worded(mcp, text) {
                *text = other;
            }
        }
        Value::Array(items) => items.iter_mut().for_each(|v| reword(mcp, v)),
        Value::Object(fields) => fields.values_mut().for_each(|v| reword(mcp, v)),
        _ => {}
    }
}

#[cfg(test)]
pub fn phrases() -> impl Iterator<Item = &'static str> {
    WORDS.into_iter().map(|(on, _)| on)
}
