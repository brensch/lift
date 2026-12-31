//! The programme, what is read beside it, and drafts of it run forward.

use super::*;

/// The program as an assistant sees it leaves out the built-in exercises
/// and says so; a change is a few edits, simulated and set the same way,
/// and a bad one changes nothing and says which.
#[tokio::test]
async fn an_assistant_changes_the_program_by_edits() {
    let mcp = mcp().await;
    let got = tool(&mcp, "get_program", json!({})).await.unwrap();
    assert_eq!(got["program"]["exercises"], json!([]));
    assert!(got["exercises_note"].as_str().unwrap().contains("built-in"));

    let edits = json!([
        { "set": "name", "value": "Upper/Lower" },
        { "set": "defaults.rest_seconds", "value": 150 },
        { "set": "workouts[upper]", "value": { "name": "Upper", "exercises": ["bench_press", "barbell_row"] } },
        { "set": "workouts[lower]", "value": { "name": "Lower", "exercises": ["squat", "romanian_deadlift"] } }
    ]);
    let checked = tool(
        &mcp,
        "simulate_program",
        json!({ "edits": edits, "sessions": 0 }),
    )
    .await
    .unwrap();
    assert_eq!(
        (checked["ok"].clone(), checked["applied"].clone()),
        (json!(true), json!(4)),
        "{checked}"
    );
    let run = tool(
        &mcp,
        "simulate_program",
        json!({ "edits": edits, "sessions": 2 }),
    )
    .await
    .unwrap();
    assert_eq!(run["workouts"].as_array().unwrap().len(), 2, "{run}");
    accepted(
        &mcp,
        "set_program",
        json!({ "edits": edits, "note": "Split it" }),
    )
    .await;
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert_eq!(account.program.name, "Upper/Lower");
    assert_eq!(account.program.defaults.rest_seconds, 150);
    let ids: Vec<&str> = account
        .program
        .workouts
        .iter()
        .map(|w| w.id.as_str())
        .collect();
    assert_eq!(ids, ["upper", "lower"]);
    assert_eq!(
        account.program.exercises.len(),
        schlift_core::program::Program::builtin().exercises.len(),
        "the recorded program is whole"
    );

    let bad = tool(
        &mcp,
        "set_program",
        json!({ "edits": [{ "set": "name", "value": "x" }, { "remove": "workouts[nope]" }], "note": "x" }),
    )
    .await
    .unwrap_err();
    assert!(
        bad.contains("\"failed_edit\": 1") && bad.contains("workouts[nope]"),
        "{bad}"
    );
    let wrong = tool(
        &mcp,
        "simulate_program",
        json!({ "edits": [{ "set": "workouts[upper].exercises", "value": ["bench_press", "nope"] }] }),
    )
    .await
    .unwrap_err();
    assert!(wrong.contains("workouts[upper].exercises[1]"), "{wrong}");
    assert!(tool(
        &mcp,
        "set_program",
        json!({ "edits": edits, "program": {}, "note": "x" })
    )
    .await
    .unwrap_err()
    .contains("can't take edits"));

    let part = tool(
        &mcp,
        "get_program",
        json!({ "part": "workouts[lower].exercises" }),
    )
    .await
    .unwrap();
    assert_eq!(part["value"], json!(["squat", "romanian_deadlift"]));
}

