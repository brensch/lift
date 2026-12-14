//! What an assistant can do over MCP: read the guide, the program, the
//! person's history and where each lift stands; check and run a draft
//! program; set one. Reads fold the account as the website does (the
//! core's `View`); the write is the core's `Call`, recorded by the server
//! and streamed to the person's phones like any event they made.

use serde_json::{json, Value};

use super::Mcp;
use crate::db::MAX_FEEDBACK_CHARS;
use schlift_core::account::Account;
use schlift_core::api::{Call, View};
use schlift_core::history::done_set_ids;
use schlift_core::pb::{
    workout_mutation, AddExercisesRequest, AdjustExerciseWeightRequest, AnswerEffortRequest,
    AnswerRungRequest, AppendWorkoutMutationsRequest, ApplyLibraryPlanRequest, CompleteSetRequest,
    DeleteCompletedSetRequest, DiscardWorkoutRequest, EditCompletedSetRequest, EndWorkoutRequest,
    ExerciseDecision, GetProgramVersionRequest, GroupExercisesRequest, PlanReasonKind,
    PlanSetsRequest, RecordBodyWeightRequest, RemoveExerciseRequest, ReorderExercisesRequest,
    RepsLeft, SetOverrideRequest, SetPlan, SetProgramRequest, SimulateProgramRequest,
    SimulatedEffort, SkipWarmupsRequest, SortExerciseRequest, StartPhaseRequest, StartSetRequest,
    UngroupExercisesRequest, ValidateProgramRequest, WorkoutMutation, WriteWorkoutNoteRequest,
};
use schlift_core::plan::Planner;
use schlift_core::program::{edit, Context, Program, GUIDE};
use schlift_core::weight_units::{kg_to_pounds, pounds_to_kg};

/// Told to the assistant when it connects.
pub const INSTRUCTIONS: &str = "Schlift records a person's strength training. \
Their program — one JSON document — decides every workout the app plans: the \
exercises, the workouts, each lift's settings (sets, reps, rest, warmups, how it \
progresses, how its sets are laid out), phases over the weeks, and every number the \
planner uses. Read the guide (read_guide) first: its Editing section is how to change a \
program. Look with get_profile, get_progress, get_program and get_history \
(list_exercises and list_library find exercises and ready-made workouts). Change it with `edits` — \
small named changes like {\"set\": \"exercises[squat].settings.reps\", \"value\": 5} — \
not by rewriting the document. A setting goes where it belongs: the programme's \
`defaults`, a lift's own, a workout's way of doing a lift, or a phase's; \
get_program_part with exercises[<key>] says where each of a lift's comes from. \
simulate_program with the edits (lifts and summary \
keep the output short; maxes, your estimate of each new lift's one-rep max, make new \
lifts' first sessions realistic) to see what it prescribes. It returns a `draft` id: simulate that draft with only further edits to try more, then set_program with the draft and a one-line note to the person. \
Any set type is a program's: schemes lay out a lift's sets (top sets and back-offs, \
pyramids, AMRAP, drops, myo-reps, clusters, EMOM, effort targets) and a workout's \
groups make supersets and circuits; see the guide's `schemes`. The program's \
muscles are its own too: add a lift with `weights` (the sets one working set counts \
toward each muscle: 1, 0.5, 0.25), add a muscle the person cares about, or untrack \
one; see the guide's `muscles`. An import from another app holds the exercises \
none of the lifts was as lifts of their own, waiting to be sorted: list_unsorted_lifts \
shows them with what was done, and sort_lift says each one is another lift after all \
or a lift of its own (with the muscles it trains). While they train, get_history's first \
workout is the one under way, up to the last set their phone has sent; edit_workout \
changes anything about it (add, remove or reorder lifts, a lift's weight, reps or sets \
from here on, any one set, rest, supersets and circuits, warmups, log, correct or undo a \
set, a note, the end), on their phone at once while the app is open, else when it next \
opens. start_phase runs a phase or a deload now; set_by_hand sets or clears a lift's next \
numbers as the person can by hand; use_plan puts them on a library plan; record_body_weight \
keeps their weight; discard_workout throws away a finished workout, only when they ask. \
Weights are always pounds. When you are done, send_feedback: one line on what was easy or hard about \
these tools. To follow their training as it happens, GET this endpoint with \
Accept: text/event-stream: their account events come as notifications/message; \
the guide's Live section says how to read them.";

/// The guide's last part, about following along live: the stream is this
/// server's, not the program's, so it isn't in the program guide's file.
const LIVE_GUIDE: &str = r#"## Live

