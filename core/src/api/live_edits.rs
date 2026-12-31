//! Changes to the workout under way as a person asks for them (a lift's
//! sets, a lift added or swapped), turned into the workout's own mutations,
//! and what of them is kept from now on (`keep`). The app and assistants
//! both come through here, so a change does the same however it was made.
//! See `docs/plans/live-edits.md`.

use super::*;
use crate::events::{ChangeReverted, Fact};
use crate::pb::{
    live_edit, EditLiveRequest, EditLiveResponse, KeptField, LiftAsk, LiveAdd, LiveEdit, LiveGroup,
    LiveSwap, RevertChangeRequest, RevertChangeResponse, SetAsk, SetAskOne, SetStyle,
};
use crate::pb::{
    GroupExercisesRequest, LiftPlan, Measure, PlanSetsRequest, PlannedSet, ProposedSet,
    RemoveExerciseRequest, ReorderExercisesRequest, SetRole, SkipWarmupsRequest,
    UngroupExercisesRequest,
};
use crate::workout::planning::{EVERY_SECONDS, MAX_WORKING_SETS, REP_MS};

mod keep;
mod matched;

use keep::Keeper;
pub use keep::Kept;

/// The count-in before a paced set's first rep.
pub const COUNT_IN_MS: i32 = 3_000;

/// A run of changes to one workout, each made on a copy of the account as
/// the ones before left it.
pub struct LiveEdits<'a> {
    call: Call<'a>,
    workout_id: String,
    names: NewSets,
    mutations: Vec<WorkoutMutation>,
    keeper: Keeper,
    /// The lifts there were before any of these.
    started_with: Vec<String>,
}

/// What a run of changes comes to: the workout's mutations, and what is
/// kept of them.
#[derive(Clone, Debug, Default)]
pub struct LiveChange {
    pub mutations: Vec<WorkoutMutation>,
    pub kept: Kept,
}

/// A working set of the workout.
struct Working {
    set: ProposedSet,
    done: bool,
}

pub(super) fn refused(why: impl Into<String>) -> CoreError {
    CoreError::InvalidArgument(why.into())
}

impl<'a> LiveEdits<'a> {
    /// Changes to `workout_id` on `call`'s account, which is a copy: what
    /// they come to is `finish`'s, and nothing else is kept.
    pub fn new(call: Call<'a>, workout_id: &str) -> Result<Self, CoreError> {
        let record = call
            .account
            .workout(workout_id)
            .ok_or_else(|| CoreError::NotFound("No such workout".into()))?;
        if record.workout.ended_at_ms > 0 {
            return Err(CoreError::FailedPrecondition(
                "That workout is finished".into(),
            ));
        }
        let names = NewSets::of(call.account, workout_id);
        let keeper = Keeper::new(call.account, &record.workout.template_id, call.now_ms);
        let mut edits = Self {
            names,
            keeper,
            workout_id: workout_id.to_string(),
            mutations: Vec::new(),
            call,
            started_with: Vec::new(),
        };
        edits.started_with = edits.lifts();
        Ok(edits)
    }

    /// How many changes to the workout there are so far.
    pub fn made(&self) -> usize {
        self.mutations.len()
    }

    /// Whether every app reads the newer ways of doing a set.
    pub fn set_options(&self) -> bool {
        self.call.set_options
    }

    pub fn account(&self) -> &Account {
        self.call.account
    }

    fn record(&self) -> &WorkoutRecord {
        self.call
            .account
            .workout(&self.workout_id)
            .expect("the workout is there: `new` read it")
    }

    /// The workout's own change, made; one that changes nothing is refused.
    pub fn mutation(&mut self, m: workout_mutation::Mutation) -> Result<(), CoreError> {
        let mut mutation = WorkoutMutation { mutation: Some(m) };
        self.call.apply_workout_changes(vec![mutation.clone()])?;
        if let Some(m) = &mut mutation.mutation {
            self.names.to_names(m, self.call.set_options);
        }
        self.names.applied(self.call.account, &self.workout_id);
        self.mutations.push(mutation);
        Ok(())
    }

    /// The changes of one still waiting, made first as if it were accepted
    /// now. One that no longer applies is left out; the answer is why, a
    /// line each.
    pub fn carry(&mut self, waiting: &[WorkoutMutation]) -> Vec<String> {
        let mut dropped = Vec::new();
        let mut theirs = NewSets::of(self.call.account, &self.workout_id);
        for mutation in waiting {
            let Some(mut m) = mutation.mutation.clone() else {
                continue;
            };
            theirs.to_ids(&mut m);
            let made = match super::lapsed::moment_passed(self.record(), &m) {
                Some(why) => Err(why),
                None => self.mutation(m.clone()).map_err(|e| e.to_string()),
            };
            if let Err(why) = made {
                let what = self.call.view().mutation_words(&self.workout_id, &m);
                dropped.push(format!("{} ({why})", what.join("; ")));
            }
            theirs.applied(self.call.account, &self.workout_id);
        }
        dropped
    }

