//! The programme's workout made to match the one under way, asked once as it
//! is saved: every change the person made while lifting was for that workout
//! alone. What they changed is read from the workout's events, so what the
//! planner moved by itself (a miss, a rung) and what was simply not done are
//! no change to the programme.

use super::*;
use crate::events::{ChangeOp, Event};
use crate::pb::{MatchProgramRequest, MatchProgramResponse};
use std::collections::BTreeMap;

/// What the person asked of one lift's sets while they lifted.
#[derive(Clone, Default)]
struct Asked {
    /// Of every set it still had.
    all: SetAsk,
    /// Of one set alone, by its id.
    each: BTreeMap<String, SetAsk>,
    /// How many sets it has was changed.
    count: bool,
    /// Its main sets as the programme has them.
    plan: Vec<ProposedSet>,
    /// Sets of the lift it took the place of that were done already.
    done_before: usize,
}

/// The changes to the workout, each once, whatever way they came about.
#[derive(Default)]
struct Changes {
    started_with: Vec<String>,
    /// A lift, and the one of the workout's own it took the place of.
    swapped: Vec<(String, String)>,
    reordered: bool,
    /// Lifts put in a group, or taken out of one (`None`), in order.
    groups: Vec<(Vec<String>, Option<i32>)>,
    lifts: BTreeMap<String, Asked>,
}

fn mains<'a>(
    record: &'a WorkoutRecord,
    exercise: &'a str,
) -> impl Iterator<Item = &'a ProposedSet> {
    record
        .proposed_sets
        .iter()
        .filter(move |s| s.exercise == exercise && s.is_main() && !s.cancelled)
}

fn lifts_in(record: &WorkoutRecord) -> Vec<String> {
    let mut lifts: Vec<String> = Vec::new();
    for s in record.proposed_sets.iter().filter(|s| !s.cancelled) {
        if !lifts.contains(&s.exercise) {
            lifts.push(s.exercise.clone());
        }
    }
    lifts
}

/// `to` where it isn't what `from` was: what is asked of a set to be so.
fn asked_of(from: &ProposedSet, to: &ProposedSet) -> SetAsk {
    let amrap = |s: &ProposedSet| s.role() == SetRole::Amrap;
    let measure = (from.measure != to.measure).then_some(to.measure);
    let every = (from.every_seconds != to.every_seconds).then_some(to.every_seconds);
    SetAsk {
        weight: None,
        reps: (from.target_reps != to.target_reps || measure.is_some()).then_some(to.target_reps),
        reps_high: 0,
        measure,
        amrap: (amrap(from) != amrap(to)).then_some(amrap(to)),
        rest_seconds: (from.rest_seconds != to.rest_seconds && to.every_seconds == 0)
            .then_some(to.rest_seconds),
        every_seconds: every,
        rep_ms: (from.rep_ms != to.rep_ms).then_some(to.rep_ms),
        style: (from.style != to.style).then_some(to.style),
    }
}

/// Only what `ask` and `other` both ask, alike.
fn alike(ask: SetAsk, other: &SetAsk) -> SetAsk {
    fn same<T: PartialEq>(a: Option<T>, b: Option<T>) -> Option<T> {
        a.filter(|a| b.as_ref() == Some(a))
    }
    SetAsk {
        weight: same(ask.weight, other.weight),
        reps: same(ask.reps, other.reps),
        reps_high: 0,
        measure: same(ask.measure, other.measure),
        amrap: same(ask.amrap, other.amrap),
        rest_seconds: same(ask.rest_seconds, other.rest_seconds),
        every_seconds: same(ask.every_seconds, other.every_seconds),
        rep_ms: same(ask.rep_ms, other.rep_ms),
        style: same(ask.style, other.style),
    }
}

