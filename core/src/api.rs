//! The account's API: the app's RPCs, answered from an `Account`. A write
//! records an event (or a few) and answers from the account after it; a read
//! only looks. The phone calls these through [`call`] with the request's
//! proto bytes, so the app keeps its generated request and response types.
//!
//! The program is the account's every training rule
//! (`crate::program`). The template editor, the rotation and onboarding
//! edit it: each is one `ProgramSet`, the whole document with the change
//! made. An assistant sets it whole (`set_program`).

use crate::collections::{FastMap, FastSet};
use std::collections::{BTreeMap, BTreeSet};

use prost::Message;

use crate::account::{Account, CoreError, ProgramVersion};
use crate::events::*;
use crate::history::WorkoutRecord;
use crate::ids::derived_id;
use crate::import;
use crate::muscles::{GroupChange, MuscleGroups};
use crate::pb::{
    user_setting, workout_mutation, AddBodyMeasureRequest, AddBodyMeasureResponse,
    AddExercisesRequest, AddLibraryTemplatesRequest, AddLibraryTemplatesResponse,
    AdjustExerciseWeightRequest, AnswerChangeRequest, AnswerChangeResponse, AnswerEffortRequest,
    AnswerRungRequest, AppendWorkoutMutationsRequest, AppendWorkoutMutationsResponse,
    ApplyLibraryPlanRequest, ApplyLibraryPlanResponse, BarbellConfig, BodyMeasure,
    BodyMeasureAdded, BodyMeasureEdited, BodyMeasureRemoved, BodyMeasured, BodyMeasuredValue,
    BodyWeightMeasured, Change, ChangeState, ChangeStep, ChangeVerb, CompleteOnboardingRequest,
    CompleteOnboardingResponse, CompletedSet, DeleteTemplateRequest, DeleteTemplateResponse,
    DiscardWorkoutRequest, DiscardWorkoutResponse, EditBodyMeasureRequest, EditBodyMeasureResponse,
    EffortAnswered, EndWorkoutRequest, EndWorkoutResponse, ExerciseAdjusted, ExerciseDecision,
    ExerciseInfo, ExercisePlan, ExerciseProgress, ExerciseRemoved, ExercisesGrouped,
    ExercisesReordered, ExercisesUngrouped, GetActiveWorkoutResponse, GetBodyMeasuresResponse,
    GetBodyWeightResponse, GetChangesResponse, GetExerciseProgressResponse, GetHomeRequest,
    GetHomeResponse, GetProgramResponse, GetProgramVersionRequest, GetProgramVersionResponse,
    GetSettingsResponse, GetTemplatePlanRequest, GetTemplatePlanResponse, GetWorkoutFileRequest,
    GetWorkoutFileResponse, GetWorkoutHeartRateRequest, GetWorkoutHeartRateResponse,
    GetWorkoutRequest, GetWorkoutResponse, HeartRateRecorded, HistoryImported, ImportFileRequest,
    ImportFileResponse, ImportHistory, ImportHistoryResponse, ImportedWorkout, LibraryPlan,
    LibraryTemplate, LiftAnswer, LiftAnswered, LiftRuleChange, ListExerciseNotesRequest,
    ListExerciseNotesResponse, ListExercisesResponse, ListFoodsResponse,
    ListTemplateLibraryResponse, ListWorkoutSummariesResponse, MuscleInfo, MuscleRecoveryStatus,
    MuscleWeight, NextTime, NumberChange, OverrideSet, PastNote, PersonalRecord, PhaseResume,
    PhaseStarted, PhaseStatus, PlateProfile, PreviewImportRequest, PreviewImportResponse,
    ProgramDiff, ProgramProblem, ProgramSummary, RecordBodyWeightRequest, RecordBodyWeightResponse,
    RecordKind, RecordMeasurementsRequest, RecordMeasurementsResponse, RemoveBodyMeasureRequest,
    RemoveBodyMeasureResponse, ReorderTemplatesRequest, ReorderTemplatesResponse, RepsLeft,
    ResetProgramRequest, ResetProgramResponse, RuleSummary, RungAnswered, SaveTemplateRequest,
    SaveTemplateResponse, SessionSet, SetCompleted, SetEdited, SetOverrideRequest,
    SetOverrideResponse, SetPlan, SetPlanned, SetProgramRequest, SetProgramResponse, SetStarted,
    SetUndone, SetsPlanned, SettingUpdated, SimulateProgramRequest, SimulateProgramResponse,
    SortExerciseRequest, SortExerciseResponse, StartPhaseRequest, StartPhaseResponse,
    StartWorkoutRequest, StartWorkoutResponse, TemplateOffer, TemplatePlan, UpcomingWorkout,
    UpdateSettingRequest, UpdateSettingResponse, UserSetting, ValidateProgramRequest,
    ValidateProgramResponse, WarmupsSkipped, Workout, WorkoutChange, WorkoutDiscarded,
    WorkoutEndMoved, WorkoutEnded, WorkoutHeartRatePoint, WorkoutLeft, WorkoutMutation,
    WorkoutNoted, WorkoutTemplate, WorkoutWithSummary, WriteWorkoutNoteRequest,
};
use crate::plan::Planner;
use crate::program::{
    self, ExerciseChange, GroupDef, Problem, Program, ProgramRef, WorkoutDef, GUIDE,
};
use crate::progress::{compute_exercise_progress, compute_workout_summary, name_lifts};
use crate::recovery::{per_muscle_recovery, MuscleRecovery};
use crate::rotation::rotation_check;
use crate::volume::{suggest, volume_rows, weekly_sets, Standing};
use crate::weight_units::unit_from_proto;
use crate::workout::{
    get_workout_response_from_active, lift_asks, lift_done, rung_append_lifted,
    start_workout_response_from_active,
};

