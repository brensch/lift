//! Whose account an assistant's call is for, and what a write becomes.
//!
//! Every tool but `read_guide` and `send_feedback` takes `user`: left out,
//! `"me"`, or the person's own id or username, it is the assistant's own
//! person; otherwise the id or username of one of that person's friends
//! (`friendships`: every gym bro may),
//! checked on every call by [`ServerDb::can_act_for`]. Reads are the same for anyone
//! the person may act for, and so are writes: each is recorded on the
//! account as a change waiting for its person's yes (`ChangeProposed`,
//! [`propose`]), which only their phone answers.

use serde_json::{json, Value};

use super::tools::{changes_nothing, does, Failure};
use super::Mcp;
use crate::db::ServerDb;
use schlift_core::api::{Call, View};
use schlift_core::events::{ChangeOp, ChangeProposed};

/// The `status` a write answers with: sent, and waiting for a yes.
pub const WAITING: &str = "waiting";

/// The account a call is for.
#[derive(Clone, Debug, PartialEq)]
pub struct User {
    pub id: String,
    /// Their username.
    pub name: String,
    /// The assistant's own person.
    pub me: bool,
}

impl User {
    /// What every answer starts with.
    pub fn json(&self) -> Value {
        json!({ "id": self.id, "name": self.name, "me": self.me })
    }
}

/// The account `given` names for `caller`'s assistant: theirs (left out,
/// `"me"`, their own id or username), or that of one of their friends,
/// by id or username (any case). `required`: a write, which must say whose.
/// Anyone else is refused, with who they may act for.
pub async fn resolve(
    db: &ServerDb,
    caller: &str,
    given: Option<&Value>,
    required: bool,
) -> Result<User, Failure> {
    let given = match given {
        None | Some(Value::Null) => None,
        Some(Value::String(s)) if s.trim().is_empty() => None,
        Some(Value::String(s)) => Some(s.trim()),
        Some(_) => {
            return Err(Failure::Tool(
                "user is a string: \"me\", an id or a username".into(),
            ))
        }
    };
    let me = db
        .get_user(caller)
        .await?
        .ok_or_else(|| Failure::Server(format!("no user {caller}")))?;
    let mine = || User {
        id: me.id.clone(),
        name: me.name.clone(),
        me: true,
    };
    let Some(given) = given else {
        if required {
            return Err(Failure::Tool(format!(
                "user is required on a write: \"me\" for your own person, or {}",
                may_act_for(db, caller).await?
            )));
        }
        return Ok(mine());
    };
    if given.eq_ignore_ascii_case("me") || given == me.id || given.eq_ignore_ascii_case(&me.name) {
        return Ok(mine());
    }
    let found = match db.get_user(given).await? {
        Some(user) => Some(user),
        None => db.get_user_by_name(given).await?,
    };
    if let Some(user) = found {
        if db.can_act_for(caller, &user.id).await? {
            return Ok(User {
                id: user.id,
                name: user.name,
                me: false,
            });
        }
    }
    Err(Failure::Tool(format!(
        "{given:?} isn't one of your person's friends (someone they trained with who hasn't removed them). You may act for \"me\" (your own person), or {}",
        may_act_for(db, caller).await?
    )))
}

/// Who `caller` may act for besides themselves, in words.
async fn may_act_for(db: &ServerDb, caller: &str) -> Result<String, Failure> {
    let people = people(db, caller).await?;
    if people.is_empty() {
        return Ok("no one else: your person has no friends here yet".into());
    }
    let names: Vec<String> = people
        .iter()
        .map(|p| {
            format!(
                "{} (id {})",
                p["name"].as_str().unwrap_or_default(),
                p["id"].as_str().unwrap_or_default()
            )
        })
        .collect();
    Ok(format!("one of: {}", names.join(", ")))
}

