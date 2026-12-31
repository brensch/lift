//! Small muscles, the groups they are looked at in, and the exercises that
//! work them, for an account that counts by them.

use super::*;
use schlift_core::muscles::MuscleGroup;
use schlift_core::pb::{
    ExerciseEffect, GetMuscleGroupRequest, ListMusclesRequest, MuscleStanding, MuscleWeight,
};
use schlift_core::program::search::{search, Search};
use schlift_core::program::{catalogue, EquipmentStyle, ExerciseDef};

/// How many exercises `keys` reads whole.
const MOST_WHOLE: usize = 20;

/// An amount of a set, as it was given.
fn amount(sets: f32) -> Value {
    json!(f64::from((sets * 1000.0).round()) / 1000.0)
}

fn amounts(of: &[MuscleWeight]) -> Value {
    let each = of.iter().map(|w| (w.muscle.clone(), amount(w.sets)));
    Value::Object(each.collect())
}

/// What an exercise is, on one line of a list.
fn line(e: &ExerciseDef, groups: &MuscleGroups, variations: usize, mark: bool) -> Value {
    let credits = groups.credits(&e.trains).into_iter();
    let by_group: serde_json::Map<_, _> = credits
        .map(|(g, sets)| (g.id.clone(), amount(sets)))
        .collect();
    let mut out = json!({
        "key": e.key,
        "name": lift_name(&e.key, &e.name, mark),
        "equipment": e.equipment,
        "groups": by_group,
    });
    if !e.builtin {
        out["own"] = json!(true);
    }
    if variations > 0 {
        out["variations"] = json!(variations);
    }
    if let Some(base) = catalogue::variation_of(&e.key).filter(|_| e.builtin) {
        out["variation_of"] = json!(base);
    }
    out
}

/// An exercise whole.
fn whole(account: &Account, now: i64, key: &str, mark: bool) -> Result<Value, String> {
    let program = &account.program;
    let e = program
        .exercise(key)
        .ok_or_else(|| format!("no exercise has the key {key:?}: find it by name with `query`"))?;
    let request = schlift_core::pb::GetExerciseRequest { key: key.into() };
    let got = View::new(account, now)
        .get_exercise(request)
        .map_err(|e| e.to_string())?;
    let info = got.exercise.unwrap_or_default();
    let mut out = line(
        e,
        &account.muscle_groups,
        info.variations.unsigned_abs() as usize,
        mark,
    );
    out["short_name"] = theirs(&e.short_name, mark && !e.builtin);
    out["trains"] = amounts(&info.trains);
    let changed = |field: &str| info.changed.iter().any(|f| f == field);
    out["description"] = theirs(
        &e.description,
        mark && (!e.builtin || changed("description")),
    );
    out["form"] = theirs(&e.form, mark && (!e.builtin || changed("form")));
    if !e.also_called.is_empty() {
        let names = e.also_called.iter();
        let own = !e.builtin || changed("also_called");
        out["also_called"] = names.map(|n| theirs(n, mark && own)).collect();
    }
    if !e.settings.is_empty() {
        out["settings"] = json!(e.settings);
    }
    if e.measure != schlift_core::program::Measure::Reps {
        out["measure"] = json!(e.measure);
    }
    for (field, on) in [("per_side", e.per_side), ("one_dumbbell", e.one_dumbbell)] {
        if on {
            out[field] = json!(true);
        }
    }
    for (field, other) in [("easier", &e.easier), ("harder", &e.harder)] {
        if !other.is_empty() {
            out[field] = json!(other);
        }
    }
    let within = program
        .workouts
        .iter()
        .filter(|w| w.exercises.contains(&e.key));
    let within: Vec<&String> = within.map(|w| &w.id).collect();
    if !within.is_empty() {
        out["in_workouts"] = json!(within);
    }
    if info.last_done_ms > 0 {
        out["last_done"] = json!(date(info.last_done_ms));
    }
    if !info.changed.is_empty() {
        out["changed_by_them"] = json!(info.changed);
    }
    Ok(out)
}

/// The kinds of equipment a call names.
fn equipment(arguments: &Value) -> Result<Vec<EquipmentStyle>, String> {
    let given = match arguments.get("equipment") {
        None | Some(Value::Null) => return Ok(Vec::new()),
        Some(Value::Array(all)) => all.clone(),
        Some(one) => vec![one.clone()],
    };
    given
        .into_iter()
        .map(|one| {
            serde_json::from_value(one.clone()).map_err(|_| {
                format!(
                    "equipment {one}: one of barbell, dumbbell, machine, cable, bodyweight or band"
                )
            })
        })
        .collect()
}

