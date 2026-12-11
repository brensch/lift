//! The one-time move of stored events to 1.0: each event as it was stored
//! (JSON) to the event it is now. Run once by the server over every
//! account's events (`src/db/ledger`), and by a phone over the events it
//! still holds unsent (`app/native`'s store). See `docs/plans/1.0.md`.
//!
//! - Every time is unix ms: the event's own (`at` → `at_ms`) and every one
//!   a fact holds, in the facts and in the workouts, sets, notes, weight
//!   changes and plan reasons inside them.
//! - Gone: what nothing reads (a start's `exercises`, `budget_minutes` and
//!   `program_id`, an add's `exercises`, sign-up's `strength`, a note's own
//!   time, which is its event's), plan reasons from the time budget, heart
//!   rate as arrays (packed instead).
//! - A program lists its own muscles, and every lift trains them by
//!   `weights`: a program from before has the ten every program had (with
//!   the hours and bands of `recovery.hours` and `volume.targets`), and a
//!   lift's `muscles` count 1 for the first and `volume.secondary_credit`
//!   after, as they did. Gone with them: `volume.secondary_credit`, and
//!   the time budget's `default_budget_minutes` and `sets.min`/`max`.
//! - A field at its default is no longer written: an event is read into
//!   its type and written again.
//!
//! An event already in the 1.0 shape (it has `at_ms`) is read as it is:
//! read into its type and written again, which drops what the type no
//! longer has. The server runs that again for each later move
//! (`ledger_rewrites`): after 1.4, a workout's `from_library`.

use serde_json::{Map, Value};

use crate::events::{Event, Fact, HeartRateRecorded};
use crate::pb::WorkoutHeartRatePoint;

/// The 1.0 event of one stored before it; None if it no longer reads
/// (one that never folded, and never will).
pub fn event(stored: &Value) -> Option<Event> {
    let mut value = stored.clone();
    if value.get("at_ms").is_none() {
        move_event(&mut value)?;
    }
    let mut event: Event = serde_json::from_value(value).ok()?;
    if let Fact::HeartRateRecorded(recorded) = &mut event.fact {
        if let Some(packed) = packed(stored) {
            *recorded = packed;
        }
    }
    Some(event)
}

/// An account's stored events, in order, as 1.0 events: those that read,
/// numbered from 1 in the same order.
pub fn account(stored: &[Value]) -> Vec<Event> {
    stored
        .iter()
        .filter_map(event)
        .enumerate()
        .map(|(n, mut event)| {
            event.seq = n as i64 + 1;
            event
        })
        .collect()
}

fn move_event(value: &mut Value) -> Option<()> {
    let object = value.as_object_mut()?;
    let at = object.remove("at")?.as_i64()?;
    object.insert("at_ms".into(), ms(at));
    let id = object.get("id")?.as_str()?.to_string();
    // The one key that isn't the envelope's is the fact.
    let kind = object
        .keys()
        .find(|k| !matches!(k.as_str(), "seq" | "id" | "at_ms"))?
        .clone();
    let fact = object.get_mut(&kind)?;
    let mut note_at = None;
    if let Some(fact) = fact.as_object_mut() {
        match kind.as_str() {
            "WorkoutStarted" => {
                rename_ms(fact, "started_at", "started_at_ms");
                drop(fact, &["exercises", "budget_minutes", "program_id"]);
                decisions(fact);
                if let Some(rules) = fact.get_mut("rules").and_then(Value::as_object_mut) {
                    each(rules.get_mut("exercises"), |e| weigh(e, BUILT_IN_SECONDARY));
                }
            }
            "ExercisesAdded" => {
                drop(fact, &["exercises"]);
                decisions(fact);
                each(fact.get_mut("definitions"), |e| {
                    weigh(e, BUILT_IN_SECONDARY)
                });
            }
            "SetStarted" => rename_ms(fact, "started_at", "started_at_ms"),
            "SetCompleted" => rename_ms(fact, "completed_at", "completed_at_ms"),
            "WorkoutEnded" | "WorkoutEndMoved" => rename_ms(fact, "ended_at", "ended_at_ms"),
            "WorkoutNoted" => {
                // A new note's time is its event's: the time it was given.
                let at = fact.remove("at").and_then(|a| a.as_i64());
                if fact.get("note_id").and_then(Value::as_str) == Some(id.as_str()) {
                    note_at = at.filter(|a| *a > 0);
                }
            }
            "Onboarded" => drop(fact, &["strength"]),
            "ProgramSet" => {
                if let Some(program) = fact.get_mut("program").and_then(Value::as_object_mut) {
                    move_program(program);
                }
            }
            "HeartRateRecorded" => drop(fact, &["gaps_ms", "bpm"]),
            "HistoryImported" => {
                if let Some(Value::Array(workouts)) = fact.get_mut("workouts") {
                    workouts.iter_mut().for_each(imported_workout);
                }
            }
            _ => {}
        }
    }
    if let Some(at) = note_at {
        object.insert("at_ms".into(), ms(at));
    }
    Some(())
}