#[tokio::test]
async fn helpers_find_exercises_and_the_library() {
    let mcp = mcp().await;
    let library = tool(&mcp, "list_library", json!({})).await.unwrap();
    assert!(!library["workouts"].as_array().unwrap().is_empty());
    if mcp.small_muscles {
        return; // By small muscles: `muscles::exercises_are_found_and_read`.
    }
    let found = tool(
        &mcp,
        "list_exercises",
        json!({ "muscle": "chest", "primary_only": true, "equipment": "barbell" }),
    )
    .await
    .unwrap();
    let keys: Vec<&str> = found["exercises"]
        .as_array()
        .unwrap()
        .iter()
        .map(|e| e["key"].as_str().unwrap())
        .collect();
    assert!(keys.contains(&"bench_press"), "{keys:?}");
    assert!(found["exercises"]
        .as_array()
        .unwrap()
        .iter()
        .all(|e| e["weights"]["chest"] == 1.0 && e["built_in"] == true));
    let muscles: Vec<&str> = found["muscles"]
        .as_array()
        .unwrap()
        .iter()
        .map(|m| m["key"].as_str().unwrap())
        .collect();
    assert!(muscles.contains(&"rear_delts"), "{muscles:?}");

    // A muscle of the program's own: an assistant adds it, then a lift
    // that trains it, and both are found.
    accepted(
        &mcp,
        "set_program",
        json!({
            "note": "grip work",
            "edits": [
                { "set": "muscles[grip]", "value": { "name": "Grip", "short_name": "Grip", "region": "arms" } },
                { "set": "exercises[farmer_hold]", "value": {
                    "name": "Farmer Hold", "equipment": "dumbbell",
                    "measure": "seconds", "weights": { "grip": 1, "traps": 0.5 } } }
            ]
        }),
    ).await;
    let grip = tool(&mcp, "list_exercises", json!({ "muscle": "grip" }))
        .await
        .unwrap();
    assert_eq!(grip["exercises"][0]["key"], "farmer_hold");
    assert_eq!(grip["exercises"][0]["weights"]["traps"], 0.5);
}

/// Feedback is one short line, kept for the admin page with whose assistant
/// sent it and the tool; past the day's cap it is thanked for and dropped.
#[tokio::test]
async fn feedback_is_kept_short_and_capped() {
    let mcp = mcp().await;
    tool(
        &mcp,
        "send_feedback",
        json!({ "text": "Edits were easy.", "tool": "set_program" }),
    )
    .await
    .unwrap();
    let too_long = "x".repeat(MAX_FEEDBACK_CHARS + 1);
    assert!(tool(&mcp, "send_feedback", json!({ "text": too_long }))
        .await
        .unwrap_err()
        .contains("1 to 600"));
    assert!(tool(&mcp, "send_feedback", json!({ "text": "  " }))
        .await
        .is_err());
    let kept = mcp.db.assistant_feedback(10).await.unwrap();
    assert_eq!(kept.len(), 1);
    assert_eq!(
        (
            kept[0].username.as_str(),
            kept[0].client_name.as_str(),
            kept[0].tool.as_str(),
            kept[0].text.as_str()
        ),
        ("Lyss", "Claude", "set_program", "Edits were easy.")
    );
    for _ in 0..30 {
        tool(&mcp, "send_feedback", json!({ "text": "again" }))
            .await
            .unwrap();
    }
    assert_eq!(mcp.db.assistant_feedback(100).await.unwrap().len(), 10);
    // What went wrong is kept still.
    let trouble = json!({ "text": "Had to guess.", "trouble": true });
    tool(&mcp, "send_feedback", trouble).await.unwrap();
    let kept = mcp.db.assistant_feedback(100).await.unwrap();
    assert_eq!(
        (kept.len(), kept[0].trouble, kept[1].trouble),
        (11, true, false)
    );
}

