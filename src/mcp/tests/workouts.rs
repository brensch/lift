//! edit_workout on the person's own workout.

use super::*;

/// An assistant changes the workout under way the way the phone could, and
/// the phone (any device folding the account) gets the same workout; a
/// change that can't apply changes nothing and says which.
/// Notes on a set, rewritten and taken out; a lift's reps changed alone,
/// its weight kept; how long since the last set the server has.
#[tokio::test]
async fn an_assistant_notes_a_set_and_changes_reps_alone() {
    let mcp = mcp().await;
    training(&mcp).await;
    let history = tool(&mcp, "get_history", json!({ "limit": 1 }))
        .await
        .unwrap();
    let workout = &history["workouts"][0];
    assert_eq!(workout["last_set_minutes_ago"], 0, "{workout}");
    let bench = workout["lifts"]
        .as_array()
        .unwrap()
        .iter()
        .find(|l| l["exercise"] == "bench_press")
        .unwrap();
    let set = bench["sets"][0]["id"].as_str().unwrap().to_string();

    let noted = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [
            { "note": "Elbows in", "note_set": set },
            { "adjust": "bench_press", "weight_lb": 175 },
            { "adjust": "bench_press", "reps": 6 }
        ] }),
    )
    .await
    .unwrap();
    let workout = &noted["workout"];
    let note = &workout["notes"][0];
    assert_eq!(
        (&note["text"], &note["set"]),
        (&json!("Elbows in"), &json!(set)),
        "{workout}"
    );
    let bench = workout["lifts"]
        .as_array()
        .unwrap()
        .iter()
        .find(|l| l["exercise"] == "bench_press")
        .unwrap();
    let working = bench["sets"]
        .as_array()
        .unwrap()
        .iter()
        .find(|s| s["kind"] == "working")
        .unwrap();
    // The weight it was moved to, not the plan's.
    assert_eq!(working["target"], "6 × 175", "{bench}");

    let id = note["id"].as_str().unwrap();
    let rewritten = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "note": "Elbows tucked", "note_id": id }] }),
    )
    .await
    .unwrap();
    assert_eq!(rewritten["workout"]["notes"][0]["text"], "Elbows tucked");
    let gone = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "note": "", "note_id": id }] }),
    )
    .await
    .unwrap();
    assert_eq!(gone["workout"]["notes"], json!([]));
}

#[tokio::test]
async fn an_assistant_changes_the_workout_under_way() {
    let mcp = mcp().await;
    let none = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "skip_warmups": "squat" }] }),
    )
    .await
    .unwrap_err();
    assert!(none.contains("no workout is under way"), "{none}");

    let workout_id = training(&mcp).await;
    let mut live = mcp.db.watch(crate::db::Topic::User("u1".into()));
    let changed = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [
            { "adjust": "bench_press", "weight_lb": 155, "reps": 8, "sets": 4 },
            { "add": ["barbell_row"] },
            { "order": ["barbell_row", "squat"] },
            { "remove": "squat" }
        ] }),
    )
    .await
    .unwrap();
    assert_eq!(changed["changed"], 4, "{changed}");
    let workout = &changed["workout"];
    assert_eq!(workout["id"], workout_id.as_str());
    let lifts: Vec<&str> = workout["lifts"]
        .as_array()
        .unwrap()
        .iter()
        .map(|l| l["exercise"].as_str().unwrap())
        .collect();
    // Squat keeps the set done; its undone ones are gone.
    assert_eq!(lifts, ["barbell_row", "squat", "bench_press"], "{workout}");
    let squat = &workout["lifts"][1]["sets"];
    assert!(
        squat
            .as_array()
            .unwrap()
            .iter()
            .all(|s| !s["done"].is_null()),
        "{workout}"
    );
    let bench: Vec<&Value> = workout["lifts"][2]["sets"]
        .as_array()
        .unwrap()
        .iter()
        .filter(|s| s["kind"] == "working")
        .collect();
    assert_eq!(bench.len(), 4, "{workout}");
    assert!(bench.iter().all(|s| s["target"] == "8 × 155"), "{workout}");

    // Placed at once, and sent to the person's phones as it was.
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    let ours = account.active_workout().unwrap();
    assert_eq!(ours.workout.id, workout_id);
    assert!(
        tokio::time::timeout(std::time::Duration::from_secs(2), live.recv())
            .await
            .is_ok(),
        "the phones hear of it"
    );

    // A done set corrected by its id.
    let done_id = workout["lifts"][1]["sets"][0]["done_id"]
        .as_str()
        .unwrap()
        .to_string();
    let fixed = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "fix_set": done_id, "reps": 6 }] }),
    )
    .await
    .unwrap();
    assert!(
        fixed["workout"]["lifts"][1]["sets"][0]["done"]
            .as_str()
            .unwrap()
            .starts_with("6 ×"),
        "{fixed}"
    );

    // All or nothing: the second change names a lift not in the workout.
    let before = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    let refused = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "skip_warmups": "bench_press" }, { "remove": "deadlift" }] }),
    )
    .await
    .unwrap_err();
    assert!(
        refused.contains("changes[1]") && refused.contains("deadlift"),
        "{refused}"
    );
    let after = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert_eq!(
        before.active_workout().unwrap().proposed_sets,
        after.active_workout().unwrap().proposed_sets
    );
    for bad in [
        json!({ "changes": [{ "add": ["nope"] }] }),
        json!({ "changes": [{ "adjust": "bench_press" }] }),
        json!({ "changes": [{ "remove": "squat", "add": ["squat"] }] }),
        json!({ "changes": [] }),
    ] {
        assert!(
            tool(&mcp, "edit_workout", bad.clone()).await.is_err(),
            "{bad}"
        );
    }
}