/// The ten muscles every program had before it had its own: key, name,
/// short name and region.
const BUILT_IN_MUSCLES: [(&str, &str, &str, &str); 10] = [
    ("chest", "Chest", "Chest", "chest"),
    ("back", "Back", "Back", "back"),
    ("shoulders", "Shoulders", "Delts", "shoulders"),
    ("biceps", "Biceps", "Biceps", "arms"),
    ("triceps", "Triceps", "Triceps", "arms"),
    ("quads", "Quads", "Quads", "legs"),
    ("hamstrings", "Hamstrings", "Hams", "legs"),
    ("glutes", "Glutes", "Glutes", "glutes"),
    ("calves", "Calves", "Calves", "legs"),
    ("core", "Core", "Core", "core"),
];

/// A program as it was stored, in the 1.0 shape: its muscles listed and
/// every lift's by weight.
pub fn move_program(program: &mut Map<String, Value>) {
    let hours = take(program, "recovery", "hours");
    let targets = take(program, "volume", "targets");
    take(program, "sets", "default_budget_minutes");
    take(program, "sets", "min");
    take(program, "sets", "max");
    if !program.get("muscles").is_some_and(Value::is_array) {
        let muscles: Vec<Value> = BUILT_IN_MUSCLES
            .iter()
            .map(|(key, name, short_name, region)| {
                let mut muscle = Map::new();
                muscle.insert("key".into(), (*key).into());
                muscle.insert("name".into(), (*name).into());
                muscle.insert("short_name".into(), (*short_name).into());
                muscle.insert("region".into(), (*region).into());
                if let Some(h) = hours.as_ref().and_then(|h| h.get(*key)) {
                    muscle.insert("recovery_hours".into(), h.clone());
                }
                if let Some(t) = targets.as_ref().and_then(|t| t.get(*key)) {
                    muscle.insert("target".into(), t.clone());
                }
                Value::Object(muscle)
            })
            .collect();
        program.insert("muscles".into(), Value::Array(muscles));
    }
    let secondary = take(program, "volume", "secondary_credit")
        .and_then(|c| c.as_f64())
        .unwrap_or(BUILT_IN_SECONDARY);
    each(program.get_mut("exercises"), |e| weigh(e, secondary));
}

/// What the built-in program counts a set for each muscle after a lift's
/// first: what a lift laid out by a workout's own rules counted.
const BUILT_IN_SECONDARY: f64 = 0.5;

/// A lift's `muscles` (built-in ones, primary first) as the `weights` they
/// counted for: 1 for the first, `secondary` for each after it. A lift
/// with weights keeps them.
fn weigh(exercise: &mut Map<String, Value>, secondary: f64) {
    let legacy = exercise.remove("muscles");
    let weighted = exercise
        .get("weights")
        .and_then(Value::as_object)
        .is_some_and(|w| !w.is_empty());
    if weighted {
        return;
    }
    let mut weights = Map::new();
    let names = legacy
        .as_ref()
        .and_then(Value::as_array)
        .into_iter()
        .flatten();
    for (n, muscle) in names.filter_map(Value::as_str).enumerate() {
        let weight = if n == 0 { 1.0 } else { secondary };
        if weight > 0.0 && !weights.contains_key(muscle) {
            weights.insert(muscle.into(), weight.into());
        }
    }
    exercise.insert("weights".into(), Value::Object(weights));
}