mod body;
mod change_lines;
mod changes;
mod exercises;
mod home;
mod imports;
mod kept_lines;
mod lapsed;
mod last_change;
mod live_edits;
mod muscles;
mod net_lines;
mod new_sets;
mod program_diff;
mod program_views;
mod programs;
mod set_names;
mod set_words;
mod workout_views;
mod workouts;

pub use change_lines::does;
use change_lines::set_name;
pub use changes::MAX_WAITING_PER_SENDER;
use changes::{goes_on, program_edited, program_sent, sets_program, why_not};
pub use exercises::{exercise_info, twin};
use lapsed::{
    discard_lapsed, lapsed, moment_passed, mutation_workout, not_before_the_last_set, workout_over,
};
pub use live_edits::{Kept, LiveChange, LiveEdits, COUNT_IN_MS};
pub use muscles::group_proto;
use muscles::group_protos;
pub use new_sets::NewSets;
use program_diff::program_diff;
use program_views::{current_plan, has_library_entry, library_entries, problem_text};
pub use program_views::{muscle_infos, problem_proto, template_of};
pub(crate) use programs::as_set;
use programs::{check_decisions, known_exercises, library_copy, MAX_NOTE_CHARS};
pub use set_names::{name_of_set, set_named};
use workouts::workout_fact;
pub use workouts::{trimmed_end, END_AFTER_LAST_SET_MS};

/// One call into the account: the time it's made, and the id the first
/// event it records takes (later ones derive from it).
pub struct Call<'a> {
    pub account: &'a mut Account,
    pub now_ms: i64,
    /// The phone's offset east of UTC, when a request gave it: what phases
    /// started by this call count their weeks in. Else the last phases'.
    pub utc_offset_seconds: i32,
    /// Whether this call may write what only an app from 26.52.4 on reads
    /// (a set's pace, interval and style, a kept change, bands): the server
    /// says so once `MIN_APP_VERSION` lets no older app in. Accepting a
    /// change and keeping what a programme holds never ask.
    pub set_options: bool,
    /// Every app reads a change taken back (`ChangeReverted`): one may be
    /// written.
    pub revert_changes: bool,
    pub event_id: String,
    /// What this call recorded, for the host to store and sync.
    pub events: Vec<Event>,
}

/// The id of the event [`Call::mark_small`] records for a call whose first
/// event takes `event_id`.
fn marker_id(event_id: &str) -> String {
    derived_id(&format!("{event_id}:small"), 0)
}

/// Who set a program from the app.
pub const AUTHOR_APP: &str = "app";

