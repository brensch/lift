//! An account that counts by small muscles: exercises and muscle groups
//! changed on their own, the week and the recovery read from them, and the
//! app and an assistant making the same change the same way.

use super::*;
use schlift_core::events::{ChangeOp, ChangeProposed};
use schlift_core::program::{edit, small_muscles, Program, ProgramRef};
use serde_json::json;

/// An onboarded account that counts by small muscles: because it says so,
/// or, in the build that is switched, with nothing saying so yet.
fn small(unit: WeightUnit) -> App {
    let mut old = App::of(false);
    onboard(&mut old, unit);
    let log = std::mem::take(&mut old.log);
    old.account = Account::default();
    drop(old);
    let mut app = App::new();
    app.log = log;
    app.written_before = app.log.len();
    if !small_muscles() {
        app.log.push(Event {
            seq: 0,
            id: Uuid::new_v4().to_string(),
            at_ms: app.now_ms,
            fact: Fact::MuscleGroupsOrdered(MuscleGroupsOrdered::default()),
        });
    }
    app.account = Account::fold(&app.log);
    assert!(app.account.program.small());
    assert_eq!(app.account.edited_small, !small_muscles());
    app
}

fn edits(edits: &serde_json::Value) -> Vec<String> {
    let each = edits.as_array().unwrap().iter();
    each.map(ToString::to_string).collect()
}

fn sent(app: &mut App, list: &serde_json::Value, check: bool) -> EditProgramResponse {
    app.call()
        .edit_program(EditProgramRequest {
            edits_json: edits(list),
            check,
        })
        .unwrap()
}

/// Edits made at once, as the app makes them.
fn made(app: &mut App, list: serde_json::Value) -> EditProgramResponse {
    let out = sent(app, &list, false);
    assert!(out.saved, "{list}: {:?}", out.problems);
    out
}

/// The first thing wrong with edits, as `code: path: message`.
fn wrong(app: &mut App, list: serde_json::Value) -> String {
    let logged = app.log.len();
    let out = sent(app, &list, false);
    assert!(!out.saved);
    assert_eq!(app.log.len(), logged, "nothing recorded");
    let p = out.problems.iter().find(|p| p.error).expect("an error");
    format!("{}: {}: {}", p.code, p.path, p.message)
}

fn propose(app: &mut App, list: &serde_json::Value) -> String {
    let edits = list.as_array().unwrap().clone();
    let (now, groups) = (&app.account.program, &app.account.muscle_groups);
    let (doc, _) = edit::apply_all(now, groups, &edits).unwrap();
    let op = ChangeOp::SetProgram {
        program: ProgramRef::new(Program::parse(&doc.to_string()).unwrap()),
        edits,
        note: String::new(),
    };
    app.call()
        .propose_change(
            ChangeProposed {
                ops: vec![op],
                from: "person:me".into(),
                from_name: "me".into(),
                via: "Claude".into(),
                ..Default::default()
            },
            "",
        )
        .unwrap()
}

fn accept(app: &mut App, id: &str) -> String {
    app.call()
        .answer_change(AnswerChangeRequest {
            change_id: id.into(),
            accept: true,
            ..Default::default()
        })
        .unwrap()
        .problem
}

fn anvil() -> serde_json::Value {
    json!([{ "set": "exercises[anvil_squat]", "value": {
        "name": "Anvil Squat", "equipment": "barbell",
        "trains": { "quads": 1, "gluteus_maximus": 0.5 } } }])
}

/// The programme holds nothing of the built-in exercises, and every one is
/// there to use.
#[test]
fn built_in_exercises_are_not_in_the_programme() {
    let app = small(WeightUnit::Lb);
    assert_eq!(app.account.program.exercises.len(), 0);
    let all = app.view().list_exercises().exercises;
    assert_eq!(
        all.len(),
        schlift_core::program::catalogue::exercises().len()
    );
    let squat = all.iter().find(|e| e.key == "squat").unwrap();
    assert!(squat.builtin && !squat.trains.is_empty() && !squat.weights.is_empty());
    let light = app
        .view()
        .list_exercises_as(ListExercisesRequest { light: true })
        .unwrap();
    assert!(light
        .exercises
        .iter()
        .all(|e| e.description.is_empty() && e.form.is_empty()));
}

