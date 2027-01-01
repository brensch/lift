//! The program's writes: set whole, by its phases, its templates, the library
//! and a lift's numbers by hand.

use super::*;

/// The longest note a program is set with.
pub(super) const MAX_NOTE_CHARS: usize = 300;

impl<'a> Call<'a> {
    /// Record `program` as the account's, by `author`, when it checks out:
    /// no errors in it, and every exercise the account has used still in
    /// it. Returns the problems either way; nothing is recorded with an
    /// error among them.
    ///
    /// By small muscles, what changed of the exercises is recorded as that
    /// (`ExerciseEdited`), and the programme only where the rest of it did.
    pub fn record_program(
        &mut self,
        program: Program,
        author: &str,
        note: &str,
    ) -> Result<Vec<Problem>, CoreError> {
        self.record_edited(program, None, author, note)
    }

    /// [`Self::record_program`], with the account's muscle groups as edited
    /// beside it.
    pub(super) fn record_edited(
        &mut self,
        mut program: Program,
        groups: Option<MuscleGroups>,
        author: &str,
        note: &str,
    ) -> Result<Vec<Problem>, CoreError> {
        let small = self.account.program.small();
        if small && !program.small() {
            // One from before (an earlier version of theirs, gone back to).
            program = program::before::converted(&program, &program).program;
        }
        if !self.set_options {
            let had = new_words(&self.account.program);
            if let Some(word) = new_words(&program).difference(&had).next() {
                return Err(CoreError::InvalidArgument(format!(
                    "{word} isn't available yet"
                )));
            }
        }
        self.keep_schemes(&mut program)?;
        let mut problems = program::check(&program);
        problems.extend(program::not_yet_small(&program, small));
        problems.extend(as_set(self.account, &program, self.now_ms));
        problems.extend(
            groups
                .iter()
                .flat_map(|now| now.problems_since(&self.account.muscle_groups))
                .map(|(path, message)| Problem {
                    path,
                    message,
                    error: true,
                }),
        );
        if problems.iter().any(|p| p.error) {
            return Ok(problems);
        }
        let gains_phases = self.account.program.phases.is_empty() && !program.phases.is_empty();
        let first_phase = program.phases.first().map(|p| p.id.clone());
        // The phase they're counted from taken away: on from where they
        // are, not back to the first (a deload running runs on).
        let restart = match crate::phase::restart_after(self.account, &program, self.now_ms) {
            Some(crate::phase::Restart::From(phase_id)) => Some(PhaseStarted {
                phase_id,
                utc_offset_seconds: self.utc_offset_seconds,
                resume: None,
            }),
            _ => None,
        };
        let set = |program: Program| {
            Fact::ProgramSet(ProgramSet {
                program: ProgramRef::new(program),
                author: author.to_string(),
                note: note.chars().take(MAX_NOTE_CHARS).collect(),
            })
        };
        if small {
            self.record_small(program, groups, set)?;
        } else {
            self.record(set(program))?;
        }
        // Phases added: they run from now, the first first.
        if let (true, Some(phase_id)) = (gains_phases, first_phase) {
            self.record(Fact::PhaseStarted(PhaseStarted {
                phase_id,
                utc_offset_seconds: self.utc_offset_seconds,
                resume: None,
            }))?;
        }
        if let Some(started) = restart {
            self.record(Fact::PhaseStarted(started))?;
        }
        Ok(problems)
    }

