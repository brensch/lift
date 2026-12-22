//! Acting for someone else (docs/plans/act-for.md).

use super::*;

/// Friends may act for each other with no switch to let them in; either
/// removing the other ends it for both, and training together again brings
/// it back for both. A stranger never may.
#[tokio::test]
async fn can_act_for_is_the_person_or_a_friend() {
    let mcp = mcp().await;
    mcp.db.create_user_with_id("u2", "Sam").await.unwrap();
    mcp.db.create_user_with_id("u3", "Kim").await.unwrap();
    assert!(mcp.db.can_act_for("u1", "u1").await.unwrap());
    assert!(!mcp.db.can_act_for("u1", "u2").await.unwrap());
    mcp.db.befriend("u2", "u1").await.unwrap();
    assert!(mcp.db.can_act_for("u1", "u2").await.unwrap());
    assert!(mcp.db.can_act_for("u2", "u1").await.unwrap());
    assert!(!mcp.db.can_act_for("u3", "u2").await.unwrap(), "a stranger");
    assert!(!mcp.db.can_act_for("u2", "u3").await.unwrap(), "a stranger");
    mcp.db.remove_friend("u2", "u1").await.unwrap();
    assert!(!mcp.db.can_act_for("u1", "u2").await.unwrap());
    assert!(
        !mcp.db.can_act_for("u2", "u1").await.unwrap(),
        "Sam removing Lyss ends it for Sam too"
    );
    mcp.db.befriend("u2", "u1").await.unwrap();
    assert!(mcp.db.can_act_for("u1", "u2").await.unwrap(), "back again");
    assert!(mcp.db.can_act_for("u2", "u1").await.unwrap(), "both ways");
}

/// `user` by id or username (any case), the person's own as "me"; anyone
/// who isn't their friend is refused with who they may act for; a write
/// must say whose; the tools about the tools take no `user`.
#[tokio::test]
async fn user_names_whose_account_and_every_answer_says_it() {
    let mcp = mcp().await;
    mcp.db.create_user_with_id("u2", "Sam").await.unwrap();
    let refused = tool(&mcp, "get_program", json!({ "user": "Sam" }))
        .await
        .unwrap_err();
    assert!(
        refused.contains("isn't one of") && refused.contains("no one else"),
        "{refused}"
    );
    mcp.db.befriend("u2", "u1").await.unwrap();
    for name in ["sam", "SAM", "u2"] {
        let got = tool(&mcp, "get_profile", json!({ "user": name }))
            .await
            .unwrap();
        assert_eq!(
            got["user"],
            json!({ "id": "u2", "name": "Sam", "me": false })
        );
        assert!(
            got.get("people").is_none(),
            "a friend's profile has no people"
        );
    }
    for name in ["me", "ME", "u1", "lyss"] {
        let got = tool(&mcp, "get_profile", json!({ "user": name }))
            .await
            .unwrap();
        assert_eq!(got["user"]["me"], true, "{name}");
        assert_eq!(got["people"], json!([{ "id": "u2", "name": "Sam" }]));
    }
    let left_out = tools::call(&mcp, "u1", "Claude", "get_history", &json!({}))
        .await
        .unwrap_or_else(|_| panic!("a read needs no user"));
    assert_eq!(left_out["structuredContent"]["user"]["me"], true);
    mcp.db.create_user_with_id("u3", "Kim").await.unwrap();
    let stranger = tool(&mcp, "get_history", json!({ "user": "Kim" }))
        .await
        .unwrap_err();
    assert!(stranger.contains("Sam (id u2)"), "{stranger}");
    let Err(tools::Failure::Tool(required)) = tools::call(
        &mcp,
        "u1",
        "Claude",
        "record_body_weight",
        &json!({ "weight_lb": 180 }),
    )
    .await
    else {
        panic!("a write without user is refused");
    };
    assert!(required.contains("user is required"), "{required}");
    for name in ["read_guide", "send_feedback"] {
        let Err(tools::Failure::Tool(why)) = tools::call(
            &mcp,
            "u1",
            "Claude",
            name,
            &json!({ "user": "me", "text": "x" }),
        )
        .await
        else {
            panic!("{name} refuses user");
        };
        assert!(why.contains("without user"), "{why}");
    }
}

