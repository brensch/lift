//! What a change would do, in the words its card shows, a line each.

use super::net_lines::{About, Said};
use super::set_words::{count_words, every_words, pace_words, sets_words, style_words};
use super::*;
use crate::pb::{ChangeVerb, LiftPlan, PlanSetsRequest, PlannedSet, ProposedSet, SetRole};
use crate::program::edit::NO_MUSCLES;

/// Said of a programme change none of the rest says anything of.
const OTHER_DETAILS: &str = "Programme: Other details changed";

/// What stopped a change, for the app to say in its own words
/// (`Change.problem_code`).
pub(super) fn problem_code_of(error: &CoreError) -> &'static str {
    let CoreError::InvalidArgument(why) = error else {
        return "";
    };
    if why.contains("there is none named") {
        "gone"
    } else if why.contains("another group is called") {
        "name_taken"
    } else if why.contains(NO_MUSCLES) {
        "old_muscles"
    } else {
        ""
    }
}

/// What a step of a change does, in lines: its own, then what its programme
/// changes.
pub fn does(step: &ChangeStep) -> Vec<String> {
    let mut lines = step.lines.clone();
    for workout in &step.in_workouts {
        let from_now_on = |line: &String| format!("From now on, in {}: {line}", workout.name);
        lines.extend(workout.lines.iter().map(from_now_on));
    }
    let Some(diff) = &step.diff else {
        return lines;
    };
    lines.extend(diff.workouts.iter().map(|w| {
        let verb = match ChangeVerb::try_from(w.verb) {
            Ok(ChangeVerb::Add) => "Added",
            Ok(ChangeVerb::Remove) => "Removed",
            _ => "Changed",
        };
        let with = w.exercises_done.join("; ");
        if with.is_empty() {
            format!("{}: {verb}", w.name)
        } else {
            format!("{}: {verb}, {with}", w.name)
        }
    }));
    // One a workout's own lines say already is not said again.
    let said = |name: &str| {
        let its = format!("{name}: ");
        let mut lines = step.in_workouts.iter().flat_map(|w| &w.lines);
        lines.any(|line| line.starts_with(&its))
    };
    lines.extend(
        diff.lifts
            .iter()
            .filter(|l| !said(&l.name))
            .map(|l| format!("{}: Sets, rest or progression changed", l.name)),
    );
    lines.extend(
        diff.numbers
            .iter()
            .map(|n| format!("{}: {} → {}", n.path, n.before, n.after)),
    );
    lines
}

impl<'a> View<'a> {
    /// Every change sent to the account: waiting first, oldest first, then
    /// the answered, newest first.
    pub fn get_changes(&self) -> GetChangesResponse {
        let changes = self.changes();
        GetChangesResponse {
            pending: changes
                .iter()
                .filter(|c| c.state == ChangeState::Unspecified as i32)
                .count() as i32,
            changes,
        }
    }

    /// What the app and an assistant show of each change sent to the
    /// account (`get_changes`' order): who, what it does in words and, for
    /// a programme, against the programme now; and, while it waits,
    /// whether it still applies.
    pub fn changes(&self) -> Vec<Change> {
        let changes = &self.account.changes;
        let waiting = changes.iter().filter(|c| c.answer.is_none());
        let answered = changes.iter().rev().filter(|c| c.answer.is_some());
        waiting.chain(answered).map(|c| self.change(c)).collect()
    }

    pub(super) fn change(&self, c: &crate::account::Change) -> Change {
        use crate::account::ChangeAnswer;
        let p = &c.proposed;
        let (state, answered_at_ms) = match c.answer {
            None => (ChangeState::Unspecified, 0),
            Some((ChangeAnswer::Accepted, at)) => (ChangeState::Accepted, at),
            Some((ChangeAnswer::Declined, at)) => (ChangeState::Declined, at),
            Some((ChangeAnswer::Withdrawn, at)) => (ChangeState::Withdrawn, at),
        };
        // Done on a copy: what accepting it would say now.
        let mut problem = String::new();
        let mut problem_code = "";
        let mut nothing_new = None;
        if c.answer.is_none() {
            let mut copy = self.account.clone();
            let accepted = Call::new(&mut copy, self.now_ms, c.id.clone()).accept_change(c);
            match accepted {
                Err(e) => {
                    problem_code = problem_code_of(&e);
                    problem = why_not(c, e);
                }
                Ok(_) if sets_program(p) => {
                    nothing_new = crate::plan::nothing_new(self.account, &copy, self.now_ms);
                }
                Ok(_) => {}
            }
        }
        Change {
            id: c.id.clone(),
            at_ms: c.at_ms,
            from: p.from.clone(),
            from_name: p.from_name.clone(),
            via: p.via.clone(),
            note: p.note.clone(),
            title: p.title.clone(),
            state: state as i32,
            answered_at_ms,
            // A workout goes on, or ends: what can't be made to it now
            // never can.
            lapsed: !problem.is_empty()
                && p.ops
                    .iter()
                    .any(|op| matches!(op, ChangeOp::Workout { .. } | ChangeOp::Discard { .. })),
            problem,
            problem_code: problem_code.into(),
            nothing_new: nothing_new.is_some(),
            held_by_phase: nothing_new.map(|n| n.phase).unwrap_or_default(),
            // Only while it waits, and only for a whole programme: one made
            // as edits goes on the programme as it is.
            program_moved: c.answer.is_none()
                && p.ops
                    .iter()
                    .any(|op| matches!(op, ChangeOp::SetProgram { edits, .. } if edits.is_empty()))
                && c.base != self.account.digest(),
            replaced_by: c.replaced_by.clone(),
            steps: self.steps_of(c),
        }
    }

