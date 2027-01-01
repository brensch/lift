//! Every assistant's changes wait for a yes, the person's own too, by one
//! path and of the same kinds whoever's it is.

use super::*;
use schlift_core::account::Account;

async fn read(mcp: &Mcp, user: &str) -> Account {
    mcp.db.read_account(user, Clone::clone).await.unwrap()
}

fn adds(id: &str) -> Value {
    json!([{ "set": format!("workouts[{id}]"), "value": { "name": id, "exercises": ["squat"] } }])
}

/// The sets of the workout under way, by id, as get_history gives them.
async fn sets(mcp: &Mcp, user: &str) -> Vec<Value> {
    let history = tool(mcp, "get_history", json!({ "user": user, "limit": 1 }))
        .await
        .unwrap();
    history["workouts"][0]["lifts"][0]["sets"]
        .as_array()
        .unwrap()
        .clone()
}

/// Every write, on the person's own account and on a friend's: waits,
/// changes nothing, and does what it says once accepted.
#[tokio::test]
async fn every_write_waits_whoever_the_assistant_is() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    for (who, id) in [("me", "u1"), ("Sam", "u2")] {
        let finished = finished_for(&mcp, id).await;
        let workout = training_for(&mcp, id).await;
        let all = sets(&mcp, who).await;
        let to_do = all.iter().find(|s| s["done"].is_null()).unwrap();
        let first = to_do["id"].clone();
        type Done = Box<dyn Fn(&Account) -> bool>;
        let first_id = first.as_str().unwrap().to_string();
        let gone = finished.clone();
        let under_way = workout.clone();
        let writes: Vec<(&str, Value, Done)> = vec![
            (
                "set_program",
                json!({ "edits": adds("extra"), "note": "More" }),
                Box::new(|a| a.program.workout("extra").is_some()),
            ),
            (
                "set_weight",
                json!({ "lift": "deadlift", "weight_lb": 315, "reps": 3 }),
                Box::new(|a| a.overrides.contains_key("deadlift")),
            ),
            (
                "start_phase",
                json!({ "deload": true }),
                Box::new(|a| a.phase_start.is_some()),
            ),
            (
                "record_body_weight",
                json!({ "weight_lb": 180 }),
                Box::new(|a| !a.body_weights.is_empty()),
            ),
            (
                "edit_workout",
                json!({ "changes": [{ "rest": "all", "rest_seconds": 45 }] }),
                Box::new(|a| {
                    a.active_workout()
                        .is_some_and(|w| w.proposed_sets.iter().any(|s| s.rest_seconds == 45))
                }),
            ),
            (
                "edit_workout",
                json!({ "changes": [{ "log_set": first }] }),
                Box::new(move |a| {
                    a.active_workout().is_some_and(|w| {
                        w.completed_sets
                            .iter()
                            .any(|c| c.proposed_set_id == first_id)
                    })
                }),
            ),
            (
                "discard_workout",
                json!({ "workout": finished }),
                Box::new(move |a| a.workout(&gone).is_none()),
            ),
            (
                "edit_workout",
                json!({ "changes": [{ "discard": true }] }),
                Box::new(move |a| a.workout(&under_way).is_none()),
            ),
        ];
        for (name, mut arguments, done) in writes {
            arguments["user"] = json!(who);
            let sent = tool(&mcp, name, arguments.clone()).await.unwrap();
            assert_eq!(sent["status"], "waiting", "{who} {name}: {sent}");
            assert!(
                !done(&read(&mcp, id).await),
                "{who} {name}: nothing changes yet"
            );
            let waiting = read(&mcp, id).await.changes.last().unwrap().clone();
            assert_eq!(waiting.id, change_id(&sent));
            assert_eq!(waiting.proposed.from, "person:u1");
            assert_eq!(waiting.proposed.via, "Claude");
            assert_eq!(answer(&mcp, id, change_id(&sent), false).await, "");
            assert!(
                !done(&read(&mcp, id).await),
                "{who} {name}: denied, nothing changes"
            );
            let sent = tool(&mcp, name, arguments).await.unwrap();
            let problem = answer(&mcp, id, change_id(&sent), true).await;
            assert_eq!(problem, "", "{who} {name}");
            assert!(done(&read(&mcp, id).await), "{who} {name}: accepted");
        }
    }
}