/// What `ask` asks that `all` doesn't already.
fn beyond(ask: &SetAsk, all: &SetAsk) -> SetAsk {
    fn left<T: PartialEq>(a: Option<T>, b: Option<T>) -> Option<T> {
        a.filter(|a| b.as_ref() != Some(a))
    }
    let mut own = SetAsk {
        weight: None,
        reps: left(ask.reps, all.reps),
        reps_high: 0,
        measure: left(ask.measure, all.measure),
        amrap: left(ask.amrap, all.amrap),
        rest_seconds: left(ask.rest_seconds, all.rest_seconds),
        every_seconds: left(ask.every_seconds, all.every_seconds),
        rep_ms: left(ask.rep_ms, all.rep_ms),
        style: left(ask.style, all.style),
    };
    if own.measure.is_some() {
        own.reps = ask.reps;
    }
    own
}

impl Asked {
    /// Sets given what each is to be now: of the whole lift where every set
    /// it had left was given the same, else each its own. One set left of
    /// several is that set's.
    fn given(&mut self, sets: &[(String, SetAsk)], left: usize, of: usize) {
        let whole = match sets.split_first() {
            Some(((_, first), rest)) if sets.len() == left && (left > 1 || of == 1) => {
                rest.iter().fold(*first, |all, (_, ask)| alike(all, ask))
            }
            _ => SetAsk::default(),
        };
        overlay(&mut self.all, &whole);
        // What the whole lift is given now is no set's own any more.
        for (id, ask) in &mut self.each {
            if sets.iter().any(|(given, _)| given == id) {
                *ask = SetAsk {
                    reps: ask.reps.filter(|_| whole.reps.is_none()),
                    measure: ask.measure.filter(|_| whole.reps.is_none()),
                    amrap: ask.amrap.filter(|_| whole.amrap.is_none()),
                    rest_seconds: ask.rest_seconds.filter(|_| whole.rest_seconds.is_none()),
                    every_seconds: ask.every_seconds.filter(|_| whole.every_seconds.is_none()),
                    rep_ms: ask.rep_ms.filter(|_| whole.rep_ms.is_none()),
                    style: ask.style.filter(|_| whole.style.is_none()),
                    ..*ask
                };
            }
        }
        for (id, ask) in sets {
            let own = beyond(ask, &whole);
            if own != SetAsk::default() {
                overlay(self.each.entry(id.clone()).or_default(), &own);
            }
        }
    }

    /// The change to the lift as it comes to now, against its plan; None
    /// when it is as it was planned.
    fn ask(&self, exercise: &str, now: &WorkoutRecord) -> Option<LiftAsk> {
        let sets: Vec<&ProposedSet> = now
            .proposed_sets
            .iter()
            .filter(|s| s.exercise == exercise && s.is_working() && !s.cancelled)
            .collect();
        let last = self.plan.last()?;
        let unlike = |ask: &SetAsk, plan: &ProposedSet| {
            let mut to = plan.clone();
            if let Ok(Some(change)) = plan_of(plan, ask, plan.rest_seconds) {
                as_planned(&mut to, &change);
            }
            asked_of(plan, &to)
        };
        // Different from any of its sets as planned, it is a change.
        let mut all = SetAsk::default();
        for plan in &self.plan {
            overlay(&mut all, &unlike(&self.all, plan));
        }
        all.weight = self.all.weight;
        let mut at = 0;
        let each: Vec<SetAsk> = sets
            .iter()
            .map(|set| {
                let plan = self.plan.get(at).unwrap_or(last);
                at += usize::from(set.is_main());
                self.each
                    .get(&set.id)
                    .map(|own| unlike(own, plan))
                    .unwrap_or_default()
            })
            .collect();
        let own = each.iter().any(|one| *one != SetAsk::default());
        let mains_now = sets.iter().filter(|s| s.is_main()).count() + self.done_before;
        let count = (self.count && mains_now != self.plan.len())
            .then_some((sets.len() + self.done_before) as i32);
        if !own && count.is_none() && all == SetAsk::default() {
            return None;
        }
        // A list says every set there is.
        let mut each = if own { each } else { Vec::new() };
        if own && self.done_before > 0 {
            each.splice(0..0, vec![SetAsk::default(); self.done_before]);
        }
        Some(LiftAsk {
            exercise: exercise.to_string(),
            all: Some(all),
            sets: count,
            each,
        })
    }
}

