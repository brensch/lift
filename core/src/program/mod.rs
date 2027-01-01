//! The program: every rule that decides what a lift is given, as one JSON
//! document the account holds (`docs/plans/programs-as-config.md`).
//!
//! The exercises (what each one is, how it loads, what it trains, and its
//! usual settings), the workouts (the templates, which are the rotation,
//! and how each does its lifts), the phases (stretches of weeks that change
//! settings while they run), the settings every lift starts from, and every number
//! the planner reads — the estimate, time off, the costs of a workout's parts, the
//! warmup ladder, the calibration ramp, weekly volume, recovery, the
//! rotation check, the equipment's steps and plates — are read from here.
//! None of it is a constant in the code.
//!
//! The built-in rules are `programs/default.json`, compiled in. A program
//! is set by a `ProgramSet` event and is the latest word until the next. A
//! workout records the program it was planned under, so its sets fold the
//! same whatever is set after it.
//!
//! [GUIDE] (`programs/GUIDE.md`) describes the document for whoever writes
//! one; [validate] checks a draft and names the path of each problem.

use std::collections::{BTreeMap, BTreeSet};
use std::fmt;
use std::ops::Deref;
use std::sync::{Arc, OnceLock};

use serde::{Deserialize, Serialize};

use crate::pb::EquipmentKind;
use crate::weight_units::AppWeightUnit;

pub mod adopt;
pub mod before;
pub mod catalogue;
mod corrections;
pub mod edit;
mod exercise_edits;
mod exercises;
pub mod fields;
pub mod formula;
mod kit;
mod loading;
pub mod search;
mod settings;
pub mod stored;
mod validate;

pub use adopt::{adopt, keep_lifts, under_rules_of};
pub use exercise_edits::{ExerciseChange, MAX_EXERCISE_JSON_BYTES};
pub use exercises::Exercises;
pub use kit::{Held, Kit};
pub use settings::{
    AnswerSteps, Answers, Context, Defaults, Deload, Phase, Reps, Resolved, Settings,
};

pub use validate::{
    check, check_folded, name_key, names_doubled, not_yet_small, same_name, valid_key, validate,
    validate_for, validate_for_account, Problem,
};

/// The schema of a program whose exercises work small muscles: it holds
/// the person's own exercises and what they changed of the built-in ones,
/// and no muscle groups, which are the account's (`crate::muscles`).
pub const SCHEMA: &str = "schlift.program/v3";

/// The schema before: every exercise whole, built-in ones too, each
/// counting for the muscle groups the program lists. Still read, and read
/// as the new one once an account counts by small muscles
/// ([`before::converted`]).
pub const SCHEMA_BEFORE: &str = "schlift.program/v2";

/// Whether every account counts by small muscles. Until every app out
/// there reads them, an account does so only once an event of the new kinds
/// says so (none is written while this is false), and all else is as it
/// was. True goes with a MIN_APP_VERSION of the first release to read them.
pub const SMALL_MUSCLES: bool = cfg!(feature = "small-muscles");

thread_local! {
    static BUILT_WITH: std::cell::Cell<Option<bool>> = const { std::cell::Cell::new(None) };
}

/// [`SMALL_MUSCLES`], but while a [`BuiltWith`] says otherwise.
pub fn small_muscles() -> bool {
    BUILT_WITH
        .with(std::cell::Cell::get)
        .unwrap_or(SMALL_MUSCLES)
}

/// While it's held, this thread is a build whose `SMALL_MUSCLES` is what it
/// says. A phone and the server are seldom the same build, so what one
/// writes the other must read, both ways: the tests of that, and the dry run
/// of the switch, are what this is for.
#[must_use]
pub struct BuiltWith {
    was: Option<bool>,
    /// Of the thread it was made on.
    _here: std::marker::PhantomData<*const ()>,
}

impl BuiltWith {
    pub fn small_muscles(on: bool) -> Self {
        Self {
            was: BUILT_WITH.with(|b| b.replace(Some(on))),
            _here: std::marker::PhantomData,
        }
    }
}

impl Drop for BuiltWith {
    fn drop(&mut self) {
        BUILT_WITH.with(|b| b.set(self.was));
    }
}

/// The built-in program's notes since exercises say the muscles they work.
pub(crate) const NOTES: &str = "The built-in program. Every lift has an estimated max, walked \
    from its sessions; a lift's settings give its sets, reps, rest and warmups. Each lift says \
    how much of a set each muscle it works gets (its `trains`).";

/// The built-in program, as JSON.
pub const DEFAULT_JSON: &str = include_str!("../../programs/default.json");

/// What a program is and how to write one, for an assistant.
pub const GUIDE: &str = include_str!("../../programs/GUIDE.md");

/// `guide` as assistants read it: with what only an app from 26.52.4 on
/// reads (between `<!-- new -->` and `<!-- /new -->`) once every app is one
/// (`set_options`), else with what that replaces (`<!-- old -->`).
pub fn for_options(guide: &str, set_options: bool) -> String {
    marked(
        guide,
        if set_options {
            ("new", "old")
        } else {
            ("old", "new")
        },
    )
}

/// `guide` with what it says of muscles as an account counts them: by small
/// muscles (between `<!-- small -->` and `<!-- /small -->`), or by the
/// programme's own muscle groups (`<!-- groups -->`).
pub fn for_muscles(guide: &str, small: bool) -> String {
    let marks = if small {
        ("small", "groups")
    } else {
        ("groups", "small")
    };
    marked(guide, marks)
}

fn marked(guide: &str, (keep, drop): (&str, &str)) -> String {
    let mark = |line: &str, name: &str| line == format!("<!-- {name} -->");
    let mut out = String::with_capacity(guide.len());
    let mut dropping = false;
    for line in guide.lines() {
        if mark(line, drop) {
            dropping = true;
        } else if mark(line, &format!("/{drop}")) {
            dropping = false;
        } else if !dropping && !mark(line, keep) && !mark(line, &format!("/{keep}")) {
            out.push_str(line);
            out.push('\n');
        }
    }
    out
}

/// The app's words on good form for each built-in lift, by key.
const FORM_JSON: &str = include_str!("../../programs/form.json");