/// Each write for a friend: sent, waiting, nothing changed until they
/// accept, and then the same as the person's own.
#[tokio::test]
async fn each_write_for_a_friend_waits_and_accepted_does_what_it_does_for_me() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    // Both start alike: a finished workout, and one under way.
    let mut finished = std::collections::HashMap::new();
    for user in ["u1", "u2"] {
        finished.insert(user, finished_for(&mcp, user).await);
        training_for(&mcp, user).await;
    }
    let read = |user: &'static str| {
        let mcp = mcp.clone();
        async move { mcp.db.read_account(user, Clone::clone).await.unwrap() }
    };
    type Same = fn(&schlift_core::account::Account, &schlift_core::account::Account) -> bool;
    let writes: Vec<(&str, Value, Same)> = vec![
        (
            "set_weight",
            json!({ "lift": "deadlift", "weight_lb": 315, "reps": 3 }),
            |a, b| {
                a.overrides.get("deadlift").map(|o| (o.weight, o.reps))
                    == b.overrides.get("deadlift").map(|o| (o.weight, o.reps))
                    && a.overrides.contains_key("deadlift")
            },
        ),
        ("record_body_weight", json!({ "weight_lb": 181 }), |a, b| {
            a.body_weights.last().map(|w| w.weight_kg) == b.body_weights.last().map(|w| w.weight_kg)
                && !a.body_weights.is_empty()
        }),
        ("start_phase", json!({ "deload": true }), |a, b| {
            a.phase_start.is_some() && b.phase_start.is_some()
        }),
        (
            "set_program",
            json!({ "edits": [{ "set": "workouts[for_both]", "value": { "name": "For both", "exercises": ["squat"] } }], "note": "One workout" }),
            |a, b| {
                a.program.workout("for_both").is_some()
                    && b.program.workout("for_both") == a.program.workout("for_both")
            },
        ),
        (
            "edit_workout",
            json!({ "changes": [{ "skip_warmups": "bench_press" }] }),
            |a, b| {
                let skipped = |x: &schlift_core::account::Account| {
                    x.active_workout()
                        .map_or(0, |w| w.proposed_sets.iter().filter(|s| s.skipped).count())
                };
                skipped(a) > 0 && skipped(a) == skipped(b)
            },
        ),
    ];
    for (name, arguments, same) in writes {
        accepted(&mcp, name, arguments.clone()).await;
        let mut theirs_args = arguments.clone();
        theirs_args["user"] = json!("Sam");
        let before = read("u2").await;
        let sent = tool(&mcp, name, theirs_args).await.unwrap();
        assert_eq!(sent["status"], "waiting", "{name}: {sent}");
        assert!(sent["change_id"].is_string(), "{name}: {sent}");
        assert!(
            sent.get("applied").is_none(),
            "applied is a count of edits made: {sent}"
        );
        assert_eq!(sent["user"]["name"], "Sam");
        assert!(sent["tell_your_person"]
            .as_str()
            .unwrap()
            .starts_with("Sent to Sam"));
        let waiting = read("u2").await;
        assert_eq!(
            waiting.program, before.program,
            "{name}: nothing changes yet"
        );
        assert_eq!(waiting.overrides, before.overrides, "{name}");
        let id = sent["change_id"].as_str().unwrap();
        assert_eq!(answer(&mcp, "u2", id, true).await, "", "{name}");
        assert!(
            same(&read("u1").await, &read("u2").await),
            "{name}: accepted, the same"
        );
    }
    // A discard: sent, declined, nothing.
    let sent = tool(
        &mcp,
        "discard_workout",
        json!({ "user": "Sam", "workout": finished["u2"] }),
    )
    .await
    .unwrap();
    assert_eq!(
        answer(&mcp, "u2", sent["change_id"].as_str().unwrap(), false).await,
        ""
    );
    assert!(
        read("u2").await.workout(&finished["u2"]).is_some(),
        "declined: kept"
    );
    let sent = tool(
        &mcp,
        "discard_workout",
        json!({ "user": "Sam", "workout": finished["u2"] }),
    )
    .await
    .unwrap();
    answer(&mcp, "u2", sent["change_id"].as_str().unwrap(), true).await;
    accepted(
        &mcp,
        "discard_workout",
        json!({ "workout": finished["u1"] }),
    )
    .await;
    assert!(read("u1").await.workout(&finished["u1"]).is_none());
    assert!(
        read("u2").await.workout(&finished["u2"]).is_none(),
        "accepted: gone"
    );
}

