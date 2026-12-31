//! Another app's history, brought in: a CSV export read on the phone into
//! finished workouts (`HistoryImported`), each of its exercises one of the
//! account's lifts or a lift of its own made for it.
//!
//! An export goes through the same steps whatever app wrote it:
//!
//! 1. [`text`] splits it into rows under a header.
//! 2. The first of [`formats::FORMATS`] that knows the header reads the
//!    rows into a [`Builder`]: workouts, their sets with weights as
//!    written, and the unit the file says (if it says one that holds).
//! 3. [`read`] checks each set and puts its weight in pounds, in the unit
//!    the person picked, or the file's, or the account's.
//! 4. [`preview`] shows what it holds and which of the account's lifts
//!    each exercise is ([`matching`]); [`workouts`] makes the workouts.
//!
//! Another app is a module in `formats/`; nothing else changes.
//!
//! An imported workout's id comes from when it started, so importing the
//! same export twice (or Strong's history again inside Hevy's) adds it
//! once; one starting within two minutes of a workout the account has is
//! left out. Every set counts as done as it was planned: the planner reads
//! the weights and reps as sessions like any others.

mod formats;
mod matching;
mod text;

pub use matching::{likely, says_no_muscle};

use crate::collections::{FastMap, FastSet};
use std::collections::BTreeMap;

use crate::history::WorkoutRecord;
use crate::ids::derived_id;
use crate::pb::{
    CompletedSet, EquipmentKind, ExerciseDraft, ImportedExercise, ImportedWorkout, Measure,
    ProposedSet, SetRole, Workout,
};
use crate::program::{EquipmentStyle, ExerciseDef, Measure as LiftMeasure, Program};
use crate::weight_units::AppWeightUnit;

use formats::{Reading, FORMATS};
use matching::*;
use text::*;

/// The most rows an export is read to: years of training are far fewer.
pub const MAX_ROWS: usize = 200_000;
/// Workouts in one `HistoryImported`, so no one event is huge.
pub const WORKOUTS_PER_EVENT: usize = 50;
/// A workout starting this close to one the account has is the same one.
const SAME_WORKOUT_MS: i64 = 120_000;
/// The problems a preview lists.
const MAX_PROBLEMS: usize = 10;

/// The app an export is from: its key (`strong`), as the preview gives
/// it, and its name (`Strong`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Source {
    pub key: &'static str,
    pub name: &'static str,
}

/// What kind of set a row is.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Kind {
    Working,
    Warmup,
    Drop,
}

/// One set of the export, checked: its weight in pounds.
#[derive(Clone, Debug, PartialEq)]
struct Row {
    exercise: String,
    kind: Kind,
    weight_lb: f32,
    reps: i32,
    seconds: i32,
    metres: i32,
}

/// One workout of the export.
#[derive(Clone, Debug, PartialEq)]
struct Session {
    name: String,
    /// Unix ms; `end` 0 when the export doesn't say.
    start: i64,
    end: i64,
    rows: Vec<Row>,
}

/// An export, read.
#[derive(Clone, Debug)]
pub struct Export {
    pub source: Source,
    sessions: Vec<Session>,
    pub problems: Vec<String>,
    /// The unit the file says its weights are in, when it says one that
    /// holds.
    pub stated_unit: Option<AppWeightUnit>,
    /// The unit its weights were read in.
    pub unit: AppWeightUnit,
}

/// Why an export can't be read at all.
#[derive(Clone, Debug, PartialEq)]
pub struct NotAnExport(pub String);

/// One set as a format reads it, before it's checked: numbers as written,
/// the weight in the file's unit and the distance in metres.
struct Set {
    exercise: String,
    kind: Kind,
    weight: f32,
    reps: f32,
    seconds: f32,
    metres: f32,
}

/// What a format reads an export into: its workouts (each made by its
/// first set), their sets, what it couldn't read, and the unit the file
/// says its weights are in.
struct Builder {
    sessions: Vec<Session>,
    by_start: BTreeMap<(i64, String), usize>,
    problems: Vec<String>,
    /// Set by a format whose file names its weights' unit, and means it.
    stated_unit: Option<AppWeightUnit>,
}