/// How to do `exercise` well: its own [`ExerciseDef::form`], else the
/// app's words for a built-in lift, else "".
pub fn form(exercise: &ExerciseDef) -> &str {
    static BUILTIN: std::sync::OnceLock<BTreeMap<String, String>> = std::sync::OnceLock::new();
    if !exercise.form.is_empty() {
        return &exercise.form;
    }
    BUILTIN
        .get_or_init(|| serde_json::from_str(FORM_JSON).expect("form.json reads"))
        .get(&exercise.key)
        .map_or("", String::as_str)
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Program {
    pub schema: String,
    pub name: String,
    /// Free text: who it is for and why it is the way it is.
    pub notes: String,
    /// Of a program of the schema before alone: the muscle groups it
    /// counts, in the order Home shows them.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub muscles: Vec<MuscleDef>,
    /// The person's own, and the built-in ones they changed; of the schema
    /// before, all of them. [`Program::exercise`] finds any.
    #[serde(default)]
    pub exercises: Exercises,
    /// The templates, in the user's order.
    pub workouts: Vec<WorkoutDef>,
    /// How Home picks the next workout from the rotation. Volume in a
    /// program from before it existed.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub next: Next,
    /// The least hours from starting one workout to the next being due:
    /// by `sequence`, when the next is due; by `volume`, never sooner than
    /// this, however rested the muscles. (`schedule` is due on its day.)
    /// Two days is left out when stored: a program from before the field
    /// stores as it did.
    #[serde(default = "two_days", skip_serializing_if = "is_two_days")]
    pub rest_hours: i64,
    /// For `next: schedule`, the workout (by id) each day of the week is
    /// for; a day not named is a rest day.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub schedule: BTreeMap<Weekday, String>,
    /// The settings every lift starts from (`settings`).
    pub defaults: Defaults,
    /// Stretches of training, in order and repeating, each changing
    /// settings while it runs. None: no phases.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub phases: Vec<Phase>,
    /// "Deload now" when no phase deloads.
    pub deload: Deload,
    /// By name; settings name the one a lift's sets are laid out by.
    /// `straight` needn't be written.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub schemes: BTreeMap<String, Scheme>,
    pub estimate: Estimate,
    /// The max cut for time away. The largest `days` reached applies.
    pub time_off: Vec<TimeOff>,
    /// Hand-set numbers that name no sets are held for this many.
    pub override_sets: i32,
    pub costs: CostDefaults,
    pub warmups: Warmups,
    pub calibration: Calibration,
    pub volume: Volume,
    pub recovery: Recovery,
    pub rotation_check: RotationCheck,
    /// The rest after an exercise's last set: the next thing is another lift.
    pub end_of_exercise_rest_seconds: i64,
    /// The rest between two lifts of a group within a round.
    #[serde(default = "transition", skip_serializing_if = "is_transition")]
    pub transition_seconds: i32,
    pub equipment: Equipment,
}

fn transition() -> i32 {
    15
}

fn is_transition(value: &i32) -> bool {
    crate::skips(*value == transition())
}

/// One exercise: what it is, how it loads and what it trains.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(try_from = "stored::StoredExercise")]
pub struct ExerciseDef {
    /// Lowercase letters, digits and underscores: how everything names it.
    /// Recorded on every set, so it never changes meaning.
    pub key: String,
    /// One of the app's (the catalogue has its key), not the person's own.
    /// Said, never told from the key: the app may come to have an exercise
    /// of a key someone's own has already.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub builtin: bool,
    pub name: String,
    pub short_name: String,
    pub equipment: EquipmentStyle,
    /// What is held where it loads as a dumbbell and isn't one. Of the
    /// schema of small muscles alone: an app from before can't read it.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub held: Held,
    /// A dumbbell lift done with one dumbbell (a goblet squat, a one-arm
    /// row), not a pair. Its weight is that dumbbell's either way: a pair's
    /// is each dumbbell's, so the app shows a pair's total as twice it.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub one_dumbbell: bool,
    /// Of the schema before: what one working set counts for each muscle
    /// group, by its key.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub weights: BTreeMap<String, f32>,
    /// What one working set counts for each small muscle it works, by the
    /// muscle's id ([`catalogue::Muscle`]): 1 is a whole set, 0.5 half of
    /// one, 0.25 a quarter.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub trains: BTreeMap<String, f32>,
    /// Its usual settings, over the programme's `defaults`.
    #[serde(default, skip_serializing_if = "Settings::is_empty")]
    pub settings: Settings,
    /// A plain description, for a lift the app has no picture of.
    pub description: String,
    /// How to do it well, in a few short cues: the lift's info sheet. Empty
    /// for a built-in lift means the app's own words for it ([`form`]).
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub form: String,
    /// What its number counts: reps, or seconds (a plank), or metres (a
    /// carry). Reps in a program from before it existed.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub measure: Measure,
    /// The number is for each side.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub per_side: bool,
    /// A cue shown with its sets ("3-1-1"), or "".
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub tempo: String,
    /// Made by an import for an exercise none of the lifts was, and not yet
    /// looked at: the person, or their assistant, says whether it is one of
    /// the other lifts or a lift of its own (`Call::sort_exercise`).
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub unsorted: bool,
    /// What other apps' exports called it, learned when an import's lift
    /// was sorted into it or picked for one: the next import of any of
    /// these names is this lift.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub also_called: Vec<String>,
    /// The same movement made easier, and harder: the lifts a workout offers
    /// to swap it for first. "" for none.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub easier: String,
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub harder: String,
}

/// What a lift's number counts.
#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq, Default)]
#[serde(rename_all = "snake_case")]
pub enum Measure {
    #[default]
    Reps,
    Seconds,
    Metres,
}

impl Measure {
    pub fn from_proto(measure: crate::pb::Measure) -> Self {
        match measure {
            crate::pb::Measure::Unspecified => Measure::Reps,
            crate::pb::Measure::Seconds => Measure::Seconds,
            crate::pb::Measure::Metres => Measure::Metres,
        }
    }

    pub fn to_proto(self) -> crate::pb::Measure {
        match self {
            Measure::Reps => crate::pb::Measure::Unspecified,
            Measure::Seconds => crate::pb::Measure::Seconds,
            Measure::Metres => crate::pb::Measure::Metres,
        }
    }
}

/// How a lift's sets are laid out from what its rule decides (sets, reps,
/// weight): a few steps, each some sets of one role. See the guide's
/// `schemes`.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Scheme {
    /// The scheme (or `straight`) it was made from when a change in a
    /// workout was kept: sessions done either way are one way of doing the
    /// lift, so its progression carries on. Never one with a `like` itself.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub like: String,
    pub steps: Vec<Step>,
}

