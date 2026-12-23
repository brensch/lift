//! A finished workout as other training apps take one: an activity with a
//! title, its times, calories, heart rate and a description of every lift,
//! and the same as a TCX file (Garmin Connect, Strava's upload, Runalyze
//! and the rest import TCX). The phone shares the file from a finished
//! workout's Share page.

use crate::collections::FastMap;
use crate::pb::{GetWorkoutResponse, WorkoutHeartRatePoint};
use crate::weight_units::AppWeightUnit;

/// A finished workout, for another app.
#[derive(Clone, Debug, PartialEq)]
pub struct Activity {
    pub workout_id: String,
    pub name: String,
    pub started_at_ms: i64,
    pub ended_at_ms: i64,
    pub kcal: f32,
    /// One line a lift, then the totals.
    pub description: String,
    /// In order, unix ms.
    pub heart_rate: Vec<WorkoutHeartRatePoint>,
}

impl Activity {
    /// From a finished workout as the app shows it (its summary's lifts
    /// named), in the person's unit.
    pub fn from_response(
        response: &GetWorkoutResponse,
        heart_rate: &[WorkoutHeartRatePoint],
        unit: AppWeightUnit,
    ) -> Option<Self> {
        let workout = response.workout.as_ref()?;
        if workout.ended_at_ms <= 0 {
            return None;
        }
        let summary = response.summary.clone().unwrap_or_default();
        let working: FastMap<&str, &crate::pb::ProposedSet> = response
            .proposed_sets
            .iter()
            .filter(|p| !p.warmup && !p.calibration && !p.cancelled)
            .map(|p| (p.id.as_str(), p))
            .collect();
        // Each lift's done working sets, in the order they were done; one
        // that counts something else than the lift does has no reps to say.
        let mut lifts: Vec<(String, Vec<(f32, i32)>)> = Vec::new();
        let mut done: Vec<&crate::pb::CompletedSet> = response
            .completed_sets
            .iter()
            .filter(|c| working.contains_key(c.proposed_set_id.as_str()))
            .collect();
        done.sort_by_key(|c| c.ended_at_ms);
        let set_count = done.len();
        for c in done {
            let planned = working[c.proposed_set_id.as_str()];
            if planned.off_measure {
                continue;
            }
            let exercise = &planned.exercise;
            let set = (unit.from_lb(c.actual_weight), c.actual_reps);
            match lifts.iter_mut().find(|(e, _)| e == exercise) {
                Some((_, sets)) => sets.push(set),
                None => lifts.push((exercise.clone(), vec![set])),
            }
        }
        let name_of = |exercise: &str| {
            summary
                .exercises
                .iter()
                .find(|e| e.exercise == exercise && !e.name.is_empty())
                .map_or_else(|| exercise.replace('_', " "), |e| e.name.clone())
        };
        let suffix = unit_suffix(unit);
        let mut lines: Vec<String> = lifts
            .iter()
            .map(|(exercise, sets)| format!("{}: {}", name_of(exercise), sets_line(sets, suffix)))
            .collect();
        let volume = unit.from_lb(summary.total_volume).round() as i64;
        let mut totals = Vec::new();
        if volume > 0 {
            totals.push(format!("{} {suffix} lifted", grouped(volume)));
        }
        totals.push(format!(
            "{set_count} {}",
            if set_count == 1 { "set" } else { "sets" }
        ));
        if !lines.is_empty() {
            lines.push(String::new());
        }
        lines.push(totals.join(" · "));
        lines.push("Logged with Schlift".to_string());
        let mut heart_rate: Vec<WorkoutHeartRatePoint> =
            heart_rate.iter().filter(|p| p.bpm > 0.0).cloned().collect();
        heart_rate.sort_by_key(|p| p.sampled_at_ms);
        Some(Self {
            workout_id: workout.id.clone(),
            name: if workout.name.trim().is_empty() {
                "Strength training".to_string()
            } else {
                workout.name.trim().to_string()
            },
            started_at_ms: workout.started_at_ms,
            ended_at_ms: workout.ended_at_ms,
            kcal: summary.kcal,
            description: lines.join("\n"),
            heart_rate,
        })
    }