impl<'a> Call<'a> {
    pub fn view(&self) -> View<'_> {
        View::new(self.account, self.now_ms)
    }

    pub fn new(account: &'a mut Account, now_ms: i64, event_id: impl Into<String>) -> Self {
        let utc_offset_seconds = account
            .phase_start
            .as_ref()
            .map_or(0, |p| p.started.utc_offset_seconds);
        Self {
            account,
            set_options: true,
            revert_changes: true,
            now_ms,
            utc_offset_seconds,
            event_id: event_id.into(),
            events: Vec::new(),
        }
    }

    /// The id the next event this call records takes.
    fn next_event_id(&self) -> String {
        // Never moved by the marker: a workout is called by its start's.
        match self.events.iter().filter(|e| !self.is_marker(e)).count() {
            0 => self.event_id.clone(),
            n => derived_id(&self.event_id, n),
        }
    }

    fn is_marker(&self, event: &Event) -> bool {
        event.id == marker_id(&self.event_id)
    }

    /// Before the first event of an account that counts by small muscles only
    /// because this build does: one that says so by itself. Without it an app
    /// from before the switch, or a server gone back to that build, reads
    /// what comes after against the old programme and drops what it can't
    /// place: a workout of a lift it lacks, a programme, every set of either.
    fn mark_small(&mut self) -> Result<(), CoreError> {
        let marker = Event {
            seq: 0,
            id: marker_id(&self.event_id),
            at_ms: self.now_ms,
            fact: Fact::MuscleGroupsOrdered(MuscleGroupsOrdered::default()),
        };
        self.account.apply(&marker)?;
        self.events.push(marker);
        Ok(())
    }

    /// Record one fact: applied to the account and kept, or (on an error)
    /// neither. Returns the event's id. It has no place in the account's
    /// history until the server gives it one. One that would not read back
    /// once stored (a NaN or infinite number in it) is refused.
    fn record(&mut self, fact: Fact) -> Result<String, CoreError> {
        let id = self.next_event_id();
        let event = Event {
            seq: 0,
            id: id.clone(),
            at_ms: self.now_ms,
            fact,
        };
        if !event.reads_back() {
            return Err(CoreError::InvalidArgument(
                "A number in it can't be stored".into(),
            ));
        }
        if self.account.too_new_for(&event.fact) {
            return Err(CoreError::FailedPrecondition(
                "Small muscles aren't counted yet".into(),
            ));
        }
        if self.account.program.small() && !self.account.edited_small && !event.fact.marks_small() {
            let before = self.account.clone();
            self.mark_small()?;
            if let Err(e) = self.account.apply(&event) {
                *self.account = before;
                self.events.pop();
                return Err(e);
            }
        } else {
            self.account.apply(&event)?;
        }
        self.events.push(event);
        Ok(id)
    }

    fn mutate(&mut self, mutation: workout_mutation::Mutation) -> Result<String, CoreError> {
        let mut fact = workout_fact(mutation, self.now_ms);
        self.check(&fact)?;
        if let Fact::WorkoutEnded(ended) = &mut fact {
            if let Some(record) = self.account.workout(&ended.workout_id) {
                ended.ended_at_ms = trimmed_end(record, ended.ended_at_ms);
            }
        }
        self.record(fact)
    }

    /// Refuse a change to a workout the fold would take but that must not
    /// be written: a done set with negative reps or a negative or
    /// non-finite weight, or the undo of a rung whose append was lifted
    /// (done again, it would append twice). Stored facts fold as they
    /// always have.
    fn check(&self, fact: &Fact) -> Result<(), CoreError> {
        match fact {
            Fact::ExercisesAdded(r) if r.decisions.is_empty() => {
                Err(CoreError::InvalidArgument("Lifts are added planned".into()))
            }
            Fact::SetCompleted(r) if r.actual_reps < 0 => {
                Err(CoreError::InvalidArgument("Reps must be at least 0".into()))
            }
            Fact::SetCompleted(r) if !(r.actual_weight.is_finite() && r.actual_weight >= 0.0) => {
                Err(CoreError::InvalidArgument("Weight out of range".into()))
            }
            Fact::SetUndone(r)
                if self
                    .account
                    .workout(&r.workout_id)
                    .is_some_and(|w| rung_append_lifted(w, &r.completed_set_id)) =>
            {
                Err(CoreError::FailedPrecondition(
                    "Undo the sets this rung added first".into(),
                ))
            }
            // Two workouts may not come to share a name. A rule of new
            // writes, not of the fold: an account from before it may hold
            // such a pair.
            Fact::ProgramEdited(e) => {
                let before = &self.account.program;
                let after = crate::account::edited_program(before, &e.edit)?;
                match program::names_doubled(before, &after).into_iter().next() {
                    Some(p) => Err(CoreError::InvalidArgument(p.message)),
                    None => Ok(()),
                }
            }
            _ => Ok(()),
        }
    }

    /// Sign-up: the unit, then — the first time, while the program has no
    /// workouts — the library entries chosen (the defaults when none are)
    /// as the rotation. Starting weights come from the body figure the
    /// person picks (`calibration.typical_start_lb`), so it records none.
    pub fn complete_onboarding(
        &mut self,
        req: CompleteOnboardingRequest,
    ) -> Result<CompleteOnboardingResponse, CoreError> {
        let first = self.account.program.workouts.is_empty();
        let entries: Vec<LibraryTemplate> = if req.library_ids.is_empty() {
            crate::template_library::library()
                .iter()
                .filter(|e| e.is_default)
                .cloned()
                .collect()
        } else {
            library_entries(&req.library_ids)?
        };
        let event_id = self.next_event_id();
        let workouts = if first {
            entries
                .iter()
                .enumerate()
                .map(|(n, entry)| library_copy(entry, true, &event_id, n))
                .collect()
        } else {
            Vec::new()
        };
        self.record(Fact::Onboarded(Onboarded {
            unit: req.unit,
            starting_weights: Vec::new(),
            workouts,
        }))?;
        // The workouts picked are a plan with rules of its own (StrongLifts'
        // 5×5): those are how its lifts go.
        if first {
            let ids: Vec<String> = entries.iter().map(|e| e.id.clone()).collect();
            if let Some(plan) = crate::template_library::plan_of(&ids) {
                self.take_plan_rules(&plan.id, &plan.name)?;
            }
        }
        Ok(CompleteOnboardingResponse {})
    }

    // ── Settings ──

    pub fn update_setting(
        &mut self,
        req: UpdateSettingRequest,
    ) -> Result<UpdateSettingResponse, CoreError> {
        let setting = req
            .setting
            .ok_or_else(|| CoreError::InvalidArgument("setting is required".into()))?;
        if let Some(user_setting::Setting::FoodUnit(food)) = &setting.setting {
            if !crate::foods::knows(&food.key) {
                return Err(CoreError::InvalidArgument(format!(
                    "no food {:?} to count in",
                    food.key
                )));
            }
        }
        if let Some(user_setting::Setting::BodyFigure(body)) = &setting.setting {
            if !body.figure.is_empty()
                || !(0.0..=1.0).contains(&body.mix)
                || !(-1.0..=1.0).contains(&body.cake)
            {
                return Err(CoreError::InvalidArgument(format!(
                    "a body is from 0 to 1 and its cake from -1 to 1, not {:?} {} {}",
                    body.figure, body.mix, body.cake
                )));
            }
        }
        self.record(Fact::SettingUpdated(SettingUpdated {
            setting: Some(setting),
        }))?;
        Ok(UpdateSettingResponse {})
    }
}

