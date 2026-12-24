//! The last change the person made to the workout under way, for the app to
//! offer to take back: none once it can't be whole.

use super::*;
use crate::account::{Account, ProgramVersion};
use crate::ids::derived_id;
use crate::pb::{LastChange, LastChangeKind as Kind, ProposedSet, SetRole};

/// Whether a fact changes what the workout is to be, not what was done.
fn plans(fact: &Fact) -> bool {
    matches!(
        fact,
        Fact::ExercisesAdded(_)
            | Fact::ExerciseAdjusted(_)
            | Fact::ExerciseRemoved(_)
            | Fact::ExercisesReordered(_)
            | Fact::SetsPlanned(_)
            | Fact::ExercisesGrouped(_)
            | Fact::ExercisesUngrouped(_)
            | Fact::WarmupsSkipped(_)
    )
}

/// The events of one call, first to last: the ids after the first derive
/// from it.
fn calls(since: &[Event]) -> Vec<&[Event]> {
    let mut calls = Vec::new();
    let mut from = 0;
    for at in 1..=since.len() {
        let goes_on = since
            .get(at)
            .is_some_and(|e| e.id == derived_id(&since[from].id, at - from));
        if !goes_on {
            calls.push(&since[from..at]);
            from = at;
        }
    }
    calls
}

impl Account {
    /// The programme set at `at_ms`, and the one before it: none once
    /// another has been set since, or where it was the first.
    pub(super) fn program_to_undo(&self, at_ms: i64) -> Option<(&ProgramVersion, &ProgramVersion)> {
        let [.., before, last] = self.programs.as_slice() else {
            return None;
        };
        (last.at_ms == at_ms).then_some((last, before))
    }
}

impl View<'_> {
    pub(super) fn last_change(&self, now: &WorkoutRecord) -> Option<LastChange> {
        let under = self.account.under_way.as_ref()?;
        if under.start.workout.id != now.workout.id {
            return None;
        }
        for call in self.asked(&under.since).into_iter().rev() {
            if !call.iter().any(|e| plans(&e.fact)) || only_rests_of_done(call, now) {
                continue;
            }
            let accepted = self.accepted_at(call[0].at_ms);
            let mut program_id = String::new();
            if accepted {
                let at_ms = call[0].at_ms;
                // A phase or a lift's next weight set with it isn't put
                // back: it would be taken back only by half.
                if self.beyond_the_workout(at_ms) {
                    return None;
                }
                if self.account.programs.iter().any(|p| p.at_ms == at_ms) {
                    program_id = self.account.program_to_undo(at_ms)?.0.id.clone();
                }
            }
            let ids: Vec<String> = call.iter().map(|e| e.id.clone()).collect();
            let (before, _) = self.account.without(&now.workout.id, &ids).ok()?;
            if before.proposed_sets == now.proposed_sets {
                continue;
            }
            let what = if accepted {
                LastChange {
                    kind: Kind::Accepted as i32,
                    ..Default::default()
                }
            } else {
                said(call, &before, now)
            };
            return Some(LastChange {
                event_ids: ids,
                program_id,
                ..what
            });
        }
        None
    }

    /// [`calls`], all an accepted change did being one.
    pub(super) fn asked<'e>(&self, since: &'e [Event]) -> Vec<&'e [Event]> {
        let mut asked = Vec::new();
        let mut rest = since;
        while let Some(first) = rest.first() {
            let accepted = self.accepted_at(first.at_ms);
            let same = |e: &&Event| self.accepted_at(e.at_ms) == accepted;
            let n = if accepted {
                rest.iter().take_while(|e| e.at_ms == first.at_ms).count()
            } else {
                rest.iter().take_while(same).count()
            };
            let (run, after) = rest.split_at(n);
            if accepted {
                asked.push(run);
            } else {
                asked.extend(calls(run));
            }
            rest = after;
        }
        asked
    }

    /// Whether a change was accepted at `at_ms`: what it did to the workout
    /// is recorded then too.
    fn accepted_at(&self, at_ms: i64) -> bool {
        use crate::account::ChangeAnswer::Accepted;
        let changes = &self.account.changes;
        changes.iter().any(|c| c.answer == Some((Accepted, at_ms)))
    }

    /// Whether a phase or a lift's next weight was set then.
    fn beyond_the_workout(&self, at_ms: i64) -> bool {
        let account = self.account;
        account.overrides.values().any(|o| o.at_ms == at_ms)
            || account
                .phase_start
                .as_ref()
                .is_some_and(|p| p.at_ms == at_ms)
    }
}

