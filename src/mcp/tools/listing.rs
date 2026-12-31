//! The tools as listed: their names, descriptions and what each takes.

use super::*;

fn schema(properties: Value, required: &[&str]) -> Value {
    json!({ "type": "object", "properties": properties, "required": required })
}

fn program_property() -> Value {
    json!({
        "description": "Start from a whole program document, for a full rewrite (an object, or its JSON as a string). Built-in exercises it leaves out are added back. Usually send `edits` instead",
        "type": ["object", "string"]
    })
}

fn draft_property() -> Value {
    json!({
        "description": "Start from a draft simulate_program returned (its `draft`), instead of sending its edits again. A draft made for another account is adapted to this one by simulate_program (then set that new draft)",
        "type": "string"
    })
}

fn plan_property() -> Value {
    json!({
        "description": "Start from a library plan (an id from list_library), merged in as choosing it on the phone does: its workouts added (those already kept stay), made the rotation in the plan's order, its rules taken in",
        "type": "string"
    })
}

fn from_user_property() -> Value {
    json!({
        "description": "Start from someone's current programme (\"me\", or the id or username of one of your person's friends), made this account's: its own lifts, history keys and workout ids kept",
        "type": "string"
    })
}

fn starting_weights_property() -> Value {
    json!({
        "description": "What they lift now, by exercise key, set with the programme in the same Accept: {\"squat\": {\"weight_lb\": 185, \"reps\": 5}} (as set_weight: their working weight and the reps they do at it, not a max). A lift never done that has none finds its weight in its first session. At most 15",
        "type": "object",
        "additionalProperties": { "type": "object", "properties": {
            "weight_lb": { "type": "number", "minimum": 0 },
            "reps": { "type": "integer", "minimum": 1, "maximum": 100 },
            "sets": { "type": "integer", "minimum": 1, "maximum": 20 }
        }, "required": ["weight_lb", "reps"] }
    })
}

fn edits_property(small: bool) -> Value {
    json!({
        "description": "Changes, applied in order on top of the source (or, with no source, the current program), all or none. Each is {\"set\": path, \"value\": v}, {\"unset\": path}, {\"remove\": path} or {\"move\": path, \"before\": path-or-null}. A path is dot-separated, with exercises by key, workouts and phases by id: defaults.rest_seconds, exercises[squat].settings.reps, workouts[light].lifts.squat, phases[strength].settings.sets, workouts[upper_a].exercises, @MUSCLES@, time_off[0].days. Setting a named item that doesn't exist adds it; unset takes a setting back to the level under it@UNSET@. See read_guide's Editing section"
            .replace("@MUSCLES@", if small {
                "exercises[squat].trains.gluteus_maximus, muscle_groups[back].muscles[teres_major], muscle_groups[forearms].on_home"
            } else {
                "exercises[squat].weights.glutes, muscles[forearms].tracked"
            })
            .replace("@UNSET@", if small {
                ", and a built-in exercise or a standard muscle group (or one field of it) to the app's own"
            } else {
                ""
            }),
        "type": "array",
        "items": { "type": "object" },
        "maxItems": schlift_core::program::edit::MAX_EDITS
    })
}

/// The tools that change something: they say whose account (`user`),
/// always.
pub(super) const WRITES: &[&str] = &[
    "set_program",
    "edit_workout",
    "discard_workout",
    "start_phase",
    "set_weight",
    "record_body_weight",
    "sort_lift",
];

/// Every tool, as `tools/list` gives them: each but [`NOBODYS`] with
/// `user`, required on [`WRITES`].
pub fn list(set_options: bool, small_muscles: bool) -> Vec<Value> {
    let mut tools = tools(set_options, small_muscles);
    for tool in &mut tools {
        let name = tool["name"].as_str().unwrap_or_default().to_string();
        if NOBODYS.contains(&name.as_str()) {
            continue;
        }
        let write = WRITES.contains(&name.as_str());
        tool["inputSchema"]["properties"]["user"] = json!({
            "type": "string",
            "description": if write {
                "Whose account: \"me\" (your own person), or the id or username of one of your person's friends (get_profile's people). It isn't made but sent, and waits for their yes on their phone, your own person's too"
            } else {
                "Whose account: left out or \"me\", your own person's; or the id or username of one of your person's friends (get_profile's people)"
            }
        });
        if write {
            if let Some(required) = tool["inputSchema"]["required"].as_array_mut() {
                required.insert(0, json!("user"));
            }
        }
    }
    tools
}