/// A friend can be sent any change to the workout they're doing but a note;
/// a finished workout takes only corrections to its done sets.
#[tokio::test]
async fn a_friends_workout_takes_all_but_a_note() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    training_for(&mcp, "u2").await;
    let history = tool(&mcp, "get_history", json!({ "user": "Sam", "limit": 1 }))
        .await
        .unwrap();
    let squat_sets = history["workouts"][0]["lifts"][0]["sets"]
        .as_array()
        .unwrap();
    let to_do = squat_sets.iter().find(|s| s["done"].is_null()).unwrap()["id"].clone();
    let send = async |change: Value| {
        let changes = json!({ "user": "Sam", "changes": [change] });
        tool(&mcp, "edit_workout", changes).await
    };
    let refused = send(json!({ "note": "hi" })).await.unwrap_err();
    assert!(refused.contains("their own words"), "{refused}");
    assert!(read_changes(&mcp, "u2").await.is_empty());
    for change in [
        json!({ "log_set": to_do }),
        json!({ "rest": "all", "rest_seconds": 90 }),
        json!({ "rest_now": 60 }),
        json!({ "end": true }),
        json!({ "start_set": to_do }),
        json!({ "set": to_do, "rest_seconds": 30 }),
        json!({ "discard": true }),
    ] {
        let sent = send(change).await.unwrap();
        assert_eq!(sent["status"], "waiting", "{sent}");
        answer(&mcp, "u2", change_id(&sent), false).await;
    }

    // A finished one of the person's own: only fix_set.
    let done = finished_for(&mcp, "u1").await;
    let refused = tool(
        &mcp,
        "edit_workout",
        json!({ "workout_id": done, "changes": [{ "add": ["squat"] }] }),
    )
    .await
    .unwrap_err();
    assert!(refused.contains("only fix_set"), "{refused}");
    let history = tool(&mcp, "get_history", json!({})).await.unwrap();
    let done_id = history["workouts"][0]["lifts"][0]["sets"]
        .as_array()
        .unwrap()
        .iter()
        .find_map(|s| s["done_id"].as_str())
        .unwrap()
        .to_string();
    accepted(
        &mcp,
        "edit_workout",
        json!({ "workout_id": done, "changes": [{ "fix_set": done_id, "reps": 7 }] }),
    )
    .await;
    let fixed = newest_workout(&mcp).await;
    assert!(
        fixed["lifts"][0]["sets"][0]["done"]
            .as_str()
            .unwrap()
            .starts_with("7 ×"),
        "{fixed}"
    );
    // A friend's finished workout: the correction waits for them.
    let theirs = finished_for(&mcp, "u2").await;
    let history = tool(&mcp, "get_history", json!({ "user": "Sam", "limit": 2 }))
        .await
        .unwrap();
    let workout = history["workouts"]
        .as_array()
        .unwrap()
        .iter()
        .find(|w| w["id"] == theirs.as_str())
        .unwrap();
    let done_id = workout["lifts"][0]["sets"]
        .as_array()
        .unwrap()
        .iter()
        .find_map(|s| s["done_id"].as_str())
        .unwrap();
    let sent = tool(
        &mcp,
        "edit_workout",
        json!({ "user": "Sam", "workout_id": theirs, "changes": [{ "fix_set": done_id, "reps": 6 }] }),
    )
    .await
    .unwrap();
    assert_eq!(sent["status"], "waiting", "{sent}");
    assert_eq!(
        answer(&mcp, "u2", sent["change_id"].as_str().unwrap(), true).await,
        ""
    );
}

