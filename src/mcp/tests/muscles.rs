//! Small muscles, their groups, and exercises said by them, once they are
//! counted.

use super::*;

/// The server once accounts count by small muscles, and "u1"'s does.
async fn small() -> Mcp {
    let mut mcp = mcp().await;
    mcp.small_muscles = true;
    let ordered = schlift_core::events::Event {
        seq: 0,
        id: "small".into(),
        at_ms: crate::time::now_ms(),
        fact: schlift_core::events::Fact::MuscleGroupsOrdered(Default::default()),
    };
    mcp.db
        .buffer_events("u1", vec![ordered], true)
        .await
        .unwrap();
    mcp
}

/// What `list` holds of `field`, as text.
fn each<'a>(list: &'a Value, field: &str) -> Vec<&'a str> {
    let list = list.as_array().unwrap().iter();
    list.map(|one| one[field].as_str().unwrap()).collect()
}

fn anvil() -> Value {
    json!({ "set": "exercises[anvil_squat]", "value": {
        "name": "Anvil Squat", "equipment": "barbell", "description": "Hug an anvil.",
        "trains": { "quad": 1, "glute max": 1, "lower_back": 0.25 } } })
}

/// A thousand exercises are found a few at a time, each on a short line,
/// and read whole by key.
#[tokio::test]
async fn exercises_are_found_and_read() {
    let mcp = small().await;
    let all = tool(&mcp, "list_exercises", json!({})).await.unwrap();
    assert_eq!(all["found"], 1000);
    assert_eq!(all["shown"], 20);
    assert!(all.to_string().len() < 4000, "{}", all.to_string().len());
    let found = tool(
        &mcp,
        "list_exercises",
        json!({ "query": "db incline press" }),
    )
    .await
    .unwrap();
    assert_eq!(
        found["exercises"][0],
        json!({
            "key": "incline_dumbbell_press",
            "name": "Incline Dumbbell Press",
            "equipment": "dumbbell",
            "groups": { "chest": 1.0, "front_delts": 0.5, "triceps": 0.5 },
            "variation_of": "dumbbell_bench_press",
        })
    );
    let calves = json!({ "muscle": "soleus", "equipment": ["dumbbell", "bodyweight"] });
    let found = tool(&mcp, "list_exercises", calves).await.unwrap();
    let equipment = each(&found["exercises"], "equipment");
    assert!(equipment
        .iter()
        .all(|e| ["dumbbell", "bodyweight"].contains(e)));
    let squat = tool(&mcp, "list_exercises", json!({ "keys": ["squat"] }))
        .await
        .unwrap();
    assert_eq!(squat["exercises"][0]["trains"]["vastus_lateralis"], 1.0);
    assert!(squat["exercises"][0]["form"].as_str().unwrap().len() > 50);
    let none = tool(&mcp, "list_exercises", json!({ "query": "flurbo" }))
        .await
        .unwrap();
    assert!(none["note"].as_str().unwrap().contains("fewer words"));
}

/// An exercise of their own by a group's name: checked, sent, and counted
/// once it is accepted, with what was understood said each time.
#[tokio::test]
async fn an_exercise_is_added() {
    let mcp = small().await;
    let checked = tool(
        &mcp,
        "simulate_program",
        json!({ "sessions": 0, "edits": [anvil()] }),
    )
    .await
    .unwrap();
    let said = &checked["exercises"][0];
    assert_eq!(said["is"], "new");
    assert_eq!(
        said["groups"],
        json!({ "quads": 1.0, "glutes": 1.0, "lower_back": 0.25 })
    );
    assert_eq!(said["trains"]["vastus_medialis"], 1.0);
    let alike = each(&said["already_there_and_like_it"], "key");
    assert!(alike.contains(&"squat"), "{alike:?}");
    accepted(
        &mcp,
        "set_program",
        json!({ "draft": checked["draft"], "note": "Their anvil" }),
    )
    .await;
    let found = tool(&mcp, "list_exercises", json!({ "query": "anvil" }))
        .await
        .unwrap();
    assert_eq!(found["exercises"][0]["own"], true);
    let program = tool(&mcp, "get_program", json!({})).await.unwrap();
    assert_eq!(
        each(&program["program"]["exercises"], "key"),
        ["anvil_squat"]
    );
}

/// A group is made, and the week read by it.
#[tokio::test]
async fn a_group_is_made_and_read() {
    let mcp = small().await;
    accepted(
        &mcp,
        "set_program",
        json!({ "note": "Push together", "edits": [{ "set": "muscle_groups[my_push]", "value": {
            "name": "Push", "muscles": ["chest", "front_delts", "triceps"] } }] }),
    )
    .await;
    let read = tool(&mcp, "get_muscles", json!({ "group": "my_push" }))
        .await
        .unwrap();
    let group = &read["groups"][0];
    assert_eq!(group["name"], "Push");
    assert_eq!(group["muscles"].as_array().unwrap().len(), 9);
    let shares = group["muscles"].as_array().unwrap().iter();
    let shares: i64 = shares.map(|m| m["share_percent"].as_i64().unwrap()).sum();
    assert!((97..=103).contains(&shares), "{shares}");
    let week = tool(&mcp, "get_muscles", json!({})).await.unwrap();
    assert!(week.to_string().len() < 2500, "{}", week.to_string().len());
    let all = tool(&mcp, "get_muscles", json!({ "all": true }))
        .await
        .unwrap();
    assert!(each(&all["muscles_in_no_group"], "id").contains(&"psoas_major"));
}

