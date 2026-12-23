//! What a change would do, in the words its card shows, a line each.

use super::*;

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
        let mut nothing_new = None;
        if c.answer.is_none() {
            let mut copy = self.account.clone();
            let accepted = Call::new(&mut copy, self.now_ms, c.id.clone()).accept_change(c);
            match accepted {
                Err(e) => problem = why_not(c, e),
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
            nothing_new: nothing_new.is_some(),
            held_by_phase: nothing_new.map(|n| n.phase).unwrap_or_default(),
            // Only while it waits, and only for a whole programme: one made
            // as edits goes on the programme as it is.
            program_moved: c.answer.is_none()
                && p.ops
                    .iter()
                    .any(|op| matches!(op, ChangeOp::SetProgram { edits, .. } if edits.is_empty()))
                && c.base != crate::account::program_digest(&self.account.program),
            steps: p.ops.iter().map(|op| self.change_step(op)).collect(),
        }
    }

    /// One op as the app shows it: its facts, and a few lines in words.
    fn change_step(&self, op: &ChangeOp) -> ChangeStep {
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
                let after = program_sent(self.program(), program, edits);
                let after = after.as_ref().unwrap_or(program);
                let diff = program_diff(self.program(), after);
                // Its name, when that moves; and that something moves, when
                // it's none of what the diff says (a note, a form cue).
                let named = after.name.trim();
                let mut lines = phase_lines(self.program(), after);
                if !named.is_empty() && named != self.program().name {
                    lines.insert(0, format!("Programme: {named}"));
                }
                if lines.is_empty()
                    && diff.rotation_before == diff.rotation_after
                    && diff.workouts.is_empty()
                    && diff.lifts.is_empty()
                    && diff.numbers.is_empty()
                {
                    lines.push("Programme: Other details changed".into());
                }
                ChangeStep {
                    kind: "set_program".into(),
                    lines,
                    diff: Some(diff),
                    note: note.clone(),
                    ..Default::default()
                }
            }
            ChangeOp::SetWeight(set) => {
                let line = if set.reps <= 0 {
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
                    format!("{}: The same lift as {}", lift(exercise), lift(into))
                }],
                exercise: exercise.clone(),
                ..Default::default()
            },
            ChangeOp::Workout {
                workout_id,
                mutations,
            } => {
                let record = workout(workout_id);
                // Each said of the workout as the ones before it leave it.
                let mut copy = self.account.clone();
                let mut call = Call::new(&mut copy, self.now_ms, "shown");
                let mut new = NewSets::of(call.account, workout_id);
                let mut lines = Vec::new();
                for mutation in mutations {
                    let mut mutation = mutation.clone();
                    if let Some(m) = &mut mutation.mutation {
                        new.to_ids(m);
                        let now = call.account.workout(workout_id);
                        lines.extend(mutation_lines(m, now, &lift, &weight));
                    }
                    let _ = call.apply_workout_changes(vec![mutation]);
                    new.applied(call.account, workout_id);
                }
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
    let n = record
        .proposed_sets
        .iter()
        .filter(|s| s.exercise == set.exercise && !s.warmup && !s.calibration)
        .position(|s| s.id == id)
        .unwrap_or_default();
    format!("{name} set {}", n + 1)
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
                .map(|k| format!("{}: Added", lift(k)))
                .collect()
        }
        M::RemoveExercise(r) => format!("{}: Removed", lift(&r.exercise)),
        M::AdjustExerciseWeight(r) => {
            // From the lift's next working set still to do, against its
            // weight now: "Squat: 205 → 225 lb, 3 × 5 from set 3".
            let next = record.and_then(|w| next_working_set(w, &r.exercise));
            let mut parts = vec![match next {
                Some((_, now)) if now > 0.0 && now != r.working_weight => {
                    let now = weight(now);
                    let now = now.split(' ').next().unwrap_or(&now).to_string();
                    format!("{now} → {}", weight(r.working_weight))
                }
                _ => weight(r.working_weight),
            }];
            match (r.sets, r.target_reps) {
                (0, 0) => {}
                (0, reps) => parts.push(format!("{reps} reps")),
                (sets, 0) => parts.push(format!("{sets} sets")),
                (sets, reps) => parts.push(format!("{sets} × {reps}")),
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
            if r.sets.len() > 1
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
        M::PlanSets(r) => {
            return r
                .sets
                .iter()
                .map(|p| {
                    let mut parts = Vec::new();
                    match (p.target_weight, p.target_reps) {
                        (Some(w), Some(reps)) => parts.push(format!("{} × {reps}", weight(w))),
                        (Some(w), None) => parts.push(weight(w)),
                        (None, Some(reps)) => parts.push(format!("{reps} reps")),
                        (None, None) => {}
                    }
                    if let Some(rest) = p.rest_seconds {
                        parts.push(format!("rest {rest} s"));
                    }
                    match p.amrap {
                        Some(true) => parts.push("as many as you can".into()),
                        Some(false) => parts.push("a plain set".into()),
                        None => {}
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
                    }
                    format!("{}: {}", set_name(&p.proposed_set_id), parts.join(", "))
                })
                .collect()
        }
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
                r.actual_reps
            )
        }
        M::CompleteSet(r) => format!(
            "{}: Done, {} × {}",
            set_name(&r.proposed_set_id),
            weight(r.actual_weight),
            r.actual_reps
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

/// Each phase a programme change adds, changes or takes away: "Strength
/// phase: 3 weeks, its own settings", "Deload phase: 1 week, weights at 60%".
fn phase_lines(before: &Program, after: &Program) -> Vec<String> {
    let mut lines: Vec<String> = after
        .phases
        .iter()
        .filter(|p| before.phase(&p.id) != Some(p))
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
