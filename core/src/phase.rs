//! Where the programme's phases are: which one runs and which of its weeks
//! it is. Worked out when asked, from the last `PhaseStarted` and the
//! workouts started since, never folded: a week passes with the clock.
//!
//! A phase lasts its `weeks` in weeks trained: calendar weeks, Monday
//! first in the offset the phase was started in, with a workout started in
//! them. A week with none pauses the phases. After the last phase comes
//! the first again.
//!
//! A detour ("deload now") runs first, for its weeks trained or two
//! calendar weeks, whichever ends first; then the phases go on from where
//! they were, skipping the next deload (the detour was it).

use std::collections::BTreeSet;

use crate::account::Account;
use crate::events::PhaseResume;
use crate::program::{Phase, Program};

const DAY_MS: i64 = 24 * 3_600_000;

/// The most calendar weeks a detour runs.
const DETOUR_MOST_WEEKS: i64 = 2;

/// The phase running, and where in it.
#[derive(Clone, Debug, PartialEq)]
pub struct PhaseAt {
    pub phase: Phase,
    /// 1 in its first week.
    pub week: i32,
    /// A detour ("deload now"), not the phases in their order.
    pub detour: bool,
    /// The phase after this one; none after a deload run without phases.
    pub next: Option<Phase>,
}

/// The Monday-first week `at_ms` is in, `offset_seconds` east of UTC, as
/// a count of weeks (1970-01-01 was a Thursday).
fn week_of(at_ms: i64, offset_seconds: i32) -> i64 {
    // At the ends of i64 a time is whatever it saturates to.
    let day = at_ms
        .saturating_add(offset_seconds as i64 * 1000)
        .div_euclid(DAY_MS);
    (day + 3).div_euclid(7)
}

/// The programme's own deload, as a phase, for a programme with no phase
/// that deloads.
pub fn builtin_deload(program: &Program) -> Phase {
    Phase {
        id: String::new(),
        name: "Deload".into(),
        weeks: program.deload.weeks,
        scale: program.deload.scale,
        settings: Default::default(),
        lifts: Default::default(),
    }
}

/// What "deload now" runs: the programme's first phase that deloads, or
/// its own deload.
pub fn deload_phase(program: &Program) -> Phase {
    program
        .phases
        .iter()
        .find(|p| p.is_deload())
        .cloned()
        .unwrap_or_else(|| builtin_deload(program))
}

/// Where the phases are at `now_ms`; None when none runs: the programme
/// has none (and no deload was asked for) or they haven't been started.
pub fn at(account: &Account, program: &Program, now_ms: i64) -> Option<PhaseAt> {
    let phases = &program.phases;
    let start = account.phase_start.as_ref()?;
    if phases.is_empty() && start.started.resume.is_none() {
        return None;
    }
    let offset = start.started.utc_offset_seconds;
    let now_week = week_of(now_ms, offset);
    let start_week = week_of(start.at_ms, offset);
    // The weeks trained before this one: what has passed.
    let trained: BTreeSet<i64> = account
        .workouts
        .iter()
        .map(|r| r.workout.started_at_ms)
        .filter(|t| *t >= start.at_ms && *t <= now_ms)
        .map(|t| week_of(t, offset))
        .filter(|w| *w < now_week)
        .collect();
    let index_of = |id: &str| phases.iter().position(|p| p.id == id).unwrap_or(0);
    let mut passed = trained.len() as i32;

    // A detour first, then back.
    let (mut index, mut done, mut skip_deload) = match &start.started.resume {
        Some(PhaseResume {
            phase_id,
            weeks_done,
        }) => {
            let detour = match start.started.phase_id.as_str() {
                "" => builtin_deload(program),
                id => phases
                    .iter()
                    .find(|p| p.id == id)
                    .cloned()
                    .unwrap_or_else(|| builtin_deload(program)),
            };
            let cap = start_week + DETOUR_MOST_WEEKS;
            let in_detour = trained.iter().filter(|w| **w < cap).count() as i32;
            let used = in_detour.min(detour.weeks.max(1));
            if used < detour.weeks.max(1) && now_week < cap {
                return Some(PhaseAt {
                    phase: detour,
                    week: used + 1,
                    detour: true,
                    next: phases.get(index_of(phase_id)).cloned(),
                });
            }
            if phases.is_empty() {
                return None;
            }
            passed -= used;
            (index_of(phase_id), (*weeks_done).max(0), true)
        }
        None => (index_of(&start.started.phase_id), 0, false),
    };

    // On through the phases, a whole phase at a time.
    let mut guard = 0;
    loop {
        let phase = &phases[index];
        if skip_deload && phase.is_deload() && done == 0 && phases.len() > 1 {
            skip_deload = false;
            index = (index + 1) % phases.len();
            continue;
        }
        let weeks = phase.weeks.max(1);
        if done + passed < weeks {
            break;
        }
        passed -= weeks - done;
        done = 0;
        if phase.is_deload() {
            skip_deload = false;
        }
        index = (index + 1) % phases.len();
        guard += 1;
        // A long history over short phases: go round whole cycles at once.
        if guard > phases.len() * 4 {
            let cycle: i32 = phases.iter().map(|p| p.weeks.max(1)).sum();
            passed %= cycle.max(1);
            guard = 0;
        }
    }
    let mut next = (index + 1) % phases.len();
    if skip_deload && phases[next].is_deload() && phases.len() > 1 {
        next = (next + 1) % phases.len();
    }
    Some(PhaseAt {
        phase: phases[index].clone(),
        week: done + passed + 1,
        detour: false,
        next: Some(phases[next].clone()),
    })
}