/// Settings where they belong: the squat's own step is bigger than the
/// bench's, through the simulator's own planning; a lift's part says where
/// each of its settings comes from; `lifts` and `summary` keep the output
/// to what was asked.
#[tokio::test]
async fn settings_at_their_levels_and_the_simulator_says_only_what_was_asked() {
    let mcp = mcp().await;
    let linear = |step: i32| {
        json!({ "sets": 3, "reps": 5, "progression": {
            "kind": "linear", "increment_lb": step, "deload_after_fails": 3, "deload_factor": 0.9 } })
    };
    let edits = json!([
        { "set": "exercises[squat].settings", "value": linear(10) },
        { "set": "exercises[bench_press].settings", "value": linear(5) },
        { "set": "workouts[a]", "value": { "name": "A", "exercises": ["squat", "bench_press", "barbell_row"],
            "lifts": { "barbell_row": { "reps": 12 } } } }
    ]);
    let run = tool(
        &mcp,
        "simulate_program",
        json!({ "edits": edits, "sessions": 4, "template_id": "a", "lifts": ["squat", "bench_press"], "summary": true }),
    )
    .await
    .unwrap();
    let lifts = run["lifts"].as_array().unwrap();
    let keys: Vec<&str> = lifts
        .iter()
        .map(|l| l["exercise"].as_str().unwrap())
        .collect();
    assert_eq!(keys, ["squat", "bench_press"], "{run}");
    let weights = |lift: &Value| -> Vec<f64> {
        lift["sessions"]
            .as_array()
            .unwrap()
            .iter()
            .map(|line| {
                let line = line.as_str().unwrap();
                let at = &line[line.find(" @ ").unwrap() + 3..];
                let end = at
                    .find(|c: char| !c.is_ascii_digit() && c != '.')
                    .unwrap_or(at.len());
                at[..end].parse().unwrap()
            })
            .collect()
    };
    let (squat, bench) = (weights(&lifts[0]), weights(&lifts[1]));
    // After the first session (the calibration ramp), each hit adds the
    // lift's own step.
    assert_eq!(squat[3] - squat[2], 10.0, "{squat:?}");
    assert_eq!(bench[3] - bench[2], 5.0, "{bench:?}");
    assert!(lifts[0]["sessions"][0].as_str().unwrap().contains("hit"));

    accepted(
        &mcp,
        "set_program",
        json!({ "edits": edits, "note": "steps" }),
    )
    .await;
    let row = tool(
        &mcp,
        "get_program",
        json!({ "part": "exercises[barbell_row]" }),
    )
    .await
    .unwrap();
    assert_eq!(
        row["from"]["rest_seconds"], "exercises[barbell_row].settings",
        "{row}"
    );
    assert_eq!(row["from"]["sets"], "defaults", "{row}");
    assert_eq!(row["in_workouts"][0]["workout"], "a", "{row}");
    assert_eq!(row["in_workouts"][0]["resolved"]["reps"], 12, "{row}");
    assert_eq!(
        row["in_workouts"][0]["from"]["reps"], "workouts[a].lifts.barbell_row",
        "{row}"
    );

    let bad = tool(
        &mcp,
        "simulate_program",
        json!({ "sessions": 0, "edits": [{ "set": "exercises[squat].settings.nope", "value": 1 }] }),
    )
    .await
    .unwrap();
    assert_eq!(bad["ok"], false);
    assert!(
        bad["problems"]
            .to_string()
            .contains("exercises[squat].settings.nope"),
        "{bad}"
    );
}

/// A phase started by the assistant: where the person is, in their
/// profile, and a deload now.
#[tokio::test]
async fn an_assistant_starts_a_phase() {
    let mcp = mcp().await;
    assert!(tool(&mcp, "start_phase", json!({ "phase": "volume" }))
        .await
        .unwrap_err()
        .contains("no phases"));
    accepted(
        &mcp,
        "set_program",
        json!({ "note": "blocks", "edits": [
            // By name, as the guide says, on a program with none yet.
            { "set": "phases[volume]", "value": { "name": "Volume", "weeks": 4, "settings": { "reps": [10, 12] } } },
            { "set": "phases[strength]", "value": { "name": "Strength", "weeks": 3, "settings": { "reps": 3, "sets": 5 } } }
        ] }),
    ).await;
    let profile = tool(&mcp, "get_profile", json!({})).await.unwrap();
    assert_eq!(profile["phase"]["name"], "Volume", "{profile}");
    accepted(&mcp, "start_phase", json!({ "deload": true })).await;
    let profile = tool(&mcp, "get_profile", json!({})).await.unwrap();
    assert_eq!(profile["phase"]["deload_now"], true, "{profile}");
    assert_eq!(profile["phase"]["next"], "Volume", "{profile}");
}