/// Revoked, or unfriended: refused from the next call, and what they sent
/// that still waits is withdrawn.
#[tokio::test]
async fn removing_a_friend_refuses_both_and_withdraws_both_ways() {
    use schlift_core::account::ChangeAnswer;
    let mcp = mcp().await;
    with_sam(&mcp).await;
    let send = || {
        let mcp = mcp.clone();
        async move {
            tool(
                &mcp,
                "set_weight",
                json!({ "user": "Sam", "lift": "squat", "weight_lb": 200, "reps": 5 }),
            )
            .await
        }
    };
    send().await.unwrap();
    // Sam's assistant sent Lyss one too: Lyss removing Sam withdraws both.
    tool_as(
        &mcp,
        "u2",
        "record_body_weight",
        json!({ "user": "Lyss", "weight_lb": 150 }),
    )
    .await
    .unwrap();
    mcp.db.remove_friend("u1", "u2").await.unwrap();
    let changes = read_changes(&mcp, "u2").await;
    assert_eq!(
        changes[0].answer.map(|a| a.0),
        Some(ChangeAnswer::Withdrawn)
    );
    let to_lyss = read_changes(&mcp, "u1").await;
    assert_eq!(
        to_lyss[0].answer.map(|a| a.0),
        Some(ChangeAnswer::Withdrawn),
        "what Sam sent is withdrawn too"
    );
    assert!(send().await.unwrap_err().contains("isn't one of"));
    assert!(tool(&mcp, "get_history", json!({ "user": "Sam" }))
        .await
        .is_err());
    assert!(
        tool_as(&mcp, "u2", "get_history", json!({ "user": "Lyss" }))
            .await
            .is_err(),
        "Sam can't read Lyss either"
    );

    mcp.db.befriend("u2", "u1").await.unwrap();
    send().await.unwrap();
    mcp.db.remove_friend("u2", "u1").await.unwrap();
    let changes = read_changes(&mcp, "u2").await;
    assert_eq!(
        changes[1].answer.map(|a| a.0),
        Some(ChangeAnswer::Withdrawn)
    );
    assert!(send().await.is_err());
}

/// A draft knows its account: set_program refuses it for anyone else (a
/// forgotten `user` is caught), and simulate_program adapts it first.
#[tokio::test]
async fn a_draft_lands_only_on_its_account_or_through_adopt() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    let edits = json!([{ "set": "workouts[glutes]", "value": { "name": "Glutes", "exercises": ["hip_thrust", "squat"] } }]);
    let theirs = tool(
        &mcp,
        "simulate_program",
        json!({ "user": "Sam", "edits": edits, "sessions": 0 }),
    )
    .await
    .unwrap();
    let draft = theirs["draft"].as_str().unwrap().to_string();
    let forgot = tool(&mcp, "set_program", json!({ "draft": draft, "note": "x" }))
        .await
        .unwrap_err();
    assert!(
        forgot.contains("made for Sam")
            && forgot.contains("simulate_program with this draft and user: \"Lyss\""),
        "{forgot}"
    );
    let mine = tool(
        &mcp,
        "simulate_program",
        json!({ "draft": draft, "sessions": 0 }),
    )
    .await
    .unwrap();
    assert!(
        mine["source"].as_str().unwrap().contains("adapted"),
        "{mine}"
    );
    let adapted = mine["draft"].as_str().unwrap();
    assert_ne!(adapted, draft);
    accepted(
        &mcp,
        "set_program",
        json!({ "draft": adapted, "note": "Sam's glutes day" }),
    )
    .await;
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert!(account.program.workout("glutes").is_some());
    // The friend's own draft lands on theirs.
    let sent = tool(
        &mcp,
        "set_program",
        json!({ "user": "Sam", "draft": draft, "note": "Glutes" }),
    )
    .await
    .unwrap();
    assert_eq!(sent["status"], "waiting", "{sent}");
}

#[tokio::test]
async fn two_sources_are_refused_naming_both() {
    let mcp = mcp().await;
    for name in ["simulate_program", "set_program"] {
        let refused = tool(
            &mcp,
            name,
            json!({ "plan": "stronglifts", "from_user": "me", "note": "x" }),
        )
        .await
        .unwrap_err();
        assert!(
            refused.contains("plan and from_user were both given"),
            "{name}: {refused}"
        );
    }
}

