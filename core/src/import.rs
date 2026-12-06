//! Another app's history, brought in: a Strong or Hevy CSV export read on
//! the phone into finished workouts (`HistoryImported`), each of its
//! exercises one of the account's lifts or a lift of its own made for it.
//!
//! The formats, as their exports write them (one row a set):
//!
//! - **Strong**: `Date,Workout Name,Duration,Exercise Name,Set Order,
//!   Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE`. Android writes
//!   `;` between fields. `Date` is local, `2020-12-30 18:51:52`;
//!   `Duration` is `2h 38m`, plain seconds (`Duration (sec)`) or
//!   `01:02:00`. Newer exports name the units (`Weight (kg)`, `Distance
//!   (m)`); older ones don't, and the person says. `Set Order` is the set's
//!   number, or `W` (warmup), `D` (drop) or `F` (to failure); `Rest Timer`
//!   and `Note` rows aren't sets. Exports since 2025 name it
//!   `Date,Timezone,Workout,Workout Duration (s),Group,Exercise,Set,
//!   Weight (lb),Reps,RPE,Distance (m),Duration (s),Rest Timer (s),
//!   Workout Notes,Exercise Notes`: the same with other names, the
//!   workout's length in seconds, a set's own time in `Duration (s)`, and
//!   each row's offset in `Timezone` (`America/Los_Angeles (-07:00)
//!   [device]`), read in place of the phone's.
//! - **Hevy**: `title,start_time,end_time,description,exercise_title,
//!   superset_id,exercise_notes,set_index,set_type,weight_kg (or
//!   weight_lbs),reps,distance_km (or distance_miles),duration_seconds,
//!   rpe`. Times are local, `01 Aug 2024, 18:23`; `set_type` is `normal`,
//!   `warmup`, `dropset` or `failure`.
//!
//! An imported workout's id comes from when it started, so importing the
//! same export twice (or Strong's history again inside Hevy's) adds it
//! once; one starting within two minutes of a workout the account has is
//! left out. Every set counts as done as it was planned: the planner reads
//! the weights and reps as sessions like any others.

use std::collections::{BTreeMap, HashMap, HashSet};

use crate::history::WorkoutRecord;
use crate::ids::derived_id;
use crate::pb::{
    CompletedSet, EquipmentKind, ExerciseDraft, ImportedExercise, ImportedWorkout, Measure,
    MuscleWeight, ProposedSet, SetRole, Workout,
};
use crate::program::{EquipmentStyle, ExerciseDef, Measure as LiftMeasure, Program};
use crate::weight_units::AppWeightUnit;

/// The most rows an export is read to: years of training are far fewer.
pub const MAX_ROWS: usize = 200_000;
/// Workouts in one `HistoryImported`, so no one event is huge.
pub const WORKOUTS_PER_EVENT: usize = 50;
/// A workout starting this close to one the account has is the same one.
const SAME_WORKOUT_MS: i64 = 120_000;
/// The problems a preview lists.
const MAX_PROBLEMS: usize = 10;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Source {
    Strong,
    Hevy,
    StrongLifts,
}

impl Source {
    pub fn key(self) -> &'static str {
        match self {
            Source::Strong => "strong",
            Source::Hevy => "hevy",
            Source::StrongLifts => "stronglifts",
        }
    }

    pub fn name(self) -> &'static str {
        match self {
            Source::Strong => "Strong",
            Source::Hevy => "Hevy",
            Source::StrongLifts => "StrongLifts",
        }
    }
}

/// What kind of set a row is.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Kind {
    Working,
    Warmup,
    Drop,
}

/// One set as the export has it, weights in pounds.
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
    pub unit_given: bool,
    /// What weights the file doesn't give a unit for were read as.
    pub unit: AppWeightUnit,
}

/// Why an export can't be read at all.
#[derive(Clone, Debug, PartialEq)]
pub struct NotAnExport(pub String);

/// Read `csv`, a Strong, Hevy or StrongLifts export. Weights an export doesn't give a
/// unit for are `unit`; its local times are `utc_offset` seconds east of
/// UTC.
pub fn read(csv: &str, unit: AppWeightUnit, utc_offset: i64) -> Result<Export, NotAnExport> {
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
    let has = |name: &str| header.iter().any(|h| h.eq_ignore_ascii_case(name));
    let source = if has("exercise_title") && has("set_index") {
        Source::Hevy
    } else if has("Exercise") && has("Set 1 (Reps)") {
        Source::StrongLifts
    } else if (has("Exercise Name") || has("Exercise")) && (has("Set Order") || has("Set")) {
        Source::Strong
    } else {
        return Err(NotAnExport(
            "not a Strong, Hevy or StrongLifts export: its first line names none of their columns"
                .into(),
        ));
    };
    if records.len() > MAX_ROWS {
        return Err(NotAnExport(format!("more than {MAX_ROWS} rows")));
    }
    let columns = Columns::new(&header);
    let mut export = Export {
        source,
        sessions: Vec::new(),
        problems: Vec::new(),
        unit_given: false,
        unit,
    };
    match source {
        Source::Strong => read_strong(&records, &columns, unit, utc_offset, &mut export),
        Source::Hevy => read_hevy(&records, &columns, unit, utc_offset, &mut export),
        Source::StrongLifts => read_stronglifts(&records, &columns, unit, utc_offset, &mut export),
    }
    export.sessions.retain(|s| !s.rows.is_empty());
    export.sessions.sort_by_key(|s| s.start);
    if export.sessions.is_empty() {
        let why = export
            .problems
            .first()
            .cloned()
            .unwrap_or_else(|| "it has no sets".into());
        return Err(NotAnExport(format!("no workouts could be read: {why}")));
    }
    Ok(export)
}

/// The header's columns, by name (any case).
struct Columns(HashMap<String, usize>);

impl Columns {
    fn new(header: &[String]) -> Self {
        Columns(
            header
                .iter()
                .enumerate()
                .map(|(i, h)| (h.to_ascii_lowercase(), i))
                .collect(),
        )
    }

    fn index(&self, name: &str) -> Option<usize> {
        self.0.get(&name.to_ascii_lowercase()).copied()
    }

