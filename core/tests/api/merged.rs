//! Two phones change one programme, each away from the other. Whatever each
//! did, the account they make together is sound: nothing in it names what
//! isn't there, and it can be changed again.

use super::*;
use rand::rngs::StdRng;
use rand::{Rng, SeedableRng};
use schlift_core::events::OverrideSet;
use schlift_core::program::{check, edit, validate_for_account, Progression, Reps, WorkoutDef};
use serde_json::{json, Value};

/// An account with a programme of two workouts, a lift of their own that is
/// in none, and a way of laying out sets of their own. As it was before
/// small muscles, or counting by them.
fn base(small: bool) -> App {
    let mut app = App::of(small);
    onboard(&mut app, WeightUnit::Lb);
    let walrus = if small {
        json!({ "name": "Walrus Row", "equipment": "barbell", "trains": { "lats": 1 } })
    } else {
        json!({ "name": "Walrus Row", "equipment": "barbell", "weights": { "back": 1 } })
    };
    let made = tried(
        &mut app,
        &json!([
            { "set": "exercises[walrus_row]", "value": walrus },
            { "set": "schemes.walrus", "value": { "steps": [
                { "role": "top", "count": 1 }, { "role": "backoff", "count": "rest", "fraction": 0.8 } ] } },
        ]),
    );
    assert_eq!(made, Ok(()));
    app
}

/// Another phone of `app`'s person, as it is now.
fn phone(app: &App) -> App {
    let mut phone = App::of(false);
    phone.now_ms = app.now_ms;
    phone.log = app.log.clone();
    phone.account = Account::fold(&phone.log);
    phone
}

/// These edits, made if nothing is wrong with them.
fn tried(app: &mut App, edits: &Value) -> Result<(), String> {
    let edits = edits.as_array().unwrap();
    let wrong = if app.account.program.small() {
        let edits_json = edits.iter().map(ToString::to_string).collect();
        let edit = EditProgramRequest {
            edits_json,
            check: false,
        };
        let out = app.call().edit_program(edit);
        let problems = out.map_err(|e| format!("{e:?}"))?.problems.into_iter();
        let mut wrong = problems.filter(|p| p.error);
        wrong.next().map(|p| format!("{}: {}", p.path, p.message))
    } else {
        // Before small muscles a phone sets its programme whole.
        let whole = edit::apply(&app.account.program, edits).map_err(|e| format!("{e:?}"))?;
        let set = SetProgramRequest {
            program_json: whole.to_string(),
            ..Default::default()
        };
        let out = app.call().set_program(set);
        let problems = out.map_err(|e| format!("{e:?}"))?.problems.into_iter();
        let mut wrong = problems.filter(|p| p.error);
        wrong.next().map(|p| format!("{}: {}", p.path, p.message))
    };
    wrong.map_or(Ok(()), Err)
}

fn made(app: &mut App, edits: Value) {
    assert_eq!(tried(app, &edits), Ok(()), "{edits}");
}

/// What `phone` did since `base`, taken by `server` in its order.
fn hears(server: &mut App, phone: &App, base: usize) {
    for event in &phone.log[base..] {
        // One that no longer applies changes nothing.
        let _ = server.account.replay(event);
        server.log.push(event.clone());
    }
}

/// Nothing is wrong with the programme, it is kept whole, and it can be
/// changed again.
#[track_caller]
fn sound(app: &mut App) {
    let wrong: Vec<_> = check(&app.account.program)
        .into_iter()
        .filter(|p| p.error)
        .collect();
    assert!(wrong.is_empty(), "{wrong:?}");
    let kept = schlift_core::snapshot::snapshot(&app.account, app.log.len() as i64);
    assert_eq!(
        schlift_core::snapshot::restore(&kept).unwrap().0,
        app.account
    );
    let rest = 60 + app.account.program.defaults.rest_seconds % 100;
    made(
        app,
        json!([{ "set": "defaults.rest_seconds", "value": rest }]),
    );
}

/// The account once the server has heard both phones, in either order.
/// Told of small muscles first, if it wasn't. `then` is asked of it, and of
/// whether `other` was heard last: what a programme says whole is as the
/// last to say it has it.
fn both_ways(base: &App, one: &App, other: &App, then: impl Fn(&Account, bool)) {
    for (first, second, last) in [(one, other, true), (other, one, false)] {
        let mut server = phone(base);
        if !server.account.edited_small {
            server.switch();
        }
        hears(&mut server, first, base.log.len());
        hears(&mut server, second, base.log.len());
        sound(&mut server);
        then(&server.account, last);
    }
}