    pub fn duration_s(&self) -> i64 {
        ((self.ended_at_ms - self.started_at_ms) / 1000).max(0)
    }

    /// A file name for it: `schlift-2026-12-07-strong-lifts-b.tcx`.
    pub fn file_name(&self) -> String {
        let slug: String = self
            .name
            .to_lowercase()
            .chars()
            .map(|c| if c.is_ascii_alphanumeric() { c } else { '-' })
            .collect::<String>()
            .split('-')
            .filter(|p| !p.is_empty())
            .collect::<Vec<_>>()
            .join("-");
        let slug = if slug.is_empty() {
            "workout".to_string()
        } else {
            slug
        };
        format!("schlift-{}-{slug}.tcx", &iso_time(self.started_at_ms)[..10])
    }

    /// As a TCX file: one lap the length of the workout, its calories, its
    /// heart rate as the track, and the description as its notes.
    pub fn tcx(&self) -> String {
        let start = iso_time(self.started_at_ms);
        let mut out = String::new();
        out.push_str("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n");
        out.push_str(
            "<TrainingCenterDatabase xmlns=\"http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2\">\n",
        );
        out.push_str("  <Activities>\n    <Activity Sport=\"Other\">\n");
        out.push_str(&format!("      <Id>{start}</Id>\n"));
        out.push_str(&format!("      <Lap StartTime=\"{start}\">\n"));
        out.push_str(&format!(
            "        <TotalTimeSeconds>{}</TotalTimeSeconds>\n",
            self.duration_s()
        ));
        out.push_str("        <DistanceMeters>0</DistanceMeters>\n");
        out.push_str(&format!(
            "        <Calories>{}</Calories>\n",
            self.kcal.max(0.0).round() as i64
        ));
        let bpm: Vec<f32> = self.heart_rate.iter().map(|p| p.bpm).collect();
        if !bpm.is_empty() {
            let avg = bpm.iter().sum::<f32>() / bpm.len() as f32;
            let max = bpm.iter().copied().fold(0.0, f32::max);
            out.push_str(&format!(
                "        <AverageHeartRateBpm><Value>{}</Value></AverageHeartRateBpm>\n",
                avg.round() as i64
            ));
            out.push_str(&format!(
                "        <MaximumHeartRateBpm><Value>{}</Value></MaximumHeartRateBpm>\n",
                max.round() as i64
            ));
        }
        out.push_str("        <Intensity>Active</Intensity>\n");
        out.push_str("        <TriggerMethod>Manual</TriggerMethod>\n");
        out.push_str("        <Track>\n");
        // The start and the end, so the activity is as long as the workout
        // even with no heart rate.
        let mut points: Vec<(i64, Option<f32>)> = vec![(self.started_at_ms, None)];
        points.extend(
            self.heart_rate
                .iter()
                .filter(|p| {
                    p.sampled_at_ms > self.started_at_ms && p.sampled_at_ms < self.ended_at_ms
                })
                .map(|p| (p.sampled_at_ms, Some(p.bpm))),
        );
        points.push((self.ended_at_ms, None));
        for (at, bpm) in points {
            out.push_str("          <Trackpoint>\n");
            out.push_str(&format!("            <Time>{}</Time>\n", iso_time(at)));
            if let Some(bpm) = bpm {
                out.push_str(&format!(
                    "            <HeartRateBpm><Value>{}</Value></HeartRateBpm>\n",
                    bpm.round() as i64
                ));
            }
            out.push_str("          </Trackpoint>\n");
        }
        out.push_str("        </Track>\n      </Lap>\n");
        out.push_str(&format!(
            "      <Notes>{}</Notes>\n",
            escape(&format!("{}\n{}", self.name, self.description))
        ));
        out.push_str("    </Activity>\n  </Activities>\n</TrainingCenterDatabase>\n");
        out
    }
}