/// One of the person's own by a group's name: stored as muscles, one small
/// fact, and it can go in a workout and leave again.
#[test]
fn an_exercise_of_their_own_by_a_groups_name() {
    let mut app = small(WeightUnit::Lb);
    let logged = app.log.len();
    let out = made(&mut app, anvil());
    assert_eq!(app.log.len(), logged + 1);
    assert_eq!(app.log.last().unwrap().fact.name(), "ExerciseEdited");
    let made_of = &out.exercises[0];
    assert!(made_of.before.is_none());
    assert!(!made_of.similar.is_empty(), "squats are like it");
    let after = made_of.after.as_ref().unwrap();
    let ids: Vec<&str> = after.trains.iter().map(|w| w.muscle.as_str()).collect();
    assert!(ids.contains(&"vastus_lateralis") && ids.contains(&"rectus_femoris"));
    assert!(!ids.contains(&"quads"), "only muscles are stored");
    let of = |g: &str| after.weights.iter().find(|w| w.muscle == g).map(|w| w.sets);
    assert_eq!((of("quads"), of("glutes")), (Some(1.0), Some(0.5)));

    made(
        &mut app,
        json!([{ "set": "workouts[z]", "value": { "name": "Z", "exercises": ["anvil_squat"] } }]),
    );
    assert!(wrong(&mut app, json!([{ "remove": "exercises[anvil_squat]" }])).contains("anvil"));
    made(
        &mut app,
        json!([{ "remove": "workouts[z]" }, { "remove": "exercises[anvil_squat]" }]),
    );
    assert!(app.account.program.exercise("anvil_squat").is_none());
}

/// What the app's words can say of each thing wrong with an exercise.
#[test]
fn what_is_wrong_with_an_exercise_is_said() {
    let mut app = small(WeightUnit::Lb);
    let set = |value: serde_json::Value| json!([{ "set": "exercises[new_one]", "value": value }]);
    let taken = wrong(
        &mut app,
        set(json!({ "name": "bench press", "equipment": "barbell", "trains": { "chest": 1 } })),
    );
    assert!(
        taken.starts_with("name_taken: exercises[new_one].name"),
        "{taken}"
    );
    assert!(taken.contains("exercises[bench_press]"), "{taken}");
    let none = wrong(
        &mut app,
        set(json!({ "name": "New One", "equipment": "barbell", "trains": {} })),
    );
    assert!(none.starts_with("no_muscles: "), "{none}");
    let little = wrong(
        &mut app,
        set(json!({ "name": "New One", "equipment": "barbell", "trains": { "soleus": 0.25 } })),
    );
    assert!(little.starts_with("no_muscles: "), "{little}");
    let unknown = wrong(
        &mut app,
        set(json!({ "name": "New One", "equipment": "barbell", "trains": { "wings": 1 } })),
    );
    assert!(
        unknown.contains("\"wings\"") && unknown.contains("get_muscles"),
        "{unknown}"
    );
    let theirs = wrong(
        &mut app,
        json!([{ "set": "exercises[squat]", "value": { "name": "Mine", "equipment": "barbell", "trains": { "quads": 1 } } }]),
    );
    assert!(theirs.contains("the app has \"squat\" already"), "{theirs}");
    let gone = wrong(&mut app, json!([{ "remove": "exercises[squat]" }]));
    assert!(gone.contains("can't be removed"), "{gone}");
    let muscles = wrong(
        &mut app,
        json!([{ "set": "muscles[grip]", "value": { "name": "Grip" } }]),
    );
    assert!(muscles.contains("muscle_groups[id]"), "{muscles}");
}

/// A built-in exercise changed field by field, and put back.
#[test]
fn a_built_in_exercise_changed_and_put_back() {
    let mut app = small(WeightUnit::Lb);
    import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - DAY);
    let out = made(
        &mut app,
        json!([{ "set": "exercises[squat].trains.gluteus_maximus", "value": 1 },
               { "set": "exercises[squat].settings.reps", "value": 3 }]),
    );
    assert!(out.exercises[0].changes_past, "it has been done");
    let got = app
        .view()
        .get_exercise(GetExerciseRequest {
            key: "squat".into(),
        })
        .unwrap();
    let info = got.exercise.unwrap();
    assert_eq!(info.changed, ["settings", "trains"]);
    assert!(got.app.is_some(), "the app's is there to compare");
    // Two fields, two facts of their own: another's change to the name
    // doesn't take these away.
    made(
        &mut app,
        json!([{ "set": "exercises[squat].name", "value": "Back Squat" }]),
    );
    let squat = app.account.program.exercise("squat").unwrap();
    assert_eq!(
        (squat.name.as_str(), squat.trains["gluteus_maximus"]),
        ("Back Squat", 1.0)
    );
    made(&mut app, json!([{ "unset": "exercises[squat].trains" }]));
    made(&mut app, json!([{ "unset": "exercises[squat]" }]));
    assert_eq!(app.account.program.exercises.len(), 0);
}