    fn get<'a>(&self, record: &'a [String], name: &str) -> &'a str {
        self.index(name)
            .and_then(|i| record.get(i))
            .map_or("", |v| v.trim())
    }

    /// The first of `names` the header has.
    fn first_of<'n>(&self, names: &[&'n str]) -> Option<&'n str> {
        names.iter().copied().find(|n| self.index(n).is_some())
    }
}

fn problem(export: &mut Export, line: usize, why: impl Into<String>) {
    if export.problems.len() < MAX_PROBLEMS {
        export
            .problems
            .push(format!("line {}: {}", line + 2, why.into()));
    }
}

fn number(text: &str) -> Option<f32> {
    let text = text.trim();
    if text.is_empty() {
        return Some(0.0);
    }
    text.parse::<f32>()
        .ok()
        .or_else(|| text.replace(',', ".").parse::<f32>().ok())
        .filter(|n| n.is_finite())
}

const KG_LB: f32 = 2.204_622_6;
const MILE_METRES: f32 = 1609.344;

fn read_strong(
    records: &[Vec<String>],
    c: &Columns,
    unit: AppWeightUnit,
    utc_offset: i64,
    export: &mut Export,
) {
    let weight = c.first_of(&["Weight (kg)", "Weight (lbs)", "Weight (lb)", "Weight"]);
    let to_lb = match weight {
        Some("Weight (kg)") => KG_LB,
        Some("Weight (lbs)") | Some("Weight (lb)") => 1.0,
        _ => unit.to_lb(1.0),
    };
    export.unit_given = matches!(
        weight,
        Some("Weight (kg)") | Some("Weight (lbs)") | Some("Weight (lb)")
    );
    let distance = c.first_of(&["Distance (m)", "Distance (km)", "Distance (mi)", "Distance"]);
    let to_metres = match distance {
        Some("Distance (km)") => 1000.0,
        Some("Distance (mi)") => MILE_METRES,
        // Strong's own: metres in a metric account, miles otherwise.
        Some("Distance") if unit == AppWeightUnit::Lb => MILE_METRES,
        _ => 1.0,
    };
    // The workout's length; `Duration (s)` is a set's own.
    let duration = c.first_of(&["Workout Duration (s)", "Duration (sec)", "Duration"]);
    let set_seconds = c.first_of(&["Seconds", "Duration (s)"]);
    let exercise_col = c
        .first_of(&["Exercise Name", "Exercise"])
        .unwrap_or("Exercise Name");
    let order_col = c.first_of(&["Set Order", "Set"]).unwrap_or("Set Order");
    let workout_col = c
        .first_of(&["Workout Name", "Workout"])
        .unwrap_or("Workout Name");
    let mut by_start: BTreeMap<(i64, String), usize> = BTreeMap::new();
    for (line, r) in records.iter().enumerate() {
        if r.iter().all(|v| v.trim().is_empty()) {
            continue;
        }
        let order = c.get(r, order_col);
        if order.eq_ignore_ascii_case("Rest Timer") || order.eq_ignore_ascii_case("Note") {
            continue;
        }
        let kind = match order.to_ascii_uppercase().as_str() {
            "W" => Kind::Warmup,
            "D" => Kind::Drop,
            _ => Kind::Working,
        };
        let offset = zone_offset(c.get(r, "Timezone")).unwrap_or(utc_offset);
        let Some(start) = local_time(c.get(r, "Date"), offset) else {
            problem(export, line, format!("no date in {:?}", c.get(r, "Date")));
            continue;
        };
        let exercise = c.get(r, exercise_col).to_string();
        if exercise.is_empty() {
            problem(export, line, "no exercise");
            continue;
        }
        let (Some(w), Some(reps), Some(seconds), Some(dist)) = (
            number(weight.map_or("", |n| c.get(r, n))),
            number(c.get(r, "Reps")),
            number(set_seconds.map_or("", |n| c.get(r, n))),
            number(distance.map_or("", |n| c.get(r, n))),
        ) else {
            problem(export, line, "a number that doesn't read");
            continue;
        };
        let name = c.get(r, workout_col).to_string();
        let length = duration.map_or(0, |d| seconds_of(c.get(r, d)));
        let at = *by_start.entry((start, name.clone())).or_insert_with(|| {
            export.sessions.push(Session {
                name,
                start: start * 1000,
                end: if length > 0 {
                    (start + length) * 1000
                } else {
                    0
                },
                rows: Vec::new(),
            });
            export.sessions.len() - 1
        });
        push_row(
            export,
            at,
            line,
            Read {
                exercise,
                kind,
                weight_lb: w * to_lb,
                reps,
                seconds,
                metres: dist * to_metres,
            },
        );
    }
}