impl LiveEdits<'_> {
    /// Everything the person changed of the workout, kept in the
    /// programme's.
    fn matched(&mut self) -> Result<(), CoreError> {
        if !self.keeper.can_keep() {
            return Ok(());
        }
        let changes = self.changes()?;
        let now = self.record().clone();
        let has = lifts_in(&now);
        let done = crate::history::done_set_ids(&now.completed_sets);
        let did = |lift: &str| {
            now.proposed_sets
                .iter()
                .any(|s| s.exercise == lift && !s.warmup && done.contains(s.id.as_str()))
        };
        let was = |lift: &String| changes.started_with.contains(lift);

        for (from, to) in &changes.swapped {
            if has.contains(to) && did(to) && !was(to) {
                self.keeper.swap(from, to)?;
            }
        }
        let replaced = |lift: &String| changes.swapped.iter().any(|(from, _)| from == lift);
        for lift in changes.started_with.iter().filter(|l| !has.contains(l)) {
            if !replaced(lift) {
                self.keeper.remove(lift)?;
            }
        }
        let swapped_in = |lift: &String| changes.swapped.iter().any(|(_, to)| to == lift);
        for lift in has.iter().filter(|l| !was(l) && did(l)) {
            if !swapped_in(lift) {
                self.keeper.add(lift, "")?;
            }
        }
        if changes.reordered {
            self.keeper.order(&has)?;
        }
        for (lifts, rest) in &changes.groups {
            let group_of = |lift: &String| {
                mains(&now, lift)
                    .last()
                    .map(|s| s.group.clone())
                    .unwrap_or_default()
            };
            let first = lifts.first().map(group_of).unwrap_or_default();
            let together = !first.is_empty() && lifts.iter().all(|l| group_of(l) == first);
            match rest {
                Some(rest) if together && lifts.iter().all(|l| did(l)) => {
                    self.keeper.group(lifts, *rest)?;
                }
                None if lifts.iter().all(|l| group_of(l).is_empty()) => {
                    self.keeper.ungroup(lifts)?;
                }
                _ => {}
            }
        }
        for lift in has.iter().filter(|l| did(l)) {
            let Some(mut ask) = changes.lifts.get(lift).and_then(|a| a.ask(lift, &now)) else {
                continue;
            };
            // Any other weight goes on from what was lifted.
            if !self.keeper.fixed(lift) {
                if let Some(all) = &mut ask.all {
                    all.weight = None;
                }
            }
            let all = ask.all.unwrap_or_default();
            // One that can't be the programme's leaves the others.
            let before = self.keeper.clone();
            if let Err(e) = self.keep_lift(&ask, &all) {
                self.keeper = before;
                if !matches!(e, CoreError::InvalidArgument(_)) {
                    return Err(e);
                }
            }
        }
        self.plan(Vec::new())
    }

    /// What was changed since the workout started, from its events.
    fn changes(&self) -> Result<Changes, CoreError> {
        let account = &*self.call.account;
        let mut out = Changes::default();
        let Some(under) = &account.under_way else {
            return Ok(out);
        };
        out.started_with = lifts_in(&under.start);
        for lift in &out.started_with {
            out.lifts.insert(
                lift.clone(),
                Asked {
                    plan: mains(&under.start, lift).cloned().collect(),
                    ..Default::default()
                },
            );
        }
        // The call each event is of: ones taken back since aren't gone
        // through below, so counting them off would lose the place.
        let calls: BTreeMap<&str, usize> = self
            .call
            .view()
            .asked(&under.since)
            .into_iter()
            .enumerate()
            .flat_map(|(at, call)| call.iter().map(move |e| (e.id.as_str(), at)))
            .collect();
        let mut at = None;
        // The lift the call in hand added, and the one it took out.
        let mut added: Option<String> = None;
        let mut swaps = false;
        let mut failed = None;
        account.each_change(&self.workout_id, |event, before, after| {
            let call = calls.get(event.id.as_str());
            if call != at {
                at = call;
                added = None;
                swaps = false;
            }
            if let Err(e) = self.change(&mut out, event, before, after, &mut added, &mut swaps) {
                failed.get_or_insert(e);
            }
        })?;
        failed.map_or(Ok(out), Err)
    }

    fn change(
        &self,
        out: &mut Changes,
        event: &Event,
        before: &WorkoutRecord,
        after: &WorkoutRecord,
        added: &mut Option<String>,
        swaps: &mut bool,
    ) -> Result<(), CoreError> {
        let done = crate::history::done_set_ids(&before.completed_sets);
        match &event.fact {
            Fact::ExercisesAdded(f) => {
                for decision in &f.decisions {
                    let lift = &decision.exercise;
                    let asked = self.added(before, after, lift)?;
                    out.lifts.insert(lift.clone(), asked);
                    *added = Some(lift.clone());
                }
            }
            Fact::ExerciseRemoved(f) => {
                let own = match out.swapped.iter().position(|(_, to)| *to == f.exercise) {
                    Some(i) => Some(out.swapped.remove(i).0),
                    None => out
                        .started_with
                        .contains(&f.exercise)
                        .then(|| f.exercise.clone()),
                };
                // Put right after it to take its place; one only added in the
                // same change is no swap.
                let order = lifts_in(before);
                let at = |lift: &String| order.iter().position(|l| l == lift);
                let next = at(&f.exercise).map(|i| i + 1);
                let in_its_place = |to: &String| at(to).is_some() && at(to) == next;
                if let Some(to) = added.take_if(|to| in_its_place(to)) {
                    *swaps = true;
                    if let Some(asked) = out.lifts.get_mut(&to) {
                        asked.done_before = mains(before, &f.exercise)
                            .filter(|s| done.contains(s.id.as_str()))
                            .count();
                    }
                    for lift in out.groups.iter_mut().flat_map(|(lifts, _)| lifts) {
                        if *lift == f.exercise {
                            lift.clone_from(&to);
                        }
                    }
                    if let Some(own) = own.filter(|own| *own != to) {
                        out.swapped.push((own, to));
                    }
                }
            }
            Fact::ExercisesReordered(_) => out.reordered |= added.is_none(),
            // A swap puts the new lift in the old one's group itself.
            Fact::ExercisesGrouped(f) if !*swaps => {
                out.groups.push((f.exercises.clone(), Some(f.rest_seconds)));
            }
            Fact::ExercisesUngrouped(f) => out.groups.push((f.exercises.clone(), None)),
            Fact::ExerciseAdjusted(f) => {
                let asked = out.lifts.entry(f.exercise.clone()).or_default();
                asked.count |= f.sets > 0;
                let was = before.planned_weight(&f.exercise);
                if (f.working_weight - was).abs() > 0.01 && f.working_weight > 0.0 {
                    asked.all.weight = Some(f.working_weight);
                }
                if f.target_reps > 0 {
                    asked.all.reps = Some(f.target_reps);
                }
            }
            Fact::SetsPlanned(f) => {
                let mut by_lift: BTreeMap<&str, Vec<(String, SetAsk)>> = BTreeMap::new();
                for planned in &f.sets {
                    let id = planned.proposed_set_id.as_str();
                    let find = |r: &WorkoutRecord| {
                        r.proposed_sets
                            .iter()
                            .find(|s| s.id == id)
                            .cloned()
                            .filter(|s| s.is_working() && !done.contains(id))
                    };
                    let (Some(from), Some(to)) = (find(before), find(after)) else {
                        continue;
                    };
                    let Some(asked) = out.lifts.get_mut(&from.exercise) else {
                        continue;
                    };
                    if to.cancelled != from.cancelled {
                        asked.count = true;
                        continue;
                    }
                    let lift = before
                        .proposed_sets
                        .iter()
                        .find(|s| s.id == id)
                        .map_or("", |s| s.exercise.as_str());
                    let mut ask = asked_of(&from, &to);
                    // In a superset its rest is the superset's, not its own.
                    if !to.group.is_empty() {
                        ask.rest_seconds = None;
                    }
                    by_lift.entry(lift).or_default().push((id.to_string(), ask));
                }
                for (lift, sets) in by_lift {
                    let of = mains(before, lift).count();
                    let left = mains(before, lift)
                        .filter(|s| !done.contains(s.id.as_str()))
                        .count();
                    if let Some(asked) = out.lifts.get_mut(lift) {
                        asked.given(&sets, left, of);
                    }
                }
            }
            _ => {}
        }
        Ok(())
    }

    /// A lift added to `before`, against the plan the programme gives it.
    fn added(
        &self,
        before: &WorkoutRecord,
        after: &WorkoutRecord,
        exercise: &str,
    ) -> Result<Asked, CoreError> {
        let mut copy = self.call.account.with_workout(before.clone())?;
        let mut dry = Call::new(&mut copy, self.call.now_ms, self.call.event_id.clone());
        dry.apply_workout_changes(vec![WorkoutMutation {
            mutation: Some(workout_mutation::Mutation::AddExercises(
                AddExercisesRequest {
                    workout_id: self.workout_id.clone(),
                    exercises: vec![exercise.to_string()],
                    lifts: Vec::new(),
                },
            )),
        }])?;
        let planned = copy
            .workout(&self.workout_id)
            .expect("the workout is there");
        let mut asked = Asked {
            plan: mains(planned, exercise).cloned().collect(),
            count: true,
            ..Default::default()
        };
        if let Some(last) = asked.plan.last().cloned() {
            let sets: Vec<(String, SetAsk)> = mains(after, exercise)
                .enumerate()
                .map(|(i, set)| {
                    let plan = asked.plan.get(i).unwrap_or(&last);
                    (set.id.clone(), asked_of(plan, set))
                })
                .collect();
            asked.given(&sets, sets.len(), sets.len());
        }
        Ok(asked)
    }
}

