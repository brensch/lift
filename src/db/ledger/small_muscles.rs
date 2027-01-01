//! `schlift ledger small-muscles <copy>`: what counting every account's sets
//! by small muscles would do to it, read from a copy of a data folder with
//! nothing in it migrated or written. Each account is folded, and then told
//! that it counts so, as a switched server tells it
//! (`ServerDb::switch_to_small_muscles`). For each account by its id: each
//! muscle group in the week to their last set, before and after; their
//! weeks in a row and their achievements; what Home would suggest; and how
//! everything of their own was read, for a person to look over.

use std::collections::{BTreeMap, BTreeSet};
use std::fmt::Write as _;
use std::path::Path;

use schlift_core::account::Account;
use schlift_core::api::{Call, View};
use schlift_core::events::{Event, Fact};
use schlift_core::gym_stats::{week_met, Known, Training};
use schlift_core::muscles::MuscleGroup;
use schlift_core::pb::{EditProgramRequest, SetProgramRequest};
use schlift_core::program::before::{converted, muscles_of, Converted};
use schlift_core::program::stored::StoredExercise;
use schlift_core::program::{catalogue, same_name, Program};
use schlift_core::volume::weekly_sets;

use super::cli::{accounts_files, events_in, without_state};
use crate::db::{DbResult, ServerDb};

/// `account` once it is told that it counts by small muscles.
fn told(account: &Account) -> Result<Account, String> {
    let mut told = account.clone();
    let says = Event {
        seq: i64::MAX,
        id: "small-muscles-dry-run".into(),
        at_ms: crate::time::now_ms(),
        fact: Fact::MuscleGroupsOrdered(Default::default()),
    };
    told.apply(&says).map_err(|e| e.to_string())?;
    Ok(told)
}

/// Why an edit to `account`'s programme, made as an app makes it, would be
/// refused; nothing when it wouldn't. Nothing is written: it is made to a
/// copy.
fn edit_refused(account: &Account) -> Vec<String> {
    let mut account = account.clone();
    let rest = 60 + (account.program.defaults.rest_seconds + 1) % 100;
    let small = account.program.small();
    let mut whole = (*account.program).clone();
    whole.defaults.rest_seconds = rest;
    let mut call = Call::new(&mut account, crate::time::now_ms(), "trial");
    let said = if small {
        let edit = serde_json::json!({ "set": "defaults.rest_seconds", "value": rest });
        let edit = EditProgramRequest {
            edits_json: vec![edit.to_string()],
            check: false,
        };
        call.edit_program(edit).map(|out| {
            let wrong = out.problems.into_iter().filter(|p| p.error);
            wrong
                .map(|p| format!("{}: {}", p.path, p.message))
                .collect()
        })
    } else {
        let set = SetProgramRequest {
            program_json: whole.to_json(),
            ..Default::default()
        };
        call.set_program(set).map(|out| {
            let wrong = out.problems.into_iter().filter(|p| p.error);
            wrong
                .map(|p| format!("{}: {}", p.path, p.message))
                .collect()
        })
    };
    said.unwrap_or_else(|e| vec![e.to_string()])
}

/// How a programme's own things were read.
fn read_as(account: &Account) -> Converted {
    let builtin = Program::builtin_before();
    let document = account.programs.last().map_or(&builtin, |v| &v.program);
    converted(document, &account.program)
}

