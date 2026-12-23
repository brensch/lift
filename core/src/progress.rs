use crate::collections::FastMap;
use crate::history::WorkoutRecord;
use crate::pb::{
    BodyWeightReading, CompletedSet, ExerciseProgress, ExerciseProgressPoint, ExerciseSummary,
    ProposedSet, Workout, WorkoutSummary,
};
use crate::program::Program;
use std::collections::BTreeMap;

/// Roll a finished (or in-progress) workout up into the render-ready summary the
/// client displays. Volume and per-exercise stats cover **working sets only**;
/// lifting, resting and yapping time cover every done set (you rest after
/// warmups too).
pub fn compute_workout_summary(
    workout: &Workout,
    proposed_sets: &[ProposedSet],
    completed_sets: &[CompletedSet],
) -> WorkoutSummary {
    let proposed_by_id: FastMap<&str, &ProposedSet> =
        proposed_sets.iter().map(|p| (p.id.as_str(), p)).collect();

    // Chronological done sets, so rest can be capped at when the next set was
    // done.
    let mut ordered: Vec<&CompletedSet> = completed_sets
        .iter()
        .filter(|c| c.ended_at_ms != 0)
        .collect();
    ordered.sort_by_key(|c| c.ended_at_ms);

    let mut resting_ms: i64 = 0;
    let mut yapping_ms: i64 = 0;
    let mut lifting_ms: i64 = 0;
    let mut total_volume: f32 = 0.0;
    let mut ex_index: FastMap<String, usize> = FastMap::default();
    let mut exercises: Vec<ExerciseSummary> = Vec::new();

    for i in 0..ordered.len() {
        let c = ordered[i];
        let proposed = match proposed_by_id.get(c.proposed_set_id.as_str()) {
            Some(p) => *p,
            None => continue,
        };

        // When the next set began: its Start, or its Done if it was never
        // started. Rest and yapping both stop there, and at workout end.
        let cap = |t: i64| {
            if workout.ended_at_ms != 0 {
                t.min(workout.ended_at_ms)
            } else {
                t
            }
        };
        let next_start = ordered.get(i + 1).map(|next| {
            cap(if next.started_at_ms > 0 {
                next.started_at_ms
            } else {
                next.ended_at_ms
            })
        });

        // Lifting — Start to Done, for a set that was started.
        if c.started_at_ms > 0 && c.ended_at_ms > c.started_at_ms {
            lifting_ms += c.ended_at_ms - c.started_at_ms;
        }

        // Resting — Done to the rest's end, cut short by the next set.
        let rest_end = cap(next_start.map_or(c.rest_until_ms, |n| n.min(c.rest_until_ms)));
        if rest_end > c.ended_at_ms {
            resting_ms = resting_ms.saturating_add(rest_end.saturating_sub(c.ended_at_ms));
        }

        // Yapping — once the rest has run out, until the next set began.
        // The last set has none.
        if let Some(next_start) = next_start {
            let yap_start = c.rest_until_ms.max(c.ended_at_ms);
            if next_start > yap_start {
                yapping_ms += next_start - yap_start;
            }
        }

        // Volume + per-exercise rollup — working sets only (a calibration
        // rung is a warmup here).
        if !proposed.is_working() {
            continue;
        }
        let counted = !proposed.off_measure;
        let set_volume = if counted {
            c.actual_reps as f32 * c.actual_weight
        } else {
            0.0
        };
        if set_volume.is_finite() {
            total_volume += set_volume;
        }
        let idx = *ex_index
            .entry(proposed.exercise.clone())
            .or_insert_with(|| {
                exercises.push(ExerciseSummary {
                    exercise: proposed.exercise.clone(),
                    ..Default::default()
                });
                exercises.len() - 1
            });
        let e = &mut exercises[idx];
        e.total_sets += 1;
        if counted {
            e.total_reps += c.actual_reps;
        }
        if set_volume.is_finite() {
            e.total_volume += set_volume;
        }
        if counted && c.actual_weight > e.heaviest_set_weight {
            e.heaviest_set_weight = c.actual_weight;
        }
    }

    let duration_ms = if workout.ended_at_ms != 0 && workout.started_at_ms != 0 {
        workout.ended_at_ms.saturating_sub(workout.started_at_ms)
    } else {
        0
    };

    exercises.sort_by(|a, b| {
        b.total_volume
            .partial_cmp(&a.total_volume)
            .unwrap_or(std::cmp::Ordering::Equal)
    });

    WorkoutSummary {
        total_volume,
        duration_ms,
        resting_ms,
        yapping_ms,
        lifting_ms,
        exercises,
        // Needs the person's weight: filled in where the account is.
        kcal: 0.0,
    }
}