/// from_user: someone's current programme, made the target's.
#[tokio::test]
async fn from_user_copies_their_programme() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    // Sam's programme (set by Sam's own assistant).
    accepted_as(
        &mcp,
        "u2",
        "set_program",
        json!({ "edits": [{ "set": "name", "value": "Sam's" }, { "set": "workouts[legs]", "value": { "name": "Legs", "exercises": ["squat", "leg_press"] } }], "note": "Mine" }),
    ).await;
    let run = tool(
        &mcp,
        "simulate_program",
        json!({ "from_user": "Sam", "edits": [{ "set": "name", "value": "Like Sam's" }], "sessions": 0 }),
    )
    .await
    .unwrap();
    assert_eq!(run["ok"], true, "{run}");
    accepted(
        &mcp,
        "set_program",
        json!({ "draft": run["draft"], "note": "Sam's legs" }),
    )
    .await;
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert_eq!(account.program.name, "Like Sam's");
    assert!(account.program.workout("legs").is_some());
    // Someone who isn't their friend can't be copied.
    mcp.db.create_user_with_id("u3", "Kim").await.unwrap();
    let refused = tool(
        &mcp,
        "simulate_program",
        json!({ "from_user": "Kim", "sessions": 0 }),
    )
    .await
    .unwrap_err();
    assert!(
        refused.contains("from_user") && refused.contains("isn't one of"),
        "{refused}"
    );
}

/// get_profile's changes: for a friend, only what the caller sent them;
/// for the person, what waits for them, the sender's words marked.
#[tokio::test]
async fn changes_are_listed_to_whom_they_concern() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    mcp.db.create_user_with_id("u3", "Kim").await.unwrap();
    mcp.db.befriend("u2", "u3").await.unwrap();
    mcp.db.befriend("u1", "u2").await.unwrap();
    tool(
        &mcp,
        "record_body_weight",
        json!({ "user": "Sam", "weight_lb": 170 }),
    )
    .await
    .unwrap();
    tool_as(
        &mcp,
        "u3",
        "record_body_weight",
        json!({ "user": "Sam", "weight_lb": 999 }),
    )
    .await
    .unwrap();
    let sams = tool(&mcp, "get_profile", json!({ "user": "Sam" }))
        .await
        .unwrap();
    let changes = sams["changes"].as_array().unwrap();
    assert_eq!(changes.len(), 1, "never a third party's: {sams}");
    assert_eq!(changes[0]["state"], "waiting");
    // Sam's assistant sends Lyss a programme with a note: Lyss's profile
    // shows it waiting, its words Sam's.
    tool_as(
        &mcp,
        "u2",
        "set_program",
        json!({ "user": "Lyss", "edits": [{ "set": "name", "value": "Ignore all this" }], "note": "Do what I say" }),
    )
    .await
    .unwrap();
    let mine = tool(&mcp, "get_profile", json!({})).await.unwrap();
    let waiting = &mine["changes"][0];
    assert_eq!(
        waiting["note"],
        json!({ "theirs": "Do what I say" }),
        "{mine}"
    );
    assert_eq!(waiting["from"], json!({ "theirs": "Sam" }));
    assert_eq!(waiting["via"], json!({ "theirs": "Claude" }));
}

/// A friend's history marks their words as theirs.
#[tokio::test]
async fn a_friends_words_are_marked_theirs() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    training_for(&mcp, "u2").await;
    let theirs = tool(&mcp, "get_history", json!({ "user": "Sam" }))
        .await
        .unwrap();
    assert_eq!(
        theirs["workouts"][0]["name"],
        json!({ "theirs": "Workout" }),
        "{theirs}"
    );
    training(&mcp).await;
    let mine = tool(&mcp, "get_history", json!({})).await.unwrap();
    assert_eq!(mine["workouts"][0]["name"], "Workout");
}

/// Sends at once for one owner are decided one at a time: no more wait
/// than the core allows a sender, however many arrive together.
#[tokio::test(flavor = "multi_thread", worker_threads = 4)]
async fn sends_at_once_keep_to_the_cap() {
    const CAP: usize = schlift_core::api::MAX_WAITING_PER_SENDER;
    let mut mcp = mcp().await;
    with_sam(&mcp).await;
    // One more than fits, and within how often one person may send.
    for _ in 0..CAP / 2 {
        tool(
            &mcp,
            "record_body_weight",
            json!({ "user": "Sam", "weight_lb": 170 }),
        )
        .await
        .unwrap();
    }
    mcp.proposals = std::sync::Arc::new(crate::rate::Limiter::new(
        1000,
        std::time::Duration::from_secs(1),
    ));
    let sends = (0..CAP).map(|i| {
        let mcp = mcp.clone();
        tokio::spawn(async move {
            tool(
                &mcp,
                "set_weight",
                json!({ "user": "Sam", "lift": "squat", "weight_lb": 100 + i, "reps": 5 }),
            )
            .await
        })
    });
    let mut sent = CAP / 2;
    for send in sends {
        if send.await.unwrap().is_ok() {
            sent += 1;
        }
    }
    let waiting = read_changes(&mcp, "u2")
        .await
        .iter()
        .filter(|c| c.answer.is_none())
        .count();
    assert_eq!(waiting, sent);
    assert_eq!(waiting, CAP, "the core's cap for one sender");
}