/// What there is of each thing over all accounts, by what it is: no names in
/// it, so it can be shown to anyone.
#[derive(Default)]
struct Totals(BTreeMap<&'static str, usize>);

impl Totals {
    fn add(&mut self, what: &'static str, n: usize) {
        *self.0.entry(what).or_default() += n;
    }

    fn lines(&self) -> String {
        let all = TOTALS.iter().map(|what| {
            let n = self.0.get(what).copied().unwrap_or(0);
            format!("  {what}: {n}\n")
        });
        all.collect()
    }
}

const READ: &str = "accounts read";
const UNREADABLE: &str = "accounts that don't read or convert";
const ALREADY: &str = "accounts that count so already";
const NO_STATE: &str = "users with no saved state (they never recorded anything)";
const NO_STATE_EVENTS: &str = "of those, with events all the same (should be 0)";
const NO_SETS: &str = "accounts with no sets done";
const MET_BEFORE: &str = "groups on Home met before and not now";
const MET_NOW: &str = "groups on Home met now and not before";
const MET_BOTH: &str = "groups on Home met by both";
const STREAK: &str = "accounts whose weeks in a row change";
const LOST: &str = "achievements lost";
const EARNED: &str = "achievements earned";
const SUGGESTED: &str = "accounts whose suggestion changes";
const CHANGED: &str = "built-in exercises whose muscles they changed";
const DETAILS: &str = "built-in exercises they changed anything else of";
const OWN: &str = "exercises of their own";
const OWN_LIGHT: &str = "of those, under half a set for every muscle";
const OWN_NAMED: &str = "of those, called what a built-in one is";
const OWN_GROUPS: &str = "groups of their own";
const HOURS: &str = "muscles with recovery hours they set";
const STUCK: &str = "accounts whose programme can't be changed now, before the switch";
const LOOK: &str = "things to LOOK AT";

/// In the order they are said.
const TOTALS: [&str; 22] = [
    READ,
    UNREADABLE,
    ALREADY,
    NO_STATE,
    NO_STATE_EVENTS,
    NO_SETS,
    MET_BEFORE,
    MET_NOW,
    MET_BOTH,
    STREAK,
    LOST,
    EARNED,
    SUGGESTED,
    CHANGED,
    DETAILS,
    OWN,
    OWN_LIGHT,
    OWN_NAMED,
    OWN_GROUPS,
    HOURS,
    STUCK,
    LOOK,
];

/// `schlift ledger switch <copy>`: the switch itself, made on a copy of a
/// data folder as a switched server makes it after it starts: how long it
/// took, how many accounts were told, and each that wasn't, or that can't be
/// edited after, with why. It writes to what it is given, so never the
/// folder this server runs on (`data_dir`).
pub async fn rehearse(data_dir: &Path, copy: &Path) -> DbResult<String> {
    let copy = copy.canonicalize()?;
    if data_dir.canonicalize().is_ok_and(|live| live == copy) {
        return Err("that is the data folder in use: give a copy of it".into());
    }
    let db = ServerDb::new_in_dir(&copy).await?;
    let started = std::time::Instant::now();
    let done = db.switch_to_small_muscles().await?;
    let took = started.elapsed();
    let started = std::time::Instant::now();
    let corrected = db.correct_programs().await?;
    let corrected_in = started.elapsed();
    let users: Vec<String> = sqlx::query_scalar("SELECT id FROM users ORDER BY id")
        .fetch_all(&db.read_pool)
        .await?;
    let (mut counted, mut wrong) = (0, Vec::new());
    for user in &users {
        let read = db.read_account(user, |a| (a.edited_small, edit_refused(a)));
        match read.await {
            Ok((small, problems)) => {
                counted += usize::from(small);
                wrong.extend(problems.into_iter().map(|p| format!("{user}: {p}")));
            }
            Err(e) => wrong.push(format!("{user}: doesn't read: {e}")),
        }
    }
    let mut out = format!(
        "told {} accounts in {:.1}s ({} told before); put {corrected} programmes right in {:.1}s\n\
         {counted} of {} accounts count by small muscles, {} left\n",
        done.told,
        took.as_secs_f32(),
        done.already,
        corrected_in.as_secs_f32(),
        users.len(),
        users.len() - counted,
    );
    for (user, why) in &done.left {
        let _ = writeln!(out, "not told: {user}: {why}");
    }
    for line in &wrong {
        let _ = writeln!(out, "wrong: {line}");
    }
    // An account that can't be written would hold this up for ever too.
    if done.left.is_empty() {
        db.ledger.shut_down().await?;
    }
    Ok(out)
}

pub async fn dry_run(copy: &Path) -> DbResult<String> {
    let mut out = String::new();
    let mut totals = Totals::default();
    let (without, with_events) = without_state(copy).await?;
    totals.add(NO_STATE, without);
    totals.add(NO_STATE_EVENTS, with_events);
    for (user, files) in accounts_files(copy).await? {
        let _ = writeln!(out, "{user}");
        let events = match events_in(copy, &user, &files) {
            Ok(events) => events,
            Err(e) => {
                totals.add(UNREADABLE, 1);
                let _ = writeln!(out, "  LOOK AT: DOESN'T READ: {e}\n");
                continue;
            }
        };
        let before = Account::fold_without_heart_rate(&events);
        if before.edited_small {
            totals.add(ALREADY, 1);
            let _ = writeln!(out, "  already counts by small muscles\n");
            continue;
        }
        totals.add(READ, 1);
        let after = match told(&before) {
            Ok(after) => after,
            Err(e) => {
                totals.add(UNREADABLE, 1);
                let _ = writeln!(out, "  LOOK AT: doesn't convert: {e}\n");
                continue;
            }
        };
        out.push_str(&compared(&before, &after, &mut totals));
        out.push('\n');
    }
    let _ = write!(out, "TOTALS\n{}", totals.lines());
    Ok(out)
}

/// When their last set ended, unix ms.
fn last_set_ms(account: &Account) -> i64 {
    let sets = account.workouts.iter().flat_map(|w| &w.completed_sets);
    sets.map(|s| s.ended_at_ms).max().unwrap_or(0)
}

/// The groups of `after` that show what the programme's group `key` did.
fn became<'a>(
    document: &Program,
    key: &str,
    read: &Converted,
    after: &'a Account,
) -> Vec<&'a MuscleGroup> {
    let own = read.own_groups.iter().find(|g| g.key == key);
    let all = after.muscle_groups.iter();
    if let Some(own) = own {
        return all.filter(|g| g.id == own.id).collect();
    }
    if after.muscle_groups.get(key).is_some() {
        return all.filter(|g| g.id == key).collect();
    }
    let muscles = muscles_of(document, key).unwrap_or_default();
    all.filter(|g| g.muscles.iter().all(|m| muscles.contains(m)))
        .collect()
}