/// One step of a scheme.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Step {
    pub role: Role,
    /// A number of sets, or `"rest"`: the rule's sets less the numbered
    /// main steps'.
    pub count: StepCount,
    /// The number for each set; none: the rule's.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub reps: Option<i32>,
    /// Of the working weight; for a drop, of the set before it.
    #[serde(default = "one", skip_serializing_if = "is_one")]
    pub fraction: f32,
    /// After each set; none: the lift's rest (a drop's: none).
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub rest_seconds: Option<i32>,
    /// EMOM: the next set starts this long after this one started.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub every_seconds: Option<i32>,
    /// What missing one of its sets changes for the rest of the lift.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub on_miss: Option<OnMiss>,
    /// What its number counts, where it isn't the lift's own.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub measure: Option<Measure>,
    /// Its pace, in place of the lift's; 0 for none.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub rep_seconds: Option<f32>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub style: Option<Style>,
}

impl Step {
    /// Its sets say nothing of the strength of a lift counted in `measure`:
    /// counted another way, or pulses.
    pub fn says_nothing(&self, measure: Measure) -> bool {
        self.measure.is_some_and(|m| m != measure) || self.style == Some(Style::Pulse)
    }
}

/// How a set's reps are done, where they aren't whole ones.
#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
pub enum Style {
    /// Short reps at one end of the movement: they say nothing of strength.
    Pulse,
    OneAndQuarter,
}

impl Style {
    pub fn to_proto(self) -> crate::pb::SetStyle {
        match self {
            Style::Pulse => crate::pb::SetStyle::Pulse,
            Style::OneAndQuarter => crate::pb::SetStyle::OneAndQuarter,
        }
    }
}

/// What a set missed (logged short of its target) changes for the rest of
/// its lift that workout; put back to every rep, it's taken back.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
pub struct OnMiss {
    /// The rest after the missed set, over the step's.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub rest_seconds: Option<i32>,
    /// The lift's sets still to do, at this share of their weight.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub fraction: Option<f32>,
    /// The lift's sets still to do are dropped.
    #[serde(default, skip_serializing_if = "std::ops::Not::not")]
    pub stop: bool,
}

fn one() -> f32 {
    1.0
}

fn is_one(value: &f32) -> bool {
    crate::skips(*value == one())
}

/// A set's role in its lift.
#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
pub enum Role {
    Working,
    Top,
    Backoff,
    /// As many reps as they can: its reps are the fewest that count as hit.
    Amrap,
    Drop,
    Mini,
}

impl Role {
    /// Working, top, back-off and as-many-as-you-can sets: what the rule's sets count, and what
    /// says whether the session was hit.
    pub fn is_main(self) -> bool {
        matches!(
            self,
            Role::Working | Role::Top | Role::Backoff | Role::Amrap
        )
    }

    pub fn to_proto(self) -> crate::pb::SetRole {
        match self {
            Role::Working => crate::pb::SetRole::Unspecified,
            Role::Top => crate::pb::SetRole::Top,
            Role::Backoff => crate::pb::SetRole::Backoff,
            Role::Amrap => crate::pb::SetRole::Amrap,
            Role::Drop => crate::pb::SetRole::Drop,
            Role::Mini => crate::pb::SetRole::Mini,
        }
    }
}

/// A step's count: a number, or the word `rest`.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(untagged, expecting = "a count of sets, like 3, or the word \"rest\"")]
pub enum StepCount {
    Sets(i32),
    Word(String),
}

impl StepCount {
    pub fn is_rest(&self) -> bool {
        matches!(self, StepCount::Word(w) if w == "rest")
    }
}

/// A group of a workout's lifts whose sets alternate: a superset (two) or
/// a circuit (more).
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct GroupDef {
    pub exercises: Vec<String>,
    /// After a round; none: the last lift's own rest.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub rest_seconds: Option<i32>,
}

/// One of the program's workouts: an ordered list of exercises.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct WorkoutDef {
    /// Stable: a finished workout names the one it came from.
    pub id: String,
    pub name: String,
    pub exercises: Vec<String>,
    /// In the rotation the suggestion picks from; otherwise a reserve.
    pub rotation: bool,
    pub notes: String,
    /// Lifts whose sets alternate (supersets, circuits). None in a program
    /// from before it existed.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub groups: Vec<GroupDef>,
    /// Lifts this workout does its own way, by key: over their usual
    /// settings and the phase's.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub lifts: BTreeMap<String, Settings>,
    /// For every lift in it, under `lifts` and a running phase's.
    #[serde(default, skip_serializing_if = "Settings::is_empty")]
    pub settings: Settings,
}

/// The scheme every lift had before schemes: the rule's sets, identical.
pub const STRAIGHT: &str = "straight";

/// The longest hint, in characters: a line or two under the lift's name.
pub const MAX_HINT: usize = 140;

fn one_step() -> i32 {
    1
}

fn is_one_step(value: &i32) -> bool {
    crate::skips(*value == one_step())
}

/// How a lift moves from one session to the next. Its sets and reps are
/// the lift's settings; see the guide.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum Progression {
    /// The walk: an estimated max from every session, the settings' rep
    /// range.
    EstimatedMax,
    /// The same weight every time, at the low end of the reps.
    Fixed { weight_lb: f32 },
    /// The low end of the reps; heavier by `increment_lb` (0: the
    /// equipment's step) after a session with every rep hit; after
    /// `deload_after_fails` sessions in a row with a rep missed (0: never),
    /// `deload_factor` of the weight.
    Linear {
        increment_lb: f32,
        deload_after_fails: i32,
        deload_factor: f32,
    },
    /// Reps climb by `rep_step` a session (every rep hit) through the
    /// range; past the top, heavier by `increment_lb` (0: the equipment's
    /// step) and back to the bottom.
    Double {
        increment_lb: f32,
        /// How many reps (or seconds, or metres) a session climbs by.
        #[serde(default = "one_step", skip_serializing_if = "is_one_step")]
        rep_step: i32,
    },
    /// One step a session, round and round: sets × reps at a fraction of
    /// the estimated max.
    Cycle { steps: Vec<CycleStep> },
    /// The program's own expressions.
    Formula(Formula),
    /// The settings' sets × reps at this fraction of the estimated max:
    /// it follows the max and moves it only on more than it asked.
    PercentOfMax { fraction: f32 },
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct CycleStep {
    pub sets: i32,
    pub reps: i32,
    pub fraction: f32,
}