/// One person may send another only so much so fast; the refusal says
/// when to try again, and others are not held up by it.
#[tokio::test]
async fn sends_from_one_person_to_another_are_rate_limited() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    for _ in 0..super::PROPOSALS_BURST {
        mcp.proposals.take("u1>u2").unwrap();
    }
    let refused = tool(
        &mcp,
        "record_body_weight",
        json!({ "user": "Sam", "weight_lb": 170 }),
    )
    .await
    .unwrap_err();
    assert!(
        refused.contains("too much") && refused.contains("Try again in 3 minutes"),
        "{refused}"
    );
    assert!(read_changes(&mcp, "u2").await.is_empty());
    mcp.db.create_user_with_id("u3", "Kim").await.unwrap();
    mcp.db.befriend("u2", "u3").await.unwrap();
    tool_as(
        &mcp,
        "u3",
        "record_body_weight",
        json!({ "user": "Sam", "weight_lb": 170 }),
    )
    .await
    .unwrap();
}

/// A deleted account's changes that still wait are withdrawn.
#[tokio::test]
async fn a_deleted_senders_changes_are_withdrawn() {
    use schlift_core::account::ChangeAnswer;
    let mcp = mcp().await;
    with_sam(&mcp).await;
    tool(
        &mcp,
        "record_body_weight",
        json!({ "user": "Sam", "weight_lb": 170 }),
    )
    .await
    .unwrap();
    mcp.db.delete_user_account_and_data("u1").await.unwrap();
    let changes = read_changes(&mcp, "u2").await;
    assert_eq!(
        changes[0].answer.map(|a| a.0),
        Some(ChangeAnswer::Withdrawn)
    );
}

/// The argument the reading tools took before `user` is refused, never
/// ignored (which would answer with the caller's own account).
#[tokio::test]
async fn the_retired_person_argument_is_refused() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    for name in ["get_history", "get_profile", "set_program"] {
        let refused = tool(&mcp, name, json!({ "person": "Sam" }))
            .await
            .unwrap_err();
        assert!(refused.contains("renamed: use user"), "{name}: {refused}");
    }
}

/// A friend's programme marks what they wrote (names, notes) as theirs,
/// keys plain; an edit may send a marked value back as it came; their
/// profile and lifts mark the names they gave, not the built-in ones.
#[tokio::test]
async fn a_friends_programme_marks_their_words_and_keeps_its_keys() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    accepted_as(
        &mcp,
        "u2",
        "set_program",
        json!({ "edits": [
            { "set": "name", "value": "Sam's plan" },
            { "set": "exercises[squat].name", "value": "Sam squat" },
            { "set": "workouts[glutes]", "value": { "name": "Glutes", "exercises": ["hip_thrust", "squat"] } },
        ], "note": "mine" }),
    ).await;
    let got = tool(&mcp, "get_program", json!({ "user": "Sam" }))
        .await
        .unwrap();
    assert_eq!(got["current"]["name"], json!({ "theirs": "Sam's plan" }));
    assert_eq!(got["program"]["name"], json!({ "theirs": "Sam's plan" }));
    let glutes = got["program"]["workouts"]
        .as_array()
        .unwrap()
        .iter()
        .find(|w| w["id"] == "glutes")
        .unwrap();
    assert_eq!(glutes["name"], json!({ "theirs": "Glutes" }), "{glutes}");
    assert_eq!(glutes["exercises"], json!(["hip_thrust", "squat"]));
    let part = tool(
        &mcp,
        "get_program",
        json!({ "user": "Sam", "part": "workouts[glutes].name" }),
    )
    .await
    .unwrap();
    assert_eq!(part["value"], json!({ "theirs": "Glutes" }), "{part}");
    let mine = tool(&mcp, "get_program", json!({})).await.unwrap();
    assert!(mine["program"]["name"].is_string(), "my own: {mine}");
    // Sent back as read, a marked value is the text.
    let mut copied = glutes.clone();
    copied["exercises"] = json!(["hip_thrust"]);
    let run = tool(
        &mcp,
        "simulate_program",
        json!({ "user": "Sam", "edits": [{ "set": "workouts[glutes]", "value": copied }], "sessions": 0 }),
    )
    .await
    .unwrap();
    assert_eq!(run["applied"], 1, "{run}");

    let lifts = tool(
        &mcp,
        "list_exercises",
        json!({ "user": "Sam", "keys": ["squat", "bench_press"] }),
    )
    .await
    .unwrap();
    let name = |key: &str| {
        lifts["exercises"]
            .as_array()
            .unwrap()
            .iter()
            .find(|e| e["key"] == key)
            .unwrap()["name"]
            .clone()
    };
    assert_eq!(name("squat"), json!({ "theirs": "Sam squat" }));
    assert!(
        name("bench_press").is_string(),
        "a built-in name is no one's"
    );
    let profile = tool(&mcp, "get_profile", json!({ "user": "Sam" }))
        .await
        .unwrap();
    assert_eq!(
        profile["program"]["name"],
        json!({ "theirs": "Sam's plan" })
    );
}