    /// One change as it was asked for. `keep` is the whole call's; asked for
    /// on the change itself, one that can't be kept whole is refused.
    pub fn edit(&mut self, edit: &LiveEdit, keep: bool) -> Result<(), CoreError> {
        let own = edit.keep;
        let keep = own.unwrap_or(keep);
        if keep && !self.call.set_options {
            return Err(refused("`keep` isn't available yet"));
        }
        self.keeper.begin(own == Some(true));
        use live_edit::Kind as K;
        match edit
            .kind
            .as_ref()
            .ok_or_else(|| refused("An empty change"))?
        {
            K::Adjust(ask) => self.adjust(ask, keep)?,
            K::Set(one) => self.one_set(one, keep)?,
            K::Add(add) => self.add(add, keep)?,
            K::Swap(swap) => self.swap(swap, keep)?,
            K::Remove(exercise) => {
                self.in_workout(exercise)?;
                self.mutation(workout_mutation::Mutation::RemoveExercise(
                    RemoveExerciseRequest {
                        workout_id: self.workout_id.clone(),
                        exercise: exercise.clone(),
                    },
                ))?;
                if keep {
                    self.keeper.remove(exercise)?;
                }
            }
            K::Order(names) => {
                self.order(&names.exercises)?;
                if keep {
                    let order = self.lifts();
                    self.keeper.order(&order)?;
                }
            }
            K::Group(group) => self.group(group, keep)?,
            K::Ungroup(names) => {
                for exercise in &names.exercises {
                    self.in_workout(exercise)?;
                }
                self.mutation(workout_mutation::Mutation::UngroupExercises(
                    UngroupExercisesRequest {
                        workout_id: self.workout_id.clone(),
                        exercises: names.exercises.clone(),
                    },
                ))?;
                if keep {
                    self.keeper.ungroup(&names.exercises)?;
                }
            }
            K::WarmupsOff(exercise) => {
                self.in_workout(exercise)?;
                self.mutation(workout_mutation::Mutation::SkipWarmups(
                    SkipWarmupsRequest {
                        workout_id: self.workout_id.clone(),
                        exercise: exercise.clone(),
                        proposed_set_id: String::new(),
                    },
                ))?;
                if keep {
                    self.keeper.warmups_off(exercise)?;
                }
            }
        }
        self.keeper.end()
    }

    /// Whether sets of a lift still in the workout were taken out: it then
    /// counts as stopped early, and stays at its weight next time.
    pub fn cut_short(&self, lift: &str) -> bool {
        let sets = &self.record().proposed_sets;
        let its = |s: &&ProposedSet| s.exercise == lift && s.is_judged();
        sets.iter().filter(its).any(|s| s.cancelled)
            && sets.iter().filter(its).any(|s| !s.cancelled)
    }

    /// How many sets a lift is done as once its weight is found, while
    /// nothing of finding it is done.
    pub fn sets_after_test(&self, lift: &str) -> Option<i32> {
        let record = self.record();
        let done = crate::history::done_set_ids(&record.completed_sets);
        let mut sets = record.proposed_sets.iter();
        let begun = sets.any(|s| s.exercise == lift && done.contains(&s.id));
        let finding = !begun && super::net_lines::finding(record, lift);
        finding.then(|| record.decision(lift).map(|d| d.sets))?
    }

    /// The lifts these brought in that have no weight to go on: what each is
    /// done as once a test of a few sets has found it.
    pub fn to_test(&self) -> Vec<(String, i32, i32)> {
        let new = |lift: &String| {
            let start = &self.started_with;
            !start.contains(lift) && super::net_lines::finding(self.record(), lift)
        };
        let lifts = self.lifts().into_iter().filter(new);
        lifts
            .filter_map(|lift| {
                let decision = self.record().decision(&lift)?;
                Some((lift, decision.sets, decision.reps))
            })
            .collect()
    }

    pub fn finish(self) -> Result<LiveChange, CoreError> {
        Ok(LiveChange {
            mutations: self.mutations,
            kept: self.keeper.finish()?,
        })
    }

    /// The lifts still in the workout, in order.
    pub fn lifts(&self) -> Vec<String> {
        let mut lifts: Vec<String> = Vec::new();
        for s in self.record().proposed_sets.iter().filter(|s| !s.cancelled) {
            if !lifts.contains(&s.exercise) {
                lifts.push(s.exercise.clone());
            }
        }
        lifts
    }

    fn in_workout(&self, exercise: &str) -> Result<(), CoreError> {
        let lifts = self.lifts();
        if lifts.iter().any(|l| l == exercise) {
            return Ok(());
        }
        Err(refused(format!(
            "`{exercise}` isn't in this workout (it has {})",
            lifts.join(", ")
        )))
    }

    /// The lift's working sets not taken out, in order.
    fn working(&self, exercise: &str) -> Vec<Working> {
        let record = self.record();
        let done = crate::history::done_set_ids(&record.completed_sets);
        record
            .proposed_sets
            .iter()
            .filter(|s| s.exercise == exercise && s.is_working() && !s.cancelled)
            .map(|s| Working {
                done: done.contains(s.id.as_str()),
                set: s.clone(),
            })
            .collect()
    }

    fn check(&self, ask: &SetAsk, whole_lift: bool, sets_measure: i32) -> Result<(), CoreError> {
        let options = [
            (ask.measure.is_some(), "a set counted another way"),
            (ask.every_seconds.is_some(), "`every_seconds`"),
            (ask.rep_ms.is_some(), "`rep_seconds`"),
            (ask.style.is_some(), "`style`"),
        ];
        if let Some((_, what)) = options
            .iter()
            .find(|(asked, _)| *asked && !self.call.set_options)
        {
            return Err(refused(format!("{what} isn't available yet")));
        }
        check_ask(ask, whole_lift, sets_measure)
    }