    /// What makes the account's exercises, groups and programme these, each
    /// as its own small fact: exercises first, as the programme may name a
    /// new one, and those taken away last, once it doesn't. How a lift is
    /// done (its settings) is the programme's: changed, it's a version of
    /// it, to go back to; what an exercise is isn't.
    fn record_small(
        &mut self,
        program: Program,
        groups: Option<MuscleGroups>,
        set: impl FnOnce(Program) -> Fact,
    ) -> Result<(), CoreError> {
        let mut gone = Vec::new();
        let set_so = |p: &Program| -> BTreeMap<String, crate::program::Settings> {
            let settings = p.exercises.iter().map(|e| (e.key.clone(), e));
            let set = settings.filter(|(key, e)| {
                let apps = program::catalogue::exercise(key).filter(|_| e.builtin);
                apps.map_or(!e.settings.is_empty(), |a| a.settings != e.settings)
            });
            set.map(|(key, e)| (key, e.settings.clone())).collect()
        };
        let resettled = set_so(&self.account.program) != set_so(&program);
        for change in self.account.program.exercise_changes_to(&program) {
            match change {
                ExerciseChange::Edited(edited) => {
                    self.record(Fact::ExerciseEdited(edited))?;
                }
                ExerciseChange::Removed(exercise) => gone.push(exercise),
            }
        }
        for change in groups
            .map(|now| self.account.muscle_groups.changes_to(&now))
            .unwrap_or_default()
        {
            self.record(match change {
                GroupChange::Edited(edited) => Fact::MuscleGroupEdited(edited),
                GroupChange::Removed(id) => Fact::MuscleGroupRemoved(MuscleGroupRemoved { id }),
                GroupChange::Ordered(ids) => Fact::MuscleGroupsOrdered(MuscleGroupsOrdered { ids }),
            })?;
        }
        let rest = |p: &Program| Program {
            exercises: Vec::new().into(),
            ..p.clone()
        };
        if resettled || rest(&self.account.program) != rest(&program) {
            self.record(set(program))?;
        }
        for exercise in gone {
            self.record(Fact::OwnExerciseRemoved(OwnExerciseRemoved { exercise }))?;
        }
        Ok(())
    }

    /// The schemes a workout's kept changes made stay in the programme
    /// while a session was done with them: they say which way of doing the
    /// lift that was. Their names mean nothing else.
    fn keep_schemes(&self, program: &mut Program) -> Result<(), CoreError> {
        let done: BTreeSet<&str> = self
            .account
            .workouts
            .iter()
            .flat_map(|w| &w.exercise_logs)
            .filter_map(|log| log.decision.as_ref())
            .map(|d| d.scheme.as_str())
            .collect();
        for (name, scheme) in &self.account.program.schemes {
            if scheme.like.is_empty() || !done.contains(name.as_str()) {
                continue;
            }
            match program.schemes.get(name) {
                None => {
                    program.schemes.insert(name.clone(), scheme.clone());
                }
                Some(now) if now.like != scheme.like => {
                    return Err(CoreError::InvalidArgument(format!(
                        "schemes.{name}: workouts were done with it, as a version of {:?}: keep \
                         its `like`, or call yours something else",
                        scheme.like
                    )));
                }
                Some(_) => {}
            }
        }
        Ok(())
    }

    /// Run the phases from one now, or a deload now ("deload now": back to
    /// where they were after it).
    pub fn start_phase(&mut self, req: StartPhaseRequest) -> Result<StartPhaseResponse, CoreError> {
        let program = self.account.program.clone();
        let offset = req.utc_offset_seconds.unwrap_or(self.utc_offset_seconds);
        if program.phases.is_empty() && !req.deload {
            return Err(CoreError::FailedPrecondition(
                "The programme has no phases".into(),
            ));
        }
        let started = if req.deload {
            let deload = crate::phase::deload_phase(&program);
            // Back to the phase running, with the weeks it's done; with no
            // phases, the deload alone.
            let at = crate::phase::at(self.account, &program, self.now_ms);
            if at.as_ref().is_some_and(|a| a.detour) {
                return Err(CoreError::FailedPrecondition("A deload is running".into()));
            }
            PhaseStarted {
                phase_id: deload.id,
                utc_offset_seconds: offset,
                resume: Some(PhaseResume {
                    phase_id: at.as_ref().map(|a| a.phase.id.clone()).unwrap_or_default(),
                    weeks_done: at.map_or(0, |a| a.week - 1),
                }),
            }
        } else {
            if program.phase(&req.phase_id).is_none() {
                return Err(CoreError::InvalidArgument("No such phase".into()));
            }
            PhaseStarted {
                phase_id: req.phase_id,
                utc_offset_seconds: offset,
                resume: None,
            }
        };
        self.record(Fact::PhaseStarted(started))?;
        Ok(StartPhaseResponse {
            phase: self.view().phase_status(),
        })
    }