/// The groups are the person's: made, recomposed, hidden, put back; and no
/// exercise and no programme changes with them.
#[test]
fn muscle_groups_are_only_a_view() {
    let mut app = small(WeightUnit::Lb);
    let program = app.account.program.clone();
    let programs = app.account.programs.len();
    let logged = app.log.len();
    let out = made(
        &mut app,
        json!([
            { "set": "muscle_groups[my_push]", "value": { "name": "Push", "muscles": ["chest", "triceps", "front_delts"] } },
            { "set": "muscle_groups[my_push].target", "value": { "low": 12, "high": 20 } },
            { "set": "muscle_groups[back].muscles[subscapularis]", "value": "subscapularis" },
            { "remove": "muscle_groups[back].muscles[teres_major]" },
            { "set": "muscle_groups[forearms].on_home", "value": true },
            { "move": "muscle_groups[my_push]", "before": "muscle_groups[chest]" },
        ]),
    );
    assert_eq!(out.groups[0].id, "my_push");
    assert_eq!(
        (out.groups[0].target_low, out.groups[0].own_target),
        (12, true)
    );
    let names: Vec<&str> = app.log[logged..].iter().map(|e| e.fact.name()).collect();
    assert_eq!(
        names,
        [
            "MuscleGroupEdited",
            "MuscleGroupEdited",
            "MuscleGroupEdited",
            "MuscleGroupsOrdered"
        ]
    );
    assert_eq!(app.account.program, program);
    assert_eq!(
        app.account.programs.len(),
        programs,
        "no new version of the programme"
    );
    let back = app.account.muscle_groups.get("back").unwrap();
    assert!(back.holds("subscapularis") && !back.holds("teres_major"));

    let standard = wrong(&mut app, json!([{ "remove": "muscle_groups[back]" }]));
    assert!(standard.contains("on_home"), "{standard}");
    let id = wrong(
        &mut app,
        json!([{ "set": "muscle_groups[push]", "value": { "name": "P", "muscles": ["chest"] } }]),
    );
    assert!(id.contains("my_"), "{id}");
    let empty = wrong(
        &mut app,
        json!([{ "set": "muscle_groups[my_push].muscles", "value": [] }]),
    );
    assert!(empty.starts_with("group_empty"), "{empty}");
    let same = wrong(
        &mut app,
        json!([{ "set": "muscle_groups[my_push].name", "value": "back" }]),
    );
    assert!(same.starts_with("name_taken"), "{same}");

    made(&mut app, json!([{ "unset": "muscle_groups[back]" }]));
    made(&mut app, json!([{ "unset": "muscle_groups" }]));
    assert_eq!(
        &app.account.muscle_groups,
        schlift_core::muscles::standard_groups()
    );
}

/// Checked, nothing is recorded and the answer is the same.
#[test]
fn a_check_records_nothing() {
    let mut app = small(WeightUnit::Lb);
    let (logged, before) = (app.log.len(), app.account.clone());
    let checked = sent(&mut app, &anvil(), true);
    assert!(!checked.saved && checked.problems.is_empty());
    assert_eq!((app.log.len(), &app.account), (logged, &before));
    let made = made(&mut app, anvil());
    assert_eq!(made.exercises, checked.exercises);
}

/// An assistant's change, accepted, leaves the account as the app's own
/// edits do.
#[test]
fn an_assistants_change_is_the_apps_edit() {
    let list = json!([
        anvil()[0],
        { "set": "exercises[squat].trains.gluteus_maximus", "value": 1 },
        { "set": "muscle_groups[my_legs]", "value": { "name": "Legs", "muscles": ["quads", "hamstrings"] } },
        { "set": "workouts[z]", "value": { "name": "Z", "exercises": ["anvil_squat"] } },
    ]);
    let mut asked = small(WeightUnit::Lb);
    let mut direct = App {
        switched: builds::this(),
        written_before: 0,
        account: asked.account.clone(),
        now_ms: asked.now_ms,
        log: asked.log.clone(),
    };
    let id = propose(&mut asked, &list);
    assert!(asked.account.program.exercise("anvil_squat").is_none());
    let change = asked.view().changes().remove(0);
    let kinds: Vec<&str> = change.steps.iter().map(|s| s.kind.as_str()).collect();
    assert_eq!(
        kinds,
        ["set_program", "exercise", "exercise", "muscle_groups"]
    );
    let mut steps = change.steps.iter();
    let new = steps.find(|s| s.exercise == "anvil_squat").unwrap();
    assert!(
        new.lines[0].starts_with("Anvil Squat: new exercise. Main:"),
        "{:?}",
        new.lines
    );
    assert!(new.exercise_effect.as_ref().unwrap().before.is_none());
    assert_eq!(accept(&mut asked, &id), "");

    made(&mut direct, list);
    assert_eq!(asked.account.program, direct.account.program);
    assert_eq!(asked.account.muscle_groups, direct.account.muscle_groups);
}