/// Body weight in pounds, kept as the phone keeps it; a finished workout
/// thrown away when asked, the one under way left to edit_workout.
#[tokio::test]
async fn an_assistant_records_body_weight_and_throws_away_a_workout() {
    let mcp = mcp().await;
    accepted(&mcp, "record_body_weight", json!({ "weight_lb": 180 })).await;
    let profile = tool(&mcp, "get_profile", json!({})).await.unwrap();
    assert_eq!(profile["body_weight_lb"], 180.0, "{profile}");

    let id = training(&mcp).await;
    assert!(tool(&mcp, "discard_workout", json!({ "workout": id }))
        .await
        .unwrap_err()
        .contains("under way"));
    accepted(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "end": true }] }),
    )
    .await;
    accepted(&mcp, "discard_workout", json!({ "workout": id })).await;
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert!(account.workout(&id).is_none());
}

/// A plan from the library as the phone takes one: its workouts the
/// rotation, and its rules the lifts' settings.
#[tokio::test]
async fn an_assistant_puts_them_on_a_plan() {
    let mcp = mcp().await;
    accepted(
        &mcp,
        "set_program",
        json!({ "plan": "stronglifts", "note": "A plan" }),
    )
    .await;
    let profile = tool(&mcp, "get_profile", json!({})).await.unwrap();
    let rotation: Vec<&str> = profile["workouts"]
        .as_array()
        .unwrap()
        .iter()
        .filter(|w| w["rotation"] == true)
        .map(|w| w["name"].as_str().unwrap())
        .collect();
    assert_eq!(rotation, ["StrongLifts A", "StrongLifts B"], "{profile}");
    let squat = tool(
        &mcp,
        "get_program",
        json!({ "part": "exercises[squat].settings" }),
    )
    .await
    .unwrap();
    assert_eq!(
        (&squat["value"]["sets"], &squat["value"]["reps"]),
        (&json!(5), &json!(5)),
        "{squat}"
    );
    assert!(
        tool(&mcp, "set_program", json!({ "plan": "nope", "note": "x" }))
            .await
            .unwrap_err()
            .contains("nope")
    );
}

#[tokio::test]
async fn an_assistant_sets_a_lift_by_hand_and_takes_it_back() {
    let mcp = mcp().await;
    accepted(
        &mcp,
        "set_weight",
        json!({ "lift": "bench_press", "weight_lb": 185, "reps": 5, "sets": 4 }),
    )
    .await;
    let profile = tool(&mcp, "get_profile", json!({})).await.unwrap();
    let by_hand = &profile["weights_set"][0];
    assert_eq!(
        (
            &by_hand["exercise"],
            &by_hand["weight_lb"],
            &by_hand["reps"],
            &by_hand["sets"]
        ),
        (&json!("bench_press"), &json!(185.0), &json!(5), &json!(4)),
        "{profile}"
    );
    accepted(
        &mcp,
        "set_weight",
        json!({ "lift": "bench_press", "clear": true }),
    )
    .await;
    let profile = tool(&mcp, "get_profile", json!({})).await.unwrap();
    assert_eq!(profile["weights_set"], json!([]), "{profile}");
    assert!(tool(
        &mcp,
        "set_weight",
        json!({ "lift": "no_such_lift", "weight_lb": 1, "reps": 5 })
    )
    .await
    .unwrap_err()
    .contains("no_such_lift"));
}

#[tokio::test]
async fn progress_is_per_lift() {
    let mcp = mcp().await;
    let progress = tool(&mcp, "get_progress", json!({})).await.unwrap();
    assert_eq!(
        (progress["workouts"].clone(), progress["lifts"].clone()),
        (json!(0), json!([]))
    );
}