    /// One edit to the program's workouts, recorded: refused, recording
    /// nothing, when it would leave the program with an error.
    pub(super) fn edit(&mut self, edit: WorkoutsEdit) -> Result<(), CoreError> {
        self.record(Fact::ProgramEdited(ProgramEdited { edit }))?;
        Ok(())
    }

    pub fn set_program(&mut self, req: SetProgramRequest) -> Result<SetProgramResponse, CoreError> {
        let (program, mut problems) =
            program::validate_for(&req.program_json, self.account.program.small());
        if let Some(offset) = req.utc_offset_seconds {
            self.utc_offset_seconds = offset;
        }
        let author = if req.author.is_empty() {
            AUTHOR_APP
        } else {
            req.author.as_str()
        };
        if let Some(program) = program.filter(|_| !problems.iter().any(|p| p.error)) {
            problems = self.record_program(program, author, &req.note)?;
        }
        let set = !problems.iter().any(|p| p.error);
        Ok(SetProgramResponse {
            problems: problems.iter().map(problem_proto).collect(),
            summary: set.then(|| self.view().program_summary()),
        })
    }

    /// Back to the built-in rules, or to an earlier program's (`to`), the
    /// workouts as they are now kept — and any exercise of the program's own
    /// they or the history name, so nothing is lost.
    pub fn reset_program(
        &mut self,
        req: ResetProgramRequest,
    ) -> Result<ResetProgramResponse, CoreError> {
        let current = self.account.program.clone();
        let (rules, note) = if req.to.is_empty() {
            (Program::builtin(), String::new())
        } else {
            let version = self
                .account
                .programs
                .iter()
                .find(|v| v.id == req.to)
                .ok_or_else(|| CoreError::NotFound("No such program".into()))?;
            let name = if version.program.name.is_empty() {
                "an earlier program".to_string()
            } else {
                version.program.name.clone()
            };
            (version.program.clone(), format!("Back to {name}"))
        };
        let mut program = rules.with_workouts(current.workouts.clone());
        if current.small() {
            if !program.small() {
                program = program::before::converted(&program, &program).program;
            }
            program = program::under_rules_of(&program, &current);
        }
        let mut keep: BTreeSet<String> = self.account.exercises_used();
        keep.extend(current.workouts.iter().flat_map(|w| w.exercises.clone()));
        // Done by the rules it goes back to; a workout's own way naming a
        // scheme the rules don't have, laid out straight.
        program::keep_lifts(&mut program, &current, keep);
        let problems = self.record_program(program, AUTHOR_APP, &note)?;
        if let Some(p) = problems.into_iter().find(|p| p.error) {
            return Err(CoreError::FailedPrecondition(problem_text(&p)));
        }
        Ok(ResetProgramResponse {
            summary: Some(self.view().program_summary()),
        })
    }

    // ── Templates: the program's workouts ──