    /// What a change does, step by step: today first, then what is so from
    /// now on. Answered, what was said of it then.
    pub(super) fn steps_of(&self, c: &crate::account::Change) -> Vec<ChangeStep> {
        if c.answer.is_some() && !c.said.is_empty() {
            return vec![ChangeStep {
                lines: c.said.clone(),
                ..Default::default()
            }];
        }
        let ops = c.proposed.ops.iter();
        let (today, after): (Vec<_>, Vec<_>) =
            ops.partition(|op| matches!(op, ChangeOp::Workout { .. }));
        let all = today.into_iter().chain(after);
        all.flat_map(|op| self.change_steps(op)).collect()
    }

    /// A lift said to be another all along, and what that does to the past.
    fn folded_line(&self, exercise: &str, into: &str, lift: &dyn Fn(&str) -> String) -> String {
        let mut out = format!("{}: The same lift as {}", lift(exercise), lift(into));
        let has = |r: &&std::sync::Arc<crate::history::WorkoutRecord>| {
            r.proposed_sets.iter().any(|s| s.exercise == exercise)
        };
        let done = self.account.workouts.iter().filter(has).count();
        if done > 0 {
            let workouts = if done == 1 { "workout" } else { "workouts" };
            out.push_str(&format!(". Its {done} {workouts} become {}'s", lift(into)));
            let program = self.program();
            if program.weights(exercise) != program.weights(into) {
                out.push_str(", so past weeks count differently too");
            }
        }
        out
    }

    /// What one change to a workout does, in words.
    pub(super) fn mutation_words(
        &self,
        workout_id: &str,
        m: &workout_mutation::Mutation,
    ) -> Vec<String> {
        let unit = self.account.unit();
        let lift = |key: &str| self.program().exercise_or_unknown(key).name.clone();
        let record = self.account.workout(workout_id);
        let measure = |key: &str| self.lift_measure(record, key);
        mutation_lines(m, record, &lift, &measure, &|lb| weight_text(lb, unit))
    }

    /// What a lift counts: as the workout has it, or, new to that, as the
    /// programme does.
    fn lift_measure(&self, record: Option<&WorkoutRecord>, exercise: &str) -> i32 {
        record
            .and_then(|r| r.program.exercise(exercise))
            .unwrap_or_else(|| self.program().exercise_or_unknown(exercise))
            .measure
            .to_proto() as i32
    }

    /// One op as the app shows it: what it does to each exercise and to the
    /// muscle groups on its own, then the rest.
    pub(super) fn change_steps(&self, op: &ChangeOp) -> Vec<ChangeStep> {
        let ChangeOp::SetProgram { program, edits, .. } = op else {
            return vec![self.change_step(op)];
        };
        let (now, groups) = (self.program(), &self.account.muscle_groups);
        let sent = if now.small() {
            program_sent(now, groups, program, edits).ok()
        } else {
            None
        };
        let Some((after, groups_after)) = sent else {
            return vec![self.change_step(op)];
        };
        let mut steps = self.exercise_steps(&after, &groups_after);
        if *groups != groups_after {
            steps.push(self.groups_step(&after, &groups_after));
        }
        let mut rest = self.change_step(op);
        let says_nothing = rest.lines == [OTHER_DETAILS] && !steps.is_empty();
        if !says_nothing {
            rest.note = String::new();
            steps.insert(0, rest);
        }
        if let (Some(first), ChangeOp::SetProgram { note, .. }) = (steps.first_mut(), op) {
            first.note.clone_from(note);
        }
        steps
    }

