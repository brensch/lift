//! edit_workout's own words: whole lifts, single sets by name, what stays
//! in the programme, and one change waiting at a time.

use super::*;
use schlift_core::account::Account;
use schlift_core::pb::{Measure, SetRole};

async fn read(mcp: &Mcp) -> Account {
    mcp.db.read_account("u1", Clone::clone).await.unwrap()
}

/// A workout of the programme's own, "Legs", under way.
async fn legs(mcp: &Mcp) -> String {
    let edits = json!([
        { "set": "workouts[legs]", "value": { "name": "Legs",
            "exercises": ["squat", "bench_press", "barbell_row"] } },
    ]);
    accepted(
        mcp,
        "set_program",
        json!({ "edits": edits, "note": "Legs", "starting_weights": {
            "squat": { "weight_lb": 225, "reps": 5 },
            "bench_press": { "weight_lb": 165, "reps": 5, "sets": 3 },
            "barbell_row": { "weight_lb": 135, "reps": 8 }
        } }),
    )
    .await;
    let mut account = read(mcp).await;
    let mut call = schlift_core::api::Call::new(&mut account, crate::time::now_ms(), "legs-start");
    let started = call
        .start_workout(schlift_core::pb::StartWorkoutRequest {
            template_id: "legs".into(),
            ..Default::default()
        })
        .unwrap();
    let events = std::mem::take(&mut call.events);
    mcp.db.buffer_events("u1", events, true).await.unwrap();
    started.id
}

fn working<'a>(account: &'a Account, lift: &str) -> Vec<&'a schlift_core::pb::ProposedSet> {
    let sets = &account.active_workout().unwrap().proposed_sets;
    sets.iter()
        .filter(|s| s.exercise == lift && s.is_working() && !s.cancelled)
        .collect()
}

fn lines(sent: &Value) -> Vec<&str> {
    let does = sent["does"].as_array().unwrap();
    does.iter().filter_map(Value::as_str).collect()
}

/// "This workout and all the ones after it", in one call and one Accept.
#[tokio::test]
async fn one_accept_changes_today_and_every_time_after() {
    let mcp = mcp().await;
    legs(&mcp).await;
    let sent = tool(
        &mcp,
        "edit_workout",
        json!({ "keep": true, "why": "Steadier squats", "changes": [
            { "adjust": "squat", "sets": 5, "reps": 5, "rep_seconds": 4 },
            { "add": "push_up", "sets": 1, "reps": 10, "amrap": true },
            { "swap": "barbell_row", "with": "seated_cable_row", "weight_lb": 100 }
        ] }),
    )
    .await
    .unwrap();
    let does = lines(&sent);
    for line in [
        "Push-Up: Added, 1 × 10+",
        "Seated Cable Row: In place of Barbell Row, 100 lb, 3 × 8",
    ] {
        assert!(does.contains(&line), "{line}: {does:?}");
    }
    assert_eq!(does[0], "Squat: 5 × 5, 4 s a rep", "today first");
    let kept: Vec<_> = does
        .iter()
        .filter_map(|l| l.strip_prefix("From now on, in Legs: "))
        .collect();
    assert_eq!(kept.len(), 3, "{does:?}");
    assert_eq!(kept[0], "Squat: 5 × 5–8, 4 s a rep");
    assert!(kept[1].starts_with("Seated Cable Row: In place of Barbell Row, 3 × "));
    assert!(kept[2].starts_with("Push-Up: Added, 1 × "));
    assert_eq!(does.len(), 6, "{does:?}");
    assert!(
        sent["kept"]
            .as_array()
            .unwrap()
            .contains(&json!("squat: rep_seconds")),
        "{sent}"
    );
    assert_eq!(
        read_changes(&mcp, "u1").await.last().unwrap().proposed.note,
        "Steadier squats"
    );

    assert_eq!(answer(&mcp, "u1", change_id(&sent), true).await, "");
    let account = read(&mcp).await;
    let squat = working(&account, "squat");
    assert_eq!(squat.len(), 5);
    assert!(squat.iter().all(|s| s.rep_ms == 4000 && s.target_reps == 5));
    let push_up = working(&account, "push_up");
    assert_eq!(push_up.len(), 1);
    assert_eq!(push_up[0].role(), SetRole::Amrap);
    let workout = account.program.workout("legs").unwrap();
    assert_eq!(
        workout.exercises,
        ["squat", "bench_press", "seated_cable_row", "push_up"]
    );
    assert_eq!(workout.lifts["squat"].rep_seconds, Some(4.0));
    assert_eq!(workout.lifts["squat"].sets, Some(5));
}