impl Builder {
    /// The workout named `name` starting at `start`, ending at `end` (Unix
    /// seconds, 0 when the export doesn't say): made the first time.
    fn workout(&mut self, start: i64, end: i64, name: &str) -> usize {
        let name = name.trim().to_string();
        *self
            .by_start
            .entry((start, name.clone()))
            .or_insert_with(|| {
                self.sessions.push(Session {
                    name,
                    start: start * 1000,
                    end: end * 1000,
                    rows: Vec::new(),
                });
                self.sessions.len() - 1
            })
    }

    /// A set of `workout`, read from the row at `line`: kept if its numbers
    /// make sense and it did something.
    fn set(&mut self, workout: usize, line: usize, set: Set) {
        let Set {
            exercise,
            kind,
            weight,
            reps,
            seconds,
            metres,
        } = set;
        if reps < 0.0 || seconds < 0.0 || metres < 0.0 || weight.abs() > 5000.0 {
            self.problem(line, "a number out of range");
            return;
        }
        let row = Row {
            exercise,
            kind,
            // Assisted lifts write the help as a negative weight: none
            // added. In pounds once the unit is known.
            weight_lb: weight.max(0.0),
            reps: reps.round() as i32,
            seconds: seconds.round() as i32,
            metres: metres.round() as i32,
        };
        if row.reps == 0 && row.seconds == 0 && row.metres == 0 {
            return;
        }
        self.sessions[workout].rows.push(row);
    }

    /// Why the row at `line` (from 0, under the header) wasn't read.
    fn problem(&mut self, line: usize, why: impl Into<String>) {
        if self.problems.len() < MAX_PROBLEMS {
            self.problems
                .push(format!("line {}: {}", line + 2, why.into()));
        }
    }
}

/// How to read an export's weights.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Weights {
    /// In the unit the file says, or this one when it doesn't say.
    AsStated(AppWeightUnit),
    /// In this unit, whatever the file says: the person picked it.
    In(AppWeightUnit),
}

/// Read `csv`, an export of any of the apps in [`formats::FORMATS`]: its
/// weights as `weights` says (the account's unit for what else the file
/// leaves to it), its local times `utc_offset` seconds east of UTC.
pub fn read(csv: &str, weights: Weights, utc_offset: i64) -> Result<Export, NotAnExport> {
    let csv = csv.trim_start_matches('\u{feff}');
    let first = csv.lines().next().unwrap_or_default();
    let delimiter = if first.contains(';') && !first.contains(',') {
        ';'
    } else {
        ','
    };
    let mut records = parse_csv(csv, delimiter);
    if records.is_empty() {
        return Err(NotAnExport("the file is empty".into()));
    }
    let header: Vec<String> = records
        .remove(0)
        .iter()
        .map(|h| h.trim().to_string())
        .collect();
    let columns = Columns::new(&header);
    let Some(format) = FORMATS.iter().find(|f| f.reads(&columns)) else {
        let names: Vec<&str> = FORMATS.iter().map(|f| f.source().name).collect();
        return Err(NotAnExport(format!(
            "not an export of {}: its first line names none of their columns",
            names.join(", ")
        )));
    };
    if records.len() > MAX_ROWS {
        return Err(NotAnExport(format!("more than {MAX_ROWS} rows")));
    }
    // Each row with its line (from 0, under the header); blank ones, as a
    // trailing line is, left out.
    let rows: Vec<(usize, Vec<String>)> = records
        .into_iter()
        .enumerate()
        .filter(|(_, r)| r.iter().any(|v| !v.trim().is_empty()))
        .collect();
    let (Weights::AsStated(account) | Weights::In(account)) = weights;
    let mut out = Builder {
        sessions: Vec::new(),
        by_start: BTreeMap::new(),
        problems: Vec::new(),
        stated_unit: None,
    };
    format.read(
        &rows,
        &columns,
        &Reading {
            unit: account,
            utc_offset,
        },
        &mut out,
    );
    let unit = match weights {
        Weights::In(unit) => unit,
        Weights::AsStated(unit) => out.stated_unit.unwrap_or(unit),
    };
    let to_lb = unit.to_lb(1.0);
    let mut sessions = out.sessions;
    for row in sessions.iter_mut().flat_map(|s| s.rows.iter_mut()) {
        row.weight_lb *= to_lb;
    }
    sessions.retain(|s| !s.rows.is_empty());
    sessions.sort_by_key(|s| s.start);
    if sessions.is_empty() {
        let why = out
            .problems
            .first()
            .cloned()
            .unwrap_or_else(|| "it has no sets".into());
        return Err(NotAnExport(format!("no workouts could be read: {why}")));
    }
    Ok(Export {
        source: format.source(),
        sessions,
        problems: out.problems,
        stated_unit: out.stated_unit,
        unit,
    })
}