/// Traditional strength training's MET, from the 2011 Compendium of
/// Physical Activities (Ainsworth et al., Med Sci Sports Exerc
/// 43(8):1575-81): the app's Calorie maths page explains it.
pub const STRENGTH_TRAINING_MET: f64 = 3.5;
/// Calories a minute with no body weight known: midway in what studies of
/// strength training find.
pub const FALLBACK_KCAL_PER_MINUTE: f64 = 5.0;

/// The calories `duration_ms` of strength training burned, estimated:
/// MET × 3.5 × kg × minutes ÷ 200, for the person's weight when it ended
/// (the latest reading by then; for a workout before any, the first one),
/// or a flat rate with no weight at all. `body_weights` oldest first.
pub fn workout_kcal(ended_at_ms: i64, duration_ms: i64, body_weights: &[BodyWeightReading]) -> f32 {
    if duration_ms <= 0 {
        return 0.0;
    }
    let minutes = duration_ms as f64 / 60_000.0;
    let kcal = match body_weight_kg(ended_at_ms, body_weights) {
        Some(kg) => STRENGTH_TRAINING_MET * 3.5 * kg * minutes / 200.0,
        None => FALLBACK_KCAL_PER_MINUTE * minutes,
    };
    kcal.round() as f32
}

/// What the person weighed at `at_ms` (0 for now): the latest reading by
/// then, or before any, the first one. `body_weights` oldest first.
pub fn body_weight_kg(at_ms: i64, body_weights: &[BodyWeightReading]) -> Option<f64> {
    body_weights
        .iter()
        .rev()
        .find(|r| at_ms <= 0 || r.measured_at_ms <= at_ms)
        .or_else(|| body_weights.first())
        .map(|r| f64::from(r.weight_kg))
        .filter(|kg| *kg > 0.0)
}

/// The summary's lifts named as `program` calls them (a lift it doesn't
/// know keeps its key).
pub fn name_lifts(summary: &mut WorkoutSummary, program: &Program) {
    for lift in &mut summary.exercises {
        lift.name = program
            .exercise(&lift.exercise)
            .map_or_else(|| lift.exercise.clone(), |e| e.name.clone());
    }
}