/// Two changes to different fields of one exercise and one group, the later
/// made while the first waited: both are there once it is accepted.
#[test]
fn a_change_waiting_keeps_what_came_after_it() {
    let mut app = small(WeightUnit::Lb);
    let id = propose(
        &mut app,
        &json!([
            { "set": "exercises[squat].name", "value": "Back Squat" },
            { "set": "muscle_groups[back].name", "value": "My back" },
        ]),
    );
    made(
        &mut app,
        json!([
            { "set": "exercises[squat].trains.gluteus_maximus", "value": 1 },
            { "remove": "muscle_groups[back].muscles[teres_major]" },
        ]),
    );
    assert_eq!(accept(&mut app, &id), "");
    let squat = app.account.program.exercise("squat").unwrap();
    assert_eq!(
        (squat.name.as_str(), squat.trains["gluteus_maximus"]),
        ("Back Squat", 1.0)
    );
    let back = app.account.muscle_groups.get("back").unwrap();
    assert!(back.name == "My back" && !back.holds("teres_major"));
}

/// A change that can't be made any more, or that makes a second exercise of
/// one name, says so in codes the app has words for.
#[test]
fn what_stops_a_change_is_said_in_codes() {
    let mut app = small(WeightUnit::Lb);
    made(&mut app, anvil());
    let key = "anvil_squat".to_string();
    let got = app.view().get_exercise(GetExerciseRequest { key }).unwrap();
    assert!(got.exercise.unwrap().removable);
    propose(
        &mut app,
        &json!([{ "set": "exercises[anvil_squat].name", "value": "Forge" }]),
    );
    made(&mut app, json!([{ "remove": "exercises[anvil_squat]" }]));
    let gone = app.view().get_changes().changes.remove(0);
    assert_eq!(gone.problem_code, "gone");

    let mut app = small(WeightUnit::Lb);
    let forge = |key: &str| {
        json!([{ "set": format!("exercises[{key}]"), "value": {
            "name": "Forge Squat", "equipment": "barbell", "trains": { "quads": 1 } } }])
    };
    propose(&mut app, &forge("their_forge"));
    made(&mut app, forge("forge_squat"));
    let twice = app.view().get_changes().changes.remove(0);
    let step = &twice.steps[0];
    assert_eq!(
        (step.caution.as_str(), step.other.as_str()),
        ("name_taken", "forge_squat")
    );
    assert_eq!(twice.problem, "");
}

/// The picker's tabs: exercises of one part of the body.
#[test]
fn exercises_are_found_by_region() {
    let app = small(WeightUnit::Lb);
    let found = app
        .view()
        .search_exercises(SearchExercisesRequest {
            query: "press".into(),
            region: "chest".into(),
            equipment: vec![EquipmentKind::Dumbbell as i32],
            ..Default::default()
        })
        .unwrap()
        .keys;
    assert!(found.contains(&"dumbbell_bench_press".to_string()));
    assert!(!found.contains(&"dumbbell_shoulder_press".to_string()));
    assert!(app.view().list_exercises().small_muscles);
}

/// The week by muscle, and a group's as its muscles' average by size.
#[test]
fn the_week_is_counted_by_muscle() {
    let mut app = small(WeightUnit::Lb);
    import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5, 5, 5], NOW - DAY);
    let got = app
        .view()
        .get_muscle_group(GetMuscleGroupRequest { id: "quads".into() })
        .unwrap();
    let lateralis = got
        .muscles
        .iter()
        .find(|m| m.id == "vastus_lateralis")
        .unwrap();
    assert_eq!(lateralis.sets, 5.0);
    assert!((lateralis.completion - 0.5).abs() < 1e-6, "5 of 10");
    let all = app
        .view()
        .list_muscles(ListMusclesRequest {})
        .unwrap()
        .muscles;
    let size = |id: &str| all.iter().find(|m| m.id == id).unwrap().size as f32;
    let (done, whole) = got.muscles.iter().fold((0.0, 0.0), |(done, whole), m| {
        (done + size(&m.id) * m.completion, whole + size(&m.id))
    });
    let standing = got.standing.unwrap();
    assert!((standing.completion - done / whole).abs() < 1e-5);
    assert_eq!(got.from[0].exercise, "squat");
    assert_eq!(got.from[0].sets_done, 5);

    let home = home(&mut app);
    let shown = home.groups.iter().find(|g| g.id == "quads").unwrap();
    assert_eq!(shown.completion, standing.completion);
    let on_figure = home
        .muscles
        .iter()
        .find(|m| m.id == "vastus_lateralis")
        .unwrap();
    assert!(
        (on_figure.level - 0.25).abs() < 1e-6,
        "5 of the top, 20: {on_figure:?}"
    );
    assert!(on_figure.hours_left > 0 && on_figure.recovery_left > 0.0);
    // One muscle with under two sets' worth isn't held to recover.
    let mut light = small(WeightUnit::Lb);
    import_session(&mut light, "squat", 200.0, 5, &[5], NOW - DAY);
    let home = light.view().home();
    assert!(home.muscles.iter().all(|m| m.hours_left == 0));
}