/// Whether the account has a workout starting at about `start`.
fn already_held(held: &[i64], start: i64) -> bool {
    held.iter().any(|t| (t - start).abs() <= SAME_WORKOUT_MS)
}

/// What an export holds, as a preview shows it: each exercise with the
/// account's lift it is, or the lift of its own it would be.
pub fn preview(
    export: &Export,
    program: &Program,
    history: &[impl AsRef<WorkoutRecord>],
) -> crate::pb::PreviewImportResponse {
    let held: Vec<i64> = history
        .iter()
        .map(|r| r.as_ref().workout.started_at_ms)
        .collect();
    let mut order: Vec<String> = Vec::new();
    let mut rows: FastMap<&str, Vec<&Row>> = FastMap::default();
    let mut sessions: FastMap<&str, i32> = FastMap::default();
    let mut new = 0;
    let mut sets = 0;
    let mut already = 0;
    for s in &export.sessions {
        if already_held(&held, s.start) {
            already += 1;
            continue;
        }
        new += 1;
        let mut seen: FastSet<&str> = FastSet::default();
        for r in &s.rows {
            sets += 1;
            if !rows.contains_key(r.exercise.as_str()) {
                order.push(r.exercise.clone());
            }
            rows.entry(&r.exercise).or_default().push(r);
            if seen.insert(&r.exercise) {
                *sessions.entry(&r.exercise).or_default() += 1;
            }
        }
    }
    let mut taken = FastSet::default();
    let matcher = Matcher::new(program);
    let exercises = order
        .iter()
        .map(|name| {
            let its = &rows[name.as_str()];
            let matched = matcher.find(name, measure_of(its));
            let draft = draft_for(program, name, its, &taken);
            if matched.is_none() {
                taken.insert(draft.key.clone());
            }
            ImportedExercise {
                name: name.clone(),
                sessions: sessions.get(name.as_str()).copied().unwrap_or(0),
                sets: its.len() as i32,
                exercise: matched.unwrap_or_default(),
                draft: Some(draft),
            }
        })
        .collect();
    let starts: Vec<i64> = export
        .sessions
        .iter()
        .filter(|s| !already_held(&held, s.start))
        .map(|s| s.start)
        .collect();
    // The heaviest set of the workouts coming in, as the file writes it.
    let heaviest = export
        .sessions
        .iter()
        .filter(|s| !already_held(&held, s.start))
        .flat_map(|s| &s.rows)
        .filter(|r| r.reps > 0)
        .max_by(|a, b| a.weight_lb.total_cmp(&b.weight_lb))
        .filter(|r| r.weight_lb > 0.0);
    // As the file writes it: in the unit it was read in.
    let written = |lb: f32| lb / export.unit.to_lb(1.0);
    crate::pb::PreviewImportResponse {
        heaviest_exercise: heaviest.map_or(String::new(), |r| r.exercise.clone()),
        heaviest_weight: heaviest.map_or(0.0, |r| (written(r.weight_lb) * 100.0).round() / 100.0),
        heaviest_reps: heaviest.map_or(0, |r| r.reps),
        source: export.source.key.to_string(),
        workouts: new,
        sets,
        first_at_ms: starts.first().copied().unwrap_or(0),
        last_at_ms: starts.last().copied().unwrap_or(0),
        already_here: already,
        exercises,
        problems: export.problems.clone(),
        unit_given: export.stated_unit.is_some(),
        unit: crate::weight_units::unit_to_proto(export.unit) as i32,
    }
}

/// The most names a lift remembers other apps calling it.
pub const MAX_ALSO_CALLED: usize = 30;

/// Remember that an export called `lift` each of `names`: the next import
/// of any of them is it. Its own name, one it has, a blank one or one past
/// [`MAX_ALSO_CALLED`] adds nothing.
pub fn remember(lift: &mut ExerciseDef, names: &[String]) {
    for name in names {
        let name: String = name.trim().chars().take(60).collect();
        let said = words(&name);
        let known = said == words(&lift.name) || lift.also_called.iter().any(|a| words(a) == said);
        if !said.is_empty() && !known && lift.also_called.len() < MAX_ALSO_CALLED {
            lift.also_called.push(name);
        }
    }
}