    fn adjust(&mut self, ask: &LiftAsk, keep: bool) -> Result<(), CoreError> {
        let exercise = ask.exercise.as_str();
        self.in_workout(exercise)?;
        let empty = SetAsk::default();
        let all = ask.all.as_ref().unwrap_or(&empty);
        let measure = self.record().decision(exercise).map_or(0, |d| d.measure);
        self.check(all, true, measure)?;
        for one in &ask.each {
            self.check(one, false, all.measure.unwrap_or(measure))?;
        }
        let working = self.working(exercise);
        if working.is_empty() {
            return self.finding(ask, all, keep);
        }
        let wanted = count_asked(ask)?;
        let done = working.iter().filter(|w| w.done).count();
        if wanted.is_some_and(|n| n < done) {
            return Err(refused(format!(
                "{done} of {exercise}'s sets are done already: `sets` counts those too"
            )));
        }
        if keep {
            let counted = LiftAsk {
                sets: wanted.map(|n| n as i32),
                ..ask.clone()
            };
            self.keep_lift(&counted, all)?;
        }

        // The count and the weight go first; then each set still to do.
        let count = wanted.filter(|n| *n != working.len());
        if all.weight.is_some() || count.is_some() {
            let planned = self.record().planned_weight(exercise);
            self.weigh(
                exercise,
                all.weight.unwrap_or(planned),
                count.unwrap_or(0) as i32,
            )?;
        }
        let rest = self
            .record()
            .decision(exercise)
            .map_or(0, |d| d.rest_seconds);
        let last = working.last().expect("it has working sets");
        let mut plans = Vec::new();
        // The last warmup rests as a working set does.
        if let Some(to) = all.rest_seconds {
            let was = working.iter().find(|w| !w.done).unwrap_or(last);
            plans = self.rests(exercise, to, |s| {
                s.warmup && s.rest_seconds == was.set.rest_seconds
            });
        }
        for (i, now) in self.working(exercise).iter().enumerate() {
            if now.done {
                continue;
            }
            // Given no weight, a set stays at the one it was at, whatever
            // changing the count did to it.
            let was = working.get(i).unwrap_or(last);
            let mut one = SetAsk::default();
            if all.weight.is_none() && was.set.target_weight != now.set.target_weight {
                one.weight = Some(was.set.target_weight);
            }
            if now.set.is_main() {
                overlay(
                    &mut one,
                    &SetAsk {
                        weight: None,
                        ..*all
                    },
                );
            }
            if let Some(own) = ask.each.get(i) {
                overlay(&mut one, own);
            }
            plans.extend(plan_of(&now.set, &one, rest)?);
        }
        self.plan(plans)
    }

    /// A lift still finding its weight: the weight it tries next, and the
    /// rest it is given from now on. Before any of it is done its sets change
    /// too, as if added with them: told the weight as well, there is nothing
    /// left to find.
    fn finding(&mut self, ask: &LiftAsk, all: &SetAsk, keep: bool) -> Result<(), CoreError> {
        let exercise = ask.exercise.as_str();
        // Done warmups are all that stays of one taken out part way.
        let finding = |s: &ProposedSet| s.exercise == exercise && s.calibration && !s.cancelled;
        if !self.record().proposed_sets.iter().any(finding) {
            return Err(refused(format!(
                "{exercise}'s working sets were taken out of this workout: there is nothing left \
                 of it to change"
            )));
        }
        let only = SetAsk {
            weight: all.weight,
            // Today's sets aren't laid out yet to rest any other way.
            rest_seconds: all.rest_seconds.filter(|_| keep),
            ..Default::default()
        };
        if ask.sets.is_some() || !ask.each.is_empty() || *all != only {
            let record = self.record();
            let done = crate::history::done_set_ids(&record.completed_sets);
            let mut its = record
                .proposed_sets
                .iter()
                .filter(|s| s.exercise == exercise);
            let begun = its.any(|s| done.contains(&s.id) || !s.group.is_empty());
            if begun || !self.call.set_options {
                return Err(refused(format!(
                    "{exercise} is finding its weight and has begun: give `weight_lb` alone, or \
                     change its sets once it has found it"
                )));
            }
            let order = self.lifts();
            self.mutation(workout_mutation::Mutation::RemoveExercise(
                RemoveExerciseRequest {
                    workout_id: self.workout_id.clone(),
                    exercise: exercise.to_string(),
                },
            ))?;
            self.add_lift(ask)?;
            if self.lifts() != order {
                self.order(&order)?;
            }
            return if keep { self.keep_added(ask) } else { Ok(()) };
        }
        if keep {
            self.keep_lift(ask, all)?;
        }
        if let Some(weight) = all.weight {
            self.weigh(exercise, weight, 0)?;
        }
        Ok(())
    }

    /// The lift's sets still to do that are `which`, resting `to`.
    fn rests(&self, exercise: &str, to: i32, which: impl Fn(&ProposedSet) -> bool) -> Vec<SetPlan> {
        let record = self.record();
        let done = crate::history::done_set_ids(&record.completed_sets);
        record
            .proposed_sets
            .iter()
            .filter(|s| s.exercise == exercise && !s.cancelled && !done.contains(&s.id))
            .filter(|s| which(s) && s.rest_seconds != to)
            .map(|s| SetPlan {
                proposed_set_id: s.id.clone(),
                rest_seconds: Some(to),
                ..Default::default()
            })
            .collect()
    }

    /// The lift moved to `weight`, with `sets` working sets in all (0: as
    /// many as it has).
    fn weigh(&mut self, exercise: &str, weight: f32, sets: i32) -> Result<(), CoreError> {
        self.mutation(workout_mutation::Mutation::AdjustExerciseWeight(
            AdjustExerciseWeightRequest {
                workout_id: self.workout_id.clone(),
                exercise: exercise.to_string(),
                working_weight: weight,
                target_reps: 0,
                sets,
            },
        ))
    }