/// What taking away the phase the phases are counted from (the last
/// started, or the one a deload returns to) does once `next` replaces the
/// account's program: without a step, they'd go back to the first.
#[derive(Clone, Debug, PartialEq)]
pub enum Restart {
    /// Run on from this phase now: the one running if `next` keeps it,
    /// else the next of the old order that it keeps.
    From(String),
    /// A deload is running and keeps running; after it the phases start
    /// from the first of `next` (re-recording the deload would start its
    /// weeks again).
    AfterDeload,
}

/// [Restart] for `next`, or None when where they are survives the change
/// (or there were no phases to be in).
pub fn restart_after(account: &Account, next: &Program, now_ms: i64) -> Option<Restart> {
    let start = account.phase_start.as_ref()?;
    let old = &account.program.phases;
    if old.is_empty() || next.phases.is_empty() {
        return None;
    }
    let keeps = |id: &str| next.phases.iter().any(|p| p.id == id);
    let counted_from = match &start.started.resume {
        Some(resume) => resume.phase_id.as_str(),
        None => start.started.phase_id.as_str(),
    };
    if keeps(counted_from) {
        return None;
    }
    let at = at(account, &account.program, now_ms)?;
    if at.detour {
        return Some(Restart::AfterDeload);
    }
    let running = at.phase.id;
    if keeps(&running) {
        return Some(Restart::From(running));
    }
    let from = old.iter().position(|p| p.id == running).unwrap_or(0);
    (1..=old.len())
        .map(|k| &old[(from + k) % old.len()].id)
        .find(|id| keeps(id))
        .or(next.phases.first().map(|p| &p.id))
        .map(|id| Restart::From(id.clone()))
}

