//! The program as the app shows it: its parts, versions, library and lifts.

use super::*;
use crate::muscles::MuscleGroup;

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
            program_json: program::edit::for_editors(self.program()),
            history: versions.iter().rev().skip(1).map(version_summary).collect(),
            guide: GUIDE.to_string(),
        }
    }

    /// A version to read, not to edit: what it holds itself. No id: the
    /// one in use.
    pub fn get_program_version(
        &self,
        req: GetProgramVersionRequest,
    ) -> Result<GetProgramVersionResponse, CoreError> {
        if req.id.is_empty() {
            return Ok(GetProgramVersionResponse {
                summary: Some(self.program_summary()),
                program_json: self.program().to_json(),
            });
        }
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
        let (program, mut problems) =
            program::validate_for(&req.program_json, self.program().small());
        if let Some(program) = &program {
            problems.extend(as_set(self.account, program, self.now_ms));
            problems.extend(self.exercise_problems(program));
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
}

/// The muscle groups as the screens show them, in Home's order.
pub fn muscle_infos(program: &Program, groups: &MuscleGroups) -> Vec<MuscleInfo> {
    if program.small() {
        let all = groups.iter();
        return all.map(|g| group_info(program, g)).collect();
    }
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
                shown_on: crate::program::before::shown_on(program, m),
            }
        })
        .collect()
}

/// A group of small muscles as one: its hours are what most of it, by size,
/// takes.
fn group_info(program: &Program, g: &MuscleGroup) -> MuscleInfo {
    let (low, high) = g.band(program);
    let standard = Program::builtin_small();
    let hours = g.rested_at(|m| program.recovery_hours(m));
    MuscleInfo {
        key: g.id.clone(),
        name: g.name.clone(),
        short_name: g.short_name.clone(),
        region: g.region().key().to_string(),
        tracked: g.on_home,
        target_low: low,
        target_high: high,
        own_target: g.target.is_some(),
        recovery_hours: hours,
        own_recovery: hours != g.rested_at(|m| standard.recovery_hours(m)),
        shown_on: g.muscles.clone(),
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