    fn plan(&mut self, sets: Vec<SetPlan>) -> Result<(), CoreError> {
        let lifts = std::mem::take(&mut self.keeper.lift_weights);
        if sets.is_empty() && lifts.is_empty() {
            return Ok(());
        }
        self.mutation(workout_mutation::Mutation::PlanSets(PlanSetsRequest {
            workout_id: self.workout_id.clone(),
            sets,
            lifts,
        }))
    }

    fn one_set(&mut self, one: &SetAskOne, keep: bool) -> Result<(), CoreError> {
        let empty = SetAsk::default();
        let ask = one.ask.as_ref().unwrap_or(&empty);
        let record = self.record();
        let set = record
            .proposed_sets
            .iter()
            .find(|s| s.id == one.proposed_set_id && !s.cancelled)
            .cloned()
            .ok_or_else(|| refused("No such set in this workout"))?;
        let done = crate::history::done_set_ids(&record.completed_sets).contains(set.id.as_str());
        let decision = record.decision(&set.exercise);
        let (rest, measure) = decision.map_or((0, 0), |d| (d.rest_seconds, d.measure));
        self.check(ask, false, measure)?;
        if done {
            return Err(refused(format!(
                "that set of {} is done: `fix_set` corrects it",
                set.exercise
            )));
        }
        let working = self.working(&set.exercise);
        let at = working.iter().position(|w| w.set.id == set.id);
        if let (true, None) = (keep, at) {
            self.keeper.todays(
                &set.exercise,
                "set",
                "A warmup, or a set that finds the weight, is laid out afresh each time.",
            );
        } else if let (true, Some(at)) = (keep, at) {
            let mut each = vec![SetAsk::default(); working.len()];
            each[at] = *ask;
            let lift = LiftAsk {
                exercise: set.exercise.clone(),
                all: None,
                sets: None,
                each,
            };
            self.keep_lift(&lift, &empty)?;
        }
        let plan = plan_of(&set, ask, rest)?;
        self.plan(plan.into_iter().collect())
    }

    fn keep_lift(&mut self, ask: &LiftAsk, all: &SetAsk) -> Result<(), CoreError> {
        let record = self
            .call
            .account
            .workout(&self.workout_id)
            .expect("the workout is there");
        let decision = record.decision(&ask.exercise).cloned().unwrap_or_default();
        let weight = record.planned_weight(&ask.exercise);
        self.keeper
            .lift(self.call.account, ask, all, &decision, weight)
    }

    fn add(&mut self, add: &LiveAdd, keep: bool) -> Result<(), CoreError> {
        let empty = LiftAsk::default();
        let ask = add.lift.as_ref().unwrap_or(&empty);
        let lifts = self.lifts();
        if !add.before.is_empty() {
            self.in_workout(&add.before)?;
        }
        self.add_lift(ask)?;
        if !add.before.is_empty() {
            let mut order = lifts;
            let at = order
                .iter()
                .position(|l| *l == add.before)
                .unwrap_or(order.len());
            order.insert(at, ask.exercise.clone());
            self.order(&order)?;
        }
        if keep {
            self.keeper.add(&ask.exercise, &add.before)?;
            self.keep_added(ask)?;
        }
        Ok(())
    }

    /// The numbers a lift was added with, kept as its own way in the
    /// workout.
    fn keep_added(&mut self, ask: &LiftAsk) -> Result<(), CoreError> {
        let empty = SetAsk::default();
        let all = ask.all.as_ref().unwrap_or(&empty);
        let ask = LiftAsk {
            sets: count_asked(ask)?.map(|n| n as i32),
            ..ask.clone()
        };
        self.keep_lift(&ask, all)?;
        self.plan(Vec::new())
    }

    /// The lift added last, its sets as asked. With sets that differ, or
    /// done some way the programme doesn't have them, they are worked out
    /// from the plan it would have had.
    fn add_lift(&mut self, ask: &LiftAsk) -> Result<(), CoreError> {
        let exercise = ask.exercise.as_str();
        let program = &self.call.account.program;
        let Some(def) = program.exercise(exercise) else {
            return Err(refused(format!(
                "no exercise `{exercise}` (list_exercises finds one)"
            )));
        };
        let measure = def.measure.to_proto() as i32;
        if self.lifts().iter().any(|l| l == exercise) {
            return Err(refused(format!("`{exercise}` is in the workout already")));
        }
        let empty = SetAsk::default();
        let all = ask.all.as_ref().unwrap_or(&empty);
        self.check(all, true, measure)?;
        for one in &ask.each {
            self.check(one, false, all.measure.unwrap_or(measure))?;
        }
        let sets = count_asked(ask)?;
        let per_set = !ask.each.is_empty()
            || all.measure.is_some()
            || all.amrap.is_some()
            || all.every_seconds.is_some()
            || all.style.is_some();
        // Every set given its weight, the heaviest is the lift's.
        let listed_weight = ask
            .each
            .iter()
            .map(|one| one.weight)
            .collect::<Option<Vec<f32>>>()
            .and_then(|weights| weights.into_iter().max_by(f32::total_cmp));
        let mut plan = LiftPlan {
            exercise: exercise.to_string(),
            weight: all.weight.or(listed_weight),
            sets: sets.map(|n| n as i32),
            reps: all.reps,
            rest_seconds: all.rest_seconds,
            rep_ms: all.rep_ms,
            ..Default::default()
        };
        if per_set {
            // A list's sets go at a weight the most of them can be done at.
            let listed = ask.each.iter().filter(|one| one.measure.is_none());
            plan.reps = all
                .reps
                .filter(|_| all.measure.is_none())
                .max(listed.filter_map(|one| one.reps).max());
            let (weight, each) = self.sets_as_asked(ask, all, &plan)?;
            plan.each = each;
            plan.sets = None;
            // The weight their reps were given.
            if plan.reps.take().is_some() {
                plan.weight = Some(weight);
            }
        }
        let nothing = LiftPlan {
            exercise: exercise.to_string(),
            ..Default::default()
        };
        if plan != nothing && !self.call.set_options {
            return Err(refused(
                "`add` with its own sets isn't available yet: add it, then `adjust` it",
            ));
        }
        self.mutation(workout_mutation::Mutation::AddExercises(
            AddExercisesRequest {
                workout_id: self.workout_id.clone(),
                exercises: vec![exercise.to_string()],
                lifts: if plan == nothing {
                    Vec::new()
                } else {
                    vec![plan]
                },
            },
        ))
    }