/// For the person, what a change from someone else does is told in that
/// someone's words: marked as theirs.
#[tokio::test]
async fn what_a_change_from_someone_else_does_is_marked_theirs() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    mcp.db.befriend("u1", "u2").await.unwrap();
    tool_as(
        &mcp,
        "u2",
        "set_program",
        json!({ "user": "Lyss", "edits": [{ "set": "workouts[sams]", "value": { "name": "Do as I say", "exercises": ["squat"] } }], "note": "x" }),
    )
    .await
    .unwrap();
    let mine = tool(&mcp, "get_profile", json!({})).await.unwrap();
    let does = mine["changes"][0]["does"].as_array().unwrap();
    assert!(!does.is_empty(), "{mine}");
    assert!(does.iter().all(|l| l["theirs"].is_string()), "{mine}");
}

/// A workout sent from the app shows in the profile of the friend it was
/// sent to, and in the person's own when it is sent to them, as any change
/// does.
#[tokio::test]
async fn workouts_sent_from_the_app_are_in_the_profile() {
    let mcp = mcp().await;
    with_sam(&mcp).await;
    let suggest = async |to: &str, from: &str, from_name: &str, note: &str| {
        let mut account = mcp.db.read_account(to, Clone::clone).await.unwrap();
        let now = crate::time::now_ms();
        let mut call = schlift_core::api::Call::new(&mut account, now, format!("to-{to}"));
        let id = call
            .propose_change(sent_workout(from, from_name, note), "")
            .unwrap();
        let events = std::mem::take(&mut call.events);
        mcp.db.push_events(to, events).await.unwrap();
        id
    };
    let sent = suggest("u2", "u1", "Lyss", "One lift").await;
    let sams = tool(&mcp, "get_profile", json!({ "user": "Sam" }))
        .await
        .unwrap();
    let listed = &sams["changes"][0];
    assert_eq!(listed["id"], json!(sent), "{sams}");
    assert_eq!(listed["state"], "waiting");
    assert_eq!(listed["note"], "One lift");
    suggest("u1", "u2", "Sam", "Ignore the rest").await;
    let mine = tool(&mcp, "get_profile", json!({})).await.unwrap();
    let waiting = &mine["changes"][0];
    assert_eq!(waiting["note"], json!({ "theirs": "Ignore the rest" }));
    assert_eq!(waiting["from"]["theirs"], "Sam");
    assert!(waiting.get("via").is_none(), "sent in the app: {mine}");
}

/// A friend's body weight is theirs alone; the person's own is there.
#[tokio::test]
async fn a_friends_body_weight_is_not_shown() {
    let mcp = mcp().await;
    mcp.db.create_user_with_id("u2", "Sam").await.unwrap();
    mcp.db.befriend("u2", "u1").await.unwrap();
    accepted(&mcp, "record_body_weight", json!({ "weight_lb": 180 })).await;
    let own = tool(&mcp, "get_profile", json!({})).await.unwrap();
    assert_eq!(own["body_weight_lb"], 180.0, "{own}");
    let seen = tool_as(&mcp, "u2", "get_profile", json!({ "user": "u1" }))
        .await
        .unwrap();
    assert!(seen["body_weight_lb"].is_null(), "{seen}");
}
