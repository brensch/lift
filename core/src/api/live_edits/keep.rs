//! What of a change to a workout is kept from now on: the lifts and fields
//! in this change, as named programme edits, never what the workout has
//! become.

use serde_json::{json, Value};

use super::super::change_lines::weight_text;
use super::*;
use crate::pb::{KeptEdit, KeptState};
use crate::pb::{LiftWeight, PlanReasonKind, PlannedSet};
use crate::phase;
use crate::program::{
    edit, Context, Progression, Reps, Resolved, Role, Scheme, Settings, Step, StepCount, Style,
    STRAIGHT,
};
use crate::weight_units::AppWeightUnit;
use crate::workout::{scaled, share};

/// What is kept of a run of changes.
#[derive(Clone, Debug, Default)]
pub struct Kept {
    /// The programme's own edits, in order.
    pub edits: Vec<Value>,
    /// The programme they make of the account's.
    pub program: Option<Program>,
    /// Only this workout of it changes.
    pub(super) workout: Option<WorkoutDef>,
    /// By-hand numbers changed: a lift's sets cleared, or put back.
    pub overrides: Vec<OverrideSet>,
    pub fields: Vec<KeptField>,
    pub lines: Vec<String>,
    pub values: Vec<KeptEdit>,
    pub can_keep: bool,
}

impl Kept {
    pub fn changes_program(&self) -> bool {
        self.program.is_some() || !self.overrides.is_empty()
    }
}

impl Call<'_> {
    /// What a change kept, written.
    pub(super) fn keep(&mut self, kept: &Kept) -> Result<(), CoreError> {
        for set in &kept.overrides {
            self.record(Fact::OverrideSet(set.clone()))?;
        }
        if let Some(workout) = &kept.workout {
            self.edit(WorkoutsEdit::Save {
                workout: Box::new(workout.clone()),
            })?;
        } else if let Some(program) = &kept.program {
            let problems =
                self.record_program(program.clone(), AUTHOR_APP, "Changed during a workout")?;
            if let Some(problem) = problems.iter().find(|p| p.error) {
                return Err(refused(problem.message.clone()));
            }
        }
        Ok(())
    }
}

/// Where a line stands: what reaches other workouts first.
const ABOUT_OTHER_WORKOUTS: u8 = 0;
const ABOUT_THIS_LIFT: u8 = 1;

/// The most lines said before a change is saved.
const MAX_LINES: usize = 2;

/// Gathers what is kept, change by change.
#[derive(Clone)]
pub(super) struct Keeper {
    /// The programme's workout this one came from; None: nothing is kept.
    workout: Option<String>,
    before: ProgramRef,
    program: Program,
    edits: Vec<Value>,
    cleared: Vec<OverrideSet>,
    restores: Vec<KeptEdit>,
    /// What is in force now (a deload's own included), and the programme's
    /// phase a change is written to.
    now: Option<phase::PhaseAt>,
    runs: Option<String>,
    /// Scheme names sessions were done with: never used for another.
    known_schemes: BTreeSet<String>,
    fields: Vec<KeptField>,
    lines: Vec<(u8, String)>,
    /// What each lift's kept sets are shares of, for the workout to say.
    pub(super) lift_weights: Vec<LiftWeight>,
    /// The change in hand was itself asked to be kept, and its first field.
    strict: bool,
    from: usize,
}

impl Keeper {
    pub(super) fn new(account: &Account, template: &str, now_ms: i64) -> Self {
        let now = phase::at(account, &account.program, now_ms);
        let runs = now.as_ref().and_then(|at| {
            let of = if at.detour {
                at.next.as_ref()
            } else {
                Some(&at.phase)
            };
            of.map(|p| p.id.clone()).filter(|id| !id.is_empty())
        });
        let known_schemes = account
            .workouts
            .iter()
            .flat_map(|w| &w.exercise_logs)
            .filter_map(|log| log.decision.as_ref())
            .map(|d| d.scheme.clone())
            .collect();
        Self {
            workout: account.program.workout(template).map(|w| w.id.clone()),
            before: account.program.clone(),
            program: (*account.program.0).clone(),
            edits: Vec::new(),
            cleared: Vec::new(),
            restores: Vec::new(),
            now,
            runs,
            known_schemes,
            fields: Vec::new(),
            lines: Vec::new(),
            lift_weights: Vec::new(),
            strict: false,
            from: 0,
        }
    }

    /// The workout is one of the programme's.
    pub(super) fn can_keep(&self) -> bool {
        self.workout.is_some()
    }

    pub(super) fn begin(&mut self, strict: bool) {
        self.strict = strict;
        self.from = self.fields.len();
    }

    /// A change asked to be kept is, whole, or it is refused.
    pub(super) fn end(&mut self) -> Result<(), CoreError> {
        let lost = self.fields[self.from..]
            .iter()
            .find(|f| f.state() == KeptState::JustToday);
        match lost.filter(|_| self.strict) {
            Some(f) => Err(refused(format!(
                "`{}` of {} can't be kept: {} Send it as its own change without `keep`",
                f.field, f.exercise, f.why
            ))),
            None => Ok(()),
        }
    }

    pub(super) fn finish(self) -> Result<Kept, CoreError> {
        let changed = self.program != *self.before.0;
        let mut values = self.restores;
        let mut workout = None;
        if let (true, Some(id)) = (changed, &self.workout) {
            values.extend(differences(&self.before, &self.program, id));
            // Nothing but this workout: the edit says only that.
            let mut only = (*self.before.0).clone();
            if let (Some(to), Some(at)) = (
                self.program.workout(id),
                only.workouts.iter().position(|w| w.id == *id),
            ) {
                only.workouts[at] = to.clone();
                workout = (only == self.program).then(|| to.clone());
            }
        }
        let mut lines = self.lines;
        lines.sort_by_key(|(order, _)| *order);
        let mut said: Vec<String> = Vec::new();
        for (_, line) in lines {
            if said.len() < MAX_LINES && !said.contains(&line) {
                said.push(line);
            }
        }
        Ok(Kept {
            edits: if changed { self.edits } else { Vec::new() },
            program: changed.then_some(self.program),
            workout,
            overrides: self.cleared,
            fields: self.fields,
            lines: said,
            values,
            can_keep: self.workout.is_some(),
        })
    }

    fn say(&mut self, order: u8, line: impl Into<String>) {
        self.lines.push((order, line.into()));
    }

    fn field(&mut self, exercise: &str, field: &str, state: KeptState, why: &str) {
        self.fields.push(KeptField {
            exercise: exercise.to_string(),
            field: field.to_string(),
            state: state as i32,
            why: why.to_string(),
        });
    }