/// What a change does, as the person reads it before they accept.
#[tokio::test]
async fn what_a_change_does_is_said_by_muscle() {
    let mcp = small().await;
    for (edits, says) in [
        (
            json!([{ "set": "exercises[landmine_press].trains", "value": {
                "pectoralis_major_clavicular": 1, "pectoralis_major_sternocostal": 0.25,
                "front_delts": 0.5, "triceps": 0.5 } }]),
            "Landmine Press: upper chest from 0.5 to 1; front delts from 1 to 0.5; triceps long head from 0.25 to 0.5; core, side delts and serratus no longer counted",
        ),
        (
            json!([{ "set": "exercises[hanging_swing]", "value": {
                "name": "Hanging Swing", "equipment": "bodyweight",
                "trains": { "psoas_major": 1, "core": 0.5 } } }]),
            "Hanging Swing: New, works psoas (hip flexor) 1, core 0.5",
        ),
        (
            json!([{ "set": "workouts[pull]", "value": {
                "name": "Pull", "exercises": ["lat_pulldown", "barbell_curl"] } }]),
            "Pull: Added, Lat Pulldown 3 × 8–12; Barbell Curl 3 × 8–12",
        ),
        (
            json!([{ "set": "muscle_groups[my_arms]", "value": {
                "name": "Arms", "muscles": ["biceps", "triceps"] } }]),
            "Arms: New, biceps and triceps; 10 to 20 sets a week; last on Home",
        ),
    ] {
        let arguments = json!({ "note": "x", "draft": null, "edits": edits });
        let mcp = mcp.clone();
        let sent = tool(&mcp, "set_program", arguments).await.unwrap();
        let does = sent["does"].to_string();
        assert!(does.contains(says), "{says}: {does}");
        answer(&mcp, "u1", change_id(&sent), false).await;
    }
    let edits = json!([
        { "set": "muscle_groups[back].on_home", "value": true },
        { "set": "muscle_groups[chest].on_home", "value": false },
    ]);
    let sent = tool(&mcp, "set_program", json!({ "note": "x", "edits": edits }))
        .await
        .unwrap();
    assert_eq!(sent["already_so"], json!(["muscle_groups[back].on_home"]));
    assert_eq!(sent["muscle_groups"][0]["target_sets"], json!([10, 20]));
}