/// A second call goes on from the first, whose sets already have names;
/// both are answered once. `replaces` starts over, or takes it back.
#[tokio::test]
async fn a_second_change_goes_on_from_the_first() {
    let mcp = mcp().await;
    legs(&mcp).await;
    let first = tool(
        &mcp,
        "edit_workout",
        json!({ "why": "A finisher", "changes": [{ "add": "push_up", "sets": 3, "reps": 10 }] }),
    )
    .await
    .unwrap();
    let second = tool(
        &mcp,
        "edit_workout",
        json!({ "why": "To failure", "changes": [{ "set": "push_up:last", "amrap": true }] }),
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
    let changes = read_changes(&mcp, "u1").await;
    let waiting: Vec<_> = changes.iter().filter(|c| c.answer.is_none()).collect();
    assert_eq!(waiting.len(), 1);
    assert_eq!(waiting[0].proposed.note, "To failure");
    // The programme too, going on from both.
    let third = tool(
        &mcp,
        "set_program",
        json!({ "note": "Rows", "edits": [
            { "set": "workouts[pull]", "value": { "name": "Pull", "exercises": ["barbell_row"] } }
        ] }),
    )
    .await
    .unwrap();
    assert!(third["builds_on"].is_string(), "{third}");
    assert_eq!(answer(&mcp, "u1", change_id(&third), true).await, "");
    let account = read(&mcp).await;
    let push_up = working(&account, "push_up");
    assert_eq!(push_up.len(), 3);
    assert_eq!(push_up[2].role(), SetRole::Amrap);
    assert!(account.program.workout("pull").is_some());

    let wrong = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "remove": "squat" }] }),
    )
    .await
    .unwrap();
    let instead = tool(
        &mcp,
        "edit_workout",
        json!({ "replaces": wrong["change_id"], "changes": [{ "remove": "bench_press" }] }),
    )
    .await
    .unwrap();
    assert_eq!(lines(&instead), ["Bench Press: Removed"]);
    let back = tool(
        &mcp,
        "edit_workout",
        json!({ "replaces": instead["change_id"] }),
    )
    .await
    .unwrap();
    assert_eq!(back["status"], "withdrawn");
    let late = tool(
        &mcp,
        "edit_workout",
        json!({ "replaces": instead["change_id"] }),
    )
    .await
    .unwrap_err();
    assert!(late.contains("answered already: withdrawn"), "{late}");
}

/// What waited and can't be done any more is left out, and said.
#[tokio::test]
async fn what_no_longer_applies_is_dropped_and_said() {
    let mcp = mcp().await;
    legs(&mcp).await;
    tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "set": "squat:1", "weight_lb": 200 }, { "remove": "bench_press" }] }),
    )
    .await
    .unwrap();
    // Set 1 is done on the phone meanwhile.
    let mut account = read(&mcp).await;
    let id = working(&account, "squat")[0].id.clone();
    let workout_id = account.active_workout_id.clone();
    let mut call = schlift_core::api::Call::new(&mut account, crate::time::now_ms(), "done-set");
    call.append_workout_mutations(schlift_core::pb::AppendWorkoutMutationsRequest {
        mutations: vec![schlift_core::pb::WorkoutMutation {
            mutation: Some(schlift_core::pb::workout_mutation::Mutation::CompleteSet(
                schlift_core::pb::CompleteSetRequest {
                    workout_id,
                    proposed_set_id: id,
                    actual_reps: 5,
                    actual_weight: 225.0,
                    completed_at_ms: crate::time::now_ms(),
                },
            )),
        }],
    })
    .unwrap();
    let events = std::mem::take(&mut call.events);
    mcp.db.buffer_events("u1", events, true).await.unwrap();
    let sent = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "set": "squat:2", "reps": 3 }] }),
    )
    .await
    .unwrap();
    let dropped = sent["dropped"].as_array().unwrap();
    assert_eq!(dropped.len(), 1, "{sent}");
    assert!(
        dropped[0].as_str().unwrap().contains("Squat set 1"),
        "{sent}"
    );
    assert_eq!(
        lines(&sent),
        ["Bench Press: Removed", "Squat set 2: 3 reps"]
    );
    assert_eq!(answer(&mcp, "u1", change_id(&sent), true).await, "");
}