    /// A change that is only ever for today.
    pub(super) fn todays(&mut self, exercise: &str, field: &str, why: &str) {
        self.field(exercise, field, KeptState::JustToday, why);
    }

    fn kept(&mut self, exercise: &str, field: &str) {
        self.field(exercise, field, KeptState::Kept, "");
    }

    /// The workout's id in the programme, or `field` said to be just for
    /// today when it isn't one of its workouts.
    fn workout_or(&mut self, exercise: &str, field: &str) -> Option<String> {
        let id = self.workout.clone();
        if id.is_none() {
            self.field(
                exercise,
                field,
                KeptState::JustToday,
                "This workout isn't one of the programme's.",
            );
        }
        id
    }

    fn edit(&mut self, edits: Vec<Value>) -> Result<(), CoreError> {
        if !edits.is_empty() {
            let edits: Vec<Value> = edits.into_iter().map(short).collect();
            self.program = program_edited(&self.program, &edits)?;
            self.edits.extend(edits);
        }
        Ok(())
    }

    fn lifts_of(&self, workout: &str) -> Vec<String> {
        self.program
            .workout(workout)
            .map(|w| w.exercises.clone())
            .unwrap_or_default()
    }

    // The workout's lifts.

    pub(super) fn add(&mut self, exercise: &str, before: &str) -> Result<(), CoreError> {
        let Some(id) = self.workout_or(exercise, "add") else {
            return Ok(());
        };
        let has = self.lifts_of(&id);
        let mut edits = Vec::new();
        if !has.iter().any(|l| l == exercise) {
            edits.push(
                json!({"set": format!("workouts[{id}].exercises[{exercise}]"), "value": exercise}),
            );
        }
        if has.iter().any(|l| l == before) {
            edits.push(json!({
                "move": format!("workouts[{id}].exercises[{exercise}]"),
                "before": format!("workouts[{id}].exercises[{before}]"),
            }));
        }
        self.edit(edits)?;
        self.kept(exercise, "add");
        Ok(())
    }

    pub(super) fn remove(&mut self, exercise: &str) -> Result<(), CoreError> {
        let Some(id) = self.workout_or(exercise, "remove") else {
            return Ok(());
        };
        let has = self.lifts_of(&id);
        if has.len() == 1 && has[0] == exercise {
            self.field(
                exercise,
                "remove",
                KeptState::JustToday,
                "It is the workout's only lift.",
            );
            return Ok(());
        }
        if has.iter().any(|l| l == exercise) {
            self.edit(vec![
                json!({"remove": format!("workouts[{id}].exercises[{exercise}]")}),
            ])?;
        }
        self.kept(exercise, "remove");
        Ok(())
    }

    pub(super) fn swap(&mut self, from: &str, to: &str) -> Result<(), CoreError> {
        let Some(id) = self.workout_or(to, "swap") else {
            return Ok(());
        };
        if !self.lifts_of(&id).iter().any(|l| l == from) {
            self.add(to, "")?;
            return Ok(());
        }
        let mut edits = vec![
            json!({"set": format!("workouts[{id}].exercises[{to}]"), "value": to}),
            json!({
                "move": format!("workouts[{id}].exercises[{to}]"),
                "before": format!("workouts[{id}].exercises[{from}]"),
            }),
        ];
        let mut groups = self
            .program
            .workout(&id)
            .map(|w| w.groups.clone())
            .unwrap_or_default();
        let mut grouped = false;
        for lift in groups.iter_mut().flat_map(|g| &mut g.exercises) {
            if lift == from {
                *lift = to.to_string();
                grouped = true;
            }
        }
        if grouped {
            edits.push(json!({"set": format!("workouts[{id}].groups"), "value": groups}));
        }
        edits.push(json!({"remove": format!("workouts[{id}].exercises[{from}]")}));
        self.edit(edits)?;
        self.kept(to, "swap");
        Ok(())
    }

    /// The workout's lifts in the order `today` has them; any it hasn't
    /// after, as they were.
    pub(super) fn order(&mut self, today: &[String]) -> Result<(), CoreError> {
        let Some(id) = self.workout_or("", "order") else {
            return Ok(());
        };
        let has = self.lifts_of(&id);
        let mut to: Vec<&String> = today.iter().filter(|l| has.contains(l)).collect();
        to.extend(has.iter().filter(|l| !today.contains(l)));
        if to.iter().copied().ne(&has) {
            let edits = to
                .into_iter()
                .map(|l| json!({"move": format!("workouts[{id}].exercises[{l}]")}))
                .collect();
            self.edit(edits)?;
        }
        self.kept("", "order");
        Ok(())
    }

    pub(super) fn group(&mut self, exercises: &[String], rest: i32) -> Result<(), CoreError> {
        let Some(id) = self.workout_or("", "group") else {
            return Ok(());
        };
        let has = self.lifts_of(&id);
        if exercises.iter().any(|l| !has.contains(l)) {
            self.field(
                "",
                "group",
                KeptState::JustToday,
                "Not all of them are in the programme's workout.",
            );
            return Ok(());
        }
        let mut groups = self.without(&id, exercises);
        groups.push(GroupDef {
            exercises: exercises.to_vec(),
            rest_seconds: (rest > 0).then_some(rest),
        });
        let mut edits = vec![json!({"set": format!("workouts[{id}].groups"), "value": groups})];
        // Done one after another, as today's are: a programme that lists
        // them another way would look changed from what was done.
        let first = has.iter().position(|l| exercises.contains(l));
        let mut to: Vec<&String> = has.iter().filter(|l| !exercises.contains(l)).collect();
        let at = first.unwrap_or(to.len()).min(to.len());
        to.splice(at..at, exercises);
        if to.iter().copied().ne(&has) {
            let moves = to.into_iter();
            edits.extend(moves.map(|l| json!({"move": format!("workouts[{id}].exercises[{l}]")})));
        }
        self.edit(edits)?;
        self.kept("", "group");
        Ok(())
    }

    pub(super) fn ungroup(&mut self, exercises: &[String]) -> Result<(), CoreError> {
        let Some(id) = self.workout_or("", "ungroup") else {
            return Ok(());
        };
        let groups = self.without(&id, exercises);
        self.edit(vec![
            json!({"set": format!("workouts[{id}].groups"), "value": groups}),
        ])?;
        self.kept("", "ungroup");
        Ok(())
    }