    /// One op in one step: its facts, and a few lines in words.
    pub(super) fn change_step(&self, op: &ChangeOp) -> ChangeStep {
        let unit = self.account.unit();
        let weight = |lb: f32| weight_text(lb, unit);
        let lift = |key: &str| {
            self.program()
                .exercise(key)
                .map_or_else(|| key.to_string(), |e| e.name.clone())
        };
        let workout = |id: &str| self.account.workout(id);
        match op {
            ChangeOp::SetProgram {
                program,
                edits,
                note,
            } => {
                let groups = &self.account.muscle_groups;
                let after = program_sent(self.program(), groups, program, edits);
                let after = after.as_ref().map_or(&**program, |(program, _)| program);
                let mut diff = program_diff(self.program(), after);
                let mut in_workouts = super::kept_lines::in_workouts(self.program(), after, unit);
                // The one they are doing first: it is what they asked about.
                let doing = self.account.active_workout();
                let doing = doing.and_then(|w| after.workout(&w.workout.template_id));
                in_workouts.sort_by_key(|w| doing.is_none_or(|doing| doing.name != w.name));
                // Said lift by lift, a workout isn't "changed" as well.
                diff.workouts.retain(|w| {
                    w.verb != ChangeVerb::Change as i32
                        || !in_workouts.iter().any(|said| said.name == w.name)
                });
                // Its name, when that moves; and that something moves, when
                // it's none of what the diff says (a note, a form cue).
                let named = after.name.trim();
                let mut lines = phase_lines(self.program(), after);
                if !named.is_empty() && named != self.program().name {
                    lines.insert(0, format!("Programme: {named}"));
                }
                lines.extend(super::kept_lines::elsewhere(self.program(), after, unit));
                if lines.is_empty()
                    && diff.rotation_before == diff.rotation_after
                    && diff.workouts.is_empty()
                    && diff.lifts.is_empty()
                    && diff.numbers.is_empty()
                    && in_workouts.is_empty()
                {
                    lines.push(OTHER_DETAILS.into());
                }
                ChangeStep {
                    kind: "set_program".into(),
                    lines,
                    diff: Some(diff),
                    in_workouts,
                    note: note.clone(),
                    ..Default::default()
                }
            }
            ChangeOp::SetWeight(set) => {
                let line = if set.clear_sets {
                    format!(
                        "{}: Each workout's own number of sets, not the one set by hand",
                        lift(&set.exercise)
                    )
                } else if set.reps <= 0 {
                    format!("{}: Back to the programme's weights", lift(&set.exercise))
                } else {
                    let sets = set.sets.map(|s| format!(", {s} sets")).unwrap_or_default();
                    format!(
                        "{}: {} × {}{sets} next",
                        lift(&set.exercise),
                        weight(set.weight),
                        set.reps
                    )
                };
                ChangeStep {
                    kind: "set_weight".into(),
                    lines: vec![line],
                    exercise: set.exercise.clone(),
                    weight_lb: set.weight,
                    reps: set.reps,
                    sets: set.sets.unwrap_or_default(),
                    ..Default::default()
                }
            }
            ChangeOp::BodyWeight {
                weight_kg,
                measured_at_ms,
            } => ChangeStep {
                kind: "body_weight".into(),
                lines: vec![format!(
                    "Body weight: {}",
                    weight(crate::weight_units::kg_to_pounds(*weight_kg))
                )],
                weight_kg: *weight_kg,
                measured_at_ms: *measured_at_ms,
                ..Default::default()
            },
            ChangeOp::StartPhase {
                phase_id, deload, ..
            } => {
                let line = if *deload {
                    "Deload: Starts now".to_string()
                } else {
                    let name = self
                        .program()
                        .phase(phase_id)
                        .map_or_else(|| phase_id.clone(), |p| p.name.clone());
                    format!("{name}: Starts now")
                };
                ChangeStep {
                    kind: "start_phase".into(),
                    lines: vec![line],
                    phase_id: phase_id.clone(),
                    deload: *deload,
                    ..Default::default()
                }
            }
            ChangeOp::Discard { workout_id } => {
                let record = workout(workout_id);
                let name = record.map(|r| r.workout.name.clone()).unwrap_or_default();
                let started = record.map_or(0, |r| r.workout.started_at_ms);
                ChangeStep {
                    kind: "discard".into(),
                    lines: vec![if self.account.active_workout_id == *workout_id {
                        "This workout: Deleted".into()
                    } else {
                        format!("{name}, {}: Deleted", date_text(started, self.utc_offset()))
                    }],
                    workout_id: workout_id.clone(),
                    workout_name: name,
                    workout_started_at_ms: started,
                    ..Default::default()
                }
            }
            ChangeOp::SortLift { exercise, into, .. } => ChangeStep {
                kind: "sort_lift".into(),
                lines: vec![if into.is_empty() {
                    format!("{}: A lift of its own", lift(exercise))
                } else {
                    self.folded_line(exercise, into, &lift)
                }],
                exercise: exercise.clone(),
                ..Default::default()
            },
            ChangeOp::Workout {
                workout_id,
                mutations,
            } => {
                let record = workout(workout_id);
                let lines = self.workout_lines(workout_id, mutations, &lift);
                ChangeStep {
                    kind: "workout".into(),
                    lines,
                    workout_id: workout_id.clone(),
                    workout_name: record.map(|r| r.workout.name.clone()).unwrap_or_default(),
                    workout_started_at_ms: record.map_or(0, |r| r.workout.started_at_ms),
                    ..Default::default()
                }
            }
        }
    }
}

impl View<'_> {
    /// What a run of changes to one workout does, a line for each lift and
    /// each other thing.
    fn workout_lines(
        &self,
        workout_id: &str,
        mutations: &[WorkoutMutation],
        lift: &dyn Fn(&str) -> String,
    ) -> Vec<String> {
        let unit = self.account.unit();
        let weight = |lb: f32| weight_text(lb, unit);
        // Each said of the workout as the ones before it leave it.
        let mut copy = self.account.clone();
        let mut call = Call::new(&mut copy, self.now_ms, "shown");
        let mut new = NewSets::of(call.account, workout_id);
        let mut said = Vec::new();
        let mut changes = mutations.iter().filter_map(|m| m.mutation.as_ref());
        while let Some(m) = changes.next() {
            // A lift put somewhere, or in another's place, is said as the
            // one thing it is.
            let rest: Vec<_> = changes.clone().take(2).collect();
            let now = call.account.workout(workout_id);
            let measure = |key: &str| self.lift_measure(now, key);
            let placed = now.and_then(|now| placed(now, m, &rest, lift, &measure, &weight));
            let mut together = vec![m];
            match placed {
                Some((line, more)) => {
                    said.push(line);
                    together.extend(changes.by_ref().take(more));
                }
                None => {
                    let mut m = m.clone();
                    new.to_ids(&mut m);
                    for (about, part) in parts(&m, now) {
                        let rest = asks_rest(&part);
                        let lines = mutation_lines(&part, now, lift, &measure, &weight);
                        said.extend(lines.into_iter().map(|line| Said {
                            about: about.clone(),
                            line,
                            place: "Added".into(),
                            rest,
                        }));
                    }
                }
            }
            for m in together {
                let mut m = m.clone();
                new.to_ids(&mut m);
                let _ = call.apply_workout_changes(vec![WorkoutMutation { mutation: Some(m) }]);
                new.applied(call.account, workout_id);
            }
        }
        match (
            self.account.workout(workout_id),
            call.account.workout(workout_id),
        ) {
            (Some(before), Some(after)) => {
                super::net_lines::together(said, before, after, lift, unit)
            }
            _ => said.into_iter().map(|s| s.line).collect(),
        }
    }
}