/// The export's names `chosen` makes lifts the program has other than the
/// ones they would match (or none would): each lift's key and the name, in
/// the export's order. A name made a new lift is not among them.
pub fn learned(
    export: &Export,
    program: &Program,
    // The request's map, as prost makes it.
    chosen: &std::collections::HashMap<String, String>,
) -> Vec<(String, String)> {
    let mut rows: Vec<(&str, Vec<&Row>)> = Vec::new();
    for r in export.sessions.iter().flat_map(|s| &s.rows) {
        match rows.iter_mut().find(|(n, _)| *n == r.exercise) {
            Some((_, its)) => its.push(r),
            None => rows.push((&r.exercise, vec![r])),
        }
    }
    let matcher = Matcher::new(program);
    rows.into_iter()
        .filter_map(|(name, its)| {
            let key = chosen.get(name).filter(|k| program.knows(k))?;
            let matched = matcher.find(name, measure_of(&its));
            (matched.as_deref() != Some(key.as_str())).then(|| (key.clone(), name.to_string()))
        })
        .collect()
}

/// A lift of the account's own from a draft, for `program`: its usual
/// settings those of the lift it's done like.
pub fn exercise_from_draft(program: &Program, draft: &ExerciseDraft) -> ExerciseDef {
    let equipment = match EquipmentKind::try_from(draft.equipment) {
        Ok(EquipmentKind::Barbell) => EquipmentStyle::Barbell,
        Ok(EquipmentKind::Dumbbell) => EquipmentStyle::Dumbbell,
        Ok(EquipmentKind::Cable) => EquipmentStyle::Cable,
        Ok(EquipmentKind::Bodyweight) => EquipmentStyle::Bodyweight,
        Ok(EquipmentKind::Band) => EquipmentStyle::Band,
        _ => EquipmentStyle::Machine,
    };
    let measure = match Measure::try_from(draft.measure) {
        Ok(Measure::Seconds) => LiftMeasure::Seconds,
        Ok(Measure::Metres) => LiftMeasure::Metres,
        _ => LiftMeasure::Reps,
    };
    ExerciseDef {
        key: draft.key.clone(),
        builtin: false,
        name: draft.name.trim().to_string(),
        short_name: draft.short_name.trim().to_string(),
        equipment,
        one_dumbbell: false,
        trains: BTreeMap::new(),
        weights: draft
            .weights
            .iter()
            .filter(|w| w.sets > 0.0)
            .map(|w| (w.muscle.clone(), w.sets))
            .collect(),
        settings: program
            .exercise(&draft.like)
            .map(|like| like.settings.clone())
            .unwrap_or_default(),
        description: draft.description.trim().to_string(),
        form: String::new(),
        measure,
        per_side: draft.per_side,
        tempo: String::new(),
        unsorted: false,
        also_called: Vec::new(),
        easier: String::new(),
        harder: String::new(),
    }
}

/// A finished workout as it would be brought in whole, with `from`'s sets
/// and plan as `into`'s.
pub fn renamed(record: &WorkoutRecord, from: &str, into: &str) -> ImportedWorkout {
    let mut proposed_sets = record.proposed_sets.clone();
    for set in &mut proposed_sets {
        if set.exercise == from {
            set.exercise = into.to_string();
        }
    }
    let mut exercise_logs = record.exercise_logs.clone();
    for log in &mut exercise_logs {
        if let Some(decision) = log.decision.as_mut().filter(|d| d.exercise == from) {
            decision.exercise = into.to_string();
        }
    }
    ImportedWorkout {
        workout: Some(record.workout.clone()),
        proposed_sets,
        completed_sets: record.completed_sets.clone(),
        heart_rate: record.heart_rate.clone(),
        exercise_logs,
    }
}