/// A muscle's own hours of recovery, and the app's.
#[test]
fn recovery_is_a_muscles_own() {
    let mut app = small(WeightUnit::Lb);
    made(
        &mut app,
        json!([{ "set": "recovery.hours.soleus", "value": 12 }]),
    );
    let of = |app: &App| {
        let all = app
            .view()
            .list_muscles(ListMusclesRequest {})
            .unwrap()
            .muscles;
        let soleus = all.into_iter().find(|m| m.id == "soleus").unwrap();
        (soleus.recovery_hours, soleus.own_recovery)
    };
    assert_eq!(of(&app), (12, true));
    made(&mut app, json!([{ "unset": "recovery.hours.soleus" }]));
    assert!(!of(&app).1);
}

/// An account that doesn't count by small muscles yet is offered only the
/// exercises every app has, and none of the edits.
#[test]
fn an_account_from_before_is_as_it_was() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    if app.account.program.small() {
        return; // Every account is one, once they all are.
    }
    let known: Vec<String> = app
        .account
        .program
        .exercises
        .iter()
        .map(|e| e.key.clone())
        .collect();
    let listed = app.view().list_exercises().exercises;
    assert_eq!(
        listed.iter().map(|e| e.key.clone()).collect::<Vec<_>>(),
        known
    );
    let answer = app.call().edit_program(EditProgramRequest {
        edits_json: edits(&anvil()),
        check: false,
    });
    assert!(answer.is_err());
    let search = app
        .view()
        .search_exercises(SearchExercisesRequest::default())
        .unwrap();
    assert!(search.keys.iter().all(|k| known.contains(k)));
}

/// The app's hand editors read the whole programme, change what they like of
/// it and send it back: only what they changed is recorded.
#[test]
fn a_whole_document_sent_back_records_what_changed() {
    let mut app = small(WeightUnit::Lb);
    made(&mut app, anvil());
    made(
        &mut app,
        json!([{ "set": "exercises[bench_press].name", "value": "Bench" }]),
    );
    let sent_back = |app: &mut App, change: &dyn Fn(&mut serde_json::Value)| -> Vec<String> {
        let mut doc: serde_json::Value =
            serde_json::from_str(&app.view().get_program().program_json).unwrap();
        change(&mut doc);
        let logged = app.log.len();
        let set = app
            .call()
            .set_program(SetProgramRequest {
                program_json: doc.to_string(),
                ..Default::default()
            })
            .unwrap();
        assert!(!set.problems.iter().any(|p| p.error), "{:?}", set.problems);
        let since = app.log[logged..].iter();
        since.map(|e| e.fact.name().to_string()).collect()
    };
    assert_eq!(sent_back(&mut app, &|_| ()), [] as [&str; 0]);
    // The editors see how each is done; to read, it is what it holds itself.
    let editors = app.view().get_program().program_json;
    let editors: serde_json::Value = serde_json::from_str(&editors).unwrap();
    let all = editors["exercises"].as_array().unwrap();
    let of = |key: &str| all.iter().find(|e| e["key"] == key).unwrap();
    assert_eq!(of("bulgarian_split_squat")["per_side"], true);
    assert!(all.iter().all(|e| e["settings"] != json!({})));
    let req = GetProgramVersionRequest::default();
    let read = app.view().get_program_version(req).unwrap().program_json;
    let read: serde_json::Value = serde_json::from_str(&read).unwrap();
    assert_eq!(read["exercises"].as_array().unwrap().len(), 2);
    let squat = sent_back(&mut app, &|doc| {
        let all = doc["exercises"].as_array_mut().unwrap();
        let squat = all.iter_mut().find(|e| e["key"] == "squat").unwrap();
        squat["settings"]["reps"] = json!(3);
    });
    // How a lift is done is the programme's too: a version to go back to.
    assert_eq!(squat, ["ExerciseEdited", "ProgramSet"]);
    let renamed = sent_back(&mut app, &|doc| {
        let all = doc["exercises"].as_array_mut().unwrap();
        let squat = all.iter_mut().find(|e| e["key"] == "squat").unwrap();
        squat["name"] = json!("Back Squat");
    });
    assert_eq!(renamed, ["ExerciseEdited"]);
    let rest = sent_back(&mut app, &|doc| {
        doc["defaults"]["rest_seconds"] = json!(100)
    });
    assert_eq!(rest, ["ProgramSet"]);
    let keys: Vec<&str> = app
        .account
        .program
        .exercises
        .iter()
        .map(|e| e.key.as_str())
        .collect();
    assert_eq!(keys, ["anvil_squat", "bench_press", "squat"]);
}