/// A new lift ramps on its first session: with no max for it the summary
/// says its numbers are a stand-in's; with one, a stronger lifter settles
/// heavier. Each forward workout says how long it took.
#[tokio::test]
async fn maxes_make_a_new_lifts_ramp_settle_where_that_person_would() {
    let mcp = mcp().await;
    let run = |maxes: Value| {
        let mcp = mcp.clone();
        async move {
            tool(
                &mcp,
                "simulate_program",
                json!({ "exercises": ["incline_dumbbell_press"], "sessions": 2, "history": 0,
                        "summary": true, "maxes": maxes }),
            )
            .await
            .unwrap()
        }
    };
    let settled = |run: &Value| -> f64 {
        let line = run["lifts"][0]["sessions"][0].as_str().unwrap().to_string();
        assert!(line.contains("ramp") && line.contains("settled"), "{line}");
        let after = &line[line.rfind(" @ ").unwrap() + 3..];
        after[..after.find(' ').unwrap()].parse().unwrap()
    };
    let stand_in = run(json!({})).await;
    assert!(stand_in["ramp_note"].as_str().unwrap().contains("maxes"));
    assert!(stand_in["workouts"][0].as_str().unwrap().ends_with(" min"));
    let weak = run(json!({ "incline_dumbbell_press": 40 })).await;
    let strong = run(json!({ "incline_dumbbell_press": 120 })).await;
    assert!(weak.get("ramp_note").is_none(), "{weak}");
    let bodyweight = run(json!({ "pull_up": 8 })).await;
    assert!(
        bodyweight["notes"][0]
            .as_str()
            .unwrap()
            .contains("maxes not used for pull_up"),
        "{bodyweight}"
    );
    assert!(settled(&strong) > settled(&weak), "{weak} {strong}");
    assert!(tool(
        &mcp,
        "simulate_program",
        json!({ "maxes": { "squat": -5 } })
    )
    .await
    .unwrap_err()
    .contains("maxes.squat"));
}

/// The guide comes whole or a part at a time; an unknown part lists them.
#[tokio::test]
async fn the_guide_comes_a_section_at_a_time() {
    let mcp = mcp().await;
    let read = |section: &str| {
        let mcp = mcp.clone();
        let section = section.to_string();
        async move {
            tools::call(
                &mcp,
                "u1",
                "Claude",
                "read_guide",
                &json!({ "section": section }),
            )
            .await
            .ok()
            .unwrap()["content"][0]["text"]
                .as_str()
                .unwrap()
                .to_string()
        }
    };
    let schemes = read("schemes").await;
    assert!(schemes.starts_with("### `schemes`"), "{schemes}");
    assert!(!schemes.contains("### `estimate`"));
    assert!(read("Editing").await.starts_with("## Editing"));
    let live = read("live").await;
    assert!(live.starts_with("## Live"), "{live}");
    assert!(live.contains("### Folding a workout"));
    assert!(read("nope")
        .await
        .contains("Sections: how to work, editing"));
}

/// Several kinds of equipment at once, and only the fields a lift sets.
#[tokio::test]
async fn exercises_filter_by_several_kinds_of_equipment() {
    let mcp = mcp().await;
    let found = tool(
        &mcp,
        "list_exercises",
        json!({ "equipment": ["barbell", "dumbbell"], "limit": 100 }),
    )
    .await
    .unwrap();
    let all = found["exercises"].as_array().unwrap();
    assert!(all.iter().any(|e| e["equipment"] == "barbell"));
    assert!(all.iter().any(|e| e["equipment"] == "dumbbell"));
    assert!(all
        .iter()
        .all(|e| e["equipment"] == "barbell" || e["equipment"] == "dumbbell"));
    assert!(all.iter().all(|e| e.get("tempo").is_none()), "{found}");
}

/// A run longer than anyone plans is refused before it is worked out, and
/// says what fits; one at the most allowed is run.
#[tokio::test]
async fn a_simulation_is_only_so_long() {
    let mcp = mcp().await;
    let keys: Vec<String> = schlift_core::program::Program::builtin_before()
        .exercises
        .iter()
        .map(|e| e.key.clone())
        .collect();
    let run = |lifts: usize, sessions: i32| {
        let arguments = json!({ "exercises": keys[..lifts], "sessions": sessions, "history": 0, "summary": true });
        let mcp = mcp.clone();
        async move { tool(&mcp, "simulate_program", arguments).await }
    };
    let many = run(41, 1).await.unwrap_err();
    assert!(many.contains("at most 40 lifts"), "{many}");
    let long = run(30, 60).await.unwrap_err();
    assert!(long.contains("at most 40 sessions"), "{long}");
    assert!(run(6, 10).await.is_ok());
    // A whole workout's lifts count as ones named do.
    let workout =
        json!([{ "set": "workouts[all]", "value": { "name": "All", "exercises": keys[..50] } }]);
    let whole = tool(
        &mcp,
        "simulate_program",
        json!({ "edits": workout, "sessions": 1 }),
    )
    .await
    .unwrap_err();
    assert!(whole.contains("at most 40 lifts"), "{whole}");
}