/// A StrongLifts export: a row per exercise of a workout, its sets across
/// the row as `Set 1 (Reps)`, `Set 1 (KG)` (or `(LB)`), `Set 2 (Reps)`…,
/// the workout's local date and its start and end times on every row.
fn read_stronglifts(
    records: &[Vec<String>],
    c: &Columns,
    unit: AppWeightUnit,
    utc_offset: i64,
    export: &mut Export,
) {
    // Each set's columns. The weights' header says KG over an account's
    // pounds (130, 140, 145: its 5 lb steps), so the unit is the one the
    // person picks, never the header's.
    let to_lb = unit.to_lb(1.0);
    let mut sets: Vec<(usize, Option<usize>)> = Vec::new();
    for n in 1.. {
        let Some(reps) = c.index(&format!("Set {n} (Reps)")) else {
            break;
        };
        let weight = ["KG", "LB", "LBS"]
            .iter()
            .find_map(|u| c.index(&format!("Set {n} ({u})")));
        sets.push((reps, weight));
    }
    // `Date (yyyy/mm/dd)` and its like: the first column that is a date.
    let date_col =
        c.0.iter()
            .filter(|(name, _)| name.starts_with("date"))
            .min_by_key(|(_, i)| **i)
            .map(|(_, i)| *i);
    let time = |r: &[String], prefix: &str| -> String {
        c.0.iter()
            .filter(|(name, _)| name.starts_with(prefix))
            .min_by_key(|(_, i)| **i)
            .and_then(|(_, i)| r.get(*i))
            .map_or(String::new(), |v| v.trim().to_string())
    };
    let mut by_start: BTreeMap<(i64, String), usize> = BTreeMap::new();
    for (line, r) in records.iter().enumerate() {
        if r.iter().all(|v| v.trim().is_empty()) {
            continue;
        }
        let date = date_col.and_then(|i| r.get(i)).map_or("", |v| v.trim());
        let started = time(r, "start time");
        let Some(start) = local_time(&format!("{date} {started}"), utc_offset)
            .or_else(|| local_time(&format!("{date} 12:00"), utc_offset))
        else {
            problem(export, line, format!("no date in {date:?}"));
            continue;
        };
        // The end, on the day it started or, past midnight, the next.
        let end = local_time(&format!("{date} {}", time(r, "end time")), utc_offset)
            .map(|e| if e <= start { e + 86_400 } else { e })
            .filter(|e| e - start <= 86_400)
            .unwrap_or(0);
        let exercise = c.get(r, "Exercise").to_string();
        if exercise.is_empty() {
            problem(export, line, "no exercise");
            continue;
        }
        let name = c.get(r, "Workout Name").to_string();
        let at = *by_start.entry((start, name.clone())).or_insert_with(|| {
            export.sessions.push(Session {
                name,
                start: start * 1000,
                end: end * 1000,
                rows: Vec::new(),
            });
            export.sessions.len() - 1
        });
        for (reps, weight) in &sets {
            let cell = |i: &usize| r.get(*i).map_or("", |v| v.trim());
            let (Some(n), Some(w)) = (number(cell(reps)), number(weight.as_ref().map_or("", cell)))
            else {
                problem(export, line, "a number that doesn't read");
                continue;
            };
            // A set left blank is one not done.
            push_row(
                export,
                at,
                line,
                Read {
                    exercise: exercise.clone(),
                    kind: Kind::Working,
                    weight_lb: w * to_lb,
                    reps: n,
                    seconds: 0.0,
                    metres: 0.0,
                },
            );
        }
    }
}

/// The offset in a Strong `Timezone`, `America/Los_Angeles (-07:00)
/// [device]`: seconds east of UTC.
fn zone_offset(text: &str) -> Option<i64> {
    let inner = text.split_once('(')?.1.split_once(')')?.0.trim();
    let sign = match inner.chars().next()? {
        '+' => 1,
        '-' | '\u{2212}' => -1,
        _ => return None,
    };
    let (h, m) = inner[inner.chars().next()?.len_utf8()..].split_once(':')?;
    let (h, m) = (h.parse::<i64>().ok()?, m.parse::<i64>().ok()?);
    if h > 14 || m > 59 {
        return None;
    }
    Some(sign * (h * 3600 + m * 60))
}

fn read_hevy(
    records: &[Vec<String>],
    c: &Columns,
    unit: AppWeightUnit,
    utc_offset: i64,
    export: &mut Export,
) {
    let weight = c.first_of(&["weight_kg", "weight_lbs", "weight_lb", "weight"]);
    let to_lb = match weight {
        Some("weight_kg") => KG_LB,
        Some("weight_lbs") | Some("weight_lb") => 1.0,
        _ => unit.to_lb(1.0),
    };
    export.unit_given = matches!(
        weight,
        Some("weight_kg") | Some("weight_lbs") | Some("weight_lb")
    );
    let distance = c.first_of(&[
        "distance_km",
        "distance_miles",
        "distance_meters",
        "distance",
    ]);
    let to_metres = match distance {
        Some("distance_km") => 1000.0,
        Some("distance_miles") => MILE_METRES,
        _ => 1.0,
    };
    let mut by_start: BTreeMap<(i64, String), usize> = BTreeMap::new();
    for (line, r) in records.iter().enumerate() {
        if r.iter().all(|v| v.trim().is_empty()) {
            continue;
        }
        let Some(start) = local_time(c.get(r, "start_time"), utc_offset) else {
            problem(
                export,
                line,
                format!("no start time in {:?}", c.get(r, "start_time")),
            );
            continue;
        };
        let exercise = c.get(r, "exercise_title").to_string();
        if exercise.is_empty() {
            problem(export, line, "no exercise");
            continue;
        }
        let kind = match c.get(r, "set_type").to_ascii_lowercase().as_str() {
            "warmup" => Kind::Warmup,
            "dropset" | "drop" => Kind::Drop,
            _ => Kind::Working,
        };
        let (Some(w), Some(reps), Some(seconds), Some(dist)) = (
            number(weight.map_or("", |n| c.get(r, n))),
            number(c.get(r, "reps")),
            number(c.get(r, "duration_seconds")),
            number(distance.map_or("", |n| c.get(r, n))),
        ) else {
            problem(export, line, "a number that doesn't read");
            continue;
        };
        let name = c.get(r, "title").to_string();
        let end = local_time(c.get(r, "end_time"), utc_offset).unwrap_or(0);
        let at = *by_start.entry((start, name.clone())).or_insert_with(|| {
            export.sessions.push(Session {
                name,
                start: start * 1000,
                end: end * 1000,
                rows: Vec::new(),
            });
            export.sessions.len() - 1
        });
        push_row(
            export,
            at,
            line,
            Read {
                exercise,
                kind,
                weight_lb: w * to_lb,
                reps,
                seconds,
                metres: dist * to_metres,
            },
        );
    }
}

/// One set as read, before it's checked: numbers as given, the weight
/// already in pounds and the distance in metres.
struct Read {
    exercise: String,
    kind: Kind,
    weight_lb: f32,
    reps: f32,
    seconds: f32,
    metres: f32,
}

fn push_row(export: &mut Export, session: usize, line: usize, read: Read) {
    let Read {
        exercise,
        kind,
        weight_lb,
        reps,
        seconds,
        metres,
    } = read;
    if reps < 0.0 || seconds < 0.0 || metres < 0.0 || weight_lb.abs() > 5000.0 {
        problem(export, line, "a number out of range");
        return;
    }
    let row = Row {
        exercise,
        kind,
        // Assisted lifts write the help as a negative weight: none added.
        weight_lb: weight_lb.max(0.0),
        reps: reps.round() as i32,
        seconds: seconds.round() as i32,
        metres: metres.round() as i32,
    };
    if row.reps == 0 && row.seconds == 0 && row.metres == 0 {
        return;
    }
    export.sessions[session].rows.push(row);
}