/// Two programme changes of edits alone, one after the other before either
/// is answered: one change waits, and it does both.
#[tokio::test]
async fn a_second_programme_change_keeps_the_first() {
    let mcp = mcp().await;
    let first = tool(
        &mcp,
        "set_program",
        json!({ "edits": adds("one"), "note": "One" }),
    )
    .await
    .unwrap();
    assert!(first.get("builds_on").is_none(), "{first}");
    // Read through simulate_program's draft, as an assistant works.
    let draft = tool(
        &mcp,
        "simulate_program",
        json!({ "edits": adds("two"), "sessions": 0 }),
    )
    .await
    .unwrap();
    let second = tool(
        &mcp,
        "set_program",
        json!({ "draft": draft["draft"], "note": "Two" }),
    )
    .await
    .unwrap();
    assert!(
        second["builds_on"]
            .as_str()
            .unwrap()
            .contains(change_id(&first)),
        "{second}"
    );
    let third = tool(
        &mcp,
        "set_program",
        json!({ "edits": adds("three"), "note": "Three" }),
    )
    .await
    .unwrap();
    let waiting: Vec<_> = read_changes(&mcp, "u1")
        .await
        .into_iter()
        .filter(|c| c.answer.is_none())
        .collect();
    assert_eq!(waiting.len(), 1, "one to answer");
    assert_eq!(waiting[0].id, change_id(&third));
    // Meanwhile the person changed the programme themselves: that stays.
    let mut account = read(&mcp, "u1").await;
    let mut call =
        schlift_core::api::Call::new(&mut account, crate::time::now_ms(), "by-hand-meanwhile");
    let doc = schlift_core::program::edit::apply(
        &call.account.program,
        &[json!({ "set": "notes", "value": "Mine" })],
    )
    .unwrap();
    call.set_program(schlift_core::pb::SetProgramRequest {
        program_json: doc.to_string(),
        ..Default::default()
    })
    .unwrap();
    let events = std::mem::take(&mut call.events);
    mcp.db.push_events("u1", events).await.unwrap();
    assert_eq!(answer(&mcp, "u1", change_id(&third), true).await, "");
    let program = read(&mcp, "u1").await.program;
    for id in ["one", "two", "three"] {
        assert!(program.workout(id).is_some(), "{id}");
    }
    assert_eq!(program.notes, "Mine");
}

/// A source of its own starts again, and says so; a draft made before the
/// change it would undo was sent is refused.
#[tokio::test]
async fn starting_again_is_said() {
    let mcp = mcp().await;
    let stale = tool(
        &mcp,
        "simulate_program",
        json!({ "edits": adds("stale"), "sessions": 0 }),
    )
    .await
    .unwrap();
    let first = tool(
        &mcp,
        "set_program",
        json!({ "edits": adds("one"), "note": "One" }),
    )
    .await
    .unwrap();
    let refused = tool(
        &mcp,
        "set_program",
        json!({ "draft": stale["draft"], "note": "Stale" }),
    )
    .await
    .unwrap_err();
    assert!(refused.contains("a change of yours"), "{refused}");
    // Starting again takes back what waits only when it is named: the sender
    // may not have made it.
    let mut again = json!({ "from_user": "me", "edits": adds("again"), "note": "Again" });
    let tried = json!({ "from_user": "me", "edits": adds("again"), "sessions": 0 });
    let tried = tool(&mcp, "simulate_program", tried).await.unwrap();
    assert_eq!(tried["waiting"]["id"], change_id(&first));
    assert!(tried["waiting"]["then"].to_string().contains("replaces"));
    let refused = tool(&mcp, "set_program", again.clone()).await.unwrap_err();
    assert!(
        refused.contains(change_id(&first)) && refused.contains("one: new workout"),
        "{refused}"
    );
    let waiting = read_changes(&mcp, "u1").await;
    assert!(waiting.iter().all(|c| c.answer.is_none()));
    again["replaces"] = json!(change_id(&first));
    let again = tool(&mcp, "set_program", again).await.unwrap();
    let only = json!({ "change": change_id(&first) });
    let first_is = tool(&mcp, "get_profile", only).await.unwrap();
    assert_eq!(first_is["change"]["state"], "withdrawn");
    let why = first_is["change"]["why"].as_str().unwrap();
    assert!(why.contains(change_id(&again)), "{why}");
    let said = again["replaced"].as_str().unwrap();
    assert!(said.contains(change_id(&first)), "{said}");
    assert_eq!(answer(&mcp, "u1", change_id(&again), true).await, "");
    let program = read(&mcp, "u1").await.program;
    assert!(program.workout("again").is_some() && program.workout("one").is_none());
}