    /// The workout's groups with `exercises` out of them.
    fn without(&self, workout: &str, exercises: &[String]) -> Vec<GroupDef> {
        let groups = self
            .program
            .workout(workout)
            .map(|w| w.groups.clone())
            .unwrap_or_default();
        groups
            .into_iter()
            .map(|mut g| {
                g.exercises.retain(|l| !exercises.contains(l));
                g
            })
            .filter(|g| g.exercises.len() > 1)
            .collect()
    }

    pub(super) fn warmups_off(&mut self, exercise: &str) -> Result<(), CoreError> {
        if self.workout_or(exercise, "warmups").is_some() {
            self.put(exercise, "warmups", json!(false))?;
            self.kept(exercise, "warmups");
        }
        Ok(())
    }

    // A lift's settings in the workout.

    /// One of a lift's settings, where this workout does it: and in the
    /// phase under way when a phase sets it, or only there when another
    /// phase's own would be lost to the workout's.
    fn put(&mut self, exercise: &str, field: &str, value: Value) -> Result<(), CoreError> {
        let Some(id) = self.workout.clone() else {
            return Ok(());
        };
        let sets = |p: &program::Phase| {
            p.settings.sets_field(field)
                || p.lifts.get(exercise).is_some_and(|s| s.sets_field(field))
        };
        let running = self.runs.clone();
        let of = |p: &program::Phase| running.as_deref() == Some(p.id.as_str());
        // What the workout itself says wins over every phase already.
        let said_here = self
            .program
            .workout(&id)
            .and_then(|w| w.lifts.get(exercise))
            .is_some_and(|s| s.sets_field(field));
        let phased = |mine: bool| {
            let mut phases = self.program.phases.iter();
            !said_here && phases.any(|p| of(p) == mine && sets(p))
        };
        let (ours, others) = (phased(true), phased(false));
        let phase = running
            .as_deref()
            .filter(|_| ours || others)
            .and_then(|id| self.program.phase(id))
            .map(|p| (p.id.clone(), p.name.clone()));
        let here = phase.is_none() || !others;
        let mut edits = Vec::new();
        if let Some((phase_id, name)) = phase {
            edits.push(json!({
                "set": format!("phases[{phase_id}].lifts.{exercise}.{field}"),
                "value": value.clone(),
            }));
            let lift = self.name(exercise);
            let workout = self
                .program
                .workout(&id)
                .map(|w| w.name.clone())
                .unwrap_or_default();
            let until = if here {
                format!("until it ends, then stays in {workout}")
            } else {
                "until it ends".to_string()
            };
            self.say(
                ABOUT_OTHER_WORKOUTS,
                format!("You're in {name}, so this changes {lift} in every workout {until}."),
            );
        }
        if here {
            edits.push(json!({
                "set": format!("workouts[{id}].lifts.{exercise}.{field}"),
                "value": value,
            }));
        }
        self.edit(edits)
    }

    fn name(&self, exercise: &str) -> String {
        self.program.exercise_or_unknown(exercise).name.clone()
    }

    /// Which of a lift's sets, reps and rest its progression gives itself.
    pub(super) fn gives(&self, exercise: &str) -> (bool, bool, bool) {
        let rule = Rule::of(&self.settings(exercise).progression);
        (rule.gives_sets, rule.gives_reps, rule.gives_rest)
    }

    /// Whether a lift stays at a weight the programme names.
    pub(super) fn fixed(&self, exercise: &str) -> bool {
        matches!(
            self.settings(exercise).progression,
            Progression::Fixed { .. }
        )
    }

    fn settings(&self, exercise: &str) -> Resolved {
        self.program.resolve(
            exercise,
            Context {
                workout: self.workout.as_deref(),
                phase: self.now.as_ref().map(|at| &at.phase),
            },
        )
    }

    /// What `ask` changes of a lift that `today` was planned as `decision`,
    /// at `weight` now.
    pub(super) fn lift(
        &mut self,
        account: &Account,
        ask: &LiftAsk,
        all: &SetAsk,
        decision: &ExerciseDecision,
        weight: f32,
    ) -> Result<(), CoreError> {
        let ex = ask.exercise.as_str();
        let asked = asked_fields(ask, all);
        let counts = self.program.exercise_or_unknown(ex).measure;
        if self.workout.is_none() {
            for field in asked {
                self.workout_or(ex, field);
            }
            return Ok(());
        }
        let was = self.settings(ex);
        let by = Rule::of(&was.progression);
        let lighter = was.scale < 1.0;
        // In a deload the weight is already cut: what it was before.
        let full_weight = decision
            .reasons
            .iter()
            .rfind(|r| lighter && r.kind() == PlanReasonKind::Deload)
            .map_or(weight, |r| r.before);
        let mains = self.main_steps(&was.scheme);
        let (mut ask, all) = whole_lift(ask, all, &mains);
        let weighs = |one: &SetAsk| one.weight.is_some();
        if lighter && ask.each.iter().any(weighs) {
            // Its share of a cut weight says nothing of the weeks after.
            ask.each.iter_mut().for_each(|one| one.weight = None);
            self.field(ex, "weight_lb", KeptState::JustToday, LIGHTER_WEEK);
            self.say(ABOUT_THIS_LIFT, LIGHTER_WEEK);
        }
        let (ask, all) = (&ask, &all);
        let per_set = ask.each.iter().any(|one| *one != SetAsk::default());

        if let (Some(ms), false) = (all.rep_ms, ask.exercise.is_empty()) {
            self.put(ex, "rep_seconds", json!(seconds(ms)))?;
            self.kept(ex, "rep_seconds");
        }
        if let Some(rest) = all.rest_seconds {
            if by.gives_rest {
                self.field(ex, "rest_seconds", KeptState::JustToday, FROM_PROGRAMME);
            } else {
                self.put(ex, "rest_seconds", json!(rest))?;
                self.kept(ex, "rest_seconds");
            }
        }
        let as_lift = all.measure.is_none_or(|m| m == counts.to_proto() as i32);
        if let Some(reps) = all.reps.filter(|_| as_lift) {
            self.reps(ex, reps, all.reps_high, &was, &by)?;
        }

        let sets_change = ask.sets.is_some() || per_set;
        if sets_change && by.gives_sets {
            self.field(ex, "sets", KeptState::JustToday, FROM_PROGRAMME);
            self.say(
                ABOUT_THIS_LIFT,
                "Next time's sets and reps come from your programme.",
            );
        }
        let layout = Layout {
            program: &self.program,
            ask,
            all,
            was: &was,
            now: &self.settings(ex),
            planned_reps: all.reps.unwrap_or(decision.reps),
            weight: all.weight.unwrap_or(weight),
            planned: &decision.scheme_sets,
            unit: account.unit(),
            by_hand: self.by_hand(account, ex),
            sets_too: !by.gives_sets,
            reps_too: !by.gives_reps,
            whole_moves: !lighter && !matches!(by.kind, Kind::Given),
        }
        .work_out();
        // What can't be laid out as the programme's is just for today.
        let (layout, lost) = match layout {
            Ok(layout) => (layout, None),
            Err(CoreError::InvalidArgument(why)) => (LaidOut::default(), Some(why)),
            Err(e) => return Err(e),
        };
        if let Some(sets) = layout.sets {
            self.put(ex, "sets", json!(sets))?;
        }
        if let Some(scheme) = &layout.scheme {
            let name = self.scheme(ex, &was.scheme, scheme)?;
            if name != self.settings(ex).scheme {
                self.put(ex, "scheme", json!(name))?;
            }
        }
        if let Some(why) = &lost {
            self.field(ex, "sets", KeptState::JustToday, why);
        } else if sets_change && !by.gives_sets {
            self.kept(ex, "sets");
            self.clear_by_hand(account, ex);
        }
        for (field, given) in [
            ("amrap", all.amrap.is_some()),
            ("every_seconds", all.every_seconds.is_some()),
            ("style", all.style.is_some()),
            ("measure", all.measure.is_some()),
        ] {
            match &lost {
                _ if !given => {}
                Some(why) => self.field(ex, field, KeptState::JustToday, why),
                None => self.kept(ex, field),
            }
        }

        // Every set says nothing of strength: there is nothing for a
        // progression to go by, so it stays at its weight.
        let becomes_fixed = layout.says_nothing && !matches!(by.kind, Kind::Fixed);
        // Sets that count again: the weight kept still for the others goes.
        let said_nothing = !mains.is_empty() && mains.iter().all(|s| s.says_nothing(counts));
        let mut kind = by.kind;
        if said_nothing && layout.scheme.is_some() && !layout.says_nothing {
            self.climb_again(ex)?;
            kind = Rule::of(&self.settings(ex).progression).kind;
        }
        let to = layout.weight.or(all.weight);
        if let (Some(weight), false) = (layout.shares_of, lighter) {
            self.lift_weights.push(LiftWeight {
                exercise: ex.to_string(),
                weight,
            });
        }
        if becomes_fixed {
            let at = match to {
                Some(w) if !lighter => w,
                _ => full_weight,
            };
            self.put(
                ex,
                "progression",
                json!(Progression::Fixed { weight_lb: at }),
            )?;
            let stays = if at > 0.0 {
                format!("at {}", weight_text(at, account.unit()))
            } else {
                "as it is".to_string()
            };
            self.say(
                ABOUT_THIS_LIFT,
                format!("From now on the weight stays {stays} until you change it."),
            );
        }
        if let Some(to) = to {
            self.weight(ex, to, kind, becomes_fixed, lighter, decision.calibration)?;
        }
        Ok(())
    }