fn workout_id(app: &App, at: usize) -> String {
    app.account.program.workouts[at].id.clone()
}

/// One phone deletes a lift of theirs; another has put it in a workout. The
/// lift is there, in the workout, as it was.
#[test]
fn a_lift_deleted_on_one_phone_and_planned_on_another_stays() {
    for small in [false, true] {
        let base = base(small);
        let (mut one, mut other) = (phone(&base), phone(&base));
        made(&mut one, json!([{ "remove": "exercises[walrus_row]" }]));
        assert!(!one.account.program.knows("walrus_row"));
        let a = workout_id(&base, 0);
        made(
            &mut other,
            json!([{ "set": format!("workouts[{a}].exercises"), "value": ["squat", "walrus_row"] }]),
        );
        both_ways(&base, &one, &other, |account, last| {
            if !small && !last {
                // Before, a programme was said whole, without it.
                return;
            }
            let walrus = account.program.exercise("walrus_row").expect("it is there");
            assert_eq!(walrus.name, "Walrus Row");
            assert!((walrus.trains["latissimus_dorsi"] - 1.0).abs() < f32::EPSILON);
        });
    }
}

/// A workout saved on its own screen names the lift alone, with none of the
/// programme around it.
#[test]
fn a_lift_deleted_on_one_phone_and_in_a_saved_workout_stays() {
    for small in [false, true] {
        let base = base(small);
        let (mut one, mut other) = (phone(&base), phone(&base));
        made(&mut one, json!([{ "remove": "exercises[walrus_row]" }]));
        saves(&mut other, "walrus_row");
        both_ways(&base, &one, &other, |account, _| {
            let named = |w: &WorkoutDef| w.exercises.contains(&"walrus_row".to_string());
            let planned = account.program.workouts.iter().any(named);
            assert!(!planned || account.program.knows("walrus_row"));
            assert!(planned || !small, "the workout is there");
        });
    }
}

/// A workout of this lift saved from the workouts' own screen.
fn saves(app: &mut App, lift: &str) {
    let name = format!("Day {}", app.account.program.workouts.len());
    let saved = app.call().save_template(SaveTemplateRequest {
        template: Some(WorkoutTemplate {
            name,
            exercises: vec![lift.to_string()],
            ..Default::default()
        }),
    });
    saved.unwrap();
}

/// The same, where the other phone trained it, or set its weight.
#[test]
fn a_lift_deleted_on_one_phone_and_done_on_another_stays() {
    for small in [false, true] {
        let base = base(small);
        let mut one = phone(&base);
        made(&mut one, json!([{ "remove": "exercises[walrus_row]" }]));
        let mut trained = phone(&base);
        let started = start(&mut trained, &["walrus_row", "squat"]);
        let from = trained.now_ms + 60_000;
        finish(&mut trained, &started, |s| s.target_reps.max(1), from);
        let mut weighed = phone(&base);
        weighed
            .call()
            .set_override(SetOverrideRequest {
                exercise: "walrus_row".into(),
                weight: 95.0,
                reps: 5,
                ..Default::default()
            })
            .unwrap();
        for other in [trained, weighed] {
            both_ways(&base, &one, &other, |account, _| {
                assert!(account.program.knows("walrus_row"));
            });
        }
    }
}

/// One phone deletes a way of laying out sets; another has a lift use it.
/// It is there again: laid out as the person who chose it wanted.
#[test]
fn a_scheme_deleted_on_one_phone_and_used_on_another_stays() {
    for small in [false, true] {
        let base = base(small);
        let (mut one, mut other) = (phone(&base), phone(&base));
        made(&mut one, json!([{ "remove": "schemes.walrus" }]));
        let a = workout_id(&base, 0);
        made(
            &mut other,
            json!([
                { "set": "exercises[squat].settings.scheme", "value": "walrus" },
                { "set": format!("workouts[{a}].lifts.bench_press.scheme"), "value": "walrus" },
            ]),
        );
        both_ways(&base, &one, &other, |account, last| {
            if !small && !last {
                // Before, a programme was said whole, without it.
                return;
            }
            let squat = account.program.exercise("squat").unwrap();
            assert_eq!(squat.settings.scheme.as_deref(), Some("walrus"));
            assert!(account.program.schemes.contains_key("walrus"));
        });
    }
}

