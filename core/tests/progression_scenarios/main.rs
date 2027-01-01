//! Progression scenarios: scripted lifters driven through the real core,
//! the way the app drives it, and what the planning rules told them each
//! session. The record is a snapshot (testdata/progression_scenarios.json)
//! that the progression explorer page is built from, so a change to the
//! rules shows up as a reviewable diff of what lifters are told.
//!
//! ```text
//! cargo test -p schlift-core --test progression_scenarios                      # compare
//! UPDATE_SCENARIOS=1 cargo test -p schlift-core --test progression_scenarios   # rewrite
//! make progression-explorer                # rewrite + build .tmp/progression-explorer.html
//! ```
//!
//! Nothing here decides a weight: every plan comes from `Call::start_workout`
//! and every max from the progress view. The lifter only chooses what it
//! does with what it is given (reps per set, a lowered weight, stopping),
//! with a fixed clock and fixed event ids, so a run is the same every time.
//!
//! The audit runs on every session and writes its flags into the snapshot,
//! where the page shows them at the top of each scenario. A **violation**
//! fails the test: a planned weight below the last one with no miss, time
//! off, override, lowered weight or extra sets behind it; a max that rises
//! after a missed set or falls after every rep was hit; reps outside the
//! lift's range or sets outside 2–5 (an override's own excepted). A
//! **warning** is the rules doing what they say with a result a lifter
//! would find odd: the max held three sessions running although every rep
//! was hit. **Info** is context: an estimate five minutes or more off the
//! clock. The snapshot comparison catches any change in either.

use std::collections::HashMap;

use schlift_core::account::{Account, CoreError};
use schlift_core::api::{Call, View};
use schlift_core::events::{Event, Fact};
use schlift_core::pb::workout_mutation::Mutation;
use schlift_core::pb::*;
use schlift_core::plan::Planner;
use schlift_core::program::{Program, ProgramRef};
use schlift_core::weight_units::{kg_to_pounds, pounds_to_kg, AppWeightUnit};

mod json;
mod record;
mod runner;
mod scenarios;
mod suggestion;

use json::*;
use runner::*;
use scenarios::*;
use suggestion::rotation;

/// Whether the lifters' accounts count by small muscles, from their first
/// event (`progression_scenarios_small.rs`).
fn small() -> bool {
    env!("CARGO_CRATE_NAME") == "progression_scenarios_small"
}

/// The program every scenario trains under: the built-in one.
fn builtin() -> ProgramRef {
    if small() {
        Program::builtin_small()
    } else {
        Program::builtin_before()
    }
}

fn is_bodyweight(ex: &str) -> bool {
    builtin().is_bodyweight(ex)
}

fn snap_weight_lb(ex: &str, weight: f32, unit: AppWeightUnit) -> f32 {
    builtin().snap_lb(ex, weight, unit)
}

fn progression_increment_lb(ex: &str, unit: AppWeightUnit) -> f32 {
    builtin().step_lb(ex, unit)
}

fn reps_covered(max: f32, weight: f32, sets: i32, bodyweight: bool) -> i32 {
    builtin()
        .estimate
        .reps_covered(max, weight, sets, bodyweight)
}

fn starting_weight_lb(ex: &str, unit: AppWeightUnit) -> f32 {
    builtin().opener_lb(ex, unit)
}

/// Where the old setup slider ran per lift, in pounds: the bar (0) to
/// very strong (1). The scenarios still start their lifters along it, so
/// each says how strong its lifter starts in one number.
const STRENGTH_RANGE_LB: [(&str, f32, f32); 5] = [
    ("squat", 45.0, 315.0),
    ("bench_press", 35.0, 225.0),
    ("barbell_row", 45.0, 245.0),
    ("overhead_press", 45.0, 165.0),
    ("deadlift", 45.0, 385.0),
];

/// The main lifts' starting weights at `strength` (0..1) on that range,
/// snapped loadable in `unit` and never under the opener, as an account
/// set up with the slider has them.
fn starting_weights(strength: f32, unit: AppWeightUnit) -> Vec<ExerciseWeight> {
    let p = builtin();
    STRENGTH_RANGE_LB
        .iter()
        .map(|(exercise, lo, hi)| ExerciseWeight {
            exercise: exercise.to_string(),
            weight_lb: p
                .snap_lb(exercise, lo + (hi - lo) * strength, unit)
                .max(p.opener_lb(exercise, unit)),
        })
        .collect()
}

impl App {
    /// The account's starting weights at `strength`, brought in as an
    /// import brings them.
    fn start_at(&mut self, now_ms: i64, strength: f32, unit: AppWeightUnit) {
        self.call(now_ms, |c| {
            c.import_history(ImportHistory {
                workouts: Vec::new(),
                starting_weights: starting_weights(strength, unit),
            })
        });
    }
}