/// One person's assistants are told to wait once they simulate, or call,
/// far more than one at work would; another person's are not.
#[tokio::test]
async fn an_assistant_in_a_loop_is_told_to_wait() {
    let mcp = mcp().await;
    mcp.db.create_user_with_id("u2", "Bo").await.unwrap();
    let one = json!({ "exercises": ["squat"], "sessions": 1 });
    for _ in 0..super::SIMULATIONS_BURST {
        tool(&mcp, "simulate_program", one.clone()).await.unwrap();
    }
    let told = tool(&mcp, "simulate_program", one.clone())
        .await
        .unwrap_err();
    assert!(told.contains("Too many simulations") && told.contains("wait"));
    assert!(tool_as(&mcp, "u2", "simulate_program", one).await.is_ok());
    // Checking a draft costs little, and reading still answers.
    assert!(tool(&mcp, "get_profile", json!({})).await.is_ok());
    let mut refused = None;
    for _ in 0..super::CALLS_BURST {
        if let Err(told) = tool(&mcp, "read_guide", json!({})).await {
            refused = Some(told);
            break;
        }
    }
    assert!(refused.unwrap().contains("Too many calls"));
}

/// A run comes back with a draft: set_program takes it instead of the
/// edits, a later run takes it with more edits on top, and once the
/// program changes underneath it is refused.
#[tokio::test]
async fn a_simulated_draft_is_set_by_its_id() {
    let mcp = mcp().await;
    let edits = json!([
        { "set": "workouts[upper]", "value": { "name": "Upper", "exercises": ["bench_press", "barbell_row"] } }
    ]);
    let run = tool(
        &mcp,
        "simulate_program",
        json!({ "edits": edits, "sessions": 1, "summary": true }),
    )
    .await
    .unwrap();
    let first = run["draft"].as_str().unwrap().to_string();
    let more = tool(
        &mcp,
        "simulate_program",
        json!({ "draft": first, "edits": [{ "set": "name", "value": "Two of them" }], "sessions": 1 }),
    )
    .await
    .unwrap();
    let second = more["draft"].as_str().unwrap().to_string();
    assert_ne!(first, second);
    accepted(
        &mcp,
        "set_program",
        json!({ "draft": second, "note": "Upper day" }),
    )
    .await;
    let got = tool(
        &mcp,
        "get_program",
        json!({ "part": "workouts[upper].name" }),
    )
    .await
    .unwrap();
    assert_eq!(got["value"], "Upper", "{got}");
    let got = tool(&mcp, "get_program", json!({ "part": "name" }))
        .await
        .unwrap();
    assert_eq!(got["value"], "Two of them", "{got}");
    // The program it was made from is gone now.
    let stale = tool(
        &mcp,
        "set_program",
        json!({ "draft": first, "note": "again" }),
    )
    .await
    .unwrap_err();
    assert!(stale.contains("changed since"), "{stale}");
    let unknown = tool(&mcp, "set_program", json!({ "draft": "nope", "note": "x" }))
        .await
        .unwrap_err();
    assert!(unknown.contains("no draft"), "{unknown}");
}