/// One of the person's own called what one of the app's is: theirs is the
/// one offered, and says which of the app's it is beside.
#[test]
fn their_own_of_the_same_name_is_the_one_offered() {
    let mut app = small(WeightUnit::Lb);
    let event = Event {
        seq: 0,
        id: Uuid::new_v4().to_string(),
        at_ms: app.now_ms,
        fact: Fact::ExerciseEdited(ExerciseEdited {
            exercise: "my_chin_negative".into(),
            create: true,
            changes_json: json!({
                "name": "Chin-Up Negative", "short_name": "Chin neg",
                "equipment": "bodyweight", "trains": { "latissimus_dorsi": 1 }
            })
            .to_string(),
            ..Default::default()
        }),
    };
    app.account.apply(&event).unwrap();
    app.log.push(event);
    let program = &app.account.program;
    let mine = program.exercise("my_chin_negative").unwrap();
    let theirs = schlift_core::api::twin(program, mine).expect("the app has one");
    assert_eq!(theirs, "chin_up_negative");
    let offered = program.all_exercises();
    let called = offered.iter().filter(|e| e.name == mine.name);
    assert_eq!(called.count(), 1);
    assert!(offered.iter().any(|e| e.key == "my_chin_negative"));
}

/// A target that moves changes what Home shows, and is said so; one number
/// is said once.
#[test]
fn a_target_is_a_change() {
    let mut app = small(WeightUnit::Lb);
    let edits = json!([{ "set": "muscle_groups[calves].target", "value": 8 }]);
    let id = propose(&mut app, &edits);
    let all = app.view().changes();
    let change = all.iter().find(|c| c.id == id).unwrap();
    assert!(!change.nothing_new);
    let lines: Vec<String> = change
        .steps
        .iter()
        .flat_map(schlift_core::api::does)
        .collect();
    assert_eq!(
        lines,
        ["Calves: muscle group changed. 8 sets a week for each muscle"]
    );
}

/// Folding theirs into the app's, whatever its key: every workout done, and
/// every workout they have, is of the app's from then on.
#[test]
fn their_own_is_folded_into_the_apps() {
    for key in ["my_chin_negative", "chin_up_negative"] {
        let mut app = small(WeightUnit::Lb);
        let event = Event {
            seq: 0,
            id: Uuid::new_v4().to_string(),
            at_ms: app.now_ms,
            fact: Fact::ExerciseEdited(ExerciseEdited {
                exercise: key.into(),
                create: true,
                changes_json: json!({
                    "name": "Chin-Up Negative", "short_name": "Chin neg",
                    "equipment": "bodyweight", "trains": { "latissimus_dorsi": 0.25 }
                })
                .to_string(),
                ..Default::default()
            }),
        };
        app.account.apply(&event).unwrap();
        app.log.push(event);
        import_session(&mut app, key, 0.0, 5, &[5, 5], NOW - DAY);
        made(
            &mut app,
            json!([{ "set": "workouts[pull]", "value": { "name": "Pull", "exercises": [key, "squat"] } }]),
        );
        let mine = app.account.program.exercise(key).unwrap();
        assert!(!mine.builtin && mine.trains["latissimus_dorsi"] == 0.25);
        let twin = schlift_core::api::twin(&app.account.program, mine);
        assert_eq!(twin, Some("chin_up_negative"));
        let sorted = app
            .call()
            .sort_exercise(SortExerciseRequest {
                exercise: key.into(),
                into: "chin_up_negative".into(),
            })
            .unwrap();
        assert_eq!(sorted.workouts, 1);
        let program = &app.account.program;
        assert!(program.exercises.iter().all(|e| e.builtin), "{key}");
        let apps = program.exercise("chin_up_negative").unwrap();
        assert!(apps.builtin && apps.trains["latissimus_dorsi"] == 1.0);
        let pull = program.workout("pull").unwrap();
        assert_eq!(pull.exercises, ["chin_up_negative", "squat"]);
        let done = app.account.workouts.iter().flat_map(|w| &w.proposed_sets);
        assert!(done.clone().count() > 0);
        assert!(done.clone().all(|s| s.exercise == "chin_up_negative"));
    }
}