fn unit_suffix(unit: AppWeightUnit) -> &'static str {
    match unit {
        AppWeightUnit::Lb => "lb",
        AppWeightUnit::Kg => "kg",
    }
}

/// A weight as people write it: whole when it is, else to a decimal.
fn weight(w: f32) -> String {
    let tenths = (w * 10.0).round() as i64;
    if tenths % 10 == 0 {
        format!("{}", tenths / 10)
    } else {
        format!("{}.{}", tenths / 10, (tenths % 10).abs())
    }
}

/// A lift's sets: "5×5 @ 185 lb" when they're all alike, else each one
/// ("185×5, 195×5, 205×3 lb"); with no weight, just reps ("3×10").
fn sets_line(sets: &[(f32, i32)], suffix: &str) -> String {
    let (w0, r0) = sets[0];
    let alike = sets.iter().all(|&(w, r)| (w - w0).abs() < 0.05 && r == r0);
    let weighted = sets.iter().any(|&(w, _)| w > 0.0);
    match (alike, weighted) {
        (true, true) => format!("{}×{r0} @ {} {suffix}", sets.len(), weight(w0)),
        (true, false) => format!("{}×{r0}", sets.len()),
        (false, true) => format!(
            "{} {suffix}",
            sets.iter()
                .map(|&(w, r)| format!("{}×{r}", weight(w)))
                .collect::<Vec<_>>()
                .join(", ")
        ),
        (false, false) => sets
            .iter()
            .map(|&(_, r)| r.to_string())
            .collect::<Vec<_>>()
            .join(", "),
    }
}

/// 7350 → "7,350".
fn grouped(n: i64) -> String {
    let s = n.abs().to_string();
    let mut out = String::new();
    for (i, c) in s.chars().enumerate() {
        if i > 0 && (s.len() - i).is_multiple_of(3) {
            out.push(',');
        }
        out.push(c);
    }
    if n < 0 {
        format!("-{out}")
    } else {
        out
    }
}

fn escape(s: &str) -> String {
    s.replace('&', "&amp;")
        .replace('<', "&lt;")
        .replace('>', "&gt;")
        .replace('"', "&quot;")
}

