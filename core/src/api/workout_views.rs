//! Workouts as the app shows them: one, its records and notes, and the past.

use super::*;
use crate::gym_stats::{Known, Training};
use crate::pb::{GetAchievementsWonRequest, GetAchievementsWonResponse};
use crate::pb::{GetYearRequest, GetYearResponse};

impl<'a> View<'a> {
    /// A finished workout's lifts to save as a template: the ones with a
    /// done working set that the program still has, in workout order. None
    /// when it started from a template (a session that went its own way is
    /// not asked to change it), or one of the templates is these lifts.
    fn template_offer(&self, record: &WorkoutRecord) -> Option<TemplateOffer> {
        if record.workout.ended_at_ms == 0 || !record.workout.template_id.is_empty() {
            return None;
        }
        let done: FastSet<&str> = record
            .completed_sets
            .iter()
            .map(|c| c.proposed_set_id.as_str())
            .collect();
        let mut lifts: Vec<String> = Vec::new();
        for set in &record.proposed_sets {
            if done.contains(set.id.as_str())
                && !set.warmup
                && !set.cancelled
                && !lifts.contains(&set.exercise)
            {
                lifts.push(set.exercise.clone());
            }
        }
        let program = &self.account.program;
        let exercises = known_exercises(program, &lifts);
        let saved = program.workouts.iter().any(|w| {
            w.exercises.len() == exercises.len()
                && exercises.iter().all(|e| w.exercises.contains(e))
        });
        (!exercises.is_empty() && !saved).then_some(TemplateOffer { exercises })
    }