/// Every lift does the programme's sets.
fn min_sets() -> i32 {
    builtin().defaults.sets
}

fn max_sets() -> i32 {
    builtin().defaults.sets
}

fn too_heavy_reps() -> i32 {
    builtin().calibration.too_heavy_reps
}

const HOUR: i64 = 3_600_000;
const DAY: i64 = 24 * HOUR;
/// Monday 5 January 2026, 07:00 UTC: the first session of every scenario.
const T0: i64 = 1_767_596_400_000;
/// How long the lifter takes to lift one set.
const LIFT_MS: i64 = 40_000;
const UPDATE_ENV: &str = "UPDATE_SCENARIOS";

// ── The phone, minus storage ──

struct App {
    account: Account,
    log: Vec<Event>,
    prefix: String,
    calls: usize,
}

impl App {
    fn new(prefix: &str) -> Self {
        let mut account = Account::default();
        let mut log = Vec::new();
        if small() {
            let says = Event {
                seq: 0,
                id: format!("{prefix}-says"),
                at_ms: T0 - DAY,
                fact: Fact::MuscleGroupsOrdered(MuscleGroupsOrdered::default()),
            };
            account.apply(&says).expect("it is taken");
            log.push(says);
        }
        Self {
            account,
            log,
            prefix: prefix.to_string(),
            calls: 0,
        }
    }

    /// One call at `now_ms`, with the next fixed event id; its events land in
    /// the log.
    fn call<R>(&mut self, now_ms: i64, f: impl FnOnce(&mut Call) -> Result<R, CoreError>) -> R {
        self.calls += 1;
        let id = format!("{}-{:05}", self.prefix, self.calls);
        let mut call = Call::new(&mut self.account, now_ms, id);
        let out = f(&mut call).expect("the core accepts the call");
        self.log.append(&mut call.events);
        out
    }

    fn view(&self, now_ms: i64) -> View<'_> {
        View::new(&self.account, now_ms)
    }

    /// One change to a workout at `now_ms`; the workout after it.
    fn mutate(&mut self, now_ms: i64, m: Mutation) -> GetWorkoutResponse {
        self.call(now_ms, |c| {
            c.append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![WorkoutMutation { mutation: Some(m) }],
            })
        })
        .workout_state
        .expect("the workout exists")
    }

    fn workout(&self, now_ms: i64, id: &str) -> GetWorkoutResponse {
        self.view(now_ms)
            .get_workout(GetWorkoutRequest {
                workout_id: id.to_string(),
            })
            .expect("the workout exists")
    }

    fn unit(&self) -> AppWeightUnit {
        self.account.unit()
    }
}

// ── The scripts ──

/// How a scripted lifter answers a full rung's "how many more?".
#[derive(Clone, Copy, PartialEq)]
enum Answers {
    /// A lifter who doesn't engage with the question: answers "a couple left"
    /// each time, climbing the usual rungs.
    Never,
    /// One of the three ranges, truthfully from the true max.
    Ranges,
    /// With 2 or more left, a specific jump: what puts the next rung a rep
    /// in reserve on five at the true max, rounded down to 5 lb or 2.5 kg
    /// (a range when that rounds to nothing); 0–1 otherwise.
    Jumps,
}