/// What is different, with what someone should look at marked so.
fn compared(before: &Account, after: &Account, totals: &mut Totals) -> String {
    let mut out = String::new();
    let mut look = 0;
    let read = read_as(before);
    if before.programs.is_empty() {
        out.push_str("  never set a programme: plans by the one built in\n");
    }
    let mut stuck = edit_refused(before);
    // The apps out now refuse every change while one is missing.
    let lost = before.exercises_lost();
    stuck.extend(
        lost.iter()
            .map(|key| format!("{key:?} is done and missing")),
    );
    totals.add(STUCK, usize::from(!stuck.is_empty()));
    for why in stuck {
        let _ = writeln!(out, "  can't be changed now: {why}");
    }
    let mut look_at = |out: &mut String, what: String| {
        look += 1;
        let _ = writeln!(out, "  LOOK AT {what}");
    };
    for why in edit_refused(after) {
        look_at(&mut out, format!("can't be changed after: {why}"));
    }
    for (path, message) in after.muscle_groups.problems() {
        look_at(&mut out, format!("{path}: {message}"));
    }
    week(&mut out, before, after, &read, totals);
    gym(&mut out, before, after, &mut look_at, totals);

    for g in &read.own_groups {
        let how = if g.by_name {
            "by its name"
        } else {
            "by where it was filed"
        };
        let muscles = g.muscles.join(", ");
        let said = format!("their group {:?} is {} {how}: {muscles}", g.name, g.id);
        if g.by_name {
            let _ = writeln!(out, "  {said}");
        } else {
            look_at(&mut out, said);
        }
    }
    for key in &read.own_by_name {
        look_at(
            &mut out,
            format!("exercises[{key}]: one of the app's by key, not by name; kept as theirs"),
        );
    }
    for key in &read.changed_muscles {
        let trains = after.program.exercise(key).map(|e| &e.trains);
        let apps = catalogue::exercise(key).map(|e| &e.trains);
        look_at(
            &mut out,
            format!("exercises[{key}]: they changed its muscles; {apps:?} is now {trains:?}"),
        );
    }
    let details = after.program.exercises.iter().filter(|e| e.builtin);
    for e in details {
        let Some(apps) = catalogue::exercise(&e.key) else {
            continue;
        };
        let mut fields = StoredExercise::between(apps, e);
        fields.trains = None;
        let said = serde_json::to_value(&fields).unwrap_or_default();
        let fields = said.as_object().into_iter().flatten();
        let fields: Vec<&str> = fields
            .map(|(field, _)| field.as_str())
            .filter(|field| !["key", "builtin"].contains(field))
            .collect();
        if !fields.is_empty() {
            totals.add(DETAILS, 1);
            let _ = writeln!(
                out,
                "  exercises[{}]: their own {}",
                e.key,
                fields.join(", ")
            );
        }
    }
    totals.add(CHANGED, read.changed_muscles.len());
    totals.add(OWN_GROUPS, read.own_groups.len());
    totals.add(HOURS, read.hours.len());
    for (muscle, hours) in &read.hours {
        let apps = catalogue::muscle(muscle).map_or(0, |m| m.recovery_hours);
        let _ = writeln!(
            out,
            "  recovery of {muscle}: {hours} h, theirs (the app's {apps})"
        );
    }
    for e in after.program.exercises.iter().filter(|e| !e.builtin) {
        let _ = writeln!(out, "  their {:?} ({}): {:?}", e.name, e.key, e.trains);
        totals.add(OWN, 1);
        if !e.trains.values().any(|amount| *amount >= 0.5) {
            totals.add(OWN_LIGHT, 1);
        }
        let same = catalogue::exercises()
            .iter()
            .find(|b| same_name(&b.name, &e.name));
        if let Some(b) = same {
            totals.add(OWN_NAMED, 1);
            look_at(
                &mut out,
                format!(
                    "exercises[{}]: the app now has {:?} too ({})",
                    e.key, b.name, b.key
                ),
            );
        }
        if e.trains.is_empty() {
            look_at(&mut out, format!("exercises[{}]: works no muscle", e.key));
        }
    }
    totals.add(LOOK, look);
    out
}