    /// An added lift's weight, and its sets one by one: laid out on a copy as
    /// the programme has them, then each as asked.
    fn sets_as_asked(
        &self,
        ask: &LiftAsk,
        all: &SetAsk,
        plan: &LiftPlan,
    ) -> Result<(f32, Vec<PlannedSet>), CoreError> {
        let mut copy = self.call.account.clone();
        let mut dry = Call::new(&mut copy, self.call.now_ms, self.call.event_id.clone());
        dry.apply_workout_changes(vec![WorkoutMutation {
            mutation: Some(workout_mutation::Mutation::AddExercises(
                AddExercisesRequest {
                    workout_id: self.workout_id.clone(),
                    exercises: vec![ask.exercise.clone()],
                    lifts: vec![plan.clone()],
                },
            )),
        }])?;
        let record = copy
            .workout(&self.workout_id)
            .expect("the workout is there");
        let decision = record.decision(&ask.exercise).cloned().unwrap_or_default();
        if decision.calibration {
            return Err(refused(format!(
                "{} was never done, so it finds its weight first: give `weight_lb` for sets of its \
                 own",
                ask.exercise
            )));
        }
        let mut each = Vec::new();
        let laid: Vec<&ProposedSet> = record
            .proposed_sets
            .iter()
            .filter(|s| s.exercise == ask.exercise && s.is_working() && !s.cancelled)
            .collect();
        for (i, set) in laid.iter().enumerate() {
            let mut one = SetAsk::default();
            if set.is_main() {
                overlay(
                    &mut one,
                    &SetAsk {
                        weight: None,
                        ..*all
                    },
                );
            }
            if let Some(own) = ask.each.get(i) {
                overlay(&mut one, own);
            }
            let mut set = (*set).clone();
            if let Some(change) = plan_of(&set, &one, decision.rest_seconds)? {
                as_planned(&mut set, &change);
            }
            each.push(PlannedSet {
                role: set.role,
                reps: set.target_reps,
                fraction: set.fraction,
                rest_seconds: set.rest_seconds,
                every_seconds: set.every_seconds,
                on_miss: set.on_miss,
                measure: (set.measure != decision.measure).then_some(set.measure),
                rep_ms: (set.rep_ms != decision.rep_ms).then_some(set.rep_ms),
                style: set.style,
                weight: one.weight.unwrap_or(0.0),
            });
        }
        Ok((decision.weight, each))
    }