/// Whether the set `id` is all its lift has beside its warmups.
fn only_set(record: Option<&WorkoutRecord>, id: &str) -> bool {
    let sets = || {
        let sets = record.into_iter().flat_map(|r| &r.proposed_sets);
        sets.filter(|s| !s.warmup && !s.cancelled)
    };
    let set = sets().find(|s| s.id == id);
    set.is_some_and(|set| sets().filter(|s| s.exercise == set.exercise).count() == 1)
}

/// Whether `m` gives sets a rest.
fn asks_rest(m: &workout_mutation::Mutation) -> bool {
    use workout_mutation::Mutation as M;
    match m {
        M::AddExercises(r) => r.lifts.iter().any(|l| l.rest_seconds.is_some()),
        M::PlanSets(r) => r.sets.iter().any(|p| p.rest_seconds.is_some()),
        _ => false,
    }
}

/// `m` lift by lift, and what each part is about.
fn parts(
    m: &workout_mutation::Mutation,
    record: Option<&WorkoutRecord>,
) -> Vec<(About, workout_mutation::Mutation)> {
    use workout_mutation::Mutation as M;
    let whole = |about: About| vec![(about, m.clone())];
    match m {
        M::AddExercises(r) => r
            .exercises
            .iter()
            .map(|key| {
                let one = AddExercisesRequest {
                    exercises: vec![key.clone()],
                    ..r.clone()
                };
                (About::Lift(key.clone(), None), M::AddExercises(one))
            })
            .collect(),
        M::PlanSets(r) => {
            // The rest under way is no lift's sets to come.
            let done = |id: &String| {
                let mut done = record.into_iter().flat_map(|r| &r.completed_sets);
                done.any(|c| c.proposed_set_id == *id)
            };
            let lift_of = |plan: &SetPlan| {
                if done(&plan.proposed_set_id) {
                    return None;
                }
                let sets = record.into_iter().flat_map(|r| &r.proposed_sets);
                let mut sets = sets.filter(|s| s.id == plan.proposed_set_id);
                sets.next().map(|s| s.exercise.clone())
            };
            let mut by_lift: Vec<(Option<String>, Vec<SetPlan>)> = Vec::new();
            for plan in &r.sets {
                let key = lift_of(plan);
                match by_lift.iter_mut().find(|(k, _)| *k == key) {
                    Some((_, plans)) => plans.push(plan.clone()),
                    None => by_lift.push((key, vec![plan.clone()])),
                }
            }
            let part = |(key, sets): (Option<String>, Vec<SetPlan>)| {
                let about = key.map_or(About::Other, |key| About::Lift(key, None));
                (about, M::PlanSets(PlanSetsRequest { sets, ..r.clone() }))
            };
            by_lift.into_iter().map(part).collect()
        }
        M::AdjustExerciseWeight(r) => whole(About::Lift(r.exercise.clone(), None)),
        M::RemoveExercise(r) => whole(About::Removed(r.exercise.clone())),
        M::SkipWarmups(r) if r.proposed_set_id.is_empty() => {
            whole(About::Warmups(r.exercise.clone()))
        }
        M::ReorderExercises(r) => whole(About::Order(r.exercises.clone())),
        M::GroupExercises(r) => whole(About::Groups(r.exercises.clone())),
        M::UngroupExercises(r) => whole(About::Groups(r.exercises.clone())),
        _ => whole(About::Other),
    }
}

/// A planned set by its lift and its place among that lift's sets: "Squat
/// set 3".
pub(super) fn set_name(record: &WorkoutRecord, id: &str, lift: &dyn Fn(&str) -> String) -> String {
    let Some(set) = record.proposed_sets.iter().find(|s| s.id == id) else {
        return "a set".into();
    };
    let name = lift(&set.exercise);
    if set.warmup {
        return format!("{name} warm-up");
    }
    if set.calibration {
        return format!("{name} ramp set");
    }
    match super::set_names::place(record, id) {
        Some(n) => format!("{name} set {n}"),
        None => format!("{name} set taken out"),
    }
}

/// A weight in pounds as the person reads it, in their unit.
pub(super) fn weight_text(lb: f32, unit: crate::weight_units::AppWeightUnit) -> String {
    let (value, name) = match unit {
        crate::weight_units::AppWeightUnit::Kg => (unit.from_lb(lb), "kg"),
        crate::weight_units::AppWeightUnit::Lb => (lb, "lb"),
    };
    let text = format!("{:.1}", value);
    let text = text.strip_suffix(".0").unwrap_or(&text);
    format!("{text} {name}")
}

