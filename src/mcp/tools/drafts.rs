//! A programme in the making: the drafts kept, and the one a call means.

use super::*;

/// Drafts that simulate_program checked, so a later call names one
/// (`draft`) instead of sending its edits again: an assistant writes far
/// slower than it reads. Only while the server runs, like everything nobody
/// needs after a restart; a draft gone is sent again. Each is one
/// assistant's person's, made for one account and from the program it had
/// then: once that changes, it is refused; for another account, it is
/// adapted first (`program::adopt`).
#[derive(Default)]
pub struct Drafts(std::sync::Mutex<std::collections::HashMap<String, Vec<Saved>>>);

#[derive(Clone)]
pub struct Saved {
    id: String,
    /// The account it was made for.
    account: String,
    /// [`base_of`] what it was made from.
    base: String,
    doc: String,
    /// The muscle groups beside it, when it changes them.
    groups: Option<MuscleGroups>,
    /// The edits that make it of the account's programme, when they alone
    /// do.
    edits: Option<Vec<Value>>,
    /// It starts again, leaving out the sender's programme change that
    /// waited when it was made.
    anew: bool,
    at: std::time::Instant,
}

/// Drafts kept per person, newest first.
const DRAFTS_KEPT: usize = 16;

/// How long a draft is kept.
const DRAFT_TTL: std::time::Duration = std::time::Duration::from_secs(2 * 3600);

/// People with drafts at once; past it the store starts over.
const DRAFT_ACCOUNTS: usize = 10_000;

impl Drafts {
    /// Keeps `drafted` for `caller`, made for `account` from what
    /// [`base_of`] says is `base`, and gives its id.
    pub(super) fn keep(
        &self,
        caller: &str,
        account: &str,
        base: String,
        drafted: &Drafted,
    ) -> String {
        use sha2::{Digest, Sha256};
        let doc = drafted.doc.clone();
        let groups = serde_json::to_string(&drafted.groups).unwrap_or_default();
        let digest = Sha256::digest(format!("{account}\n{base}\n{doc}{groups}").as_bytes());
        let id: String = digest.iter().take(5).map(|b| format!("{b:02x}")).collect();
        let mut all = self
            .0
            .lock()
            .unwrap_or_else(std::sync::PoisonError::into_inner);
        if all.len() >= DRAFT_ACCOUNTS && !all.contains_key(caller) {
            all.clear();
        }
        let kept = all.entry(caller.to_string()).or_default();
        kept.retain(|d| d.id != id && d.at.elapsed() < DRAFT_TTL);
        kept.insert(
            0,
            Saved {
                id: id.clone(),
                account: account.to_string(),
                base,
                doc,
                groups: drafted.groups.clone(),
                edits: drafted.edits.clone(),
                anew: drafted.anew,
                at: std::time::Instant::now(),
            },
        );
        kept.truncate(DRAFTS_KEPT);
        id
    }

    /// `caller`'s draft `id`, if it is still kept.
    fn get(&self, caller: &str, id: &str) -> Option<Saved> {
        let all = self
            .0
            .lock()
            .unwrap_or_else(std::sync::PoisonError::into_inner);
        all.get(caller)?
            .iter()
            .find(|d| d.id == id && d.at.elapsed() < DRAFT_TTL)
            .cloned()
    }
}

/// What a draft was made from: a digest of the program and the muscle groups
/// as they stood, and the sender's change to them that waited, if one did.
pub(super) fn base_of(account: &Account, waiting: &str) -> String {
    use sha2::{Digest, Sha256};
    let program: &Program = &account.program;
    let mut json = serde_json::to_string(program).unwrap_or_default();
    if program.small() {
        json += &serde_json::to_string(&account.muscle_groups).unwrap_or_default();
    }
    Sha256::digest(format!("{json}{waiting}").as_bytes())
        .iter()
        .map(|b| format!("{b:02x}"))
        .collect()
}