/// A progression written as expressions (`formula.rs`).
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Formula {
    /// Names the other expressions can use, in any order (no cycles).
    #[serde(rename = "let")]
    pub lets: BTreeMap<String, String>,
    /// None: the settings' sets.
    pub sets: Option<String>,
    pub reps: String,
    /// Pounds; snapped to what loads.
    pub weight: String,
    /// None: the settings' rest.
    pub rest_seconds: Option<String>,
    /// Shown beside the plan.
    pub note: String,
}

impl Progression {
    pub fn kind(&self) -> &'static str {
        match self {
            Progression::EstimatedMax => "estimated_max",
            Progression::Fixed { .. } => "fixed",
            Progression::Linear { .. } => "linear",
            Progression::Double { .. } => "double",
            Progression::Cycle { .. } => "cycle",
            Progression::Formula(_) => "formula",
            Progression::PercentOfMax { .. } => "percent_of_max",
        }
    }

    /// Whether a lift never done finds its max with the calibration ramp
    /// first: every rule but `fixed`, which knows its weight.
    pub fn ramps(&self) -> bool {
        !matches!(self, Progression::Fixed { .. })
    }
}

/// The Epley estimate the walk reads every set with:
/// `max = weight × (1 + (reps + reserve + fatigue × (set − 1)) / divisor)`.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Estimate {
    pub divisor: f32,
    /// Reps in reserve a set that hit its target is counted with.
    pub reserve_when_hit: f32,
    /// Reps of fatigue counted for each set before this one.
    pub fatigue_per_set: f32,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct TimeOff {
    pub days: i64,
    pub factor: f32,
}

/// What a workout's parts cost until the user's own timings are learned.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct CostDefaults {
    pub set_seconds: f32,
    pub warmup_seconds: f32,
    pub between_seconds: f32,
    pub learn_window_days: i64,
    pub learn_samples: usize,
    pub learn_min_set_seconds: f32,
    pub learn_min_gap_seconds: f32,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Warmups {
    /// Fractions of the working weight, lightest first.
    pub ladder: Vec<WarmupStep>,
    pub rest_seconds: i32,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct WarmupStep {
    pub fraction: f32,
    pub reps: i32,
}

/// The ramp a loaded lift never done finds its max with.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Calibration {
    pub reps: i32,
    pub rest_seconds: i32,
    /// The first rung, as a fraction of the starting weight.
    pub start_fraction: f32,
    /// Each rung climbs by at least this factor (and one equipment step).
    pub rung_factor: f32,
    pub max_rungs: usize,
    /// A rung with fewer reps was too heavy to say anything.
    pub too_heavy_reps: i32,
    /// A too-heavy rung's next rung is this fraction of it.
    pub step_down: f32,
    /// A typed jump is at most this many times the rung.
    pub max_jump_fraction: f32,
    /// The reps in reserve each answer to "how many more?" counts.
    pub reserve_zero_to_one: f32,
    pub reserve_two_to_four: f32,
    pub reserve_five_plus: f32,
    /// After a rung answered "5+", the next is at least this much heavier,
    /// until a rung falls short; from there none climbs back to one that
    /// did. 1: neither, as every ramp before 26.52.4.
    #[serde(default = "one", skip_serializing_if = "is_one")]
    pub five_plus_factor: f32,
    /// The starting weight of a lift the person has none for, by body
    /// figure (`"m"`, `"f"`) then lift, in pounds: what a typical
    /// beginner-to-casual lifter works sets of five with. The ramp starts
    /// at `start_fraction` of it.
    #[serde(
        default = "typical_start_lb",
        skip_serializing_if = "is_typical_start_lb"
    )]
    pub typical_start_lb: BTreeMap<String, BTreeMap<String, f32>>,
}

/// The built-in typical starting weights, in pounds: sets of five a
/// beginner-to-casual lifter of each figure works with, a few months in
/// (roughly half of the "novice" standards for an average body weight,
/// rounded to the plates). The ramp opens at `start_fraction` of these and
/// climbs, so they only need to be in the right neighbourhood: under for
/// most people rather than over.
pub const TYPICAL_START_LB: [(&str, [(&str, f32); 5]); 2] = [
    (
        "m",
        [
            ("squat", 135.0),
            ("bench_press", 115.0),
            ("barbell_row", 95.0),
            ("overhead_press", 75.0),
            ("deadlift", 155.0),
        ],
    ),
    (
        "f",
        [
            ("squat", 75.0),
            ("bench_press", 55.0),
            ("barbell_row", 55.0),
            ("overhead_press", 45.0),
            ("deadlift", 95.0),
        ],
    ),
];

fn typical_start_lb() -> BTreeMap<String, BTreeMap<String, f32>> {
    TYPICAL_START_LB
        .iter()
        .map(|(figure, lifts)| {
            (
                figure.to_string(),
                lifts.iter().map(|(ex, lb)| (ex.to_string(), *lb)).collect(),
            )
        })
        .collect()
}

fn is_typical_start_lb(v: &BTreeMap<String, BTreeMap<String, f32>>) -> bool {
    crate::skips(*v == typical_start_lb())
}

impl Calibration {
    /// These rules with a ramp a strong lifter doesn't run out of: longer
    /// steps after "5+", and more rungs. Rules someone changed are theirs.
    pub fn stronger(&self) -> Calibration {
        let usual = &Program::builtin().calibration;
        if (self.rung_factor, self.max_rungs, self.five_plus_factor)
            != (usual.rung_factor, usual.max_rungs, 1.0)
        {
            return self.clone();
        }
        Calibration {
            five_plus_factor: 1.35,
            max_rungs: 8,
            ..self.clone()
        }
    }

