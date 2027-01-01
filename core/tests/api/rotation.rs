//! The rotation and the library.

use super::*;

/// The workout of library entry `id`: the one of its name.
fn by_library(home: &GetHomeResponse, id: &str) -> WorkoutTemplate {
    let entry = schlift_core::template_library::library()
        .iter()
        .find(|e| e.id == id)
        .unwrap();
    home.templates
        .iter()
        .find(|t| t.name == entry.name)
        .cloned()
        .unwrap()
}

/// The workouts picked at onboarding are the rotation; a library
/// template added later and one the user makes are reserves unless
/// saved otherwise.
#[test]
fn onboarding_fills_the_rotation_and_later_ones_are_reserves() {
    let mut app = App::new();
    let onboarded = onboard(&mut app, WeightUnit::Lb);
    assert!(onboarded.templates.iter().all(|t| t.in_rotation));
    app.call()
        .add_library_templates(AddLibraryTemplatesRequest {
            library_ids: vec!["full_body".into()],
            ..Default::default()
        })
        .unwrap();
    let mine = app
        .call()
        .save_template(SaveTemplateRequest {
            template: Some(WorkoutTemplate {
                name: "Mine".into(),
                exercises: vec!["barbell_curl".to_string()],
                ..Default::default()
            }),
        })
        .unwrap()
        .template
        .unwrap();
    let after = home(&mut app);
    assert!(!by_library(&after, "full_body").in_rotation);
    assert!(!mine.in_rotation);
    assert!(by_library(&after, "stronglifts_a").in_rotation);
    assert!(after.rotation_check.is_some());
}

/// The rotation and the reserves, by name, in order.
fn sections(home: &GetHomeResponse) -> (Vec<String>, Vec<String>) {
    let names = |in_rotation: bool| {
        home.templates
            .iter()
            .filter(|t| t.in_rotation == in_rotation)
            .map(|t| t.name.clone())
            .collect()
    };
    (names(true), names(false))
}

fn apply_plan(app: &mut App, plan_id: &str) -> GetHomeResponse {
    app.call()
        .apply_library_plan(ApplyLibraryPlanRequest {
            plan_id: plan_id.into(),
        })
        .unwrap();
    app.view().home()
}

/// A plan's rules lay its numbers over each lift's own settings: what
/// it doesn't say (squat's warmups) the lift keeps.
#[test]
fn a_plan_keeps_what_its_rules_leave_out() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let squat = |app: &App| {
        app.account
            .program
            .exercise("squat")
            .unwrap()
            .settings
            .clone()
    };
    assert_eq!(squat(&app).warmups, Some(true));
    apply_plan(&mut app, "stronglifts");
    let after = squat(&app);
    assert_eq!((after.sets, after.warmups), (Some(5), Some(true)));
}

/// The library lists the ready-made plans built in.
#[test]
fn library_lists_the_plans() {
    let app = App::new();
    let listed = app.view().list_template_library().plans;
    assert_eq!(listed, schlift_core::template_library::plans());
    assert!(listed.iter().any(|p| p.id == "push_pull_legs"));
}

/// A ready-made plan becomes the rotation in its order: the entries
/// the user lacks are added, the old rotation moves to the reserves
/// (nothing is deleted), and the user's workout of an entry's name is
/// used, however changed, rather than a second one. The replay (App's drop) rebuilds it all.
#[test]
fn applying_a_plan_makes_it_the_main_plan() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    app.call()
        .add_library_templates(AddLibraryTemplatesRequest {
            library_ids: vec!["arms".into()],
            ..Default::default()
        })
        .unwrap();
    // Pull, its lifts changed: by its name it stands for the entry.
    app.call()
        .add_library_templates(AddLibraryTemplatesRequest {
            library_ids: vec!["pull".into()],
            ..Default::default()
        })
        .unwrap();
    let mut pull = by_library(&home(&mut app), "pull");
    pull.exercises.truncate(1);
    app.call()
        .save_template(SaveTemplateRequest {
            template: Some(pull.clone()),
        })
        .unwrap();
    let before = home(&mut app).templates.len();

    let home = apply_plan(&mut app, "push_pull_legs");
    assert_eq!(
        sections(&home),
        (
            vec!["Push".into(), "Pull".into(), "Legs".into()],
            vec![
                "StrongLifts A".into(),
                "StrongLifts B".into(),
                "Arms".into()
            ],
        ),
    );
    assert_eq!(home.templates.len(), before + 2, "push and legs added");
    assert_eq!(by_library(&home, "pull").exercises, pull.exercises);
    assert_eq!(home.current_plan_id, "push_pull_legs");
    for had in ["push", "pull", "legs", "arms"] {
        assert!(
            !home.addable_library_ids.iter().any(|id| id == had),
            "{had} is not offered again"
        );
    }
    assert!(!home.addable_library_ids.is_empty());
    let mine = home.templates.iter().find(|t| t.id == pull.id).unwrap();
    assert!(mine.in_rotation, "the user's own copy is used");

    // Back to StrongLifts: nothing added, the user's A and B go first
    // and PPL moves to the reserves ahead of Arms.
    let count = home.templates.len();
    let events = app.log.len();
    let home = apply_plan(&mut app, "stronglifts");
    assert_eq!(home.templates.len(), count);
    let edits = app.log[events..].iter();
    let edits = edits.filter(|e| matches!(e.fact, Fact::ProgramEdited(_)));
    assert_eq!(edits.count(), 1, "one program edit, and StrongLifts' rules");
    assert_eq!(home.current_plan_id, "stronglifts");
    assert_eq!(
        sections(&home),
        (
            vec!["StrongLifts A".into(), "StrongLifts B".into()],
            vec!["Push".into(), "Pull".into(), "Legs".into(), "Arms".into()],
        ),
    );
}