/// Another of the person's assistants has a change of its own.
#[tokio::test]
async fn two_assistants_do_not_take_each_others_place() {
    let mcp = mcp().await;
    for (client, id) in [("Claude", "one"), ("Other", "two")] {
        tools::call(
            &mcp,
            "u1",
            client,
            "set_program",
            &json!({ "user": "me", "edits": adds(id), "note": "x" }),
        )
        .await
        .unwrap_or_else(|_| panic!("{client}"));
    }
    let waiting = read_changes(&mcp, "u1").await;
    assert!(waiting.iter().all(|c| c.answer.is_none()));
    assert_eq!(waiting.len(), 2);
    for change in waiting {
        assert_eq!(answer(&mcp, "u1", &change.id, true).await, "");
    }
    let program = read(&mcp, "u1").await.program;
    assert!(program.workout("one").is_some() && program.workout("two").is_some());
}

/// The profile says what became of the assistant's own changes, in plain
/// text; a friend's are theirs, and don't use up its room.
#[tokio::test]
async fn the_profile_says_what_became_of_them() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    mcp.db.befriend("u1", "u2").await.unwrap();
    for _ in 0..schlift_core::api::MAX_WAITING_PER_SENDER {
        tool_as(
            &mcp,
            "u2",
            "record_body_weight",
            json!({ "user": "Lyss", "weight_lb": 150 }),
        )
        .await
        .unwrap();
    }
    let by_hand = json!({ "lift": "squat", "weight_lb": 225, "reps": 5 });
    let yes = tool(&mcp, "set_weight", by_hand.clone()).await.unwrap();
    let no = tool(&mcp, "set_weight", by_hand).await.unwrap();
    answer(&mcp, "u1", change_id(&yes), true).await;
    answer(&mcp, "u1", change_id(&no), false).await;
    let profile = tool(&mcp, "get_profile", json!({})).await.unwrap();
    assert!(profile.get("suggestions").is_none());
    let listed = profile["changes"].as_array().unwrap();
    let of = |id: &str| listed.iter().find(|c| c["id"] == id).unwrap();
    assert_eq!(of(change_id(&yes))["state"], "accepted");
    assert_eq!(of(change_id(&no))["state"], "declined");
    assert_eq!(of(change_id(&yes))["from"], "me");
    let waiting = tool(&mcp, "record_body_weight", json!({ "weight_lb": 180 }))
        .await
        .unwrap();
    let profile = tool(&mcp, "get_profile", json!({})).await.unwrap();
    let listed = profile["changes"].as_array().unwrap();
    let mine = listed.iter().find(|c| c["id"] == change_id(&waiting));
    assert_eq!(mine.unwrap()["does"][0], "Body weight: 180 lb");
    assert_eq!(listed[0]["from"], json!({ "theirs": "Sam" }));
}

/// A lift's sets changed while a phase that sets them runs: the answer
/// says nobody would see it, and where to change it instead.
#[tokio::test]
async fn a_change_the_phase_wins_over_is_said() {
    let mcp = mcp().await;
    let first = json!({ "edits": adds("legs"), "note": "Legs" });
    let sent = tool(&mcp, "set_program", first).await.unwrap();
    assert_eq!(answer(&mcp, "u1", change_id(&sent), true).await, "");
    let phase = json!([{ "set": "phases", "value": [{ "id": "block", "name": "Strength block",
        "weeks": 4, "settings": { "sets": 5, "rest_seconds": 180 } }] }]);
    let sent = tool(
        &mcp,
        "set_program",
        json!({ "edits": phase, "note": "Phase" }),
    )
    .await
    .unwrap();
    assert!(sent.get("changes_nothing").is_none(), "{sent}");
    assert_eq!(answer(&mcp, "u1", change_id(&sent), true).await, "");
    let lift = read(&mcp, "u1").await.program.workouts[0].exercises[0].clone();
    let edits = json!([{ "set": format!("exercises[{lift}].settings.sets"), "value": 2 }]);
    let sent = tool(
        &mcp,
        "set_program",
        json!({ "edits": edits, "note": "Fewer" }),
    )
    .await
    .unwrap();
    let said = sent["changes_nothing"].as_str().unwrap();
    assert!(
        said.contains("Strength block") && said.contains("phases["),
        "{said}"
    );
    let profile = tool(&mcp, "get_profile", json!({})).await.unwrap();
    assert!(
        profile["changes"][0]["changes_nothing"].is_string(),
        "{profile}"
    );
}