impl Call<'_> {
    /// What the programme's workout would have to change to match the one
    /// under way, and with `apply` that change made.
    pub fn match_program(
        &mut self,
        req: MatchProgramRequest,
    ) -> Result<MatchProgramResponse, CoreError> {
        let mut copy = self.account.clone();
        let mut trial = Call::new(&mut copy, self.now_ms, self.event_id.clone());
        trial.set_options = self.set_options;
        trial.muscle_groups = self.muscle_groups;
        trial.utc_offset_seconds = self.utc_offset_seconds;
        let mut edits = LiveEdits::new(trial, &req.workout_id)?;
        edits.matched()?;
        let LiveChange { mutations, kept } = edits.finish()?;
        if !kept.changes_program() {
            return Ok(MatchProgramResponse::default());
        }
        let step = match &kept.program {
            Some(program) => self.view().change_step(&ChangeOp::SetProgram {
                program: crate::program::ProgramRef(std::sync::Arc::new(program.clone())),
                edits: Vec::new(),
                note: String::new(),
            }),
            None => crate::pb::ChangeStep {
                kind: "set_program".into(),
                ..Default::default()
            },
        };
        let template = &self
            .account
            .workout(&req.workout_id)
            .expect("`new` read it")
            .workout
            .template_id;
        let workout_name = self
            .account
            .program
            .workout(template)
            .map(|w| w.name.clone())
            .unwrap_or_default();
        if req.apply {
            self.all_or_none(|call| {
                call.keep(&kept)?;
                if !mutations.is_empty() {
                    call.run_workout_ops(&req.workout_id, &mutations)?;
                }
                Ok(())
            })?;
        }
        Ok(MatchProgramResponse {
            step: Some(step),
            workout_name,
            lines: kept.lines,
        })
    }
}