    /// Make (empty id) or change one of the program's workouts. Its
    /// exercises are the ones the program knows, each once.
    pub fn save_template(
        &mut self,
        req: SaveTemplateRequest,
    ) -> Result<SaveTemplateResponse, CoreError> {
        let template = req
            .template
            .ok_or_else(|| CoreError::InvalidArgument("template is required".into()))?;
        if template.name.trim().is_empty() {
            return Err(CoreError::InvalidArgument("A template needs a name".into()));
        }
        if self
            .account
            .program
            .workouts
            .iter()
            .any(|w| w.id != template.id && program::same_name(&w.name, &template.name))
        {
            return Err(CoreError::InvalidArgument(format!(
                "A workout is called {:?} already",
                template.name.trim()
            )));
        }
        let exercises = known_exercises(&self.account.program, &template.exercises);
        if exercises.is_empty() {
            return Err(CoreError::InvalidArgument(
                "A template needs at least one exercise".into(),
            ));
        }
        let existing = self.account.program.workout(&template.id);
        // A save doesn't carry the groups: they stay, without lifts it took
        // out (a group of one is no group).
        let groups = existing
            .map(|w| {
                w.groups
                    .iter()
                    .map(|g| GroupDef {
                        exercises: g
                            .exercises
                            .iter()
                            .filter(|k| exercises.contains(k))
                            .cloned()
                            .collect(),
                        rest_seconds: g.rest_seconds,
                    })
                    .filter(|g| g.exercises.len() >= 2)
                    .collect()
            })
            .unwrap_or_default();
        // The lifts it does its own way, still in it.
        let lifts = existing
            .map(|w| {
                w.lifts
                    .iter()
                    .filter(|(k, _)| exercises.contains(k))
                    .map(|(k, s)| (k.clone(), s.clone()))
                    .collect()
            })
            .unwrap_or_default();
        let workout = WorkoutDef {
            id: if template.id.is_empty() {
                derived_id(&self.next_event_id(), 0)
            } else {
                template.id.clone()
            },
            name: template.name.trim().to_string(),
            exercises,
            rotation: template.in_rotation,
            notes: template.notes.clone(),
            groups,
            lifts,
            settings: existing.map(|w| w.settings.clone()).unwrap_or_default(),
        };
        let id = workout.id.clone();
        if existing != Some(&workout) {
            self.edit(WorkoutsEdit::Save {
                workout: Box::new(workout),
            })?;
        }
        Ok(SaveTemplateResponse {
            template: self.account.program.workout(&id).map(template_of),
        })
    }

    pub fn delete_template(
        &mut self,
        req: DeleteTemplateRequest,
    ) -> Result<DeleteTemplateResponse, CoreError> {
        if self.account.program.workout(&req.template_id).is_some() {
            self.edit(WorkoutsEdit::Delete {
                workout_id: req.template_id,
            })?;
        }
        Ok(DeleteTemplateResponse {})
    }

    /// The workouts in this order (any not named keep theirs, after); with
    /// `rotation_count`, the first that many are the rotation, the rest
    /// reserves.
    pub fn reorder_templates(
        &mut self,
        req: ReorderTemplatesRequest,
    ) -> Result<ReorderTemplatesResponse, CoreError> {
        if req.rotation_count.is_some_and(|n| n < 0) {
            return Err(CoreError::InvalidArgument(
                "rotation_count is negative".into(),
            ));
        }
        self.edit(WorkoutsEdit::Reorder {
            workout_ids: req.template_ids,
            rotation_count: req.rotation_count,
        })?;
        Ok(ReorderTemplatesResponse {})
    }

    pub fn set_override(
        &mut self,
        req: SetOverrideRequest,
    ) -> Result<SetOverrideResponse, CoreError> {
        let exercise = req.exercise.clone();
        if !self.account.program.knows(&exercise) {
            return Err(CoreError::InvalidArgument("Unknown exercise".into()));
        }
        self.record(Fact::OverrideSet(OverrideSet {
            exercise: req.exercise,
            weight: req.weight,
            reps: req.reps,
            sets: req.sets,
            clear_sets: false,
        }))?;
        Ok(SetOverrideResponse {
            plan: Some(self.view().exercise_plan(&exercise)),
        })
    }

    /// Copy library entries into the program's workouts, skipping any the
    /// user already has (a workout copied from it).
    pub fn add_library_templates(
        &mut self,
        req: AddLibraryTemplatesRequest,
    ) -> Result<AddLibraryTemplatesResponse, CoreError> {
        // Each entry once, however often asked for.
        let mut asked = std::collections::BTreeSet::new();
        let wanted: Vec<String> = req
            .library_ids
            .into_iter()
            .filter(|id| asked.insert(id.clone()))
            .filter(|id| !has_library_entry(&self.account.program, id))
            .collect();
        let entries = library_entries(&wanted)?;
        if !entries.is_empty() {
            let event_id = self.next_event_id();
            let workouts = entries
                .iter()
                .enumerate()
                .map(|(n, entry)| library_copy(entry, req.in_rotation, &event_id, n))
                .collect();
            self.edit(WorkoutsEdit::Add { workouts })?;
        }
        Ok(AddLibraryTemplatesResponse {})
    }