/// Per-exercise progress series built from every finished workout's working
/// sets. Points are oldest-first per exercise; exercises are ordered
/// most-improved first (by top-weight gain). One point per workout the exercise
/// appears in. A bodyweight lift is marked so by its load style, not by the
/// weight lifted: its estimated maxes are rep maxes even with added weight.
pub fn compute_exercise_progress(
    workouts: &[&WorkoutRecord],
    program: &Program,
) -> Vec<ExerciseProgress> {
    struct Acc {
        top_weight: f32,
        top_reps: i32,
        volume: f32,
        sets: i32,
    }

    let mut index: FastMap<String, usize> = FastMap::default();
    let mut series: Vec<ExerciseProgress> = Vec::new();

    let mut ordered: Vec<&WorkoutRecord> = workouts.to_vec();
    ordered.sort_by_key(|r| r.workout.started_at_ms);

    for record in ordered {
        let (workout, proposed, completed) = (
            &record.workout,
            &record.proposed_sets,
            &record.completed_sets,
        );
        let proposed_by_id: FastMap<&str, &ProposedSet> =
            proposed.iter().map(|p| (p.id.as_str(), p)).collect();

        let mut per_ex: BTreeMap<&str, Acc> = BTreeMap::new();
        for c in completed {
            if c.ended_at_ms == 0 {
                continue;
            }
            let p = match proposed_by_id.get(c.proposed_set_id.as_str()) {
                Some(p) => *p,
                None => continue,
            };
            if !p.is_working() {
                continue;
            }
            let a = per_ex.entry(p.exercise.as_str()).or_insert(Acc {
                top_weight: 0.0,
                top_reps: 0,
                volume: 0.0,
                sets: 0,
            });
            a.sets += 1;
            if p.off_measure {
                continue;
            }
            a.volume += c.actual_reps as f32 * c.actual_weight;
            if c.actual_weight > a.top_weight {
                a.top_weight = c.actual_weight;
                a.top_reps = c.actual_reps;
            }
        }

        for (ex, a) in per_ex {
            let idx = *index.entry(ex.to_string()).or_insert_with(|| {
                series.push(ExerciseProgress {
                    exercise: ex.to_string(),
                    points: Vec::new(),
                    bodyweight: program.is_bodyweight(ex),
                    name: program
                        .exercise(ex)
                        .map_or_else(|| ex.to_string(), |e| e.name.clone()),
                });
                series.len() - 1
            });
            series[idx].points.push(ExerciseProgressPoint {
                date_ms: workout.started_at_ms,
                workout_id: workout.id.clone(),
                top_weight: a.top_weight,
                top_reps: a.top_reps,
                volume: a.volume,
                sets: a.sets,
                estimated_max: 0.0,
            });
        }
    }

    series.sort_by(|a, b| {
        let gain = |s: &ExerciseProgress| match (s.points.first(), s.points.last()) {
            (Some(f), Some(l)) => l.top_weight - f.top_weight,
            _ => 0.0,
        };
        gain(b)
            .partial_cmp(&gain(a))
            .unwrap_or(std::cmp::Ordering::Equal)
    });

    series
}

/// An exercise's undone warmup once it was skipped ("skip all warmups") or
/// one of the exercise's working sets (or rungs) is done: behind you. It
/// stays in the plan and can still be done; nothing waits on it.
pub fn is_passed_warmup(
    set: &ProposedSet,
    proposed_sets: &[ProposedSet],
    completed_sets: &[CompletedSet],
) -> bool {
    set.warmup
        && !is_done(&set.id, completed_sets)
        && (set.skipped
            || proposed_sets
                .iter()
                .any(|p| p.exercise == set.exercise && !p.warmup && is_done(&p.id, completed_sets)))
}

/// A proposed set with a finished completion.
pub fn is_done(proposed_set_id: &str, completed_sets: &[CompletedSet]) -> bool {
    completed_sets
        .iter()
        .any(|c| c.proposed_set_id == proposed_set_id && c.ended_at_ms > 0)
}

/// A calibration set of an exercise never done before, not being lifted:
/// none of the exercise's calibration sets is done yet. Started ("test
/// me", or the watch), it is a set like any other.
pub fn is_first_time(set: &ProposedSet, workout: &WorkoutRecord) -> bool {
    set.calibration
        && workout.workout.lifting_set_id != set.id
        && !workout.proposed_sets.iter().any(|p| {
            p.exercise == set.exercise && p.calibration && is_done(&p.id, &workout.completed_sets)
        })
}

