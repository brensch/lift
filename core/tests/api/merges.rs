//! Template writes from two devices, meeting.

use super::*;

/// What a second device records, from the account as it last synced.
fn on_device(
    log: &[Event],
    at: i64,
    write: impl FnOnce(&mut Call) -> Result<(), CoreError>,
) -> Vec<Event> {
    let mut account = Account::fold(log);
    let mut call = Call::new(&mut account, at, Uuid::new_v4().to_string());
    write(&mut call).unwrap();
    call.events
}

fn own_template(app: &mut App, name: &str) -> WorkoutTemplate {
    app.call()
        .save_template(SaveTemplateRequest {
            template: Some(WorkoutTemplate {
                name: name.into(),
                exercises: vec!["barbell_curl".to_string()],
                ..Default::default()
            }),
        })
        .unwrap()
        .template
        .unwrap()
}

/// One device deletes a template while another, offline, edits it. A
/// save placed after the delete brings the template back, at the end;
/// a delete placed after the save removes it. Pinned as it is: a change
/// to it is a change to every stored account.
#[test]
fn a_save_after_a_delete_keeps_the_template() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let arms = own_template(&mut app, "Arms");
    let synced = app.log.clone();
    let deleted = on_device(&synced, NOW + 10_000, |call| {
        call.delete_template(DeleteTemplateRequest {
            template_id: arms.id.clone(),
        })
        .map(|_| ())
    });
    let saved = on_device(&synced, NOW + 20_000, |call| {
        let mut edited = arms.clone();
        edited.name = "Big arms".into();
        call.save_template(SaveTemplateRequest {
            template: Some(edited),
        })
        .map(|_| ())
    });

    let delete_then_save: Vec<Event> = synced
        .iter()
        .chain(&deleted)
        .chain(&saved)
        .cloned()
        .collect();
    let account = Account::fold(&delete_then_save);
    let back = account.program.workout(&arms.id).expect("brought back");
    assert_eq!(back.name, "Big arms");
    assert_eq!(account.program.workouts.last(), Some(back));

    let save_then_delete: Vec<Event> = synced
        .iter()
        .chain(&saved)
        .chain(&deleted)
        .cloned()
        .collect();
    assert!(Account::fold(&save_then_delete)
        .program
        .workout(&arms.id)
        .is_none());
}

/// A reorder naming a template another device deleted skips that id;
/// the others still take their place in the list (counted with the
/// missing one) and the rotation count.
#[test]
fn a_reorder_naming_a_deleted_template_skips_it() {
    let mut app = App::new();
    onboard(&mut app, WeightUnit::Lb);
    let gone = own_template(&mut app, "Gone");
    let ids: Vec<String> = app
        .account
        .program
        .workouts
        .iter()
        .map(|t| t.id.clone())
        .collect();
    let synced = app.log.clone();
    let deleted = on_device(&synced, NOW + 10_000, |call| {
        call.delete_template(DeleteTemplateRequest {
            template_id: gone.id.clone(),
        })
        .map(|_| ())
    });
    let mut order: Vec<String> = vec![gone.id.clone()];
    order.extend(ids.iter().rev().filter(|id| **id != gone.id).cloned());
    let reordered = on_device(&synced, NOW + 20_000, |call| {
        call.reorder_templates(ReorderTemplatesRequest {
            template_ids: order.clone(),
            rotation_count: Some(2),
        })
        .map(|_| ())
    });
    let log: Vec<Event> = synced
        .iter()
        .chain(&deleted)
        .chain(&reordered)
        .cloned()
        .collect();
    let account = Account::fold(&log);
    assert!(account.program.workout(&gone.id).is_none());
    assert_eq!(
        account
            .program
            .workouts
            .iter()
            .map(|t| t.id.clone())
            .collect::<Vec<_>>(),
        order[1..]
    );
    // The rotation counts the missing one: the first in it is the one
    // named second.
    for (position, w) in account.program.workouts.iter().enumerate() {
        assert_eq!(w.rotation, position < 1, "{}", w.id);
    }
}