/// What `muscle` names, as a search takes it: a group's id or a muscle's.
fn worked(said: &str, groups: &MuscleGroups) -> Result<String, String> {
    let plain = |text: &str| text.trim().to_lowercase().replace('_', " ");
    let named = |g: &&MuscleGroup| g.id == said || plain(&g.name) == plain(said);
    // A muscle's own id before a group of its name.
    if catalogue::muscle(said).is_some() {
        return Ok(said.into());
    }
    if let Some(g) = groups.iter().find(named) {
        return Ok(g.id.clone());
    }
    let found = edit::muscles_meant(said, groups)?;
    Ok(found.into_iter().next().unwrap_or_default())
}

/// The exercises `list_exercises` finds, a line each, or those of `keys`
/// whole.
pub(super) fn exercises(
    account: &Account,
    now: i64,
    arguments: &Value,
    mark: bool,
) -> Result<Value, String> {
    if let Some(keys) = strings(arguments, "keys").filter(|k| !k.is_empty()) {
        if keys.len() > MOST_WHOLE {
            return Err(format!("keys: at most {MOST_WHOLE} at a time"));
        }
        let each = keys.iter().map(|key| whole(account, now, key, mark));
        return Ok(json!({ "exercises": each.collect::<Result<Vec<_>, _>>()? }));
    }
    let (program, groups) = (&account.program, &account.muscle_groups);
    let text = |name: &str| {
        let given = arguments.get(name).and_then(Value::as_str);
        given.map(str::trim).unwrap_or_default().to_string()
    };
    let muscle = text("muscle");
    let wanted = Search {
        words: text("query"),
        muscle: if muscle.is_empty() {
            muscle
        } else {
            worked(&muscle, groups)?
        },
        equipment: equipment(arguments)?,
        region: String::new(),
        family: text("variations_of"),
    };
    if !wanted.family.is_empty() && !program.knows(&wanted.family) {
        return Err(format!(
            "no exercise has the key {:?}: find it by name with `query`",
            wanted.family
        ));
    }
    let limit = int(arguments, "limit", 20, 1, 100) as usize;
    let found = search(program, groups, &wanted);
    let shown = found.iter().take(limit);
    let mut out = json!({
        "found": found.len(),
        "shown": found.len().min(limit),
        "exercises": shown.map(|f| line(f.exercise, groups, f.variations, mark)).collect::<Vec<_>>(),
    });
    if found.is_empty() {
        out["note"] = json!(
            "nothing has all of that. Try fewer words, or `muscle` and `equipment` alone; if it \
             isn't there, add it (read_guide's exercises)"
        );
    }
    Ok(out)
}

/// How far behind its group a muscle is said to lag: this share of it.
const LAGS: f32 = 0.5;

/// get_muscles: how this week stands by group, with the muscles that got
/// something and those behind the rest of their group; with `all`, every
/// muscle of every group; with `group`, that one alone, whole, and what its
/// sets came from.
pub(super) fn standing(
    account: &Account,
    now: i64,
    group: Option<&str>,
    everything: bool,
    mark: bool,
) -> Result<Value, String> {
    if !account.program.small() {
        return Err(
            "this account counts by its programme's own muscles: get_program's `muscles`".into(),
        );
    }
    let groups = &account.muscle_groups;
    let view = View::new(account, now);
    let all = view
        .list_muscles(ListMusclesRequest {})
        .map_err(|e| e.to_string())?;
    let one = match group {
        None => None,
        Some(said) => {
            let plain = |text: &str| text.trim().to_lowercase();
            let named = |g: &&MuscleGroup| g.id == said || plain(&g.name) == plain(said);
            let found = groups.iter().find(named).ok_or_else(|| {
                let ids: Vec<&str> = groups.iter().map(|g| g.id.as_str()).collect();
                format!("no group is called {said:?}: {}", ids.join(", "))
            })?;
            Some(found.id.clone())
        }
    };
    let info = |id: &str| all.muscles.iter().find(|m| m.id == id);
    let mut shown = Vec::new();
    for g in groups
        .iter()
        .filter(|g| one.as_ref().is_none_or(|id| *id == g.id))
    {
        let got = view
            .get_muscle_group(GetMuscleGroupRequest { id: g.id.clone() })
            .map_err(|e| e.to_string())?;
        let (about, stands) = (
            got.group.unwrap_or_default(),
            got.standing.unwrap_or_default(),
        );
        let size = |id: &str| info(id).map_or(0, |m| m.size);
        let whole: i32 = g.muscles.iter().map(|id| size(id)).sum();
        let whole_group = everything || one.is_some();
        // Its small helpers are always behind: that says nothing.
        let main = g.main();
        let lags = |m: &MuscleStanding| {
            g.on_home && main.contains(&m.id) && m.completion < stands.completion * LAGS
        };
        let muscles: Vec<Value> = got
            .muscles
            .iter()
            .filter(|m| whole_group || m.sets > 0.0 || lags(m))
            .map(|m| {
                let mut out = json!({
                    "id": m.id,
                    "name": info(&m.id).map(|i| i.name.as_str()),
                    "sets": round(m.sets),
                    "done_percent": percent(m.completion),
                });
                if whole_group {
                    let share = size(&m.id) as f32 / whole.max(1) as f32;
                    out["share_percent"] = json!(percent(share));
                } else if lags(m) {
                    out["lags"] = json!(true);
                }
                if m.hours_left > 0 {
                    out["hours_left"] = json!(m.hours_left);
                }
                out
            })
            .collect();
        let mut out = json!({
            "id": g.id,
            "name": theirs(&g.name, mark && (!about.standard || about.changed)),
            "on_home": g.on_home,
            "target_sets": [about.target_low, about.target_high],
            "done_percent": percent(stands.completion),
        });
        if stands.hours_left > 0 {
            out["hours_left"] = json!(stands.hours_left);
        }
        if !muscles.is_empty() {
            out["muscles"] = json!(muscles);
        }
        if !about.standard {
            out["own"] = json!(true);
        }
        if one.is_some() {
            let from = got.from.iter().map(|s| {
                let name = account.program.exercise(&s.exercise);
                json!({
                    "exercise": s.exercise,
                    "name": name.map(|e| lift_name(&e.key, &e.name, mark)),
                    "sets_done": s.sets_done,
                    "counted": amounts(&s.counted),
                })
            });
            out["from"] = from.collect();
        }
        shown.push(out);
    }
    let mut out = json!({
        "week": "the last seven days",
        "groups": shown,
    });
    if one.is_none() && !everything {
        out["more"] = json!(
            "only muscles that got sets, and those that lag behind their group. `group` gives one group whole; `all`: true gives every muscle with its id"
        );
    }
    if everything {
        let outside = all.muscles.iter().filter(|m| m.groups.is_empty());
        let outside: Vec<Value> = outside
            .map(|m| json!({ "id": m.id, "name": m.name }))
            .collect();
        if !outside.is_empty() {
            out["muscles_in_no_group"] = json!(outside);
        }
    }
    Ok(out)
}