/// A set timed, an interval, and a list of sets; and today's history says
/// all of it, with the names.
#[tokio::test]
async fn sets_take_seconds_intervals_and_lists() {
    let mcp = mcp().await;
    legs(&mcp).await;
    accepted(
        &mcp,
        "edit_workout",
        json!({ "changes": [
            { "set": "bench_press:last", "seconds": 30 },
            { "adjust": "squat", "every_seconds": 120 },
            { "adjust": "barbell_row", "sets": [{}, { "reps": 6 }, { "reps": 4, "weight_lb": 155 }] },
            { "rest": "all", "rest_seconds": 75 }
        ] }),
    )
    .await;
    let account = read(&mcp).await;
    let bench = working(&account, "bench_press");
    assert_eq!(bench.last().unwrap().measure(), Measure::Seconds);
    assert!(working(&account, "squat")
        .iter()
        .all(|s| s.every_seconds == 120));
    let rows: Vec<_> = working(&account, "barbell_row")
        .iter()
        .map(|s| (s.target_reps, s.target_weight))
        .collect();
    assert_eq!(rows, [(rows[0].0, 135.0), (6, 135.0), (4, 155.0)]);
    let workout = newest_workout(&mcp).await;
    let bench = workout["lifts"]
        .as_array()
        .unwrap()
        .iter()
        .find(|l| l["exercise"] == "bench_press")
        .unwrap();
    let last = bench["sets"].as_array().unwrap().last().unwrap();
    assert_eq!(last["name"], "bench_press:3");
    assert_eq!(last["target"], "30 s × 165");
}

/// Nothing is ignored: what isn't understood is refused, saying what is.
#[tokio::test]
async fn a_field_it_does_not_take_is_refused() {
    let mcp = mcp().await;
    legs(&mcp).await;
    for (change, says) in [
        (
            json!({ "adjust": "squat", "tempo": "3-1-1" }),
            "rep_seconds",
        ),
        (
            json!({ "adjust": "squat", "repz": 5 }),
            "doesn't take `repz`",
        ),
        (json!({ "adjust": "squat", "reps": "5" }), "is a number"),
        (json!({ "adjust": "squat", "sets": 40 }), "1 to 20"),
        (json!({ "set": "squat:9", "reps": 5 }), "squat:1, squat:2"),
        (
            json!({ "set": "squat:1", "reps": 5, "seconds": 30 }),
            "one thing",
        ),
        (
            json!({ "adjust": "squat", "sets": [{ "rep": 5 }] }),
            "doesn't take `rep`",
        ),
        (
            json!({ "remove": "squat", "add": "curl" }),
            "each change is one of",
        ),
        (
            json!({ "log_set": "squat:1", "keep": true }),
            "doesn't take `keep`",
        ),
    ] {
        let why = tool(&mcp, "edit_workout", json!({ "changes": [change.clone()] }))
            .await
            .unwrap_err();
        assert!(
            why.contains(says) && why.contains("nothing changed"),
            "{change}: {why}"
        );
    }
    let odd = json!({ "changes": [{ "remove": "squat" }], "kept": true });
    let why = tool(&mcp, "edit_workout", odd).await.unwrap_err();
    assert!(why.contains("doesn't take `kept`"), "{why}");
}