/// One phone deletes a lift before the switch; what another did with it is
/// heard before the switch or after. Once switched, the lift is there.
#[test]
fn a_lift_deleted_before_the_switch_and_done_elsewhere_is_back() {
    let base = base(false);
    let mut one = phone(&base);
    made(&mut one, json!([{ "remove": "exercises[walrus_row]" }]));
    let mut trained = phone(&base);
    let started = start(&mut trained, &["walrus_row", "squat"]);
    let from = trained.now_ms + 60_000;
    finish(&mut trained, &started, |s| s.target_reps.max(1), from);
    let mut weighed = phone(&base);
    let set = SetOverrideRequest {
        exercise: "walrus_row".into(),
        weight: 95.0,
        reps: 5,
        ..Default::default()
    };
    weighed.call().set_override(set).unwrap();
    let mut saved = phone(&base);
    saves(&mut saved, "walrus_row");
    for other in [trained, weighed, saved] {
        for told_last in [false, true] {
            let mut server = phone(&base);
            hears(&mut server, &one, base.log.len());
            if !told_last {
                server.switch();
            }
            hears(&mut server, &other, base.log.len());
            if told_last {
                // Done and gone, everything else can be changed meanwhile.
                if !server.account.exercises_lost().is_empty() {
                    sound(&mut phone(&server));
                }
                server.switch();
            }
            sound(&mut server);
            // A weight for a lift the programme lacked was refused, before.
            let weighed = server.account.overrides.contains_key("walrus_row");
            let used = server.account.exercises_used().contains("walrus_row")
                || server
                    .account
                    .program
                    .workouts
                    .iter()
                    .any(|w| w.exercises.contains(&"walrus_row".to_string()));
            assert!(used || told_last && !weighed);
            assert_eq!(server.account.program.knows("walrus_row"), used);
        }
    }
}

/// What the other phone changed of a lift that was deleted is kept, and is
/// there when the lift is back.
#[test]
fn a_deleted_lift_comes_back_with_what_was_changed_of_it() {
    for small in [false, true] {
        let base = base(small);
        let (mut one, mut other) = (phone(&base), phone(&base));
        made(&mut one, json!([{ "remove": "exercises[walrus_row]" }]));
        made(
            &mut other,
            json!([{ "set": "exercises[walrus_row].name", "value": "Walrus Heave" }]),
        );
        saves(&mut other, "walrus_row");
        let mut server = phone(&base);
        if !small {
            server.switch();
        }
        hears(&mut server, &one, base.log.len());
        hears(&mut server, &other, base.log.len());
        let walrus = server.account.program.exercise("walrus_row").unwrap();
        assert_eq!(walrus.name, "Walrus Heave");
        sound(&mut server);
    }
}

/// A share of their max from the one phone, and more reps than anyone does
/// at it from the other: only what clashes goes back.
#[test]
fn a_share_too_high_takes_back_only_what_clashes() {
    let base = base(true);
    let (mut one, mut other) = (phone(&base), phone(&base));
    let a = workout_id(&base, 0);
    made(
        &mut one,
        json!([
            { "set": "exercises[squat].settings.progression",
                "value": { "kind": "percent_of_max", "fraction": 0.9 } },
            { "set": "exercises[squat].settings.reps", "value": 3 },
            { "set": "exercises[squat].settings.sets", "value": 7 },
            { "set": "exercises[squat].settings.rest_seconds", "value": 222 },
        ]),
    );
    made(
        &mut other,
        json!([{ "set": format!("workouts[{a}].lifts.squat.reps"), "value": 15 }]),
    );
    let mut server = phone(&base);
    hears(&mut server, &one, base.log.len());
    hears(&mut server, &other, base.log.len());
    let squat = &server.account.program.exercise("squat").unwrap().settings;
    assert_eq!((squat.sets, squat.rest_seconds), (Some(7), Some(222)));
    assert_eq!(squat.reps, Some(Reps::One(3)));
    assert!(!matches!(
        squat.progression,
        Some(Progression::PercentOfMax { .. })
    ));
    sound(&mut server);
}