/// The set up next — the one source of truth for `next_up_set` and the
/// snapshot's `display_set` (multiplayer peers read it too): the first open
/// set in plan order: the order is the person's (they drag exercises into it), so
/// whatever is on top is what's next. Passed warmups are not open; with
/// nothing open the workout is done.
pub fn compute_next_up_set(
    proposed_sets: &[ProposedSet],
    completed_sets: &[CompletedSet],
) -> Option<ProposedSet> {
    proposed_sets
        .iter()
        .find(|p| {
            !is_done(&p.id, completed_sets) && !is_passed_warmup(p, proposed_sets, completed_sets)
        })
        .cloned()
}

#[cfg(test)]
mod summary_tests {
    use super::*;

    fn proposed(id: &str, ex: &str, warmup: bool) -> ProposedSet {
        ProposedSet {
            id: id.to_string(),
            exercise: ex.to_string(),
            warmup,
            ..Default::default()
        }
    }
    fn completed(
        pid: &str,
        reps: i32,
        weight: f32,
        ended: i64,
        rest_until_ms: i64,
    ) -> CompletedSet {
        CompletedSet {
            proposed_set_id: pid.to_string(),
            actual_reps: reps,
            actual_weight: weight,
            ended_at_ms: ended,
            rest_until_ms,
            ..Default::default()
        }
    }

    #[test]
    fn summary_excludes_warmups_from_volume_but_counts_their_time() {
        // Real timestamps (never 0 in practice). Base at t=1000.
        let workout = Workout {
            started_at_ms: 1000,
            ended_at_ms: 1300,
            ..Default::default()
        };
        let proposed_sets = vec![
            proposed("w", "squat", true),  // warmup: 45x5
            proposed("a", "squat", false), // work: 100x5
            proposed("b", "squat", false), // work: 100x5
        ];
        // warmup done at 1030 (rest to 1060); work done at 1090 (rest to 1150,
        // but the next set is done at 1130 so the rest is cut short); work done
        // at 1130 (rest to 1190).
        let completed_sets = vec![
            completed("w", 5, 45.0, 1030, 1060),
            completed("a", 5, 100.0, 1090, 1150),
            completed("b", 5, 100.0, 1130, 1190),
        ];
        let s = compute_workout_summary(&workout, &proposed_sets, &completed_sets);

        // Volume: working sets only -> 2 * (5*100) = 1000. Warmup excluded.
        assert_eq!(s.total_volume, 1000.0);
        // One exercise, 2 working sets, 10 reps.
        assert_eq!(s.exercises.len(), 1);
        assert_eq!(s.exercises[0].total_sets, 2);
        assert_eq!(s.exercises[0].total_reps, 10);
        assert_eq!(s.exercises[0].heaviest_set_weight, 100.0);
        // Rest counts every set, warmup included: warmup 1030..1060 = 30; set a
        // 1090..1150 but set b was done at 1130, so 40; set b 1130..1190 = 60.
        // Total 130.
        assert_eq!(s.resting_ms, 130);
        // Yapping is what's left between sets once the rest has run out: the
        // warmup's rest ended at 1060 and set a was done at 1090, so 30; set
        // a was done before its rest ended; set b is the last set. Total 30.
        assert_eq!(s.yapping_ms, 30);
        assert_eq!(s.duration_ms, 300);
    }

    #[test]
    fn started_sets_split_into_lifting_resting_and_yapping() {
        // a: started 1000, done 1030, rest to 1090. b: started 1100, done
        // 1130, rest to 1190.
        let workout = Workout {
            started_at_ms: 1000,
            ended_at_ms: 1300,
            ..Default::default()
        };
        let proposed_sets = vec![proposed("a", "squat", false), proposed("b", "squat", false)];
        let completed_sets = vec![
            CompletedSet {
                started_at_ms: 1000,
                ..completed("a", 5, 100.0, 1030, 1090)
            },
            CompletedSet {
                started_at_ms: 1100,
                ..completed("b", 5, 100.0, 1130, 1190)
            },
        ];
        let s = compute_workout_summary(&workout, &proposed_sets, &completed_sets);
        // Lifting: Start to Done, 30 + 30.
        assert_eq!(s.lifting_ms, 60);
        // Resting: a 1030..1090, b 1130..1190.
        assert_eq!(s.resting_ms, 120);
        // Yapping: a's rest ended at 1090 and b was *started* at 1100.
        assert_eq!(s.yapping_ms, 10);
    }