/// RFC 4180: fields split on `delimiter`, `"` quoting (a doubled one inside
/// is one), quoted fields may hold the delimiter and line breaks.
fn parse_csv(text: &str, delimiter: char) -> Vec<Vec<String>> {
    let mut records = Vec::new();
    let mut record = Vec::new();
    let mut field = String::new();
    let mut quoted = false;
    let mut chars = text.chars().peekable();
    while let Some(ch) = chars.next() {
        if quoted {
            match ch {
                '"' if chars.peek() == Some(&'"') => {
                    field.push('"');
                    chars.next();
                }
                '"' => quoted = false,
                _ => field.push(ch),
            }
            continue;
        }
        match ch {
            '"' if field.is_empty() => quoted = true,
            c if c == delimiter => record.push(std::mem::take(&mut field)),
            '\r' => {}
            '\n' => {
                record.push(std::mem::take(&mut field));
                records.push(std::mem::take(&mut record));
            }
            _ => field.push(ch),
        }
    }
    if !field.is_empty() || !record.is_empty() {
        record.push(field);
        records.push(record);
    }
    records
}

/// Days from 1 January 1970 to a date of the proleptic Gregorian calendar.
fn days_from_civil(y: i64, m: i64, d: i64) -> i64 {
    let y = if m <= 2 { y - 1 } else { y };
    let era = y.div_euclid(400);
    let yoe = y - era * 400;
    let mp = (m + 9) % 12;
    let doy = (153 * mp + 2) / 5 + d - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    era * 146_097 + doe - 719_468
}

fn month(name: &str) -> Option<i64> {
    const MONTHS: [&str; 12] = [
        "jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec",
    ];
    let lower = name.to_ascii_lowercase();
    MONTHS
        .iter()
        .position(|m| lower.starts_with(m))
        .map(|i| i as i64 + 1)
}

/// A local date and time as the exports write them, as Unix seconds:
/// `2020-12-30 18:51:52`, `2020-12-30 18:51`, `2020-12-30T18:51:52`
/// (an offset or `Z` after it is used), `01 Aug 2024, 18:23`,
/// `Aug 1, 2024, 6:23 PM`.
pub fn local_time(text: &str, utc_offset: i64) -> Option<i64> {
    let text = text.trim();
    if text.is_empty() {
        return None;
    }
    let (date, time, zone) = split_date_time(text)?;
    let (y, m, d) = parse_date(&date)?;
    if !(1970..=2200).contains(&y) || !(1..=12).contains(&m) || !(1..=31).contains(&d) {
        return None;
    }
    let seconds = parse_time(&time)?;
    let local = days_from_civil(y, m, d) * 86_400 + seconds;
    Some(local - zone.unwrap_or(utc_offset))
}

/// The date part, the time part, and an offset the text gives (seconds
/// east).
fn split_date_time(text: &str) -> Option<(String, String, Option<i64>)> {
    // ISO: 2024-08-01T18:23:00Z or +02:00.
    if let Some((date, rest)) = text.split_once('T') {
        if date.len() == 10 && date.as_bytes()[4] == b'-' {
            let (time, zone) = if let Some(t) = rest.strip_suffix('Z') {
                (t.to_string(), Some(0))
            } else if let Some(i) = rest.rfind(['+', '-']).filter(|&i| i >= 5) {
                let (t, z) = rest.split_at(i);
                let sign = if z.starts_with('-') { -1 } else { 1 };
                let z = z[1..].replace(':', "");
                let hours: i64 = z.get(..2)?.parse().ok()?;
                let minutes: i64 = z.get(2..4).unwrap_or("0").parse().ok()?;
                (t.to_string(), Some(sign * (hours * 3600 + minutes * 60)))
            } else {
                (rest.to_string(), None)
            };
            return Some((date.to_string(), time, zone));
        }
    }
    // The time is the last part with a colon; the date is before it.
    let colon = text.find(':')?;
    let time_start = text[..colon]
        .rfind(|c: char| !c.is_ascii_digit())
        .map_or(0, |j| j + 1);
    let date = text[..time_start].trim().trim_end_matches(',').trim();
    let time = text[time_start..].trim();
    Some((date.to_string(), time.to_string(), None))
}

fn parse_date(date: &str) -> Option<(i64, i64, i64)> {
    let parts: Vec<&str> = date
        .split(['-', '/', ' ', ',', '.'])
        .filter(|p| !p.is_empty())
        .collect();
    match parts.as_slice() {
        [y, m, d] if y.len() == 4 && y.chars().all(|c| c.is_ascii_digit()) => {
            Some((y.parse().ok()?, m.parse().ok()?, d.parse().ok()?))
        }
        // 01 Aug 2024
        [d, m, y] if d.chars().all(|c| c.is_ascii_digit()) && month(m).is_some() => {
            Some((y.parse().ok()?, month(m)?, d.parse().ok()?))
        }
        // Aug 1 2024
        [m, d, y] if month(m).is_some() => Some((y.parse().ok()?, month(m)?, d.parse().ok()?)),
        _ => None,
    }
}

fn parse_time(time: &str) -> Option<i64> {
    let lower = time.to_ascii_lowercase();
    let (clock, pm, am) = if let Some(t) = lower.strip_suffix("pm") {
        (t.trim().to_string(), true, false)
    } else if let Some(t) = lower.strip_suffix("am") {
        (t.trim().to_string(), false, true)
    } else {
        (lower.trim().to_string(), false, false)
    };
    let clock = clock.split('.').next()?;
    let parts: Vec<i64> = clock
        .split(':')
        .map(|p| p.parse().ok())
        .collect::<Option<_>>()?;
    let (mut h, m, s) = match parts.as_slice() {
        [h, m] => (*h, *m, 0),
        [h, m, s] => (*h, *m, *s),
        _ => return None,
    };
    if pm && h < 12 {
        h += 12;
    }
    if am && h == 12 {
        h = 0;
    }
    if !(0..24).contains(&h) || !(0..60).contains(&m) || !(0..61).contains(&s) {
        return None;
    }
    Some(h * 3600 + m * 60 + s)
}