/// The account, read: every query the app makes. Nothing here changes it.
#[derive(Clone, Copy)]
pub struct View<'a> {
    pub account: &'a Account,
    pub now_ms: i64,
}

impl<'a> View<'a> {
    pub fn new(account: &'a Account, now_ms: i64) -> Self {
        Self { account, now_ms }
    }

    fn program(&self) -> &'a Program {
        &self.account.program
    }

    pub fn get_settings(&self) -> GetSettingsResponse {
        // The barbell always, set or not: the app draws the one the plan
        // is worked out on.
        let bar = self.program().equipment.plates.bar;
        let barbell = user_setting::Setting::Barbell(BarbellConfig {
            lb: bar.lb,
            kg: bar.kg,
        });
        let mut settings = self.account.settings.clone();
        settings.retain(|s| !matches!(s.setting, Some(user_setting::Setting::Barbell(_))));
        settings.push(UserSetting {
            setting: Some(barbell),
        });
        GetSettingsResponse { settings }
    }

    /// The foods a total can be counted in, the default first, and the one
    /// this account's are counted in.
    pub fn list_foods(&self) -> ListFoodsResponse {
        ListFoodsResponse {
            foods: crate::foods::foods(),
            current: Some(self.account.food()),
        }
    }

    /// The offset days are counted in: the phases', else UTC.
    fn utc_offset(&self) -> i32 {
        self.account
            .phase_start
            .as_ref()
            .map_or(0, |p| p.started.utc_offset_seconds)
    }
}

