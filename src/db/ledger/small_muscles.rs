//! `schlift ledger small-muscles <copy>`: what counting every account's sets
//! by small muscles would do to it, read from a copy of a data folder with
//! nothing in it migrated or written. For each account by its id: each
//! muscle group in the week to their last set, before and after; their
//! weeks in a row and their achievements; what Home would suggest; and how
//! everything of their own was read, for a person to look over.

use std::collections::{BTreeMap, BTreeSet};
use std::fmt::Write as _;
use std::path::Path;

use schlift_core::account::Account;
use schlift_core::api::View;
use schlift_core::events::{Event, Fact};
use schlift_core::gym_stats::{Known, Training, WEEK_MET};
use schlift_core::muscles::MuscleGroup;
use schlift_core::program::before::{converted, muscles_of, Converted};
use schlift_core::program::{catalogue, check, same_name, Program};
use schlift_core::volume::weekly_sets;

use super::cli::saved_accounts;
use crate::db::DbResult;

/// `account` once its sets are counted for small muscles: what the first
/// fact of the new kinds does to one, and what every account's fold does
/// once `SMALL_MUSCLES` is true.
fn small(account: &Account) -> Result<Account, String> {
    let mut after = account.clone();
    let ordered = Event {
        seq: i64::MAX,
        id: "small-muscles-dry-run".into(),
        at_ms: 0,
        fact: Fact::MuscleGroupsOrdered(Default::default()),
    };
    after.apply(&ordered).map_err(|e| e.to_string())?;
    Ok(after)
}

/// How a programme's own things were read.
fn read_as(account: &Account) -> Converted {
    let builtin = Program::builtin_before();
    let document = account.programs.last().map_or(&builtin, |v| &v.program);
    converted(document, &account.program)
}

pub async fn dry_run(copy: &Path) -> DbResult<String> {
    let mut out = String::new();
    let mut counts: BTreeMap<&str, usize> = BTreeMap::new();
    for saved in saved_accounts(copy).await? {
        let user = saved.user;
        let _ = writeln!(out, "{user}");
        let account = match saved.account {
            Ok(account) => account,
            Err(e) => {
                *counts.entry("don't read").or_default() += 1;
                let _ = writeln!(out, "  DOESN'T READ: {e}\n");
                continue;
            }
        };
        if account.program.small() {
            *counts.entry("already count so").or_default() += 1;
            let _ = writeln!(out, "  already counts by small muscles\n");
            continue;
        }
        *counts.entry("would change").or_default() += 1;
        match small(&account) {
            Ok(after) => {
                let (said, look) = compared(&account, &after);
                *counts.entry("things to LOOK AT").or_default() += look;
                out.push_str(&said);
            }
            Err(e) => {
                *counts.entry("things to LOOK AT").or_default() += 1;
                let _ = writeln!(out, "  LOOK AT: doesn't convert: {e}");
            }
        }
        out.push('\n');
    }
    let counts: Vec<String> = counts
        .iter()
        .map(|(what, n)| format!("{what}: {n}"))
        .collect();
    let _ = writeln!(out, "{}", counts.join(", "));
    Ok(out)
}

/// When their last set ended, unix ms.
fn last_set_ms(account: &Account) -> i64 {
    let sets = account.workouts.iter().flat_map(|w| &w.completed_sets);
    sets.map(|s| s.ended_at_ms).max().unwrap_or(0)
}

/// The groups of `after` that show what the programme's group `key` did.
fn became<'a>(key: &str, read: &Converted, after: &'a Account) -> Vec<&'a MuscleGroup> {
    let own = read.own_groups.iter().find(|g| g.key == key);
    let all = after.muscle_groups.iter();
    if let Some(own) = own {
        return all.filter(|g| g.id == own.id).collect();
    }
    if after.muscle_groups.get(key).is_some() {
        return all.filter(|g| g.id == key).collect();
    }
    let muscles = muscles_of(key).unwrap_or_default();
    all.filter(|g| g.muscles.iter().all(|m| muscles.contains(m)))
        .collect()
}

/// What is different, and how many things of it someone should look at.
fn compared(before: &Account, after: &Account) -> (String, usize) {
    let mut out = String::new();
    let mut look = 0;
    let read = read_as(before);
    if before.programs.is_empty() {
        out.push_str("  never set a programme: plans by the one built in\n");
    }
    let mut look_at = |out: &mut String, what: String| {
        look += 1;
        let _ = writeln!(out, "  LOOK AT {what}");
    };
    for p in check(&after.program).iter().filter(|p| p.error) {
        look_at(&mut out, format!("{}: {}", p.path, p.message));
    }
    for (path, message) in after.muscle_groups.problems() {
        look_at(&mut out, format!("{path}: {message}"));
    }
    week(&mut out, before, after, &read);
    gym(&mut out, before, after, &mut look_at);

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
    for (muscle, hours) in &read.hours {
        let apps = catalogue::muscle(muscle).map_or(0, |m| m.recovery_hours);
        let _ = writeln!(
            out,
            "  recovery of {muscle}: {hours} h, theirs (the app's {apps})"
        );
    }
    for e in after.program.exercises.iter().filter(|e| !e.builtin) {
        let _ = writeln!(out, "  their {:?} ({}): {:?}", e.name, e.key, e.trains);
        let same = catalogue::exercises()
            .iter()
            .find(|b| same_name(&b.name, &e.name));
        if let Some(b) = same {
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
    (out, look)
}

/// Each group in the week to their last set.
fn week(out: &mut String, before: &Account, after: &Account, read: &Converted) {
    let ended = last_set_ms(before);
    if ended == 0 {
        out.push_str("  no sets done\n");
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
        for g in became(&m.key, read, after) {
            let done = g.completion(&after.program, &is);
            let mark = if (part >= 1.0) == (done >= WEEK_MET) {
                ""
            } else {
                " *"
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
        let _ = writeln!(out, "    suggested then: {was:?} -> {is:?}");
    }
}

/// Weeks in a row and achievements: nobody should lose one they have.
fn gym(
    out: &mut String,
    before: &Account,
    after: &Account,
    look_at: &mut impl FnMut(&mut String, String),
) {
    let now = last_set_ms(before) + 1;
    let page = |a: &Account| Training::new(a, now, 0).page(&Known::default());
    let (was, is) = (page(before), page(after));
    if was.muscle_streak_weeks != is.muscle_streak_weeks {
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
    for lost in was.difference(&is) {
        look_at(out, format!("achievement {lost}: LOST"));
    }
    for new in is.difference(&was) {
        look_at(out, format!("achievement {new}: earned by the change"));
    }
}