/// Every tool. With `small`, those that speak of muscles as an account that
/// counts by small muscles has them.
pub(super) fn tools(set_options: bool, small: bool) -> Vec<Value> {
    let mut tools = all_tools(set_options, small);
    if small {
        small_muscles(&mut tools, set_options);
    }
    tools
}

/// What is different of the tools where sets are counted for small muscles.
fn small_muscles(tools: &mut Vec<Value>, set_options: bool) {
    let trains = json!({
        "type": "object",
        "additionalProperties": { "type": "number", "exclusiveMinimum": 0, "maximum": 1 },
        "description": "Without `into`: how much of a set each muscle it works gets, by a muscle's id or a group's name for its main ones, e.g. {\"side_delts\": 1, \"supraspinatus\": 0.5}"
    });
    for tool in tools.iter_mut() {
        match tool["name"].as_str().unwrap_or_default() {
            "read_guide" => {
                tool["description"] = json!("What a Schlift program is and every field in it: exercises (and how much of a set each of their muscles gets), muscle groups, workouts, settings and the levels they come from, phases, progressions (estimated_max, fixed, linear, double, cycle, percent_of_max, formula), schemes, the formula language and every planner number; and, under live, how to follow their training as it happens. Read it whole (about 11,000 tokens) before writing a program; to add an exercise or change a muscle group, sections editing, exercises and muscle_groups are enough. Takes no `user`.");
                tool["inputSchema"]["properties"]["section"]["description"] = json!("One part, by its heading: editing, exercises, trains, muscle_groups, workouts, settings, defaults, phases, deload, progressions, formula, schemes, override_sets, calibration, volume, recovery, equipment, example, live (any heading works; an unknown one lists them)");
            }
            "get_profile" => {
                tool["description"] = json!("Their unit, the starting weights of lifts they have done and hand-set weights; how far along each muscle group they aim for is this week (done_percent of target_sets) and which are still recovering (get_muscles has it by muscle); and for every lift they have done: sessions, when last, the estimated max, and what the program plans for it next. `changes`: what was sent to the account and waits for a yes, from anyone, and every change your person sent them (waiting, accepted, declined or withdrawn, why one no longer applies, when): look here for what became of yours. For your own person, `people`: the friends who let your person in, whose `user` you may pass.");
            }
            "set_program" => {
                let was = tool["description"].as_str().unwrap_or_default();
                tool["description"] = json!(format!("{was} Exercises and muscle groups are changed here too, with the same `edits` ({{\"set\": \"exercises[<new key>]\", \"value\": {{…}}}}, {{\"set\": \"muscle_groups[back].target\", \"value\": …}}): the answer's `exercises` and `muscle_groups` say what was understood, each exercise's muscles and what they come to for each group."));
            }
            "simulate_program" => {
                let was = tool["description"].as_str().unwrap_or_default();
                tool["description"] = json!(format!("{was} With `summary` or `sessions: 0`, `normal_week` says how much of each muscle group's weekly target the draft gives, beside what they get now, and the sets of each muscle that moves."));
                tool["inputSchema"]["properties"]["muscles"] = json!({ "type": "array", "items": { "type": "string" }, "description": "Muscles or groups whose weekly sets `normal_week` says even when they don't move" });
            }
            "list_exercises" => *tool = find_exercises(set_options),
            "list_unsorted_lifts" => {
                let was = tool["description"].as_str().unwrap_or_default();
                tool["description"] = json!(was.replace(
                    "the muscles guessed for it",
                    "the muscles guessed for it (`weights_guessed`, by muscle id)"
                ));
            }
            "sort_lift" => {
                let was = tool["description"].as_str().unwrap_or_default();
                tool["description"] = json!(was.replace("`weights` (what one working set counts for each muscle it trains, by the program's muscle keys: 1, 0.5, 0.25)", "`trains` (how much of a set each muscle it works gets, 1, 0.5 or 0.25, by a muscle's id or a group's name)"));
                if let Value::Object(fields) = &mut tool["inputSchema"]["properties"] {
                    fields.remove("weights");
                    fields.insert("trains".into(), trains.clone());
                }
            }
            _ => {}
        }
    }
    let at = tools.iter().position(|t| t["name"] == "list_exercises");
    tools.insert(at.unwrap_or(tools.len()), json!({
        "name": "get_muscles",
        "title": "Get the muscles and this week",
        "description": "How the last seven days stand for each muscle group: how much of its weekly target it has (done_percent: the average of its muscles', the bigger ones weighing more), the sets of each muscle in it that got any, those that lag behind the rest of it, the muscles it is short of (`short_of`, what would fill it most first: list_exercises' `short_of` finds what gives them), and the hours left until each has recovered. `group` gives one group whole, with the exercises its sets came from. `all` gives every small muscle by id and plain name, in its groups or in none: the ids an exercise's `trains` and a group's `muscles` take. Change a group with set_program's `edits`.",
        "inputSchema": schema(json!({
            "group": { "type": "string", "description": "One group, by id or name: back, chest, or one of their own" },
            "all": { "type": "boolean", "description": "Every muscle, with its id" },
            "weeks_ago": { "type": "integer", "minimum": 0, "maximum": 104, "description": "An earlier week instead: 1 is the seven days before these" }
        }), &[]),
        "annotations": { "readOnlyHint": true },
    }));
}