/// Answer one RPC by name, request and response as proto bytes. Methods are
/// the gRPC method names (`"StartWorkout"`, `"GetHome"`, …).
pub fn call(call: &mut Call, method: &str, request: &[u8]) -> Result<Vec<u8>, CoreError> {
    fn decode<T: Message + Default>(bytes: &[u8]) -> Result<T, CoreError> {
        T::decode(bytes).map_err(|e| CoreError::InvalidArgument(format!("bad request: {e}")))
    }
    macro_rules! routes {
        (
            writes { $($w:literal => $wf:ident,)* }
            reads { $($r:literal => $rf:ident,)* }
            plain { $($p:literal => $pf:ident,)* }
        ) => {
            match method {
                $($w => call.$wf(decode(request)?)?.encode_to_vec(),)*
                $($r => call.view().$rf(decode(request)?)?.encode_to_vec(),)*
                $($p => call.view().$pf().encode_to_vec(),)*
                _ => return Err(CoreError::InvalidArgument(format!("unknown method {method:?}"))),
            }
        };
    }
    Ok(routes! {
        writes {
            "StartWorkout" => start_workout,
            "EndWorkout" => end_workout,
            "DiscardWorkout" => discard_workout,
            "AppendWorkoutMutations" => append_workout_mutations,
            "EditLive" => edit_live,
            "RevertChange" => revert_change,
            "MatchProgram" => match_program,
            "SaveTemplate" => save_template,
            "DeleteTemplate" => delete_template,
            "ReorderTemplates" => reorder_templates,
            "SetOverride" => set_override,
            "CompleteOnboarding" => complete_onboarding,
            "AddLibraryTemplates" => add_library_templates,
            "ApplyLibraryPlan" => apply_library_plan,
            "UpdateSetting" => update_setting,
            "ImportHistory" => import_history,
            "ImportFile" => import_file,
            "SetProgram" => set_program,
            "ResetProgram" => reset_program,
            "AnswerChange" => answer_change,
            "RecordBodyWeight" => record_body_weight,
            "AddBodyMeasure" => add_body_measure,
            "EditBodyMeasure" => edit_body_measure,
            "RemoveBodyMeasure" => remove_body_measure,
            "RecordMeasurements" => record_measurements,
            "SortExercise" => sort_exercise,
            "StartPhase" => start_phase,
            "EditProgram" => edit_program,
        }
        reads {
            "GetWorkout" => get_workout,
            "PreviewAdjustExercise" => preview_adjust_exercise,
            "GetWorkoutHeartRate" => get_workout_heart_rate,
            "GetWorkoutFile" => get_workout_file,
            "GetAchievementsWon" => get_achievements_won,
            "GetYear" => get_year,
            "GetHome" => get_home,
            "GetTemplatePlan" => get_template_plan,
            "GetProgramVersion" => get_program_version,
            "ValidateProgram" => validate_program,
            "PreviewImport" => preview_import,
            "ListExerciseNotes" => list_exercise_notes,
            "ListExercises" => list_exercises_as,
            "SearchExercises" => search_exercises,
            "GetExercise" => get_exercise,
            "ListMuscles" => list_muscles,
            "GetMuscleGroup" => get_muscle_group,
        }
        plain {
            "GetActiveWorkout" => get_active_workout,
            "ListWorkoutSummaries" => list_workout_summaries,
            "GetExerciseProgress" => get_exercise_progress,
            "ListTemplateLibrary" => list_template_library,
            "GetSettings" => get_settings,
            "ListFoods" => list_foods,
            "GetProgram" => get_program,
            "GetChanges" => get_changes,
            "GetBodyWeight" => get_body_weight,
            "GetBodyMeasures" => get_body_measures,
        }
    })
}

fn first_error(problems: &[Problem]) -> String {
    problems
        .iter()
        .find(|p| p.error)
        .map(|p| format!("{}: {}", p.path, p.message))
        .unwrap_or_default()
}