    /// A workout whose only set is a ramp rung: no volume and no working
    /// sets (the rung is a warmup to them), but its lift and its rest are
    /// time spent, the same bands the heart chart draws.
    #[test]
    fn a_ramp_set_alone_counts_its_lifting_and_rest() {
        let workout = Workout {
            started_at_ms: 1_000,
            ended_at_ms: 169_000,
            ..Default::default()
        };
        let proposed_sets = vec![ProposedSet {
            calibration: true,
            ..proposed("r", "barbell_curl", false)
        }];
        // From 1 s: lifted 111 s .. 114 s, rest to 211 s, cut at the end, 169 s.
        let completed_sets = vec![CompletedSet {
            started_at_ms: 111_000,
            ..completed("r", 4, 45.0, 114_000, 211_000)
        }];
        let s = compute_workout_summary(&workout, &proposed_sets, &completed_sets);
        assert_eq!(s.total_volume, 0.0);
        assert!(s.exercises.is_empty());
        assert_eq!(s.lifting_ms, 3_000);
        assert_eq!(s.resting_ms, 55_000);
        assert_eq!(s.yapping_ms, 0);
        assert_eq!(s.duration_ms, 168_000);
    }

    /// The same with a working set: its time counts just the same.
    #[test]
    fn a_working_set_alone_counts_its_lifting_and_rest() {
        let workout = Workout {
            started_at_ms: 1_000,
            ended_at_ms: 169_000,
            ..Default::default()
        };
        let proposed_sets = vec![proposed("a", "barbell_curl", false)];
        let completed_sets = vec![CompletedSet {
            started_at_ms: 111_000,
            ..completed("a", 8, 45.0, 114_000, 211_000)
        }];
        let s = compute_workout_summary(&workout, &proposed_sets, &completed_sets);
        assert_eq!(s.total_volume, 360.0);
        assert_eq!(s.exercises[0].total_sets, 1);
        assert_eq!(s.lifting_ms, 3_000);
        assert_eq!(s.resting_ms, 55_000);
    }

    #[test]
    fn yapping_stops_at_workout_end() {
        // Rest ends at 1060; the next set's done time (1500) is after the
        // workout ended (1200), so yapping is 1060..1200 = 140.
        let workout = Workout {
            started_at_ms: 1000,
            ended_at_ms: 1200,
            ..Default::default()
        };
        let proposed_sets = vec![proposed("a", "squat", false), proposed("b", "squat", false)];
        let completed_sets = vec![
            completed("a", 5, 100.0, 1030, 1060),
            completed("b", 5, 100.0, 1500, 1560),
        ];
        let s = compute_workout_summary(&workout, &proposed_sets, &completed_sets);
        assert_eq!(s.yapping_ms, 140);
    }

    #[test]
    fn empty_workout_summary_is_zeroed() {
        let s = compute_workout_summary(&Workout::default(), &[], &[]);
        assert_eq!(s.total_volume, 0.0);
        assert!(s.exercises.is_empty());
        assert_eq!(s.resting_ms, 0);
        assert_eq!(s.duration_ms, 0);
    }

    #[test]
    fn rest_is_capped_at_workout_end() {
        // The final set's rest runs past ended_at_ms: only the part inside the
        // workout counts.
        let workout = Workout {
            started_at_ms: 1000,
            ended_at_ms: 1200,
            ..Default::default()
        };
        let proposed_sets = vec![proposed("a", "squat", false)];
        let completed_sets = vec![completed("a", 5, 100.0, 1180, 1300)];
        let s = compute_workout_summary(&workout, &proposed_sets, &completed_sets);
        assert_eq!(s.resting_ms, 20);
    }

