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
        let digest = Sha256::digest(format!("{account}\n{base}\n{doc}").as_bytes());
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

/// What a draft was made from: a digest of the program as it stood, and
/// the sender's change to it that waited, if one did.
pub(super) fn base_of(program: &Program, waiting: &str) -> String {
    use sha2::{Digest, Sha256};
    let json = serde_json::to_string(program).unwrap_or_default();
    Sha256::digest(format!("{json}{waiting}").as_bytes())
        .iter()
        .map(|b| format!("{b:02x}"))
        .collect()
}

/// The draft a tool was given, as a whole document.
#[derive(Default)]
pub(in crate::mcp) struct Drafted {
    /// The document; empty: the current program, unchanged.
    pub doc: String,
    /// How many edits applied.
    pub applied: usize,
    /// A library plan alone, with no edits: put on as the phone does.
    pub plan: Option<String>,
    /// Said beside the answer: where it came from, when not the obvious.
    pub note: Option<String>,
    /// The edits that make it of the account's programme, when they alone
    /// do: what a change is sent as, so it lands on the programme as it is
    /// when they say yes.
    pub(super) edits: Option<Vec<Value>>,
    /// The sender's programme change that waits, which this one takes the
    /// place of; empty: none.
    pub(super) replacing: String,
    /// It starts again, leaving out what that one does.
    pub(super) anew: bool,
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
    let waiting = waiting_program(ctx, user, account);
    let mut out = Drafted {
        replacing: waiting.as_ref().map_or_else(String::new, |w| w.id.clone()),
        ..Default::default()
    };
    // What they have, with the sender's waiting change made to it.
    let mut standing = std::borrow::Cow::Borrowed(account);
    let mut chain = Some(Vec::new());
    if let (Some(w), None | Some("plan")) = (&waiting, given.first().copied()) {
        standing.to_mut().program = w.program.clone().map(ProgramRef::new).map_err(|e| {
            Failure::Tool(format!(
                "your programme change {} is still waiting, and no longer fits their programme ({e}). Start again from what they have, in its place: from_user \"{}\" with every edit you still want",
                w.id,
                if user.me { "me" } else { &user.id }
            ))
        })?;
        chain.clone_from(&w.edits);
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
                if saved.base != base_of(&account.program, &out.replacing) {
                    return Err(Failure::Tool(format!(
                        "the program changed since draft {id:?} was made (in the app, or by another assistant), or a change of yours to it was sent or answered. get_profile's changes and get_program, then send the edits again"
                    )));
                }
                chain = saved.edits;
                out.anew = saved.anew;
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
                        "draft {id:?} was made for {made_for}, who no longer lets your person in"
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
            call.apply_library_plan(ApplyLibraryPlanRequest {
                plan_id: plan.clone(),
            })
            .map_err(|e| Failure::Tool(format!("plan: {e} (list_library lists them)")))?;
            drop(call);
            if edits.is_empty() {
                out.plan = Some(plan);
            }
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
    let doc = edit::apply(current, &edits).map_err(|e| {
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
    // Too many together go as the programme they make.
    out.edits = chain
        .map(|mut all| {
            all.extend(edits);
            all
        })
        .filter(|all| all.len() <= edit::MAX_EDITS);
    Ok(out)
}

/// The programme change this assistant has waiting on an account, and the
/// programme it makes (or why it no longer can).
struct Waiting {
    id: String,
    program: Result<Program, schlift_core::account::CoreError>,
    /// As `Drafted::edits`.
    edits: Option<Vec<Value>>,
}

fn waiting_program(ctx: &Ctx<'_>, user: &User, account: &Account) -> Option<Waiting> {
    if at_once::applies(ctx.mcp, user) {
        return None;
    }
    let from = format!("person:{}", ctx.caller);
    let change = View::new(account, ctx.now).waiting_program(&from, ctx.client)?;
    let (program, edits) = change.program_over(&account.program)?;
    Some(Waiting {
        id: change.id.clone(),
        program,
        edits: (!edits.is_empty()).then(|| edits.to_vec()),
    })
}