/// The export's workouts as finished workouts of `program`'s lifts: each
/// exercise as `chosen` names it (one not named is left out), and none the
/// account has already. Ids come from when each started.
pub fn workouts(
    export: &Export,
    program: &Program,
    // The request's map, as prost makes it.
    chosen: &std::collections::HashMap<String, String>,
    history: &[impl AsRef<WorkoutRecord>],
) -> (Vec<ImportedWorkout>, i32) {
    let held: Vec<i64> = history
        .iter()
        .map(|r| r.as_ref().workout.started_at_ms)
        .collect();
    let mut out = Vec::new();
    let mut already = 0;
    for s in &export.sessions {
        if already_held(&held, s.start) {
            already += 1;
            continue;
        }
        let rows: Vec<(&Row, &ExerciseDef)> = s
            .rows
            .iter()
            .filter_map(|r| {
                let key = chosen.get(&r.exercise).filter(|k| !k.is_empty())?;
                Some((r, program.exercise(key)?))
            })
            .collect();
        if rows.is_empty() {
            continue;
        }
        let workout_id = imported_id(s.start);
        // Spread the sets over the workout: its length, or two minutes a
        // set when the export doesn't say. An export has no set's own
        // times, so each is a minute's lifting (less when the sets are
        // closer) and the time to the next is rest: none of it is called
        // yapping, which only a set timed in the app can say.
        let length = if s.end > s.start {
            s.end - s.start
        } else {
            rows.len() as i64 * 120_000
        };
        let step = length / (rows.len() as i64 + 1);
        let mut proposed = Vec::new();
        let mut completed = Vec::new();
        for (i, (row, def)) in rows.iter().enumerate() {
            let count = match def.measure {
                LiftMeasure::Reps => row.reps,
                LiftMeasure::Seconds => {
                    if row.seconds > 0 {
                        row.seconds
                    } else {
                        row.reps
                    }
                }
                LiftMeasure::Metres => {
                    if row.metres > 0 {
                        row.metres
                    } else {
                        row.reps
                    }
                }
            };
            if count <= 0 {
                continue;
            }
            let weight = if def.equipment == EquipmentStyle::Bodyweight || row.weight_lb > 0.0 {
                row.weight_lb
            } else {
                0.0
            };
            let set_id = derived_id(&workout_id, 2 * i + 1);
            let ended = s.start + step * (i as i64 + 1);
            let lifting = LIFTING_MS.min(step);
            // Rest runs until the next set starts; the last set's until
            // the workout ends.
            let rest_until = if i + 1 < rows.len() {
                ended + step - LIFTING_MS.min(step)
            } else {
                s.start + length
            };
            proposed.push(ProposedSet {
                id: set_id.clone(),
                workout_id: workout_id.clone(),
                workout_order: proposed.len() as i32,
                exercise: def.key.clone(),
                target_reps: count,
                target_weight: weight,
                warmup: row.kind == Kind::Warmup,
                role: if row.kind == Kind::Drop {
                    SetRole::Drop as i32
                } else {
                    SetRole::Unspecified as i32
                },
                ..Default::default()
            });
            completed.push(CompletedSet {
                id: derived_id(&workout_id, 2 * i + 2),
                workout_id: workout_id.clone(),
                proposed_set_id: set_id,
                actual_reps: count,
                actual_weight: weight,
                started_at_ms: ended - lifting,
                ended_at_ms: ended,
                rest_until_ms: rest_until,
                ..Default::default()
            });
        }
        if proposed.is_empty() {
            continue;
        }
        out.push(ImportedWorkout {
            workout: Some(Workout {
                id: workout_id,
                name: if s.name.trim().is_empty() {
                    export.source.name.to_string()
                } else {
                    s.name.trim().chars().take(100).collect()
                },
                started_at_ms: s.start,
                ended_at_ms: s.start + length,
                ..Default::default()
            }),
            proposed_sets: proposed,
            completed_sets: completed,
            ..Default::default()
        });
    }
    (out, already)
}

/// The id of an imported workout that started at `start`.
fn imported_id(start: i64) -> String {
    derived_id(&format!("import:{start}"), 0)
}

/// Whether `workout` came from another app's file: its id says so. One
/// brought in before moments were in ms was named by its second.
pub fn is_imported(workout: &Workout) -> bool {
    let start = workout.started_at_ms;
    workout.id == imported_id(start) || workout.id == imported_id(start / 1000)
}

/// An imported set's lifting time: an export doesn't time its sets.
const LIFTING_MS: i64 = 60_000;

#[cfg(test)]
mod tests;