    /// A ready-made plan as the rotation: its entries the user lacks are
    /// copied in, then the user's workout for each entry goes first, in the
    /// plan's order, as the rotation, and every other workout after it (the
    /// old rotation first) as a reserve. One program edit; nothing is
    /// deleted.
    /// A plan's own rules into the program, when it has them and the
    /// program hasn't.
    pub(super) fn take_plan_rules(&mut self, plan_id: &str, name: &str) -> Result<(), CoreError> {
        let Some(rules) = crate::template_library::plan_rules(plan_id) else {
            return Ok(());
        };
        let Some(program) = rules.applied(&self.account.program) else {
            return Ok(());
        };
        let problems =
            self.record_program(program, AUTHOR_APP, &format!("{name}'s own progression"))?;
        match problems.iter().find(|p| p.error) {
            Some(p) => Err(CoreError::FailedPrecondition(format!(
                "{}: {}",
                p.path, p.message
            ))),
            None => Ok(()),
        }
    }

    pub fn apply_library_plan(
        &mut self,
        req: ApplyLibraryPlanRequest,
    ) -> Result<ApplyLibraryPlanResponse, CoreError> {
        let plan = crate::template_library::plans()
            .iter()
            .find(|p| p.id == req.plan_id)
            .ok_or_else(|| CoreError::NotFound(format!("unknown plan {:?}", req.plan_id)))?;
        let missing: Vec<String> = plan
            .library_ids
            .iter()
            .filter(|id| !has_library_entry(&self.account.program, id))
            .cloned()
            .collect();
        let entries = library_entries(&missing)?;
        if !entries.is_empty() {
            let event_id = self.next_event_id();
            let workouts = entries
                .iter()
                .enumerate()
                .map(|(n, entry)| library_copy(entry, false, &event_id, n))
                .collect();
            self.edit(WorkoutsEdit::Add { workouts })?;
        }
        let workouts = &self.account.program.workouts;
        let mut rotation: Vec<String> = Vec::with_capacity(plan.library_ids.len());
        for entry in library_entries(&plan.library_ids)? {
            let mine = workouts
                .iter()
                .find(|w| program::same_name(&w.name, &entry.name))
                .ok_or_else(|| CoreError::NotFound(format!("no workout for {:?}", entry.id)))?;
            rotation.push(mine.id.clone());
        }
        let rest = workouts
            .iter()
            .filter(|w| w.rotation)
            .chain(workouts.iter().filter(|w| !w.rotation))
            .filter(|w| !rotation.contains(&w.id))
            .map(|w| w.id.clone());
        let workout_ids: Vec<String> = rotation.iter().cloned().chain(rest).collect();
        self.edit(WorkoutsEdit::Reorder {
            workout_ids,
            rotation_count: Some(rotation.len() as i32),
        })?;
        let (id, name) = (plan.id.clone(), plan.name.clone());
        self.take_plan_rules(&id, &name)?;
        Ok(ApplyLibraryPlanResponse {})
    }

    /// `program` recorded as `author`'s, or the first error it has.
    pub(super) fn program_or_refused(
        &mut self,
        program: Program,
        author: &str,
        note: &str,
    ) -> Result<(), CoreError> {
        let problems = self.record_program(program, author, note)?;
        match problems.iter().find(|p| p.error) {
            Some(p) => Err(CoreError::InvalidArgument(format!(
                "{}: {}",
                p.path, p.message
            ))),
            None => Ok(()),
        }
    }
}