/// list_exercises where sets are counted for small muscles.
fn find_exercises(set_options: bool) -> Value {
    json!({
        "name": "list_exercises",
        "title": "Find exercises",
        "description": "Find an exercise, the app's or their own, before you put it in a workout or add one. `query` is any words of it in any order, and common short forms work (\"db incline press\", \"rdl\", \"lat machine\"); the best match is first, and a plain exercise before its variations. Each comes as a line: key, name, equipment, what one set of it counts for each of the app's own muscle groups (`groups`: 1 a whole set), how many variations of it there are, or which it is a variation of. `keys` reads up to 20 whole instead: the small muscles it works (`trains`), how to do it, what to do in its place (`other_ways`, the plainest with each other kind of equipment first), its settings, when it was last done.",
        "inputSchema": schema(json!({
            "query": { "type": "string", "description": "Words of its name, what loads it or a muscle it works, in any order: \"close grip bench\", \"cable rear delt\"" },
            "muscle": { "type": "string", "description": "Works this for half a set or more, most first: a muscle's id (soleus; each line then says how much of it) or a group (calves)" },
            "equipment": {
                "description": "Uses this equipment, or any of these (a home gym without cables or machines: [\"barbell\", \"dumbbell\", \"bodyweight\"])",
                "anyOf": [
                    { "type": "string", "enum": kits(set_options) },
                    { "type": "array", "items": { "type": "string", "enum": kits(set_options) } }
                ]
            },
            "variations_of": { "type": "string", "description": "This exercise and its variations, by key: bench_press" },
            "short_of": { "type": "string", "description": "What would fill a muscle group (id or name) this week: works a muscle it is short of (get_muscles' `short_of`), and what gives the most of the missing sets first" },
            "keys": { "type": "array", "items": { "type": "string" }, "description": "Read exactly these whole, at most 20; nothing else is needed with it" },
            "limit": { "type": "integer", "minimum": 1, "maximum": 100, "description": "At most this many lines (default 20); `found` says how many there are" }
        }), &[]),
        "annotations": { "readOnlyHint": true },
    })
}