    /// The typical starting weight of `exercise` for a body `mix` of the way
    /// from F to M: as far between the program's two. Where it has only one,
    /// that is for the bodies nearer to it.
    pub fn typical_start(&self, mix: f32, exercise: &str) -> Option<f32> {
        let of = |figure: &str| self.typical_start_lb.get(figure)?.get(exercise).copied();
        match (of("m"), of("f")) {
            (Some(m), Some(f)) => Some(f * (1.0 - mix) + m * mix),
            (m, f) => {
                if mix > 0.5 {
                    m
                } else {
                    f
                }
            }
        }
    }
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Volume {
    pub window_days: i64,
    pub target_low: i32,
    pub target_high: i32,
    /// A template within this fraction of the best score is tied with it.
    pub tie_fraction: f32,
    /// What a drop or mini set counts toward a muscle's week, of a set.
    #[serde(default = "half", skip_serializing_if = "is_half")]
    pub partial_credit: f32,
}

fn half() -> f32 {
    0.5
}

/// One muscle's own weekly band, in sets.
#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
pub struct Band {
    pub low: i32,
    pub high: i32,
}

/// How Home picks the next workout from the rotation.
#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq, Default)]
#[serde(rename_all = "snake_case")]
pub enum Next {
    /// The workout whose rested muscles are furthest behind the week's
    /// targets.
    #[default]
    Volume,
    /// The rotation in its order: the one after the last one started.
    Sequence,
    /// By day of the week, from `schedule`.
    Schedule,
}

/// A day of the week, in the person's own time.
#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
#[serde(rename_all = "snake_case")]
pub enum Weekday {
    Mon,
    Tue,
    Wed,
    Thu,
    Fri,
    Sat,
    Sun,
}

impl Weekday {
    pub const ALL: [Weekday; 7] = [
        Weekday::Mon,
        Weekday::Tue,
        Weekday::Wed,
        Weekday::Thu,
        Weekday::Fri,
        Weekday::Sat,
        Weekday::Sun,
    ];

    /// Monday 0 to Sunday 6.
    pub fn index(self) -> usize {
        self as usize
    }

    /// The day unix ms `at_ms` falls on, `utc_offset` seconds east of UTC.
    pub fn of(at_ms: i64, utc_offset: i64) -> Weekday {
        // 1 January 1970 was a Thursday.
        let day = (at_ms + utc_offset * 1000).div_euclid(86_400_000);
        Weekday::ALL[(day + 3).rem_euclid(7) as usize]
    }
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Recovery {
    /// A muscle without its own `recovery_hours` takes this.
    pub default_hours: i64,
    /// Small muscles, by id, that take other hours than the app's.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub hours: BTreeMap<String, i64>,
    /// A workout tires a small muscle (starts its recovery) when it gave it
    /// at least this many sets, counted as the week counts them.
    #[serde(default = "two_sets", skip_serializing_if = "is_two_sets")]
    pub min_sets: f32,
    /// A set tires a muscle (starts its recovery) when it counts at least
    /// this much of a set for it: a lift's main muscles, not the ones it
    /// barely uses.
    #[serde(default = "half", skip_serializing_if = "is_half")]
    pub min_credit: f32,
}

fn two_sets() -> f32 {
    2.0
}

fn is_two_sets(sets: &f32) -> bool {
    crate::skips(*sets == two_sets())
}

/// A program from before `rest_hours`: two days, a three-a-week rhythm.
fn two_days() -> i64 {
    48
}

fn is_two_days(hours: &i64) -> bool {
    crate::skips(*hours == two_days())
}

fn is_half(v: &f32) -> bool {
    *v == 0.5
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct RotationCheck {
    pub sets_per_lift: f32,
    pub overlap_fraction: f32,
}

/// Per kind of equipment, what a lift never done opens at and the step its
/// weights snap to and climb by; and the bar and plates barbells load.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Equipment {
    pub barbell: Loading,
    pub dumbbell: Loading,
    pub machine: Loading,
    pub cable: Loading,
    pub bodyweight: Loading,
    pub plates: Plates,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Loading {
    /// None: the empty bar.
    pub opener: Option<PerUnit>,
    pub step: PerUnit,
}

/// The bar and the plates on hand, each in its unit's own scale.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Plates {
    pub bar: PerUnit,
    /// Heaviest first.
    pub lb: Vec<f32>,
    pub kg: Vec<f32>,
}

impl Plates {
    pub fn bar(&self, unit: AppWeightUnit) -> f32 {
        self.bar.get(unit)
    }

    pub fn plates(&self, unit: AppWeightUnit) -> &[f32] {
        match unit {
            AppWeightUnit::Lb => &self.lb,
            AppWeightUnit::Kg => &self.kg,
        }
    }
}

#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq)]
pub struct PerUnit {
    pub lb: f32,
    pub kg: f32,
}

impl PerUnit {
    pub fn get(&self, unit: AppWeightUnit) -> f32 {
        match unit {
            AppWeightUnit::Lb => self.lb,
            AppWeightUnit::Kg => self.kg,
        }
    }
}

#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
#[serde(rename_all = "snake_case")]
pub enum EquipmentStyle {
    Barbell,
    Dumbbell,
    Machine,
    Cable,
    Bodyweight,
    /// A resistance band: no weight to load, so like bodyweight it goes up
    /// in reps.
    Band,
}

impl EquipmentStyle {
    /// None for one that says none.
    pub fn from_proto(kind: i32) -> Option<EquipmentStyle> {
        use EquipmentStyle::{Band, Barbell, Bodyweight, Cable, Dumbbell, Machine};
        [Barbell, Dumbbell, Machine, Cable, Bodyweight, Band]
            .into_iter()
            .find(|style| style.to_proto() as i32 == kind)
    }

    pub fn to_proto(self) -> EquipmentKind {
        match self {
            EquipmentStyle::Barbell => EquipmentKind::Barbell,
            EquipmentStyle::Dumbbell => EquipmentKind::Dumbbell,
            EquipmentStyle::Machine => EquipmentKind::Machine,
            EquipmentStyle::Cable => EquipmentKind::Cable,
            EquipmentStyle::Bodyweight => EquipmentKind::Bodyweight,
            EquipmentStyle::Band => EquipmentKind::Band,
        }
    }
}

/// Where on the body a muscle is: how the exercise picker groups lifts.
#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
#[serde(rename_all = "snake_case")]
pub enum Region {
    Chest,
    Back,
    Shoulders,
    Arms,
    Legs,
    Glutes,
    Core,
}

impl Region {
    pub fn key(self) -> &'static str {
        match self {
            Region::Chest => "chest",
            Region::Back => "back",
            Region::Shoulders => "shoulders",
            Region::Arms => "arms",
            Region::Legs => "legs",
            Region::Glutes => "glutes",
            Region::Core => "core",
        }
    }
}

/// One muscle the program counts: its weekly sets against a band, and its
/// recovery after a workout that trained it.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(from = "StoredMuscle", into = "StoredMuscle")]
pub struct MuscleDef {
    /// Lowercase letters, digits and underscores: how exercises' weights
    /// name it. Never changes meaning.
    pub key: String,
    /// A built-in muscle's are the built-in program's, unless the person
    /// named it: only theirs is stored ([StoredMuscle]).
    pub name: String,
    /// What Home's volume rows show.
    pub short_name: String,
    pub region: Region,
    /// Counted on Home and by the suggestion. One not tracked is still
    /// trained, and still recovers, but nothing aims at it.
    pub tracked: bool,
    /// None: `recovery.default_hours`.
    pub recovery_hours: Option<i64>,
    /// Its weekly band in sets. None: `volume.target_low`–`target_high`.
    pub target: Option<Band>,
}

/// A muscle as stored: a built-in muscle's names only when the person gave
/// it others, so renaming one in the built-in program renames it in every
/// program that didn't.
#[derive(Serialize, Deserialize)]
struct StoredMuscle {
    key: String,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    name: String,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    short_name: String,
    region: Region,
    #[serde(default = "yes", skip_serializing_if = "is_yes")]
    tracked: bool,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    recovery_hours: Option<i64>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    target: Option<Band>,
}

/// The built-in muscles' names, by key: name and short name.
fn builtin_names() -> &'static BTreeMap<String, (String, String)> {
    static NAMES: std::sync::OnceLock<BTreeMap<String, (String, String)>> =
        std::sync::OnceLock::new();
    NAMES.get_or_init(|| {
        let program: serde_json::Value =
            serde_json::from_str(DEFAULT_JSON).expect("the default program reads");
        program["muscles"]
            .as_array()
            .into_iter()
            .flatten()
            .map(|m| {
                let text = |field: &str| m[field].as_str().unwrap_or_default().to_string();
                (text("key"), (text("name"), text("short_name")))
            })
            .collect()
    })
}

