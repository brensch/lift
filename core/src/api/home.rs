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

    /// The lifts Home plans on their own: every one the programme lists; by
    /// small muscles, those it uses or the person has done, not each the app
    /// has (`GetTemplatePlan` plans any other when it is asked about).
    fn lifts_to_plan(&self) -> Vec<String> {
        let program = self.program();
        let keys = |list: Vec<&program::ExerciseDef>| list.iter().map(|e| e.key.clone()).collect();
        if !program.small() {
            return keys(program.all_exercises());
        }
        let mut used = self.account.exercises_used();
        used.extend(program.workouts.iter().flat_map(|w| w.exercises.clone()));
        used.extend(program.exercises.iter().map(|e| e.key.clone()));
        let all = program.all_exercises().into_iter();
        keys(all.filter(|e| used.contains(&e.key)).collect())
    }

    /// Every small muscle with a set this week or some recovery left.
    fn standings(&self, week: &super::muscles::Week) -> Vec<crate::pb::MuscleStanding> {
        let all = crate::program::catalogue::muscles().iter();
        all.map(|m| self.muscle_standing(&m.id, week))
            .filter(|m| m.sets > 0.0 || m.hours_left > 0)
            .collect()
    }

    /// What is still recovering, by group: a group of small muscles is rested
    /// once half of it is ([`MuscleGroup::rested_at`]).
    fn group_recovery(&self, recovery: &[MuscleRecovery]) -> Vec<MuscleRecoveryStatus> {
        let by_group: Vec<MuscleRecovery>;
        let rows = if self.program().small() {
            by_group = self
                .account
                .muscle_groups
                .iter()
                .map(|g| {
                    let recovered_at_ms = g.rested_at(|m| {
                        let of = recovery.iter().find(|r| r.muscle == m);
                        of.map_or(0, |r| r.recovered_at_ms)
                    });
                    MuscleRecovery {
                        muscle: g.id.clone(),
                        last_trained_at_ms: recovered_at_ms.min(1),
                        recovered_at_ms,
                    }
                })
                .collect();
            &by_group
        } else {
            recovery
        };
        rows.iter()
            .map(|entry| MuscleRecoveryStatus {
                hours_remaining: entry.hours_remaining(self.now_ms),
                recovered: entry.is_recovered(self.now_ms),
                key: entry.muscle.clone(),
            })
            .collect()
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
        let plans = self
            .lifts_to_plan()
            .iter()
            .filter_map(|key| planner.workout(None, std::slice::from_ref(key), &[]).pop())
            .map(|decision| planner.view(decision))
            .collect();
        let groups = &self.account.muscle_groups;
        let week = self.week();
        let volume = volume_rows(program, groups, &week.sets);
        let recovery = self.group_recovery(&week.recovery);

        // Each workout's last start; a freestyle or imported one under ""
        // (no template has that id), so it counts as rest's last start.
        let mut last_started: FastMap<String, i64> = FastMap::default();
        for r in &self.account.workouts {
            let at = last_started
                .entry(r.workout.template_id.clone())
                .or_default();
            *at = (*at).max(r.workout.started_at_ms);
        }
        let standing = Standing {
            program,
            groups,
            sets: &week.sets,
            recovery: &week.recovery,
        };
        let suggestion = suggest(standing, self.now_ms, &last_started, utc_offset.into());
        // The next six weeks' workouts, as many as rest lets in: Home's
        // week and Schedule's calendar.
        let upcoming = crate::volume::upcoming(
            program,
            groups,
            &self.account.workouts,
            &week.recovery,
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
            small_muscles: program.small(),
            template_plans,
            active_workout_id: self.account.active_workout_id.clone(),
            volume,
            recovery,
            rotation_check: Some(rotation_check(program, groups, &addable)),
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
            upcoming,
            phase: self.phase_status(),
            muscles: if program.small() {
                self.standings(&week)
            } else {
                Vec::new()
            },
            groups: if program.small() {
                let on_home = groups.on_home();
                on_home.map(|g| self.group_standing(g, &week)).collect()
            } else {
                Vec::new()
            },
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