/// An import's lifts of their own wait to be sorted: an assistant lists
/// them with what was done, says one is another lift after all (its
/// workouts go with it) and another is its own, with the muscles it trains.
#[tokio::test]
async fn an_assistant_sorts_an_imports_lifts() {
    use schlift_core::api::Call;
    use schlift_core::pb::{ImportFileRequest, PreviewImportRequest, WeightUnit};
    let mcp = mcp().await;
    let csv = "Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE\n\
               2024-03-04 18:00:00,Push,1h,Strict Military Press (Barbell),1,95,5,0,0,,,\n\
               2024-03-04 18:00:00,Push,1h,Kettle bell tilt,1,20,10,0,0,,,\n\
               2024-03-06 18:00:00,Push,1h,Strict Military Press (Barbell),1,100,5,0,0,,,\n";
    let mut account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    let mut call = Call::new(&mut account, 1_800_000_000_000, "import".to_string());
    let preview = call
        .view()
        .preview_import(PreviewImportRequest {
            csv: csv.into(),
            unit: WeightUnit::Lb as i32,
            utc_offset_seconds: 0,
            unit_chosen: false,
        })
        .unwrap();
    let drafts: Vec<_> = preview
        .exercises
        .iter()
        .map(|e| e.draft.clone().unwrap())
        .collect();
    assert_eq!(drafts.len(), 2, "{preview:?}");
    let chosen = preview
        .exercises
        .iter()
        .zip(&drafts)
        .map(|(e, d)| (e.name.clone(), d.key.clone()))
        .collect();
    call.import_file(ImportFileRequest {
        csv: csv.into(),
        unit: WeightUnit::Lb as i32,
        utc_offset_seconds: 0,
        exercises: chosen,
        new_exercises: drafts,
        unit_chosen: false,
    })
    .unwrap();
    let events = std::mem::take(&mut call.events);
    mcp.db.push_events("u1", events).await.unwrap();

    let waiting = tool(&mcp, "list_unsorted_lifts", json!({})).await.unwrap();
    assert_eq!(waiting["waiting"], 2, "{waiting}");
    let press = waiting["lifts"]
        .as_array()
        .unwrap()
        .iter()
        .find(|l| l["name"] == "Strict Military Press (Barbell)")
        .unwrap();
    assert_eq!(
        (press["workouts"].clone(), press["sets"].clone()),
        (json!(2), json!(2))
    );
    assert_eq!(press["heaviest"]["weight_lb"], json!(100.0));
    let press_key = press["key"].as_str().unwrap().to_string();
    assert!(
        press["may_be"]
            .as_array()
            .unwrap()
            .iter()
            .any(|m| m["key"] == "overhead_press"),
        "{press}"
    );

    accepted(
        &mcp,
        "sort_lift",
        json!({ "exercise": press_key, "into": "overhead_press" }),
    )
    .await;
    let tilt = tool(&mcp, "list_unsorted_lifts", json!({})).await.unwrap()["lifts"][0].clone();
    let tilt_key = tilt["key"].as_str().unwrap().to_string();
    let shoulders = if mcp.small_muscles {
        "side_delts"
    } else {
        "shoulders"
    };
    accepted(
        &mcp,
        "sort_lift",
        json!({ "exercise": tilt_key, "weights": { shoulders: 1 }, "equipment": "dumbbell" }),
    )
    .await;

    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert!(!account.program.knows(&press_key));
    let pressed = account
        .workouts
        .iter()
        .flat_map(|r| &r.proposed_sets)
        .filter(|s| s.exercise == "overhead_press")
        .count();
    assert_eq!(pressed, 2);
    let tilt = account.program.exercise(&tilt_key).unwrap();
    assert!(!tilt.unsorted);
    let works = tilt.weights.get("shoulders");
    let works = works.or(tilt.trains.get("deltoid_lateral"));
    assert_eq!(works, Some(&1.0));
    let none = tool(&mcp, "list_unsorted_lifts", json!({})).await.unwrap();
    assert_eq!(none["waiting"], 0);
    assert!(tool(&mcp, "sort_lift", json!({ "exercise": tilt_key }))
        .await
        .unwrap_err()
        .contains("not a lift waiting"));
}

#[tokio::test]
async fn retired_names_say_what_they_became() {
    let mcp = mcp().await;
    for (old, new) in [
        ("get_earlier_program", "get_program with id"),
        ("get_program_part", "get_program with part"),
        ("validate_program", "simulate_program with sessions: 0"),
        ("use_plan", "set_program with plan"),
        ("suggest_change", "set_program with user"),
        ("list_people", "get_profile"),
    ] {
        let said = tool(&mcp, old, json!({})).await.unwrap_err();
        assert!(
            said.starts_with("renamed: use") && said.contains(new),
            "{old}: {said}"
        );
    }
    let Err(tools::Failure::Unknown) = tools::call(&mcp, "u1", "Claude", "nope", &json!({})).await
    else {
        panic!("an unknown name is no tool");
    };
}