impl From<StoredMuscle> for MuscleDef {
    fn from(m: StoredMuscle) -> Self {
        let builtin = builtin_names().get(&m.key);
        let or_builtin = |own: String, pick: fn(&(String, String)) -> &String| {
            if own.is_empty() {
                builtin.map(pick).cloned().unwrap_or_default()
            } else {
                own
            }
        };
        Self {
            name: or_builtin(m.name, |b| &b.0),
            short_name: or_builtin(m.short_name, |b| &b.1),
            key: m.key,
            region: m.region,
            tracked: m.tracked,
            recovery_hours: m.recovery_hours,
            target: m.target,
        }
    }
}

impl From<MuscleDef> for StoredMuscle {
    fn from(m: MuscleDef) -> Self {
        let builtin = builtin_names().get(&m.key);
        let own = |name: String, pick: fn(&(String, String)) -> &String| {
            if crate::skips(builtin.is_some_and(|b| *pick(b) == name)) {
                String::new()
            } else {
                name
            }
        };
        Self {
            name: own(m.name, |b| &b.0),
            short_name: own(m.short_name, |b| &b.1),
            key: m.key,
            region: m.region,
            tracked: m.tracked,
            recovery_hours: m.recovery_hours,
            target: m.target,
        }
    }
}

fn yes() -> bool {
    true
}

fn is_yes(value: &bool) -> bool {
    crate::skips(*value == yes())
}

/// What laying a workout's sets out reads from the program it was planned
/// under: the estimate (a ramp settles by it), the warmup ladder, the
/// calibration ramp, the rest after an exercise's last set, the equipment,
/// and the workout's own exercises. A start records it, so the workout
/// folds the same anywhere — on a session partner's phone, or after any
/// program set since — from its own events alone.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Rules {
    /// The workout is of a programme that counts by small muscles, whatever
    /// exercises it starts with. (Before this was kept, they alone said so.)
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub small: bool,
    pub estimate: Estimate,
    pub warmups: Warmups,
    pub calibration: Calibration,
    pub end_of_exercise_rest_seconds: i64,
    pub equipment: Equipment,
    pub exercises: Vec<ExerciseDef>,
}

impl Rules {
    /// A program that lays out by these rules: the built-in one with them
    /// in place.
    pub fn program(&self) -> Program {
        // Exercises that work small muscles say so too. A start that says
        // nothing of them is from before them, and reads so in every build: a
        // past week is judged by the muscles its programme had.
        let small = self.small || self.exercises.iter().any(|e| !e.trains.is_empty());
        let schema = if small { SCHEMA } else { SCHEMA_BEFORE };
        let of_its_kind = builtin_rules(small);
        // From the built-in rules alone: every workout of a history makes
        // one of these, and the built-in lifts would be copied to be
        // replaced.
        Program {
            schema: schema.to_string(),
            estimate: self.estimate.clone(),
            warmups: self.warmups.clone(),
            calibration: self.calibration.clone(),
            end_of_exercise_rest_seconds: self.end_of_exercise_rest_seconds,
            equipment: self.equipment.clone(),
            exercises: self.exercises.clone().into(),
            schemes: Program::builtin_before().schemes.clone(),
            ..of_its_kind.clone()
        }
    }
}

/// The built-in program's rules ([`Program::rules`]): made once, as the
/// built-in program is. Of the schema a workout was recorded under: what a
/// past week was judged by is that one's muscles.
fn builtin_rules(small: bool) -> &'static Program {
    static BEFORE: OnceLock<Program> = OnceLock::new();
    static SMALL: OnceLock<Program> = OnceLock::new();
    if small {
        SMALL.get_or_init(|| Program::builtin_small().rules())
    } else {
        BEFORE.get_or_init(|| Program::builtin_before().rules())
    }
}

/// A name for an exercise this version of the app has never heard of, from
/// its key: "zercher_carry" is "Zercher carry".
pub fn name_from_key(key: &str) -> String {
    let words = key.replace('_', " ");
    let mut letters = words.chars();
    letters.next().map_or_else(String::new, |first| {
        first.to_uppercase().chain(letters).collect()
    })
}

/// What an exercise the program doesn't define reads as: a session
/// partner's own lift, folded on this phone. It loads like a machine and
/// trains nothing, so it counts for no muscle.
static UNKNOWN: OnceLock<ExerciseDef> = OnceLock::new();

fn unknown_exercise() -> &'static ExerciseDef {
    UNKNOWN.get_or_init(|| ExerciseDef {
        key: String::new(),
        builtin: false,
        name: String::new(),
        short_name: String::new(),
        equipment: EquipmentStyle::Machine,
        held: Held::Usual,
        one_dumbbell: false,
        weights: BTreeMap::new(),
        trains: BTreeMap::new(),
        settings: Settings::default(),
        description: String::new(),
        form: String::new(),
        measure: Measure::Reps,
        per_side: false,
        tempo: String::new(),
        unsorted: false,
        also_called: Vec::new(),
        easier: String::new(),
        harder: String::new(),
    })
}

impl Program {
    /// The built-in program: the rules, no workouts.
    pub fn builtin() -> ProgramRef {
        if small_muscles() {
            Self::builtin_small()
        } else {
            Self::builtin_before()
        }
    }

