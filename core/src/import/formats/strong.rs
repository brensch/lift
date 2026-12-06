//! **Strong**: `Date,Workout Name,Duration,Exercise Name,Set Order,
//! Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE`, a row a set.
//! Android writes `;` between fields. `Date` is local, `2020-12-30
//! 18:51:52`; `Duration` is `2h 38m`, plain seconds (`Duration (sec)`) or
//! `01:02:00`. Newer exports name the units (`Weight (kg)`, `Distance
//! (m)`); older ones don't. `Set Order` is the set's number, or `W`
//! (warmup), `D` (drop) or `F` (to failure); `Rest Timer` and `Note` rows
//! aren't sets.
//!
//! Exports since 2025 name it `Date,Timezone,Workout,Workout Duration (s),
//! Group,Exercise,Set,Weight (lb),Reps,RPE,Distance (m),Duration (s),
//! Rest Timer (s),Workout Notes,Exercise Notes`: the same with other
//! names, the workout's length in seconds, a set's own time in `Duration
//! (s)`, and each row's offset in `Timezone` (`America/Los_Angeles
//! (-07:00) [device]`), read in place of the phone's.

use super::{Format, Reading};
use crate::import::text::{local_time, number, seconds_of, Columns, MILE_METRES};
use crate::import::{Builder, Kind, Set, Source};
use crate::weight_units::AppWeightUnit;

pub(super) struct Strong;

impl Format for Strong {
    fn source(&self) -> Source {
        Source {
            key: "strong",
            name: "Strong",
        }
    }

    fn reads(&self, c: &Columns) -> bool {
        (c.has("Exercise Name") || c.has("Exercise")) && (c.has("Set Order") || c.has("Set"))
    }

    fn read(&self, rows: &[(usize, Vec<String>)], c: &Columns, at: &Reading, out: &mut Builder) {
        let weight = c.first_of(&["Weight (kg)", "Weight (lbs)", "Weight (lb)", "Weight"]);
        out.stated_unit = match weight {
            Some("Weight (kg)") => Some(AppWeightUnit::Kg),
            Some("Weight (lbs)") | Some("Weight (lb)") => Some(AppWeightUnit::Lb),
            _ => None,
        };
        let distance = c.first_of(&["Distance (m)", "Distance (km)", "Distance (mi)", "Distance"]);
        let to_metres = match distance {
            Some("Distance (km)") => 1000.0,
            Some("Distance (mi)") => MILE_METRES,
            // Strong's own: metres in a metric account, miles otherwise.
            Some("Distance") if at.unit == AppWeightUnit::Lb => MILE_METRES,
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
        for (line, r) in rows {
            let line = *line;
            let order = c.get(r, order_col);
            if order.eq_ignore_ascii_case("Rest Timer") || order.eq_ignore_ascii_case("Note") {
                continue;
            }
            let kind = match order.to_ascii_uppercase().as_str() {
                "W" => Kind::Warmup,
                "D" => Kind::Drop,
                _ => Kind::Working,
            };
            let offset = zone_offset(c.get(r, "Timezone")).unwrap_or(at.utc_offset);
            let Some(start) = local_time(c.get(r, "Date"), offset) else {
                out.problem(line, format!("no date in {:?}", c.get(r, "Date")));
                continue;
            };
            let exercise = c.get(r, exercise_col).to_string();
            if exercise.is_empty() {
                out.problem(line, "no exercise");
                continue;
            }
            let (Some(weight), Some(reps), Some(seconds), Some(dist)) = (
                number(weight.map_or("", |n| c.get(r, n))),
                number(c.get(r, "Reps")),
                number(set_seconds.map_or("", |n| c.get(r, n))),
                number(distance.map_or("", |n| c.get(r, n))),
            ) else {
                out.problem(line, "a number that doesn't read");
                continue;
            };
            let length = duration.map_or(0, |d| seconds_of(c.get(r, d)));
            let end = if length > 0 { start + length } else { 0 };
            let workout = out.workout(start, end, c.get(r, workout_col));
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

/// The offset in a Strong `Timezone`, `America/Los_Angeles (-07:00)
/// [device]`: seconds east of UTC.
pub(in crate::import) fn zone_offset(text: &str) -> Option<i64> {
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