/// Before every app reads them, the new words are refused and not told of.
#[tokio::test]
async fn the_new_words_wait_for_every_app() {
    let mut mcp = mcp().await;
    mcp.set_options = false;
    legs(&mcp).await;
    for call in [
        json!({ "changes": [{ "adjust": "squat", "rep_seconds": 4 }] }),
        json!({ "changes": [{ "set": "squat:1", "seconds": 30 }] }),
        json!({ "changes": [{ "swap": "squat", "with": "leg_press" }] }),
        json!({ "changes": [{ "adjust": "squat", "sets": 5 }], "keep": true }),
        json!({ "changes": [{ "add": "push_up", "sets": 1 }] }),
    ] {
        let why = tool(&mcp, "edit_workout", call.clone()).await.unwrap_err();
        assert!(why.contains("isn't available yet"), "{call}: {why}");
    }
    let edits = json!([{ "set": "exercises[squat].settings.rep_seconds", "value": 4 }]);
    let why = tool(&mcp, "set_program", json!({ "edits": edits, "note": "x" }))
        .await
        .unwrap_err();
    assert!(why.contains("isn't available yet"), "{why}");
    accepted(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "set": "squat:1", "tempo": "3-1-1" }, { "adjust": "squat", "sets": 5 }] }),
    )
    .await;
    assert_eq!(working(&read(&mcp).await, "squat").len(), 5);

    let told = |on: bool| {
        let guide = tools::list(on);
        format!(
            "{}{}",
            serde_json::to_string(&guide).unwrap(),
            tools::instructions(on)
        )
    };
    assert!(!told(false).contains("rep_seconds") && told(true).contains("rep_seconds"));
    let Ok(guide) = tools::call(&mcp, "u1", "Claude", "read_guide", &json!({})).await else {
        panic!("the guide reads");
    };
    let guide = guide["content"][0]["text"].as_str().unwrap();
    assert!(
        !guide.contains("rep_seconds") && !guide.contains("<!--"),
        "the guide"
    );
}

/// What can't be done as asked is refused, not done some other way.
#[tokio::test]
async fn what_would_be_left_out_is_refused_or_said() {
    let mcp = mcp().await;
    let id = legs(&mcp).await;
    let refused = async |ask: Value, why: &str| {
        let error = tool(&mcp, "edit_workout", ask).await.unwrap_err();
        assert!(error.contains(why), "{error}");
    };
    // A set's number is what it counts, and one of them.
    refused(
        json!({ "changes": [{ "log_set": "squat:1", "seconds": 30 }] }),
        "counts reps",
    )
    .await;
    refused(
        json!({ "changes": [{ "log_set": "squat:1", "reps": [8, 12] }] }),
        "one number",
    )
    .await;
    // A set taken out is today's.
    refused(
        json!({ "changes": [{ "set": "squat:3", "cancel": true, "keep": true }] }),
        "just for today",
    )
    .await;
    let sent = tool(
        &mcp,
        "edit_workout",
        json!({ "keep": true, "changes": [
            { "set": "squat:3", "cancel": true },
            { "adjust": "squat", "rep_seconds": 4 }
        ] }),
    )
    .await
    .unwrap();
    assert!(sent["notes"].to_string().contains("today"), "{sent}");
    // Throwing the workout away takes the programme's part too, and says so.
    refused(
        json!({ "keep": true, "changes": [{ "discard": true }] }),
        "set_program",
    )
    .await;
    let discard = tool(
        &mcp,
        "edit_workout",
        json!({ "changes": [{ "discard": true }] }),
    )
    .await
    .unwrap();
    assert!(
        discard["withdrawn"].to_string().contains(change_id(&sent)),
        "{discard}"
    );
    assert_eq!(answer(&mcp, "u1", change_id(&discard), false).await, "");
    let account = read(&mcp).await;
    assert_eq!(account.active_workout().unwrap().workout.id, id);
}

/// A change for a workout that ended lapses whole: the next one doesn't
/// bring its programme half back.
#[tokio::test]
async fn a_change_to_a_workout_that_is_over_isnt_gone_on_from() {
    let mcp = mcp().await;
    let id = legs(&mcp).await;
    let waiting = tool(
        &mcp,
        "edit_workout",
        json!({ "keep": true, "changes": [{ "adjust": "squat", "sets": 5 }] }),
    )
    .await
    .unwrap();
    let mut account = read(&mcp).await;
    let mut call = schlift_core::api::Call::new(&mut account, crate::time::now_ms(), "legs-end");
    call.end_workout(schlift_core::pb::EndWorkoutRequest {
        workout_id: id,
        ..Default::default()
    })
    .unwrap();
    let events = std::mem::take(&mut call.events);
    mcp.db.buffer_events("u1", events, true).await.unwrap();
    let sent = tool(
        &mcp,
        "set_program",
        json!({ "note": "Rest", "edits": [
            { "set": "exercises[bench_press].settings.rest_seconds", "value": 150 }
        ] }),
    )
    .await
    .unwrap();
    assert!(
        sent["dropped"].to_string().contains(change_id(&waiting)),
        "{sent}"
    );
    assert!(sent.get("builds_on").is_none(), "{sent}");
    assert_eq!(answer(&mcp, "u1", change_id(&sent), true).await, "");
    let program = read(&mcp).await.program;
    assert!(!program.workout("legs").unwrap().lifts.contains_key("squat"));
}

