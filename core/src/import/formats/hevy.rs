//! **Hevy**: `title,start_time,end_time,description,exercise_title,
//! superset_id,exercise_notes,set_index,set_type,weight_kg (or
//! weight_lbs),reps,distance_km (or distance_miles),duration_seconds,
//! rpe`, a row a set. Times are local, `01 Aug 2024, 18:23`; `set_type` is
//! `normal`, `warmup`, `dropset` or `failure`.

use super::{Format, Reading};
use crate::import::text::{local_time, number, Columns, MILE_METRES};
use crate::import::{Builder, Kind, Set, Source};
use crate::weight_units::AppWeightUnit;

pub(super) struct Hevy;

impl Format for Hevy {
    fn source(&self) -> Source {
        Source {
            key: "hevy",
            name: "Hevy",
        }
    }

    fn reads(&self, c: &Columns) -> bool {
        c.has("exercise_title") && c.has("set_index")
    }

    fn read(&self, rows: &[(usize, Vec<String>)], c: &Columns, at: &Reading, out: &mut Builder) {
        let weight = c.first_of(&["weight_kg", "weight_lbs", "weight_lb", "weight"]);
        out.stated_unit = match weight {
            Some("weight_kg") => Some(AppWeightUnit::Kg),
            Some("weight_lbs") | Some("weight_lb") => Some(AppWeightUnit::Lb),
            _ => None,
        };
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
        for (line, r) in rows {
            let line = *line;
            let Some(start) = local_time(c.get(r, "start_time"), at.utc_offset) else {
                out.problem(
                    line,
                    format!("no start time in {:?}", c.get(r, "start_time")),
                );
                continue;
            };
            let exercise = c.get(r, "exercise_title").to_string();
            if exercise.is_empty() {
                out.problem(line, "no exercise");
                continue;
            }
            let kind = match c.get(r, "set_type").to_ascii_lowercase().as_str() {
                "warmup" => Kind::Warmup,
                "dropset" | "drop" => Kind::Drop,
                _ => Kind::Working,
            };
            let (Some(weight), Some(reps), Some(seconds), Some(dist)) = (
                number(weight.map_or("", |n| c.get(r, n))),
                number(c.get(r, "reps")),
                number(c.get(r, "duration_seconds")),
                number(distance.map_or("", |n| c.get(r, n))),
            ) else {
                out.problem(line, "a number that doesn't read");
                continue;
            };
            let end = local_time(c.get(r, "end_time"), at.utc_offset).unwrap_or(0);
            let workout = out.workout(start, end, c.get(r, "title"));
            out.set(
                workout,
                line,
                Set {
                    exercise,
                    kind,
                    weight,
                    reps,
                    seconds,
                    metres: dist * to_metres,
                },
            );
        }
    }
}