    /// The main sets a scheme lays out.
    fn main_steps(&self, scheme: &str) -> Vec<Step> {
        let mut steps = self
            .program
            .scheme(scheme)
            .map_or_else(straight_steps, |s| s.steps.clone());
        steps.retain(|s| s.role.is_main());
        steps
    }

    /// The by-hand number of sets still in force.
    fn by_hand(&self, account: &Account, ex: &str) -> Option<i32> {
        let cleared = self.cleared.iter().any(|c| c.exercise == ex);
        let over = account.overrides.get(ex).filter(|_| !cleared)?;
        over.sets
    }

    /// The weight `lift` fixed when its sets said nothing of strength, let
    /// go: the lift's own progression again.
    fn climb_again(&mut self, ex: &str) -> Result<(), CoreError> {
        let fixed = |s: Option<&Settings>| {
            s.is_some_and(|s| matches!(s.progression, Some(Progression::Fixed { .. })))
        };
        let mut edits = Vec::new();
        for p in &self.program.phases {
            if self.runs.as_deref() == Some(p.id.as_str()) && fixed(p.lifts.get(ex)) {
                edits.push(json!({"unset": format!("phases[{}].lifts.{ex}.progression", p.id)}));
            }
        }
        let workout = self
            .workout
            .as_deref()
            .and_then(|id| self.program.workout(id));
        if let Some(w) = workout.filter(|w| fixed(w.lifts.get(ex))) {
            edits.push(json!({"unset": format!("workouts[{}].lifts.{ex}.progression", w.id)}));
        }
        if edits.is_empty() {
            return Ok(());
        }
        self.edit(edits)?;
        if !matches!(self.settings(ex).progression, Progression::Fixed { .. }) {
            self.say(
                ABOUT_THIS_LIFT,
                "From now on its weight goes up with you again.",
            );
        }
        Ok(())
    }

    fn weight(
        &mut self,
        ex: &str,
        to: f32,
        kind: Kind,
        becomes_fixed: bool,
        lighter: bool,
        finding: bool,
    ) -> Result<(), CoreError> {
        const FIELD: &str = "weight_lb";
        if lighter {
            self.field(ex, FIELD, KeptState::JustToday, LIGHTER_WEEK);
            self.say(ABOUT_THIS_LIFT, LIGHTER_WEEK);
        } else if becomes_fixed {
            self.kept(ex, FIELD);
        } else {
            match kind {
                Kind::Fixed => {
                    self.put(
                        ex,
                        "progression",
                        json!(Progression::Fixed { weight_lb: to }),
                    )?;
                    self.kept(ex, FIELD);
                }
                Kind::Climbs if !finding => {
                    let why = "Next time's weight goes from what you lift today, either way.";
                    self.field(ex, FIELD, KeptState::CarriesOn, why);
                    self.say(ABOUT_THIS_LIFT, why);
                }
                Kind::Climbs => self.field(ex, FIELD, KeptState::CarriesOn, ""),
                Kind::Given => {
                    let why = "Next time's weight comes from your programme.";
                    self.field(ex, FIELD, KeptState::JustToday, why);
                    self.say(ABOUT_THIS_LIFT, why);
                }
            }
        }
        Ok(())
    }