/// Kept in a phase that sets the same thing, it reaches every workout: the
/// card and the answer say so.
#[tokio::test]
async fn a_phases_reach_is_said() {
    let mcp = mcp().await;
    let phase = |id: &str, name: &str, sets: i32| {
        json!({ "set": format!("phases[{id}]"), "value": {
            "name": name, "weeks": 4, "settings": { "sets": sets } } })
    };
    accepted(
        &mcp,
        "set_program",
        json!({ "note": "Phases", "edits": [
            phase("volume", "Volume", 4), phase("strength", "Strength", 3)
        ] }),
    )
    .await;
    legs(&mcp).await;
    let sent = tool(
        &mcp,
        "edit_workout",
        json!({ "keep": true, "changes": [{ "adjust": "squat", "sets": 5 }] }),
    )
    .await
    .unwrap();
    let does = lines(&sent);
    assert!(
        does.iter()
            .any(|l| l.starts_with("From now on, in every Volume workout: Squat: 5 × ")),
        "{does:?}"
    );
    assert!(
        sent["from_now_on"].to_string().contains("every workout"),
        "{sent}"
    );
}

/// Every weight and pace a person can ask for is one that can be kept: a
/// share or a pace that doesn't read back as written can't be recorded.
#[tokio::test]
async fn any_weight_and_pace_can_be_kept() {
    let mcp = mcp().await;
    legs(&mcp).await;
    for weight in (95..=235).step_by(5) {
        let sent = tool(
            &mcp,
            "edit_workout",
            json!({ "keep": true, "why": "A lighter last set", "changes": [
                { "set": "bench_press:last", "weight_lb": weight }
            ] }),
        )
        .await;
        assert!(sent.is_ok(), "{weight}: {sent:?}");
    }
    for halves in 2..=40 {
        let pace = f64::from(halves) / 2.0;
        let sent = tool(
            &mcp,
            "edit_workout",
            json!({ "keep": true, "why": "A pace", "changes": [
                { "adjust": "squat", "rep_seconds": pace }
            ] }),
        )
        .await;
        assert!(sent.is_ok(), "{pace}: {sent:?}");
    }
}

/// One lift new to them doesn't stop the whole workout's rests.
#[tokio::test]
async fn a_rest_for_every_lift_reaches_one_finding_its_weight() {
    let mcp = mcp().await;
    legs(&mcp).await;
    let sent = accepted(
        &mcp,
        "edit_workout",
        json!({ "keep": true, "why": "Two minutes", "changes": [
            { "add": "deadlift" },
            { "rest": "all", "rest_seconds": 125 }
        ] }),
    )
    .await;
    let account = read(&mcp).await;
    let legs = account.program.workout("legs").unwrap();
    for lift in ["squat", "bench_press", "deadlift"] {
        let kept = legs.lifts.get(lift).and_then(|l| l.rest_seconds);
        assert_eq!(kept, Some(125), "{lift}: {sent:?}");
    }
}

/// A workout that isn't the programme's keeps nothing, and the answer says
/// what would; a refusal says what else is waiting and how to leave it out;
/// every answer asks for a word on the tools.
#[tokio::test]
async fn an_answer_says_what_to_do_next() {
    let mcp = mcp().await;
    training_for(&mcp, "u1").await;
    let sent = tool(
        &mcp,
        "edit_workout",
        json!({ "keep": true, "changes": [{ "adjust": "squat", "sets": 4 }] }),
    )
    .await
    .unwrap();
    let today = sent["just_today"].as_array().unwrap();
    assert_eq!(today.len(), 1, "{sent}");
    assert!(today[0].as_str().unwrap().contains("set_program"), "{sent}");
    assert!(sent["then"].as_str().unwrap().contains("send_feedback"));
    let typo = json!({ "changes": [{ "adjust": "bench", "sets": 4 }] });
    let why = tool(&mcp, "edit_workout", typo).await.unwrap_err();
    assert!(why.contains(change_id(&sent)), "{why}");
    assert!(why.contains("replaces"), "{why}");
}