/// [restart_after], said: what a program change does to where the phases
/// are, for the one making it to see before it's set.
pub fn restart_problem(
    account: &Account,
    next: &Program,
    now_ms: i64,
) -> Option<crate::program::Problem> {
    let name = |id: &str| {
        next.phases
            .iter()
            .find(|p| p.id == id)
            .map_or(id.to_string(), |p| p.name.clone())
    };
    let message = match restart_after(account, next, now_ms)? {
        Restart::From(id) => format!(
            "this takes away the phase the phases are counted from; they run on from {}, its first week",
            name(&id)
        ),
        Restart::AfterDeload => format!(
            "this takes away the phase the deload running returns to; after it, the phases start from {}",
            next.phases.first().map_or(String::new(), |p| p.name.clone())
        ),
    };
    Some(crate::program::Problem {
        path: "phases".into(),
        message,
        error: false,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::account::PhaseStart;
    use crate::events::PhaseStarted;
    use crate::history::WorkoutRecord;
    use crate::pb::Workout;
    use std::sync::Arc;

    const WEEK: i64 = 7 * DAY_MS;
    /// A Monday, noon UTC.
    const MONDAY: i64 = 1_767_614_400_000;

    fn program() -> Program {
        let mut p = (*Program::builtin()).clone();
        let phase = |id: &str, weeks: i32, scale: f32| Phase {
            id: id.into(),
            name: id.into(),
            weeks,
            scale,
            settings: Default::default(),
            lifts: Default::default(),
        };
        p.phases = vec![
            phase("volume", 2, 1.0),
            phase("strength", 2, 1.0),
            phase("deload", 1, 0.6),
        ];
        p
    }

    fn account(started: PhaseStarted, at_ms: i64, trained: &[i64]) -> Account {
        Account {
            phase_start: Some(PhaseStart { at_ms, started }),
            workouts: trained
                .iter()
                .map(|t| {
                    Arc::new(WorkoutRecord {
                        workout: Workout {
                            started_at_ms: *t,
                            ..Default::default()
                        },
                        ..Default::default()
                    })
                })
                .collect(),
            ..Default::default()
        }
    }

    fn start(id: &str) -> PhaseStarted {
        PhaseStarted {
            phase_id: id.into(),
            ..Default::default()
        }
    }

    fn where_(a: &Account, now: i64) -> (String, i32) {
        let at = at(a, &program(), now).expect("phases run");
        (at.phase.id, at.week)
    }

    #[test]
    fn weeks_trained_move_it_and_weeks_off_pause_it() {
        assert_eq!(MONDAY.div_euclid(DAY_MS).rem_euclid(7), 4, "a Monday");
        let a = account(start("volume"), MONDAY, &[MONDAY, MONDAY + WEEK]);
        assert_eq!(where_(&a, MONDAY + DAY_MS), ("volume".into(), 1));
        assert_eq!(where_(&a, MONDAY + WEEK), ("volume".into(), 2));
        assert_eq!(where_(&a, MONDAY + 2 * WEEK), ("strength".into(), 1));
        // Nothing trained since: still there a month on.
        assert_eq!(where_(&a, MONDAY + 6 * WEEK), ("strength".into(), 1));
    }

    #[test]
    fn it_wraps_round() {
        let weeks: Vec<i64> = (0..5).map(|w| MONDAY + w * WEEK).collect();
        let a = account(start("volume"), MONDAY, &weeks);
        assert_eq!(where_(&a, MONDAY + 4 * WEEK), ("deload".into(), 1));
        assert_eq!(where_(&a, MONDAY + 5 * WEEK), ("volume".into(), 1));
    }

    #[test]
    fn a_detour_runs_then_returns_skipping_the_next_deload() {
        let started = PhaseStarted {
            phase_id: "deload".into(),
            utc_offset_seconds: 0,
            resume: Some(PhaseResume {
                phase_id: "strength".into(),
                weeks_done: 1,
            }),
        };
        let a = account(started, MONDAY, &[MONDAY, MONDAY + WEEK, MONDAY + 2 * WEEK]);
        let now = at(&a, &program(), MONDAY + DAY_MS).unwrap();
        assert!(now.detour);
        assert_eq!(now.phase.id, "deload");
        assert_eq!(now.next.map(|p| p.id).as_deref(), Some("strength"));
        assert_eq!(where_(&a, MONDAY + WEEK), ("strength".into(), 2));
        // Strength's last week done: the deload is skipped, the detour was it.
        assert_eq!(where_(&a, MONDAY + 2 * WEEK), ("volume".into(), 1));
    }

    #[test]
    fn a_detour_ends_after_two_calendar_weeks_trained_or_not() {
        let started = PhaseStarted {
            phase_id: "".into(),
            utc_offset_seconds: 0,
            resume: Some(PhaseResume {
                phase_id: "volume".into(),
                weeks_done: 0,
            }),
        };
        let mut p = program();
        p.phases.retain(|ph| !ph.is_deload());
        let a = account(started.clone(), MONDAY, &[]);
        let now = at(&a, &p, MONDAY).unwrap();
        assert!(now.detour && now.phase.scale < 1.0);
        let later = at(&a, &p, MONDAY + 2 * WEEK).unwrap();
        assert_eq!((later.phase.id.as_str(), later.detour), ("volume", false));
        // Without phases, a deload runs alone, then nothing does.
        p.phases.clear();
        assert!(at(&a, &p, MONDAY).is_some_and(|now| now.detour && now.next.is_none()));
        assert_eq!(at(&a, &p, MONDAY + 2 * WEEK), None);
    }

    #[test]
    fn weeks_are_the_phone_s() {
        // Sunday 23:00 UTC is Monday 01:00 at UTC+2: a new week there.
        let sunday_late = MONDAY + 6 * DAY_MS + 11 * 3_600_000;
        assert_eq!(week_of(sunday_late, 0), week_of(MONDAY, 0));
        assert_eq!(week_of(sunday_late, 2 * 3600), week_of(MONDAY, 0) + 1);
    }
}