/// The day `at_ms` falls on, `utc_offset` seconds east of UTC, as
/// YYYY-MM-DD.
fn date_text(at_ms: i64, utc_offset: i32) -> String {
    // Days since 1970-01-01 to a civil date (Howard Hinnant's algorithm).
    let days = (at_ms + i64::from(utc_offset) * 1000).div_euclid(86_400_000);
    let z = days + 719_468;
    let era = z.div_euclid(146_097);
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let day = doy - (153 * mp + 2) / 5 + 1;
    let month = if mp < 10 { mp + 3 } else { mp - 9 };
    let year = yoe + era * 400 + i64::from(month <= 2);
    format!("{year:04}-{month:02}-{day:02}")
}

/// One change to a workout in words, a line for each thing it does: what it
/// is about, then what becomes of it ("Deadlift: 275 → 285 lb, 3 × 3").
fn mutation_lines(
    m: &workout_mutation::Mutation,
    record: Option<&WorkoutRecord>,
    lift: &dyn Fn(&str) -> String,
    measure: &dyn Fn(&str) -> i32,
    weight: &dyn Fn(f32) -> String,
) -> Vec<String> {
    use workout_mutation::Mutation as M;
    let names = |keys: &[String]| keys.iter().map(|k| lift(k)).collect::<Vec<_>>().join(", ");
    let set_name = |id: &str| record.map_or_else(|| "a set".into(), |r| set_name(r, id, lift));
    let done_set = |id: &str| {
        record
            .and_then(|w| w.completed_sets.iter().find(|c| c.id == id))
            .map_or_else(
                || "a done set".to_string(),
                |c| set_name(&c.proposed_set_id),
            )
    };
    let left = |reps_left: i32| match RepsLeft::try_from(reps_left) {
        Ok(RepsLeft::ZeroToOne) => "0–1 more in the tank",
        Ok(RepsLeft::TwoToFour) => "2–4 more in the tank",
        Ok(RepsLeft::FivePlus) => "5 or more in the tank",
        Ok(RepsLeft::JustRight) => "just right",
        _ => "done",
    };
    let line = match m {
        M::AddExercises(r) => {
            return r
                .exercises
                .iter()
                .map(|k| {
                    let how = r
                        .lifts
                        .iter()
                        .find(|l| l.exercise == *k)
                        .map(|l| added_words(l, measure(k), weight))
                        .unwrap_or_default();
                    format!("{}: Added{how}", lift(k))
                })
                .collect()
        }
        M::RemoveExercise(r) => format!("{}: Removed", lift(&r.exercise)),
        M::AdjustExerciseWeight(r) => {
            let measure = measure(&r.exercise);
            // From the lift's next working set still to do, against its
            // weight now: "Squat: 205 → 225 lb, 3 × 5 from set 3".
            let next = record.and_then(|w| next_working_set(w, &r.exercise));
            let same = next.is_some_and(|(_, now)| now == r.working_weight);
            let mut parts = vec![match next {
                Some((_, now)) if now > 0.0 && now != r.working_weight => {
                    let now = weight(now);
                    let now = now.split(' ').next().unwrap_or(&now).to_string();
                    format!("{now} → {}", weight(r.working_weight))
                }
                _ => weight(r.working_weight),
            }];
            // Counted with the ones done.
            let in_all = if next.is_some_and(|(n, _)| n > 0) {
                " in all"
            } else {
                ""
            };
            match (r.sets, r.target_reps) {
                (0, 0) => {}
                (0, reps) => parts.push(count_words(reps, measure, false)),
                (sets, 0) => parts.push(format!("{sets} sets{in_all}")),
                (sets, reps) => {
                    let sets = sets_words(sets, &reps.to_string(), measure);
                    parts.push(format!("{sets}{in_all}"));
                }
            }
            // A weight it stays at isn't news beside what changes.
            if same && parts.len() > 1 {
                parts.remove(0);
            }
            // Some of its working sets are done already: those stay.
            let from = match next {
                Some((n, _)) if n > 0 => format!(" from set {}", n + 1),
                _ => String::new(),
            };
            format!("{}: {}{from}", lift(&r.exercise), parts.join(", "))
        }
        M::ReorderExercises(r) => format!("Order: {}", names(&r.exercises)),
        // One rest for many sets, said once a lift.
        M::PlanSets(r)
            if (r.sets.len() > 1
                || r.sets.iter().all(|p| only_set(record, &p.proposed_set_id)))
                && r.sets.iter().all(|p| {
                    p.rest_seconds.is_some()
                        && *p
                            == SetPlan {
                                proposed_set_id: p.proposed_set_id.clone(),
                                rest_seconds: r.sets[0].rest_seconds,
                                ..Default::default()
                            }
                }) =>
        {
            let mut lifts: Vec<String> = Vec::new();
            for p in &r.sets {
                let name = record
                    .and_then(|w| w.proposed_sets.iter().find(|s| s.id == p.proposed_set_id))
                    .map(|s| lift(&s.exercise));
                if let Some(name) = name.filter(|name| !lifts.contains(name)) {
                    lifts.push(name);
                }
            }
            let rest = r.sets[0].rest_seconds.unwrap_or_default();
            return lifts
                .into_iter()
                .map(|name| format!("{name}: Rest {rest} s"))
                .collect();
        }
        M::PlanSets(PlanSetsRequest { sets, .. })
            if sets.len() == 1
                && sets[0].rest_seconds.is_some()
                && record.is_some_and(|r| {
                    let mut done = r.completed_sets.iter();
                    done.any(|c| c.proposed_set_id == sets[0].proposed_set_id)
                }) =>
        {
            format!("This rest: {} s", sets[0].rest_seconds.unwrap_or_default())
        }
        M::PlanSets(r) => return plan_lines(&r.sets, record, lift, weight),
        M::GroupExercises(r) => format!(
            "{}: {}",
            if r.exercises.len() > 2 {
                "Circuit"
            } else {
                "Superset"
            },
            r.exercises
                .iter()
                .map(|k| lift(k))
                .collect::<Vec<_>>()
                .join(" + ")
        ),
        M::UngroupExercises(r) => format!("Ungroup: {}", names(&r.exercises)),
        M::SkipWarmups(r) if r.proposed_set_id.is_empty() => {
            format!("{}: No warm-ups", lift(&r.exercise))
        }
        M::SkipWarmups(r) => format!("{}: Skip", set_name(&r.proposed_set_id)),
        M::EditCompletedSet(r) => {
            format!(
                "{}: Corrected to {} × {}",
                done_set(&r.completed_set_id),
                weight(r.actual_weight),
                done_count(
                    record,
                    |c| c.id == r.completed_set_id,
                    |_| false,
                    r.actual_reps
                )
            )
        }
        M::CompleteSet(r) => format!(
            "{}: Done, {} × {}",
            set_name(&r.proposed_set_id),
            weight(r.actual_weight),
            done_count(
                record,
                |_| false,
                |s| s.id == r.proposed_set_id,
                r.actual_reps
            )
        ),
        M::DeleteCompletedSet(r) => format!("{}: Not done", done_set(&r.completed_set_id)),
        M::StartSet(r) => format!("{}: Start now", set_name(&r.proposed_set_id)),
        M::AnswerRung(r) if r.jump_lb > 0.0 => format!(
            "{}: {} more next",
            set_name(&r.proposed_set_id),
            weight(r.jump_lb)
        ),
        M::AnswerRung(r) => format!("{}: {}", set_name(&r.proposed_set_id), left(r.reps_left)),
        M::AnswerEffort(r) => format!("{}: {}", set_name(&r.proposed_set_id), left(r.reps_left)),
        M::AnswerLift(r) => {
            let said = match r.answer() {
                LiftAnswer::Easy => "Easy",
                LiftAnswer::Hard => "Hard",
                LiftAnswer::Perfect | LiftAnswer::Unspecified => "Perfect",
            };
            format!("{}: {said}", lift(&r.exercise))
        }
        M::WriteNote(r) if r.text.is_empty() => "Note: Removed".into(),
        M::WriteNote(r) if !r.set_id.is_empty() => {
            format!("Note on {}: {}", set_name(&r.set_id), r.text)
        }
        M::WriteNote(r) => format!("Note: {}", r.text),
        M::EndWorkout(_) => "Workout: Ended".into(),
        // Not sent (`Call::decided`).
        M::SetSession(_) => return Vec::new(),
    };
    vec![line]
}