/// `object.part.key`, taken out.
fn take(object: &mut Map<String, Value>, part: &str, key: &str) -> Option<Value> {
    object.get_mut(part)?.as_object_mut()?.remove(key)
}

/// Heart rate stored as arrays, packed; None for one already packed.
fn packed(stored: &Value) -> Option<HeartRateRecorded> {
    let fact = stored.get("HeartRateRecorded")?;
    if fact
        .get("packed")
        .and_then(Value::as_str)
        .is_some_and(|p| !p.is_empty())
    {
        return None;
    }
    let gaps: Vec<i64> = serde_json::from_value(fact.get("gaps_ms")?.clone()).ok()?;
    let bpm: Vec<f32> = serde_json::from_value(fact.get("bpm")?.clone()).ok()?;
    let mut at = fact.get("start_ms")?.as_i64()?;
    let gaps = std::iter::once(0).chain(gaps);
    let samples: Vec<WorkoutHeartRatePoint> = gaps
        .zip(bpm)
        .map(|(gap, bpm)| {
            at = at.saturating_add(gap);
            WorkoutHeartRatePoint {
                sampled_at_ms: at,
                bpm,
            }
        })
        .collect();
    let workout_id = fact.get("workout_id")?.as_str()?;
    Some(HeartRateRecorded::new(workout_id, &samples))
}

fn imported_workout(imported: &mut Value) {
    let Some(imported) = imported.as_object_mut() else {
        return;
    };
    if let Some(workout) = imported.get_mut("workout").and_then(Value::as_object_mut) {
        rename_ms(workout, "start_time", "started_at_ms");
        rename_ms(workout, "end_time", "ended_at_ms");
        rename_ms(workout, "lifting_started_at", "lifting_started_at_ms");
        each(workout.get_mut("notes"), |note| {
            rename_ms(note, "at", "at_ms")
        });
    }
    each(imported.get_mut("completed_sets"), |set| {
        rename_ms(set, "ended_at", "ended_at_ms");
        rename_ms(set, "rest_until", "rest_until_ms");
        rename_ms(set, "started_at", "started_at_ms");
    });
    each(imported.get_mut("heart_rate"), |point| {
        if let Some(at) = point.remove("sampled_at") {
            point.insert("sampled_at_ms".into(), at);
        }
    });
    each(imported.get_mut("exercise_logs"), |log| {
        each(log.get_mut("changes"), |change| {
            rename_ms(change, "at", "at_ms")
        });
        if let Some(decision) = log.get_mut("decision").and_then(Value::as_object_mut) {
            decision_fields(decision);
        }
    });
}

/// Each decision in a fact's `decisions`.
fn decisions(fact: &mut Map<String, Value>) {
    each(fact.get_mut("decisions"), decision_fields);
}

fn decision_fields(decision: &mut Map<String, Value>) {
    drop(decision, &["budget_minutes"]);
    if let Some(Value::Array(reasons)) = decision.get_mut("reasons") {
        // The time budget's reasons (SETS_FROM_TIME, 7) went with it.
        reasons.retain(|r| r.get("kind").and_then(Value::as_i64) != Some(7));
        for reason in reasons.iter_mut().filter_map(Value::as_object_mut) {
            rename_ms(reason, "at", "at_ms");
            drop(reason, &["budget_minutes", "muscle", "weekly_sets"]);
        }
    }
}

fn each(list: Option<&mut Value>, mut f: impl FnMut(&mut Map<String, Value>)) {
    if let Some(Value::Array(items)) = list {
        items
            .iter_mut()
            .filter_map(Value::as_object_mut)
            .for_each(&mut f);
    }
}

/// `from` in unix seconds becomes `to` in ms.
fn rename_ms(object: &mut Map<String, Value>, from: &str, to: &str) {
    if let Some(at) = object.remove(from) {
        object.insert(to.into(), at.as_i64().map_or(at, ms));
    }
}

fn drop(object: &mut Map<String, Value>, keys: &[&str]) {
    for key in keys {
        object.remove(*key);
    }
}

fn ms(secs: i64) -> Value {
    Value::from(secs.saturating_mul(1000))
}