/// What isn't in the workout yet can't be named, and the refusal says why;
/// a note for a friend isn't sent.
#[tokio::test]
async fn a_workout_change_waiting_is_not_in_the_workout() {
    let mut mcp = mcp().await;
    // Until every app reads one change that takes another's place.
    mcp.set_options = false;
    with_sam(&mcp).await;
    training_for(&mcp, "u1").await;
    training_for(&mcp, "u2").await;
    let add = json!({ "changes": [{ "add": ["deadlift"] }] });
    tool(&mcp, "edit_workout", add).await.unwrap();
    let refused = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "adjust": "deadlift", "weight_lb": 200 }] }),
    )
    .await
    .unwrap_err();
    assert!(refused.contains("still waiting"), "{refused}");
    let note = json!([{ "note": "Deeper" }]);
    tool(&mcp, "edit_workout", json!({ "changes": note }))
        .await
        .unwrap();
    let refused = tool(
        &mcp,
        "edit_workout",
        json!({ "user": "Sam", "changes": note }),
    )
    .await
    .unwrap_err();
    assert!(refused.contains("own words"), "{refused}");
}

/// An import's lift sorted on a yes, the person's own or a friend's.
#[tokio::test]
async fn a_lift_waits_to_be_sorted() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    for (who, id) in [("me", "u1"), ("Sam", "u2")] {
        let mut account = read(&mcp, id).await;
        let mut program = (*account.program).clone();
        let like = program.exercise("barbell_row").unwrap().clone();
        program.exercises.push(schlift_core::program::ExerciseDef {
            key: "sled".into(),
            name: "Sled".into(),
            builtin: false,
            unsorted: true,
            ..like
        });
        let mut call =
            schlift_core::api::Call::new(&mut account, crate::time::now_ms(), "imported");
        call.record_program(program, "app", "").unwrap();
        let events = std::mem::take(&mut call.events);
        mcp.db.push_events(id, events).await.unwrap();
        let sort = json!({ "user": who, "exercise": "sled", "weights": { "quads": 1 },
            "equipment": "machine" });
        let sent = tool(&mcp, "sort_lift", sort.clone()).await.unwrap();
        let waits = |a: &Account| a.program.exercise("sled").unwrap().unsorted;
        assert!(waits(&read(&mcp, id).await), "{who}");
        assert_eq!(answer(&mcp, id, change_id(&sent), true).await, "", "{who}");
        assert!(!waits(&read(&mcp, id).await), "{who}");
        assert!(tool(&mcp, "sort_lift", sort).await.is_err(), "{who}");
    }
}

/// What the assistant is told, and the consent page says, is what happens.
#[tokio::test]
async fn they_are_told_that_changes_wait() {
    let mcp = mcp().await;
    let Ok(guide) = tools::call(&mcp, "u1", "Claude", "read_guide", &json!({})).await else {
        panic!("the guide reads");
    };
    let guide = guide["content"][0]["text"].as_str().unwrap();
    let (before, now) = (
        tools::instructions(false, false),
        tools::instructions(true, false),
    );
    for (what, text) in [("before", before.as_str()), ("now", &now), ("guide", guide)] {
        for said in ["your own person's too", "taps Accept", "`status: waiting`"] {
            let text = text.split_whitespace().collect::<Vec<_>>().join(" ");
            assert!(text.contains(said), "{what}: {said}");
        }
    }
    for tool in tools::list(true, false) {
        let says = tool["inputSchema"]["properties"]["user"]["description"]
            .as_str()
            .is_some_and(|d| d.contains("waits for their yes"));
        let writes = tool["annotations"]["readOnlyHint"] != true && tool["name"] != "send_feedback";
        assert_eq!(says, writes, "{}", tool["name"]);
    }
    assert!(super::super::CAN[1].contains("waits for your yes"));
}

/// Changes sent together may go on from one another: a lift added, then
/// every set's rest, the added lift's with them.
#[tokio::test]
async fn a_set_another_change_adds_can_be_changed_with_it() {
    let mcp = mcp().await;
    training_for(&mcp, "u1").await;
    let changes = json!([{ "add": ["barbell_row"] }, { "rest": "all", "rest_seconds": 150 }]);
    let sent = tool(&mcp, "edit_workout", json!({ "changes": changes }))
        .await
        .unwrap();
    let profile = tool(&mcp, "get_profile", json!({})).await.unwrap();
    let does = profile["changes"][0]["does"].as_array().unwrap();
    for line in [
        "Barbell Row: Added, finds your weight first, then 3 × 5",
        "Barbell Row: Rest 150 s",
    ] {
        assert!(does.contains(&json!(line)), "{does:?}");
    }
    assert_eq!(answer(&mcp, "u1", change_id(&sent), true).await, "");
    let account = read(&mcp, "u1").await;
    let sets = &account.active_workout().unwrap().proposed_sets;
    let added: Vec<_> = sets
        .iter()
        .filter(|s| s.exercise == "barbell_row")
        .collect();
    assert!(!added.is_empty());
    assert!(added.iter().all(|s| s.rest_seconds == 150), "{added:?}");
}