/// A lift added and put in its place in one go: `m` adds it, and `next` (the
/// changes after) move it before another, or into the place of one they
/// then take out. Its line, and how many of `next` that covers.
fn placed(
    record: &WorkoutRecord,
    m: &workout_mutation::Mutation,
    next: &[&workout_mutation::Mutation],
    lift: &dyn Fn(&str) -> String,
    measure: &dyn Fn(&str) -> i32,
    weight: &dyn Fn(f32) -> String,
) -> Option<(Said, usize)> {
    use workout_mutation::Mutation as M;
    let (M::AddExercises(add), Some(M::ReorderExercises(order))) = (m, next.first()) else {
        return None;
    };
    let [added] = add.exercises.as_slice() else {
        return None;
    };
    // The order they had, with this one put in it, and nothing else moved.
    let mut had: Vec<&String> = Vec::new();
    for s in record.proposed_sets.iter().filter(|s| !s.cancelled) {
        if !had.contains(&&s.exercise) {
            had.push(&s.exercise);
        }
    }
    let without: Vec<&String> = order.exercises.iter().filter(|l| *l != added).collect();
    if without != had {
        return None;
    }
    let at = order.exercises.iter().position(|l| l == added)?;
    let how = add
        .lifts
        .iter()
        .find(|l| l.exercise == *added)
        .map(|l| added_words(l, measure(added), weight))
        .unwrap_or_default();
    let name = lift(added);
    let taken = at.checked_sub(1).map(|i| &order.exercises[i]);
    if let (Some(M::RemoveExercise(gone)), Some(taken)) = (next.get(1), taken) {
        if gone.exercise == *taken {
            let said = Said {
                about: About::Lift(added.clone(), Some(taken.clone())),
                line: format!("{name}: In place of {}{how}", lift(taken)),
                place: format!("In place of {}", lift(taken)),
                rest: false,
            };
            return Some((said, 2));
        }
    }
    let before = order.exercises.get(at + 1)?;
    let said = Said {
        about: About::Lift(added.clone(), None),
        line: format!("{name}: Added before {}{how}", lift(before)),
        place: format!("Added before {}", lift(before)),
        rest: asks_rest(m),
    };
    Some((said, 1))
}