    fn reps(
        &mut self,
        ex: &str,
        reps: i32,
        high: i32,
        was: &Resolved,
        by: &Rule,
    ) -> Result<(), CoreError> {
        const FIELD: &str = "reps";
        if by.gives_reps {
            self.field(ex, FIELD, KeptState::JustToday, FROM_PROGRAMME);
            self.say(
                ABOUT_THIS_LIFT,
                "Next time's sets and reps come from your programme.",
            );
            return Ok(());
        }
        if high > 0 {
            self.put(ex, FIELD, json!(Reps::Range(reps, high)))?;
            self.kept(ex, FIELD);
            return Ok(());
        }
        let (low, top) = (was.rep_low, was.rep_high);
        if by.ranges {
            if (low..=top).contains(&reps) && !(self.strict && reps != low) {
                let why = if by.picks_reps {
                    "Next time's reps are picked from your max.".to_string()
                } else if top > low {
                    let what = match self.program.exercise_or_unknown(ex).measure {
                        program::Measure::Reps => "Reps",
                        program::Measure::Seconds => "Seconds",
                        program::Measure::Metres => "Metres",
                    };
                    format!("{what} keep climbing from {reps}, up to {top}.")
                } else {
                    String::new()
                };
                if !why.is_empty() {
                    self.say(ABOUT_THIS_LIFT, why.clone());
                }
                self.field(ex, FIELD, KeptState::CarriesOn, &why);
                return Ok(());
            }
            let to = reps + (top - low);
            let value = if to > reps {
                self.say(
                    ABOUT_THIS_LIFT,
                    format!("From now on: {reps} to {to} reps."),
                );
                Reps::Range(reps, to)
            } else {
                Reps::One(reps)
            };
            self.put(ex, FIELD, json!(value))?;
        } else if reps != low {
            self.put(ex, FIELD, json!(Reps::One(reps)))?;
        }
        self.kept(ex, FIELD);
        Ok(())
    }

    /// A by-hand number with sets of its own would win over what is kept.
    fn clear_by_hand(&mut self, account: &Account, ex: &str) {
        let Some(sets) = self.by_hand(account, ex) else {
            return;
        };
        self.cleared.push(OverrideSet {
            exercise: ex.to_string(),
            clear_sets: true,
            ..Default::default()
        });
        self.restores.push(KeptEdit {
            path: format!("{BY_HAND}{ex}"),
            before_json: sets.to_string(),
            after_json: String::new(),
        });
        let name = self.name(ex);
        self.say(
            ABOUT_OTHER_WORKOUTS,
            format!("From now on changes {name}'s sets in every workout."),
        );
    }

    /// The name of a scheme that lays out `steps`, made from `from`: the
    /// one it came from when they are its own again, one made before, or a
    /// new one.
    fn scheme(&mut self, ex: &str, from: &str, steps: &[Step]) -> Result<String, CoreError> {
        let root = match self.program.scheme_root(from) {
            "" => STRAIGHT.to_string(),
            root => root.to_string(),
        };
        let straight = straight_steps();
        let of_root = self
            .program
            .scheme(&root)
            .map_or(straight.as_slice(), |s| s.steps.as_slice());
        if of_root == steps {
            return Ok(root);
        }
        if let Some((name, _)) = self
            .program
            .schemes
            .iter()
            .find(|(_, s)| s.like == root && s.steps == steps)
        {
            return Ok(name.clone());
        }
        let name = (1..)
            .map(|n| match n {
                1 => format!("{ex}_kept"),
                n => format!("{ex}_kept_{n}"),
            })
            .find(|n| !self.program.schemes.contains_key(n) && !self.known_schemes.contains(n))
            .expect("some number is free");
        let scheme = Scheme {
            like: root,
            steps: steps.to_vec(),
        };
        self.edit(vec![
            json!({"set": format!("schemes.{name}"), "value": scheme}),
        ])?;
        Ok(name)
    }
}

/// A list that gives every set the same reps, as the lift's own: they go on
/// from there. Reps alone, on sets counted another way, are that way's.
fn whole_lift(ask: &LiftAsk, all: &SetAsk, mains: &[Step]) -> (LiftAsk, SetAsk) {
    let (mut ask, mut all) = (ask.clone(), *all);
    let other = mains.first().and_then(|s| s.measure);
    let alike = mains.iter().all(|s| s.measure == other);
    if let (Some(measure), true) = (other, alike) {
        if all.reps.is_some() && all.measure.is_none() {
            all.measure = Some(measure.to_proto() as i32);
        }
    }
    let first = ask.each.first().and_then(|one| one.reps);
    let same = all.reps.is_none()
        && mains.iter().all(|s| s.measure.is_none())
        && ask
            .each
            .iter()
            .all(|one| one.reps == first && one.measure.is_none());
    if let (Some(reps), true) = (first, same) {
        all.reps = Some(reps);
        ask.each.iter_mut().for_each(|one| one.reps = None);
    }
    (ask, all)
}

const LIGHTER_WEEK: &str = "This is a lighter week, so the weight is just for today.";
const FROM_PROGRAMME: &str = "Its progression gives it.";

fn straight_steps() -> Vec<Step> {
    vec![Step {
        role: Role::Working,
        count: StepCount::Word("rest".into()),
        reps: None,
        fraction: 1.0,
        rest_seconds: None,
        every_seconds: None,
        on_miss: None,
        measure: None,
        rep_seconds: None,
        style: None,
    }]
}

fn seconds(ms: i32) -> f32 {
    ms as f32 / 1000.0
}

/// The fields a change to a lift names, as they are called where it's asked
/// for.
fn asked_fields(ask: &LiftAsk, all: &SetAsk) -> Vec<&'static str> {
    [
        ("weight_lb", all.weight.is_some()),
        ("reps", all.reps.is_some() && all.measure.is_none()),
        ("measure", all.measure.is_some()),
        ("amrap", all.amrap.is_some()),
        ("rest_seconds", all.rest_seconds.is_some()),
        ("every_seconds", all.every_seconds.is_some()),
        ("rep_seconds", all.rep_ms.is_some()),
        ("style", all.style.is_some()),
        ("sets", ask.sets.is_some() || !ask.each.is_empty()),
    ]
    .into_iter()
    .filter_map(|(field, given)| given.then_some(field))
    .collect()
}

/// How a progression moves a lift's weight.
#[derive(Clone, Copy, PartialEq)]
enum Kind {
    Fixed,
    /// From what was lifted.
    Climbs,
    /// From the max, or its own expression.
    Given,
}

/// What a progression decides itself, over the lift's settings.
struct Rule {
    kind: Kind,
    gives_sets: bool,
    gives_reps: bool,
    gives_rest: bool,
    /// It works through a range of reps, not at the bottom of one.
    ranges: bool,
    picks_reps: bool,
}