/// A workout's length as Strong writes it: `2h 38m`, `45m`, `1h`,
/// `3600`, `01:02:00`. 0 when it can't be read.
fn seconds_of(text: &str) -> i64 {
    let text = text.trim();
    if let Ok(n) = text.parse::<f64>() {
        return n.max(0.0) as i64;
    }
    if text.contains(':') {
        return parse_time(text).unwrap_or(0);
    }
    let mut total = 0;
    let mut digits = String::new();
    for ch in text.chars() {
        if ch.is_ascii_digit() {
            digits.push(ch);
            continue;
        }
        let n: i64 = digits.parse().unwrap_or(0);
        match ch {
            'h' => total += n * 3600,
            'm' => total += n * 60,
            's' => total += n,
            _ => continue,
        }
        digits.clear();
    }
    total
}

// ── Matching an export's exercises to the account's lifts ──

/// An exercise's name in lowercase words, and the equipment its
/// parenthesis names: `Bench Press (Barbell)` is `bench press`, barbell.
fn split_name(name: &str) -> (String, Option<Equip>) {
    let (base, equip) = match (name.find('('), name.rfind(')')) {
        (Some(open), Some(close)) if close > open => {
            (name[..open].to_string(), Some(&name[open + 1..close]))
        }
        _ => (name.to_string(), None),
    };
    (words(&base), equip.and_then(|e| equipment(&words(e))))
}

fn words(text: &str) -> String {
    text.to_ascii_lowercase()
        .split(|c: char| !c.is_ascii_alphanumeric())
        .filter(|w| !w.is_empty())
        .collect::<Vec<_>>()
        .join(" ")
}

/// Equipment as the exports name it.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Equip {
    Style(EquipmentStyle),
    /// Bodyweight with weight added (a belt, a vest).
    Weighted,
    /// Bodyweight with help (a band, a machine): its weights say nothing.
    Assisted,
}

fn equipment(text: &str) -> Option<Equip> {
    let has = |w: &str| text.contains(w);
    Some(if has("assisted") {
        Equip::Assisted
    } else if has("weighted") {
        Equip::Weighted
    } else if has("smith") || has("machine") || has("plate loaded") || has("lever") {
        Equip::Style(EquipmentStyle::Machine)
    } else if has("cable") || has("band") {
        Equip::Style(EquipmentStyle::Cable)
    } else if has("dumbbell") || has("kettlebell") {
        Equip::Style(EquipmentStyle::Dumbbell)
    } else if has("barbell") || has("ez bar") || has("trap bar") || has("bar") {
        Equip::Style(EquipmentStyle::Barbell)
    } else if has("bodyweight") || has("body weight") {
        Equip::Style(EquipmentStyle::Bodyweight)
    } else {
        return None;
    })
}