/// A built-in exercise left without a setting the app gives it is done by
/// the programme's own, not put back to the app's.
#[test]
fn a_setting_taken_off_one_of_the_apps_stays_off() {
    let mut app = small(WeightUnit::Lb);
    let mut p = (*app.account.program).clone();
    p.change_exercise("squat", |e| {
        e.settings.rest_seconds = None;
        e.settings.reps = Some(schlift_core::program::Reps::One(4));
    });
    let set = app
        .call()
        .set_program(SetProgramRequest {
            program_json: p.to_json(),
            ..Default::default()
        })
        .unwrap();
    assert!(!set.problems.iter().any(|p| p.error), "{:?}", set.problems);
    let squat = app.account.program.exercise("squat").unwrap();
    assert_eq!(squat.settings.rest_seconds, None);
    assert_eq!(squat.settings.warmups, Some(true), "the app's");
}

/// A programme that brings a way of laying sets out and puts a lift on it
/// does both, whichever is recorded first.
#[test]
fn a_new_scheme_and_a_lift_on_it_arrive_together() {
    let mut app = small(WeightUnit::Lb);
    let mut p = (*app.account.program).clone();
    let steps = json!({ "steps": [{ "role": "working", "count": 2, "fraction": 1.0 }] });
    let twos = serde_json::from_value(steps).unwrap();
    p.schemes.insert("twos".into(), twos);
    p.change_exercise("squat", |e| e.settings.scheme = Some("twos".into()));
    let set = app
        .call()
        .set_program(SetProgramRequest {
            program_json: p.to_json(),
            ..Default::default()
        })
        .unwrap();
    assert!(!set.problems.iter().any(|p| p.error), "{:?}", set.problems);
    let squat = app.account.program.exercise("squat").unwrap();
    assert_eq!(squat.settings.scheme.as_deref(), Some("twos"));
    assert_eq!(plan(&app, "squat").scheme, "twos");
}

/// A weight set by hand is for a lift there is.
#[test]
fn a_weight_for_no_lift_is_refused() {
    let mut app = small(WeightUnit::Lb);
    let set = app.call().set_override(SetOverrideRequest {
        exercise: "no_such_lift".into(),
        weight: 100.0,
        reps: 5,
        sets: None,
    });
    assert!(set.is_err());
}

/// A variation never done ramps from what they lift on its base, where both
/// load alike.
#[test]
fn a_variation_starts_from_its_base() {
    let mut app = small(WeightUnit::Lb);
    let before = plan(&app, "pause_squat");
    import_session(&mut app, "squat", 300.0, 5, &[5, 5, 5], NOW - DAY);
    let paused = plan(&app, "pause_squat");
    assert!(before.calibration && paused.calibration, "still a ramp");
    assert_eq!(paused.weight, 180.0, "60% of 300");
    assert!(before.weight < paused.weight);
    // With a dumbbell in the hand it says nothing.
    let goblet = plan(&app, "dumbbell_squat");
    assert!(goblet.weight < 100.0, "{}", goblet.weight);
}

/// Changing what an exercise they've done works says the weeks before count
/// differently; one never done has none to.
#[test]
fn past_weeks_are_said_to_change() {
    for (lift, says) in [("squat", true), ("front_squat", false)] {
        let mut app = small(WeightUnit::Lb);
        import_session(&mut app, "squat", 300.0, 5, &[5, 5, 5], NOW - DAY);
        let path = format!("exercises[{lift}].trains.gluteus_maximus");
        let id = propose(&mut app, &json!([{ "set": path, "value": 0.25 }]));
        let changes = app.view().changes();
        let waiting = changes.iter().find(|c| c.id == id).unwrap();
        let said = format!("{:?}", waiting.steps);
        assert_eq!(said.contains("count differently"), says, "{said}");
    }
}

/// What people type finds what they mean, first or among the first three.
#[test]
fn everyday_words_find_the_everyday_lift() {
    let app = small(WeightUnit::Lb);
    let phrases = include_str!("../testdata/gym_phrases.txt").lines();
    let mut wrong = Vec::new();
    for line in phrases.filter(|line| !line.starts_with('#')) {
        let parts: Vec<&str> = line.split('|').map(str::trim).collect();
        let (query, within, key) = match parts[..] {
            [query, key] => (query, 1, key),
            [query, within, key] => (query, within.parse().unwrap(), key),
            _ => panic!("{line}"),
        };
        let keys = app
            .view()
            .search_exercises(SearchExercisesRequest {
                query: query.into(),
                ..Default::default()
            })
            .unwrap()
            .keys;
        if !keys.iter().take(within).any(|k| k == key) {
            wrong.push(format!(
                "{query}: {key}, not {:?}",
                &keys[..keys.len().min(5)]
            ));
        }
    }
    assert!(wrong.is_empty(), "{wrong:#?}");
}