/// Unix ms as UTC ISO 8601, to the second: "2026-12-07T18:41:00Z".
pub fn iso_time(ms: i64) -> String {
    let secs = ms.div_euclid(1000);
    let days = secs.div_euclid(86_400);
    let rem = secs.rem_euclid(86_400);
    // Days since 1970-01-01 to a civil date (Howard Hinnant's algorithm).
    let z = days + 719_468;
    let era = z.div_euclid(146_097);
    let doe = z.rem_euclid(146_097);
    let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = if mp < 10 { mp + 3 } else { mp - 9 };
    let y = yoe + era * 400 + i64::from(m <= 2);
    format!(
        "{y:04}-{m:02}-{d:02}T{:02}:{:02}:{:02}Z",
        rem / 3600,
        rem % 3600 / 60,
        rem % 60
    )
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::pb::{CompletedSet, ExerciseSummary, ProposedSet, Workout, WorkoutSummary};

    fn proposed(id: &str, exercise: &str, warmup: bool) -> ProposedSet {
        ProposedSet {
            id: id.into(),
            exercise: exercise.into(),
            warmup,
            ..Default::default()
        }
    }

    fn done(id: &str, weight: f32, reps: i32, at: i64) -> CompletedSet {
        CompletedSet {
            proposed_set_id: id.into(),
            actual_weight: weight,
            actual_reps: reps,
            ended_at_ms: at,
            ..Default::default()
        }
    }

    fn response() -> GetWorkoutResponse {
        GetWorkoutResponse {
            workout: Some(Workout {
                id: "w1".into(),
                name: "StrongLifts B".into(),
                started_at_ms: 1_796_680_000_000,
                ended_at_ms: 1_796_682_880_000,
                ..Default::default()
            }),
            proposed_sets: vec![
                proposed("wu", "squat", true),
                proposed("s1", "squat", false),
                proposed("s2", "squat", false),
                proposed("d1", "deadlift", false),
                proposed("d2", "deadlift", false),
                proposed("p1", "pull_up", false),
            ],
            completed_sets: vec![
                done("wu", 45.0, 5, 1),
                done("s1", 185.0, 5, 2),
                done("s2", 185.0, 5, 3),
                done("d1", 225.0, 5, 4),
                done("d2", 245.0, 3, 5),
                done("p1", 0.0, 8, 6),
            ],
            summary: Some(WorkoutSummary {
                total_volume: 4535.0,
                kcal: 312.4,
                exercises: vec![ExerciseSummary {
                    exercise: "squat".into(),
                    name: "Squat".into(),
                    ..Default::default()
                }],
                ..Default::default()
            }),
            ..Default::default()
        }
    }

    #[test]
    fn each_lift_is_a_line_of_its_working_sets() {
        let a = Activity::from_response(&response(), &[], AppWeightUnit::Lb).unwrap();
        assert_eq!(
            a.description,
            "Squat: 2×5 @ 185 lb\n\
             deadlift: 225×5, 245×3 lb\n\
             pull up: 1×8\n\
             \n\
             4,535 lb lifted · 5 sets\n\
             Logged with Schlift"
        );
        assert_eq!(a.duration_s(), 2880);
    }

    #[test]
    fn kilograms_are_kilograms() {
        let a = Activity::from_response(&response(), &[], AppWeightUnit::Kg).unwrap();
        assert!(
            a.description.starts_with("Squat: 2×5 @ 83.9 kg"),
            "{}",
            a.description
        );
    }

    #[test]
    fn an_unfinished_workout_is_no_activity() {
        let mut r = response();
        r.workout.as_mut().unwrap().ended_at_ms = 0;
        assert!(Activity::from_response(&r, &[], AppWeightUnit::Lb).is_none());
    }

    #[test]
    fn the_file_holds_the_workout_and_its_heart_rate() {
        let hr = [
            WorkoutHeartRatePoint {
                sampled_at_ms: 1_796_680_060_000,
                bpm: 110.0,
            },
            WorkoutHeartRatePoint {
                sampled_at_ms: 1_796_680_120_000,
                bpm: 150.0,
            },
        ];
        let a = Activity::from_response(&response(), &hr, AppWeightUnit::Lb).unwrap();
        let tcx = a.tcx();
        assert!(tcx.contains("<Id>2026-12-07T21:46:40Z</Id>"), "{tcx}");
        assert!(tcx.contains("<TotalTimeSeconds>2880</TotalTimeSeconds>"));
        assert!(tcx.contains("<Calories>312</Calories>"));
        assert!(tcx.contains("<AverageHeartRateBpm><Value>130</Value>"));
        assert!(tcx.contains("<MaximumHeartRateBpm><Value>150</Value>"));
        assert_eq!(tcx.matches("<Trackpoint>").count(), 4);
        assert!(tcx.contains("<Notes>StrongLifts B\nSquat: 2×5 @ 185 lb"));
        assert_eq!(a.file_name(), "schlift-2026-12-07-stronglifts-b.tcx");
    }

    #[test]
    fn notes_are_escaped() {
        let mut r = response();
        r.workout.as_mut().unwrap().name = "Push & <pull>".into();
        let tcx = Activity::from_response(&r, &[], AppWeightUnit::Lb)
            .unwrap()
            .tcx();
        assert!(tcx.contains("<Notes>Push &amp; &lt;pull&gt;"));
    }

    #[test]
    fn times_are_utc() {
        assert_eq!(iso_time(0), "1970-01-01T00:00:00Z");
        assert_eq!(iso_time(951_782_400_000), "2000-02-29T00:00:00Z");
    }
}
