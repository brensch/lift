//! **StrongLifts 5×5**: a row per exercise of a workout, its sets across
//! the row: `Date (yyyy/mm/dd),Workout,Workout Name,…,Exercise,…,Start
//! Time (h:mm),End Time (h:mm),Notes,Set 1 (Reps), Set 1 (KG),Set 2
//! (Reps),…`, as many sets as its longest exercise. The date and times are
//! local (`12:12 AM`); a workout past midnight ends the next day. A set
//! left blank is one not done.
//!
//! Its weights' header says KG whatever they're in: an account in pounds
//! exports 130, 140, 145 (its 5 lb steps) under `(KG)`. So it states no
//! unit; the person picks.

use super::{Format, Reading};
use crate::import::text::{local_time, number, Columns};
use crate::import::{Builder, Kind, Set, Source};

pub(super) struct StrongLifts;

/// The cell of `row` in column `i`, trimmed; "" without one.
fn cell(row: &[String], i: Option<usize>) -> &str {
    i.and_then(|i| row.get(i)).map_or("", |v| v.trim())
}

impl Format for StrongLifts {
    fn source(&self) -> Source {
        Source {
            key: "stronglifts",
            name: "StrongLifts",
        }
    }

    fn reads(&self, c: &Columns) -> bool {
        c.has("Exercise") && c.has("Set 1 (Reps)")
    }

    fn read(&self, rows: &[(usize, Vec<String>)], c: &Columns, at: &Reading, out: &mut Builder) {
        // Each set's columns: its reps, and its weight if the header has it.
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
        // `Date (yyyy/mm/dd)` and its like, and the times: by how their
        // names start.
        let date_col = c.starting("date");
        let start_col = c.starting("start time");
        let end_col = c.starting("end time");
        for (line, r) in rows {
            let line = *line;
            let date = cell(r, date_col);
            let started = cell(r, start_col);
            let Some(start) = local_time(&format!("{date} {started}"), at.utc_offset)
                .or_else(|| local_time(&format!("{date} 12:00"), at.utc_offset))
            else {
                out.problem(line, format!("no date in {date:?}"));
                continue;
            };
            // The end, on the day it started or, past midnight, the next.
            let end = local_time(&format!("{date} {}", cell(r, end_col)), at.utc_offset)
                .map(|e| if e <= start { e + 86_400 } else { e })
                .filter(|e| e - start <= 86_400)
                .unwrap_or(0);
            let exercise = c.get(r, "Exercise").to_string();
            if exercise.is_empty() {
                out.problem(line, "no exercise");
                continue;
            }
            let workout = out.workout(start, end, c.get(r, "Workout Name"));
            for (reps, weight) in &sets {
                let (Some(reps), Some(weight)) =
                    (number(cell(r, Some(*reps))), number(cell(r, *weight)))
                else {
                    out.problem(line, "a number that doesn't read");
                    continue;
                };
                out.set(
                    workout,
                    line,
                    Set {
                        exercise: exercise.clone(),
                        kind: Kind::Working,
                        weight,
                        reps,
                        seconds: 0.0,
                        metres: 0.0,
                    },
                );
            }
        }
    }
}