/// What a draft does to exercises and to the groups, for the answer that
/// carries it: each exercise it makes or changes as it will be, and the
/// groups it changes.
pub(super) fn effects(
    account: &Account,
    now: i64,
    drafted: &Drafted,
    mark: bool,
) -> Vec<(&'static str, Value)> {
    let mut out = Vec::new();
    if !account.program.small() {
        return out;
    }
    if !drafted.already_so.is_empty() {
        out.push(("already_so", json!(drafted.already_so)));
    }
    let groups = drafted.groups.as_ref().unwrap_or(&account.muscle_groups);
    let after = Program::parse(&drafted.doc).ok().filter(Program::small);
    let program = after.as_ref().unwrap_or(&account.program);
    if let Some(after) = &after {
        let view = View::new(account, now);
        let each: Vec<Value> = view
            .exercise_effects(after, groups, false)
            .iter()
            .map(|effect| effected(after, effect, mark))
            .collect();
        if !each.is_empty() {
            out.push(("exercises", json!(each)));
        }
    }
    if let Some(after) = &drafted.groups {
        let was = &account.muscle_groups;
        let changed = after.iter().filter(|g| was.get(&g.id) != Some(g));
        let mut each: Vec<Value> = changed
            .map(|g| {
                json!({
                    "id": g.id,
                    "name": theirs(&g.name, mark),
                    "on_home": g.on_home,
                    "target_sets": [g.band(program).0, g.band(program).1],
                    "muscles": g.muscles,
                    "is": if was.get(&g.id).is_some() { "changed" } else { "new" },
                })
            })
            .collect();
        let gone = was.iter().filter(|g| after.get(&g.id).is_none());
        each.extend(gone.map(|g| json!({ "id": g.id, "is": "removed" })));
        if each.is_empty() {
            let order: Vec<&str> = after.iter().map(|g| g.id.as_str()).collect();
            out.push(("muscle_groups_order", json!(order)));
        } else {
            out.push(("muscle_groups", json!(each)));
        }
    }
    out
}

fn effected(after: &Program, effect: &ExerciseEffect, mark: bool) -> Value {
    let now = effect.after.clone().unwrap_or_default();
    let mut out = json!({
        "key": now.key,
        "name": lift_name(&now.key, &now.name, mark),
        "is": if effect.before.is_some() { "changed" } else { "new" },
        "trains": amounts(&now.trains),
        "groups": amounts(&now.weights),
    });
    if !effect.similar.is_empty() {
        let each = effect.similar.iter().filter_map(|key| {
            let e = after.exercise(key)?;
            Some(json!({ "key": key, "name": lift_name(key, &e.name, mark) }))
        });
        out["already_there_and_like_it"] = each.collect();
    }
    if effect.changes_past {
        out["note"] = json!(
            "they have done this one: the sets already done count by the new amounts too, so past weeks' numbers move"
        );
    }
    out
}

/// `effects` said in an answer.
pub(super) fn said_with(out: &mut Value, effects: Vec<(&'static str, Value)>) {
    for (field, value) in effects {
        out[field] = value;
    }
}