/// A lift never done says it starts with a test, and how not to have one.
#[tokio::test]
async fn a_lift_never_done_says_it_starts_with_a_test() {
    let mcp = mcp().await;
    legs(&mcp).await;
    let swap = json!({ "changes": [{ "swap": "squat", "with": "leg_press", "sets": 3 }] });
    let sent = tool(&mcp, "edit_workout", swap).await.unwrap();
    assert!(
        lines(&sent)[0].contains("finds your weight first"),
        "{sent}"
    );
    let said = sent["finds_weight_first"][0].as_str().unwrap();
    assert!(
        said.contains("weight_lb") && said.contains("test"),
        "{sent}"
    );
    // Just the weight, on top of the one waiting: plain sets, all of it.
    let weight = json!({ "changes": [{ "adjust": "leg_press", "weight_lb": 140 }] });
    let sent = tool(&mcp, "edit_workout", weight).await.unwrap();
    assert!(sent.get("finds_weight_first").is_none(), "{sent}");
    assert_eq!(answer(&mcp, "u1", change_id(&sent), true).await, "");
    let account = read(&mcp).await;
    let laid = working(&account, "leg_press");
    assert_eq!(laid.len(), 3);
    assert!(laid.iter().all(|s| s.target_weight == 140.0));
    assert!(working(&account, "squat").is_empty());
}

/// "No rest" in a superset is none, and the card says the rests there are.
#[tokio::test]
async fn a_superset_rests_as_it_was_asked_to() {
    for (asked, said, rests) in [
        (json!({ "rest_seconds": 0 }), "no rest", (0, 0)),
        (
            json!({ "rest_seconds": 90 }),
            "15 s between, 90 s after each round",
            (15, 90),
        ),
        (
            json!({ "rest_seconds": 90, "between_seconds": 0 }),
            "no rest between, 90 s after each round",
            (0, 90),
        ),
    ] {
        let mcp = mcp().await;
        legs(&mcp).await;
        let mut group = asked;
        group["group"] = json!(["bench_press", "barbell_row"]);
        let sent = tool(&mcp, "edit_workout", json!({ "changes": [group] }))
            .await
            .unwrap();
        let line = format!("Superset: Bench Press + Barbell Row, {said}");
        assert_eq!(lines(&sent), [line.as_str()], "{sent}");
        assert_eq!(answer(&mcp, "u1", change_id(&sent), true).await, "");
        let account = read(&mcp).await;
        for (lift, rest) in [("bench_press", rests.0), ("barbell_row", rests.1)] {
            let sets = working(&account, lift);
            assert!(sets.iter().all(|s| s.rest_seconds == rest), "{lift}");
        }
    }
}

/// A lift still to find its weight rests as its superset does once it has,
/// and the card says so before that.
#[tokio::test]
async fn a_supersets_rests_outlast_a_test() {
    let mcp = mcp().await;
    legs(&mcp).await;
    let changes = json!([
        { "add": "overhead_press", "sets": 3, "reps": 8 },
        { "group": ["overhead_press", "barbell_row"], "between_seconds": 45, "rest_seconds": 90 },
    ]);
    let sent = tool(&mcp, "edit_workout", json!({ "changes": changes }))
        .await
        .unwrap();
    assert!(
        lines(&sent).contains(
            &"Superset: Overhead Press + Barbell Row, 45 s between, 90 s after each round"
        ),
        "{sent}"
    );
    assert_eq!(answer(&mcp, "u1", change_id(&sent), true).await, "");
    let account = read(&mcp).await;
    let record = account.active_workout().unwrap();
    let decided = record.decision("overhead_press").unwrap();
    assert!(decided.calibration);
    assert_eq!(
        (decided.sets, decided.reps, decided.rest_seconds),
        (3, 8, 45)
    );
    let row = working(&account, "barbell_row");
    assert!(row.iter().all(|s| s.rest_seconds == 90));
}

