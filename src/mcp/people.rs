//! Whose account an assistant's call is for, and what a write for someone
//! else becomes.
//!
//! Every tool but `read_guide` and `send_feedback` takes `user`: left out,
//! `"me"`, or the person's own id or username, it is the assistant's own
//! person; otherwise the id or username of someone who lets that person in
//! (`program_editors`, the friend switch "can send me changes"), checked on
//! every call by [`ServerDb::can_act_for`]. Reads are the same for anyone
//! the person may act for. A write for the person applies at once; for
//! anyone else it is recorded on their account as a change waiting for
//! their yes (`ChangeProposed`, [`propose`]), which only their phone
//! answers.

use serde_json::{json, Value};

use super::tools::Failure;
use super::Mcp;
use crate::db::ServerDb;
use schlift_core::api::Call;
use schlift_core::events::{ChangeOp, ChangeProposed, Fact};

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
/// `"me"`, their own id or username), or that of someone who lets them in,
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
        "{given:?} hasn't let your person act for them. You may act for \"me\" (your own person), or {}",
        may_act_for(db, caller).await?
    )))
}

/// Who `caller` may act for besides themselves, in words.
async fn may_act_for(db: &ServerDb, caller: &str) -> Result<String, Failure> {
    let people = people(db, caller).await?;
    if people.is_empty() {
        return Ok("no one else: nobody has let your person in".into());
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

/// The people who let `caller` in: their id and username.
pub async fn people(db: &ServerDb, caller: &str) -> Result<Vec<Value>, Failure> {
    let mut people = Vec::new();
    for id in db.owners_for(caller).await? {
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

/// Refused while the server doesn't write changes yet (`CHANGE_PROPOSALS`
/// off): only a programme change can wait for someone, as a suggestion.
pub fn not_yet(user: &User) -> Failure {
    Failure::Tool(format!(
        "{} needs the app update first: for now only a change to their programme, as edits to their current one, can be sent to them (set_program with user and edits)",
        user.name
    ))
}

/// Before anything is sent from `caller` to `user`: within how often one
/// person may send another ([`Mcp::proposals`]), then `user`'s lock
/// ([`ServerDb::lock_owner`]), held by the guard until what is sent is
/// placed, and with it held, `user` still letting `caller` in. So two
/// sends at once can't both pass the core's caps, and one decided as
/// access goes is withdrawn with the rest or refused.
pub async fn hold(
    mcp: &Mcp,
    caller: &str,
    user: &User,
) -> Result<tokio::sync::OwnedMutexGuard<()>, Failure> {
    if let Err(wait) = mcp.proposals.take(&format!("{caller}>{}", user.id)) {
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
            "not sent: {} no longer lets your person act for them",
            user.name
        )));
    }
    Ok(held)
}

/// `ops`, sent to `user` from `caller`'s assistant (`client`): recorded on
/// their account to wait for their yes, and told to their phone. Refused
/// when any of it can't be made now, or too many of the caller's wait.
pub async fn propose(
    mcp: &Mcp,
    caller: &str,
    client: &str,
    user: &User,
    ops: Vec<ChangeOp>,
    note: String,
    title: String,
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
    let mut call = Call::new(&mut account, now, uuid::Uuid::new_v4().to_string());
    let change_id = call
        .propose_change(ChangeProposed {
            ops,
            note,
            title,
            from: format!("person:{caller}"),
            from_name,
            via: client.to_string(),
            program_id: String::new(),
        })
        .map_err(|e| Failure::Tool(format!("not sent: {e}")))?;
    let replaced = call
        .events
        .iter()
        .any(|e| matches!(&e.fact, Fact::ChangeAnswered(a) if a.withdrawn));
    let events = std::mem::take(&mut call.events);
    let placed = mcp.db.push_events(&user.id, events).await?;
    crate::push::changes_sent(&mcp.db, &user.id, &placed);
    tracing::info!(%caller, owner = %user.id, client, "an assistant sent a change");
    let mut out = json!({
        "status": "waiting",
        "change_id": change_id,
        "tell_your_person": format!("Sent to {}; nothing changes until they say yes.", user.name),
    });
    if replaced {
        out["replaced"] = json!("Your earlier programme change still waiting for them was withdrawn: this one takes its place.");
    }
    Ok(out)
}