/// The other apps' names for the built-in lifts: their words (without the
/// equipment), the equipment it must be (None: what the lift is, or none
/// named), and the lift.
const ALIASES: &[(&str, Option<EquipmentStyle>, &str)] = {
    use EquipmentStyle::*;
    &[
        ("bench press", Some(Dumbbell), "dumbbell_bench_press"),
        ("bench press", None, "bench_press"),
        ("flat bench press", None, "bench_press"),
        (
            "incline bench press",
            Some(Dumbbell),
            "incline_dumbbell_press",
        ),
        ("incline bench press", None, "incline_bench_press"),
        ("incline press", Some(Dumbbell), "incline_dumbbell_press"),
        ("bench press close grip", None, "close_grip_bench_press"),
        ("close grip bench press", None, "close_grip_bench_press"),
        ("squat", None, "squat"),
        ("back squat", None, "squat"),
        ("full squat", None, "squat"),
        ("front squat", None, "front_squat"),
        ("goblet squat", None, "goblet_squat"),
        ("hack squat", None, "hack_squat"),
        ("sumo squat", None, "sumo_squat"),
        ("bulgarian split squat", None, "bulgarian_split_squat"),
        ("split squat", Some(Dumbbell), "bulgarian_split_squat"),
        ("deadlift", None, "deadlift"),
        ("conventional deadlift", None, "deadlift"),
        ("romanian deadlift", None, "romanian_deadlift"),
        ("sumo deadlift", None, "sumo_deadlift"),
        ("overhead press", Some(Dumbbell), "dumbbell_shoulder_press"),
        ("overhead press", None, "overhead_press"),
        ("shoulder press", Some(Dumbbell), "dumbbell_shoulder_press"),
        ("shoulder press", Some(Barbell), "overhead_press"),
        (
            "seated shoulder press",
            Some(Dumbbell),
            "dumbbell_shoulder_press",
        ),
        ("military press", None, "overhead_press"),
        ("strict military press", None, "overhead_press"),
        (
            "seated overhead press",
            Some(Dumbbell),
            "dumbbell_shoulder_press",
        ),
        ("strict press", None, "overhead_press"),
        ("arnold press", None, "arnold_press"),
        ("bent over row", Some(Dumbbell), "dumbbell_row"),
        ("bent over row", None, "barbell_row"),
        ("barbell row", None, "barbell_row"),
        ("bent over one arm row", None, "dumbbell_row"),
        ("dumbbell row", None, "dumbbell_row"),
        ("one arm row", Some(Dumbbell), "dumbbell_row"),
        ("pendlay row", None, "pendlay_row"),
        ("t bar row", None, "t_bar_row"),
        ("seated row", Some(Cable), "seated_cable_row"),
        ("seated cable row", None, "seated_cable_row"),
        ("seated cable row v grip", None, "seated_cable_row"),
        ("hip thrust", None, "hip_thrust"),
        ("single leg hip thrust", None, "single_leg_hip_thrust"),
        ("glute bridge", None, "glute_bridge"),
        ("lunge", None, "lunge"),
        ("walking lunge", None, "walking_lunge"),
        ("curtsy lunge", None, "curtsy_lunge"),
        ("step up", None, "step_up"),
        ("leg curl", None, "leg_curl"),
        ("lying leg curl", None, "leg_curl"),
        ("seated leg curl", None, "leg_curl"),
        ("leg press", None, "leg_press"),
        ("leg extension", None, "leg_extension"),
        ("chest fly", Some(Dumbbell), "dumbbell_fly"),
        ("chest fly", Some(Cable), "cable_fly"),
        ("chest fly", Some(Machine), "pec_deck"),
        ("dumbbell fly", None, "dumbbell_fly"),
        ("fly", Some(Dumbbell), "dumbbell_fly"),
        ("cable fly", None, "cable_fly"),
        ("cable crossover", None, "cable_fly"),
        ("cable fly crossovers", None, "cable_fly"),
        ("pec deck", None, "pec_deck"),
        ("butterfly", None, "pec_deck"),
        ("butterfly pec deck", None, "pec_deck"),
        ("chest press", Some(Machine), "machine_chest_press"),
        ("iso lateral chest press", None, "machine_chest_press"),
        ("push up", None, "push_up"),
        ("pushup", None, "push_up"),
        ("chest dip", None, "chest_dip"),
        ("dip", None, "chest_dip"),
        ("triceps dip", None, "tricep_dip"),
        ("tricep dip", None, "tricep_dip"),
        ("bench dip", None, "tricep_dip"),
        ("pull up", None, "pull_up"),
        ("pullup", None, "pull_up"),
        ("chin up", None, "chin_up"),
        ("chinup", None, "chin_up"),
        ("lat pulldown", None, "lat_pulldown"),
        ("lat pulldown cable", None, "lat_pulldown"),
        ("face pull", None, "face_pull"),
        ("shrug", None, "shrug"),
        ("back extension", None, "back_extension"),
        ("hyperextension", None, "back_extension"),
        ("lateral raise", None, "lateral_raise"),
        ("side lateral raise", None, "lateral_raise"),
        ("front raise", None, "front_raise"),
        ("reverse fly", Some(Dumbbell), "rear_delt_fly"),
        ("rear delt fly", None, "rear_delt_fly"),
        ("rear delt reverse fly", Some(Dumbbell), "rear_delt_fly"),
        ("upright row", None, "upright_row"),
        ("bicep curl", Some(Barbell), "barbell_curl"),
        ("bicep curl", Some(Dumbbell), "dumbbell_curl"),
        ("bicep curl", Some(Cable), "cable_curl"),
        ("biceps curl", Some(Barbell), "barbell_curl"),
        ("biceps curl", Some(Dumbbell), "dumbbell_curl"),
        ("biceps curl", Some(Cable), "cable_curl"),
        ("curl", Some(Barbell), "barbell_curl"),
        ("curl", Some(Dumbbell), "dumbbell_curl"),
        ("ez bar curl", None, "barbell_curl"),
        ("barbell curl", None, "barbell_curl"),
        ("dumbbell curl", None, "dumbbell_curl"),
        ("cable curl", None, "cable_curl"),
        ("hammer curl", None, "hammer_curl"),
        ("preacher curl", None, "preacher_curl"),
        ("concentration curl", None, "concentration_curl"),
        ("triceps pushdown", None, "tricep_pushdown"),
        ("tricep pushdown", None, "tricep_pushdown"),
        ("triceps rope pushdown", None, "tricep_pushdown"),
        (
            "triceps pushdown cable straight bar",
            None,
            "tricep_pushdown",
        ),
        (
            "triceps extension",
            Some(Dumbbell),
            "overhead_tricep_extension",
        ),
        (
            "overhead triceps extension",
            None,
            "overhead_tricep_extension",
        ),
        (
            "overhead tricep extension",
            None,
            "overhead_tricep_extension",
        ),
        ("skullcrusher", None, "skull_crusher"),
        ("skull crusher", None, "skull_crusher"),
        ("lying triceps extension", Some(Barbell), "skull_crusher"),
        ("triceps kickback", None, "tricep_kickback"),
        ("tricep kickback", None, "tricep_kickback"),
        ("calf raise", Some(Dumbbell), "calf_raise"),
        ("standing calf raise", Some(Dumbbell), "calf_raise"),
        ("seated calf raise", None, "seated_calf_raise"),
        ("nordic hamstring curl", None, "nordic_curl"),
        ("nordic curl", None, "nordic_curl"),
        ("good morning", None, "good_morning"),
        ("glute kickback", None, "glute_kickback"),
        ("frog pump", None, "frog_pump"),
        ("cable pull through", None, "cable_pull_through"),
        ("pull through", None, "cable_pull_through"),
        ("hip abductor", None, "hip_abduction"),
        ("hip abduction", None, "hip_abduction"),
        ("hip adductor", None, "hip_adduction"),
        ("hip adduction", None, "hip_adduction"),
        ("plank", None, "plank"),
        ("hanging leg raise", None, "hanging_leg_raise"),
        ("cable crunch", None, "cable_crunch"),
        ("russian twist", None, "russian_twist"),
        ("ab wheel", None, "ab_wheel_rollout"),
        ("ab wheel rollout", None, "ab_wheel_rollout"),
        ("sit up", None, "sit_up"),
        ("situp", None, "sit_up"),
        ("crunch", None, "crunch"),
        ("mountain climber", None, "mountain_climber"),
    ]
};

/// What an exercise's sets count, from what they hold.
fn measure_of(rows: &[&Row]) -> LiftMeasure {
    let any = |f: fn(&Row) -> bool| rows.iter().any(|r| f(r));
    if any(|r| r.reps > 0) {
        LiftMeasure::Reps
    } else if any(|r| r.seconds > 0) {
        LiftMeasure::Seconds
    } else {
        LiftMeasure::Metres
    }
}

/// The account's lift an export's exercise is: by the other apps' names
/// for the built-in lifts, then by the lift's own name; one that loads
/// another way (equipment) or counts something else (reps, seconds,
/// metres) isn't it.
fn match_exercise(program: &Program, name: &str, measure: LiftMeasure) -> Option<String> {
    match_name(program, name, measure).or_else(|| {
        // "Pull Ups", "Calf Raises", "shrugs": each said once.
        let one = singular(name);
        (one != name)
            .then(|| match_name(program, &one, measure))
            .flatten()
    })
}