/// A group says what it is short of, what would fill it most first, and what
/// that finds gives it; an exercise is said by the app's groups, whatever
/// the person made of theirs.
#[test]
fn a_group_is_filled_by_what_it_is_short_of() {
    let mut app = small(WeightUnit::Lb);
    made(
        &mut app,
        json!([
            { "set": "muscle_groups[my_push]", "value": { "name": "Push", "muscles": ["chest", "triceps"] } },
            { "set": "muscle_groups[chest].name", "value": "Pecs" },
        ]),
    );
    let group = app
        .view()
        .get_muscle_group(GetMuscleGroupRequest { id: "back".into() })
        .unwrap();
    let (short, target) = (group.short_of, group.group.unwrap().target_low as f32);
    assert_eq!(short[0].muscle, "latissimus_dorsi");
    assert!(short.iter().all(|w| w.sets == target));
    // The lats and all but the cuff done.
    let cuff = |w: &MuscleWeight| ["infraspinatus", "teres_minor"].contains(&w.muscle.as_str());
    let found = app
        .view()
        .search_exercises(SearchExercisesRequest {
            short_of: short.into_iter().filter(cuff).collect(),
            ..Default::default()
        })
        .unwrap();
    assert_eq!(found.keys[0], "cable_external_rotation");
    let deck = app
        .view()
        .get_exercise(GetExerciseRequest {
            key: "pec_deck".into(),
        })
        .unwrap();
    assert_eq!(deck.other_ways[0], "dumbbell_fly");
    let works: Vec<String> = deck
        .exercise
        .unwrap()
        .weights
        .into_iter()
        .map(|w| w.muscle)
        .collect();
    assert!(works.contains(&"chest".to_string()) && !works.contains(&"my_push".to_string()));
}

/// A kettlebell is shown and found as one, and goes up in a dumbbell's steps;
/// so is one of their own, and what is neither.
#[test]
fn a_kettlebell_is_shown_as_one_and_loads_as_a_dumbbell() {
    use schlift_core::pb::EquipmentKind;
    use schlift_core::program::EquipmentStyle;
    let mut app = small(WeightUnit::Lb);
    let kind = |app: &App, key: &str| {
        let list = app.view().list_exercises();
        let e = list.exercises.into_iter().find(|e| e.key == key);
        let e = e.expect("it is there");
        (e.equipment(), e.shown_as())
    };
    let dumbbell = EquipmentKind::Dumbbell;
    assert_eq!(
        kind(&app, "kettlebell_swing"),
        (dumbbell, EquipmentKind::Kettlebell)
    );
    assert_eq!(kind(&app, "dumbbell_row"), (dumbbell, dumbbell));
    let own = |key: &str, equipment: &str| {
        json!({ "set": format!("exercises[{key}]"), "value": {
            "name": key.replace('_', " "), "equipment": equipment, "trains": { "glutes": 1 } } })
    };
    made(
        &mut app,
        json!([own("odd_swing", "kettlebell"), own("stone_lift", "other")]),
    );
    assert_eq!(
        kind(&app, "odd_swing"),
        (dumbbell, EquipmentKind::Kettlebell)
    );
    assert_eq!(kind(&app, "stone_lift"), (dumbbell, EquipmentKind::Other));
    let loads = |app: &App, key: &str| app.account.program.exercise(key).unwrap().equipment;
    assert_eq!(loads(&app, "stone_lift"), EquipmentStyle::Dumbbell);

    let found = |app: &App, kind: EquipmentKind| {
        let asked = SearchExercisesRequest {
            equipment: vec![kind as i32],
            ..Default::default()
        };
        app.view().search_exercises(asked).unwrap().keys
    };
    let kettlebells = found(&app, EquipmentKind::Kettlebell);
    assert!(kettlebells.iter().any(|k| k == "odd_swing"));
    assert!(kettlebells.iter().any(|k| k == "kettlebell_swing"));
    assert_eq!(found(&app, EquipmentKind::Other), ["stone_lift"]);
    let dumbbells = found(&app, dumbbell);
    assert!(!dumbbells.iter().any(|k| kettlebells.contains(k)));

    let turned = |to: &str| json!({ "set": "exercises[stone_lift].equipment", "value": to });
    made(&mut app, json!([turned("barbell")]));
    let barbell = EquipmentKind::Barbell;
    assert_eq!(kind(&app, "stone_lift"), (barbell, barbell));
    made(&mut app, json!([turned("dumbbell")]));
    assert_eq!(kind(&app, "stone_lift"), (dumbbell, dumbbell));
}