/// Sets laid out one by one, those alike beside each other said once: "2 ×
/// 5", "1 × 5+ at 200 lb".
pub(super) fn layout_words(
    each: &[PlannedSet],
    measure: i32,
    weight: &dyn Fn(f32) -> String,
) -> Vec<String> {
    let mut parts = Vec::new();
    // A rest of its own is said of a set where they aren't all the same.
    let rests_differ = each.iter().any(|s| s.rest_seconds != each[0].rest_seconds);
    // Sets alike beside each other are said once.
    let mut runs: Vec<(i32, &PlannedSet)> = Vec::new();
    for set in each {
        match runs.last_mut() {
            Some((n, last)) if *last == set => *n += 1,
            _ => runs.push((1, set)),
        }
    }
    for (count, set) in runs {
        let counts = set.measure.unwrap_or(measure);
        let plus = if set.role() == SetRole::Amrap {
            "+"
        } else {
            ""
        };
        let mut said = sets_words(count, &format!("{}{plus}", set.reps), counts);
        if set.weight > 0.0 {
            said.push_str(&format!(" at {}", weight(set.weight)));
        }
        if set.style != 0 {
            said.push_str(&format!(", {}", style_words(set.style)));
        }
        if set.every_seconds > 0 {
            said.push_str(&format!(", {}", every_words(set.every_seconds)));
        } else if rests_differ {
            said.push_str(&match set.rest_seconds {
                0 => ", no rest".to_string(),
                rest => format!(", rest {rest} s"),
            });
        }
        if let Some(ms) = set.rep_ms {
            said.push_str(&format!(", {}", pace_words(ms)));
        }
        parts.push(said);
    }
    parts
}

/// What an added lift was told, after "Added": ", 1 × 10+, 4 s a rep".
fn added_words(plan: &LiftPlan, measure: i32, weight: &dyn Fn(f32) -> String) -> String {
    let mut parts = layout_words(&plan.each, measure, weight);
    match (plan.sets, plan.reps) {
        (Some(sets), Some(reps)) => parts.push(sets_words(sets, &reps.to_string(), measure)),
        (Some(1), None) => parts.push("1 set".into()),
        (Some(sets), None) => parts.push(format!("{sets} sets")),
        (None, Some(reps)) => parts.push(count_words(reps, measure, false)),
        (None, None) => {}
    }
    // What each set says of itself isn't said of the lift again.
    let weighed = plan.each.iter().any(|s| s.weight > 0.0);
    let rested = plan
        .each
        .iter()
        .any(|s| s.every_seconds > 0 || s.rest_seconds != plan.each[0].rest_seconds);
    if let Some(w) = plan.weight.filter(|w| *w > 0.0 && !weighed) {
        parts.push(weight(w));
    }
    if let Some(ms) = plan.rep_ms.filter(|ms| *ms > 0) {
        parts.push(pace_words(ms));
    }
    if let Some(rest) = plan.rest_seconds.filter(|_| !rested) {
        parts.push(format!("rest {rest} s"));
    }
    if plan.warmups == Some(false) {
        parts.push("no warm-ups".into());
    }
    parts.iter().map(|p| format!(", {p}")).collect()
}

/// Sets changed one by one, those of a lift changed alike said together:
/// "Squat: 4 s a rep", "Squat sets 2–3: 90 s".
fn plan_lines(
    sets: &[SetPlan],
    record: Option<&WorkoutRecord>,
    lift: &dyn Fn(&str) -> String,
    weight: &dyn Fn(f32) -> String,
) -> Vec<String> {
    let said = |p: &SetPlan| {
        let set = record.and_then(|r| r.proposed_sets.iter().find(|s| s.id == p.proposed_set_id));
        set_plan_words(p, set, weight)
    };
    let Some(record) = record else {
        return sets.iter().map(|p| format!("a set: {}", said(p))).collect();
    };
    let done = crate::history::done_set_ids(&record.completed_sets);
    // Each lift's changes of one kind, by their sets' places.
    let mut groups: Vec<(String, String, Vec<usize>)> = Vec::new();
    let mut lines: Vec<(usize, String)> = Vec::new();
    for p in sets {
        let what = said(p);
        let set = record
            .proposed_sets
            .iter()
            .find(|s| s.id == p.proposed_set_id);
        let place = super::set_names::place(record, &p.proposed_set_id);
        let (Some(set), Some(place)) = (set, place) else {
            let name = set_name(record, &p.proposed_set_id, lift);
            lines.push((groups.len(), format!("{name}: {what}")));
            continue;
        };
        match groups
            .iter_mut()
            .find(|(e, w, _)| *e == set.exercise && *w == what)
        {
            Some((_, _, places)) => places.push(place),
            None => groups.push((set.exercise.clone(), what, vec![place])),
        }
    }
    let mut out = Vec::new();
    for (i, (exercise, what, places)) in groups.iter().enumerate() {
        out.extend(
            lines
                .iter()
                .filter(|(at, _)| *at == i)
                .map(|(_, l)| l.clone()),
        );
        let to_do = record
            .proposed_sets
            .iter()
            .filter(|s| {
                s.exercise == *exercise && s.is_working() && !s.cancelled && !done.contains(&s.id)
            })
            .count();
        let name = lift(exercise);
        let which = match places.as_slice() {
            [n] => format!("{name} set {n}"),
            all if all.len() == to_do => name,
            all if all.windows(2).all(|w| w[1] == w[0] + 1) => {
                format!("{name} sets {}–{}", all[0], all[all.len() - 1])
            }
            all => format!(
                "{name} sets {}",
                all.iter()
                    .map(ToString::to_string)
                    .collect::<Vec<_>>()
                    .join(" and ")
            ),
        };
        out.push(format!("{which}: {what}"));
    }
    out.extend(
        lines
            .iter()
            .filter(|(at, _)| *at >= groups.len())
            .map(|(_, l)| l.clone()),
    );
    out
}