impl Rule {
    fn of(progression: &Progression) -> Self {
        let mut rule = Rule {
            kind: Kind::Climbs,
            gives_sets: false,
            gives_reps: false,
            gives_rest: false,
            ranges: false,
            picks_reps: false,
        };
        match progression {
            Progression::EstimatedMax => {
                rule.ranges = true;
                rule.picks_reps = true;
            }
            Progression::Double { .. } => rule.ranges = true,
            Progression::Linear { .. } => {}
            Progression::Fixed { .. } => rule.kind = Kind::Fixed,
            Progression::PercentOfMax { .. } => rule.kind = Kind::Given,
            Progression::Cycle { .. } => {
                rule.kind = Kind::Given;
                rule.gives_sets = true;
                rule.gives_reps = true;
            }
            Progression::Formula(f) => {
                rule.kind = Kind::Given;
                rule.gives_sets = f.sets.is_some();
                rule.gives_reps = true;
                rule.gives_rest = f.rest_seconds.is_some();
            }
        }
        rule
    }
}

/// A lift's sets as asked, over the ones its scheme lays out.
struct Layout<'a> {
    program: &'a Program,
    ask: &'a LiftAsk,
    all: &'a SetAsk,
    /// Its settings before this change, and with its plain fields made.
    was: &'a Resolved,
    now: &'a Resolved,
    /// The reps its rule gives today: a set of as many says nothing new.
    planned_reps: i32,
    /// What a set's own weight is a share of.
    weight: f32,
    by_hand: Option<i32>,
    /// Its number of sets, and sets of their own, can be kept.
    sets_too: bool,
    /// Its reps are the lift's to say, not its progression's.
    reps_too: bool,
    /// The next weight goes from what is lifted (or stays at it): with every
    /// set changed, they are shares of the heaviest. Otherwise the lift
    /// keeps its weight, which its other workouts go by too, and a heavier
    /// set is more than all of it.
    whole_moves: bool,
    /// Its sets as the workout planned them; none: straight.
    planned: &'a [PlannedSet],
    unit: AppWeightUnit,
}

/// What that comes to.
#[derive(Default)]
struct LaidOut {
    sets: Option<i32>,
    scheme: Option<Vec<Step>>,
    /// What the sets are now shares of, when that isn't the lift's weight.
    weight: Option<f32>,
    /// Every main set is counted another way than the lift, or is pulses.
    says_nothing: bool,
    /// What the sets given weights of their own are shares of.
    shares_of: Option<f32>,
}

impl Layout<'_> {
    fn work_out(&self) -> Result<LaidOut, CoreError> {
        let was = self
            .program
            .scheme(&self.was.scheme)
            .map_or_else(straight_steps, |s| s.steps.clone());
        let mut steps = was.clone();
        for step in steps.iter_mut().filter(|s| s.role.is_main()) {
            self.for_every(step);
        }
        let ours = self.sets_too;
        let count = self.ask.sets.filter(|_| ours);
        let each: &[SetAsk] = if ours { &self.ask.each } else { &[] };
        let differ = each.iter().any(|one| *one != SetAsk::default());
        let rest = steps.iter().any(|s| s.count.is_rest());
        let extras = steps.iter().any(|s| !s.role.is_main());
        let (mut sets, mut weight, mut shares_of) = (None, None, None);
        if differ || (count.is_some() && (!rest || extras)) {
            let mut one_by_one = self.expand(&steps);
            if let Some(n) = count {
                let last = one_by_one.last().cloned();
                one_by_one.truncate(n as usize);
                while one_by_one.len() < n as usize {
                    one_by_one.extend(last.clone());
                }
            } else if let Some(far) = each
                .iter()
                .rposition(|one| *one != SetAsk::default())
                .filter(|i| *i >= one_by_one.len())
            {
                return Err(refused(format!(
                    "the programme gives {} {} sets, so set {} is just for today",
                    self.ask.exercise,
                    one_by_one.len(),
                    far + 1
                )));
            }
            shares_of = self.for_each(&mut one_by_one, each)?;
            weight = shares_of.filter(|w| (w - self.weight).abs() > 0.05);
            let main = one_by_one.iter().filter(|s| s.role.is_main()).count() as i32;
            sets = Some(main);
            steps = compress(&one_by_one);
        } else if count.is_some() {
            sets = count;
        }
        let same_sets = self.by_hand.is_none() && sets == Some(self.now.sets);
        let says_nothing = steps
            .iter()
            .filter(|s| s.role.is_main())
            .all(|s| s.says_nothing(self.measure()));
        Ok(LaidOut {
            sets: sets.filter(|_| !same_sets),
            scheme: (steps != was).then_some(steps),
            weight,
            shares_of,
            says_nothing,
        })
    }

    fn measure(&self) -> program::Measure {
        self.program.exercise_or_unknown(&self.ask.exercise).measure
    }

    /// What every main set is asked to be, on one of the scheme's steps.
    /// What the lift's own settings now say is left to them.
    fn for_every(&self, step: &mut Step) {
        let all = self.all;
        if all.reps.is_some() && all.measure.is_none() && self.reps_too {
            step.reps = None;
        }
        if all.rest_seconds.is_some() {
            step.rest_seconds = None;
            step.every_seconds = None;
        }
        if all.rep_ms.is_some() {
            step.rep_seconds = None;
        }
        self.own(step, all, false);
    }

    /// What a set is asked to be that is the step's to say.
    fn own(&self, step: &mut Step, ask: &SetAsk, one: bool) {
        if let Some(measure) = ask.measure.and_then(|m| Measure::try_from(m).ok()) {
            let measure = program::Measure::from_proto(measure);
            step.measure = (measure != self.measure()).then_some(measure);
            if measure != program::Measure::Reps {
                step.rep_seconds = None;
                step.style = None;
            }
        }
        if one || ask.measure.is_some() {
            if let Some(reps) = ask.reps {
                let as_planned = step.measure.is_none() && reps == self.planned_reps;
                step.reps = (!as_planned).then_some(reps);
            }
        }
        if let (true, Some(rest)) = (one, ask.rest_seconds) {
            step.rest_seconds = (rest != self.now.rest_seconds).then_some(rest);
            step.every_seconds = None;
        }
        if let (true, Some(ms)) = (one, ask.rep_ms) {
            step.rep_seconds = (ms != self.now.rep_ms).then_some(seconds(ms));
        }
        if let Some(every) = ask.every_seconds {
            step.every_seconds = (every > 0).then_some(every);
            if every > 0 {
                step.rest_seconds = None;
            }
        }
        if let Some(style) = ask.style.and_then(|s| SetStyle::try_from(s).ok()) {
            step.style = match style {
                SetStyle::Unspecified => None,
                SetStyle::Pulse => Some(Style::Pulse),
                SetStyle::OneAndQuarter => Some(Style::OneAndQuarter),
            };
        }
        match (ask.amrap, step.role) {
            (Some(true), role) if role.is_main() => step.role = Role::Amrap,
            (Some(false), Role::Amrap) => step.role = Role::Working,
            _ => {}
        }
    }

    /// A scheme's steps set by set, as many as the lift's rule gives.
    fn expand(&self, steps: &[Step]) -> Vec<Step> {
        let numbered: i32 = steps
            .iter()
            .filter(|s| s.role.is_main())
            .filter_map(|s| match s.count {
                StepCount::Sets(n) => Some(n),
                StepCount::Word(_) => None,
            })
            .sum();
        let rule = self.by_hand.unwrap_or(self.now.sets);
        steps
            .iter()
            .flat_map(|step| {
                let count = match step.count {
                    StepCount::Sets(n) => n,
                    StepCount::Word(_) => rule - numbered,
                };
                // Which run of them the lift's number of sets fills is told
                // from the step they came from (`compress`).
                let one = Step {
                    count: match step.count {
                        StepCount::Sets(_) => StepCount::Sets(1),
                        StepCount::Word(_) => step.count.clone(),
                    },
                    ..step.clone()
                };
                std::iter::repeat_n(one, count.max(0) as usize)
            })
            .collect()
    }

    /// Each set as asked. What they are shares of, when their own weights
    /// make that another than the lift's.
    fn for_each(&self, steps: &mut [Step], each: &[SetAsk]) -> Result<Option<f32>, CoreError> {
        let given = |i: usize| each.get(i).is_some_and(|one| one.weight.is_some());
        // What each set weighs; a drop's share is multiplied through the
        // sets before it.
        let mut weighs: Vec<f32> = Vec::new();
        for (i, step) in steps.iter_mut().enumerate() {
            let ask = each.get(i).copied().unwrap_or_default();
            self.own(step, &ask, true);
            let of = match step.role {
                Role::Drop => weighs.last().copied().unwrap_or(self.weight),
                _ => self.weight,
            };
            weighs.push(ask.weight.unwrap_or(of * step.fraction));
        }
        if !(0..steps.len()).any(given) {
            return Ok(None);
        }
        // Each main set, and the share the workout planned it at.
        let mains: Vec<(usize, f32)> = (0..steps.len())
            .filter(|i| steps[*i].role.is_main())
            .map(|i| {
                (
                    i,
                    self.planned.get(i).map_or(1.0, |set| share(set.fraction)),
                )
            })
            .collect();
        // Given the weight it has anyway, it is where it was planned.
        for (i, share) in &mains {
            let has = scaled(
                self.program,
                &self.ask.exercise,
                self.weight,
                *share,
                self.unit,
            );
            if given(*i) && (weighs[*i] - has).abs() <= 0.05 {
                weighs[*i] = self.weight * share;
            }
        }
        let stands = |(i, share): &(usize, f32)| (weighs[*i] - self.weight * share).abs() <= 0.05;
        // With no main set left where it was planned, it is the lift that has
        // moved, to what those nearest all of it say. Otherwise it stays, and
        // those changed are more or less of it.
        let whole = if self.whole_moves && !mains.iter().any(stands) {
            let far = |share: f32| (share - 1.0).abs();
            let nearest = mains.iter().map(|m| far(m.1)).fold(f32::INFINITY, f32::min);
            mains
                .iter()
                .filter(|(_, share)| far(*share) <= nearest + 1e-3)
                .map(|(i, share)| {
                    // A share is rounded, so what it is a share of is too.
                    let whole = weighs[*i] / share;
                    let near = self.program.snap_lb(&self.ask.exercise, whole, self.unit);
                    if (near - whole).abs() < 0.5 {
                        near
                    } else {
                        whole
                    }
                })
                .fold(0.0, f32::max)
        } else {
            self.weight
        };
        let stays = (whole - self.weight).abs() <= 0.05;
        for i in 0..steps.len() {
            let drop = steps[i].role == Role::Drop;
            // A set told nothing keeps its share while the whole stays; a
            // drop's is of the set before it.
            if !given(i) && (drop || stays) {
                continue;
            }
            let of = if drop && i > 0 { weighs[i - 1] } else { whole };
            if of <= 0.0 && weighs[i] <= 0.0 {
                steps[i].fraction = 1.0;
                continue;
            }
            let share = weighs[i] / of;
            let most = if drop { 0.99 } else { 1.5 };
            if of <= 0.0 || !(share > 0.0 && share <= most) {
                return Err(refused(format!(
                    "set {}'s weight is too far from the others' to keep",
                    i + 1
                )));
            }
            steps[i].fraction = (share * 1000.0).round() / 1000.0;
        }
        Ok(Some(whole))
    }
}