/// The draft a tool was given, as a whole document.
#[derive(Default)]
pub(super) struct Drafted {
    /// The document; empty: the current program, unchanged.
    pub doc: String,
    /// The muscle groups beside it, when it changes them.
    pub groups: Option<MuscleGroups>,
    /// How many edits applied.
    pub applied: usize,
    /// The paths of edits that changed nothing: it was so already.
    pub already_so: Vec<String>,
    /// Said beside the answer: where it came from, when not the obvious.
    pub note: Option<String>,
    /// The edits that make it of the account's programme, when they alone
    /// do: what a change is sent as, so it lands on the programme as it is
    /// when they say yes.
    pub(super) edits: Option<Vec<Value>>,
    /// The sender's programme change that waits, which this one takes the
    /// place of; empty: none.
    pub(super) replacing: String,
    /// The waiting change it goes on from, a lapsed one aside: part of what a
    /// draft was made on.
    pub(super) standing_on: String,
    /// It starts again, leaving out what that one does.
    pub(super) anew: bool,
}

/// The change waiting that `drafted` goes on from, or starts again without:
/// what it does.
pub(super) fn goes_on_from(
    ctx: &Ctx<'_>,
    user: &User,
    account: &Account,
    drafted: &Drafted,
) -> Option<Value> {
    let from = format!("person:{}", ctx.caller);
    let all = View::new(account, ctx.now).changes();
    let change = all.iter().find(|c| c.id == drafted.replacing)?;
    people::waiting(change, user, &from)
}

/// What waits on the account a draft was tried on, and what sending the
/// draft would do to it.
pub(super) fn waiting_said(
    ctx: &Ctx<'_>,
    user: &User,
    account: &Account,
    drafted: &Drafted,
    out: &mut Value,
) {
    let from = format!("person:{}", ctx.caller);
    let all = View::new(account, ctx.now).changes();
    let others = all.iter().filter(|c| c.id != drafted.replacing);
    let others: Vec<Value> = others
        .filter_map(|c| people::waiting(c, user, &from))
        .collect();
    if !others.is_empty() {
        out["also_waiting"] = json!(others);
    }
    if let Some(mut going) = goes_on_from(ctx, user, account, drafted) {
        going["then"] = json!(if drafted.anew {
            "this draft starts again without it: set_program refuses the draft unless `replaces` is its id, which puts this in its place (`replaces` alone only takes it back)"
        } else {
            "this draft goes on from it: sent, it does what this does too and takes its place, as one change to answer"
        });
        out["waiting"] = going;
    }
}

/// The sources a draft may start from; at most one.
const SOURCES: [&str; 4] = ["draft", "program", "plan", "from_user"];