/// `name` with each word's plural `s` off ("ups", "raises"): not where
/// the s is the word's own ("press", "abs", "bus").
fn singular(name: &str) -> String {
    name.split(' ')
        .map(|w| {
            let lower = w.to_ascii_lowercase();
            let own = lower.ends_with("ss") || lower.ends_with("us") || lower == "abs";
            if w.len() >= 3 && lower.ends_with('s') && !own {
                &w[..w.len() - 1]
            } else {
                w
            }
        })
        .collect::<Vec<_>>()
        .join(" ")
}

fn match_name(program: &Program, name: &str, measure: LiftMeasure) -> Option<String> {
    let (base, equip) = split_name(name);
    if equip == Some(Equip::Assisted) {
        return None;
    }
    let fits = |def: &ExerciseDef| {
        def.measure == measure
            && match equip {
                None => true,
                Some(Equip::Style(style)) => style == def.equipment,
                Some(Equip::Weighted) => def.equipment == EquipmentStyle::Bodyweight,
                Some(Equip::Assisted) => false,
            }
    };
    // The account's own lift of this name first: an earlier import's.
    let own = program
        .exercises
        .iter()
        .find(|e| words(&e.name) == words(name) && e.measure == measure);
    if let Some(own) = own {
        return Some(own.key.clone());
    }
    for (alias, style, key) in ALIASES {
        if *alias != base {
            continue;
        }
        if let (Some(style), Some(Equip::Style(given))) = (style, equip) {
            if *style != given {
                continue;
            }
        }
        if let Some(def) = program.exercise(key) {
            if fits(def) {
                return Some(def.key.clone());
            }
        }
    }
    program
        .exercises
        .iter()
        .find(|e| {
            let ours = words(&e.name);
            (ours == base || ours.replace(' ', "") == base.replace(' ', "")) && fits(e)
        })
        .map(|e| e.key.clone())
}

/// Muscles a name's words say it trains, most first: a guess the person
/// checks.
fn guess_weights(base: &str) -> Vec<(&'static str, f32)> {
    let has = |w: &str| base.contains(w);
    let rules: &[(bool, &[(&str, f32)])] = &[
        (
            has("leg curl") || has("hamstring") || has("nordic"),
            &[("hamstrings", 1.0)],
        ),
        (has("calf"), &[("calves", 1.0)]),
        (has("adduct"), &[("adductors", 1.0)]),
        (has("abduct"), &[("glutes", 1.0)]),
        (
            has("wrist") || has("farmer") || has("grip") || has("forearm"),
            &[("forearms", 1.0)],
        ),
        (
            has("crunch")
                || has("plank")
                || has("sit up")
                || has("leg raise")
                || has("twist")
                || has("hollow")
                || has("ab ")
                || base.starts_with("ab")
                || has("oblique")
                || has("core"),
            &[("core", 1.0)],
        ),
        (has("shrug"), &[("traps", 1.0)]),
        (
            has("face pull") || has("reverse fly") || has("rear delt"),
            &[("rear_delts", 1.0), ("traps", 0.5)],
        ),
        (
            has("clean") || has("snatch") || has("jerk"),
            &[
                ("glutes", 1.0),
                ("quads", 0.5),
                ("hamstrings", 0.5),
                ("traps", 0.5),
            ],
        ),
        (
            has("romanian") || has("rdl") || has("stiff") || has("good morning"),
            &[("hamstrings", 1.0), ("glutes", 0.5)],
        ),
        (
            has("deadlift"),
            &[("back", 1.0), ("hamstrings", 0.5), ("glutes", 0.5)],
        ),
        (
            has("thrust") || has("glute") || has("bridge") || (has("kickback") && !has("tricep")),
            &[("glutes", 1.0), ("hamstrings", 0.25)],
        ),
        (
            has("lunge") || has("split squat") || has("step up"),
            &[("quads", 1.0), ("glutes", 0.5), ("adductors", 0.5)],
        ),
        (
            has("squat") || has("leg press"),
            &[("quads", 1.0), ("glutes", 0.5), ("adductors", 0.5)],
        ),
        (has("leg extension") || has("sissy"), &[("quads", 1.0)]),
        (
            has("pulldown") || has("pull up") || has("chin up") || has("pullover") || has("lat "),
            &[("back", 1.0), ("biceps", 0.5)],
        ),
        (
            has("row"),
            &[("back", 1.0), ("biceps", 0.5), ("rear_delts", 0.5)],
        ),
        (
            has("lateral raise")
                || has("front raise")
                || has("upright")
                || has("rotator")
                || has("rotation")
                || has("full can")
                || has("raise to face")
                || has("side lying"),
            &[("shoulders", 1.0)],
        ),
        (
            has("overhead press")
                || has("shoulder press")
                || has("military")
                || has("arnold")
                || has("push press"),
            &[("shoulders", 1.0), ("triceps", 0.5)],
        ),
        (
            has("tricep") || has("skull") || has("pushdown") || has("close grip"),
            &[("triceps", 1.0)],
        ),
        // `21`/`21s`: curls in sevens.
        (
            has("curl") || base == "21" || base == "21s",
            &[("biceps", 1.0)],
        ),
        (has("fly") || has("pec"), &[("chest", 1.0)]),
        (
            has("bench") || has("chest") || has("push up") || has("dip") || has("press"),
            &[("chest", 1.0), ("triceps", 0.5), ("shoulders", 0.5)],
        ),
        (
            has("back extension") || has("hyperextension"),
            &[("back", 1.0), ("glutes", 0.5), ("hamstrings", 0.5)],
        ),
    ];
    rules
        .iter()
        .find(|(hit, _)| *hit)
        .map(|(_, w)| w.to_vec())
        .unwrap_or_default()
}

/// Where a muscle the program doesn't have counts instead: the nearest one
/// of the ten every program has.
fn nearest(muscle: &str) -> &str {
    match muscle {
        "traps" => "back",
        "rear_delts" => "shoulders",
        "forearms" => "biceps",
        "adductors" => "quads",
        other => other,
    }
}