/// A scheme no programme in the log ever had: its name is dropped, and
/// nothing else of the lift's.
#[test]
fn a_scheme_that_never_was_is_dropped() {
    let mut app = base(true);
    let mut program = (*app.account.program).clone();
    program.workouts[0].settings.scheme = Some("never_was".into());
    program.workouts[0].settings.sets = Some(4);
    let set = Event {
        seq: 0,
        id: Uuid::new_v4().to_string(),
        at_ms: app.now_ms,
        fact: Fact::ProgramSet(schlift_core::events::ProgramSet {
            program: schlift_core::program::ProgramRef::new(program),
            author: "app".into(),
            note: String::new(),
        }),
    };
    assert_eq!(app.account.replay(&set), None);
    app.log.push(set);
    let now = &app.account.program.workouts[0].settings;
    assert_eq!((now.scheme.as_deref(), now.sets), (None, Some(4)));
    sound(&mut app);
}

/// A newer app's exercise, done on a phone that has it: one without it can
/// still change everything else, and can't delete a lift it does know and
/// they have done.
#[test]
fn a_lift_only_a_newer_app_knows_holds_up_no_edit() {
    let mut app = base(true);
    let weighed = |lift: &str| {
        let set = OverrideSet {
            exercise: lift.into(),
            weight: 95.0,
            reps: 5,
            ..Default::default()
        };
        Event {
            seq: 0,
            id: format!("weighed-{lift}"),
            at_ms: app.now_ms,
            fact: Fact::OverrideSet(set),
        }
    };
    let events = [weighed("from_a_newer_app"), weighed("walrus_row")];
    for event in events {
        assert!(app.account.replay(&event).is_none());
        app.log.push(event);
    }
    assert!(app.account.exercises_lost().contains("from_a_newer_app"));
    sound(&mut app);
    let gone = tried(&mut app, &json!([{ "remove": "exercises[walrus_row]" }]));
    assert!(gone.unwrap_err().contains("walrus_row"));
}

/// An event in the log of an account that isn't switched is folded as it
/// always was: its programme is the last one set, as it was set.
#[test]
fn an_account_not_switched_is_mended_by_nothing() {
    let base = base(false);
    let (mut one, mut other) = (phone(&base), phone(&base));
    made(&mut one, json!([{ "remove": "schemes.walrus" }]));
    made(
        &mut other,
        json!([{ "set": "exercises[squat].settings.scheme", "value": "walrus" }]),
    );
    let mut server = phone(&base);
    hears(&mut server, &other, base.log.len());
    hears(&mut server, &one, base.log.len());
    assert_eq!(server.account.program, one.account.program);
    assert!(server.account.gone_exercises.is_empty());
}

const OWN: [&str; 4] = ["walrus_row", "yak_press", "emu_squat", "newt_curl"];
const LIFTS: [&str; 4] = ["squat", "bench_press", "deadlift", "barbell_row"];
const SCHEMES: [&str; 3] = ["walrus", "yak", "emu"];

fn lift_of_their_own(app: &App, key: &str) -> Value {
    let (trains, muscle) = if app.account.program.small() {
        ("trains", "lats")
    } else {
        ("weights", "back")
    };
    json!({ "set": format!("exercises[{key}]"), "value": {
        "name": key.replace('_', " "), "short_name": "Mine", "description": "", "equipment": "barbell", trains: { muscle: 1 } } })
}

fn top_set(scheme: &str) -> Value {
    json!({ "set": format!("schemes.{scheme}"), "value": { "steps": [
        { "role": "top", "count": 1 }, { "role": "backoff", "count": "rest", "fraction": 0.8 } ] } })
}