/// What can't be done says what can.
#[tokio::test]
async fn a_refusal_names_the_way() {
    let mcp = small().await;
    let exercise = |name: &str, equipment: &str, trains: Value| {
        json!({ "set": "exercises[thing]", "value": {
            "name": name, "equipment": equipment, "trains": trains } })
    };
    let group = json!({ "name": "Grip", "muscles": ["forearms"] });
    for (edit, says) in [
        (
            exercise("Bench Press", "barbell", json!({ "chest": 1 })),
            "exercises[bench_press]",
        ),
        (
            exercise("Thing", "kettlebell", json!({ "chest": 1 })),
            "a kettlebell or a loose plate is a dumbbell",
        ),
        (
            exercise("Thing", "barbell", json!({ "wibble": 1 })),
            "get_muscles with `all` lists them",
        ),
        (
            exercise("Thing", "barbell", json!({ "shoulders": 1 })),
            "front_delts, side_delts and rear_delts",
        ),
        (
            json!({ "set": "muscles[grip]", "value": group }),
            "muscle_groups[id]",
        ),
        (
            json!({ "set": "muscle_groups[grip]", "value": group }),
            "my_push",
        ),
        (
            exercise("Thing", "barbell", json!({ "hamstrngs": 1 })),
            "did you mean hamstrings",
        ),
        (
            exercise("Thing", "barbell", json!({ "chest": 0.7 })),
            "1, 0.5 or 0.25",
        ),
        (
            json!({ "unset": "exercises[bench_pres].trains" }),
            "did you mean bench_press",
        ),
        (
            json!({ "set": "recovery.hours.chest", "value": 60 }),
            "pectoralis_major_sternocostal",
        ),
        (
            json!({ "set": "muscle_groups[back].target", "value": "lots" }),
            "or one number for both",
        ),
        (
            json!({ "remove": "muscle_groups[back]" }),
            "muscle_groups[back].on_home to false",
        ),
    ] {
        let arguments = json!({ "note": "x", "user": "me", "edits": [edit] });
        let refused = tool(&mcp, "set_program", arguments).await.unwrap_err();
        assert!(refused.contains(says), "{edit}: {refused}");
        assert!(!refused.contains("struct "), "{refused}");
        assert!(!refused.contains(r#""path": """#), "{refused}");
    }
}

/// Nothing told to an assistant says muscles the way they were counted.
#[tokio::test]
async fn the_guide_is_of_small_muscles() {
    let mcp = small().await;
    let read = |section: &'static str| {
        let mcp = mcp.clone();
        async move {
            let arguments = json!({ "section": section });
            let read = tools::call(&mcp, "u1", "Claude", "read_guide", &arguments).await;
            let Ok(read) = read else {
                panic!("the guide reads")
            };
            read["content"][0]["text"].as_str().unwrap().to_string()
        }
    };
    let guide = read("").await;
    let tools = json!(tools::list(false, true)).to_string();
    let instructions = tools::instructions(false, true);
    for text in [&guide, &tools, &instructions] {
        for before in [
            "`weights`",
            "muscles[",
            "\\\"weights\\\"",
            "<!--",
            "min_credit",
        ] {
            let kept = text.replace("].muscles[", "").replace("].muscles", "");
            assert!(!kept.contains(before), "{before} is still said");
        }
    }
    assert!(read("trains").await.contains("anvil_squat"));
    assert!(read("muscle_groups").await.contains("my_push"));
}

/// What a change did is still said once it is answered.
#[tokio::test]
async fn an_accepted_change_keeps_what_it_did() {
    let mcp = small().await;
    let edits = json!([{ "set": "exercises[bench_press].trains", "value": {
        "chest": 1, "front_delts": 0.5, "triceps_lateral": 0.25 } }]);
    let arguments = json!({ "note": "x", "edits": edits });
    let sent = tool(&mcp, "set_program", arguments).await.unwrap();
    let does = sent["does"].clone();
    assert!(does[0].as_str().unwrap().contains("from 0.5 to 0.25"));
    assert_eq!(answer(&mcp, "u1", change_id(&sent), true).await, "");
    let one = json!({ "change": change_id(&sent) });
    let told = tool(&mcp, "get_profile", one).await.unwrap();
    assert_eq!(told["change"]["state"], "accepted");
    assert_eq!(told["change"]["does"], does);
}

/// A draft says what its week gives each group beside what they get now, a
/// target may be one number, and an earlier week can be read.
#[tokio::test]
async fn a_normal_week_is_told() {
    let mcp = small().await;
    let edits = json!([
        { "set": "workouts[legs_more]", "value": {
            "name": "Legs more", "exercises": ["calf_raise", "leg_curl"], "rotation": true } },
        { "set": "muscle_groups[calves].target", "value": 8 },
        { "set": "muscle_groups[my_shins]", "value": {
            "name": "Shins and calves too", "muscles": ["calves"], "target": 8 } },
    ]);
    let arguments = json!({ "edits": edits, "sessions": 0, "muscles": ["soleus"] });
    let draft = tool(&mcp, "simulate_program", arguments).await.unwrap();
    let week = &draft["normal_week"];
    let groups = week["groups"].as_array().unwrap();
    let calves = groups.iter().find(|g| g["group"] == "calves").unwrap();
    assert!(calves["done_percent"].as_i64() > calves["now_percent"].as_i64());
    let muscles = each(&week["muscles"], "id");
    assert!(muscles.contains(&"soleus"), "{week}");
    let shins = draft["muscle_groups"].as_array().unwrap().iter();
    let shins = shins.clone().find(|g| g["id"] == "my_shins").unwrap();
    assert_eq!(shins["target_sets"], json!([8, 8]));

    let then = tool(&mcp, "get_muscles", json!({ "weeks_ago": 2 }))
        .await
        .unwrap();
    assert!(then["week"]
        .as_str()
        .unwrap()
        .starts_with("the seven days to"));
}

/// When nothing has every word, the nearest are given and said to be so; a
/// small muscle asked for ranks them and is on each line.
#[tokio::test]
async fn the_nearest_are_given() {
    let mcp = small().await;
    let query = json!({ "query": "viking shoulder machine" });
    let found = tool(&mcp, "list_exercises", query).await.unwrap();
    assert_eq!(found["exercises"][0]["key"], "viking_press");
    assert!(found["near"].is_null(), "{found}");
    let query = json!({ "query": "viking flurbo press" });
    let found = tool(&mcp, "list_exercises", query).await.unwrap();
    assert_eq!(found["exercises"][0]["key"], "viking_press");
    assert!(found["near"].is_string(), "{found}");
    let short = json!({ "muscle": "biceps_femoris_short" });
    let found = tool(&mcp, "list_exercises", short).await.unwrap();
    assert_eq!(found["exercises"][0]["trains"]["biceps_femoris_short"], 1.0);
}