/// An unknown plan records nothing.
#[test]
fn applying_an_unknown_plan_fails() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let events = app.log.len();
    let err = app
        .call()
        .apply_library_plan(ApplyLibraryPlanRequest {
            plan_id: "nope".into(),
        })
        .unwrap_err();
    assert!(matches!(err, CoreError::NotFound(_)), "{err:?}");
    assert_eq!(app.log.len(), events);
}

/// Putting a copy in rotation (or out) is one program edit; saving it
/// unchanged again records nothing.
#[test]
fn rotation_is_saved_on_the_copy() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    app.call()
        .add_library_templates(AddLibraryTemplatesRequest {
            library_ids: vec!["full_body".into()],
            ..Default::default()
        })
        .unwrap();
    let mut shown = by_library(&home(&mut app), "full_body");
    assert!(!shown.in_rotation);
    shown.in_rotation = true;
    let events = app.log.len();
    let saved = app
        .call()
        .save_template(SaveTemplateRequest {
            template: Some(shown.clone()),
        })
        .unwrap()
        .template
        .unwrap();
    assert!(saved.in_rotation, "{saved:?}");
    assert_eq!(app.log.len(), events + 1);
    let after = by_library(&home(&mut app), "full_body");
    assert!(after.in_rotation);

    let events = app.log.len();
    app.call()
        .save_template(SaveTemplateRequest {
            template: Some(after),
        })
        .unwrap();
    assert_eq!(app.log.len(), events);
}

/// A library template can go straight into the rotation; without
/// saying so it is a reserve.
#[test]
fn a_library_template_can_be_added_into_the_rotation() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    app.call()
        .add_library_templates(AddLibraryTemplatesRequest {
            library_ids: vec!["full_body".into()],
            in_rotation: true,
        })
        .unwrap();
    app.call()
        .add_library_templates(AddLibraryTemplatesRequest {
            library_ids: vec!["arms".into()],
            ..Default::default()
        })
        .unwrap();
    let after = home(&mut app);
    let full_body = by_library(&after, "full_body");
    assert!(full_body.in_rotation);
    assert!(!by_library(&after, "arms").in_rotation);
}

/// A copy renamed is the user's own: the entry can be added again
/// beside it. One of the entry's name is the entry, never added twice.
#[test]
fn a_renamed_copy_is_the_users_own() {
    let mut app = App::new();
    let onboarded = onboard(&mut app, WeightUnit::Lb);
    let events = app.log.len();
    app.call()
        .add_library_templates(AddLibraryTemplatesRequest {
            library_ids: vec!["stronglifts_b".into()],
            in_rotation: true,
        })
        .unwrap();
    assert_eq!(app.log.len(), events, "it has StrongLifts B");
    let mut edited = by_library(&onboarded, "stronglifts_b");
    edited.name = "Legs, mine".into();
    app.call()
        .save_template(SaveTemplateRequest {
            template: Some(edited),
        })
        .unwrap();
    app.call()
        .add_library_templates(AddLibraryTemplatesRequest {
            library_ids: vec!["stronglifts_b".into()],
            in_rotation: true,
        })
        .unwrap();
    let after = app.view().home();
    assert_eq!(after.templates.len(), onboarded.templates.len() + 1);
    assert!(by_library(&after, "stronglifts_b").in_rotation);
}