/// One of a few things a person does to their programme, most of them to the
/// few lifts and schemes above, so that two phones meet often.
fn something(app: &mut App, rng: &mut StdRng) {
    fn one_of<'a>(rng: &mut StdRng, list: &[&'a str]) -> &'a str {
        list[rng.gen_range(0..list.len())]
    }
    let own = one_of(rng, &OWN);
    let any = if rng.gen_bool(0.6) {
        own
    } else {
        one_of(rng, &LIFTS)
    };
    let other = if rng.gen_bool(0.6) {
        one_of(rng, &OWN)
    } else {
        one_of(rng, &LIFTS)
    };
    let scheme = one_of(rng, &SCHEMES);
    let workouts: Vec<WorkoutDef> = app.account.program.workouts.clone();
    let w = workouts.get(rng.gen_range(0..workouts.len().max(1)));
    let w = w.map_or("none".into(), |w| w.id.clone());
    let share = json!({ "kind": "percent_of_max", "fraction": 0.9 });
    let edits = match rng.gen_range(0..20) {
        0 | 1 => json!([lift_of_their_own(app, own)]),
        2 | 3 => {
            // Out of everything that has it, then away.
            let mut edits = Vec::new();
            for w in &workouts {
                if w.exercises.iter().any(|e| e == own) {
                    edits.push(json!({ "remove": format!("workouts[{}].exercises.{own}", w.id) }));
                }
            }
            edits.push(json!({ "remove": format!("exercises[{own}]") }));
            Value::Array(edits)
        }
        4 | 5 => {
            json!([{ "set": format!("workouts[{w}].exercises"), "value": [any, "overhead_press"] }])
        }
        6 => json!([top_set(scheme)]),
        7 => json!([{ "remove": format!("schemes.{scheme}") }]),
        8 => json!([{ "set": format!("exercises[{any}].settings.scheme"), "value": scheme }]),
        9 => json!([{ "set": format!("workouts[{w}].lifts.{any}.scheme"), "value": scheme }]),
        10 => json!([{ "set": format!("exercises[{any}].settings.progression"), "value": share },
            { "set": format!("exercises[{any}].settings.reps"), "value": 3 }]),
        11 => json!([{ "set": format!("workouts[{w}].lifts.{any}.reps"), "value": 15 }]),
        12 => json!([{ "set": "phases", "value": [
            { "id": "p1", "name": "One", "weeks": 3, "lifts": { any: { "reps": 12, "scheme": scheme } } },
            { "id": "p2", "name": "Two", "weeks": 1, "scale": 0.6 }] }]),
        13 => json!([{ "remove": "phases[p1]" }]),
        14 => json!([{ "set": format!("exercises[{any}].easier"), "value": other }]),
        15 => json!([{ "set": "defaults.scheme", "value": scheme }]),
        16 | 17 => {
            if app.account.program.knows(any) {
                saves(app, any);
            }
            return;
        }
        18 => {
            let _ = app.call().set_override(SetOverrideRequest {
                exercise: any.into(),
                weight: 50.0,
                reps: 5,
                ..Default::default()
            });
            return;
        }
        _ => {
            if app.account.program.knows(any) && app.account.active_workout_id.is_empty() {
                let started = start(app, &[any]);
                end(app, &started.id, app.now_ms + 1_000);
            }
            return;
        }
    };
    // Most are possible; one that isn't records nothing.
    let _ = tried(app, &edits);
}

/// Two phones each do anything for a while, and the server hears them in
/// pieces, in any order, and is switched at any moment: after every piece
/// from then on the programme is sound.
#[test]
fn any_two_phones_edits_make_a_sound_programme() {
    let seeds = std::env::var("SEEDS").ok().and_then(|n| n.parse().ok());
    // Those after the first few each found something.
    let mut unsound = Vec::new();
    let found = [287, 303];
    for seed in (0..seeds.unwrap_or(16)).chain(found) {
        let mut rng = StdRng::seed_from_u64(seed);
        let mut base = base(seed % 2 == 0);
        for (own, scheme) in OWN.iter().zip(SCHEMES) {
            let lift = lift_of_their_own(&base, own);
            made(&mut base, json!([lift, top_set(scheme)]));
        }
        let mut server = phone(&base);
        let mut parts: Vec<Vec<Vec<Event>>> = (0..2)
            .map(|_| {
                let mut one = phone(&base);
                let mut did = Vec::new();
                for _ in 0..rng.gen_range(1..12) {
                    let at = one.log.len();
                    one.now_ms += 60_000;
                    something(&mut one, &mut rng);
                    did.push(one.log[at..].to_vec());
                }
                did.reverse();
                did
            })
            .collect();
        let pieces: usize = parts.iter().map(Vec::len).sum();
        let mut until_told = rng.gen_range(0..=pieces);
        while !server.account.edited_small || parts.iter().any(|p| !p.is_empty()) {
            if until_told == 0 && !server.account.edited_small {
                server.switch();
            }
            until_told = until_told.saturating_sub(1);
            let from = rng.gen_range(0..2);
            for event in parts[from].pop().unwrap_or_default() {
                let _ = server.account.replay(&event);
                server.log.push(event);
            }
            if !server.account.edited_small {
                continue;
            }
            let mut wrong = check(&server.account.program);
            let used = server.account.exercises_used();
            wrong.extend(validate_for_account(&server.account.program, &used));
            let wrong: Vec<_> = wrong.iter().filter(|p| p.error).collect();
            if !wrong.is_empty() {
                unsound.push(format!("{seed}: {wrong:?}"));
                break;
            }
        }
    }
    assert!(unsound.is_empty(), "{unsound:#?}");
}
