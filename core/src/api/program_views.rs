//! The program as the app shows it: its parts, versions, library and lifts.

use super::*;

impl<'a> View<'a> {
    pub fn list_template_library(&self) -> ListTemplateLibraryResponse {
        ListTemplateLibraryResponse {
            templates: crate::template_library::library().to_vec(),
            plans: crate::template_library::plans().to_vec(),
        }
    }

    /// The program that plans, in brief.
    /// Where the programme's phases are now, as Home shows it.
    pub fn phase_status(&self) -> Option<PhaseStatus> {
        let at = crate::phase::at(self.account, self.program(), self.now_ms)?;
        Some(PhaseStatus {
            phase_id: at.phase.id.clone(),
            name: at.phase.name.clone(),
            week: at.week,
            weeks: at.phase.weeks,
            scale: at.phase.scale,
            detour: at.detour,
            next_name: at.next.map(|p| p.name).unwrap_or_default(),
        })
    }

    pub fn program_summary(&self) -> ProgramSummary {
        match self.account.programs.last() {
            Some(version) => version_summary(version),
            None => ProgramSummary {
                name: Program::builtin().name.clone(),
                author: "builtin".into(),
                builtin_rules: true,
                ..Default::default()
            },
        }
    }

    pub fn get_program(&self) -> GetProgramResponse {
        let versions = &self.account.programs;
        GetProgramResponse {
            summary: Some(self.program_summary()),
            program_json: self.program().to_json(),
            history: versions.iter().rev().skip(1).map(version_summary).collect(),
            guide: GUIDE.to_string(),
        }
    }

    pub fn get_program_version(
        &self,
        req: GetProgramVersionRequest,
    ) -> Result<GetProgramVersionResponse, CoreError> {
        let version = self
            .account
            .programs
            .iter()
            .find(|v| v.id == req.id)
            .ok_or_else(|| CoreError::NotFound("No such program".into()))?;
        Ok(GetProgramVersionResponse {
            summary: Some(version_summary(version)),
            program_json: version.program.to_json(),
        })
    }

    pub fn validate_program(
        &self,
        req: ValidateProgramRequest,
    ) -> Result<ValidateProgramResponse, CoreError> {
        let (program, mut problems) = program::validate(&req.program_json);
        if let Some(program) = &program {
            problems.extend(as_set(self.account, program, self.now_ms));
        }
        Ok(ValidateProgramResponse {
            problems: problems.iter().map(problem_proto).collect(),
        })
    }

    pub fn simulate_program(
        &self,
        req: SimulateProgramRequest,
    ) -> Result<SimulateProgramResponse, CoreError> {
        Ok(crate::simulate::simulate(self.account, self.now_ms, &req))
    }

    /// The programme change `from` (by the assistant `via`; empty: in the
    /// app) has waiting, if any: they have one at most, and the next goes on
    /// from it.
    pub fn waiting_program(&self, from: &str, via: &str) -> Option<&'a crate::account::Change> {
        let via: String = via.chars().take(60).collect();
        self.account.changes.iter().find(|c| {
            c.answer.is_none()
                && c.proposed.from == from
                && c.proposed.via == via
                && sets_program(&c.proposed)
        })
    }

    /// The change `from` (by the assistant `via`) has waiting that their
    /// next goes on from: to the programme, the workout under way or both.
    pub fn waiting_change(&self, from: &str, via: &str) -> Option<&'a crate::account::Change> {
        let via: String = via.chars().take(60).collect();
        self.account.changes.iter().rev().find(|c| {
            c.answer.is_none()
                && c.proposed.from == from
                && c.proposed.via == via
                && goes_on(self.account, &c.proposed)
        })
    }

    /// The program's exercises as every screen shows them, and the plates.
    pub fn list_exercises(&self) -> ListExercisesResponse {
        let program = self.program();
        let plates = &program.equipment.plates;
        ListExercisesResponse {
            exercises: program
                .exercises
                .iter()
                .map(|e| exercise_info(program, e))
                .collect(),
            lb: Some(PlateProfile {
                bar: plates.bar.lb,
                plates: plates.lb.clone(),
            }),
            kg: Some(PlateProfile {
                bar: plates.bar.kg,
                plates: plates.kg.clone(),
            }),
            muscles: muscle_infos(program),
            muscle_parts: program::muscles::parts()
                .iter()
                .map(|p| MusclePart {
                    id: p.id.clone(),
                    name: p.name.clone(),
                    anatomical_name: p.anatomical_name.clone(),
                    deep: p.deep,
                })
                .collect(),
        }
    }
}