/// Sets as steps: each run of the same one. The lift's number of sets fills
/// the longest run of main sets that it did before, or the longest of any.
fn compress(sets: &[Step]) -> Vec<Step> {
    let mut runs: Vec<(Step, i32)> = Vec::new();
    // Whether each run has a set the number of sets filled.
    let mut filled: Vec<bool> = Vec::new();
    for set in sets {
        let one = Step {
            count: StepCount::Sets(1),
            ..set.clone()
        };
        if let Some((_, n)) = runs.last_mut().filter(|(step, _)| *step == one) {
            *n += 1;
        } else {
            runs.push((one, 1));
            filled.push(false);
        }
        if let Some(run) = filled.last_mut() {
            *run |= set.count.is_rest();
        }
    }
    let mut longest: Option<(usize, (bool, i32))> = None;
    for (i, (step, n)) in runs.iter().enumerate() {
        let run = (filled[i], *n);
        if step.role.is_main() && longest.is_none_or(|(_, most)| run > most) {
            longest = Some((i, run));
        }
    }
    runs.into_iter()
        .enumerate()
        .map(|(i, (step, n))| Step {
            count: if longest.is_some_and(|(l, _)| l == i) {
                StepCount::Word("rest".into())
            } else {
                StepCount::Sets(n)
            },
            ..step
        })
        .collect()
}

// Taking it back.

/// A path of this is a lift's by-hand number of sets.
const BY_HAND: &str = "by_hand.";

/// `value` with each number as short as says it: 0.939, not the
/// 0.9390000104904175 an f32 widens to. Long ones don't all read back as
/// they were written, and a change that doesn't isn't recorded.
fn short(value: Value) -> Value {
    match value {
        Value::Number(n) if n.is_f64() => {
            let wide = n.as_f64().unwrap_or_default();
            let narrow = wide as f32;
            let said = f64::from(narrow);
            if (said - wide).abs() > wide.abs() * 1e-12 {
                return Value::Number(n);
            }
            json!(narrow.to_string().parse::<f64>().unwrap_or(wide))
        }
        Value::Array(all) => all.into_iter().map(short).collect(),
        Value::Object(all) => all.into_iter().map(|(k, v)| (k, short(v))).collect(),
        other => other,
    }
}