    /// The built-in program of the schema before.
    pub fn builtin_before() -> ProgramRef {
        static BUILTIN: OnceLock<ProgramRef> = OnceLock::new();
        BUILTIN
            .get_or_init(|| {
                ProgramRef::new(
                    serde_json::from_str(DEFAULT_JSON).expect("the default program reads"),
                )
            })
            .clone()
    }

    /// The built-in program, its exercises the catalogue's: the same rules.
    pub fn builtin_small() -> ProgramRef {
        static BUILTIN: OnceLock<ProgramRef> = OnceLock::new();
        BUILTIN
            .get_or_init(|| {
                ProgramRef::new(Program {
                    schema: SCHEMA.into(),
                    muscles: Vec::new(),
                    exercises: Exercises::default(),
                    notes: NOTES.into(),
                    ..(*Self::builtin_before()).clone()
                })
            })
            .clone()
    }

    /// The built-in program of this one's schema.
    fn builtin_of_its_kind(&self) -> ProgramRef {
        if self.small() {
            Self::builtin_small()
        } else {
            Self::builtin_before()
        }
    }

    /// Whether its exercises work small muscles ([`SCHEMA`]).
    pub fn small(&self) -> bool {
        self.schema != SCHEMA_BEFORE
    }

    /// This program with every built-in lift it lacks put in at the end: an
    /// account's program is the document as it was set, and the app has
    /// gained lifts since. One named as a lift it has is left out (theirs is
    /// that lift), and so is a muscle it took out, with any lift that trains
    /// nothing else.
    pub fn with_every_builtin(mut self) -> Program {
        // A program of the new schema finds them in the catalogue.
        if self.small() {
            return self;
        }
        let named: BTreeSet<String> = self.exercises.iter().map(|e| name_key(&e.name)).collect();
        let missing: Vec<ExerciseDef> = Program::builtin_before()
            .exercises
            .iter()
            .filter(|e| !self.knows(&e.key) && !named.contains(&name_key(&e.name)))
            .cloned()
            .map(|mut e| {
                e.weights
                    .retain(|muscle, _| self.muscles.iter().any(|m| &m.key == muscle));
                e
            })
            .filter(|e| !e.weights.is_empty())
            .collect();
        self.exercises.extend(missing);
        self
    }

    /// A document as JSON, read: the shape only (see [validate]).
    pub fn parse(json: &str) -> Result<Program, serde_json::Error> {
        serde_json::from_str(json)
    }

    /// The exercise named `key`: the person's own or as they changed it,
    /// else the app's.
    pub fn exercise(&self, key: &str) -> Option<&ExerciseDef> {
        self.exercises
            .get(key)
            .or_else(|| self.small().then(|| catalogue::exercise(key)).flatten())
    }

    /// Every exercise there is to pick: the app's in its order, each as the
    /// person changed it, then their own. One of the app's by the name of
    /// one of theirs is left out: theirs is that exercise.
    pub fn all_exercises(&self) -> Vec<&ExerciseDef> {
        if !self.small() {
            return self.exercises.iter().collect();
        }
        let own = || self.exercises.iter().filter(|e| !e.builtin);
        let names: BTreeSet<String> = own().map(|e| name_key(&e.name)).collect();
        catalogue::exercises()
            .iter()
            .filter_map(|app| match self.exercises.get(&app.key) {
                Some(e) => e.builtin.then_some(e),
                None => (!names.contains(&name_key(&app.name))).then_some(app),
            })
            .chain(own())
            .collect()
    }

    /// The exercise named `key`, or what an unknown one reads as.
    pub fn exercise_or_unknown(&self, key: &str) -> &ExerciseDef {
        self.exercise(key).unwrap_or_else(|| unknown_exercise())
    }

    /// This program without its workouts, lifts or schemes: what's left are
    /// its rules.
    fn rules(&self) -> Program {
        Program {
            workouts: Vec::new(),
            exercises: Exercises::default(),
            schemes: BTreeMap::new(),
            ..self.clone()
        }
    }

    /// Whether this plans by the built-in rules: everything but the
    /// workouts as the built-in program has it, its exercises included,
    /// and any it adds with no settings of their own (what reset leaves).
    pub fn uses_builtin_rules(&self) -> bool {
        let builtin = self.builtin_of_its_kind();
        // Schemes count by what's used, not what's written: a scheme no
        // lift names plans nothing.
        let named = |p: &Program| -> BTreeMap<String, Scheme> {
            let mut names: Vec<&str> = vec![&p.defaults.scheme];
            names.extend(
                p.exercises
                    .iter()
                    .filter_map(|e| e.settings.scheme.as_deref()),
            );
            names
                .into_iter()
                .filter_map(|n| p.scheme(n).map(|s| (n.to_string(), s.clone())))
                .collect()
        };
        if self.small() {
            return self.rules() == builtin.rules()
                && named(self) == named(&builtin)
                && self.exercises.iter().all(|e| {
                    let apps = catalogue::exercise(&e.key).filter(|_| e.builtin);
                    e.settings == apps.map(|a| a.settings.clone()).unwrap_or_default()
                });
        }
        self.rules() == builtin.rules()
            && named(self) == named(&builtin)
            && builtin
                .exercises
                .iter()
                .all(|e| self.exercise(&e.key) == Some(e))
            && self
                .exercises
                .iter()
                .all(|e| builtin.knows(&e.key) || e.settings.is_empty())
    }

    pub fn knows(&self, key: &str) -> bool {
        self.exercise(key).is_some()
    }

    pub fn workout(&self, id: &str) -> Option<&WorkoutDef> {
        self.workouts.iter().find(|w| w.id == id)
    }

    pub fn loading(&self, style: EquipmentStyle) -> &Loading {
        match style {
            EquipmentStyle::Barbell => &self.equipment.barbell,
            EquipmentStyle::Dumbbell => &self.equipment.dumbbell,
            EquipmentStyle::Machine => &self.equipment.machine,
            EquipmentStyle::Cable => &self.equipment.cable,
            EquipmentStyle::Bodyweight | EquipmentStyle::Band => &self.equipment.bodyweight,
        }
    }

    /// The scheme named `name`. `straight` (identical sets, written out or
    /// not), or one the program doesn't define (validation refuses that),
    /// is None: the rule's sets as they are.
    pub fn scheme(&self, name: &str) -> Option<&Scheme> {
        match name {
            STRAIGHT => None,
            name => self.schemes.get(name),
        }
    }