/// Everything about the workout under way is the assistant's to change:
/// a superset made and broken, rest for a lift, the whole workout and the
/// rest running now, one set on its own, a set logged and taken back, a
/// note, and the end.
#[tokio::test]
async fn an_assistant_controls_the_whole_workout() {
    let mcp = mcp().await;
    training(&mcp).await;
    let edit = |changes: Value| {
        let mcp = &mcp;
        async move { tool(mcp, "edit_workout", json!({ "changes": changes })).await }
    };
    let sets = |w: &Value, lift: usize| -> Vec<Value> {
        w["workout"]["lifts"][lift]["sets"]
            .as_array()
            .unwrap()
            .clone()
    };

    // A lift added, and squat and bench made a superset, in one call.
    let grouped = edit(json!([
        { "add": ["barbell_row"] },
        { "group": ["squat", "bench_press"], "rest_seconds": 150 }
    ]))
    .await
    .unwrap();
    let squat = sets(&grouped, 0);
    let bench = sets(&grouped, 1);
    assert!(
        squat
            .iter()
            .chain(&bench)
            .filter(|s| s["done"].is_null())
            .all(|s| s["group"] == "g1"),
        "{grouped}"
    );
    let transition = squat
        .iter()
        .filter(|s| s["kind"] == "working")
        .map(|s| s["rest_seconds"].as_i64().unwrap())
        .collect::<Vec<_>>();
    assert!(transition.iter().all(|r| *r < 150), "{grouped}");
    assert!(
        bench
            .iter()
            .filter(|s| s["kind"] == "working")
            .all(|s| s["rest_seconds"] == 150),
        "{grouped}"
    );
    // The sets alternate: in the workout's order, a bench working set is
    // followed by a row one.
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    let order: Vec<&str> = account
        .active_workout()
        .unwrap()
        .proposed_sets
        .iter()
        .filter(|s| !s.cancelled && s.is_working() && s.group == "g1")
        .map(|s| s.exercise.as_str())
        .collect();
    assert_eq!(
        &order[..4],
        ["squat", "bench_press", "squat", "bench_press"],
        "{grouped}"
    );

    // Broken up again: one lift after another, each its own rest.
    let ungrouped = edit(json!([{ "ungroup": ["bench_press"] }])).await.unwrap();
    assert!(
        sets(&ungrouped, 0)
            .iter()
            .chain(&sets(&ungrouped, 1))
            .all(|s| s["group"].is_null()),
        "{ungrouped}"
    );
    assert!(
        sets(&ungrouped, 1)
            .iter()
            .filter(|s| s["kind"] == "working")
            .all(|s| s["rest_seconds"] == 180),
        "{ungrouped}"
    );

    // Rest: one lift's, then the whole workout's, then the one running now.
    let rested = edit(json!([{ "rest": "bench_press", "rest_seconds": 200 }]))
        .await
        .unwrap();
    assert!(
        sets(&rested, 1).iter().all(|s| s["rest_seconds"] == 200),
        "{rested}"
    );
    let all = edit(json!([{ "rest": "all", "rest_seconds": 45 }]))
        .await
        .unwrap();
    for lift in 0..3 {
        assert!(
            sets(&all, lift)
                .iter()
                .filter(|s| s["done"].is_null())
                .all(|s| s["rest_seconds"] == 45),
            "{all}"
        );
    }
    let now = edit(json!([{ "rest_now": 600 }])).await.unwrap();
    let left = now["workout"]["resting_seconds_left"].as_i64().unwrap();
    assert!(left > 500, "{now}");

    // One set on its own, then done, then taken back.
    let id = sets(&now, 1)
        .iter()
        .find(|s| s["kind"] == "working")
        .unwrap()["id"]
        .as_str()
        .unwrap()
        .to_string();
    let one = edit(json!([{ "set": id, "weight_lb": 175, "reps": 3, "amrap": true, "rir": 1 }]))
        .await
        .unwrap();
    let set = sets(&one, 1)
        .into_iter()
        .find(|s| s["id"] == id.as_str())
        .unwrap();
    assert_eq!(set["target"], "3 × 175", "{one}");
    assert_eq!(set["amrap"], true);
    assert_eq!(set["rir"], 1);
    let logged = edit(json!([{ "log_set": id, "reps": 4 }])).await.unwrap();
    let set = sets(&logged, 1)
        .into_iter()
        .find(|s| s["id"] == id.as_str())
        .unwrap();
    assert_eq!(set["done"], "4 × 175", "{logged}");
    let undone = edit(json!([{ "undo_set": set["done_id"] }])).await.unwrap();
    let set = sets(&undone, 1)
        .into_iter()
        .find(|s| s["id"] == id.as_str())
        .unwrap();
    assert!(set["done"].is_null(), "{undone}");
    // A done set changes only by correcting it.
    let squat_done = sets(&undone, 0)[0]["id"].as_str().unwrap().to_string();
    assert!(edit(json!([{ "set": squat_done, "reps": 9 }]))
        .await
        .is_err());

    // A note, then the end.
    edit(json!([{ "note": "Grip gave out on the rows" }]))
        .await
        .unwrap();
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert_eq!(
        account.active_workout().unwrap().workout.notes[0].text,
        "Grip gave out on the rows"
    );
    edit(json!([{ "end": true, "rating": 3 }])).await.unwrap();
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert!(account.active_workout().is_none());
    let none = edit(json!([{ "note": "late" }])).await.unwrap_err();
    assert!(none.contains("no workout is under way"), "{none}");
}