/// What the lifter does in one session beyond lifting what it is given.
#[derive(Clone, Default)]
struct Session {
    template_b: bool,
    /// Days since the previous session (0 = the usual Mon/Wed/Fri spacing).
    gap_days: i64,
    note: String,
    /// Lifts removed before any set (the lifter skips them today).
    skip: Vec<&'static str>,
    /// Each lift's last working set done this many reps short.
    short: Vec<(&'static str, i32)>,
    /// Before this working set, the lifter lowers the weight by this
    /// fraction (snapped loadable) and does the rest at it.
    lower: Option<(&'static str, usize, f32)>,
    /// After this working set the lift is removed.
    remove_after: Option<(&'static str, usize)>,
    /// After this working set the workout is ended.
    end_after: Option<(&'static str, usize)>,
    /// Overrides set in the template editor before the session.
    overrides: Vec<SetOverrideRequest>,
    /// Before a lift's first rung, the lifter types a weight to start the
    /// ramp from ("Test me from …"): this multiple of their true 5-rep max,
    /// snapped loadable.
    open_at: Vec<(&'static str, f32)>,
}

struct Scenario {
    id: &'static str,
    title: &'static str,
    description: &'static str,
    unit: WeightUnit,
    /// How strong the lifter starts, 0..1 along `STRENGTH_RANGE_LB`.
    strength: f32,
    /// The lifter's true one-rep max per lift as a multiple of the starting
    /// weight `strength` gave (or the catalog opener); it decides only how
    /// far up the calibration ramp the lifter gets.
    strength_factor: fn(&str) -> f32,
    /// The lifter's rest after a working set, as a multiple of what the
    /// app asks for.
    rest_factor: f32,
    /// How the lifter answers "how many more could you have done?" after
    /// every full rung.
    answers: Answers,
    sessions: Vec<Session>,
    /// Home's template previews are recorded after the last session.
    previews: bool,
    preview_library: Vec<&'static str>,
}

/// How bad a flag is. A violation breaks a rule the plan states and fails
/// the test; a warning is the rules doing what they say with a result a
/// lifter would find odd, shown at the top of the scenario; info is
/// context (the card asking for more time).
#[derive(Clone, Copy, PartialEq)]
enum Severity {
    Violation,
    Warning,
    Info,
}

impl Severity {
    fn name(self) -> &'static str {
        match self {
            Severity::Violation => "violation",
            Severity::Warning => "warning",
            Severity::Info => "info",
        }
    }
}

/// What one flag says.
struct Flag {
    severity: Severity,
    kind: &'static str,
    session: usize,
    exercise: Option<String>,
    detail: String,
}

impl Flag {
    fn json(&self) -> J {
        J::Obj(vec![
            ("severity", s(self.severity.name())),
            ("kind", s(self.kind)),
            ("session", J::Int(self.session as i64)),
            (
                "exercise",
                self.exercise.as_ref().map_or(J::Null, |e| s(name(e))),
            ),
            ("detail", s(self.detail.clone())),
        ])
    }
}

/// One session as it ran, for the record.
#[derive(Clone, Copy)]
struct Ran<'a> {
    n: usize,
    script: &'a Session,
    start: i64,
    end: i64,
    state: &'a GetWorkoutResponse,
    progress: &'a GetExerciseProgressResponse,
}

/// What the lifter last did on a lift, for the audit.
#[derive(Clone, Default)]
struct LastDone {
    weight: Option<f32>,
    lowered: bool,
    /// Working sets done.
    sets: i32,
}

struct Runner<'a> {
    sc: &'a Scenario,
    app: App,
    templates: [String; 2],
    starting: std::collections::BTreeMap<String, f32>,
    /// Proposed set id → "session n, set k" for reasons that name a set.
    set_labels: HashMap<String, String>,
    workout_sessions: HashMap<String, usize>,
    last: HashMap<String, LastDone>,
    /// Sessions in a row each lift was held with every rep hit.
    held: HashMap<String, usize>,
    flags: Vec<Flag>,
}

#[test]
fn progression_scenarios() {
    let mut out = Vec::new();
    let mut warnings = Vec::new();
    for sc in scenarios() {
        let runner = Runner::new(&sc);
        let json = runner_run(runner, &mut warnings);
        out.push(json);
    }
    let doc = J::Obj(vec![
        (
            "generated_by",
            s("core/tests/progression_scenarios (UPDATE_SCENARIOS=1 cargo test -p schlift-core --test progression_scenarios)"),
        ),
        ("scenarios", J::Arr(out)),
        ("rotation", rotation().json()),
    ]);
    let mut text = String::new();
    doc.write(&mut text, 0);
    text.push('\n');

    let path = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../testdata")
        .join(if small() {
            "progression_scenarios_small.json"
        } else {
            "progression_scenarios.json"
        });
    if std::env::var_os(UPDATE_ENV).is_some() {
        std::fs::create_dir_all(path.parent().unwrap()).unwrap();
        std::fs::write(&path, &text).unwrap();
    } else {
        let committed = std::fs::read_to_string(&path).unwrap_or_else(|_| {
            panic!(
                "testdata/progression_scenarios.json is missing: write it with \
                 `{UPDATE_ENV}=1 cargo test -p schlift-core --test progression_scenarios`"
            )
        });
        if committed != text {
            let line = committed
                .lines()
                .zip(text.lines())
                .position(|(a, b)| a != b)
                .unwrap_or_else(|| committed.lines().count().min(text.lines().count()));
            panic!(
                "the rules changed what lifters are told: testdata/progression_scenarios.json \
                 differs from this run (first at line {}). Regenerate with \
                 `{UPDATE_ENV}=1 cargo test -p schlift-core --test progression_scenarios` \
                 (or `make progression-explorer`) and review the diff.",
                line + 1
            );
        }
    }
    assert!(
        warnings.is_empty(),
        "audit violations on the real rules:\n{}",
        warnings.join("\n")
    );
}

/// When the rest after the latest done of `proposed_set_id` ends.
fn rest_after(workout: &GetWorkoutResponse, proposed_set_id: &str) -> Option<i64> {
    workout
        .completed_sets
        .iter()
        .filter(|c| c.proposed_set_id == proposed_set_id)
        .max_by_key(|c| c.ended_at_ms)
        .map(|c| c.rest_until_ms)
}
