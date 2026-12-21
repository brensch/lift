//! Home: what's due, the plans behind it, and the workouts to come.

use super::*;

/// How far ahead Home projects the workouts to come, in days, and at
/// most how many: Schedule's calendar shows them.
const UPCOMING_DAYS: i64 = 42;
const UPCOMING_MAX: usize = 60;

impl<'a> View<'a> {
    /// One lift's plan at now, on its own.
    pub fn exercise_plan(&self, exercise: &str) -> ExercisePlan {
        let planner = Planner::new(self.account, self.now_ms);
        let decision = planner
            .workout(None, &[exercise.to_string()], &[])
            .pop()
            .unwrap_or_default();
        planner.view(decision)
    }

    /// `exercises` planned at now as one workout (the template `template`,
    /// if it is one): what starting it would record.
    pub fn template_plan(&self, template: Option<&str>, exercises: &[String]) -> TemplatePlan {
        self.plan_template(
            &Planner::new(self.account, self.now_ms),
            template,
            exercises,
        )
    }

    fn plan_template(
        &self,
        planner: &Planner,
        template: Option<&str>,
        exercises: &[String],
    ) -> TemplatePlan {
        let lifts = known_exercises(planner.program(), exercises);
        let decisions = planner.starting(template, &lifts);
        TemplatePlan {
            template_id: String::new(),
            estimated_seconds: decisions.iter().map(|d| d.estimated_seconds).sum(),
            plans: decisions.into_iter().map(|d| planner.view(d)).collect(),
        }
    }

    pub fn get_template_plan(
        &self,
        req: GetTemplatePlanRequest,
    ) -> Result<GetTemplatePlanResponse, CoreError> {
        Ok(GetTemplatePlanResponse {
            plan: Some(self.template_plan(
                Some(req.template_id.as_str()).filter(|id| !id.is_empty()),
                &req.exercises,
            )),
        })
    }

    pub fn get_home(&self, req: GetHomeRequest) -> Result<GetHomeResponse, CoreError> {
        Ok(self.home_at(req.utc_offset_seconds))
    }

    /// Everything the home screen needs, in one response, with every lift
    /// planned at now.
    pub fn home(&self) -> GetHomeResponse {
        self.home_at(0)
    }

    /// [Self::home] for a phone `utc_offset` seconds east of UTC: the day of
    /// the week a schedule reads.
    pub fn home_at(&self, utc_offset: i32) -> GetHomeResponse {
        let program = self.program();
        let planner = Planner::new(self.account, self.now_ms);
        let plans = program
            .exercises
            .iter()
            .filter_map(|e| {
                planner
                    .workout(None, std::slice::from_ref(&e.key), &[])
                    .pop()
            })
            .map(|decision| planner.view(decision))
            .collect();
        let volume = muscle_volume(program, &self.account.workouts, self.now_ms);
        let muscle_recovery = per_muscle_recovery(program, &self.account.workouts);
        let recovery = muscle_recovery
            .iter()
            .map(|entry| MuscleRecoveryStatus {
                hours_remaining: entry.hours_remaining(self.now_ms),
                recovered: entry.is_recovered(self.now_ms),
                key: entry.muscle.clone(),
            })
            .collect();

        // Each workout's last start; a freestyle or imported one under ""
        // (no template has that id), so it counts as rest's last start.
        let mut last_started: FastMap<String, i64> = FastMap::default();
        for r in &self.account.workouts {
            let at = last_started
                .entry(r.workout.template_id.clone())
                .or_default();
            *at = (*at).max(r.workout.started_at_ms);
        }
        let suggestion = suggest_template(
            program,
            &volume,
            &muscle_recovery,
            self.now_ms,
            &last_started,
            utc_offset.into(),
        );
        // The next six weeks' workouts, as many as rest lets in: Home's
        // week and Schedule's calendar.
        let upcoming = crate::volume::upcoming(
            program,
            &self.account.workouts,
            &muscle_recovery,
            self.now_ms..self.now_ms + UPCOMING_DAYS * crate::plan::DAY_MS,
            &last_started,
            utc_offset.into(),
            UPCOMING_MAX,
        )
        .into_iter()
        .map(|(template_id, due_at_ms)| UpcomingWorkout {
            template_id,
            due_at_ms,
        })
        .collect();
        // The library entries the user does not have, for the check's
        // additions.
        let addable: Vec<LibraryTemplate> = crate::template_library::library()
            .iter()
            .filter(|e| !has_library_entry(program, &e.id))
            .cloned()
            .collect();
        let template_plans = program
            .workouts
            .iter()
            .map(|t| TemplatePlan {
                template_id: t.id.clone(),
                ..self.plan_template(&planner, Some(&t.id), &t.exercises)
            })
            .collect();

        GetHomeResponse {
            onboarded: self.account.onboarded
                || !program.workouts.is_empty()
                || !self.account.workouts.is_empty(),
            setup_done: self.account.onboarded || !self.account.workouts.is_empty(),
            plans,
            template_plans,
            active_workout_id: self.account.active_workout_id.clone(),
            volume,
            recovery,
            rotation_check: Some(rotation_check(program, &addable)),
            addable_library_ids: addable.iter().map(|e| e.id.clone()).collect(),
            current_plan_id: current_plan(program)
                .map(|p| p.id.clone())
                .unwrap_or_default(),
            suggested_template_id: suggestion
                .as_ref()
                .map(|s| s.template_id.clone())
                .unwrap_or_default(),
            suggestion_reason: suggestion.map(|s| s.reason),
            templates: program.workouts.iter().map(template_of).collect(),
            program: Some(self.program_summary()),
            upcoming,
            phase: self.phase_status(),
            recent_started_at_ms: {
                let since = self.now_ms - 14 * crate::plan::DAY_MS;
                let mut at: Vec<i64> = self
                    .account
                    .workouts
                    .iter()
                    .map(|r| r.workout.started_at_ms)
                    .filter(|&t| t >= since && t <= self.now_ms)
                    .collect();
                at.sort_unstable();
                at
            },
        }
    }
}