/// `caller`'s friends: their id and username.
pub async fn people(db: &ServerDb, caller: &str) -> Result<Vec<Value>, Failure> {
    let mut people = Vec::new();
    for id in db.friends_of(caller).await? {
        if let Some(user) = db.get_user(&id).await? {
            people.push(json!({ "id": user.id, "name": user.name }));
        }
    }
    Ok(people)
}

/// What a retired tool's name answers, for now: what it became.
pub fn retired(name: &str) -> Option<&'static str> {
    Some(match name {
        "get_earlier_program" => "renamed: use get_program with id (an earlier programme's id from get_program's `earlier`)",
        "get_program_part" => "renamed: use get_program with part (a path: defaults, exercises[squat], workouts[a])",
        "validate_program" => "renamed: use simulate_program with sessions: 0, which only checks the draft",
        "use_plan" => "renamed: use set_program with plan (a plan's id from list_library) and a note",
        "suggest_change" => "renamed: use set_program with user (their id or username) and the edits: it waits for them to say yes",
        "list_people" => "renamed: use get_profile; its `people` lists who you may act for",
        _ => return None,
    })
}

/// Before anything is sent from `caller` to `user`: within how often one
/// person may send another ([`Mcp::proposals`]; their own assistant's
/// calls are limited already, and a workout has more to it), then `user`'s lock
/// ([`ServerDb::lock_owner`]), held by the guard until what is sent is
/// placed, and with it held, `caller` still on `user`'s friends. So two
/// sends at once can't both pass the core's caps, and one decided as
/// access goes is withdrawn with the rest or refused.
pub async fn hold(
    mcp: &Mcp,
    caller: &str,
    user: &User,
) -> Result<tokio::sync::OwnedMutexGuard<()>, Failure> {
    let sending = if user.me {
        Ok(())
    } else {
        mcp.proposals.take(&format!("{caller}>{}", user.id))
    };
    if let Err(wait) = sending {
        let minutes = wait.as_secs().div_ceil(60).max(1);
        return Err(Failure::Tool(format!(
            "not sent: your person has sent {} too much at once (at most {} in a row, then one every few minutes). Try again in {minutes} minute{}",
            user.name,
            super::PROPOSALS_BURST,
            if minutes == 1 { "" } else { "s" }
        )));
    }
    let held = mcp.db.lock_owner(&user.id).await;
    if !mcp.db.can_act_for(caller, &user.id).await? {
        return Err(Failure::Tool(format!(
            "not sent: {} no longer has your person as a friend",
            user.name
        )));
    }
    Ok(held)
}

/// What an assistant sends.
#[derive(Default)]
pub struct Sent {
    pub ops: Vec<ChangeOp>,
    pub note: String,
    pub title: String,
    /// Its change still waiting, which this one takes the place of, as far
    /// as it knows (`Call::propose_change`).
    pub replacing: String,
    /// Others of its changes to take back with it.
    pub withdraw: Vec<String>,
}