/// A lift of the account's own for an exercise no lift is: its key from
/// its name (unique in the program and among `taken`), its equipment and
/// measure from the export, its class and muscles guessed.
fn draft_for(
    program: &Program,
    name: &str,
    rows: &[&Row],
    taken: &HashSet<String>,
) -> ExerciseDraft {
    let (base, equip) = split_name(name);
    let measure = measure_of(rows);
    let loaded = rows.iter().any(|r| r.weight_lb > 0.0);
    let style = match equip {
        Some(Equip::Style(style)) => style,
        Some(Equip::Weighted) | Some(Equip::Assisted) => EquipmentStyle::Bodyweight,
        None if !loaded => EquipmentStyle::Bodyweight,
        None => EquipmentStyle::Machine,
    };
    let class = if style == EquipmentStyle::Bodyweight {
        "bodyweight"
    } else if style == EquipmentStyle::Barbell
        && [
            "squat", "deadlift", "press", "row", "thrust", "clean", "snatch", "jerk",
        ]
        .iter()
        .any(|w| base.contains(w))
    {
        "heavy"
    } else {
        "standard"
    };
    let class = if program.classes.contains_key(class) {
        class.to_string()
    } else {
        program.classes.keys().next().cloned().unwrap_or_default()
    };
    let list = &program.muscles;
    let known = |m: &str| list.iter().any(|d| d.key == m);
    let mut weights: Vec<MuscleWeight> = Vec::new();
    for (muscle, sets) in guess_weights(&base) {
        let muscle = if known(muscle) {
            muscle
        } else {
            nearest(muscle)
        };
        if known(muscle) && !weights.iter().any(|w| w.muscle == muscle) {
            weights.push(MuscleWeight {
                muscle: muscle.to_string(),
                sets,
            });
        }
    }
    // A program's lift trains something: a name that says nothing is core,
    // a guess the person can change, rather than a lift the program refuses
    // (and the whole import with it).
    if weights.is_empty() {
        let fallback = if known("core") {
            Some("core")
        } else {
            list.first().map(|m| m.key.as_str())
        };
        if let Some(muscle) = fallback {
            weights.push(MuscleWeight {
                muscle: muscle.to_string(),
                sets: 1.0,
            });
        }
    }
    let mut key: String = words(name).replace(' ', "_");
    if !key.starts_with(|c: char| c.is_ascii_lowercase()) {
        key = format!("lift_{key}");
    }
    key.truncate(44);
    let key = key.trim_end_matches('_').to_string();
    let mut unique = key.clone();
    let mut n = 2;
    while program.knows(&unique) || taken.contains(&unique) {
        unique = format!("{key}_{n}");
        n += 1;
    }
    let display: String = name.trim().chars().take(60).collect();
    let short: String = {
        let (base_name, _) = name.split_once('(').unwrap_or((name, ""));
        base_name
            .trim()
            .chars()
            .take(12)
            .collect::<String>()
            .trim()
            .to_string()
    };
    ExerciseDraft {
        key: unique,
        name: display,
        short_name: if short.is_empty() {
            "Lift".into()
        } else {
            short
        },
        equipment: style.to_proto() as i32,
        measure: measure.to_proto() as i32,
        class_name: class,
        weights,
        per_side: base.contains("single") || base.contains("one arm") || base.contains("one leg"),
        description: String::new(),
    }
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
    let mut rows: HashMap<&str, Vec<&Row>> = HashMap::new();
    let mut sessions: HashMap<&str, i32> = HashMap::new();
    let mut new = 0;
    let mut sets = 0;
    let mut already = 0;
    for s in &export.sessions {
        if already_held(&held, s.start) {
            already += 1;
            continue;
        }
        new += 1;
        let mut seen: HashSet<&str> = HashSet::new();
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
    let mut taken = HashSet::new();
    let exercises = order
        .iter()
        .map(|name| {
            let its = &rows[name.as_str()];
            let matched = match_exercise(program, name, measure_of(its));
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
    let written = |lb: f32| {
        if export.unit_given {
            lb
        } else {
            lb / export.unit.to_lb(1.0)
        }
    };
    crate::pb::PreviewImportResponse {
        heaviest_exercise: heaviest.map_or(String::new(), |r| r.exercise.clone()),
        heaviest_weight: heaviest.map_or(0.0, |r| (written(r.weight_lb) * 100.0).round() / 100.0),
        heaviest_reps: heaviest.map_or(0, |r| r.reps),
        source: export.source.key().to_string(),
        workouts: new,
        sets,
        first_at_ms: starts.first().copied().unwrap_or(0),
        last_at_ms: starts.last().copied().unwrap_or(0),
        already_here: already,
        exercises,
        problems: export.problems.clone(),
        unit_given: export.unit_given,
    }
}

/// A lift of the account's own from a draft.
pub fn exercise_from_draft(draft: &ExerciseDraft) -> ExerciseDef {
    let equipment = match EquipmentKind::try_from(draft.equipment) {
        Ok(EquipmentKind::Barbell) => EquipmentStyle::Barbell,
        Ok(EquipmentKind::Dumbbell) => EquipmentStyle::Dumbbell,
        Ok(EquipmentKind::Cable) => EquipmentStyle::Cable,
        Ok(EquipmentKind::Bodyweight) => EquipmentStyle::Bodyweight,
        _ => EquipmentStyle::Machine,
    };
    let measure = match Measure::try_from(draft.measure) {
        Ok(Measure::Seconds) => LiftMeasure::Seconds,
        Ok(Measure::Metres) => LiftMeasure::Metres,
        _ => LiftMeasure::Reps,
    };
    ExerciseDef {
        key: draft.key.clone(),
        name: draft.name.trim().to_string(),
        short_name: draft.short_name.trim().to_string(),
        equipment,
        one_dumbbell: false,
        weights: draft
            .weights
            .iter()
            .filter(|w| w.sets > 0.0)
            .map(|w| (w.muscle.clone(), w.sets))
            .collect(),
        class: draft.class_name.clone(),
        progression: None,
        description: draft.description.trim().to_string(),
        params: BTreeMap::new(),
        measure,
        per_side: draft.per_side,
        tempo: String::new(),
        scheme: None,
        unsorted: false,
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
    chosen: &HashMap<String, String>,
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
        let workout_id = derived_id(&format!("import:{}", s.start), 0);
        // Spread the sets over the workout: its length, or two minutes a
        // set when the export doesn't say.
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
                started_at_ms: ended - 30_000.min(step),
                ended_at_ms: ended,
                rest_until_ms: ended,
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
                    export.source.name().to_string()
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

#[cfg(test)]
mod tests;
