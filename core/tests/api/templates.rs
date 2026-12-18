//! The program's workouts as templates: saved, and offered when one was done another way.

use super::*;

pub(super) fn template(name: &str, exercises: &[&str]) -> WorkoutTemplate {
    WorkoutTemplate {
        name: name.to_string(),
        exercises: exercises.iter().map(|e| e.to_string()).collect(),
        ..Default::default()
    }
}

#[test]
fn save_edit_reorder_delete() {
    let mut app = App::new();

    let saved = app
        .call()
        .save_template(SaveTemplateRequest {
            template: Some(template("Arms", &["barbell_curl", "skull_crusher"])),
        })
        .unwrap()
        .template
        .unwrap();
    assert!(!saved.id.is_empty());

    // Edit keeps the id and order.
    let mut edited = saved.clone();
    edited.exercises.push("hammer_curl".to_string());
    let edited = app
        .call()
        .save_template(SaveTemplateRequest {
            template: Some(edited),
        })
        .unwrap()
        .template
        .unwrap();
    assert_eq!(edited.id, saved.id);
    assert_eq!(edited.exercises.len(), 3);

    let second = app
        .call()
        .save_template(SaveTemplateRequest {
            template: Some(template("Legs", &["squat"])),
        })
        .unwrap()
        .template
        .unwrap();

    // Reorder: Legs first.
    app.call()
        .reorder_templates(ReorderTemplatesRequest {
            template_ids: vec![second.id.clone(), saved.id.clone()],
            ..Default::default()
        })
        .unwrap();
    let listed = home(&mut app).templates;
    assert_eq!(listed[0].name, "Legs");
    assert_eq!(listed[1].name, "Arms");

    app.call()
        .delete_template(DeleteTemplateRequest {
            template_id: saved.id.clone(),
        })
        .unwrap();
    assert_eq!(home(&mut app).templates.len(), 1);
}

/// A finished workout started from no template offers its lifts as a new
/// one, whenever it is opened, until a template is those lifts. Started
/// from a template there is no offer, done as planned or not (here only the
/// squat of two); nor with nothing done, nor while it runs.
#[test]
fn a_finished_workout_offers_a_new_template_only_when_started_from_none() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let legs = app
        .call()
        .save_template(SaveTemplateRequest {
            template: Some(template("Legs", &["squat", "calf_raise"])),
        })
        .unwrap()
        .template
        .unwrap();
    let offer = |app: &App, id: &str| app.view().workout_response(id).unwrap().template_offer;
    let end = |app: &mut App, template_id: &str, done: &[&str]| {
        let started = app
            .call()
            .start_workout(StartWorkoutRequest {
                template_id: template_id.to_string(),
                exercises: if template_id.is_empty() {
                    vec!["squat".to_string()]
                } else {
                    vec![]
                },
                ..Default::default()
            })
            .unwrap();
        let now = app.now_ms;
        for exercise in done {
            let set = started
                .proposed_sets
                .iter()
                .find(|s| s.exercise == *exercise && !s.warmup)
                .unwrap()
                .clone();
            app.call()
                .append_workout_mutations(AppendWorkoutMutationsRequest {
                    mutations: vec![mutation(Mutation::CompleteSet(CompleteSetRequest {
                        workout_id: started.id.clone(),
                        proposed_set_id: set.id,
                        actual_reps: set.target_reps,
                        actual_weight: set.target_weight,
                        completed_at_ms: now,
                    }))],
                })
                .unwrap();
        }
        let id = started.id;
        assert_eq!(offer(app, &id), None, "under way");
        app.call()
            .end_workout(EndWorkoutRequest {
                workout_id: id.clone(),
                ended_at_ms: now + 60_000,
                rating: None,
            })
            .unwrap();
        id
    };

    for (template_id, done) in [
        (legs.id.as_str(), &["squat"][..]),
        (&legs.id, &["calf_raise", "squat"]),
        (&legs.id, &[]),
        ("", &[]),
    ] {
        let id = end(&mut app, template_id, done);
        assert_eq!(offer(&app, &id), None, "{template_id:?} {done:?}");
    }

    let blank = end(&mut app, "", &["squat"]);
    let lifts = offer(&app, &blank).expect("an offer").exercises;
    assert_eq!(lifts, vec!["squat".to_string()]);

    app.call()
        .save_template(SaveTemplateRequest {
            template: Some(template("Just squats", &["squat"])),
        })
        .unwrap();
    assert_eq!(offer(&app, &blank), None, "saved already");
}

#[test]
fn an_empty_template_is_rejected() {
    let mut app = App::new();
    let err = app
        .call()
        .save_template(SaveTemplateRequest {
            template: Some(template("Empty", &[])),
        })
        .unwrap_err();
    assert!(matches!(err, CoreError::InvalidArgument(_)), "{err:?}");
}