fn text(value: Option<Value>) -> String {
    value.map(|v| v.to_string()).unwrap_or_default()
}

/// Every value that differs between two programmes in the workout `id`, in
/// the phases' lifts and in the layouts.
fn differences(before: &Program, after: &Program, id: &str) -> Vec<KeptEdit> {
    let mut out = Vec::new();
    let mut differ = |path: String, a: Option<Value>, b: Option<Value>| {
        if a != b {
            out.push(KeptEdit {
                path,
                before_json: text(a),
                after_json: text(b),
            });
        }
    };
    if let (Some(a), Some(b)) = (before.workout(id), after.workout(id)) {
        differ(
            format!("workouts[{id}].exercises"),
            Some(json!(a.exercises)),
            Some(json!(b.exercises)),
        );
        differ(
            format!("workouts[{id}].groups"),
            Some(json!(a.groups)),
            Some(json!(b.groups)),
        );
        each_setting(
            &format!("workouts[{id}].lifts"),
            &a.lifts,
            &b.lifts,
            &mut differ,
        );
    }
    for b in &after.phases {
        if let Some(a) = before.phase(&b.id) {
            each_setting(
                &format!("phases[{}].lifts", b.id),
                &a.lifts,
                &b.lifts,
                &mut differ,
            );
        }
    }
    // The layouts it made, or made again.
    let names: BTreeSet<&String> = before.schemes.keys().chain(after.schemes.keys()).collect();
    for name in names {
        // With its defaults, as `edit::part` reads it to compare.
        let scheme = |of: &Program| {
            let scheme = of.schemes.get(name)?;
            Some(crate::with_defaults(|| json!(scheme)))
        };
        differ(format!("schemes.{name}"), scheme(before), scheme(after));
    }
    out
}

fn each_setting(
    at: &str,
    before: &BTreeMap<String, Settings>,
    after: &BTreeMap<String, Settings>,
    differ: &mut impl FnMut(String, Option<Value>, Option<Value>),
) {
    let lifts: BTreeSet<&String> = before.keys().chain(after.keys()).collect();
    for lift in lifts {
        let fields = |of: &BTreeMap<String, Settings>| of.get(lift).map(|s| json!(s));
        let (a, b) = (fields(before), fields(after));
        for field in Settings::FIELDS {
            let value = |of: &Option<Value>| of.as_ref().and_then(|v| v.get(field).cloned());
            differ(format!("{at}.{lift}.{field}"), value(&a), value(&b));
        }
    }
}

pub(super) fn changed_since() -> CoreError {
    refused("The programme has changed since")
}

/// The programme with what `kept` changed put back; refused when any of it
/// has changed again since. A workout's list of lifts is put back lift by
/// lift, so others added or taken out since stay so.
pub(super) fn undone(account: &Account, kept: &[KeptEdit]) -> Result<Kept, CoreError> {
    let mut program = (*account.program.0).clone();
    let read = |json: &str| -> Result<Option<Value>, CoreError> {
        if json.is_empty() {
            return Ok(None);
        }
        serde_json::from_str(json)
            .map(Some)
            .map_err(|_| refused("Not a kept change"))
    };
    let mut overrides = Vec::new();
    // A layout it did away with is there again before anything uses it. Then
    // a workout's lifts: taking one out takes its settings too. A layout it
    // made goes last, once nothing uses it.
    let mut order: Vec<&KeptEdit> = kept.iter().collect();
    order.sort_by_key(|k| match k.path.starts_with("schemes.") {
        true if k.before_json.is_empty() => 3,
        true => 0,
        false if k.path.ends_with(".exercises") => 1,
        false => 2,
    });
    let now = program.clone();
    for k in order {
        let (before, after) = (read(&k.before_json)?, read(&k.after_json)?.map(short));
        if let Some(ex) = k.path.strip_prefix(BY_HAND) {
            let sets = before.and_then(|v| v.as_i64()).map(|n| n as i32);
            if !account.overrides.get(ex).is_some_and(|o| o.sets.is_none()) {
                return Err(changed_since());
            }
            overrides.push(OverrideSet {
                exercise: ex.to_string(),
                sets,
                clear_sets: true,
                ..Default::default()
            });
            continue;
        }
        let edits = if k.path.ends_with(".exercises") {
            lifts_back(&program, &k.path, before, after)
        } else if edit::part(&now, &k.path)
            .ok()
            .filter(|v| !v.is_null())
            .map(short)
            == after
        {
            vec![match before {
                Some(value) => json!({"set": k.path, "value": value}),
                None => json!({"unset": k.path}),
            }]
        } else {
            return Err(changed_since());
        };
        if !edits.is_empty() {
            program = program_edited(&program, &edits)?;
        }
    }
    let changed = program != *account.program.0;
    Ok(Kept {
        program: changed.then_some(program),
        overrides,
        ..Default::default()
    })
}

/// A workout's lifts back to `before`: those added since taken out, those
/// taken out put back where they were, and moved back if they were moved.
/// Any other lift stays.
fn lifts_back(
    program: &Program,
    path: &str,
    before: Option<Value>,
    after: Option<Value>,
) -> Vec<Value> {
    let names = |v: Option<Value>| -> Vec<String> {
        v.and_then(|v| serde_json::from_value(v).ok())
            .unwrap_or_default()
    };
    let (before, after) = (names(before), names(after));
    let now = names(edit::part(program, path).ok());
    let mut edits: Vec<Value> = before
        .iter()
        .filter(|l| !after.contains(l) && !now.contains(l))
        .map(|l| json!({"set": format!("{path}[{l}]"), "value": l}))
        .collect();
    edits.extend(
        after
            .iter()
            .filter(|l| !before.contains(l) && now.contains(l))
            .map(|l| json!({"remove": format!("{path}[{l}]")})),
    );
    // Only taken out, with nothing moved: what was moved since stays so.
    let both = |of: &[String], other: &[String]| -> Vec<String> {
        of.iter().filter(|l| other.contains(l)).cloned().collect()
    };
    let gone = before.iter().any(|l| !after.contains(l));
    if !gone && both(&before, &after) == both(&after, &before) {
        return edits;
    }
    let there = |l: &&String| now.contains(l) || !after.contains(l);
    let others: Vec<&String> = now
        .iter()
        .filter(|l| !before.contains(l) && !after.contains(l))
        .collect();
    edits.extend(
        before
            .iter()
            .filter(there)
            .chain(others)
            .map(|l| json!({"move": format!("{path}[{l}]")})),
    );
    edits
}