/// Fewer sets for today leave a lift where it was next time: it says so.
#[tokio::test]
async fn fewer_sets_for_today_say_what_they_do_next_time() {
    let mcp = mcp().await;
    legs(&mcp).await;
    let sets = |n: i32| json!({ "changes": [{ "adjust": "squat", "sets": n }] });
    let more = tool(&mcp, "edit_workout", sets(6)).await.unwrap();
    assert!(more.get("notes").is_none(), "{more}");
    let mut fewer = sets(2);
    fewer["replaces"] = json!(change_id(&more));
    let fewer = tool(&mcp, "edit_workout", fewer).await.unwrap();
    let note = fewer["notes"][0].as_str().unwrap();
    assert!(note.contains("next time"), "{fewer}");
}

/// A lift there already, not tested yet, put in a superset with a new one:
/// neither is said to take the other's place.
#[tokio::test]
async fn a_superset_with_one_still_to_test_is_no_swap() {
    let mcp = mcp().await;
    legs(&mcp).await;
    let press = json!({ "changes": [{ "add": "overhead_press", "before": "bench_press" }] });
    let sent = tool(&mcp, "edit_workout", press).await.unwrap();
    assert_eq!(answer(&mcp, "u1", change_id(&sent), true).await, "");
    let changes = json!([
        { "add": "dumbbell_row", "weight_lb": 25, "sets": 3, "reps": 10, "before": "bench_press" },
        { "group": ["overhead_press", "dumbbell_row"], "between_seconds": 45, "rest_seconds": 90 },
    ]);
    let sent = tool(&mcp, "edit_workout", json!({ "changes": changes }))
        .await
        .unwrap();
    assert_eq!(
        lines(&sent),
        [
            "Dumbbell Row: Added, 25 lb, 3 × 10",
            "Superset: Overhead Press + Dumbbell Row, 45 s between, 90 s after each round"
        ],
        "{sent}"
    );
}

/// A lift stopped part way says so, and two new ones in a superset are said
/// once each.
#[tokio::test]
async fn a_lift_stopped_part_way_says_so() {
    let mcp = mcp().await;
    legs(&mcp).await;
    let log = json!({ "changes": [{ "log_set": "squat:1" }] });
    let sent = tool(&mcp, "edit_workout", log).await.unwrap();
    assert_eq!(answer(&mcp, "u1", change_id(&sent), true).await, "");
    let changes = json!([
        { "remove": "squat" },
        { "add": "incline_dumbbell_press", "sets": 3, "reps": 10 },
        { "add": "lateral_raise", "sets": 3, "reps": 12 },
        { "group": ["incline_dumbbell_press", "lateral_raise"], "between_seconds": 45, "rest_seconds": 90 },
    ]);
    let sent = tool(&mcp, "edit_workout", json!({ "changes": changes }))
        .await
        .unwrap();
    assert_eq!(
        lines(&sent),
        [
            "Squat: Stops here, what's done stays",
            "Incline Dumbbell Press: Added, finds your weight first, then 3 × 10",
            "Lateral Raise: Added, finds your weight first, then 3 × 12",
            "Superset: Incline Dumbbell Press + Lateral Raise, 45 s between, 90 s after each round"
        ],
        "{sent}"
    );
}

/// A muscle group's parts and id, and the groups' new name in an edit,
/// wait for every app too: an older one drops them from what it saves.
#[tokio::test]
async fn a_groups_parts_wait_for_every_app() {
    let mut mcp = mcp().await;
    mcp.muscle_groups = false;
    let grip = |list: &str, more: Value| {
        let mut value = json!({ "name": "Grip", "short_name": "Grip", "region": "arms" });
        value
            .as_object_mut()
            .unwrap()
            .extend(more.as_object().unwrap().clone());
        json!({ "edits": [{ "set": format!("{list}[grip]"), "value": value }], "note": "x" })
    };
    let parts = json!({ "parts": ["palmaris_longus"] });
    for refused in [
        grip("muscles", parts.clone()),
        grip("muscles", json!({ "id": "mine" })),
        grip("muscle_groups", json!({})),
    ] {
        let why = tool(&mcp, "set_program", refused.clone())
            .await
            .unwrap_err();
        assert!(why.contains("available yet"), "{refused}: {why}");
    }
    accepted(&mcp, "set_program", grip("muscles", json!({}))).await;
    mcp.muscle_groups = true;
    accepted(&mcp, "set_program", grip("muscle_groups", parts)).await;
}