/// The draft `arguments` give for `user` (whose account is `account`):
/// one source (`draft`, `program`, `plan`, `from_user`; none: the current
/// program) with `edits` on top. `setting`: for set_program, which takes a
/// draft made for this account only.
///
/// Where the sender's programme change still waits, the current program is
/// the one that change makes: edits go on top of it, and the new change,
/// which takes its place, does what both do. Otherwise the second of two
/// would quietly undo the first. A source of its own (`program`,
/// `from_user`) starts again, and the answer says what that leaves out.
pub(super) async fn source(
    ctx: &Ctx<'_>,
    user: &User,
    account: &Account,
    arguments: &Value,
    setting: bool,
) -> Result<Drafted, Failure> {
    let given: Vec<&str> = SOURCES
        .into_iter()
        .filter(|k| arguments.get(*k).is_some_and(|v| !v.is_null()))
        .collect();
    if let [first, second, ..] = given.as_slice() {
        return Err(Failure::Tool(format!(
            "one source at a time: {first} and {second} were both given. Start from one, with edits on top"
        )));
    }
    let edits: Vec<Value> = match arguments.get("edits") {
        None | Some(Value::Null) => Vec::new(),
        Some(Value::Array(edits)) => {
            let mut edits = edits.clone();
            edits.iter_mut().for_each(unmark);
            edits
        }
        Some(_) => return Err(Failure::Tool("edits is a list of edits".into())),
    };
    let string = |name: &str| -> Result<String, Failure> {
        arguments
            .get(name)
            .and_then(Value::as_str)
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(str::to_string)
            .ok_or_else(|| Failure::Tool(format!("{name} is a string")))
    };
    let before = Before::of(ctx, account);
    let waiting = before.program.clone();
    let mut out = Drafted {
        replacing: before.id.clone(),
        standing_on: if before.lapsed.is_none() {
            before.id.clone()
        } else {
            String::new()
        },
        ..Default::default()
    };
    // What they have, with the sender's waiting change made to it.
    let mut standing = std::borrow::Cow::Borrowed(account);
    let mut chain = Some(Vec::new());
    if let (Some((program, made_by)), None | Some("plan")) = (&waiting, given.first().copied()) {
        let (program, groups) = program.clone().map_err(|e| {
            Failure::Tool(format!(
                "your programme change {} is still waiting, and no longer fits their programme ({e}). Start again from what they have, in its place: from_user \"{}\" with every edit you still want",
                before.id,
                if user.me { "me" } else { &user.id }
            ))
        })?;
        let to = standing.to_mut();
        to.program = ProgramRef::new(program);
        to.muscle_groups = groups;
        chain.clone_from(made_by);
    }
    // The program the edits go on (None: the current one), or a document
    // that goes as it is when there are none.
    let base: Option<Program> = match given.first().copied() {
        None => None,
        Some("draft") => {
            let id = string("draft")?;
            let Some(saved) = ctx.mcp.drafts.get(ctx.caller, &id) else {
                return Err(Failure::Tool(format!(
                    "no draft {id:?}: drafts last two hours, while the server runs. Send the edits again"
                )));
            };
            if saved.account == user.id {
                if saved.base != base_of(account, &out.standing_on) {
                    return Err(Failure::Tool(format!(
                        "the program changed since draft {id:?} was made (in the app, or by another assistant), or a change of yours to it was sent or answered. get_profile's changes and get_program, then send the edits again"
                    )));
                }
                chain = saved.edits;
                out.anew = saved.anew;
                out.groups.clone_from(&saved.groups);
                if edits.is_empty() {
                    out.edits = chain;
                    out.doc = saved.doc;
                    return Ok(out);
                }
                Some(Program::parse(&saved.doc).map_err(|e| Failure::Server(e.to_string()))?)
            } else {
                let made_for = ctx
                    .mcp
                    .db
                    .get_user(&saved.account)
                    .await?
                    .map(|u| u.name)
                    .unwrap_or_else(|| saved.account.clone());
                if setting {
                    return Err(Failure::Tool(format!(
                        "draft {id:?} was made for {made_for}, not {}. To set it for {made_for}, pass user: {made_for:?}; to use it for {}, simulate_program with this draft and user: {:?} first, then set the draft that gives",
                        user.name, user.name, user.name
                    )));
                }
                if !ctx.mcp.db.can_act_for(ctx.caller, &saved.account).await? {
                    return Err(Failure::Tool(format!(
                        "draft {id:?} was made for {made_for}, who no longer has your person as a friend"
                    )));
                }
                let made =
                    Program::parse(&saved.doc).map_err(|e| Failure::Server(e.to_string()))?;
                chain = None;
                out.anew = waiting.is_some();
                out.note = Some(format!(
                    "draft {id:?} was made for {made_for}: adapted to {}'s lifts and workouts",
                    user.name
                ));
                Some(schlift_core::program::adopt(&made, account))
            }
        }
        Some("program") => {
            chain = None;
            out.anew = waiting.is_some();
            let doc = match arguments.get("program") {
                Some(Value::String(s)) => serde_json::from_str(s)
                    .map_err(|e| Failure::Tool(format!("program is not JSON: {e}")))?,
                Some(v @ Value::Object(_)) => v.clone(),
                _ => {
                    return Err(Failure::Tool(
                        "program is an object, or its JSON as a string".into(),
                    ))
                }
            };
            let mut doc = doc;
            unmark(&mut doc);
            let doc = edit::complete(doc).to_string();
            if edits.is_empty() {
                out.doc = doc;
                return Ok(out);
            }
            Some(Program::parse(&doc).map_err(|e| {
                Failure::Tool(format!("program can't take edits until it reads: {e}"))
            })?)
        }
        Some("plan") => {
            let plan = string("plan")?;
            chain = None;
            let mut copy = standing.clone().into_owned();
            let mut call = Call::new(&mut copy, ctx.now, uuid::Uuid::new_v4().to_string());
            call.apply_library_plan(ApplyLibraryPlanRequest { plan_id: plan })
                .map_err(|e| Failure::Tool(format!("plan: {e} (list_library lists them)")))?;
            drop(call);
            Some((*copy.program).clone())
        }
        _ => {
            let from = people::resolve(&ctx.mcp.db, ctx.caller, arguments.get("from_user"), true)
                .await
                .map_err(|e| match e {
                    Failure::Tool(why) => Failure::Tool(format!("from_user: {why}")),
                    other => other,
                })?;
            let theirs = ctx
                .mcp
                .db
                .read_account(&from.id, |a| (*a.program).clone())
                .await?;
            out.anew = waiting.is_some();
            if from.id == user.id {
                Some(theirs)
            } else {
                chain = None;
                out.note = Some(format!(
                    "{}'s programme, adapted to {}'s lifts and workouts",
                    from.name, user.name
                ));
                Some(schlift_core::program::adopt(&theirs, account))
            }
        }
    };
    let current = base.as_ref().unwrap_or(&standing.program);
    if edits.is_empty() {
        out.edits = chain;
        if base.is_some() {
            out.doc = schlift_core::with_defaults(|| serde_json::to_string(current))?;
        }
        return Ok(out);
    }
    let groups = out.groups.as_ref().unwrap_or(&standing.muscle_groups);
    let (doc, groups) = edit::apply_all(current, groups, &edits).map_err(|e| {
        Failure::Tool(
            serde_json::to_string_pretty(&json!({
                "applied": 0,
                "changed": "nothing: edits apply all or none",
                "failed_edit": e.index,
                "path": e.path,
                "problem": e.message,
            }))
            .unwrap_or_default(),
        )
    })?;
    out.doc = doc.to_string();
    out.applied = edits.len();
    // A long list is a rewrite, not a person's words to answer.
    if current.small() && edits.len() <= 30 {
        let was = out.groups.as_ref().unwrap_or(&standing.muscle_groups);
        let same = edit::already_so(current, was, &edits);
        out.already_so = same
            .into_iter()
            .filter_map(|i| {
                let mut ops = ["set", "unset", "remove", "move"].into_iter();
                ops.find_map(|op| edits[i].get(op)?.as_str().map(str::to_string))
            })
            .collect();
    }
    // Too many together go as the programme they make.
    out.edits = chain
        .map(|mut all| {
            all.extend(edits);
            all
        })
        .filter(|all| all.len() <= edit::MAX_EDITS);
    if groups != account.muscle_groups {
        // A whole programme doesn't hold them: only edits change them.
        if out.edits.is_none() {
            return Err(Failure::Tool(
                "muscle groups aren't part of a programme, so they can't change together with a \
                 whole one (`program`, `plan`, a friend's `from_user`, or over 200 edits). Send \
                 the programme first; once it is accepted, send the `muscle_groups` edits on \
                 their own"
                    .into(),
            ));
        }
        out.groups = Some(groups);
    }
    Ok(out)
}
