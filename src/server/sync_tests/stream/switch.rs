//! An account over the switch to small muscles (`ServerDb::switch_to_small_muscles`):
//! the phones that are open, the one that is away, and an app from before.

use super::*;
use schlift_core::api::View;
use schlift_core::program::{Program, Reps};

/// Sets squats to `reps`, as a phone that counts as before does: the whole
/// programme.
fn squats_of(call: &mut Call, reps: i32) {
    let mut program = (*call.account.program).clone();
    program
        .exercises
        .update("squat", |e| e.settings.reps = Some(Reps::One(reps)));
    let set = call
        .set_program(SetProgramRequest {
            program_json: program.to_json(),
            ..Default::default()
        })
        .unwrap();
    assert!(set.problems.iter().all(|p| !p.error), "{:?}", set.problems);
}

fn edit(call: &mut Call, edit: serde_json::Value) {
    let saved = call.edit_program(EditProgramRequest {
        edits_json: vec![edit.to_string()],
        check: false,
    });
    assert!(saved.unwrap().saved);
}

/// The device holds what the server sent it, and its own unsent after that.
fn hold(phone: &mut Phone, placed: &[Event], unsent: &[Event]) {
    phone.log = placed.iter().chain(unsent).cloned().collect();
    phone.account = Account::fold(&phone.log);
}

/// Off: this app and one from before write to the same account, and each
/// folds the other's. Switched, with a workout under way on one phone and
/// another away with things unsent: the open one hears at once and trains
/// on, the other's are all there once it is back, and every device and the
/// server have the same account.
#[tokio::test]
async fn an_account_is_switched_with_its_phones_in_use() {
    let db = db().await;
    let channel = serve(db.clone()).await;
    let (gil, token) = db
        .get_or_create_user_with_auth_session("gil")
        .await
        .unwrap();

    // Off. The older app takes events, as one of other rules does, and
    // knows none of the kinds that came with small muscles.
    let mut phone = Phone::new();
    let mut link = Link::open(channel.clone(), &token).await;
    let (_, set_up) = phone.write(now_ms(), |call| {
        call.complete_onboarding(CompleteOnboardingRequest::default())
            .unwrap();
    });
    link.push(set_up.clone()).await;
    db.flush().await.unwrap();
    let mut seen = link.events_through(set_up.len() as i64).await;

    let mut older = Phone::new();
    let mut older_link = Link::open(channel.clone(), &token).await;
    hold(
        &mut older,
        &older_link.events_through(seen.len() as i64).await,
        &[],
    );
    let (_, changed) = older.write(now_ms(), |call| squats_of(call, 6));
    older_link.push(changed).await;
    db.flush().await.unwrap();
    seen.extend(link.events_through(seen.len() as i64 + 1).await);
    hold(&mut phone, &seen, &[]);
    assert!(seen
        .iter()
        .all(|e| !e.fact.holds_small() && !e.fact.marks_small()));
    assert!(!phone.account.program.small());
    let (away, unsent) = {
        // Another phone with this app goes out of reach here.
        let mut away = Phone::new();
        hold(&mut away, &seen, &[]);
        let (_, unsent) = away.write(now_ms(), |call| squats_of(call, 9));
        (away, unsent)
    };
    assert!(!away.account.program.small());

    // Training, as the server is switched.
    let (started, events) = phone.start_squats(now_ms());
    link.push(events).await;
    db.flush().await.unwrap();
    seen.extend(link.events_through(seen.len() as i64 + 1).await);
    assert!(db.switch_to_small_muscles().await.unwrap().told >= 1);
    assert_eq!(
        db.switch_to_small_muscles().await.unwrap().told,
        0,
        "once each"
    );
    let told = link.events_through(seen.len() as i64 + 1).await;
    assert_eq!(told.len(), 1);
    assert!(told[0].fact.marks_small());
    seen.extend(told);
    hold(&mut phone, &seen, &[]);
    assert!(phone.account.program.small());
    assert_eq!(phone.account.active_workout_id, started.id);
    let set = started.proposed_sets[0].clone();
    let (_, events) = phone.write(now_ms(), |call| {
        edit(
            call,
            serde_json::json!({ "set": "exercises[deadlift].settings.reps", "value": 3 }),
        );
        call.append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![WorkoutMutation {
                mutation: Some(workout_mutation::Mutation::CompleteSet(
                    CompleteSetRequest {
                        workout_id: started.id.clone(),
                        proposed_set_id: set.id.clone(),
                        actual_reps: 8,
                        completed_at_ms: now_ms(),
                        ..Default::default()
                    },
                )),
            }],
        })
        .unwrap();
        call.end_workout(EndWorkoutRequest {
            workout_id: started.id.clone(),
            ..Default::default()
        })
        .unwrap();
    });
    let wrote = events.len() as i64;
    link.push(events).await;
    db.flush().await.unwrap();
    seen.extend(link.events_through(seen.len() as i64 + wrote).await);

    // The other is back: it sends what it had before it hears.
    let back = Link::open_after(channel, &token, set_up.len() as i64 + 1).await;
    back.push(unsent.clone()).await;
    db.flush().await.unwrap();
    let whole = seen.len() + unsent.len();
    seen.extend(link.events_through(whole as i64).await);
    hold(&mut phone, &seen, &[]);
    let server = db.read_account(&gil.id, Clone::clone).await.unwrap();
    assert_eq!(server, Account::fold_without_heart_rate(&seen));
    for account in [&phone.account, &server] {
        let reps = |key: &str| account.program.exercise(key).unwrap().settings.reps;
        assert_eq!(reps("squat"), Some(Reps::One(9)), "set while away");
        assert_eq!(reps("deadlift"), Some(Reps::One(3)), "set meanwhile");
        let workout = account.workout(&started.id).unwrap();
        assert_eq!(workout.completed_sets.len(), 1);
        assert!(View::new(account, now_ms()).home().small_muscles);
    }

    // Someone who signs up now is told before anything else.
    db.create_user_with_id("new", "new").await.unwrap();
    assert!(db.switch_to_small_muscles().await.unwrap().told == 1);
    let new = db.read_account("new", |a| a.program.clone()).await.unwrap();
    assert_eq!(new, Program::builtin_small());
}