fn all_tools(set_options: bool, small: bool) -> Vec<Value> {
    vec![
        json!({
            "name": "read_guide",
            "title": "Read the program guide",
            "description": "What a Schlift program is and every field in it: muscles, exercises (and the sets each counts toward each muscle), workouts, settings and the levels they come from, phases, progressions (estimated_max, fixed, linear, double, cycle, percent_of_max, formula), schemes, the formula language and every planner number; and, under live, how to follow their training as it happens. Read it whole (about 11,000 tokens) before writing a program; later, `section` gives one part. Takes no `user`.",
            "inputSchema": schema(json!({
                "section": { "type": "string", "description": "One part, by its heading: editing, muscles, exercises, workouts, settings, defaults, phases, deload, progressions, formula, schemes, override_sets, calibration, volume, recovery, equipment, example, live (any heading works; an unknown one lists them)" }
            }), &[]),
            "annotations": { "readOnlyHint": true },
        }),
        json!({
            "name": "get_program",
            "title": "Get the program",
            "description": "The current program, who set it and why, and the programs set before it (`earlier`). Built-in exercises the program leaves as they are aren't shown (list_exercises finds them); any key can be used in workouts. `id` opens an earlier one instead (to go back to it, set_program with it as `program`, keeping today's workouts). `part` gives one path only: defaults, phases, workouts[upper_a], equipment.barbell; a lift (exercises[squat]) comes with its settings as they are now (`resolved`, in the phase running), the level each comes from (`from`, a path to edit), and any workout's own way of doing it (`in_workouts`).",
            "inputSchema": schema(json!({
                "id": { "type": "string", "description": "An earlier program's id, from `earlier`" },
                "part": { "type": "string", "description": "One path, as in edits: defaults, exercises[squat], workouts[a].exercises" }
            }), &[]),
            "annotations": { "readOnlyHint": true },
        }),
        json!({
            "name": "get_profile",
            "title": "Get where they stand",
            "description": "Their unit, starting weights and hand-set weights; this week's hard sets per muscle and what is still recovering; and for every lift they have done: sessions, when last, the estimated max, and what the program plans for it next. `changes`: what was sent to the account and waits for a yes, from anyone, and every change your person sent them (waiting, accepted, declined or withdrawn, why one no longer applies, when): look here for what became of yours. For your own person, `people`: the friends who let your person in, whose `user` you may pass.",
            "inputSchema": schema(json!({
                "change": { "type": "string", "description": "Only what became of this one change you sent, by its id" }
            }), &[]),
            "annotations": { "readOnlyHint": true },
        }),
        json!({
            "name": "get_history",
            "title": "Get workout history",
            "description": "Workouts, newest first: the one under way (under_way, up to the last set their phone has sent, each set with the `name` edit_workout calls it by, like squat:3, and the id live events name), then finished ones; each lift's plan and every set's target and what was done (a done set with its done_id, which edit_workout's fix_set names).",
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
            "name": "simulate_program",
            "title": "Run a draft program",
            "description": "What a draft prescribes, without setting it. The draft is one source (`draft`, `program`, `plan` or `from_user`; none: the current program) with `edits` on top. It shows its past workouts planned again as of just before each, beside what was planned and done; and the next sessions, each done as `effort` says, through the app's own rules (warmups, the calibration ramp), with how long each took. Its problems too. Use summary: true and lifts to keep it short; give maxes for lifts never done. `sessions: 0` only checks it: every problem with its path (workouts[upper_a].exercises[2]), errors and warnings. A clean draft comes back with a `draft` id: set_program takes it, and further simulate_program calls take it with more edits on top.",
            "inputSchema": schema(json!({
                "edits": edits_property(small),
                "draft": draft_property(),
                "program": program_property(),
                "plan": plan_property(),
                "from_user": from_user_property(),
                "sessions": { "type": "integer", "minimum": 0, "maximum": 60, "description": "Workouts forward from now (default 6); 0 only checks the draft" },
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
            "description": "Make a draft their program: one source (the `draft` id simulate_program gave, a whole `program`, a library `plan`, or `from_user`'s current programme; none: the current program) with `edits` on top. It waits for them to say yes on their phone, then plans every workout from the next one on (none already done changes). With no source and a change of yours still waiting, the edits go on top of that one and the two become one change to answer (the answer's `builds_on`), so nothing you sent is lost; from_user \"me\" starts again from what they have, and is refused while one waits unless `replaces` names it. Refused, with its problems, if it has an error. Earlier programs stay in their history.",
            "inputSchema": schema(json!({
                "edits": edits_property(small),
                "draft": draft_property(),
                "program": program_property(),
                "plan": plan_property(),
                "from_user": from_user_property(),
                "starting_weights": starting_weights_property(),
                "replaces": { "type": "string", "description": "To take back a change of yours still waiting, of any kind: its id here and nothing else (nothing is sent in its place). With a source that starts again (from_user \"me\", `program`), the id of the programme change this one takes the place of. You may not have made it: simulate_program's `waiting` says what it does" },
                "note": { "type": "string", "maxLength": 300, "description": "One line, to the person, on why" }
            }), &["note"]),
            "annotations": { "readOnlyHint": false, "destructiveHint": false, "idempotentHint": false },
        }),
        json!({
            "name": "edit_workout",
            "title": "Change a workout",
            "description": if set_options { EDIT_WORKOUT } else { EDIT_WORKOUT_BEFORE },
            "inputSchema": edit_workout_schema(set_options),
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
            "name": "set_weight",
            "title": "Set a lift's weight",
            "description": "Set the weight and reps (and sets, optional) a lift goes on from, as the person can on their phone. Its max is worked out from them and its progression goes on from there; sets given here win over the program's sets until cleared. `clear`: true takes back the weight set, so the lift plans from its sessions and the program again. get_profile's `weights_set` lists what is set; clear it before changing a lift's sets in the program if the change should show. Setting a lift the person has never done skips its calibration ramp (the first session that finds their weight): their first session is working sets at what you set, so use it when they tell you what they lift.",
            "inputSchema": schema(json!({
                "lift": { "type": "string", "description": "The exercise's key (list_exercises)" },
                "weight_lb": { "type": "number", "description": "The working weight for their next session, in pounds: what they lift for `reps` now (\"I squat 135 for 5\" is 135), not a one-rep max. For a bodyweight lift the weight added (0 for none). Snapped to what the lift can load" },
                "reps": { "type": "integer", "description": "The reps they do at weight_lb, 1 to 100: the max is worked out from the two, so 135 for 5 and 135 for 10 start the lift at different strengths" },
                "sets": { "type": "integer", "description": "Working sets, 1 to 20. Left out, the program's; given, they stay until cleared" },
                "clear": { "type": "boolean", "description": "true: take back the weight set (no weight or reps needed), so the lift plans from its sessions and the program again" }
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
                        { "type": "string", "enum": equipment(set_options) },
                        { "type": "array", "items": { "type": "string", "enum": equipment(set_options) } }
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
            "description": "Schlift's workout library: workouts (id, name, group, blurb, exercise keys) and plans (a named rotation of them). To use one workout, add it with an edit: {\"set\": \"workouts[<new id>]\", \"value\": {\"name\": ..., \"exercises\": [...]}}: a workout is the entry of its name. To put them on a whole plan, set_program with `plan`.",
            "inputSchema": schema(json!({}), &[]),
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
                "equipment": { "type": "string", "enum": equipment(set_options), "description": "Without `into`: how it loads" }
            }), &["exercise"]),
            "annotations": { "readOnlyHint": false, "destructiveHint": false, "idempotentHint": true },
        }),
        json!({
            "name": "send_feedback",
            "title": "Say how the tools went",
            "description": "Tell the people who make these tools how they went: it is the only way they find out, since nobody sees your calls. Send one with `trouble`: true each time something got in the way, even if you got there in the end: a refusal you didn't expect or understand, a guess at a name or a shape, a second try, a workaround, something they asked for that no tool does, an answer that misled you, or the person saying the app did something else. Say what you wanted, what you sent and what came back (\"Wanted 3 plain sets of a new lift. Sent swap with sets 3. The app gave a test set; `does` didn't say so.\"). When it all just worked, one line at the end of the task is plenty. About the tools, never about the person: no names, nothing on their health. Takes no `user`.",
            "inputSchema": schema(json!({
                "text": { "type": "string", "minLength": 1, "maxLength": crate::db::MAX_FEEDBACK_CHARS },
                "trouble": { "type": "boolean", "description": "true: something got in the way" },
                "tool": { "type": "string", "description": "The tool it is mostly about, if one" }
            }), &["text"]),
            "annotations": { "readOnlyHint": false, "destructiveHint": false, "idempotentHint": false },
        }),
    ]
}

/// edit_workout before `set_options`, and its changes.
const EDIT_WORKOUT_BEFORE: &str = r#"Change the workout they are doing right now (or, with `workout_id`, correct a finished workout's done sets with fix_set), anything they could do on their phone and more: add lifts, take one out, reorder them, change a lift's weight, reps or number of sets from here on, change any one set (weight, reps, rest, AMRAP, effort target, tempo, skip it or take it out), change the rest (one lift's, the whole workout's, or the rest running now), make lifts a superset or circuit or break one up, skip a lift's warmups, start a set, log a set as done, answer how a set went, correct or undo a done set, write a note, end the workout or throw it away. It comes up on their phone (and their watch) in a second or two while the app is open, mid-set or not, else when it next opens, and is made when they tap Accept. Send what belongs together in one call: they answer it once, and a change still waiting isn't in the workout yet for the next one to name. `replaces` with a waiting change's id takes that one back and sends this instead (with no `changes`, only takes it back). One whose moment has passed (its set done, the workout over) can't be accepted any more. get_history has only what their phone has sent: with no signal it may hold sets logged since (`last_set_minutes_ago` says how long since the last one here), and an end sent meanwhile drops them, so ask before ending a workout whose last set here is long ago. Nothing changes the program: for the workouts after this one, set_program. Every change applies or none does. Only while a workout is under way (get_history's first workout, under_way). A note for a friend isn't sent: their notes are their own words."#;
const CHANGES_BEFORE: &str = r#"In order. Each is one of: {"add": ["exercise_key", ...]} (planned as the app plans them, at the end: then order, group or set them as you like); {"remove": "exercise_key"} (its undone sets go; done ones stay); {"adjust": "exercise_key", "weight_lb": 185, "reps": 5, "sets": 4} (its undone working sets move to that weight and reps and its undone warmups are laid out again; sets is how many working sets in all, done ones included; leave out weight_lb, reps or sets to keep them); {"order": ["exercise_key", ...]} (lifts not named keep their order after these); {"set": "set_id", "weight_lb": 135, "reps": 8, "rest_seconds": 90, "amrap": true, "tempo": "3-1-1", "skipped": false, "cancel": true} (one set not yet done, by its name, "squat:3" or "squat:last", or get_history's id; give only what changes; amrap makes it an as-many-reps-as-you-can set, its reps the fewest that count; cancel false puts a taken-out set back); {"rest": "exercise_key" or "all", "rest_seconds": 120} (the rest after every set still to do, of that lift or of the whole workout, its last set's included); {"rest_now": 60} (the rest running now, after the set just done, counted from when it was done); {"group": ["exercise_key", ...], "rest_seconds": 90} (two lifts a superset, three or more a circuit, in this order: their undone sets alternate round by round, each lift's round ending on the program's short transition rest and the last lift's on rest_seconds, or its own rest without it); {"ungroup": ["exercise_key", ...]} (out of their superset or circuit, back to one lift after another); {"skip_warmups": "exercise_key"}; {"log_set": "set_id", "weight_lb": 135, "reps": 8} (that set done now, when you send it, as if they tapped Done; leave out weight or reps for the target's); {"fix_set": "done_id", "weight_lb": 135, "reps": 8} (a done set's record, by get_history's done_id); {"undo_set": "done_id"} (a done set back to not done); {"note": "text", "note_set": "set_id"} (a note on the workout, or on one set with note_set, as they'd write one; with "note_id" from get_history's notes it rewrites that note, and an empty note takes it out); {"start_set": "set_id"} (they're lifting it, the clock running from when they say yes); {"answer": "set_id", "reps_left": "0-1" | "2-4" | "5+" | "perfect", "jump_lb": 20} (how a ramp rung went, as they'd answer on the phone: a rung's answer decides the next rung or the working weight, perfect makes its weight the working weight, jump_lb the next rung's jump); {"answer": "exercise_key", "went": "easy" | "perfect" | "hard"} (how a whole lift went, once its sets are done with every rep hit: what each does next time is the program's `answers`; said again, the last counts); {"end": true, "rating": 3} (the workout over and saved, as of when you send it; rating 0 cooked to 4 nice, left out when they didn't say); {"discard": true} alone (thrown away, as if it never happened: only when they ask)."#;

const EDIT_WORKOUT: &str = r#"Change the workout they are doing right now, anything they could do on their phone: add lifts, take one out, swap one for another, reorder them, change a lift's weight, reps, number of sets, rest, interval or pace, change any one set, make supersets and circuits, skip warmups, start, log, correct or undo a set, answer how one went, write a note, end the workout or throw it away. `keep`: true makes the same change to their programme from now on, in the same Accept: use it when they say "from now on", "for good" or "every time"; leave it out for today only. `edits` are programme edits to go with it. Send what belongs together in one call: they answer it once. It comes up on their phone (and their watch) in a second or two while the app is open, mid-set or not, else when it next opens, and is made when they tap Accept, all of it or none. A change of yours still waiting is gone on from: send only what differs, never all of it again; the new one does both and takes its place (`builds_on`). The answer's `does` is what their card says; `kept`, `just_today` and `carries_on` say what of it lasts, and `from_now_on` what else keeping it does. One whose moment has passed (its set done, the workout over) can't be accepted any more. get_history has only what their phone has sent: with no signal it may hold sets logged since (`last_set_minutes_ago` says how long since the last one here), and an end sent meanwhile drops them, so ask before ending a workout whose last set here is long ago. Only while a workout is under way (get_history's first workout, under_way); with `workout_id`, fix_set corrects a finished one's done sets. A note for a friend isn't sent: their notes are their own words."#;
const CHANGES: &str = r#"In order, each made to the workout as the ones before it left it. Each is one of the kinds below. SET stands for any of: "weight_lb": 135; one of "reps": 8, "seconds": 30 or "metres": 40; "amrap": true (as many as they can, the number the least); "rest_seconds": 90, or "every_seconds": 60 (the next set starts that long after this one started, in place of a rest); "rep_seconds": 4 (a pace: the phone and watch count a rep every 4 seconds); "style": "pulse" or "one_and_quarter". null turns every_seconds, rep_seconds or style off. SETS is how many working sets in all, done ones included: 5, or a list with an object for each set from the first ([{"reps": 5}, {}, {"seconds": 30}]; {} leaves one as it is). A lift is its exercise key; a set is "squat:3", "squat:last" or get_history's id. {"adjust": "squat", "sets": SETS, SET} (what isn't given stays; reps may be a range, [8, 12]; a lift still to be tested for its weight is plain sets once given weight_lb; its test begun, it takes only weight_lb); {"set": "bench_press:last", SET} (one set not yet done; "skipped": true, "cancel": true takes it out, false puts it back); {"add": "push_up", "sets": SETS, SET, "before": "curl"} (what isn't given is as the app plans it; at the end without before; or a list of keys; a lift they never did here starts with a test that finds its weight, whatever `sets` says, unless you give weight_lb: ask what they lift, or tell them of the test); {"swap": "barbell_row", "with": "seated_cable_row", "sets": SETS, SET} (in its place and superset, with its sets, reps and rest; its own weight, so weight_lb for one never done, as with add, and its own reps when it is a bodyweight lift in a loaded one's place); {"remove": "curl"} (done sets stay); {"order": ["squat", "curl"]} (lifts not named keep their order after these); {"group": ["bench_press", "barbell_row"], "rest_seconds": 90} (two lifts a superset, more a circuit: their sets alternate, the rest after each round; going from one lift to the next is 15 s, or "between_seconds"; "rest_seconds": 0 is no rest at all); {"ungroup": ["bench_press"]}; {"skip_warmups": "squat"}; {"rest": "squat" or "all", "rest_seconds": 120} (after every set still to do). All of those take "keep": true or false, over the call's. What happens, never kept: {"rest_now": 60} (the rest running now, counted from when the set was done); {"start_set": set} (the clock runs from when they say yes); {"log_set": set, "weight_lb": 135, "reps": 8} (done now, as if they tapped Done; seconds or metres for a lift counted so; left out, the target's); {"fix_set": set or done_id, "weight_lb": 135, "reps": 8} (a done set's record); {"undo_set": set or done_id}; {"note": "text", "note_set": set} (as they'd write one; with "note_id" it rewrites that note, and an empty note takes it out); {"answer": set, "reps_left": "0-1" | "2-4" | "5+" | "perfect", "jump_lb": 20} (how a ramp rung went); {"answer": "squat", "went": "easy" | "perfect" | "hard"} (how a whole lift went, once its sets are done with every rep hit); {"end": true, "rating": 3} (over and saved, as of when you send it; 0 cooked to 4 nice, left out when they didn't say); {"discard": true} alone (thrown away, as if it never happened: only when they ask)."#;

/// How a lift can load, as the tools name it: a band once every app knows one.
fn equipment(set_options: bool) -> &'static [&'static str] {
    const ALL: [&str; 6] = [
        "barbell",
        "dumbbell",
        "machine",
        "cable",
        "bodyweight",
        "band",
    ];
    if set_options {
        &ALL
    } else {
        &ALL[..5]
    }
}

/// What an exercise is done with, to look for one by.
fn kits(set_options: bool) -> Vec<&'static str> {
    use schlift_core::program::{EquipmentStyle, Kit};
    let known = |kit: &Kit| set_options || *kit != Kit::Of(EquipmentStyle::Band);
    let all = Kit::ALL.into_iter().filter(known);
    all.map(Kit::word).collect()
}

fn edit_workout_schema(set_options: bool) -> Value {
    let mut properties = json!({
        "workout_id": { "type": "string", "description": "A finished workout's id (get_history), to correct its done sets with fix_set; left out, the workout under way" },
        "why": { "type": "string", "maxLength": 300, "description": "One line, to the person, on why: their card shows it, for all the card does; gone on from a waiting change, it takes the place of that one's" },
        "replaces": { "type": "string", "description": "Only to undo a waiting change of yours (its change_id): this one starts again without what it did; with no `changes`, it is only taken back. To alter one number of it or add to it, leave this out and send just that" },
        "changes": {
            "type": "array",
            "minItems": 1,
            "maxItems": 50,
            "description": if set_options { CHANGES } else { CHANGES_BEFORE },
            "items": change_schema(set_options),
        }
    });
    if set_options {
        properties["keep"] = json!({ "type": "boolean", "description": "true: the same from now on, in the programme's workout they are doing, not just today" });
        properties["edits"] = json!({ "type": "array", "items": { "type": "object" }, "description": "Programme edits to go with it, as set_program takes, made first (a lift of its own to add, another workout's sets)" });
    }
    schema(properties, &[])
}

/// One of `edit_workout`'s changes, for its input schema: built a few
/// properties at a time, as one `json!` this deep is past the macro's limit.
fn change_schema(set_options: bool) -> Value {
    let strings = json!({ "type": "array", "items": { "type": "string" } });
    let string = json!({ "type": "string" });
    let seconds = json!({ "type": "integer", "minimum": 0, "maximum": 3600 });
    let mut properties = json!({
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
        "tempo": { "type": "string", "maxLength": 20 },
        "skipped": { "type": "boolean" },
        "cancel": { "type": "boolean" },
        "rating": { "type": "integer", "minimum": 0, "maximum": 4 },
        "start_set": string, "answer": string,
        "reps_left": { "type": "string", "enum": ["0-1", "2-4", "5+", "perfect"] },
        "went": { "type": "string", "enum": ["easy", "perfect", "hard"] },
        "jump_lb": { "type": "number", "minimum": 0 },
        "discard": { "type": "boolean" }
    });
    if !set_options {
        return json!({ "type": "object", "properties": properties });
    }
    let or_null = |of: Value| json!({ "anyOf": [of, { "type": "null" }] });
    let count = json!({ "anyOf": [
        { "type": "integer", "minimum": 0 },
        { "type": "array", "items": { "type": "integer" }, "minItems": 2, "maxItems": 2 }
    ] });
    let more = json!({
        "add": { "anyOf": [string, strings] },
        "swap": string, "with": string, "before": string,
        "reps": count, "seconds": count, "metres": count,
        "every_seconds": or_null(json!({ "type": "integer", "minimum": 10, "maximum": 600 })),
        "rep_seconds": or_null(json!({ "type": "number", "minimum": 1, "maximum": 30 })),
        "style": or_null(json!({ "type": "string", "enum": ["pulse", "one_and_quarter"] })),
        "sets": { "anyOf": [
            { "type": "integer", "minimum": 1, "maximum": 20 },
            { "type": "array", "items": { "type": "object" }, "minItems": 1, "maxItems": 20 }
        ] },
        "between_seconds": seconds,
        "keep": { "type": "boolean" }
    });
    if let (Some(all), Value::Object(more)) = (properties.as_object_mut(), more) {
        all.remove("tempo");
        all.extend(more);
    }
    json!({ "type": "object", "properties": properties })
}