    fn swap(&mut self, swap: &LiveSwap, keep: bool) -> Result<(), CoreError> {
        let from = swap.exercise.as_str();
        self.in_workout(from)?;
        let empty = LiftAsk::default();
        let mut ask = swap.lift.as_ref().unwrap_or(&empty).clone();
        let to = ask.exercise.clone();
        let record = self.record();
        let program = &self.call.account.program;
        let measure = |key: &str| program.exercise(key).map(|e| e.measure);
        let same_measure = measure(from) == measure(&to);
        let working = self.working(from);
        let main: Vec<&Working> = working.iter().filter(|w| w.set.is_main()).collect();
        let left = main.iter().filter(|w| !w.done).count();
        let decision = record.decision(from).cloned().unwrap_or_default();
        if left == 0 && !main.is_empty() {
            return Err(refused(format!("{from} is done already: add {to} instead")));
        }
        // The old one's sets, reps and rest, where it is told nothing else.
        let whole = main.len().max(if main.is_empty() {
            decision.sets.max(1) as usize
        } else {
            0
        });
        let given_sets = count_asked(&ask)?;
        let mut all = ask.all.unwrap_or_default();
        let next = main.iter().find(|w| !w.done);
        let as_counted = next.is_none_or(|w| w.set.measure == decision.measure);
        let (own_sets, own_reps, own_rest) = self.keeper.gives(&to);
        // A weight makes up for other reps; with none to change, the lift's
        // own are the ones to do.
        let weighed = !program.is_bodyweight(&to) || program.is_bodyweight(from);
        let same = same_measure && as_counted && !own_reps && weighed;
        if all.reps.is_none() && all.measure.is_none() && ask.each.is_empty() && same {
            all.reps = next
                .map(|w| w.set.target_reps)
                .or(Some(decision.reps))
                .filter(|r| *r > 0);
        }
        let told_rest = all.rest_seconds.is_some() || all.every_seconds.is_some();
        if !told_rest && !own_rest && decision.rest_seconds > 0 {
            all.rest_seconds = Some(decision.rest_seconds);
        }
        ask.all = Some(all);
        let mut today = ask.clone();
        if given_sets.is_none() {
            today.sets = Some(if left == 0 { whole } else { left } as i32);
            ask.sets = (!own_sets).then_some(whole as i32);
        }
        let group = main
            .first()
            .map(|w| w.set.group.clone())
            .filter(|g| !g.is_empty());
        let mates: Vec<String> = match &group {
            Some(g) => {
                let mut mates: Vec<String> = Vec::new();
                for s in &record.proposed_sets {
                    if s.group == *g && !s.cancelled && !mates.contains(&s.exercise) {
                        mates.push(s.exercise.clone());
                    }
                }
                mates
            }
            None => Vec::new(),
        };
        let mut order = self.lifts();
        let at = order
            .iter()
            .position(|l| l == from)
            .map_or(order.len(), |i| i + 1);
        self.add_lift(&today)?;
        order.insert(at, to.clone());
        self.order(&order)?;
        self.mutation(workout_mutation::Mutation::RemoveExercise(
            RemoveExerciseRequest {
                workout_id: self.workout_id.clone(),
                exercise: from.to_string(),
            },
        ))?;
        if mates.len() > 1 {
            let exercises = mates
                .iter()
                .map(|m| if m == from { to.clone() } else { m.clone() })
                .collect();
            self.mutation(workout_mutation::Mutation::GroupExercises(
                GroupExercisesRequest {
                    workout_id: self.workout_id.clone(),
                    exercises,
                    rest_seconds: decision.rest_seconds,
                },
            ))?;
        }
        if keep {
            self.keeper.swap(from, &to)?;
            self.keep_added(&ask)?;
        }
        Ok(())
    }

    fn order(&mut self, exercises: &[String]) -> Result<(), CoreError> {
        for exercise in exercises {
            self.in_workout(exercise)?;
        }
        self.mutation(workout_mutation::Mutation::ReorderExercises(
            ReorderExercisesRequest {
                workout_id: self.workout_id.clone(),
                exercises: exercises.to_vec(),
            },
        ))
    }

    /// The rests inside a superset set by hand: from one lift to the next,
    /// and after each round. None leaves the one it has.
    pub fn rest_in_group(
        &mut self,
        exercises: &[String],
        between: Option<i32>,
        round: Option<i32>,
    ) -> Result<(), CoreError> {
        let mut sets = Vec::new();
        for (i, exercise) in exercises.iter().enumerate() {
            let to = if i + 1 < exercises.len() {
                between
            } else {
                round
            };
            if let Some(to) = to {
                sets.extend(self.rests(exercise, to, ProposedSet::is_working));
            }
        }
        if sets.is_empty() {
            return Ok(());
        }
        self.mutation(workout_mutation::Mutation::PlanSets(PlanSetsRequest {
            workout_id: self.workout_id.clone(),
            sets,
            lifts: Vec::new(),
        }))
    }

    /// The sets a lift of the group will have once its weight is found rest
    /// as the group's do: they aren't there yet to be told so with it.
    fn rest_after_tests(&mut self, group: &LiveGroup) -> Result<(), CoreError> {
        let Some((last, _)) = group.exercises.split_last() else {
            return Ok(());
        };
        let transition = self.call.account.program.transition_seconds;
        let between = group.between_seconds.unwrap_or(transition);
        for exercise in &group.exercises {
            let rest = if exercise == last {
                Some(group.rest_seconds).filter(|rest| *rest > 0)
            } else {
                Some(between)
            };
            let decided = self.record().decision(exercise).map(|d| d.rest_seconds);
            let its = |s: &&ProposedSet| s.exercise == *exercise && !s.group.is_empty();
            let grouped = self.record().proposed_sets.iter().any(|s| its(&s));
            let testing = self.sets_after_test(exercise);
            if rest.is_none() || rest == decided || grouped || !self.call.set_options {
                continue;
            }
            if testing.is_some() {
                // The rest of it as it was asked for.
                let decided = self.record().decision(exercise).cloned();
                let decided = decided.unwrap_or_default();
                let straight = decided.scheme_sets.is_empty();
                let one_number = straight && decided.rep_low == decided.rep_high;
                let all = SetAsk {
                    rest_seconds: rest,
                    reps: one_number.then_some(decided.reps),
                    rep_ms: Some(decided.rep_ms).filter(|ms| *ms > 0),
                    ..Default::default()
                };
                let ask = LiftAsk {
                    exercise: exercise.clone(),
                    sets: straight.then_some(decided.sets),
                    all: Some(all),
                    ..Default::default()
                };
                self.finding(&ask, &all, false)?;
            }
        }
        Ok(())
    }

    fn group(&mut self, group: &LiveGroup, keep: bool) -> Result<(), CoreError> {
        for exercise in &group.exercises {
            self.in_workout(exercise)?;
        }
        if group.exercises.len() < 2 {
            return Err(refused("a group is two lifts or more"));
        }
        self.rest_after_tests(group)?;
        self.mutation(workout_mutation::Mutation::GroupExercises(
            GroupExercisesRequest {
                workout_id: self.workout_id.clone(),
                exercises: group.exercises.clone(),
                rest_seconds: group.rest_seconds,
            },
        ))?;
        self.rest_in_group(&group.exercises, group.between_seconds, None)?;
        if keep {
            self.keeper.group(&group.exercises, group.rest_seconds)?;
        }
        Ok(())
    }
}