/// Each group in the week to their last set.
fn week(
    out: &mut String,
    before: &Account,
    after: &Account,
    read: &Converted,
    totals: &mut Totals,
) {
    let ended = last_set_ms(before);
    if ended == 0 {
        out.push_str("  no sets done\n");
        totals.add(NO_SETS, 1);
        return;
    }
    let now = ended + 1;
    let was = weekly_sets(&before.program, &before.workouts, now);
    let is = weekly_sets(&after.program, &after.workouts, now);
    let _ = writeln!(
        out,
        "  the week to their last set, of its target (* met by one count only)"
    );
    for m in &before.program.muscles {
        let sets = was.get(&m.key).copied().unwrap_or(0.0);
        let low = before.program.band(&m.key).0;
        let part = if low > 0 {
            (sets / low as f32).min(1.0)
        } else {
            1.0
        };
        for g in became(&before.program, &m.key, read, after) {
            let done = g.completion(&after.program, &is);
            let met = match (part >= 1.0, week_met(done)) {
                (true, true) => MET_BOTH,
                (true, false) => MET_BEFORE,
                (false, true) => MET_NOW,
                (false, false) => "",
            };
            if g.on_home && !met.is_empty() {
                totals.add(met, 1);
            }
            let mark = if [MET_BEFORE, MET_NOW].contains(&met) {
                " *"
            } else {
                ""
            };
            let home = if m.tracked { "" } else { " (not on Home)" };
            let _ = writeln!(
                out,
                "    {:<14} {sets:>6.2} sets {:>4.0}% -> {:<12} {:>4.0}%{mark}{home}",
                m.key,
                part * 100.0,
                g.id,
                done * 100.0,
            );
        }
    }
    let suggested = |a: &Account| {
        let id = View::new(a, now).home().suggested_template_id;
        a.program
            .workout(&id)
            .map_or(String::new(), |w| w.name.clone())
    };
    let (was, is) = (suggested(before), suggested(after));
    if was != is {
        totals.add(SUGGESTED, 1);
        let _ = writeln!(out, "    suggested then: {was:?} -> {is:?}");
    }
}

/// Weeks in a row and achievements: nobody should lose one they have.
fn gym(
    out: &mut String,
    before: &Account,
    after: &Account,
    look_at: &mut impl FnMut(&mut String, String),
    totals: &mut Totals,
) {
    let now = last_set_ms(before) + 1;
    let page = |a: &Account| Training::new(a, now, 0).page(&Known::default());
    let (was, is) = (page(before), page(after));
    if was.muscle_streak_weeks != is.muscle_streak_weeks {
        totals.add(STREAK, 1);
        look_at(
            out,
            format!(
                "weeks in a row with every muscle: {} -> {}",
                was.muscle_streak_weeks, is.muscle_streak_weeks
            ),
        );
    }
    let earned = |p: &schlift_core::pb::GymStats| -> BTreeSet<String> {
        let all = p.achievements.iter().filter(|a| a.earned_at_ms > 0);
        all.map(|a| a.key.clone()).collect()
    };
    let (was, is) = (earned(&was), earned(&is));
    totals.add(LOST, was.difference(&is).count());
    totals.add(EARNED, is.difference(&was).count());
    for lost in was.difference(&is) {
        look_at(out, format!("achievement {lost}: LOST"));
    }
    for new in is.difference(&was) {
        look_at(out, format!("achievement {new}: earned by the change"));
    }
}