/// `sent` to `user` from `caller`'s assistant (`client`): recorded on
/// their account to wait for their yes, and told to their phone. Refused
/// when any of it can't be made now, or too many of the caller's wait.
pub async fn propose(
    mcp: &Mcp,
    caller: &str,
    client: &str,
    user: &User,
    sent: Sent,
) -> Result<Value, Failure> {
    let from_name = mcp
        .db
        .get_user(caller)
        .await?
        .map(|u| u.name)
        .unwrap_or_default();
    let _held = hold(mcp, caller, user).await?;
    let mut account = mcp.db.read_account(&user.id, Clone::clone).await?;
    let now = crate::time::now_ms();
    let from = format!("person:{caller}");
    let mut call = Call::new(&mut account, now, uuid::Uuid::new_v4().to_string());
    call.set_options = mcp.set_options;
    for id in &sent.withdraw {
        call.withdraw_change(&from, id)
            .map_err(|e| Failure::Tool(format!("not sent: {e}")))?;
    }
    let proposed = ChangeProposed {
        ops: sent.ops,
        note: sent.note,
        title: sent.title,
        from: from.clone(),
        from_name,
        via: client.to_string(),
        program_id: String::new(),
    };
    let change_id = call
        .propose_change(proposed, &sent.replacing)
        .map_err(|e| Failure::Tool(format!("not sent: {e}")))?;
    let events = std::mem::take(&mut call.events);
    drop(call);
    let placed = mcp.db.push_events(&user.id, events).await?;
    crate::push::changes_sent(&mcp.db, &user.id, &placed);
    tracing::info!(%caller, owner = %user.id, client, "an assistant sent a change");
    let mut out = json!({
        "status": WAITING,
        "change_id": change_id,
        "tell_your_person": if user.me {
            "It's waiting in Schlift: tap Accept or Deny there. Nothing changes until you do.".to_string()
        } else {
            format!("Sent to {}; nothing changes until they say yes.", user.name)
        },
        "then": super::tools::THEN_FEEDBACK,
    });
    let changes = View::new(&account, now).changes();
    if let Some(this) = changes.iter().find(|c| c.id == change_id) {
        // The words its card shows them.
        let does = this.steps.iter().flat_map(does);
        let does: Vec<Value> = does
            .map(|line| super::tools::theirs(&line, !user.me))
            .collect();
        out["does"] = json!(does);
        // Beside a workout's own, a programme change is no bother.
        let alone = this.steps.iter().all(|s| s.kind == "set_program");
        if this.nothing_new && alone {
            out["changes_nothing"] = json!(changes_nothing(&this.held_by_phase));
        }
    }
    let others = changes.iter().filter(|c| c.id != change_id);
    let others: Vec<Value> = others.filter_map(|c| waiting(c, user, &from)).collect();
    if !others.is_empty() {
        out["also_waiting"] = json!(others);
    }
    Ok(out)
}

/// A change waiting on `user`'s account, for the assistant of `from`: what
/// it does and who made it; None for one it isn't told of, or answered.
pub(super) fn waiting(c: &schlift_core::pb::Change, user: &User, from: &str) -> Option<Value> {
    if c.state != 0 || !(user.me || c.from == from) {
        return None;
    }
    let theirs = c.from != from || !user.me;
    let lines = c.steps.iter().flat_map(does);
    let lines: Vec<Value> = lines
        .map(|line| super::tools::theirs(&line, theirs))
        .collect();
    let mut out = json!({ "id": c.id, "does": lines });
    if !c.via.is_empty() {
        out["via"] = super::tools::theirs(&c.via, theirs);
    }
    if !c.note.is_empty() {
        out["note"] = super::tools::theirs(&c.note, theirs);
    }
    Some(out)
}

/// One of the caller's changes to `user` taken back, before it is answered.
pub async fn withdraw(mcp: &Mcp, caller: &str, user: &User, id: &str) -> Result<Value, Failure> {
    let _held = hold(mcp, caller, user).await?;
    let mut account = mcp.db.read_account(&user.id, Clone::clone).await?;
    let mut call = Call::new(
        &mut account,
        crate::time::now_ms(),
        uuid::Uuid::new_v4().to_string(),
    );
    call.withdraw_change(&format!("person:{caller}"), id)
        .map_err(|e| Failure::Tool(e.to_string()))?;
    let events = std::mem::take(&mut call.events);
    drop(call);
    mcp.db.push_events(&user.id, events).await?;
    let account = mcp.db.read_account(&user.id, Clone::clone).await?;
    let changes = View::new(&account, crate::time::now_ms()).changes();
    let from = format!("person:{caller}");
    let others = changes.iter().filter_map(|c| waiting(c, user, &from));
    let others: Vec<Value> = others.collect();
    let mut out = json!({
        "status": "withdrawn",
        "change_id": id,
        "then": "It is taken back, and nothing was sent in its place.",
    });
    if !others.is_empty() {
        out["also_waiting"] = json!(others);
    }
    Ok(out)
}