/// A library entry as one of the program's workouts, its id the `n`th
/// derived from the event that copies it. Only one the program has no
/// workout of its name is copied: names are the workouts' own.
pub(super) fn library_copy(
    entry: &LibraryTemplate,
    rotation: bool,
    event_id: &str,
    n: usize,
) -> WorkoutDef {
    WorkoutDef {
        id: derived_id(event_id, n),
        name: entry.name.clone(),
        exercises: entry.exercises.clone(),
        rotation,
        notes: String::new(),
        groups: Vec::new(),
        lifts: Default::default(),
        settings: Default::default(),
    }
}

/// A plan nothing in the app arrives at (a weight past what any history or
/// override leads to, more sets than an override may ask) is refused rather
/// than recorded: every device and partner folds what is recorded.
pub(super) fn check_decisions(decisions: &[ExerciseDecision]) -> Result<(), CoreError> {
    for d in decisions {
        if !(0.0..=10_000.0).contains(&d.weight) || !(1..=20).contains(&d.sets) {
            return Err(CoreError::InvalidArgument(
                "The plan is out of range".to_string(),
            ));
        }
    }
    Ok(())
}

/// The exercises of a list the program knows, in order, each once: a
/// workout has a lift at most once.
pub(super) fn known_exercises(program: &Program, keys: &[String]) -> Vec<String> {
    let mut out: Vec<String> = Vec::new();
    for key in keys {
        if program.knows(key) && !out.contains(key) {
            out.push(key.clone());
        }
    }
    out
}

/// What a program would meet as the account's: its lifts as the account
/// has them, no workout name doubled, and where the phases would run on
/// from. Validating, simulating and setting it check the same.
pub(crate) fn as_set(account: &Account, program: &Program, now_ms: i64) -> Vec<Problem> {
    let mut problems = program::validate_for_account(program, &account.exercises_to_keep());
    problems.extend(program::names_doubled(&account.program, program));
    problems.extend(crate::phase::restart_problem(account, program, now_ms));
    problems
}

/// What a programme uses that only an app from 26.52.4 on reads.
fn new_words(program: &Program) -> BTreeSet<&'static str> {
    use crate::program::EquipmentStyle;
    let mut words = BTreeSet::new();
    let mut settings = |s: &program::Settings| {
        if s.rep_seconds.is_some() {
            words.insert("`rep_seconds`");
        }
        if let Some(program::Progression::Formula(f)) = &s.progression {
            let read = program::formula::reads(f);
            let new = program::formula::NEW_VARIABLES.iter();
            words.extend(new.filter(|v| read.iter().any(|name| name == *v)));
        }
    };
    program.exercises.iter().for_each(|e| settings(&e.settings));
    for w in &program.workouts {
        w.lifts.values().for_each(&mut settings);
        settings(&w.settings);
    }
    for p in &program.phases {
        p.lifts.values().for_each(&mut settings);
        settings(&p.settings);
    }
    settings(&program::Settings {
        progression: Some(program.defaults.progression.clone()),
        ..Default::default()
    });
    if program.defaults.rep_seconds > 0.0 {
        words.insert("`rep_seconds`");
    }
    if program.workouts.iter().any(|w| !w.settings.is_empty()) {
        words.insert("a workout's `settings`");
    }
    for e in &program.exercises {
        if e.equipment == EquipmentStyle::Band {
            words.insert("equipment \"band\"");
        }
        if !e.easier.is_empty() || !e.harder.is_empty() {
            words.insert("`easier` and `harder`");
        }
    }
    for scheme in program.schemes.values() {
        if !scheme.like.is_empty() {
            words.insert("a scheme's `like`");
        }
        for step in &scheme.steps {
            if step.measure.is_some() {
                words.insert("a step's `measure`");
            }
            if step.rep_seconds.is_some() {
                words.insert("a step's `rep_seconds`");
            }
            if step.style.is_some() {
                words.insert("a step's `style`");
            }
        }
    }
    if program.calibration.five_plus_factor != 1.0 {
        words.insert("`five_plus_factor`");
    }
    words
}
