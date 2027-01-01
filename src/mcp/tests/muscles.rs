//! Small muscles, their groups, and exercises said by them, once they are
//! counted.

use super::*;

/// The server once accounts count by small muscles, and "u1"'s does.
async fn small() -> Mcp {
    let mut mcp = mcp().await;
    mcp.small_muscles = true;
    if crate::server::small_muscles() {
        return mcp;
    }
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

async fn program(mcp: &Mcp) -> schlift_core::program::ProgramRef {
    let read = mcp.db.read_account("u1", |a| a.program.clone());
    read.await.unwrap()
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
    // A group of their own is no muscle: what an exercise works is said by
    // the app's groups, in a list, whole and in what a change says.
    let found = tool(&mcp, "list_exercises", json!({ "query": "pec deck" }))
        .await
        .unwrap();
    let deck = &found["exercises"][0];
    assert_eq!(deck["key"], "pec_deck");
    assert_eq!(deck["groups"]["chest"], 1.0);
    assert!(deck["groups"].get("my_push").is_none(), "{deck}");
    let whole = tool(&mcp, "list_exercises", json!({ "keys": ["pec_deck"] }))
        .await
        .unwrap();
    let whole = &whole["exercises"][0];
    assert!(whole["groups"].get("my_push").is_none(), "{whole}");
    assert_eq!(whole["other_ways"][0], "dumbbell_fly");
    // It can still be asked by, and filled.
    let push = json!({ "muscle": "Push", "limit": 1 });
    let push = tool(&mcp, "list_exercises", push).await.unwrap();
    assert_eq!(push["shown"], 1);
    let missing = group["short_of"].as_array().unwrap();
    assert_eq!(missing[0]["id"], "triceps_long");
    let fills = tool(&mcp, "list_exercises", json!({ "short_of": "Push" }))
        .await
        .unwrap();
    assert!(fills["found"].as_i64().unwrap() > 0);
    let week = tool(&mcp, "get_muscles", json!({})).await.unwrap();
    assert!(week.to_string().len() < 2500, "{}", week.to_string().len());
    let all = tool(&mcp, "get_muscles", json!({ "all": true }))
        .await
        .unwrap();
    assert!(each(&all["muscles_in_no_group"], "id").contains(&"popliteus"));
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
            "Landmine Press: exercise changed. Upper chest from helps to main; front delts from main to helps; triceps long head from a bit to helps; core, side delts and side of the ribs (serratus) no longer counted",
        ),
        (
            json!([{ "set": "exercises[hanging_swing]", "value": {
                "name": "Hanging Swing", "equipment": "bodyweight",
                "trains": { "psoas_major": 1, "core": 0.5 } } }]),
            "Hanging Swing: new exercise. Main: psoas (hip flexor). Helps: core. 3 × 8–12. In no workout yet",
        ),
        (
            json!([{ "set": "workouts[pull]", "value": {
                "name": "Pull", "exercises": ["lat_pulldown", "barbell_curl"] } }]),
            "Pull: new workout, Lat Pulldown 3 × 8–12; Barbell Curl 3 × 8–12",
        ),
        (
            json!([{ "set": "muscle_groups[my_arms]", "value": {
                "name": "Arms", "muscles": ["biceps", "triceps"] } }]),
            "Arms: new muscle group. Biceps and triceps. 10–20 sets a week for each muscle; you aim for it",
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
            exercise("Thing", "sandbag", json!({ "chest": 1 })),
            "a loose plate is a dumbbell, a sandbag other",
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
            json!({ "set": "exercises[bench_press].trains[triceps_long]", "value": 0.5 }),
            "exercises[bench_press].trains.triceps_long",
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

/// What an assistant is told goes by its person's account, whatever the
/// server is set to: one not switched yet keeps the words of its programme.
#[tokio::test]
async fn an_assistant_is_told_as_the_account_counts() {
    let mut mcp = mcp().await;
    mcp.db.create_user_with_id("before", "Ada").await.unwrap();
    for server in [false, true] {
        mcp.small_muscles = server;
        assert!(!mcp.small_for("before").await, "{server}");
    }
    let mut told = small().await;
    told.small_muscles = false;
    assert!(told.small_for("u1").await);
    let token = grant(&told, "u1").await;
    let (_, _, hello) = send(
        &told,
        post_json("/api/mcp", Some(&token), rpc("initialize", json!({}))),
    )
    .await;
    let said = hello["result"]["instructions"].as_str().unwrap();
    assert_eq!(said, tools::instructions(told.set_options, true));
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
    assert!(does[0].as_str().unwrap().contains("from helps to a bit"));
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

/// An exercise of their own that the app has since too, folded into the
/// app's: its workouts go with it, and theirs is gone.
#[tokio::test]
async fn their_own_is_folded_into_the_apps_of_the_same_name() {
    use schlift_core::api::Call;
    use schlift_core::pb::{ImportFileRequest, PreviewImportRequest, SortExerciseRequest};
    // Made and sorted before the app had one, and before small muscles.
    let mut mcp = mcp().await;
    let csv = "Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE\n\
               2024-03-04 18:00:00,Pull,1h,Chin-Up Negative,1,0,5,0,0,,,\n\
               2024-03-06 18:00:00,Pull,1h,Chin-Up Negative,1,0,6,0,0,,,\n";
    let mut account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    let mut call = Call::new(&mut account, 1_800_000_000_000, "import".to_string());
    let preview = PreviewImportRequest {
        csv: csv.into(),
        ..Default::default()
    };
    let preview = call.view().preview_import(preview).unwrap();
    let draft = preview.exercises[0].draft.clone().unwrap();
    let mine = draft.key.clone();
    let name = preview.exercises[0].name.clone();
    call.import_file(ImportFileRequest {
        csv: csv.into(),
        exercises: [(name, mine.clone())].into_iter().collect(),
        new_exercises: vec![draft],
        ..Default::default()
    })
    .unwrap();
    call.sort_exercise(SortExerciseRequest {
        exercise: mine.clone(),
        into: String::new(),
    })
    .unwrap();
    let mut events = std::mem::take(&mut call.events);
    events.push(schlift_core::events::Event {
        seq: 0,
        id: "small".into(),
        at_ms: 1_800_000_000_001,
        fact: schlift_core::events::Fact::MuscleGroupsOrdered(Default::default()),
    });
    mcp.db.push_events("u1", events).await.unwrap();
    mcp.small_muscles = true;

    let query = json!({ "query": "chin-up negative" });
    let found = tool(&mcp, "list_exercises", query.clone()).await.unwrap();
    let theirs = &found["exercises"][0];
    assert_eq!(theirs["key"], mine);
    assert_eq!(theirs["the_app_has_it_too"], "chin_up_negative");
    let names = each(&found["exercises"], "name").into_iter();
    assert_eq!(names.filter(|n| *n == "Chin-Up Negative").count(), 1);

    let lost = json!({ "exercise": mine, "into": "chin_up_negativ" });
    let refused = tool(&mcp, "sort_lift", lost).await.unwrap_err();
    assert!(refused.contains("chin_up_negative"), "{refused}");
    // One of the app's is never folded away.
    let apps = json!({ "exercise": "squat", "into": "front_squat" });
    let refused = tool(&mcp, "sort_lift", apps).await.unwrap_err();
    assert!(refused.contains("not a lift waiting"), "{refused}");

    let into = json!({ "exercise": mine, "into": "chin_up_negative" });
    accepted(&mcp, "sort_lift", into).await;
    let account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    assert_eq!(
        account
            .program
            .exercises
            .iter()
            .filter(|e| !e.builtin)
            .count(),
        0
    );
    let done = |key: &str| {
        let sets = account.workouts.iter().flat_map(|w| &w.proposed_sets);
        sets.filter(|s| s.exercise == key).count()
    };
    // Made before the app had one, its key is the one the app's took since.
    let before = !crate::server::small_muscles();
    assert_eq!(mine == "chin_up_negative", before);
    assert_eq!(done("chin_up_negative"), 2);
    let found = tool(&mcp, "list_exercises", query).await.unwrap();
    let apps = &found["exercises"][0];
    assert_eq!(apps["key"], "chin_up_negative");
    assert!(apps["the_app_has_it_too"].is_null() && apps["they_have_their_own"].is_null());
}

/// Taking back what waits is one act for every kind of change, and leaves
/// nothing waiting; and nothing that changes nothing waits for a yes.
#[tokio::test]
async fn taking_back_leaves_nothing_waiting() {
    let mcp = small().await;
    let target = |n: i64| json!([{ "set": "muscle_groups[calves].target", "value": n }]);
    let sends = [
        ("set_program", json!({ "note": "x", "edits": [anvil()] })),
        ("set_program", json!({ "note": "x", "edits": target(8) })),
        (
            "set_weight",
            json!({ "lift": "squat", "weight_lb": 100, "reps": 5 }),
        ),
    ];
    let waiting = |changes: Vec<schlift_core::account::Change>| {
        changes.iter().filter(|c| c.answer.is_none()).count()
    };
    for (name, arguments) in sends {
        let sent = tool(&mcp, name, arguments).await.unwrap();
        let back = json!({ "note": "never mind", "replaces": change_id(&sent) });
        let back = tool(&mcp, "set_program", back).await.unwrap();
        assert_eq!(back["status"], "withdrawn", "{back}");
        assert_eq!(waiting(read_changes(&mcp, "u1").await), 0, "{name}");
    }
    // The same by starting again from what they have, and by undoing it.
    for undo in [true, false] {
        let was = program(&mcp).await;
        let edits = json!([{ "set": "exercises[squat].settings.sets", "value": 7 }]);
        let sent = json!({ "note": "x", "edits": edits });
        let sent = tool(&mcp, "set_program", sent).await.unwrap();
        let back = if undo {
            json!({ "note": "x", "edits": [{ "unset": "exercises[squat].settings.sets" }] })
        } else {
            json!({ "note": "x", "from_user": "me", "replaces": change_id(&sent) })
        };
        let back = tool(&mcp, "set_program", back).await.unwrap();
        assert_eq!(back["status"], "withdrawn", "{undo}: {back}");
        assert_eq!(waiting(read_changes(&mcp, "u1").await), 0);
        assert_eq!(program(&mcp).await, was);
    }
    let same = json!([{ "set": "muscle_groups[back].on_home", "value": true }]);
    let same = json!({ "note": "x", "edits": same });
    let refused = tool(&mcp, "set_program", same).await.unwrap_err();
    assert!(refused.contains("changes nothing"), "{refused}");
    assert_eq!(waiting(read_changes(&mcp, "u1").await), 0);
}

/// Words people use that no name has find what they mean; and when nothing
/// has every word, the rare one leads and the rest is left out.
#[tokio::test]
async fn rare_words_lead() {
    let mcp = small().await;
    let find = |query: &str| {
        let query = json!({ "query": query });
        let mcp = mcp.clone();
        async move { tool(&mcp, "list_exercises", query).await.unwrap() }
    };
    for (said, key) in [("tyre flip", "tire_flip"), ("tire flip", "tire_flip")] {
        assert_eq!(find(said).await["exercises"][0]["key"], key);
    }
    let trx = find("trx row").await;
    assert!(trx.to_string().contains("uspension"), "{trx}");
    assert!(!trx.to_string().to_lowercase().contains("trx"), "{trx}");
    let near = find("trx flurbo bulgarian split squat with band").await;
    assert!(near["near"].is_string(), "{near}");
    assert!(near["found"].as_i64().unwrap() <= 40, "{near}");
    let first = near["exercises"][0]["name"].as_str().unwrap();
    assert!(first.contains("Split Squat") || first.contains("Suspension"));
}

/// A carry of their own climbs in metres and then in weight, never lighter
/// for being longer.
#[tokio::test]
async fn a_carry_of_their_own_gets_heavier() {
    let mcp = small().await;
    for (measure, equipment, range) in [
        ("metres", "dumbbell", [20, 40]),
        ("seconds", "dumbbell", [20, 60]),
        ("seconds", "bodyweight", [20, 60]),
    ] {
        let edits = json!([
            { "set": "exercises[odd_carry]", "value": {
                "name": "Odd Carry", "equipment": equipment, "measure": measure,
                "trains": { "forearms": 1 } } },
            { "set": "workouts[carries]", "value": { "name": "Carries", "exercises": ["odd_carry"] } },
        ]);
        let run = json!({ "edits": edits, "sessions": 14, "template_id": "carries",
            "maxes": { "odd_carry": 80 } });
        let run = tool(&mcp, "simulate_program", run).await.unwrap();
        let mut last = (0.0, 0);
        for session in run["workouts"].as_array().unwrap().iter().skip(1) {
            let set = &session["lifts"][0]["done"];
            let now = (
                set["weight_lb"].as_f64().unwrap_or_default(),
                set["reps"].as_i64().unwrap(),
            );
            assert!(now.0 >= last.0, "{measure}: {last:?} then {now:?}");
            assert!(now.0 > last.0 || now.1 >= last.1, "{last:?} then {now:?}");
            assert!((range[0]..=range[1]).contains(&now.1), "{now:?}");
            last = now;
        }
        assert!(last.1 > 0);
    }
}

/// A change waiting isn't dropped by one that starts again: the draft says
/// what waits, and it goes only when named.
#[tokio::test]
async fn what_waits_goes_only_by_name() {
    let mcp = small().await;
    let edits = json!([{ "set": "exercises[bench_press].trains.triceps_long", "value": 0.5 }]);
    let first = json!({ "note": "x", "edits": edits });
    let first = tool(&mcp, "set_program", first).await.unwrap();
    let id = change_id(&first);

    let again = json!({ "from_user": "me", "sessions": 0, "edits": [
        { "set": "exercises[squat].settings.reps", "value": 6 } ] });
    let draft = tool(&mcp, "simulate_program", again).await.unwrap();
    assert_eq!(draft["waiting"]["id"], id, "{draft}");
    let sent = json!({ "note": "y", "draft": draft["draft"] });
    let refused = tool(&mcp, "set_program", sent.clone()).await.unwrap_err();
    assert!(refused.contains("still waiting"), "{refused}");
    let one = json!({ "change": id });
    let told = tool(&mcp, "get_profile", one.clone()).await.unwrap();
    assert_eq!(told["change"]["state"], "waiting");

    let mut named = sent;
    named["replaces"] = json!(id);
    tool(&mcp, "set_program", named).await.unwrap();
    let told = tool(&mcp, "get_profile", one).await.unwrap();
    assert_ne!(told["change"]["state"], "waiting", "{told}");
}

/// A set that counts for nothing says why, and a weight the app starts a
/// lift from isn't told of one never done.
#[tokio::test]
async fn what_doesnt_count_says_why() {
    let mcp = small().await;
    let mut account = mcp.db.read_account("u1", Clone::clone).await.unwrap();
    let at_ms = crate::time::now_ms() - 3_600_000;
    let mut call = schlift_core::api::Call::new(&mut account, at_ms, "ramp");
    let started = call
        .start_workout(schlift_core::pb::StartWorkoutRequest {
            exercises: vec!["squat".into()],
            started_at_ms: at_ms,
            ..Default::default()
        })
        .unwrap();
    let rung = &started.proposed_sets[0];
    assert!(rung.calibration, "never done: a ramp");
    let done = schlift_core::pb::CompleteSetRequest {
        workout_id: started.id.clone(),
        proposed_set_id: rung.id.clone(),
        actual_reps: rung.target_reps,
        actual_weight: rung.target_weight,
        completed_at_ms: at_ms + 60_000,
    };
    let done = schlift_core::pb::workout_mutation::Mutation::CompleteSet(done);
    call.append_workout_mutations(schlift_core::pb::AppendWorkoutMutationsRequest {
        mutations: vec![schlift_core::pb::WorkoutMutation {
            mutation: Some(done),
        }],
    })
    .unwrap();
    let events = std::mem::take(&mut call.events);
    mcp.db.push_events("u1", events).await.unwrap();
    let workout = newest_workout(&mcp).await.to_string();
    assert!(workout.contains("it finds what they can lift"), "{workout}");
    let profile = tool(&mcp, "get_profile", json!({})).await.unwrap();
    let weights = profile["starting_weights_lb"].as_object().unwrap();
    assert!(weights.keys().all(|lift| lift == "squat"), "{profile}");
    let program = tool(&mcp, "get_program", json!({})).await.unwrap();
    assert!(!program.to_string().contains("by its weights"));
}

/// What people call an exercise finds it for an assistant as for the app.
#[tokio::test]
async fn everyday_words_find_the_everyday_lift() {
    let mcp = small().await;
    let phrases = include_str!("../../../core/tests/testdata/gym_phrases.txt").lines();
    for line in phrases.filter(|line| !line.starts_with('#')) {
        let parts: Vec<&str> = line.split('|').map(str::trim).collect();
        let (query, key) = (parts[0], parts[parts.len() - 1]);
        let limit = if parts.len() == 3 { 3 } else { 1 };
        let asked = json!({ "query": query, "limit": limit });
        let found = tool(&mcp, "list_exercises", asked).await.unwrap();
        let keys = each(&found["exercises"], "key");
        assert!(keys.contains(&key), "{query}: {keys:?}");
    }
}