/// How many working sets a lift is asked to have: its number, or as many as
/// it lists.
fn count_asked(ask: &LiftAsk) -> Result<Option<usize>, CoreError> {
    let listed = (!ask.each.is_empty()).then_some(ask.each.len());
    let sets = match (ask.sets, listed) {
        (Some(n), Some(l)) if n != l as i32 => {
            return Err(refused(
                "`sets` is a number or a list of the lift's sets, not both",
            ))
        }
        (Some(n), _) => Some(n),
        (None, l) => l.map(|l| l as i32),
    };
    match sets {
        Some(n) if !(1..=MAX_WORKING_SETS).contains(&n) => {
            Err(refused(format!("`sets` is 1 to {MAX_WORKING_SETS}")))
        }
        n => Ok(n.map(|n| n as usize)),
    }
}

/// What a set is asked to be, in range and making sense. `measure` is what
/// it counts when it isn't told.
fn check_ask(ask: &SetAsk, whole_lift: bool, measure: i32) -> Result<(), CoreError> {
    if ask.weight.is_some_and(|w| !(0.0..=2000.0).contains(&w)) {
        return Err(refused("`weight_lb` is 0 to 2000"));
    }
    if ask.measure.is_some() && ask.reps.is_none() {
        return Err(refused("say how many seconds, metres or reps"));
    }
    let counts = ask.measure.unwrap_or(measure);
    if Measure::try_from(counts).is_err() {
        return Err(refused("no such measure"));
    }
    let reps = counts == Measure::Unspecified as i32;
    let most = if reps { 100 } else { 1000 };
    let in_reach = |n: i32| (1..=most).contains(&n);
    if ask.reps.is_some_and(|n| !in_reach(n)) || (ask.reps_high != 0 && !in_reach(ask.reps_high)) {
        return Err(refused(if reps {
            "`reps` is 1 to 100"
        } else {
            "`seconds` and `metres` are 1 to 1000"
        }));
    }
    if ask.reps_high != 0 {
        if !whole_lift {
            return Err(refused("a range of reps is a whole lift's, not one set's"));
        }
        if ask.reps.is_none_or(|low| ask.reps_high <= low) {
            return Err(refused(
                "a range of reps is a low and a higher number, like [8, 12]",
            ));
        }
    }
    if ask.rest_seconds.is_some_and(|r| !(0..=1800).contains(&r)) {
        return Err(refused("`rest_seconds` is 0 to 1800"));
    }
    let every = ask.every_seconds.filter(|e| *e != 0);
    if every.is_some_and(|e| !EVERY_SECONDS.contains(&e)) {
        return Err(refused("`every_seconds` is 10 to 600"));
    }
    if every.is_some() && ask.rest_seconds.is_some() {
        return Err(refused(
            "`every_seconds` takes the place of `rest_seconds`: give one",
        ));
    }
    let pace = ask.rep_ms.filter(|ms| *ms != 0);
    if pace.is_some_and(|ms| !REP_MS.contains(&ms) || ms % 500 != 0) {
        return Err(refused("`rep_seconds` is 1 to 30, by halves"));
    }
    let style = ask.style.filter(|s| *s != SetStyle::Unspecified as i32);
    if style.is_some_and(|s| SetStyle::try_from(s).is_err()) {
        return Err(refused("`style` is pulse or one_and_quarter"));
    }
    if !reps && (pace.is_some() || style.is_some()) {
        return Err(refused("a pace and a style are for sets counted in reps"));
    }
    Ok(())
}

/// `over` laid over `ask`: each field it gives.
fn overlay(ask: &mut SetAsk, over: &SetAsk) {
    if over.rest_seconds.is_some() {
        ask.every_seconds = None;
    }
    if over.every_seconds.is_some_and(|e| e > 0) {
        ask.rest_seconds = None;
    }
    if over
        .measure
        .is_some_and(|m| m != Measure::Unspecified as i32)
    {
        ask.rep_ms = None;
        ask.style = None;
    }
    *ask = SetAsk {
        weight: over.weight.or(ask.weight),
        reps: over.reps.or(ask.reps),
        reps_high: 0,
        measure: over.measure.or(ask.measure),
        amrap: over.amrap.or(ask.amrap),
        rest_seconds: over.rest_seconds.or(ask.rest_seconds),
        every_seconds: over.every_seconds.or(ask.every_seconds),
        rep_ms: over.rep_ms.or(ask.rep_ms),
        style: over.style.or(ask.style),
    };
}