/// What changes of one set.
fn set_plan_words(
    p: &SetPlan,
    set: Option<&ProposedSet>,
    weight: &dyn Fn(f32) -> String,
) -> String {
    let counts = p.measure.or(set.map(|s| s.measure)).unwrap_or_default();
    let reps = |n: i32| count_words(n, counts, false);
    let bare = |n: i32| {
        let words = reps(n);
        words
            .strip_suffix(" reps")
            .or_else(|| words.strip_suffix(" rep"))
            .map_or_else(|| words.clone(), str::to_string)
    };
    let mut parts = Vec::new();
    match (p.target_weight, p.target_reps) {
        (Some(w), Some(n)) => parts.push(format!("{} × {}", weight(w), bare(n))),
        (Some(w), None) => parts.push(weight(w)),
        (None, Some(n)) => parts.push(reps(n)),
        (None, None) => {}
    }
    if let Some(ms) = p.rep_ms {
        parts.push(pace_words(ms));
    }
    match p.every_seconds {
        Some(every) if every > 0 => parts.push(every_words(every)),
        Some(_) if p.rest_seconds.is_none() => parts.push(every_words(0)),
        _ => {}
    }
    if let Some(rest) = p.rest_seconds {
        parts.push(format!("rest {rest} s"));
    }
    match p.amrap {
        Some(true) => parts.push("as many as you can".into()),
        Some(false) => parts.push("a plain set".into()),
        None => {}
    }
    if let Some(style) = p.style {
        parts.push(style_words(style).into());
    }
    if let Some(tempo) = &p.tempo {
        parts.push(format!("tempo {tempo}"));
    }
    match p.skipped {
        Some(true) => parts.push("skipped".into()),
        Some(false) => parts.push("put back".into()),
        None => {}
    }
    if p.cancelled == Some(true) {
        parts.push("taken out".into());
    } else if p.cancelled == Some(false) {
        parts.push("put back".into());
    }
    parts.join(", ")
}

/// [exercise]'s next working set still to do in [record]: its place among
/// the lift's working sets (from 0) and its weight now.
fn next_working_set(record: &WorkoutRecord, exercise: &str) -> Option<(usize, f32)> {
    let done = |id: &str| {
        record
            .completed_sets
            .iter()
            .any(|c| c.proposed_set_id == id && c.ended_at_ms != 0)
    };
    record
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == exercise && !s.warmup && !s.calibration && !s.cancelled)
        .enumerate()
        .find(|(_, s)| !done(&s.id))
        .map(|(n, s)| (n, s.target_weight))
}

/// Whether more of a phase changes than its lifts, which are said one by one
/// (`kept_lines`).
fn changes_itself(was: &program::Phase, now: &program::Phase) -> bool {
    let mut lifts_apart = was.clone();
    lifts_apart.lifts.clone_from(&now.lifts);
    lifts_apart != *now
}

/// What was done of a set, as it counts: "5", "30 s". The set is the one
/// planned, or the one a done set was.
fn done_count(
    record: Option<&WorkoutRecord>,
    done: impl Fn(&CompletedSet) -> bool,
    planned: impl Fn(&ProposedSet) -> bool,
    n: i32,
) -> String {
    let measure = record.map_or(0, |r| {
        let was = r.completed_sets.iter().find(|c| done(c));
        let set = r
            .proposed_sets
            .iter()
            .find(|s| planned(s) || was.is_some_and(|c| c.proposed_set_id == s.id));
        set.map_or(0, |s| s.measure)
    });
    if measure == 0 {
        n.to_string()
    } else {
        count_words(n, measure, false)
    }
}

/// Each phase a programme change adds, changes or takes away: "Strength
/// phase: 3 weeks, its own settings", "Deload phase: 1 week, weights at 60%".
fn phase_lines(before: &Program, after: &Program) -> Vec<String> {
    let mut lines: Vec<String> = after
        .phases
        .iter()
        .filter(|p| before.phase(&p.id).is_none_or(|was| changes_itself(was, p)))
        .map(|p| {
            let mut what = match p.weeks {
                1 => "1 week".to_string(),
                weeks => format!("{weeks} weeks"),
            };
            if p.scale != 1.0 {
                what.push_str(&format!(", weights at {}%", (p.scale * 100.0).round()));
            }
            if !p.settings.is_empty() || !p.lifts.is_empty() {
                what.push_str(", its own settings");
            }
            format!("{} phase: {what}", p.name)
        })
        .collect();
    lines.extend(
        before
            .phases
            .iter()
            .filter(|p| after.phase(&p.id).is_none())
            .map(|p| format!("{} phase: Removed", p.name)),
    );
    lines
}