/// What else the phone does mid-workout, the assistant can too: start a
/// set, answer how one went, and throw the workout away.
#[tokio::test]
async fn an_assistant_starts_answers_and_discards() {
    let mcp = mcp().await;
    training(&mcp).await;
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    let next = account
        .active_workout()
        .unwrap()
        .proposed_sets
        .iter()
        .find(|s| s.exercise == "bench_press" && s.is_working())
        .unwrap()
        .id
        .clone();
    tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "set": next, "rir": 2 }, { "start_set": next }] }),
    )
    .await
    .unwrap();
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert_eq!(
        account.active_workout().unwrap().workout.lifting_set_id,
        next
    );
    tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "log_set": next }, { "answer": next, "reps_left": "2-4" }] }),
    )
    .await
    .unwrap();
    let bad = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "answer": next, "reps_left": "lots" }] }),
    )
    .await
    .unwrap_err();
    assert!(bad.contains("reps_left"), "{bad}");
    // Discard goes alone.
    assert!(tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "note": "x" }, { "discard": true }] }),
    )
    .await
    .is_err());
    let gone = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "discard": true }] }),
    )
    .await
    .unwrap();
    assert_eq!(gone["discarded"], true, "{gone}");
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert!(account.active_workout().is_none());
    assert!(account
        .workouts
        .iter()
        .all(|w| w.workout.id != "phone-start"));
}