    fn record(id: &str, start: i64, sets: &[(ProposedSet, CompletedSet)]) -> WorkoutRecord {
        let (proposed_sets, completed_sets) = sets.iter().cloned().unzip();
        WorkoutRecord::new(
            Workout {
                id: id.to_string(),
                started_at_ms: start,
                ended_at_ms: start + 600,
                ..Default::default()
            },
            proposed_sets,
            completed_sets,
        )
    }

    fn set(id: &str, ex: &str, reps: i32, weight: f32) -> (ProposedSet, CompletedSet) {
        (proposed(id, ex, false), completed(id, reps, weight, 1, 0))
    }

    /// Points run oldest first whatever order the workouts come in, the
    /// lift that gained most comes first, and the top weight is the
    /// heaviest working set's (its reps the top reps): a warmup or a rung
    /// heavier than the working sets is not.
    #[test]
    fn progress_is_oldest_first_and_most_improved_first() {
        let (squat, bench) = ("squat", "bench_press");
        let mut rung = set("rung", squat, 1, 300.0);
        rung.0.calibration = true;
        let mut warmup = set("warm", squat, 1, 250.0);
        warmup.0.warmup = true;
        let newer = record(
            "new",
            2_000,
            &[
                warmup,
                rung,
                set("s1", squat, 5, 200.0),
                set("s2", squat, 3, 200.0),
                set("s3", squat, 8, 180.0),
                set("b1", bench, 5, 105.0),
            ],
        );
        let older = record(
            "old",
            1_000,
            &[set("s0", squat, 5, 150.0), set("b0", bench, 5, 100.0)],
        );
        let series = compute_exercise_progress(&[&newer, &older], &Program::builtin());
        assert_eq!(
            series
                .iter()
                .map(|s| s.exercise.as_str())
                .collect::<Vec<_>>(),
            [squat, bench],
            "squat gained 50, bench 5"
        );
        let points = &series[0].points;
        assert_eq!(
            points
                .iter()
                .map(|p| p.workout_id.as_str())
                .collect::<Vec<_>>(),
            ["old", "new"]
        );
        let last = &points[1];
        assert_eq!((last.top_weight, last.top_reps), (200.0, 5));
        assert_eq!(last.sets, 3, "working sets only");
        assert_eq!(last.volume, 5.0 * 200.0 + 3.0 * 200.0 + 8.0 * 180.0);
    }
}

#[cfg(test)]
mod kcal_tests {
    use super::*;

    fn weighed(kg: f32, at_ms: i64) -> BodyWeightReading {
        BodyWeightReading {
            weight_kg: kg,
            measured_at_ms: at_ms,
            from_health: false,
        }
    }

    const HOUR: i64 = 3_600_000;

    /// 3.5 MET × 3.5 × 80 kg × 60 min ÷ 200 = 294 kcal; with no weight,
    /// 5 a minute.
    #[test]
    fn an_hour_by_the_met_formula() {
        assert_eq!(workout_kcal(10 * HOUR, HOUR, &[weighed(80.0, 0)]), 294.0);
        assert_eq!(workout_kcal(10 * HOUR, HOUR, &[]), 300.0);
        assert_eq!(workout_kcal(10 * HOUR, 0, &[weighed(80.0, 0)]), 0.0);
    }

    /// The weight then: the latest reading by its end, or for a workout
    /// before any reading, the first.
    #[test]
    fn the_weight_when_it_ended() {
        let weights = [weighed(100.0, 5 * HOUR), weighed(80.0, 20 * HOUR)];
        assert_eq!(workout_kcal(10 * HOUR, HOUR, &weights), 368.0);
        assert_eq!(workout_kcal(30 * HOUR, HOUR, &weights), 294.0);
        assert_eq!(workout_kcal(HOUR, HOUR, &weights), 368.0);
    }
}