    /// The way of doing a lift `name` belongs to: the scheme it was made
    /// from (`Scheme::like`), else itself; "" for straight sets.
    pub fn scheme_root<'a>(&'a self, name: &'a str) -> &'a str {
        let root = match self.schemes.get(name) {
            Some(scheme) if !scheme.like.is_empty() => &scheme.like,
            _ => name,
        };
        if root == STRAIGHT {
            ""
        } else {
            root
        }
    }

    /// The muscle named `key`.
    pub fn muscle(&self, key: &str) -> Option<MuscleDef> {
        self.muscles.iter().find(|m| m.key == key).cloned()
    }

    /// The hours a muscle takes to recover.
    pub fn recovery_hours(&self, muscle: &str) -> i64 {
        if self.small() {
            let hours = self.recovery.hours.get(muscle).copied();
            return hours
                .or_else(|| catalogue::muscle(muscle).map(|m| m.recovery_hours))
                .unwrap_or(self.recovery.default_hours);
        }
        self.muscle(muscle)
            .and_then(|m| m.recovery_hours)
            .unwrap_or(self.recovery.default_hours)
    }

    /// `muscle`'s weekly band: its own target, or the program's.
    pub fn band(&self, muscle: &str) -> (i32, i32) {
        self.muscle(muscle)
            .and_then(|m| m.target)
            .map_or((self.volume.target_low, self.volume.target_high), |b| {
                (b.low, b.high)
            })
    }

    /// The whole document, as an assistant reads it.
    pub fn to_json(&self) -> String {
        serde_json::to_string_pretty(&self.document()).expect("a program serialises")
    }

    /// The document as read (by the app, by an assistant): as stored, but
    /// every muscle named, built-in ones too.
    pub fn document(&self) -> serde_json::Value {
        let mut doc = serde_json::to_value(self).expect("a program serialises");
        if let Some(serde_json::Value::Array(list)) = doc.get_mut("muscles") {
            for (written, muscle) in list.iter_mut().zip(&self.muscles) {
                if let serde_json::Value::Object(written) = written {
                    written.insert("name".into(), muscle.name.clone().into());
                    written.insert("short_name".into(), muscle.short_name.clone().into());
                }
            }
        }
        doc
    }

    /// The rules laying out a workout of `exercises` reads.
    pub fn rules_for(&self, exercises: &[String]) -> Rules {
        Rules {
            small: self.small(),
            estimate: self.estimate.clone(),
            warmups: self.warmups.clone(),
            calibration: self.calibration.clone(),
            end_of_exercise_rest_seconds: self.end_of_exercise_rest_seconds,
            equipment: self.equipment.clone(),
            exercises: self.definitions(exercises),
        }
    }

    /// The definitions of `exercises` the program has, in their order: each
    /// whole, saying all a workout needs to lay it out and count it whatever
    /// the app says of it by then, and of a built-in one no more.
    pub fn definitions(&self, exercises: &[String]) -> Vec<ExerciseDef> {
        exercises
            .iter()
            .filter_map(|key| self.exercise(key))
            .map(|e| {
                if !e.builtin {
                    return e.clone();
                }
                ExerciseDef {
                    builtin: false,
                    description: String::new(),
                    form: String::new(),
                    also_called: Vec::new(),
                    easier: String::new(),
                    harder: String::new(),
                    ..e.clone()
                }
            })
            .collect()
    }

    /// The same program, knowing `more` exercises too (any it has already
    /// keep theirs).
    pub fn with_exercises(&self, more: &[ExerciseDef]) -> Program {
        let mut out = self.clone();
        for def in more {
            if !out.knows(&def.key) {
                out.exercises.push(def.clone());
            }
        }
        out
    }

    /// The same rules with these workouts.
    pub fn with_workouts(&self, workouts: Vec<WorkoutDef>) -> Program {
        Program {
            workouts,
            ..self.clone()
        }
    }
}

/// How much of a set each small muscle gets, most first.
pub fn amounts(trains: &BTreeMap<String, f32>) -> Vec<(String, f32)> {
    let mut out: Vec<(String, f32)> = trains
        .iter()
        .filter(|(_, amount)| **amount > 0.0)
        .map(|(m, amount)| (m.clone(), *amount))
        .collect();
    out.sort_by(|a, b| b.1.total_cmp(&a.1));
    out
}

/// A lift's weights, most first; equal ones in the order of `muscles`, then
/// by key. Only those over 0.
pub fn ordered_weights(
    weights: &BTreeMap<String, f32>,
    muscles: &[MuscleDef],
) -> Vec<(String, f32)> {
    let place = |key: &str| {
        muscles
            .iter()
            .position(|m| m.key == key)
            .unwrap_or(usize::MAX)
    };
    let mut out: Vec<(String, f32)> = weights
        .iter()
        .filter(|(_, w)| **w > 0.0)
        .map(|(k, w)| (k.clone(), *w))
        .collect();
    out.sort_by(|a, b| {
        b.1.partial_cmp(&a.1)
            .unwrap_or(std::cmp::Ordering::Equal)
            .then(place(&a.0).cmp(&place(&b.0)))
            .then(a.0.cmp(&b.0))
    });
    out
}

/// A program shared by the account and the workouts planned under it.
/// Cheap to clone; equal when the documents are; written as the document.
#[derive(Clone)]
pub struct ProgramRef(pub Arc<Program>);

impl Serialize for ProgramRef {
    fn serialize<S: serde::Serializer>(&self, serializer: S) -> Result<S::Ok, S::Error> {
        self.0.serialize(serializer)
    }
}

impl<'de> Deserialize<'de> for ProgramRef {
    fn deserialize<D: serde::Deserializer<'de>>(deserializer: D) -> Result<Self, D::Error> {
        Program::deserialize(deserializer).map(ProgramRef::new)
    }
}

impl ProgramRef {
    pub fn new(program: Program) -> Self {
        Self(Arc::new(program))
    }
}

impl Default for ProgramRef {
    fn default() -> Self {
        Program::builtin()
    }
}

impl Deref for ProgramRef {
    type Target = Program;
    fn deref(&self) -> &Program {
        &self.0
    }
}

impl PartialEq for ProgramRef {
    fn eq(&self, other: &Self) -> bool {
        Arc::ptr_eq(&self.0, &other.0) || *self.0 == *other.0
    }
}

impl fmt::Debug for ProgramRef {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "Program({:?})", self.0.name)
    }
}

#[cfg(test)]
mod tests;