/// The rest running now made longer or shorter: over by the time it would be
/// taken back.
fn only_rests_of_done(call: &[Event], now: &WorkoutRecord) -> bool {
    let done = |id: &str| now.completed_sets.iter().any(|c| c.proposed_set_id == id);
    call.iter().all(|e| match &e.fact {
        Fact::SetsPlanned(f) => {
            f.lifts.is_empty()
                && f.sets.iter().all(|s| {
                    done(&s.proposed_set_id) && s.target_weight.is_none() && s.target_reps.is_none()
                })
        }
        _ => false,
    })
}

/// What a call did, for the app to word.
fn said(call: &[Event], before: &WorkoutRecord, now: &WorkoutRecord) -> LastChange {
    let mut added = None;
    let mut removed = None;
    let mut sets = None;
    let mut last = None;
    for event in call {
        match &event.fact {
            Fact::ExercisesAdded(f) => added = f.decisions.first().map(|d| d.exercise.clone()),
            Fact::ExerciseRemoved(f) => removed = Some(f.exercise.clone()),
            Fact::ExerciseAdjusted(f) => sets = Some(f.exercise.clone()),
            Fact::SetsPlanned(f) => {
                sets = f
                    .sets
                    .first()
                    .and_then(|s| {
                        now.proposed_sets
                            .iter()
                            .find(|p| p.id == s.proposed_set_id)
                            .map(|p| p.exercise.clone())
                    })
                    .or(sets);
            }
            Fact::ExercisesReordered(_) => last = Some((Kind::Order, String::new())),
            Fact::ExercisesGrouped(f) => {
                last = Some((
                    Kind::Grouped,
                    f.exercises.first().cloned().unwrap_or_default(),
                ))
            }
            Fact::ExercisesUngrouped(f) => {
                last = Some((
                    Kind::Ungrouped,
                    f.exercises.first().cloned().unwrap_or_default(),
                ))
            }
            Fact::WarmupsSkipped(f) => last = Some((Kind::WarmupsSkipped, f.exercise.clone())),
            _ => {}
        }
    }
    let (kind, exercise, instead_of) = match (added, removed, last, sets) {
        (Some(to), Some(from), _, _) => (Kind::Swapped, to, from),
        (Some(lift), None, _, _) => (Kind::Added, lift, String::new()),
        (None, Some(lift), _, _) => (Kind::Removed, lift, String::new()),
        (None, None, Some((kind, lift)), None) => (kind, lift, String::new()),
        (None, None, _, lift) => (Kind::Sets, lift.unwrap_or_default(), String::new()),
    };
    LastChange {
        kind: kind as i32,
        fields: if kind == Kind::Sets {
            fields(before, now, &exercise)
        } else {
            Vec::new()
        },
        exercise,
        instead_of,
        ..Default::default()
    }
}

/// What differs in a lift's sets.
fn fields(before: &WorkoutRecord, now: &WorkoutRecord, exercise: &str) -> Vec<String> {
    let of = |record: &WorkoutRecord| -> Vec<ProposedSet> {
        record
            .proposed_sets
            .iter()
            .filter(|s| s.exercise == exercise && !s.cancelled)
            .cloned()
            .collect()
    };
    let (was, is) = (of(before), of(now));
    let working = |sets: &[ProposedSet]| sets.iter().filter(|s| !s.warmup).count();
    let differs = |differ: fn(&ProposedSet, &ProposedSet) -> bool| {
        was.iter()
            .any(|a| is.iter().any(|b| a.id == b.id && differ(a, b)))
    };
    let amrap = |s: &ProposedSet| s.role() == SetRole::Amrap;
    [
        (
            "weight",
            differs(|a, b| (a.target_weight - b.target_weight).abs() > 0.01),
        ),
        (
            "sets",
            working(&was) != working(&is) || was.len() != is.len(),
        ),
        ("reps", differs(|a, b| a.target_reps != b.target_reps)),
        (
            "rest_seconds",
            differs(|a, b| a.rest_seconds != b.rest_seconds),
        ),
        (
            "every_seconds",
            differs(|a, b| a.every_seconds != b.every_seconds),
        ),
        ("rep_ms", differs(|a, b| a.rep_ms != b.rep_ms)),
        (
            "amrap",
            was.iter()
                .any(|a| is.iter().any(|b| a.id == b.id && amrap(a) != amrap(b))),
        ),
    ]
    .into_iter()
    .filter(|(_, differ)| *differ)
    .map(|(name, _)| name.to_string())
    .collect()
}