/// The program's muscles as the screens show them, in Home's order.
pub fn muscle_infos(program: &Program) -> Vec<MuscleInfo> {
    program
        .muscles
        .iter()
        .map(|m| {
            let (low, high) = program.band(&m.key);
            MuscleInfo {
                key: m.key.clone(),
                name: m.name.clone(),
                short_name: m.short_name.clone(),
                region: m.region.key().to_string(),
                tracked: m.tracked,
                target_low: low,
                target_high: high,
                own_target: m.target.is_some(),
                recovery_hours: m.recovery_hours.unwrap_or(program.recovery.default_hours),
                own_recovery: m.recovery_hours.is_some(),
                parts: m.parts.clone(),
            }
        })
        .collect()
}

/// An exercise as every screen shows it.
pub fn exercise_info(program: &Program, e: &crate::program::ExerciseDef) -> ExerciseInfo {
    ExerciseInfo {
        key: e.key.clone(),
        name: e.name.clone(),
        short_name: e.short_name.clone(),
        equipment: e.equipment.to_proto() as i32,
        description: e.description.clone(),
        form: crate::program::form(e).to_string(),
        weights: program
            .weights(&e.key)
            .into_iter()
            .map(|(muscle, sets)| MuscleWeight { muscle, sets })
            .collect(),
        measure: e.measure.to_proto() as i32,
        per_side: e.per_side,
        builtin: Program::builtin().knows(&e.key),
        one_dumbbell: program.one_dumbbell(&e.key),
        unsorted: e.unsorted,
        easier: e.easier.clone(),
        harder: e.harder.clone(),
    }
}

fn version_summary(version: &ProgramVersion) -> ProgramSummary {
    ProgramSummary {
        id: version.id.clone(),
        name: version.program.name.clone(),
        author: version.author.clone(),
        note: version.note.clone(),
        set_at_ms: version.at_ms,
        builtin_rules: version.program.uses_builtin_rules(),
    }
}

pub fn problem_proto(p: &Problem) -> ProgramProblem {
    ProgramProblem {
        path: p.path.clone(),
        message: p.message.clone(),
        error: p.error,
    }
}

pub(super) fn problem_text(p: &Problem) -> String {
    if p.path.is_empty() {
        p.message.clone()
    } else {
        format!("{}: {}", p.path, p.message)
    }
}

/// One of the program's workouts as the API shows it.
pub fn template_of(w: &WorkoutDef) -> WorkoutTemplate {
    WorkoutTemplate {
        id: w.id.clone(),
        name: w.name.clone(),
        exercises: w.exercises.clone(),
        in_rotation: w.rotation,
        notes: w.notes.clone(),
    }
}

/// The user has a workout of library entry `id`'s name (copied from it,
/// or one of their own they called that).
pub(super) fn has_library_entry(program: &Program, id: &str) -> bool {
    crate::template_library::library()
        .iter()
        .find(|e| e.id == id)
        .is_some_and(|e| {
            program
                .workouts
                .iter()
                .any(|w| program::same_name(&w.name, &e.name))
        })
}

/// The library entries for `ids`.
pub(super) fn library_entries(ids: &[String]) -> Result<Vec<LibraryTemplate>, CoreError> {
    let library = crate::template_library::library();
    ids.iter()
        .map(|id| {
            library
                .iter()
                .find(|e| &e.id == id)
                .cloned()
                .ok_or_else(|| {
                    CoreError::InvalidArgument(format!("unknown library template {id:?}"))
                })
        })
        .collect()
}

/// The ready-made plan the rotation already is: as many workouts, each
/// with the name of one of the plan's entries. The order is not compared
/// (the suggestion does not go through the rotation in order).
pub(super) fn current_plan(program: &Program) -> Option<&'static LibraryPlan> {
    let rotation: Vec<&WorkoutDef> = program.workouts.iter().filter(|t| t.rotation).collect();
    crate::template_library::plans().iter().find(|plan| {
        rotation.len() == plan.library_ids.len()
            && library_entries(&plan.library_ids).is_ok_and(|entries| {
                entries.iter().all(|e| {
                    rotation
                        .iter()
                        .any(|w| program::same_name(&w.name, &e.name))
                })
            })
    })
}