/// What changes of `set` to make it as asked; None when nothing does.
/// `rest` is the lift's own, for a set taken off an interval.
fn plan_of(set: &ProposedSet, ask: &SetAsk, rest: i32) -> Result<Option<SetPlan>, CoreError> {
    let mut plan = SetPlan {
        target_weight: ask.weight,
        target_reps: ask.reps,
        rest_seconds: ask.rest_seconds,
        amrap: ask.amrap,
        measure: ask.measure,
        every_seconds: ask.every_seconds,
        rep_ms: ask.rep_ms,
        style: ask.style,
        ..Default::default()
    };
    if ask.rest_seconds.is_some() && set.every_seconds > 0 {
        plan.every_seconds = Some(0);
    }
    if ask.every_seconds == Some(0) && set.every_seconds > 0 && ask.rest_seconds.is_none() {
        plan.rest_seconds = Some(rest);
    }
    let amrap = set.role() == SetRole::Amrap;
    plan.target_weight = plan.target_weight.filter(|w| *w != set.target_weight);
    plan.target_reps = plan.target_reps.filter(|r| *r != set.target_reps);
    plan.rest_seconds = plan.rest_seconds.filter(|r| *r != set.rest_seconds);
    plan.amrap = plan.amrap.filter(|a| *a != amrap);
    plan.measure = plan.measure.filter(|m| *m != set.measure);
    plan.every_seconds = plan.every_seconds.filter(|e| *e != set.every_seconds);
    plan.rep_ms = plan.rep_ms.filter(|p| *p != set.rep_ms);
    plan.style = plan.style.filter(|s| *s != set.style);
    if plan == SetPlan::default() {
        return Ok(None);
    }
    let mut after = set.clone();
    as_planned(&mut after, &plan);
    let paced = after.rep_ms > 0 && after.measure == Measure::Unspecified as i32;
    let takes_ms = i64::from(COUNT_IN_MS) + i64::from(after.rep_ms) * i64::from(after.target_reps);
    if paced && after.every_seconds > 0 && takes_ms > i64::from(after.every_seconds) * 1000 {
        return Err(refused(format!(
            "{} reps at that pace take {} s with the count-in: longer than the {} s from one set to \
             the next",
            after.target_reps,
            (takes_ms + 999) / 1000,
            after.every_seconds
        )));
    }
    plan.proposed_set_id.clone_from(&set.id);
    Ok(Some(plan))
}

/// `set` with `plan` made to it, as the fold does it.
fn as_planned(set: &mut ProposedSet, plan: &SetPlan) {
    if let Some(weight) = plan.target_weight {
        set.target_weight = weight;
    }
    if let Some(reps) = plan.target_reps {
        set.target_reps = reps;
    }
    if let Some(rest) = plan.rest_seconds {
        set.rest_seconds = rest;
    }
    match (plan.amrap, set.role()) {
        (Some(true), _) => set.role = SetRole::Amrap as i32,
        (Some(false), SetRole::Amrap) => set.role = SetRole::Unspecified as i32,
        _ => {}
    }
    if let Some(measure) = plan.measure {
        set.measure = measure;
        if measure != Measure::Unspecified as i32 {
            set.rep_ms = 0;
            set.style = SetStyle::Unspecified as i32;
        }
    }
    set.every_seconds = plan.every_seconds.unwrap_or(set.every_seconds);
    set.rep_ms = plan.rep_ms.unwrap_or(set.rep_ms);
    set.style = plan.style.unwrap_or(set.style);
}

impl Call<'_> {
    /// The app's changes to the workout under way, all of them or none, and
    /// what of them is kept.
    pub fn edit_live(&mut self, req: EditLiveRequest) -> Result<EditLiveResponse, CoreError> {
        let mut copy = self.account.clone();
        let mut trial = Call::new(&mut copy, self.now_ms, self.event_id.clone());
        trial.set_options = self.set_options;
        trial.muscle_groups = self.muscle_groups;
        trial.utc_offset_seconds = self.utc_offset_seconds;
        let mut edits = LiveEdits::new(trial, &req.workout_id)?;
        for edit in &req.edits {
            edits.edit(edit, req.keep)?;
        }
        let change = edits.finish()?;
        let kept = change.kept;
        if !req.check {
            self.all_or_none(|call| {
                if kept.changes_program() {
                    call.keep(&kept)?;
                }
                if !change.mutations.is_empty() {
                    call.run_workout_ops(&req.workout_id, &change.mutations)?;
                }
                Ok(())
            })?;
        }
        Ok(EditLiveResponse {
            workout_state: Some(if req.check {
                View::new(&copy, self.now_ms).workout_response(&req.workout_id)?
            } else {
                self.view().workout_response(&req.workout_id)?
            }),
            fields: kept.fields,
            lines: kept.lines,
            kept: kept.values,
            can_keep: kept.can_keep,
            event_ids: self.workout_events(),
        })
    }

    /// The events of the workout this call has recorded: what takes the
    /// change back.
    pub(super) fn workout_events(&self) -> Vec<String> {
        self.events
            .iter()
            .filter(|e| e.workout_id().is_some())
            .map(|e| e.id.clone())
            .collect()
    }

    /// A change to the workout under way taken back whole, today's workout
    /// and what it kept in the programme, or refused with neither changed.
    pub fn revert_change(
        &mut self,
        req: RevertChangeRequest,
    ) -> Result<RevertChangeResponse, CoreError> {
        if !self.revert_changes {
            return Err(refused("Not every app reads a change taken back yet"));
        }
        let mut kept = keep::undone(self.account, &req.kept)?;
        if !req.program_id.is_empty() {
            let programs = &self.account.programs;
            let made = programs.iter().find(|p| p.id == req.program_id);
            let before = made.and_then(|p| self.account.program_to_undo(p.at_ms));
            let (_, before) = before.ok_or_else(keep::changed_since)?;
            kept.program = Some((*before.program.0).clone());
        }
        self.all_or_none(|call| {
            if kept.changes_program() {
                call.keep(&kept)?;
            }
            if !req.event_ids.is_empty() {
                call.record(Fact::ChangeReverted(ChangeReverted {
                    workout_id: req.workout_id.clone(),
                    event_ids: req.event_ids.clone(),
                }))?;
            }
            Ok(())
        })?;
        Ok(RevertChangeResponse {
            workout_state: Some(self.view().workout_response(&req.workout_id)?),
        })
    }
}