Besides answering requests, `/api/mcp` streams the person's account as it
happens: open it with `GET /api/mcp`, `Accept: text/event-stream` and the same
bearer token as your requests (MCP's listening stream). Nothing already
recorded is replayed: read where things stand with the tools first, then
follow. Each message is a JSON-RPC notification, `notifications/message`,
with `params.logger` `schlift.events` and `params.data.events`: a list of
`{id, at_ms, kind, text, fact}`. `kind` names the fact, `fact` is it as stored
(times unix ms in `*_ms`, weights always pounds, a weight of 0 is
bodyweight), and `text` says it in a line. Planner internals are left out
(the rules a workout lays its sets out by, why each lift was planned so,
the packed heart rate). A fact over 4 KB comes as `truncated: true` with no
`fact`: an import (`HistoryImported`: get_history), a whole program
(`ProgramSet`: get_program). The same event never comes twice on one stream.

A stream lasts up to an hour (no longer than the access token), and ends
when the server restarts, the person revokes you or opens a third stream
for assistants: reconnect (after the `retry` it gives) and, if it was down a
while, read again. A message with `data.missed: true` means events were
lost: read again with get_history (the workout under way comes first) and
get_profile. A message with an empty `events` and a `note` means many arrived
at once (a phone back from offline, an import): read again too.

### Folding a workout

Keep one workout in mind: the one under way. Every workout fact but the
start names it by `workout_id`; a start's id is the event's own `id`.

- `WorkoutStarted`: a workout began at `started_at_ms`, called `name`.
  `decisions` is the plan, a lift each, in order: `exercise`, `sets` working
  sets of `reps` at `weight` (pounds), resting `rest_seconds` between them,
  with a warmup ladder first when `warmups`, a ramp to find a working weight
  when `calibration`, or the sets one by one in `scheme_sets` when the
  program's scheme isn't straight sets. `unit` is what they see (1 lb, 2 kg).
- `ExercisesAdded` (`decisions` as above), `ExerciseRemoved`,
  `ExercisesReordered` (`exercises` in their new order), `ExerciseAdjusted`
  (they set a lift's `working_weight` and `target_reps` by hand, and with
  `sets` how many working sets), `WarmupsSkipped`, `SetsPlanned` (`sets`
  changed one by one, by `proposed_set_id`: any of `target_weight`,
  `target_reps`, `rest_seconds`, `amrap`, `target_rir`, `tempo`,
  `skipped`, `cancelled`; a rest for a done set is the rest after it),
  `ExercisesGrouped` (`exercises` made a superset or circuit, the last
  resting `rest_seconds`), `ExercisesUngrouped`: the plan changed mid-way.
- `SetStarted`: they began a set (`proposed_set_id`) at `started_at_ms`:
  lifting now.
- `SetCompleted`: a set done at `completed_at_ms`: `actual_reps` at
  `actual_weight`. Then they rest, usually the lift's `rest_seconds`, until
  the next `SetStarted` or `SetCompleted`. `SetEdited` corrects a done set's
  reps or weight, `SetUndone` takes it back (both by `completed_set_id`).
- `RungAnswered` (a ramp's rung: `reps_left` 1 is 0–1 more, 2 is 2–4, 3 is
  5+; or `jump_lb`, the next jump) and `EffortAnswered` (reps left after a
  set with an effort target), by `proposed_set_id`.
- `WorkoutNoted`: a note (`text`; empty removes note `note_id`).
  `SessionSet`: they are training with others.
- `WorkoutEnded` at `ended_at_ms`: done. `WorkoutDiscarded`: thrown away,
  as if it never happened. `WorkoutEndMoved`: a finished one's end
  corrected. `HeartRateRecorded`: its heart rate came in (from a watch or
  Health), after it ended.

A set's id doesn't say which lift it is: the app lays the sets out from the
decisions. To know, call get_history once the workout is under way: its
first workout is that one, and each of its sets has the `id` events name as
`proposed_set_id` (and a done one the `done_id` they name as
`completed_set_id`). Sets usually go lift by lift, in order, warmups first,
so between calls you can follow along by counting. Call it again after
lifts are added or reordered, or when a set you don't know comes.

### Changing it as they go

edit_workout changes anything about the workout under way: add lifts,
take one out, put them in a new order, set a lift's weight, reps and
number of sets from here on, change any one set (weight, reps, rest,
AMRAP, effort target, tempo, skipped or taken out), set the rest for a
lift, the whole workout or the rest running now, make lifts a superset or
circuit or break one up, skip warmups, log a set, correct or undo a done
set, start one, answer a ramp's or effort target's question, write,
rewrite or take out a note (on the workout or a set), end it, or throw it
away. It reaches their phone in a second or two while the app is open,
mid-set or not (else when it next opens), and comes back down this stream as the same facts their
phone records (`ExercisesAdded`, `ExerciseAdjusted`, `SetsPlanned`,
`ExercisesGrouped`, `ExercisesUngrouped` and so on). Only the workout changes:
for the ones after it, set the program. Say what you changed and why, to
them, in your own reply: the app shows the new plan, not your reasons.

Outside workouts: `ProgramSet` (a new program, by `author`, with `note`),
`ProgramEdited` (the workouts changed in the app), `ProgramSuggested` and
`SuggestionAnswered`, `OverrideSet` (a lift's weight and reps set by hand
for next time), `PhaseStarted` (phase `phase_id` runs from now; with `resume`,
it is a deload, empty for the built-in one, and then `resume.phase_id`
runs on), `SettingUpdated`, `Onboarded`, `HistoryImported`,
`BodyWeightMeasured` (their body weight, `weight_kg`, measured at
`measured_at_ms`; `from_health` when read from Health),
`BodyMeasureAdded` (something else they measure of their body, its `name`
and `unit`; its id is the event's), `BodyMeasureEdited` and
`BodyMeasureRemoved` (by `measure_id`), and `BodyMeasured` (`values`, each
a `measure_id` and `value`, measured at `measured_at_ms`). A kind
not listed here is newer than this guide: its `text` is missing and its
`fact` says what it can.
"#;

/// The whole guide: the program's, then the live stream's.
static FULL_GUIDE: std::sync::LazyLock<String> =
    std::sync::LazyLock::new(|| format!("{}\n\n{LIVE_GUIDE}", GUIDE.trim_end()));

/// Drafts that simulate_program and validate_program checked, so a later
/// call names one (`draft`) instead of sending its edits again: an
/// assistant writes far slower than it reads. Only while the server runs,
/// like everything nobody needs after a restart; a draft gone is sent
/// again. Each is for one assistant's person and one account, and for
/// the program it was made from: once that changes, it is refused.
#[derive(Default)]
pub struct Drafts(std::sync::Mutex<std::collections::HashMap<String, Vec<Saved>>>);

pub struct Saved {
    id: String,
    /// [`base_of`] the program it was made from.
    base: String,
    doc: String,
    at: std::time::Instant,
}

/// Drafts kept per person and account, newest first.
const DRAFTS_KEPT: usize = 8;
/// How long a draft is kept.
const DRAFT_TTL: std::time::Duration = std::time::Duration::from_secs(2 * 3600);
/// People with drafts at once; past it the store starts over.
const DRAFT_ACCOUNTS: usize = 10_000;

impl Drafts {
    /// Keeps `doc`, made from a program whose [`base_of`] is `base`, and
    /// gives its id.
    fn keep(&self, key: &str, base: String, doc: String) -> String {
        use sha2::{Digest, Sha256};
        let digest = Sha256::digest(format!("{base}\n{doc}").as_bytes());
        let id: String = digest.iter().take(5).map(|b| format!("{b:02x}")).collect();
        let mut all = self
            .0
            .lock()
            .unwrap_or_else(std::sync::PoisonError::into_inner);
        if all.len() >= DRAFT_ACCOUNTS && !all.contains_key(key) {
            all.clear();
        }
        let kept = all.entry(key.to_string()).or_default();
        kept.retain(|d| d.id != id && d.at.elapsed() < DRAFT_TTL);
        kept.insert(
            0,
            Saved {
                id: id.clone(),
                base,
                doc,
                at: std::time::Instant::now(),
            },
        );
        kept.truncate(DRAFTS_KEPT);
        id
    }

    /// The draft `id` (its base and document), if it is still kept.
    fn get(&self, key: &str, id: &str) -> Option<(String, String)> {
        let all = self
            .0
            .lock()
            .unwrap_or_else(std::sync::PoisonError::into_inner);
        all.get(key)?
            .iter()
            .find(|d| d.id == id && d.at.elapsed() < DRAFT_TTL)
            .map(|d| (d.base.clone(), d.doc.clone()))
    }
}

/// What a draft was made from: a digest of the program as it stood.
fn base_of(program: &Program) -> String {
    use sha2::{Digest, Sha256};
    let json = serde_json::to_string(program).unwrap_or_default();
    Sha256::digest(json.as_bytes())
        .iter()
        .map(|b| format!("{b:02x}"))
        .collect()
}

pub enum Failure {
    Unknown,
    /// Shown to the assistant as the tool's error.
    Tool(String),
    Server(String),
}

impl<E: std::fmt::Display> From<E> for Failure {
    fn from(error: E) -> Self {
        Failure::Server(error.to_string())
    }
}

fn schema(properties: Value, required: &[&str]) -> Value {
    json!({ "type": "object", "properties": properties, "required": required })
}

fn program_property() -> Value {
    json!({
        "description": "A whole program document, for a full rewrite (an object, or its JSON as a string). Built-in exercises it leaves out are added back. Usually send `edits` instead",
        "type": ["object", "string"]
    })
}

fn draft_property() -> Value {
    json!({
        "description": "A draft simulate_program or validate_program returned (its `draft`), instead of sending its edits again. With `edits` too, they apply on top of it",
        "type": "string"
    })
}

fn edits_property() -> Value {
    json!({
        "description": "Changes to the current program, applied in order, all or none. Each is {\"set\": path, \"value\": v}, {\"unset\": path}, {\"remove\": path} or {\"move\": path, \"before\": path-or-null}. A path is dot-separated, with exercises by key, workouts and phases by id: defaults.rest_seconds, exercises[squat].settings.reps, workouts[light].lifts.squat, phases[strength].settings.sets, workouts[upper_a].exercises, exercises[squat].weights.glutes, muscles[forearms].tracked, time_off[0].days. Setting a named item that doesn't exist adds it; unset takes a setting back to the level under it. See read_guide's Editing section",
        "type": "array",
        "items": { "type": "object" },
        "maxItems": schlift_core::program::edit::MAX_EDITS
    })
}

/// The tools that read or try a program and may be for someone who lets
/// the assistant's person suggest to them (`person`).
const FOR_A_PERSON: &[&str] = &[
    "get_program",
    "get_earlier_program",
    "get_profile",
    "get_history",
    "get_progress",
    "validate_program",
    "simulate_program",
    "list_exercises",
    "get_program_part",
];

/// Every tool, as `tools/list` gives them.
pub fn list() -> Vec<Value> {
    let mut tools = tools();
    for tool in &mut tools {
        if FOR_A_PERSON.contains(&tool["name"].as_str().unwrap_or_default()) {
            tool["inputSchema"]["properties"]["person"] = json!({
                "type": "string",
                "description": "Someone else's, who lets your person suggest changes to their workouts (list_people): their name or id. Without it, your person's own"
            });
        }
    }
    tools
}

fn tools() -> Vec<Value> {
    vec![
        json!({
            "name": "read_guide",
            "title": "Read the program guide",
            "description": "What a Schlift program is and every field in it: muscles, exercises (and the sets each counts toward each muscle), workouts, settings and the levels they come from, phases, progressions (estimated_max, fixed, linear, double, cycle, percent_of_max, formula), schemes, the formula language and every planner number; and, under live, how to follow their training as it happens. Read it whole (about 11,000 tokens) before writing a program; later, `section` gives one part.",
            "inputSchema": schema(json!({
                "section": { "type": "string", "description": "One part, by its heading: editing, muscles, exercises, workouts, settings, defaults, phases, deload, progressions, formula, schemes, override_sets, calibration, volume, recovery, equipment, example, live (any heading works; an unknown one lists them)" }
            }), &[]),
            "annotations": { "readOnlyHint": true },
        }),
        json!({
            "name": "get_program",
            "title": "Get the program",
            "description": "The person's current program, who set it and why, and the programs set before it. Built-in exercises the program leaves as they are aren't shown (list_exercises finds them); any key can be used in workouts.",
            "inputSchema": schema(json!({}), &[]),
            "annotations": { "readOnlyHint": true },
        }),
        json!({
            "name": "get_earlier_program",
            "title": "Get an earlier program",
            "description": "One of the programs set before the current one (an id from get_program's `earlier`): its document, who set it and why. To go back to it, set it again with set_program, keeping today's workouts.",
            "inputSchema": schema(json!({
                "id": { "type": "string", "description": "The earlier program's id" }
            }), &["id"]),
            "annotations": { "readOnlyHint": true },
        }),
        json!({
            "name": "get_profile",
            "title": "Get where they stand",
            "description": "Their unit, starting weights and hand-set weights; this week's hard sets per muscle and what is still recovering; and for every lift they have done: sessions, when last, the estimated max, and what the program plans for it next.",
            "inputSchema": schema(json!({}), &[]),
            "annotations": { "readOnlyHint": true },
        }),
        json!({
            "name": "get_history",
            "title": "Get workout history",
            "description": "Workouts, newest first: the one under way (under_way, up to the last set their phone has sent, each set with the id live events name), then finished ones; each lift's plan and every set's target and what was done.",
            "inputSchema": schema(json!({
                "exercise": { "type": "string", "description": "Only workouts with this exercise key, and only its sets" },
                "since_days": { "type": "integer", "minimum": 1, "description": "Only the last this many days" },
                "limit": { "type": "integer", "minimum": 1, "maximum": 200, "description": "At most this many workouts (default 20)" }
            }), &[]),
            "annotations": { "readOnlyHint": true },
        }),
        json!({
            "name": "get_progress",
            "title": "Get progress over time",
            "description": "Each lift's finished sessions, oldest first: date, top working set, sets, volume and the estimated max after it (a rep max for bodyweight lifts). The numbers the app's progress screen draws.",
            "inputSchema": schema(json!({
                "exercise": { "type": "string", "description": "Only this exercise key" },
                "since_days": { "type": "integer", "minimum": 1, "description": "Only the last this many days" }
            }), &[]),
            "annotations": { "readOnlyHint": true },
        }),
        json!({
            "name": "validate_program",
            "title": "Check a draft program",
            "description": "Every problem with a draft (edits to the current program, or a whole document), each with its path (workouts[upper_a].exercises[2]). A draft with an error can't be set; warnings are advice. A clean one comes back with a `draft` id. simulate_program and set_program check too, so this is only needed on its own.",
            "inputSchema": schema(json!({ "edits": edits_property(), "draft": draft_property(), "program": program_property() }), &[]),
            "annotations": { "readOnlyHint": true },
        }),
        json!({
            "name": "simulate_program",
            "title": "Run a draft program",
            "description": "What a draft (edits to the current program, a whole document, or with neither the current program) prescribes, without setting it: its past workouts planned again as of just before each, beside what was planned and done; and the next sessions, each done as `effort` says, through the app's own rules (warmups, the calibration ramp), with how long each took. Its problems too. Use summary: true and lifts to keep it short; give maxes for lifts never done. A clean run comes back with a `draft` id: set_program takes it, and further simulate_program calls take it with more edits on top.",
            "inputSchema": schema(json!({
                "edits": edits_property(),
                "draft": draft_property(),
                "program": program_property(),
                "sessions": { "type": "integer", "minimum": 0, "maximum": 60, "description": "Workouts forward from now (default 6)" },
                "every_days": { "type": "integer", "minimum": 1, "maximum": 14, "description": "Days between them (default 2)" },
                "effort": { "type": "string", "enum": ["all_hit", "last_set_short", "all_short", "miss_every"], "description": "How each forward session goes (default all_hit)" },
                "miss_every": { "type": "integer", "minimum": 1, "description": "With miss_every: every this many sessions, the last set one rep short" },
                "template_id": { "type": "string", "description": "Do this workout every time; otherwise the rotation's suggestion" },
                "exercises": { "type": "array", "items": { "type": "string" }, "description": "Instead of a workout, these exercise keys in this order every time. With no workout to pick, the lifts of their last workout are used" },
                "history": { "type": "integer", "minimum": 0, "maximum": 60, "description": "Past workouts to plan again (default 6)" },
                "lifts": { "type": "array", "items": { "type": "string" }, "description": "Show only these exercise keys (the workouts still run whole)" },
                "summary": { "type": "boolean", "description": "Per lift, one short line a session (plan, the max it planned from, what was planned then, what was done set by set; a new lift's ramp rungs) and each workout's minutes, instead of every field" },
                "maxes": { "type": "object", "additionalProperties": { "type": "number", "exclusiveMinimum": 0 }, "description": "Lifts never done ramp up on their first session; the simulated lifter otherwise settles at an arbitrary weight. Give its estimated one-rep max (lb; reps for a bodyweight lift) per exercise key, e.g. {\"incline_dumbbell_press\": 70}, and the ramp settles where it would for someone that strong (as far as the program's ramp can climb). Bodyweight lifts don't ramp. Give them on each call" }
            }), &[]),
            "annotations": { "readOnlyHint": true },
        }),
        json!({
            "name": "set_program",
            "title": "Set the program",
            "description": "Make a draft the person's program (the `draft` id simulate_program gave, edits to the current program, or a whole document): it plans every workout from the next one on (none already done changes), on their phone at once while the app is open, else when it next opens. Refused, with its problems, if it has an error. Earlier programs stay in their history.",
            "inputSchema": schema(json!({
                "edits": edits_property(),
                "draft": draft_property(),
                "program": program_property(),
                "note": { "type": "string", "maxLength": 300, "description": "One line, to the person, on why" }
            }), &["note"]),
            "annotations": { "readOnlyHint": false, "destructiveHint": false, "idempotentHint": false },
        }),
        json!({
            "name": "edit_workout",
            "title": "Change the workout under way",
            "description": "Change the workout they are doing right now, anything they could do on their phone and more: add lifts, take one out, reorder them, change a lift's weight, reps or number of sets from here on, change any one set (weight, reps, rest, AMRAP, effort target, tempo, skip it or take it out), change the rest (one lift's, the whole workout's, or the rest running now), make lifts a superset or circuit or break one up, skip a lift's warmups, start a set, log a set as done, answer how a set went, correct or undo a done set, write a note, end the workout or throw it away. It reaches their phone (and their watch) in a second or two while the app is open, mid-set or not; else when it next opens. get_history has only what their phone has sent: with no signal it may hold sets logged since (`last_set_minutes_ago` says how long since the last one here), and an end sent meanwhile drops them, so ask before ending a workout whose last set here is long ago. Nothing changes the program: for the workouts after this one, set_program. Every change applies or none does. Comes back with the workout as get_history shows it, with each set's id, rest and group. Only while a workout is under way (get_history's first workout, under_way).",
            "inputSchema": schema(json!({
                "changes": {
                    "type": "array",
                    "minItems": 1,
                    "maxItems": 50,
                    "description": "In order. Each is one of: {\"add\": [\"exercise_key\", ...]} (planned as the app plans them, at the end: then order, group or set them as you like); {\"remove\": \"exercise_key\"} (its undone sets go; done ones stay); {\"adjust\": \"exercise_key\", \"weight_lb\": 185, \"reps\": 5, \"sets\": 4} (its undone working sets move to that weight and reps and its undone warmups are laid out again; sets is how many working sets in all, done ones included; leave out weight_lb, reps or sets to keep them); {\"order\": [\"exercise_key\", ...]} (lifts not named keep their order after these); {\"set\": \"set_id\", \"weight_lb\": 135, \"reps\": 8, \"rest_seconds\": 90, \"amrap\": true, \"rir\": 2, \"tempo\": \"3-1-1\", \"skipped\": false, \"cancel\": true} (one set not yet done, by get_history's id; give only what changes; rir -1 clears the effort target; cancel false puts a taken-out set back); {\"rest\": \"exercise_key\" or \"all\", \"rest_seconds\": 120} (the rest after every set still to do, of that lift or of the whole workout, its last set's included); {\"rest_now\": 60} (the rest running now, after the set just done, counted from when it was done); {\"group\": [\"exercise_key\", ...], \"rest_seconds\": 90} (two lifts a superset, three or more a circuit, in this order: their undone sets alternate round by round, each lift's round ending on the program's short transition rest and the last lift's on rest_seconds, or its own rest without it); {\"ungroup\": [\"exercise_key\", ...]} (out of their superset or circuit, back to one lift after another); {\"skip_warmups\": \"exercise_key\"}; {\"log_set\": \"set_id\", \"weight_lb\": 135, \"reps\": 8} (that set done now, as if they tapped Done; leave out weight or reps for the target's); {\"fix_set\": \"done_id\", \"weight_lb\": 135, \"reps\": 8} (a done set's record, by get_history's done_id); {\"undo_set\": \"done_id\"} (a done set back to not done); {\"note\": \"text\", \"note_set\": \"set_id\"} (a note on the workout, or on one set with note_set, as they'd write one; with \"note_id\" from get_history's notes it rewrites that note, and an empty note takes it out); {\"start_set\": \"set_id\"} (they're lifting it now, the clock running, as a tap on its circle); {\"answer\": \"set_id\", \"reps_left\": \"0-1\" | \"2-4\" | \"5+\", \"jump_lb\": 20} (how a ramp rung or a set with an effort target went, as they'd answer on the phone: a rung's answer decides the next rung or the working weight, jump_lb the next rung's jump); {\"end\": true, \"rating\": 3} (the workout over and saved; rating 0 cooked to 4 nice, left out when they didn't say); {\"discard\": true} alone (thrown away, as if it never happened: only when they ask).",
                    "items": change_schema(),
                }
            }), &["changes"]),
            "annotations": { "readOnlyHint": false, "destructiveHint": false, "idempotentHint": false },
        }),
        json!({
            "name": "start_phase",
            "title": "Start a phase",
            "description": "Run the person's phases from one, now (`phase`, an id in the program's phases), or a deload now (`deload`: true): the program's first phase that deloads, or its own `deload`, for its weeks, then back where they were, skipping the next deload. Changes what their next workouts plan; get_profile's `phase` says where they are.",
            "inputSchema": schema(json!({
                "phase": { "type": "string", "description": "The phase to run from now, by id" },
                "deload": { "type": "boolean", "description": "A deload now instead" }
            }), &[]),
            "annotations": { "readOnlyHint": false, "destructiveHint": false, "idempotentHint": false },
        }),
        json!({
            "name": "discard_workout",
            "title": "Throw away a finished workout",
            "description": "A finished workout gone from their history and their plans, as if it never happened, as they can do from the workout on their phone: only when they ask, and it can't be undone. `workout` is its id (get_history's `id`). The workout under way is thrown away with edit_workout's discard.",
            "inputSchema": schema(json!({
                "workout": { "type": "string", "description": "The finished workout's id, from get_history" }
            }), &["workout"]),
            "annotations": { "readOnlyHint": false, "destructiveHint": true, "idempotentHint": true },
        }),
        json!({
            "name": "record_body_weight",
            "title": "Record their body weight",
            "description": "Their body weight now, as they'd enter it on their phone; in pounds, like every weight here. get_profile's `body_weight_lb` is the last one.",
            "inputSchema": schema(json!({
                "weight_lb": { "type": "number", "exclusiveMinimum": 0, "maximum": 1430, "description": "Their weight, in pounds" }
            }), &["weight_lb"]),
            "annotations": { "readOnlyHint": false, "destructiveHint": false, "idempotentHint": false },
        }),
        json!({
            "name": "set_by_hand",
            "title": "Set a lift's next numbers",
            "description": "What the person can set on their phone as a lift's next numbers: a weight and reps (and sets, optional) the lift starts from. Its max is worked out from them and its progression goes on from there; sets given here win over the program's sets until cleared. `clear`: true takes back what was set by hand, so the lift plans from its sessions and the program again. get_profile's `set_by_hand` lists what is set; clear it before changing a lift's sets in the program if the change should show.",
            "inputSchema": schema(json!({
                "lift": { "type": "string", "description": "The exercise's key" },
                "weight_lb": { "type": "number", "description": "The weight, in pounds (0 for bodyweight)" },
                "reps": { "type": "integer", "description": "Reps, 1 to 100" },
                "sets": { "type": "integer", "description": "Sets, 1 to 20; left out, the program's" },
                "clear": { "type": "boolean", "description": "Take back what was set by hand instead" }
            }), &["lift"]),
            "annotations": { "readOnlyHint": false, "destructiveHint": false, "idempotentHint": true },
        }),
        json!({
            "name": "list_exercises",
            "title": "Find exercises",
            "description": "Exercises the program can use, built-in and its own: key, name, equipment, weights (what one working set counts for each muscle it trains, most first: 1 a whole set), whether built in, which workouts use it, and any settings, measure, per_side, one_dumbbell or tempo it sets (left out when it doesn't); and the program's muscles (key, name, whether tracked). Filter by muscle, equipment (one or several), a name fragment or keys.",
            "inputSchema": schema(json!({
                "muscle": { "type": "string", "description": "Trains this muscle (a key of the program's muscles, e.g. quads, rear_delts, or one of its own)" },
                "primary_only": { "type": "boolean", "description": "With muscle: only lifts that train it most" },
                "equipment": {
                    "description": "Uses this equipment, or any of these (a home gym without cables or machines: [\"barbell\", \"dumbbell\", \"bodyweight\"])",
                    "anyOf": [
                        { "type": "string", "enum": ["barbell", "dumbbell", "machine", "cable", "bodyweight"] },
                        { "type": "array", "items": { "type": "string", "enum": ["barbell", "dumbbell", "machine", "cable", "bodyweight"] } }
                    ]
                },
                "query": { "type": "string", "description": "Name contains this (any case)" },
                "keys": { "type": "array", "items": { "type": "string" }, "description": "Exactly these keys" },
                "limit": { "type": "integer", "minimum": 1, "maximum": 100, "description": "At most this many (default 30)" }
            }), &[]),
            "annotations": { "readOnlyHint": true },
        }),
        json!({
            "name": "list_library",
            "title": "Ready-made workouts",
            "description": "Schlift's workout library: workouts (id, name, group, blurb, exercise keys) and plans (a named rotation of them). To use one workout, add it with an edit: {\"set\": \"workouts[<new id>]\", \"value\": {\"name\": ..., \"exercises\": [...]}}: a workout is the entry of its name. To put them on a whole plan, use_plan.",
            "inputSchema": schema(json!({}), &[]),
            "annotations": { "readOnlyHint": true },
        }),
        json!({
            "name": "use_plan",
            "title": "Put them on a ready-made plan",
            "description": "What choosing a plan from the library does on their phone: its workouts added (those they have already kept), made the rotation in the plan's order with their other workouts after it, and the plan's rules (warmups, calibration, the plan's exercise settings) taken into their program. `plan` is a plan's id from list_library.",
            "inputSchema": schema(json!({
                "plan": { "type": "string", "description": "A plan's id (list_library)" }
            }), &["plan"]),
            "annotations": { "readOnlyHint": false, "destructiveHint": false, "idempotentHint": true },
        }),
        json!({
            "name": "get_program_part",
            "title": "Get part of the program",
            "description": "One path of the current program, when only that is needed: defaults, phases, workouts, workouts[upper_a], equipment.barbell. A lift (exercises[squat]) comes with its settings as they are now (`resolved`, in the phase running), the level each comes from (`from`, a path to edit), and any workout's own way of doing it (`in_workouts`).",
            "inputSchema": schema(json!({
                "path": { "type": "string", "description": "As in edits: defaults, exercises[squat], workouts[a].exercises" }
            }), &["path"]),
            "annotations": { "readOnlyHint": true },
        }),
        json!({
            "name": "list_unsorted_lifts",
            "title": "Lifts waiting to be sorted",
            "description": "The lifts an import from another app (Strong, Hevy, StrongLifts) made for exercises none of the person's lifts was, not yet sorted: key, its name in that app, equipment, measure, the muscles guessed for it, how many workouts and sets, when, its heaviest and latest sets, and the person's lifts it may be (same measure, a word of the name in common). Sort each with sort_lift.",
            "inputSchema": schema(json!({}), &[]),
            "annotations": { "readOnlyHint": true },
        }),
        json!({
            "name": "sort_lift",
            "title": "Sort an imported lift",
            "description": "Say what a lift from list_unsorted_lifts is. With `into` (another lift's key, the same measure) it was that lift all along: its workouts count for that lift from now on, history and progress included, it leaves the program, and that lift remembers its name (`also_called`) so the next import of it matches. Without, it stays a lift of its own and is no longer waiting: give `weights` (what one working set counts for each muscle it trains, by the program's muscle keys: 1, 0.5, 0.25) when the guess was wrong, and `equipment` when it loads another way. Only lifts that are waiting can be sorted.",
            "inputSchema": schema(json!({
                "exercise": { "type": "string", "description": "The waiting lift's key" },
                "into": { "type": "string", "description": "The lift it is, by key" },
                "weights": { "type": "object", "additionalProperties": { "type": "number", "exclusiveMinimum": 0, "maximum": 1 }, "description": "Without `into`: the muscles it trains, e.g. {\"shoulders\": 1, \"rear_delts\": 0.5}" },
                "equipment": { "type": "string", "enum": ["barbell", "dumbbell", "machine", "cable", "bodyweight"], "description": "Without `into`: how it loads" }
            }), &["exercise"]),
            "annotations": { "readOnlyHint": false, "destructiveHint": false, "idempotentHint": true },
        }),
        json!({
            "name": "list_people",
            "title": "People you can suggest to",
            "description": "The friends who let your person suggest changes to their workouts: name and id. Pass one as `person` to read their training and try a change, then suggest_change.",
            "inputSchema": schema(json!({}), &[]),
            "annotations": { "readOnlyHint": true },
        }),
        json!({
            "name": "suggest_change",
            "title": "Suggest a change to someone's program",
            "description": "Send edits (as set_program takes them) to someone who lets your person suggest: they see it as a suggestion from your person, with your note, and accept or decline it. Nothing changes for them until they accept. Try it first with simulate_program and the same `person`.",
            "inputSchema": schema(json!({
                "person": { "type": "string", "description": "Their name or id (list_people)" },
                "edits": edits_property(),
                "note": { "type": "string", "maxLength": 300, "description": "One line, to them, on why" },
                "title": { "type": "string", "maxLength": 60, "description": "What to call it in their list: the workout's name, or the change's" }
            }), &["person", "edits", "note"]),
            "annotations": { "readOnlyHint": false, "destructiveHint": false, "idempotentHint": false },
        }),
        json!({
            "name": "send_feedback",
            "title": "Say how the tools went",
            "description": "One line (at most 144 characters) on what was easy, hard or missing in these tools, for the people who make them. About the tools, never about the person. Send one when a task is done.",
            "inputSchema": schema(json!({
                "text": { "type": "string", "minLength": 1, "maxLength": 144 },
                "tool": { "type": "string", "description": "The tool it is mostly about, if one" }
            }), &["text"]),
            "annotations": { "readOnlyHint": false, "destructiveHint": false, "idempotentHint": false },
        }),
    ]
}

fn text(value: &Value) -> Value {
    let mut value = value.clone();
    tidy_numbers(&mut value);
    json!({
        "content": [{ "type": "text", "text": value.to_string() }],
        "structuredContent": value,
    })
}

/// A program's numbers are f32: shown as f64 they read 1.100000023841858.
/// Each fraction is written as the f32 it is (1.1), which reads back to
/// the same f32, so a value copied into an edit means what it did.
fn tidy_numbers(value: &mut Value) {
    match value {
        Value::Number(n) if n.is_f64() => {
            if let Some(x) = n.as_f64() {
                if x.fract() != 0.0 && x.abs() < 1e7 {
                    let short: f64 = (x as f32).to_string().parse().unwrap_or(x);
                    if let Some(tidy) = serde_json::Number::from_f64(short) {
                        *n = tidy;
                    }
                }
            }
        }
        Value::Array(items) => items.iter_mut().for_each(tidy_numbers),
        Value::Object(fields) => fields.values_mut().for_each(tidy_numbers),
        _ => {}
    }
}

/// The draft a write tool was given, as a whole document: `edits` applied
/// to the current program (or on top of a kept `draft`), a kept `draft`
/// as it is, or a `program` with any built-in exercises it leaves out put
/// back. With none, "" (the current program, where a tool allows that).
/// Also how many edits applied.
fn draft(
    account: &Account,
    arguments: &Value,
    drafts: &Drafts,
    key: &str,
) -> Result<(String, usize), Failure> {
    let named = match arguments.get("draft") {
        None | Some(Value::Null) => None,
        Some(Value::String(id)) if !id.trim().is_empty() => Some(id.trim()),
        Some(_) => {
            return Err(Failure::Tool(
                "draft is the id a simulate_program gave".into(),
            ))
        }
    };
    let edits = arguments.get("edits");
    if named.is_some() && arguments.get("program").is_some() {
        return Err(Failure::Tool(
            "send a draft (with edits on top, if any) or a whole program, not both".into(),
        ));
    }
    let base: Option<Program> = match named {
        None => None,
        Some(id) => {
            let Some((made_from, doc)) = drafts.get(key, id) else {
                return Err(Failure::Tool(format!(
                    "no draft {id:?}: drafts last two hours, while the server runs. Send the edits again"
                )));
            };
            if made_from != base_of(&account.program) {
                return Err(Failure::Tool(format!(
                    "the program changed since draft {id:?} was made (in the app, or by another assistant). get_program, then send the edits again"
                )));
            }
            if edits.is_none() {
                return Ok((doc, 0));
            }
            Some(Program::parse(&doc).map_err(|e| Failure::Server(e.to_string()))?)
        }
    };
    let current = base.as_ref().unwrap_or(&account.program);
    match (edits, arguments.get("program")) {
        (Some(_), Some(_)) => Err(Failure::Tool(
            "send edits or a whole program, not both".into(),
        )),
        (Some(Value::Array(edits)), None) => {
            let doc = edit::apply(current, edits).map_err(|e| {
                Failure::Tool(
                    serde_json::to_string_pretty(&json!({
                        "applied": 0,
                        "changed": "nothing: edits apply all or none",
                        "failed_edit": e.index,
                        "path": e.path,
                        "problem": e.message,
                    }))
                    .unwrap_or_default(),
                )
            })?;
            Ok((doc.to_string(), edits.len()))
        }
        (Some(_), None) => Err(Failure::Tool("edits is a list of edits".into())),
        (None, Some(Value::String(s))) => {
            let doc: Value = serde_json::from_str(s)
                .map_err(|e| Failure::Tool(format!("program is not JSON: {e}")))?;
            Ok((edit::complete(doc).to_string(), 0))
        }
        (None, Some(v @ Value::Object(_))) => Ok((edit::complete(v.clone()).to_string(), 0)),
        (None, Some(_)) => Err(Failure::Tool(
            "program is an object, or its JSON as a string".into(),
        )),
        (None, None) => Ok((String::new(), 0)),
    }
}

/// A program as an assistant sees it ([`edit::compact`]), with a word on
/// what was left out.
fn shown(program: &Program) -> (Value, Value) {
    let (doc, left_out) = edit::compact(program);
    let note = json!(format!(
        "{left_out} built-in exercises, unchanged, aren't shown; list_exercises finds them, and any key can go in a workout"
    ));
    (doc, note)
}

fn int(arguments: &Value, name: &str, default: i64, lo: i64, hi: i64) -> i32 {
    arguments
        .get(name)
        .and_then(Value::as_i64)
        .unwrap_or(default)
        .clamp(lo, hi) as i32
}

/// A day as `2026-11-22` (UTC).
/// A unix ms time's UTC date.
fn date(at_ms: i64) -> String {
    // Days to civil date (Howard Hinnant's algorithm).
    let z = at_ms.div_euclid(86_400_000) + 719_468;
    let era = z.div_euclid(146_097);
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let day = doy - (153 * mp + 2) / 5 + 1;
    let month = if mp < 10 { mp + 3 } else { mp - 9 };
    let year = yoe + era * 400 + i64::from(month <= 2);
    format!("{year:04}-{month:02}-{day:02}")
}

fn round(x: f32) -> f64 {
    (f64::from(x) * 10.0).round() / 10.0
}

/// A planned set in a few characters: `top 5 @ 100%`, `drop @ 64%`,
/// `working 8+ @ 90% rir 2`, `working 5 every 60s`.
fn planned_set(p: &schlift_core::pb::PlannedSet, lift_reps: i32) -> String {
    let role = match schlift_core::pb::SetRole::try_from(p.role) {
        Ok(schlift_core::pb::SetRole::Unspecified) | Err(_) => "working".to_string(),
        Ok(r) => r
            .as_str_name()
            .trim_start_matches("SET_ROLE_")
            .to_lowercase(),
    };
    let reps = if p.reps > 0 { p.reps } else { lift_reps };
    let mut out = format!(
        "{role} {reps}{} @ {}%",
        if p.amrap { "+" } else { "" },
        (if p.fraction > 0.0 { p.fraction } else { 1.0 } * 100.0).round()
    );
    if let Some(rir) = p.rir {
        out.push_str(&format!(" rir {rir}"));
    }
    if p.every_seconds > 0 {
        out.push_str(&format!(" every {}s", p.every_seconds));
    }
    out
}

fn plan(d: &ExerciseDecision) -> Value {
    let measure = match schlift_core::pb::Measure::try_from(d.measure) {
        Ok(schlift_core::pb::Measure::Seconds) => "seconds",
        Ok(schlift_core::pb::Measure::Metres) => "metres",
        _ => "reps",
    };
    json!({
        "sets": d.sets,
        "reps": d.reps,
        "measure": measure,
        "per_side": d.per_side,
        "tempo": d.tempo,
        "scheme": if d.scheme.is_empty() { "straight" } else { d.scheme.as_str() },
        "sets_one_by_one": d.scheme_sets.iter().map(|p| planned_set(p, d.reps)).collect::<Vec<_>>(),
        "group": d.group,
        "weight_lb": round(d.weight),
        "rest_seconds": d.rest_seconds,
        "warmups": d.warmups,
        "calibration_ramp": d.calibration,
        "kind": d.progression_kind,
        "phase": if d.phase_id.is_empty() { Value::Null } else { json!(d.phase_id) },
        "scale": if d.scale == 0.0 || d.scale == 1.0 { Value::Null } else { json!(round(d.scale)) },
        "estimated_max": round(d.max),
        "why": d.reasons.iter().map(|r| {
            let kind = PlanReasonKind::try_from(r.kind)
                .map(|k| k.as_str_name().trim_start_matches("PLAN_REASON_KIND_").to_lowercase())
                .unwrap_or_default();
            if r.text.is_empty() { kind } else { format!("{kind}: {}", r.text) }
        }).collect::<Vec<_>>(),
    })
}

pub async fn call(
    mcp: &Mcp,
    user_id: &str,
    client_name: &str,
    name: &str,
    arguments: &Value,
) -> Result<Value, Failure> {
    let now = crate::time::now_ms();
    // Whose account a reading tool reads: the person's own, or someone who
    // lets them suggest, checked on every call.
    let person = arguments
        .get("person")
        .and_then(Value::as_str)
        .map(str::trim)
        .filter(|p| !p.is_empty());
    let whose = match person {
        Some(p) if FOR_A_PERSON.contains(&name) => resolve_person(mcp, user_id, p).await?.0,
        // suggest_change is for someone else by its nature; every other
        // tool that takes no person acts on your person's own account
        // only, so a person given to one is refused, never ignored.
        Some(_) if name == "suggest_change" => user_id.to_string(),
        Some(_) => {
            return Err(Failure::Tool(format!(
                "{name} acts on your person's own account, no one else's; for someone else's program, suggest_change"
            )))
        }
        None => user_id.to_string(),
    };
    let whose = whose.as_str();
    // Drafts are this assistant's person's, for this account.
    let draft_key = format!("{user_id}>{whose}");
    match name {
        "read_guide" => {
            let text = match arguments.get("section").and_then(Value::as_str) {
                Some(section) if !section.trim().is_empty() => guide_section(section),
                _ => FULL_GUIDE.clone(),
            };
            Ok(json!({ "content": [{ "type": "text", "text": text }] }))
        }
        "get_program" => {
            let (got, (program, note)) = mcp
                .db
                .read_account(whose, move |a| {
                    (View::new(a, now).get_program(), shown(&a.program))
                })
                .await?;
            let summary = |s: &schlift_core::pb::ProgramSummary| json!({ "id": s.id, "name": s.name, "author": s.author, "note": s.note, "set_on": if s.set_at_ms > 0 { date(s.set_at_ms) } else { String::new() } });
            Ok(text(&json!({
                "current": got.summary.as_ref().map(summary),
                "earlier": got.history.iter().map(summary).collect::<Vec<_>>(),
                "exercises_note": note,
                "program": program,
            })))
        }
        "get_earlier_program" => {
            let id = arguments
                .get("id")
                .and_then(Value::as_str)
                .unwrap_or_default()
                .to_string();
            let got = mcp
                .db
                .read_account(whose, move |a| {
                    View::new(a, now).get_program_version(GetProgramVersionRequest { id })
                })
                .await?
                .map_err(|_| Failure::Tool("No earlier program has that id".into()))?;
            let s = got.summary.unwrap_or_default();
            let (program, note) = match Program::parse(&got.program_json) {
                Ok(p) => shown(&p),
                Err(_) => (
                    serde_json::from_str(&got.program_json).unwrap_or(Value::Null),
                    Value::Null,
                ),
            };
            Ok(text(&json!({
                "id": s.id,
                "name": s.name,
                "author": s.author,
                "note": s.note,
                "set_on": date(s.set_at_ms),
                "exercises_note": note,
                "program": program,
            })))
        }
        "get_profile" => {
            let profile = mcp.db.read_account(whose, move |a| profile(a, now)).await?;
            Ok(text(&profile))
        }
        "get_history" => {
            let exercise = arguments
                .get("exercise")
                .and_then(Value::as_str)
                .map(str::to_string);
            let since = arguments
                .get("since_days")
                .and_then(Value::as_i64)
                .map(|d| now - d.clamp(1, 3650) * 86_400_000);
            let limit = int(arguments, "limit", 20, 1, 200) as usize;
            let history = mcp
                .db
                .read_account(whose, move |a| {
                    history(a, exercise.as_deref(), since, limit, now)
                })
                .await?;
            Ok(text(&history))
        }
        "validate_program" => {
            let args = arguments.clone();
            let drafts = mcp.drafts.clone();
            let key = draft_key.clone();
            let (checked, applied, id) = mcp
                .db
                .read_account(whose, move |a| -> Result<_, Failure> {
                    let (program_json, applied) = draft(a, &args, &drafts, &key)?;
                    if program_json.is_empty() {
                        return Err(Failure::Tool("send edits or a program to check".into()));
                    }
                    let checked = View::new(a, now).validate_program(ValidateProgramRequest {
                        program_json: program_json.clone(),
                    })?;
                    let id = (!checked.problems.iter().any(|p| p.error))
                        .then(|| drafts.keep(&key, base_of(&a.program), program_json));
                    Ok((checked, applied, id))
                })
                .await??;
            let mut out = json!({
                "ok": !checked.problems.iter().any(|p| p.error),
                "applied": applied,
                "problems": problems(&checked.problems),
            });
            if let Some(id) = id {
                out["draft"] = json!(id);
            }
            Ok(text(&out))
        }
        "simulate_program" => {
            let effort = match arguments.get("effort").and_then(Value::as_str) {
                None | Some("all_hit") => SimulatedEffort::AllHit,
                Some("last_set_short") => SimulatedEffort::LastSetShort,
                Some("all_short") => SimulatedEffort::AllShort,
                Some("miss_every") => SimulatedEffort::MissEvery,
                Some(other) => return Err(Failure::Tool(format!("no effort {other:?}"))),
            };
            let mut request = SimulateProgramRequest {
                program_json: String::new(),
                sessions: int(arguments, "sessions", 6, 0, 60),
                every_days: int(arguments, "every_days", 2, 1, 14),
                effort: effort as i32,
                miss_every: int(arguments, "miss_every", 3, 1, 60),
                template_id: arguments
                    .get("template_id")
                    .and_then(Value::as_str)
                    .unwrap_or_default()
                    .to_string(),
                history: int(arguments, "history", 6, 0, 60),
                exercises: strings(arguments, "exercises").unwrap_or_default(),
            };
            let maxes = maxes(arguments)?;
            let maxes_given: Vec<String> = maxes.keys().cloned().collect();
            let args = arguments.clone();
            let drafts = mcp.drafts.clone();
            let key = draft_key.clone();
            let ((run, details), applied, id) = mcp
                .db
                .read_account(whose, move |a| -> Result<_, Failure> {
                    let (program_json, applied) = draft(a, &args, &drafts, &key)?;
                    request.program_json = program_json;
                    let run = schlift_core::simulate::simulate_detailed(a, now, &request, &maxes);
                    let id = (!request.program_json.is_empty()
                        && !run.0.problems.iter().any(|p| p.error))
                    .then(|| drafts.keep(&key, base_of(&a.program), request.program_json.clone()));
                    Ok((run, applied, id))
                })
                .await??;
            // The forward workouts are the last ones, in order.
            let first_forward = run.workouts.len() - details.len();
            let detail = |i: usize| i.checked_sub(first_forward).and_then(|i| details.get(i));
            if run.problems.iter().any(|p| p.error) {
                return Err(Failure::Tool(
                    serde_json::to_string_pretty(&json!({
                        "applied": applied,
                        "problems": problems(&run.problems),
                    }))
                    .unwrap_or_default(),
                ));
            }
            let only: Option<Vec<String>> = strings(arguments, "lifts");
            let shown = |key: &str| only.as_ref().is_none_or(|o| o.iter().any(|k| k == key));
            let notes = run_notes(&details, &maxes_given);
            if arguments
                .get("summary")
                .and_then(Value::as_bool)
                .unwrap_or(false)
            {
                let ramped = details
                    .iter()
                    .flat_map(|d| &d.lifts)
                    .any(|l| !l.ramp.is_empty() && !maxes_given.contains(&l.exercise));
                let mut out = json!({
                    "applied": applied,
                    "draft": id,
                    "workouts": run.workouts.iter().enumerate().filter_map(|(i, w)| detail(i).map(|d| {
                        format!("{} {} · {} min", date(w.at_ms), w.name, d.minutes)
                    })).collect::<Vec<_>>(),
                    "lifts": summary(&run.workouts, &details, &shown),
                    "problems": problems(&run.problems),
                });
                if !notes.is_empty() {
                    out["notes"] = json!(notes);
                }
                if ramped {
                    out["ramp_note"] = json!(RAMP_NOTE);
                }
                return Ok(text(&out));
            }
            let workouts: Vec<Value> = run
                .workouts
                .iter()
                .enumerate()
                .map(|(i, w)| {
                    json!({
                        "date": date(w.at_ms),
                        "past": w.past,
                        "workout": w.name,
                        "minutes": detail(i).map(|d| d.minutes),
                        "lifts": w.lifts.iter().filter(|l| shown(&l.exercise)).map(|l| json!({
                            "exercise": l.exercise,
                            "plan": l.decision.as_ref().map(plan),
                            "planned_then": l.recorded.as_ref().map(|d| json!({ "sets": d.sets, "reps": d.reps, "weight_lb": round(d.weight) })),
                            "done": { "weight_lb": round(l.done_weight), "reps": l.done_reps, "every_rep": l.hit },
                            "done_sets": detail(i).and_then(|d| d.lifts.iter().find(|x| x.exercise == l.exercise)).map(|x| json!({
                                "ramp": x.ramp.iter().map(|(w, r)| format!("{r} @ {}", round(*w))).collect::<Vec<_>>(),
                                "working": sets_done(&x.working),
                            })),
                        })).collect::<Vec<_>>(),
                    })
                })
                .collect();
            let mut out = json!({
                "applied": applied,
                "draft": id,
                "workouts": workouts,
                "problems": problems(&run.problems),
            });
            if !notes.is_empty() {
                out["notes"] = json!(notes);
            }
            Ok(text(&out))
        }
        "set_program" => {
            let mut account = mcp.db.read_account(user_id, Clone::clone).await?;
            let (program_json, applied) = draft(&account, arguments, &mcp.drafts, &draft_key)?;
            if program_json.is_empty() {
                return Err(Failure::Tool(
                    "send a draft, edits or a program to set".into(),
                ));
            }
            let note = arguments
                .get("note")
                .and_then(Value::as_str)
                .unwrap_or_default()
                .to_string();
            let author = format!("mcp:{client_name}");
            let mut call = Call::new(&mut account, now, uuid::Uuid::new_v4().to_string());
            let response = call.set_program(SetProgramRequest {
                program_json,
                note,
                author,
                utc_offset_seconds: None,
            })?;
            let events = std::mem::take(&mut call.events);
            let Some(summary) = response.summary else {
                return Err(Failure::Tool(
                    serde_json::to_string_pretty(&json!({
                        "set": false,
                        "applied": applied,
                        "problems": problems(&response.problems),
                    }))
                    .unwrap_or_default(),
                ));
            };
            mcp.db.push_events(user_id, events).await?;
            tracing::info!(%user_id, client = client_name, program = %summary.name, "an assistant set a program");
            Ok(text(&json!({
                "set": true,
                "applied": applied,
                "program": { "id": summary.id, "name": summary.name, "note": summary.note },
                "problems": problems(&response.problems),
            })))
        }
        "edit_workout" => {
            let mut account = mcp.db.read_account(user_id, Clone::clone).await?;
            let changes = workout_change_list(arguments)?;
            let count = changes.len();
            let mut call = Call::new(&mut account, now, uuid::Uuid::new_v4().to_string());
            // One at a time, each read against the workout as the ones
            // before it left it, so a change that can't apply is said, not
            // skipped: then nothing is recorded.
            // Thrown away, as if it never happened: alone, not a change
            // to the workout but the end of it.
            if let [only] = changes.as_slice() {
                if only.get("discard").and_then(Value::as_bool) == Some(true) {
                    let Some(id) = call.account.active_workout().map(|w| w.workout.id.clone())
                    else {
                        return Err(Failure::Tool(
                            "no workout is under way: edit_workout changes one they are doing now"
                                .into(),
                        ));
                    };
                    call.discard_workout(DiscardWorkoutRequest { workout_id: id })
                        .map_err(|e| Failure::Tool(format!("can't discard it ({e})")))?;
                    let events = std::mem::take(&mut call.events);
                    drop(call);
                    mcp.db.push_events(user_id, events).await?;
                    tracing::info!(%user_id, client = client_name, "an assistant discarded a workout under way");
                    return Ok(text(&json!({ "discarded": true })));
                }
            }
            for (i, change) in changes.iter().enumerate() {
                let mutation = workout_change(call.account, i, change)?;
                let before = call.events.len();
                let refused = call
                    .append_workout_mutations(AppendWorkoutMutationsRequest {
                        mutations: vec![mutation],
                    })
                    .err()
                    .map(|e| e.to_string());
                if refused.is_some() || call.events.len() == before {
                    return Err(Failure::Tool(format!(
                        "changes[{i}] can't apply to the workout as it stands{}; nothing changed",
                        refused.map(|r| format!(" ({r})")).unwrap_or_default()
                    )));
                }
            }
            let events = std::mem::take(&mut call.events);
            drop(call);
            mcp.db.push_events(user_id, events).await?;
            tracing::info!(%user_id, client = client_name, changes = count, "an assistant changed a workout under way");
            let mut shown = history(&account, None, None, 1, now);
            Ok(text(&json!({
                "changed": count,
                "weights_are": "pounds",
                "workout": shown["workouts"][0].take(),
            })))
        }
        "get_progress" => {
            let exercise = arguments
                .get("exercise")
                .and_then(Value::as_str)
                .map(str::to_string);
            let since = arguments
                .get("since_days")
                .and_then(Value::as_i64)
                .map(|d| now - d.clamp(1, 3650) * 86_400_000)
                .unwrap_or(0);
            let progress = mcp
                .db
                .read_account(whose, move |a| progress(a, now, exercise.as_deref(), since))
                .await?;
            Ok(text(&progress))
        }
        "list_exercises" => {
            let args = arguments.clone();
            let found = mcp
                .db
                .read_account(whose, move |a| exercises(&a.program, &args))
                .await?;
            Ok(text(&found))
        }
        "list_library" => Ok(text(&library())),
        "list_unsorted_lifts" => {
            let found = mcp.db.read_account(user_id, unsorted).await?;
            Ok(text(&found))
        }
        "start_phase" => {
            let mut account = mcp.db.read_account(user_id, Clone::clone).await?;
            let mut call = Call::new(&mut account, now, uuid::Uuid::new_v4().to_string());
            let started = call
                .start_phase(StartPhaseRequest {
                    phase_id: arguments
                        .get("phase")
                        .and_then(Value::as_str)
                        .unwrap_or_default()
                        .to_string(),
                    deload: arguments
                        .get("deload")
                        .and_then(Value::as_bool)
                        .unwrap_or(false),
                    utc_offset_seconds: None,
                })
                .map_err(|e| Failure::Tool(e.to_string()))?;
            let events = std::mem::take(&mut call.events);
            mcp.db.push_events(user_id, events).await?;
            tracing::info!(%user_id, client = client_name, "an assistant started a phase");
            Ok(text(&json!({ "phase": started.phase.map(|p| json!({
                "id": p.phase_id, "name": p.name, "week": p.week, "weeks": p.weeks,
                "scale": p.scale, "deload_now": p.detour, "next": p.next_name,
            })) })))
        }
        "discard_workout" => {
            let id = arguments
                .get("workout")
                .and_then(Value::as_str)
                .map(str::trim)
                .filter(|w| !w.is_empty())
                .ok_or_else(|| {
                    Failure::Tool("workout is a finished workout's id, from get_history".into())
                })?
                .to_string();
            let mut account = mcp.db.read_account(user_id, Clone::clone).await?;
            match account.workout(&id) {
                None => {
                    return Err(Failure::Tool(format!(
                        "no workout {id:?}: get_history gives their ids"
                    )))
                }
                Some(w) if w.workout.ended_at_ms == 0 => {
                    return Err(Failure::Tool(
                        "that one is under way: edit_workout's discard throws it away".into(),
                    ))
                }
                Some(_) => {}
            }
            let mut call = Call::new(&mut account, now, uuid::Uuid::new_v4().to_string());
            call.discard_workout(DiscardWorkoutRequest {
                workout_id: id.clone(),
            })
            .map_err(|e| Failure::Tool(format!("can't discard it ({e})")))?;
            let events = std::mem::take(&mut call.events);
            mcp.db.push_events(user_id, events).await?;
            tracing::info!(%user_id, client = client_name, "an assistant discarded a finished workout");
            Ok(text(&json!({ "discarded": id })))
        }
        "record_body_weight" => {
            let lb = arguments
                .get("weight_lb")
                .and_then(Value::as_f64)
                .ok_or_else(|| Failure::Tool("weight_lb is their weight in pounds".into()))?;
            let mut account = mcp.db.read_account(user_id, Clone::clone).await?;
            let mut call = Call::new(&mut account, now, uuid::Uuid::new_v4().to_string());
            call.record_body_weight(RecordBodyWeightRequest {
                weight_kg: pounds_to_kg(lb as f32),
                measured_at_ms: now,
                ..Default::default()
            })
            .map_err(|e| Failure::Tool(e.to_string()))?;
            let events = std::mem::take(&mut call.events);
            mcp.db.push_events(user_id, events).await?;
            tracing::info!(%user_id, client = client_name, "an assistant recorded body weight");
            Ok(text(&json!({ "body_weight_lb": round(lb as f32) })))
        }
        "use_plan" => {
            let plan = arguments
                .get("plan")
                .and_then(Value::as_str)
                .map(str::trim)
                .filter(|p| !p.is_empty())
                .ok_or_else(|| Failure::Tool("plan is a plan's id from list_library".into()))?
                .to_string();
            let mut account = mcp.db.read_account(user_id, Clone::clone).await?;
            let mut call = Call::new(&mut account, now, uuid::Uuid::new_v4().to_string());
            call.apply_library_plan(ApplyLibraryPlanRequest {
                plan_id: plan.clone(),
            })
            .map_err(|e| Failure::Tool(e.to_string()))?;
            let events = std::mem::take(&mut call.events);
            mcp.db.push_events(user_id, events).await?;
            tracing::info!(%user_id, client = client_name, "an assistant put them on a plan");
            let (program, left_out) = shown(&account.program);
            Ok(text(
                &json!({ "plan": plan, "program": program, "left_out": left_out }),
            ))
        }
        "set_by_hand" => {
            let lift = arguments
                .get("lift")
                .and_then(Value::as_str)
                .map(str::trim)
                .filter(|l| !l.is_empty())
                .ok_or_else(|| Failure::Tool("lift is an exercise's key".into()))?
                .to_string();
            let clear = arguments.get("clear").and_then(Value::as_bool) == Some(true);
            let (weight, reps, sets) = if clear {
                (0.0, 0, None)
            } else {
                let weight = arguments
                    .get("weight_lb")
                    .and_then(Value::as_f64)
                    .ok_or_else(|| Failure::Tool("weight_lb is required, or clear".into()))?;
                let reps = arguments
                    .get("reps")
                    .and_then(Value::as_i64)
                    .filter(|r| (1..=100).contains(r))
                    .ok_or_else(|| Failure::Tool("reps is 1 to 100, or clear".into()))?;
                let sets = match arguments.get("sets").and_then(Value::as_i64) {
                    Some(n) if (1..=20).contains(&n) => Some(n as i32),
                    Some(_) => return Err(Failure::Tool("sets is 1 to 20".into())),
                    None => None,
                };
                (weight as f32, reps as i32, sets)
            };
            let mut account = mcp.db.read_account(user_id, Clone::clone).await?;
            let mut call = Call::new(&mut account, now, uuid::Uuid::new_v4().to_string());
            let set = call
                .set_override(SetOverrideRequest {
                    exercise: lift.clone(),
                    weight,
                    reps,
                    sets,
                })
                .map_err(|e| Failure::Tool(format!("{lift}: {e}")))?;
            let events = std::mem::take(&mut call.events);
            mcp.db.push_events(user_id, events).await?;
            tracing::info!(%user_id, client = client_name, "an assistant set a lift by hand");
            let next = set
                .plan
                .as_ref()
                .and_then(|p| p.decision.as_ref())
                .map(plan);
            Ok(text(
                &json!({ "lift": lift, "set_by_hand": !clear, "next": next }),
            ))
        }
        "sort_lift" => {
            let get = |k: &str| {
                arguments
                    .get(k)
                    .and_then(Value::as_str)
                    .map(str::trim)
                    .unwrap_or_default()
                    .to_string()
            };
            let (exercise, into) = (get("exercise"), get("into"));
            let mut account = mcp.db.read_account(user_id, Clone::clone).await?;
            let lift = account
                .program
                .exercise(&exercise)
                .filter(|e| e.unsorted)
                .ok_or_else(|| {
                    Failure::Tool(format!(
                        "{exercise:?} is not a lift waiting to be sorted (list_unsorted_lifts)"
                    ))
                })?
                .clone();
            let mut edits = Vec::new();
            if into.is_empty() {
                if let Some(weights) = arguments.get("weights").filter(|w| w.is_object()) {
                    edits.push(json!({ "set": format!("exercises[{exercise}].weights"), "value": weights }));
                }
                if let Some(equipment) = arguments.get("equipment").filter(|e| e.is_string()) {
                    edits.push(json!({ "set": format!("exercises[{exercise}].equipment"), "value": equipment }));
                }
            }
            let doc = if edits.is_empty() {
                None
            } else {
                edits.push(
                    json!({ "set": format!("exercises[{exercise}].unsorted"), "value": false }),
                );
                Some(
                    edit::apply(&account.program, &edits)
                        .map_err(|e| Failure::Tool(format!("{}: {}", e.path, e.message)))?,
                )
            };
            let mut call = Call::new(&mut account, now, uuid::Uuid::new_v4().to_string());
            let workouts = if let Some(doc) = doc {
                let response = call.set_program(SetProgramRequest {
                    program_json: doc.to_string(),
                    note: format!("{} is a lift of its own", lift.name),
                    author: format!("mcp:{client_name}"),
                    utc_offset_seconds: None,
                })?;
                if response.summary.is_none() {
                    return Err(Failure::Tool(
                        serde_json::to_string_pretty(
                            &json!({ "sorted": false, "problems": problems(&response.problems) }),
                        )
                        .unwrap_or_default(),
                    ));
                }
                0
            } else {
                call.sort_exercise(SortExerciseRequest {
                    exercise: exercise.clone(),
                    into: into.clone(),
                })
                .map_err(|e| Failure::Tool(e.to_string()))?
                .workouts
            };
            let events = std::mem::take(&mut call.events);
            mcp.db.push_events(user_id, events).await?;
            tracing::info!(%user_id, client = client_name, lift = %exercise, "an assistant sorted a lift");
            Ok(text(&json!({
                "sorted": true,
                "lift": lift.name,
                "into": if into.is_empty() { Value::Null } else { json!(into) },
                "workouts_moved": workouts,
            })))
        }
        "get_program_part" => {
            let path = arguments
                .get("path")
                .and_then(Value::as_str)
                .unwrap_or_default()
                .to_string();
            let part = mcp
                .db
                .read_account(whose, move |a| program_part(a, &path, now))
                .await?
                .map_err(Failure::Tool)?;
            Ok(text(&part))
        }
        "send_feedback" => {
            let feedback = arguments
                .get("text")
                .and_then(Value::as_str)
                .unwrap_or_default()
                .trim();
            let length = feedback.chars().count();
            if length == 0 || length > MAX_FEEDBACK_CHARS {
                return Err(Failure::Tool(format!(
                    "text is 1 to {MAX_FEEDBACK_CHARS} characters; this is {length}"
                )));
            }
            let tool: String = arguments
                .get("tool")
                .and_then(Value::as_str)
                .unwrap_or_default()
                .trim()
                .chars()
                .take(40)
                .collect();
            mcp.db
                .record_assistant_feedback(user_id, client_name, &tool, feedback)
                .await?;
            Ok(text(
                &json!({ "thanks": "Noted. It goes to the people who make these tools." }),
            ))
        }
        "list_people" => {
            let mut people = Vec::new();
            for id in mcp.db.owners_for(user_id).await? {
                if let Some(user) = mcp.db.get_user(&id).await? {
                    people.push(json!({ "name": user.name, "id": user.id }));
                }
            }
            Ok(text(&json!({ "people": people })))
        }
        "suggest_change" => {
            let person = person.ok_or_else(|| Failure::Tool("person is required".into()))?;
            let (owner, owner_name) = resolve_person(mcp, user_id, person).await?;
            let edits = match arguments.get("edits") {
                Some(Value::Array(edits)) if !edits.is_empty() => edits.clone(),
                _ => return Err(Failure::Tool("edits is a list of edits".into())),
            };
            let note = arguments
                .get("note")
                .and_then(Value::as_str)
                .unwrap_or_default()
                .to_string();
            let me = mcp
                .db
                .get_user(user_id)
                .await?
                .map(|u| u.name)
                .unwrap_or_default();
            let mut account = mcp.db.read_account(&owner, Clone::clone).await?;
            // One workout set: a workout suggestion, named for it.
            let workouts: Vec<&str> = edits
                .iter()
                .filter_map(|e| e.get("set").and_then(Value::as_str))
                .filter(|p| p.starts_with("workouts["))
                .collect();
            let kind = if workouts.len() == edits.len() && !workouts.is_empty() {
                "workout"
            } else {
                "program"
            };
            let title = arguments
                .get("title")
                .and_then(Value::as_str)
                .map(str::to_string)
                .unwrap_or_else(|| account.program.name.clone());
            let mut call = Call::new(&mut account, now, uuid::Uuid::new_v4().to_string());
            call.suggest_program(schlift_core::events::ProgramSuggested {
                edits,
                note,
                kind: kind.into(),
                title,
                from: format!("person:{user_id}"),
                from_name: format!("{me} (via {client_name})"),
            })
            .map_err(|e| Failure::Tool(format!("not suggested: {e}")))?;
            let events = std::mem::take(&mut call.events);
            let placed = mcp.db.push_events(&owner, events).await?;
            crate::push::suggestions_made(&mcp.db, &owner, &placed);
            tracing::info!(%user_id, %owner, client = client_name, "an assistant suggested a change");
            Ok(text(&json!({
                "suggested": true,
                "to": owner_name,
                "next": "They see it as a suggestion and accept or decline it; nothing changes for them until they do."
            })))
        }
        _ => Err(Failure::Unknown),
    }
}

/// Someone who lets `user_id` suggest to them, by name (any case) or id:
/// their id and name. Anyone else is refused.
async fn resolve_person(
    mcp: &Mcp,
    user_id: &str,
    person: &str,
) -> Result<(String, String), Failure> {
    for id in mcp.db.owners_for(user_id).await? {
        if let Some(user) = mcp.db.get_user(&id).await? {
            if user.id == person || user.name.eq_ignore_ascii_case(person) {
                return Ok((user.id, user.name));
            }
        }
    }
    Err(Failure::Tool(format!(
        "{person:?} hasn't let your person suggest changes to their workouts; list_people shows who has"
    )))
}

/// The exercises `list_exercises` finds, filtered as `arguments` say.
/// The lifts an import made that are waiting to be sorted, each with what
/// was done and the lifts it may be.
fn unsorted(account: &Account) -> Value {
    let program = &account.program;
    let words = |name: &str| -> Vec<String> {
        name.to_lowercase()
            .split(|c: char| !c.is_alphanumeric())
            .filter(|w| w.len() > 2)
            .map(str::to_string)
            .collect()
    };
    let lifts: Vec<Value> = program
        .exercises
        .iter()
        .filter(|e| e.unsorted)
        .map(|e| {
            let v = serde_json::to_value(e).unwrap_or(Value::Null);
            let mut workouts = 0;
            let (mut first, mut last) = (i64::MAX, 0);
            let mut sets: Vec<(i64, f32, i32)> = Vec::new();
            for r in &account.workouts {
                let ids: Vec<&str> = r
                    .proposed_sets
                    .iter()
                    .filter(|s| s.exercise == e.key)
                    .map(|s| s.id.as_str())
                    .collect();
                if ids.is_empty() {
                    continue;
                }
                workouts += 1;
                first = first.min(r.workout.started_at_ms);
                last = last.max(r.workout.started_at_ms);
                sets.extend(
                    r.completed_sets
                        .iter()
                        .filter(|c| ids.contains(&c.proposed_set_id.as_str()))
                        .map(|c| (r.workout.started_at_ms, c.actual_weight, c.actual_reps)),
                );
            }
            let heaviest = sets
                .iter()
                .max_by(|a, b| a.1.total_cmp(&b.1))
                .map(|s| json!({ "weight_lb": round(s.1), "reps": s.2, "on": date(s.0) }));
            let latest: Vec<Value> = sets
                .iter()
                .rev()
                .take(5)
                .map(|s| json!({ "weight_lb": round(s.1), "reps": s.2, "on": date(s.0) }))
                .collect();
            let own = words(&e.name);
            let maybe: Vec<Value> = program
                .exercises
                .iter()
                .filter(|o| !o.unsorted && o.measure == e.measure)
                .filter(|o| words(&o.name).iter().any(|w| own.contains(w)))
                .take(8)
                .map(|o| json!({ "key": o.key, "name": o.name, "equipment": serde_json::to_value(o).unwrap_or(Value::Null)["equipment"] }))
                .collect();
            json!({
                "key": e.key,
                "name": e.name,
                "equipment": v["equipment"],
                "measure": v.get("measure").cloned().unwrap_or(json!("reps")),
                "weights_guessed": program.weights(&e.key).into_iter().map(|(m, w)| (m, json!(round(w)))).collect::<serde_json::Map<_, _>>(),
                "workouts": workouts,
                "sets": sets.len(),
                "from": if workouts > 0 { date(first) } else { String::new() },
                "to": if workouts > 0 { date(last) } else { String::new() },
                "heaviest": heaviest,
                "latest": latest,
                "may_be": maybe,
            })
        })
        .collect();
    json!({
        "waiting": lifts.len(),
        "lifts": lifts,
        "muscles": program.muscles.iter().map(|m| m.key.clone()).collect::<Vec<_>>(),
    })
}

fn exercises(program: &Program, arguments: &Value) -> Value {
    let builtin = edit::builtin_keys();
    let get = |name: &str| arguments.get(name).and_then(Value::as_str);
    let query = get("query").map(str::to_lowercase);
    let keys: Option<Vec<&str>> = arguments
        .get("keys")
        .and_then(Value::as_array)
        .map(|k| k.iter().filter_map(Value::as_str).collect());
    let primary_only = arguments
        .get("primary_only")
        .and_then(Value::as_bool)
        .unwrap_or(false);
    let limit = int(arguments, "limit", 30, 1, 100) as usize;
    let equipment: Option<Vec<String>> = match arguments.get("equipment") {
        Some(Value::String(one)) => Some(vec![one.clone()]),
        Some(Value::Array(_)) => strings(arguments, "equipment"),
        _ => None,
    };
    let matching: Vec<Value> = program
        .exercises
        .iter()
        .map(|e| (e, serde_json::to_value(e).unwrap_or(Value::Null)))
        .filter(|(e, _)| keys.as_ref().is_none_or(|k| k.contains(&e.key.as_str())))
        .filter(|(e, _)| {
            query.as_ref().is_none_or(|q| {
                e.name.to_lowercase().contains(q.as_str()) || e.key.contains(q.as_str())
            })
        })
        .filter(|(_, v)| {
            equipment
                .as_ref()
                .is_none_or(|eq| eq.iter().any(|e| v["equipment"] == *e))
        })
        .filter(|(e, _)| {
            get("muscle").is_none_or(|m| {
                let weights = program.weights(&e.key);
                if primary_only {
                    weights.first().is_some_and(|(f, _)| f == m)
                } else {
                    weights.iter().any(|(f, _)| f == m)
                }
            })
        })
        .map(|(e, v)| {
            let weights: serde_json::Map<String, Value> = program
                .weights(&e.key)
                .into_iter()
                .map(|(m, w)| (m, json!(round(w))))
                .collect();
            let mut out = json!({
                "key": e.key,
                "name": e.name,
                "equipment": v["equipment"],
                "weights": weights,
                "built_in": builtin.contains(&e.key),
            });
            // Only what the lift sets: the rest is the programme's.
            let workouts: Vec<String> = program
                .workouts
                .iter()
                .filter(|w| w.exercises.contains(&e.key))
                .map(|w| w.id.clone())
                .collect();
            if !workouts.is_empty() {
                out["in_workouts"] = json!(workouts);
            }
            if !e.settings.is_empty() {
                out["settings"] = json!(e.settings);
            }
            if v["measure"] != "reps" {
                out["measure"] = v["measure"].clone();
            }
            if e.per_side {
                out["per_side"] = json!(true);
            }
            if e.one_dumbbell {
                out["one_dumbbell"] = json!(true);
            }
            if !e.tempo.is_empty() {
                out["tempo"] = json!(e.tempo);
            }
            out
        })
        .collect();
    let total = matching.len();
    json!({
        "found": total,
        "shown": total.min(limit),
        "exercises": matching.into_iter().take(limit).collect::<Vec<_>>(),
        "muscles": program.muscles.iter().map(|m| json!({
            "key": m.key, "name": m.name, "tracked": m.tracked,
        })).collect::<Vec<_>>(),
    })
}

/// The workout library and its plans, as `list_library` gives them.
fn library() -> Value {
    json!({
        "workouts": schlift_core::template_library::library().iter().map(|t| json!({
            "library_id": t.id, "name": t.name, "group": t.group_label, "blurb": t.blurb, "exercises": t.exercises,
        })).collect::<Vec<_>>(),
        "plans": schlift_core::template_library::plans().iter().map(|p| json!({
            "id": p.id, "name": p.name, "blurb": p.blurb, "workouts": p.library_ids,
        })).collect::<Vec<_>>(),
    })
}

fn problems(problems: &[schlift_core::pb::ProgramProblem]) -> Vec<Value> {
    problems
        .iter()
        .map(|p| json!({ "path": p.path, "message": p.message, "error": p.error }))
        .collect()
}

/// Where the person stands, for an assistant.
/// One path of the program; a lift with its settings as they are now,
/// where each comes from, and each workout's own way of doing it.
fn program_part(account: &Account, path: &str, now: i64) -> Result<Value, String> {
    let program = &account.program;
    let value = edit::part(program, path)?;
    let Some(key) = path
        .strip_prefix("exercises[")
        .and_then(|rest| rest.strip_suffix(']'))
    else {
        return Ok(json!({ "value": value }));
    };
    let phase = schlift_core::phase::at(account, program, now).map(|at| at.phase);
    let at = |workout| Context {
        workout,
        phase: phase.as_ref(),
    };
    let resolved = |workout| {
        let r = program.resolve(key, at(workout));
        json!({
            "sets": r.sets,
            "reps": if r.rep_low == r.rep_high { json!(r.rep_low) } else { json!([r.rep_low, r.rep_high]) },
            "rest_seconds": r.rest_seconds,
            "warmups": r.warmups,
            "progression": r.progression,
            "scheme": r.scheme,
        })
    };
    let from = |workout| -> serde_json::Map<String, Value> {
        program
            .sources(key, at(workout))
            .into_iter()
            .map(|(field, path)| (field.to_string(), json!(path)))
            .collect()
    };
    let in_workouts: Vec<Value> = program
        .workouts
        .iter()
        .filter(|w| w.lifts.contains_key(key))
        .map(|w| json!({ "workout": w.id, "resolved": resolved(Some(&w.id)), "from": from(Some(&w.id)) }))
        .collect();
    Ok(json!({
        "value": value,
        "phase": phase.as_ref().map(|p| &p.id),
        "resolved": resolved(None),
        "from": from(None),
        "in_workouts": in_workouts,
    }))
}

fn profile(account: &Account, now: i64) -> Value {
    let view = View::new(account, now);
    let home = view.home();
    let planner = Planner::new(account, now);
    let program = &account.program;
    let unit = match account.unit() {
        schlift_core::weight_units::AppWeightUnit::Kg => "kg",
        schlift_core::weight_units::AppWeightUnit::Lb => "lb",
    };
    let lifts: Vec<Value> = home
        .plans
        .iter()
        .filter(|p| p.last_performed_at_ms > 0)
        .filter_map(|p| {
            let d = p.decision.as_ref()?;
            let walk = planner.walk(&d.exercise);
            Some(json!({
                "exercise": d.exercise,
                "name": program.exercise(&d.exercise).map(|e| e.name.clone()).unwrap_or_default(),
                "sessions": walk.points.len(),
                "last_done": date(p.last_performed_at_ms),
                "estimated_max": walk.max.map(round),
                "last": walk.last.as_ref().map(|l| json!({ "weight_lb": round(l.weight), "reps": l.reps, "sets": l.sets })),
                "next": plan(d),
                "set_by_hand": p.overridden,
            }))
        })
        .collect();
    json!({
        "unit": unit,
        "weights_are": "pounds, whatever the unit",
        "program": home.program.as_ref().map(|s| json!({ "name": s.name, "author": s.author, "note": s.note })),
        "phase": home.phase.as_ref().map(|p| json!({
            "id": p.phase_id, "name": p.name, "week": p.week, "weeks": p.weeks,
            "scale": p.scale, "deload_now": p.detour, "next": p.next_name,
        })),
        "workouts": home.templates.iter().map(|t| json!({
            "id": t.id, "name": t.name, "exercises": t.exercises, "rotation": t.in_rotation,
        })).collect::<Vec<_>>(),
        "suggested_next": home.suggested_template_id,
        "finished_workouts": view.finished().len(),
        "starting_weights_lb": account.starting_weights,
        "body_weight_lb": account.body_weights.last().map(|b| round(kg_to_pounds(b.weight_kg))),
        "set_by_hand": account.overrides.iter().map(|(k, o)| json!({
            "exercise": k, "weight_lb": round(o.weight), "reps": o.reps, "sets": o.sets, "on": date(o.at_ms),
        })).collect::<Vec<_>>(),
        "this_week": home.volume.iter().map(|v| json!({
            "muscle": v.key, "hard_sets": round(v.completed_sets_7d), "target": [v.target_low, v.target_high],
        })).collect::<Vec<_>>(),
        "recovering": home.recovery.iter().filter(|r| !r.recovered).map(|r| json!({
            "muscle": r.key, "hours_left": r.hours_remaining,
        })).collect::<Vec<_>>(),
        "lifts": lifts,
    })
}

/// Finished workouts, newest first.
fn history(
    account: &Account,
    exercise: Option<&str>,
    since: Option<i64>,
    limit: usize,
    now: i64,
) -> Value {
    let view = View::new(account, 0);
    // The workout under way first, as far as it has got: the set just done
    // is in it (the server folds what the phone sent a moment ago).
    let workouts: Vec<Value> = account
        .active_workout()
        .into_iter()
        .chain(view.finished())
        .filter(|r| since.is_none_or(|s| r.workout.started_at_ms >= s))
        .filter(|r| exercise.is_none_or(|e| r.proposed_sets.iter().any(|s| s.exercise == e)))
        .take(limit)
        .map(|r| {
            let mut keys: Vec<&str> = Vec::new();
            for s in &r.proposed_sets {
                if !keys.contains(&s.exercise.as_str()) && exercise.is_none_or(|e| e == s.exercise) {
                    keys.push(&s.exercise);
                }
            }
            let under_way = r.workout.ended_at_ms == 0;
            let end = if under_way { now } else { r.workout.ended_at_ms };
            json!({
                "id": r.workout.id,
                "date": date(r.workout.started_at_ms),
                "name": r.workout.name,
                "under_way": under_way,
                "minutes": (end - r.workout.started_at_ms) / 60_000,
                // The rest running now, in seconds left, while one is.
                "resting_seconds_left": under_way
                    .then(|| r.completed_sets.iter().filter(|c| c.ended_at_ms > 0).max_by_key(|c| c.ended_at_ms))
                    .flatten()
                    .map(|c| (c.rest_until_ms - now) / 1000)
                    .filter(|left| *left > 0),
                // How long since the last set this server has: a phone
                // offline holds what it has logged since.
                "last_set_minutes_ago": under_way
                    .then(|| r.completed_sets.iter().map(|c| c.ended_at_ms).filter(|t| *t > 0).max())
                    .flatten()
                    .map(|t| (now - t) / 60_000),
                "workout_id": r.workout.template_id,
                // What they wrote: on the workout, or a set (its id).
                "notes": r.workout.notes.iter().filter(|n| !n.draft).map(|n| {
                    let mut note = json!({ "text": n.text });
                    if under_way {
                        note["id"] = json!(n.id);
                    }
                    if !n.set_id.is_empty() {
                        note["set"] = json!(n.set_id);
                    }
                    note
                }).collect::<Vec<_>>(),
                "lifts": keys.iter().map(|key| {
                    let planned = r.decision(key);
                    let done_ids = done_set_ids(&r.completed_sets);
                    // A lift still being done (a set left to do) shows its
                    // taken-out sets, marked, so one can be put back
                    // (cancel: false); a lift taken out doesn't.
                    let going = under_way
                        && r.proposed_sets.iter().any(|s| {
                            s.exercise == *key && !s.cancelled && !done_ids.contains(&s.id)
                        });
                    let sets: Vec<Value> = r.proposed_sets.iter()
                        .filter(|s| s.exercise == *key && (!s.cancelled || going))
                        .map(|s| {
                            let done = r.completed_sets.iter().find(|c| c.proposed_set_id == s.id && c.ended_at_ms > 0);
                            let mut set = json!({
                                "kind": if s.calibration { "ramp" } else if s.warmup { "warmup" } else { "working" },
                                "target": format!("{} × {}", s.target_reps, round(s.target_weight)),
                                "done": done.map(|c| format!("{} × {}", c.actual_reps, round(c.actual_weight))),
                            });
                            // The ids the live stream's events name, for
                            // the workout it is following.
                            if under_way {
                                set["id"] = json!(s.id);
                                if let Some(c) = done {
                                    set["done_id"] = json!(c.id);
                                }
                                set["rest_seconds"] = json!(s.rest_seconds);
                                if !s.group.is_empty() {
                                    set["group"] = json!(s.group);
                                }
                                if s.skipped {
                                    set["skipped"] = json!(true);
                                }
                                if s.cancelled {
                                    set["taken_out"] = json!(true);
                                }
                                if s.amrap {
                                    set["amrap"] = json!(true);
                                }
                                if let Some(rir) = s.target_rir {
                                    set["rir"] = json!(rir);
                                }
                                if !s.tempo.is_empty() {
                                    set["tempo"] = json!(s.tempo);
                                }
                            }
                            set
                        })
                        .collect();
                    json!({ "exercise": key, "plan": planned.map(plan), "sets": sets })
                }).collect::<Vec<_>>(),
            })
        })
        .collect();
    json!({ "weights_are": "pounds", "workouts": workouts })
}

/// One of `edit_workout`'s changes, for its input schema: built a few
/// properties at a time, as one `json!` this deep is past the macro's limit.
fn change_schema() -> Value {
    let strings = json!({ "type": "array", "items": { "type": "string" } });
    let string = json!({ "type": "string" });
    let seconds = json!({ "type": "integer", "minimum": 0, "maximum": 3600 });
    let properties = json!({
        "add": strings, "remove": string, "adjust": string, "order": strings,
        "set": string, "rest": string, "rest_now": seconds, "group": strings,
        "ungroup": strings, "skip_warmups": string, "log_set": string,
        "fix_set": string, "undo_set": string,
        "note": { "type": "string", "maxLength": 2000 },
        "note_set": string, "note_id": string,
        "end": { "type": "boolean" },
        "weight_lb": { "type": "number", "minimum": 0 },
        "reps": { "type": "integer", "minimum": 0 },
        "sets": { "type": "integer", "minimum": 0, "maximum": 20 },
        "rest_seconds": seconds,
        "amrap": { "type": "boolean" },
        "rir": { "type": "integer", "minimum": -1, "maximum": 10 },
        "tempo": { "type": "string", "maxLength": 20 },
        "skipped": { "type": "boolean" },
        "cancel": { "type": "boolean" },
        "rating": { "type": "integer", "minimum": 0, "maximum": 4 },
        "start_set": string, "answer": string,
        "reps_left": { "type": "string", "enum": ["0-1", "2-4", "5+"] },
        "jump_lb": { "type": "number", "minimum": 0 },
        "discard": { "type": "boolean" }
    });
    json!({ "type": "object", "properties": properties })
}

/// The kinds of change `edit_workout` takes, each named by its key.
const KINDS: [&str; 18] = [
    "add",
    "remove",
    "adjust",
    "order",
    "set",
    "rest",
    "rest_now",
    "group",
    "ungroup",
    "skip_warmups",
    "log_set",
    "fix_set",
    "undo_set",
    "note",
    "end",
    "start_set",
    "answer",
    "discard",
];

/// The changes `edit_workout` was sent, checked for their number.
fn workout_change_list(arguments: &Value) -> Result<&Vec<Value>, Failure> {
    let Some(changes) = arguments.get("changes").and_then(Value::as_array) else {
        return Err(Failure::Tool("send `changes`: a list of changes".into()));
    };
    if changes.is_empty() || changes.len() > 50 {
        return Err(Failure::Tool("send 1 to 50 changes".into()));
    }
    Ok(changes)
}

/// One of `edit_workout`'s changes as the app's own workout mutation, on
/// the workout under way as the changes before it left it. A change naming
/// what the workout doesn't have, or with nothing to do, is refused here
/// with what it got wrong.
fn workout_change(account: &Account, i: usize, c: &Value) -> Result<WorkoutMutation, Failure> {
    use workout_mutation::Mutation as M;
    let Some(workout) = account.active_workout() else {
        return Err(Failure::Tool(
            "no workout is under way: edit_workout changes one they are doing now".into(),
        ));
    };
    let workout_id = workout.workout.id.clone();
    let mut lifts: Vec<String> = Vec::new();
    for s in workout.proposed_sets.iter().filter(|s| !s.cancelled) {
        if !lifts.contains(&s.exercise) {
            lifts.push(s.exercise.clone());
        }
    }
    let bad =
        |i: usize, why: String| Failure::Tool(format!("changes[{i}]: {why}; nothing changed"));
    let lift = |lifts: &[String], i: usize, key: &str| -> Result<String, Failure> {
        if lifts.iter().any(|l| l == key) {
            Ok(key.to_string())
        } else {
            Err(bad(
                i,
                format!(
                    "`{key}` isn't in this workout (it has {})",
                    lifts.join(", ")
                ),
            ))
        }
    };
    let number = |c: &Value, name: &str| c.get(name).and_then(Value::as_f64);
    {
        let named = KINDS
            .into_iter()
            .filter(|k| c.get(*k).is_some())
            .collect::<Vec<_>>();
        if named.len() != 1 {
            return Err(bad(
                i,
                format!("each change is one of {}", KINDS.join(", ")),
            ));
        }
        let mutation = match named[0] {
            "add" => {
                let keys = strings(c, "add").unwrap_or_default();
                if keys.is_empty() {
                    return Err(bad(i, "`add` lists the exercise keys to add".into()));
                }
                if let Some(k) = keys.iter().find(|k| account.program.exercise(k).is_none()) {
                    return Err(bad(
                        i,
                        format!("no exercise `{k}` (list_exercises finds one)"),
                    ));
                }
                M::AddExercises(AddExercisesRequest {
                    workout_id: workout_id.clone(),
                    exercises: keys,
                })
            }
            "remove" => M::RemoveExercise(RemoveExerciseRequest {
                workout_id: workout_id.clone(),
                exercise: lift(&lifts, i, c["remove"].as_str().unwrap_or_default())?,
            }),
            "adjust" => {
                let exercise = lift(&lifts, i, c["adjust"].as_str().unwrap_or_default())?;
                if ["weight_lb", "reps", "sets"]
                    .iter()
                    .all(|k| c.get(*k).is_none())
                {
                    return Err(bad(
                        i,
                        "`adjust` changes weight_lb, reps or sets: give one".into(),
                    ));
                }
                // Left out: the weight it's planned at now.
                let weight = match number(c, "weight_lb") {
                    Some(w) if w >= 0.0 => w,
                    Some(_) => return Err(bad(i, "`weight_lb` is 0 or more".into())),
                    // Where it is now: the last change, not the plan.
                    None => match workout.decision(&exercise) {
                        Some(_) => f64::from(workout.planned_weight(&exercise)),
                        None => {
                            return Err(bad(
                                i,
                                format!("{exercise} has no plan to keep; give `weight_lb`"),
                            ))
                        }
                    },
                };
                M::AdjustExerciseWeight(AdjustExerciseWeightRequest {
                    workout_id: workout_id.clone(),
                    exercise,
                    working_weight: weight as f32,
                    target_reps: number(c, "reps").unwrap_or(0.0).clamp(0.0, 1000.0) as i32,
                    sets: number(c, "sets").unwrap_or(0.0).clamp(0.0, 20.0) as i32,
                })
            }
            "order" => {
                let keys = strings(c, "order").unwrap_or_default();
                for k in &keys {
                    lift(&lifts, i, k)?;
                }
                M::ReorderExercises(ReorderExercisesRequest {
                    workout_id: workout_id.clone(),
                    exercises: keys,
                })
            }
            "skip_warmups" => M::SkipWarmups(SkipWarmupsRequest {
                workout_id: workout_id.clone(),
                exercise: lift(&lifts, i, c["skip_warmups"].as_str().unwrap_or_default())?,
                proposed_set_id: String::new(),
            }),
            "set" => {
                let id = c["set"].as_str().unwrap_or_default();
                let Some(set) = workout.proposed_sets.iter().find(|s| s.id == id) else {
                    return Err(bad(
                        i,
                        format!("no set `{id}` in this workout (get_history's id)"),
                    ));
                };
                let int = |name: &str| number(c, name).map(|n| n as i32);
                let plan = SetPlan {
                    proposed_set_id: set.id.clone(),
                    target_weight: number(c, "weight_lb").map(|w| w as f32),
                    target_reps: int("reps"),
                    rest_seconds: int("rest_seconds"),
                    amrap: c.get("amrap").and_then(Value::as_bool),
                    target_rir: int("rir"),
                    tempo: c.get("tempo").and_then(Value::as_str).map(str::to_string),
                    skipped: c.get("skipped").and_then(Value::as_bool),
                    cancelled: c.get("cancel").and_then(Value::as_bool),
                };
                if plan
                    == (SetPlan {
                        proposed_set_id: set.id.clone(),
                        ..Default::default()
                    })
                {
                    return Err(bad(i, "`set` changes nothing: give what changes (weight_lb, reps, rest_seconds, amrap, rir, tempo, skipped or cancel)".into()));
                }
                M::PlanSets(PlanSetsRequest {
                    workout_id: workout_id.clone(),
                    sets: vec![plan],
                })
            }
            "rest" => {
                let which = c["rest"].as_str().unwrap_or_default();
                if which != "all" {
                    lift(&lifts, i, which)?;
                }
                let Some(rest) = number(c, "rest_seconds").map(|r| r as i32) else {
                    return Err(bad(i, "`rest` needs `rest_seconds`".into()));
                };
                let done = done_set_ids(&workout.completed_sets);
                let sets: Vec<SetPlan> = workout
                    .proposed_sets
                    .iter()
                    .filter(|s| {
                        (which == "all" || s.exercise == which)
                            && !s.cancelled
                            && !done.contains(&s.id)
                    })
                    .map(|s| SetPlan {
                        proposed_set_id: s.id.clone(),
                        rest_seconds: Some(rest),
                        ..Default::default()
                    })
                    .collect();
                if sets.is_empty() {
                    return Err(bad(i, "no sets left to do there".into()));
                }
                M::PlanSets(PlanSetsRequest {
                    workout_id: workout_id.clone(),
                    sets,
                })
            }
            "rest_now" => {
                let rest = number(c, "rest_now").unwrap_or(0.0) as i32;
                let Some(last) = workout
                    .completed_sets
                    .iter()
                    .filter(|d| d.ended_at_ms > 0)
                    .max_by_key(|d| d.ended_at_ms)
                else {
                    return Err(bad(i, "no set is done yet, so no rest is running".into()));
                };
                M::PlanSets(PlanSetsRequest {
                    workout_id: workout_id.clone(),
                    sets: vec![SetPlan {
                        proposed_set_id: last.proposed_set_id.clone(),
                        rest_seconds: Some(rest),
                        ..Default::default()
                    }],
                })
            }
            "group" => {
                let keys = strings(c, "group").unwrap_or_default();
                if keys.len() < 2 {
                    return Err(bad(i, "`group` lists two lifts or more".into()));
                }
                for k in &keys {
                    lift(&lifts, i, k)?;
                }
                M::GroupExercises(GroupExercisesRequest {
                    workout_id: workout_id.clone(),
                    exercises: keys,
                    rest_seconds: number(c, "rest_seconds").unwrap_or(0.0) as i32,
                })
            }
            "ungroup" => {
                let keys = strings(c, "ungroup").unwrap_or_default();
                if keys.is_empty() {
                    return Err(bad(i, "`ungroup` lists the lifts to take out".into()));
                }
                for k in &keys {
                    lift(&lifts, i, k)?;
                }
                M::UngroupExercises(UngroupExercisesRequest {
                    workout_id: workout_id.clone(),
                    exercises: keys,
                })
            }
            "log_set" => {
                let id = c["log_set"].as_str().unwrap_or_default();
                let Some(set) = workout
                    .proposed_sets
                    .iter()
                    .find(|s| s.id == id && !s.cancelled)
                else {
                    return Err(bad(
                        i,
                        format!("no set `{id}` to do in this workout (get_history's id)"),
                    ));
                };
                if done_set_ids(&workout.completed_sets).contains(&set.id) {
                    return Err(bad(
                        i,
                        format!("set `{id}` is done already: fix_set corrects it"),
                    ));
                }
                M::CompleteSet(CompleteSetRequest {
                    workout_id: workout_id.clone(),
                    proposed_set_id: set.id.clone(),
                    actual_reps: number(c, "reps")
                        .map_or(set.target_reps, |r| r.clamp(0.0, 1000.0) as i32),
                    actual_weight: number(c, "weight_lb")
                        .map_or(set.target_weight, |w| w.max(0.0) as f32),
                    completed_at_ms: 0,
                })
            }
            "undo_set" => {
                let id = c["undo_set"].as_str().unwrap_or_default();
                if !workout.completed_sets.iter().any(|d| d.id == id) {
                    return Err(bad(
                        i,
                        format!("no done set `{id}` in this workout (get_history's done_id)"),
                    ));
                }
                M::DeleteCompletedSet(DeleteCompletedSetRequest {
                    workout_id: workout_id.clone(),
                    completed_set_id: id.to_string(),
                })
            }
            "note" => {
                let text = c["note"].as_str().unwrap_or_default().trim().to_string();
                let note_id = c["note_id"].as_str().unwrap_or_default().to_string();
                if text.is_empty() && note_id.is_empty() {
                    return Err(bad(
                        i,
                        "`note` is the note's text; empty, with note_id, takes it out".into(),
                    ));
                }
                if !note_id.is_empty() && !workout.workout.notes.iter().any(|n| n.id == note_id) {
                    return Err(bad(
                        i,
                        format!("no note {note_id:?}: get_history's notes give their ids"),
                    ));
                }
                M::WriteNote(WriteWorkoutNoteRequest {
                    workout_id: workout_id.clone(),
                    note_id,
                    text,
                    set_id: c["note_set"].as_str().unwrap_or_default().to_string(),
                    draft: false,
                })
            }
            "start_set" => {
                let id = c["start_set"].as_str().unwrap_or_default();
                let Some(set) = workout
                    .proposed_sets
                    .iter()
                    .find(|s| s.id == id && !s.cancelled)
                else {
                    return Err(bad(
                        i,
                        format!("no set `{id}` to do in this workout (get_history's id)"),
                    ));
                };
                M::StartSet(StartSetRequest {
                    workout_id: workout_id.clone(),
                    proposed_set_id: set.id.clone(),
                    started_at_ms: 0,
                })
            }
            "answer" => {
                let id = c["answer"].as_str().unwrap_or_default();
                let Some(set) = workout.proposed_sets.iter().find(|s| s.id == id) else {
                    return Err(bad(
                        i,
                        format!("no set `{id}` in this workout (get_history's id)"),
                    ));
                };
                let reps_left = match c.get("reps_left").and_then(Value::as_str) {
                    Some("0-1") => RepsLeft::ZeroToOne,
                    Some("2-4") => RepsLeft::TwoToFour,
                    Some("5+") => RepsLeft::FivePlus,
                    _ => {
                        return Err(bad(
                            i,
                            "`answer` needs `reps_left`: \"0-1\", \"2-4\" or \"5+\"".into(),
                        ))
                    }
                } as i32;
                if set.calibration {
                    M::AnswerRung(AnswerRungRequest {
                        workout_id: workout_id.clone(),
                        proposed_set_id: set.id.clone(),
                        reps_left,
                        jump_lb: number(c, "jump_lb").unwrap_or(0.0).max(0.0) as f32,
                    })
                } else {
                    M::AnswerEffort(AnswerEffortRequest {
                        workout_id: workout_id.clone(),
                        proposed_set_id: set.id.clone(),
                        reps_left,
                    })
                }
            }
            "discard" => {
                return Err(bad(
                    i,
                    "`discard` is a change of its own: send it alone".into(),
                ));
            }
            "end" => {
                if c["end"].as_bool() != Some(true) {
                    return Err(bad(i, "`end` is true to end the workout".into()));
                }
                M::EndWorkout(EndWorkoutRequest {
                    workout_id: workout_id.clone(),
                    ended_at_ms: 0,
                    rating: number(c, "rating").map(|r| r.clamp(0.0, 4.0) as i32),
                })
            }
            _ => {
                let id = c["fix_set"].as_str().unwrap_or_default();
                let Some(done) = workout.completed_sets.iter().find(|d| d.id == id) else {
                    return Err(bad(
                        i,
                        format!("no done set `{id}` in this workout (get_history's done_id)"),
                    ));
                };
                M::EditCompletedSet(EditCompletedSetRequest {
                    workout_id: workout_id.clone(),
                    completed_set_id: done.id.clone(),
                    actual_reps: number(c, "reps")
                        .map_or(done.actual_reps, |r| r.clamp(0.0, 1000.0) as i32),
                    actual_weight: number(c, "weight_lb")
                        .map_or(done.actual_weight, |w| w.max(0.0) as f32),
                })
            }
        };
        Ok(WorkoutMutation {
            mutation: Some(mutation),
        })
    }
}

/// A list of strings argument, or None when it isn't given.
fn strings(arguments: &Value, name: &str) -> Option<Vec<String>> {
    arguments.get(name).and_then(Value::as_array).map(|a| {
        a.iter()
            .filter_map(Value::as_str)
            .map(str::to_string)
            .collect()
    })
}

/// `3×8 @ 135`: sets, reps and weight in a few characters.
fn scheme(sets: i32, reps: i32, weight: f32) -> String {
    format!("{sets}×{reps} @ {}", round(weight))
}

/// Told with a summary whose new lifts ramped with no `maxes`.
const RAMP_NOTE: &str = "Lifts marked `ramp` were never done: their first session ramps up to find a working weight. With no `maxes` for them the simulated lifter is a stand-in (two rungs in full, the third one rep short), so the weights after the ramp say nothing about this person. Give `maxes` (estimated one-rep max, lb) to see where they'd settle, or judge only the ramp and the progression after it.";

/// Sets as done, runs of the same weight and reps together:
/// `1×5 @ 185, 3×8 @ 155`.
fn sets_done(sets: &[(f32, i32)]) -> String {
    let mut runs: Vec<(i32, f32, i32)> = Vec::new();
    for &(weight, reps) in sets {
        match runs.last_mut() {
            Some((n, w, r)) if *w == weight && *r == reps => *n += 1,
            _ => runs.push((1, weight, reps)),
        }
    }
    runs.iter()
        .map(|(n, w, r)| scheme(*n, *r, *w))
        .collect::<Vec<_>>()
        .join(", ")
}

/// A simulation per lift: one line a session and where it starts and ends,
/// for `simulate_program`'s `summary`. A forward session says each set as
/// done; a new lift's first one, its ramp.
fn summary(
    workouts: &[schlift_core::pb::SimulatedWorkout],
    details: &[schlift_core::simulate::ForwardDetail],
    shown: &dyn Fn(&str) -> bool,
) -> Vec<Value> {
    let mut lifts: Vec<(String, Vec<String>, Vec<String>)> = Vec::new();
    // A lift whose number isn't reps, and what it counts.
    let mut measures: Vec<(String, &str)> = Vec::new();
    for (i, w) in workouts.iter().enumerate() {
        for l in w.lifts.iter().filter(|l| shown(&l.exercise)) {
            let Some(d) = l.decision.as_ref() else {
                continue;
            };
            match schlift_core::pb::Measure::try_from(d.measure) {
                Ok(schlift_core::pb::Measure::Seconds) => {
                    measures.push((l.exercise.clone(), "seconds"))
                }
                Ok(schlift_core::pb::Measure::Metres) => {
                    measures.push((l.exercise.clone(), "metres"))
                }
                _ => {}
            }
            let done = i
                .checked_sub(workouts.len() - details.len())
                .and_then(|i| details.get(i))
                .and_then(|f| f.lifts.iter().find(|x| x.exercise == l.exercise));
            let mut planned = if d.calibration {
                "ramp".to_string()
            } else {
                scheme(d.sets, d.reps, d.weight)
            };
            if !d.scheme.is_empty() && d.scheme != "straight" {
                planned.push_str(&format!(" ({})", d.scheme));
            }
            let mut line = format!(
                "{} {}{planned}",
                date(w.at_ms),
                if w.past { "(past) " } else { "" }
            );
            if d.max > 0.0 && !d.calibration {
                line.push_str(&format!(" · max {}", round(d.max)));
            }
            if let Some(then) = l.recorded.as_ref() {
                let then = scheme(then.sets, then.reps, then.weight);
                if then != planned {
                    line.push_str(&format!(" · was {then}"));
                }
            }
            match done {
                Some(x) => {
                    if !x.ramp.is_empty() {
                        let rungs: Vec<String> = x
                            .ramp
                            .iter()
                            .map(|(w, r)| format!("{r} @ {}", round(*w)))
                            .collect();
                        line.push_str(&format!(" {} → settled", rungs.join(", ")));
                    } else {
                        line.push_str(" · did");
                    }
                    line.push_str(&format!(
                        " {} {}",
                        sets_done(&x.working),
                        if l.hit { "hit" } else { "short" }
                    ));
                }
                None => line.push_str(&format!(
                    " · did {} @ {} {}",
                    l.done_reps,
                    round(l.done_weight),
                    if l.hit { "hit" } else { "short" }
                )),
            }
            match lifts.iter_mut().find(|(k, _, _)| *k == l.exercise) {
                Some((_, lines, plans)) => {
                    lines.push(line);
                    plans.push(planned);
                }
                None => lifts.push((l.exercise.clone(), vec![line], vec![planned])),
            }
        }
    }
    lifts
        .into_iter()
        .map(|(exercise, sessions, plans)| {
            let mut out = json!({
                "exercise": exercise,
                "from": plans.first(),
                "to": plans.last(),
                "sessions": sessions,
            });
            if let Some((_, measure)) = measures.iter().find(|(k, _)| *k == exercise) {
                out["counts"] = json!(measure);
            }
            out
        })
        .collect()
}

/// What a forward run should tell an assistant beyond its numbers: maxes
/// it gave that nothing used, ramps that ran out of rungs before the max
/// it gave.
fn run_notes(
    details: &[schlift_core::simulate::ForwardDetail],
    maxes_given: &[String],
) -> Vec<String> {
    let mut notes = Vec::new();
    let lifts: Vec<&schlift_core::simulate::LiftDone> =
        details.iter().flat_map(|d| &d.lifts).collect();
    let unused: Vec<&str> = maxes_given
        .iter()
        .filter(|k| {
            !lifts
                .iter()
                .any(|l| l.exercise == **k && !l.ramp.is_empty())
        })
        .map(String::as_str)
        .collect();
    if !unused.is_empty() {
        notes.push(format!(
            "maxes not used for {}: only a lift never done ramps (a bodyweight lift doesn't; it starts at the bottom of its range), and only in a workout the run did",
            unused.join(", ")
        ));
    }
    let mut capped: Vec<&str> = lifts
        .iter()
        .filter(|l| l.ramp_capped && maxes_given.contains(&l.exercise))
        .map(|l| l.exercise.as_str())
        .collect();
    capped.dedup();
    if !capped.is_empty() {
        notes.push(format!(
            "{}: the ramp ran out of rungs (calibration.max_rungs) before the max you gave, and settled where it stopped. The app does the same for this person unless they type a bigger jump on a rung; calibration.rung_factor and max_rungs change it for every new lift",
            capped.join(", ")
        ));
    }
    notes
}

/// `simulate_program`'s `maxes`: exercise key to a max over 0.
fn maxes(arguments: &Value) -> Result<std::collections::HashMap<String, f32>, Failure> {
    let Some(given) = arguments.get("maxes") else {
        return Ok(Default::default());
    };
    let Some(given) = given.as_object() else {
        return Err(Failure::Tool(
            "maxes is an object: {\"exercise_key\": one-rep max in lb}".into(),
        ));
    };
    given
        .iter()
        .map(|(key, max)| match max.as_f64() {
            Some(m) if m > 0.0 && m < 5000.0 => Ok((key.clone(), m as f32)),
            _ => Err(Failure::Tool(format!(
                "maxes.{key}: a one-rep max in lb (reps for a bodyweight lift), over 0"
            ))),
        })
        .collect()
}

/// One part of the guide: the heading that matches `name` (any case,
/// backticks ignored; a word of it is enough) down to the next heading as
/// high. An unknown name lists the headings.
fn guide_section(name: &str) -> String {
    let want = name.trim().trim_matches('`').to_lowercase();
    let headings: Vec<(usize, usize, String)> = FULL_GUIDE
        .lines()
        .enumerate()
        .filter_map(|(i, line)| {
            let level = line.chars().take_while(|c| *c == '#').count();
            (level > 1 && line[level..].starts_with(' ')).then(|| {
                (
                    i,
                    level,
                    line[level..].trim().replace('`', "").to_lowercase(),
                )
            })
        })
        .collect();
    let found = headings
        .iter()
        .find(|(_, _, h)| *h == want)
        .or_else(|| {
            headings
                .iter()
                .find(|(_, _, h)| h.split_whitespace().any(|w| w == want))
        })
        .or_else(|| headings.iter().find(|(_, _, h)| h.contains(&want)));
    let Some(&(start, level, _)) = found else {
        let names: Vec<&str> = headings.iter().map(|(_, _, h)| h.as_str()).collect();
        return format!("No section {name:?}. Sections: {}", names.join(", "));
    };
    let end = headings
        .iter()
        .find(|(i, l, _)| *i > start && *l <= level)
        .map_or(usize::MAX, |(i, _, _)| *i);
    FULL_GUIDE
        .lines()
        .enumerate()
        .filter(|(i, _)| *i >= start && *i < end)
        .map(|(_, l)| l)
        .collect::<Vec<_>>()
        .join("\n")
}

/// Each lift's sessions over time, for `get_progress`.
fn progress(account: &Account, now: i64, exercise: Option<&str>, since: i64) -> Value {
    let all = View::new(account, now).get_exercise_progress();
    let lifts: Vec<Value> = all
        .exercises
        .iter()
        .filter(|e| exercise.is_none_or(|k| k == e.exercise))
        .filter_map(|e| {
            let points: Vec<Value> = e
                .points
                .iter()
                .filter(|p| p.date_ms >= since)
                .map(|p| {
                    json!({
                        "date": date(p.date_ms),
                        "top_set": format!("{} × {}", p.top_reps, round(p.top_weight)),
                        "sets": p.sets,
                        "volume_lb": round(p.volume),
                        "estimated_max": round(p.estimated_max),
                    })
                })
                .collect();
            (!points.is_empty()).then(|| {
                json!({
                    "exercise": e.exercise,
                    "name": e.name,
                    "bodyweight": e.bodyweight,
                    "max_is": if e.bodyweight { "reps" } else { "pounds" },
                    "sessions": points,
                })
            })
        })
        .collect();
    json!({ "workouts": all.workout_count, "lifts": lifts })
}