    pub(super) fn workout(&self, id: &str) -> Result<&'a WorkoutRecord, CoreError> {
        self.account
            .workout(id)
            .ok_or_else(|| CoreError::NotFound("Workout not found".into()))
    }

    /// A workout as the app shows it: visible sets, each lift's log and,
    /// once it is finished, the estimated max after it.
    pub fn workout_response(&self, id: &str) -> Result<GetWorkoutResponse, CoreError> {
        let record = self.workout(id)?;
        let mut response = get_workout_response_from_active(record, self.now_ms);
        response.past_notes = self.past_notes(record);
        response.template_offer = self.template_offer(record);

        // Cancelled rows mark a lift stopped early for the plan; the app
        // never shows them.
        response.proposed_sets.retain(|s| !s.cancelled);
        if record.workout.ended_at_ms == 0 {
            response.left = Some(self.workout_left(record));
            response.next_times = self.next_times(record);
            response.last_change = self.last_change(record);
        }
        if let Some(summary) = response.summary.as_mut() {
            summary.kcal = crate::progress::workout_kcal(
                record.workout.ended_at_ms,
                summary.duration_ms,
                &self.account.body_weights,
            );
        }
        // A lift's max moves only once its workout is finished, and only a
        // finished workout has set records.
        let mut maxes: FastMap<String, Vec<(&str, f32)>> = FastMap::default();
        if let Some(summary) = response
            .summary
            .as_mut()
            .filter(|_| record.workout.ended_at_ms > 0)
        {
            let planner = Planner::new(self.account, self.now_ms);
            for lift in &mut summary.exercises {
                let walk = planner.walk(&lift.exercise).points;
                lift.estimated_max_after = walk
                    .iter()
                    .find(|(workout_id, _)| *workout_id == record.workout.id)
                    .map_or(0.0, |(_, max)| *max);
                maxes.insert(lift.exercise.clone(), walk);
            }
            response.records = self.records(record, &maxes);
        }
        Ok(response)
    }

    /// Each lift of a workout under way with every set done, and what it
    /// would be given next time in the same workout if this one ended now. A
    /// lift done just today, in none of the programme's workouts, has none.
    fn next_times(&self, record: &WorkoutRecord) -> Vec<NextTime> {
        let mut lifts: Vec<String> = Vec::new();
        for set in &record.proposed_sets {
            if !lifts.contains(&set.exercise)
                && self.program().knows(&set.exercise)
                && lift_done(record, &set.exercise)
            {
                lifts.push(set.exercise.clone());
            }
        }
        let workouts = &self.program().workouts;
        if workouts.iter().any(|w| w.id == record.workout.template_id) {
            lifts.retain(|lift| workouts.iter().any(|w| w.exercises.contains(lift)));
        }
        if lifts.is_empty() {
            return Vec::new();
        }
        let template = Some(record.workout.template_id.as_str()).filter(|id| !id.is_empty());
        let mut ended = record.without_heart_rate();
        ended.workout.ended_at_ms = self.now_ms;
        Planner::after(self.account, &ended, self.now_ms)
            .workout(template, &lifts, &[])
            .into_iter()
            .map(|d| NextTime {
                asks: lift_asks(record, &d.exercise),
                answer: record.lift_answer(&d.exercise) as i32,
                exercise: d.exercise,
                weight: d.weight,
                reps: d.reps,
                sets: d.sets,
            })
            .collect()
    }

    /// What is left of a workout under way, under the costs its lifts were
    /// estimated with when it started (the program then, learned from the
    /// workouts before it), so a fresh one's is what it was planned to take.
    fn workout_left(&self, record: &WorkoutRecord) -> WorkoutLeft {
        let id = record.workout.id.as_str();
        let before: Vec<&WorkoutRecord> = self
            .account
            .workouts
            .iter()
            .map(|r| &**r)
            .filter(|r| r.workout.id != id)
            .collect();
        // The program as it was at the start: a later one may cost a set
        // or a rest differently.
        let began = record.workout.started_at_ms;
        let versions = &self.account.programs;
        let builtin = Program::builtin();
        let program = match versions.iter().rev().find(|v| v.at_ms <= began) {
            Some(version) => &version.program,
            // The first was set since: it began under the app's own.
            None if !versions.is_empty() => &builtin,
            None => &self.account.program,
        };
        let costs = crate::plan::Costs::learned(program, &before, began);
        let left = crate::plan::workout_left(&costs, record);
        WorkoutLeft {
            seconds: left.seconds.round() as i32,
            gap_seconds: left.gap_seconds.round() as i32,
            last_ended_at_ms: left.last_ended_at_ms,
            set_seconds: costs.set_seconds.round() as i32,
        }
    }

    /// The records [record] set, each against every finished workout that
    /// began before it: each lift's heaviest top set, estimated max (from
    /// [maxes], each lift's max after each session), reps at the top set's
    /// weight and volume, and the workout's own volume. A lift done for the
    /// first time, or a bodyweight lift, sets none. The biggest news first:
    /// by kind, then the heaviest lift.
    fn records(
        &self,
        record: &WorkoutRecord,
        maxes: &FastMap<String, Vec<(&str, f32)>>,
    ) -> Vec<PersonalRecord> {
        const EPS: f64 = 0.01;
        let id = record.workout.id.as_str();
        let began = record.workout.started_at_ms;
        let upto: Vec<&WorkoutRecord> = self
            .finished()
            .into_iter()
            .filter(|r| r.workout.id == id || r.workout.started_at_ms < began)
            .collect();
        let most = |xs: &mut dyn Iterator<Item = f64>| xs.fold(0.0_f64, f64::max);
        let mut out: Vec<(PersonalRecord, f64)> = Vec::new();
        let mut volumes: FastMap<&str, f64> = FastMap::default();
        let series = compute_exercise_progress(&upto, self.program());
        for s in &series {
            for p in &s.points {
                *volumes.entry(p.workout_id.as_str()).or_default() += f64::from(p.volume);
            }
            if s.bodyweight {
                continue;
            }
            let Some(at) = s.points.iter().position(|p| p.workout_id == id) else {
                continue;
            };
            let (before, now) = (&s.points[..at], &s.points[at]);
            if before.is_empty() {
                continue;
            }
            let top = f64::from(now.top_weight);
            let mut beat = |kind: RecordKind, value: f64, previous: f64| {
                if previous > 0.0 && value > previous + EPS {
                    out.push((
                        PersonalRecord {
                            kind: kind as i32,
                            exercise: s.exercise.clone(),
                            value,
                            previous,
                        },
                        top,
                    ));
                }
            };
            beat(
                RecordKind::Heaviest,
                top,
                most(&mut before.iter().map(|p| f64::from(p.top_weight))),
            );
            let walk = maxes.get(&s.exercise);
            let max_after = |workout: &str| {
                walk.and_then(|w| w.iter().find(|(w, _)| *w == workout))
                    .map_or(0.0, |(_, m)| f64::from(*m))
            };
            beat(
                RecordKind::EstimatedMax,
                max_after(id),
                most(&mut before.iter().map(|p| max_after(&p.workout_id))),
            );
            // Reps: against every session whose top set was as heavy or
            // heavier.
            let mut as_heavy = before
                .iter()
                .filter(|p| f64::from(p.top_weight) >= top - EPS)
                .map(|p| f64::from(p.top_reps))
                .peekable();
            if as_heavy.peek().is_some() {
                beat(
                    RecordKind::Reps,
                    f64::from(now.top_reps),
                    most(&mut as_heavy),
                );
            }
            beat(
                RecordKind::LiftVolume,
                f64::from(now.volume),
                most(&mut before.iter().map(|p| f64::from(p.volume))),
            );
        }
        if let Some(&volume) = volumes.get(id) {
            let previous = most(&mut volumes.iter().filter(|(w, _)| **w != id).map(|(_, v)| *v));
            if volumes.len() > 1 && previous > 0.0 && volume > previous + EPS {
                out.push((
                    PersonalRecord {
                        kind: RecordKind::WorkoutVolume as i32,
                        exercise: String::new(),
                        value: volume,
                        previous,
                    },
                    0.0,
                ));
            }
        }
        out.sort_by(|(a, at), (b, bt)| {
            a.kind
                .cmp(&b.kind)
                .then(bt.partial_cmp(at).unwrap_or(std::cmp::Ordering::Equal))
        });
        out.into_iter().map(|(r, _)| r).collect()
    }

    /// Notes a lift shows from earlier workouts.
    const PAST_NOTES_PER_LIFT: usize = 3;

    /// The last few notes about a set of each of [record]'s lifts, from the
    /// workouts before it, newest first.
    fn past_notes(&self, record: &WorkoutRecord) -> Vec<PastNote> {
        let mut lifts: Vec<&str> = Vec::new();
        for set in &record.proposed_sets {
            if !lifts.contains(&set.exercise.as_str()) {
                lifts.push(&set.exercise);
            }
        }
        let mut out: Vec<PastNote> = Vec::new();
        for note in self.set_notes(&lifts, Some(record)) {
            if out.iter().filter(|n| n.exercise == note.exercise).count()
                < Self::PAST_NOTES_PER_LIFT
            {
                out.push(note);
            }
        }
        out
    }

    /// Every note about a set of one of `lifts`, newest first: from the
    /// workouts that began before `before` (not it) when there is one, else
    /// from every workout, the one under way included.
    fn set_notes(&self, lifts: &[&str], before: Option<&WorkoutRecord>) -> Vec<PastNote> {
        let mut found: Vec<PastNote> = Vec::new();
        for earlier in self.account.workouts.iter().map(|w| w.as_ref()) {
            if before.is_some_and(|record| {
                earlier.workout.id == record.workout.id
                    || earlier.workout.started_at_ms > record.workout.started_at_ms
            }) {
                continue;
            }
            for note in earlier
                .workout
                .notes
                .iter()
                .filter(|n| !n.set_id.is_empty() && !n.draft)
            {
                let Some(set) = earlier.proposed_sets.iter().find(|s| s.id == note.set_id) else {
                    continue;
                };
                if !lifts.contains(&set.exercise.as_str()) {
                    continue;
                }
                let done = earlier
                    .completed_sets
                    .iter()
                    .find(|c| c.proposed_set_id == set.id);
                found.push(PastNote {
                    exercise: set.exercise.clone(),
                    text: note.text.clone(),
                    at_ms: note.at_ms,
                    workout_id: earlier.workout.id.clone(),
                    weight: done.map_or(set.target_weight, |c| c.actual_weight),
                    reps: done.map_or(set.target_reps, |c| c.actual_reps),
                });
            }
        }
        found.sort_by_key(|n| std::cmp::Reverse(n.at_ms));
        found
    }

    /// Every note written about a set of one lift, newest first: its page
    /// of notes.
    pub fn list_exercise_notes(
        &self,
        req: ListExerciseNotesRequest,
    ) -> Result<ListExerciseNotesResponse, CoreError> {
        Ok(ListExerciseNotesResponse {
            notes: self.set_notes(&[req.exercise.as_str()], None),
        })
    }

    pub fn get_workout(&self, req: GetWorkoutRequest) -> Result<GetWorkoutResponse, CoreError> {
        self.workout_response(&req.workout_id)
    }

    /// The workout as an adjust would leave it, without making it: nothing
    /// is recorded. For the edit sheet to show what its numbers lead to
    /// (the warmups a working weight gives) before Save.
    pub fn preview_adjust_exercise(
        &self,
        req: AdjustExerciseWeightRequest,
    ) -> Result<GetWorkoutResponse, CoreError> {
        let mut record = self.workout(&req.workout_id)?.without_heart_rate();
        let unit = record.unit;
        crate::workout::apply_adjust_exercise_weight(
            &mut record,
            &ExerciseAdjusted {
                workout_id: req.workout_id,
                exercise: req.exercise,
                working_weight: req.working_weight,
                target_reps: req.target_reps,
                sets: req.sets,
            },
            unit,
            &mut crate::ids::Ids::new("preview"),
            self.now_ms,
        )
        .map_err(CoreError::from)?;
        let mut response = get_workout_response_from_active(&record, self.now_ms);
        response.proposed_sets.retain(|s| !s.cancelled);
        Ok(response)
    }

    pub fn get_active_workout(&self) -> GetActiveWorkoutResponse {
        GetActiveWorkoutResponse {
            workout: self.account.active_workout().map(|r| r.workout.clone()),
        }
    }

    /// Finished workouts, newest first.
    pub fn finished(&self) -> Vec<&'a WorkoutRecord> {
        let mut out: Vec<&WorkoutRecord> = self
            .account
            .workouts
            .iter()
            .map(|r| &**r)
            .filter(|r| r.workout.ended_at_ms > 0)
            .collect();
        out.sort_by_key(|r| std::cmp::Reverse(r.workout.started_at_ms));
        out
    }

    pub fn list_workout_summaries(&self) -> ListWorkoutSummariesResponse {
        ListWorkoutSummariesResponse {
            workouts: self
                .finished()
                .into_iter()
                .map(|r| {
                    let mut summary =
                        compute_workout_summary(&r.workout, &r.proposed_sets, &r.completed_sets);
                    name_lifts(&mut summary, &r.program);
                    summary.kcal = crate::progress::workout_kcal(
                        r.workout.ended_at_ms,
                        summary.duration_ms,
                        &self.account.body_weights,
                    );
                    WorkoutWithSummary {
                        summary: Some(summary),
                        workout: Some(r.workout.clone()),
                    }
                })
                .collect(),
        }
    }

    pub fn get_exercise_progress(&self) -> GetExerciseProgressResponse {
        let finished = self.finished();
        GetExerciseProgressResponse {
            workout_count: finished.len() as i32,
            since_ms: finished
                .iter()
                .map(|r| r.workout.started_at_ms)
                .min()
                .unwrap_or(0),
            total_volume: finished
                .iter()
                .map(|r| {
                    compute_workout_summary(&r.workout, &r.proposed_sets, &r.completed_sets)
                        .total_volume
                })
                .sum(),
            exercises: self
                .with_estimated_max(compute_exercise_progress(&finished, self.program())),
        }
    }

    /// Each progress point gets the max the walk had after its session.
    fn with_estimated_max(&self, mut series: Vec<ExerciseProgress>) -> Vec<ExerciseProgress> {
        let planner = Planner::new(self.account, self.now_ms);
        for progress in &mut series {
            let maxes: FastMap<&str, f32> = planner
                .walk(&progress.exercise)
                .points
                .into_iter()
                .collect();
            for point in &mut progress.points {
                point.estimated_max = maxes.get(point.workout_id.as_str()).copied().unwrap_or(0.0);
            }
        }
        series
    }

    /// A finished workout as an activity for another training app, in the
    /// person's unit, with its heart rate.
    pub fn activity(&self, workout_id: &str) -> Result<crate::activity::Activity, CoreError> {
        let record = self.workout(workout_id)?;
        let mut response = self.workout_response(workout_id)?;
        if let Some(summary) = response.summary.as_mut() {
            crate::progress::name_lifts(summary, &record.program);
        }
        crate::activity::Activity::from_response(&response, &record.heart_rate, self.account.unit())
            .ok_or_else(|| CoreError::InvalidArgument("the workout isn't finished".into()))
    }

    /// What a workout earned, as far as this phone knows: not what takes
    /// others or a release, which the server says.
    pub fn get_achievements_won(
        &self,
        req: GetAchievementsWonRequest,
    ) -> Result<GetAchievementsWonResponse, CoreError> {
        let training = Training::new(self.account, self.now_ms, req.utc_offset_seconds);
        Ok(GetAchievementsWonResponse {
            achievements: training.won_in(&req.workout_id, &Known::default()),
        })
    }

    /// A stretch of the account's training, to look back on.
    pub fn get_year(&self, req: GetYearRequest) -> Result<GetYearResponse, CoreError> {
        let training = Training::new(self.account, self.now_ms, req.utc_offset_seconds);
        Ok(training.year(req.from_ms..req.to_ms))
    }

    pub fn get_workout_file(
        &self,
        req: GetWorkoutFileRequest,
    ) -> Result<GetWorkoutFileResponse, CoreError> {
        let activity = self.activity(&req.workout_id)?;
        Ok(GetWorkoutFileResponse {
            file_name: activity.file_name(),
            tcx: activity.tcx(),
            name: activity.name.clone(),
            description: activity.description.clone(),
        })
    }

    pub fn get_workout_heart_rate(
        &self,
        req: GetWorkoutHeartRateRequest,
    ) -> Result<GetWorkoutHeartRateResponse, CoreError> {
        let mut samples = self.workout(&req.workout_id)?.heart_rate.clone();
        samples.sort_by_key(|s| s.sampled_at_ms);
        Ok(GetWorkoutHeartRateResponse { samples })
    }
}