/// Home's rotation check names what each reserve and each library
/// entry the user does not have would add: the muscles its lifts train
/// first that the rotation trains none of. One adding nothing, and an
/// entry the user has, are not listed.
#[test]
fn the_check_names_what_each_workout_would_add() {
    let mut app = App::new();
    let onboarded = onboard(&mut app, WeightUnit::Lb);
    let adds = |home: &GetHomeResponse, template_id: &str, library_id: &str| {
        home.rotation_check
            .as_ref()
            .unwrap()
            .additions
            .iter()
            .find(|a| a.template_id == template_id && a.library_id == library_id)
            .map(|a| a.muscle_keys.clone())
    };
    let calves = "calves".to_string();
    let core = "core".to_string();
    // StrongLifts A and B train neither calves nor core.
    assert_eq!(
        adds(&onboarded, "", "lower"),
        Some(vec![calves.clone(), core.clone()])
    );
    assert_eq!(adds(&onboarded, "", "core"), Some(vec![core.clone()]));
    assert_eq!(adds(&onboarded, "", "big_three"), None, "adds nothing");

    // Core into the rotation, Legs as a reserve.
    app.call()
        .add_library_templates(AddLibraryTemplatesRequest {
            library_ids: vec!["core".into()],
            in_rotation: true,
        })
        .unwrap();
    app.call()
        .add_library_templates(AddLibraryTemplatesRequest {
            library_ids: vec!["legs".into()],
            ..Default::default()
        })
        .unwrap();
    let after = home(&mut app);
    let legs = by_library(&after, "legs").id;
    assert_eq!(adds(&after, "", "lower"), Some(vec![calves.clone()]));
    assert_eq!(adds(&after, &legs, ""), Some(vec![calves]));
    assert_eq!(adds(&after, "", "core"), None, "the user has it");
    assert_eq!(adds(&after, "", "legs"), None, "the user has it");
    assert!(after
        .rotation_check
        .unwrap()
        .additions
        .iter()
        .all(|a| a.template_id != by_library(&onboarded, "stronglifts_a").id));
}

/// The Manage sheet's drag: one reorder that also splits the list into
/// the rotation and the reserves; without the split only the order
/// changes. Library templates moved keep following the library.
#[test]
fn a_reorder_can_move_templates_between_rotation_and_reserves() {
    let mut app = App::new();
    let onboarded = onboard(&mut app, WeightUnit::Lb);
    app.call()
        .add_library_templates(AddLibraryTemplatesRequest {
            library_ids: vec!["arms".into()],
            ..Default::default()
        })
        .unwrap();
    let a = by_library(&onboarded, "stronglifts_a").id;
    let b = by_library(&onboarded, "stronglifts_b").id;
    let arms = by_library(&home(&mut app), "arms").id;
    // Arms to the top of the rotation, B down to the reserves.
    app.call()
        .reorder_templates(ReorderTemplatesRequest {
            template_ids: vec![arms.clone(), a.clone(), b.clone()],
            rotation_count: Some(2),
        })
        .unwrap();
    let after = home(&mut app);
    let order: Vec<(&str, bool)> = after
        .templates
        .iter()
        .map(|t| (t.id.as_str(), t.in_rotation))
        .collect();
    assert_eq!(
        order,
        vec![
            (arms.as_str(), true),
            (a.as_str(), true),
            (b.as_str(), false)
        ]
    );

    // Order alone leaves the split as it is.
    app.call()
        .reorder_templates(ReorderTemplatesRequest {
            template_ids: vec![b.clone(), a.clone(), arms.clone()],
            ..Default::default()
        })
        .unwrap();
    let after = home(&mut app);
    let order: Vec<(&str, bool)> = after
        .templates
        .iter()
        .map(|t| (t.id.as_str(), t.in_rotation))
        .collect();
    assert_eq!(
        order,
        vec![
            (b.as_str(), false),
            (a.as_str(), true),
            (arms.as_str(), true)
        ]
    );

    let err = app
        .call()
        .reorder_templates(ReorderTemplatesRequest {
            template_ids: vec![a],
            rotation_count: Some(-1),
        })
        .unwrap_err();
    assert!(matches!(err, CoreError::InvalidArgument(_)));
}

/// A reserve is never suggested, however far behind its muscles are.
#[test]
fn the_suggestion_comes_from_the_rotation() {
    let mut app = App::new();
    let onboarded = onboard(&mut app, WeightUnit::Lb);
    app.call()
        .add_library_templates(AddLibraryTemplatesRequest {
            library_ids: vec!["arms".into()],
            ..Default::default()
        })
        .unwrap();
    let after = home(&mut app);
    let rotation: Vec<&str> = onboarded.templates.iter().map(|t| t.id.as_str()).collect();
    assert!(rotation.contains(&after.suggested_template_id.as_str()));
}
