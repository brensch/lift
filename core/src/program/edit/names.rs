//! Names for what an edit means: a muscle by its plain name, and a whole
//! muscle group in place of its muscles, each written as the muscles' ids.
//! What an assistant's edit and the group ticks of the app's exercise page
//! both go through, so a group is only ever a quicker way to say its
//! muscles, and what is stored is the muscles.

use std::collections::BTreeMap;

use serde_json::{Map, Value};

use super::Seg;
use crate::muscles::{MuscleGroup, MuscleGroups};
use crate::program::catalogue::{self, Muscle};
use crate::program::{search, Kit};

/// The muscles `said` means: a muscle's id, a group's id or name, or a
/// muscle's plain or anatomical name; case aside, and spaces for
/// underscores. A name that only part of one matches is that one when no
/// other does.
pub fn muscles_meant(said: &str, groups: &MuscleGroups) -> Result<Vec<String>, String> {
    meant(said, groups, |g| g.muscles.clone())
}

/// The same for what an exercise works: a group is its main muscles.
pub fn muscles_worked(said: &str, groups: &MuscleGroups) -> Result<Vec<String>, String> {
    meant(said, groups, MuscleGroup::main)
}

fn meant(
    said: &str,
    groups: &MuscleGroups,
    of: impl Fn(&MuscleGroup) -> Vec<String>,
) -> Result<Vec<String>, String> {
    let plain = |text: &str| text.trim().to_lowercase().replace('_', " ");
    let wanted = plain(said);
    if wanted.is_empty() {
        return Err("a muscle or a group needs a name".into());
    }
    if let Some(m) = catalogue::muscle(said) {
        return Ok(vec![m.id.clone()]);
    }
    let one = |text: &str| text.trim_end_matches('s').to_string();
    let named = |g: &&MuscleGroup| [&g.name, &g.id].map(|n| plain(n)).contains(&wanted);
    let nearly = |g: &&MuscleGroup| {
        let names = [&g.name, &g.id].map(|n| one(&plain(n)));
        names.contains(&one(&wanted))
    };
    let group = groups
        .get(said)
        .or_else(|| groups.iter().find(named))
        .or_else(|| groups.iter().find(nearly));
    if let Some(g) = group {
        return Ok(of(g));
    }
    // By what it was called before, too.
    let names = |m: &Muscle| {
        let before = search::muscle_words(m).into_iter();
        let all = before.chain([m.id.as_str(), &m.name, &m.anatomical_name]);
        all.map(plain).collect::<Vec<_>>()
    };
    let exactly = |m: &&Muscle| names(m).contains(&wanted);
    let partly = |m: &&Muscle| {
        let words = |text: &String| wanted.split(' ').all(|w| text.contains(w));
        names(m).iter().any(words)
    };
    let all = catalogue::muscles().iter();
    let mut found: Vec<&Muscle> = all.clone().filter(exactly).collect();
    if found.is_empty() {
        found = all.filter(partly).collect();
    }
    match found[..] {
        [one] => Ok(vec![one.id.clone()]),
        [] if one(&wanted) == "shoulder" => {
            Err("\"shoulders\" are front_delts, side_delts and rear_delts: say which".into())
        }
        [] => {
            let muscles = catalogue::muscles().iter();
            let muscles = muscles.flat_map(|m| {
                let names = search::muscle_words(m).into_iter();
                let names = names.chain([m.name.as_str(), &m.anatomical_name]);
                names.map(|name| (m.id.as_str(), name))
            });
            let all = groups.iter().map(|g| (g.id.as_str(), g.name.as_str()));
            let meant = search::did_you_mean(said, all.chain(muscles));
            Err(format!(
                "no muscle or group is called {said:?}: {}get_muscles with `all` lists them, each with its id",
                meant.map_or(String::new(), |m| format!("{m} "))
            ))
        }
        _ => {
            let ids: Vec<&str> = found.iter().take(8).map(|m| m.id.as_str()).collect();
            Err(format!(
                "{said:?} could be {}: say which, by its id",
                ids.join(", ")
            ))
        }
    }
}

/// `trains` as given, by muscle: a group's amount is each of its main muscles',
/// and a muscle named itself has its own whatever its groups say.
pub fn trains_meant(
    given: &Map<String, Value>,
    groups: &MuscleGroups,
) -> Result<Map<String, Value>, String> {
    let mut by_group: BTreeMap<String, f64> = BTreeMap::new();
    let mut itself = Map::new();
    for (said, amount) in given {
        let number = amount
            .as_f64()
            .ok_or_else(|| format!("{said}: how much of a set, like 1, 0.5 or 0.25"))?;
        // Not worked at all: none of the group.
        let muscles = if number == 0.0 {
            muscles_meant(said, groups)?
        } else {
            muscles_worked(said, groups)?
        };
        if let [one] = &muscles[..] {
            itself.insert(one.clone(), amount.clone());
            continue;
        }
        for m in muscles {
            let most = by_group.entry(m).or_insert(0.0);
            *most = most.max(number);
        }
    }
    for (m, number) in by_group {
        itself.entry(m).or_insert_with(|| {
            // As it was written: a whole number stays one.
            if number.fract() == 0.0 {
                Value::from(number as i64)
            } else {
                Value::from(number)
            }
        });
    }
    // 0 says it isn't worked.
    itself.retain(|_, amount| amount.as_f64() != Some(0.0));
    Ok(itself)
}

/// [`trains_meant`], as an exercise holds it.
pub fn trained(
    given: &BTreeMap<String, f64>,
    groups: &MuscleGroups,
) -> Result<BTreeMap<String, f32>, String> {
    let given = given.iter().map(|(m, n)| (m.clone(), Value::from(*n)));
    let meant = trains_meant(&given.collect(), groups)?;
    let amounts = meant.into_iter();
    Ok(amounts
        .filter_map(|(m, n)| Some((m, n.as_f64()? as f32)))
        .collect())
}

fn field(seg: &Seg, name: &str) -> bool {
    matches!(seg, Seg::Field(f) if f == name)
}

/// `edits` with every muscle and group they name by a name written as ids,
/// and `weights` (what a programme called it before) as `trains`: what a
/// change keeps, so what it does doesn't move with the person's groups.
pub fn written_out(edits: &[Value], groups: &MuscleGroups) -> Result<Vec<Value>, (usize, String)> {
    let mut out = Vec::with_capacity(edits.len());
    for (index, edit) in edits.iter().enumerate() {
        out.extend(one_written_out(edit, groups).map_err(|e| (index, e))?);
    }
    Ok(out)
}

/// A kind of equipment as an exercise stores it: its `equipment` and `held`.
/// What isn't one is said with the kind it is.
fn equipment_known(value: &Value) -> Result<(Value, Value), String> {
    if let Some(kit) = value.as_str().and_then(Kit::from_word) {
        let (loads, held) = kit.stored();
        let held = serde_json::to_value(held).unwrap_or_default();
        return Ok((Kit::Of(loads).word().into(), held));
    }
    Err(format!(
        "equipment {value}: one of barbell, dumbbell, kettlebell, machine, cable, bodyweight, \
         band or other, by how it is loaded: a loose plate is a dumbbell, a sandbag other, an EZ bar, a trap bar or a \
         landmine a barbell, a sled a machine, rings bodyweight"
    ))
}

fn one_written_out(edit: &Value, groups: &MuscleGroups) -> Result<Vec<Value>, String> {
    let same = || Ok(vec![edit.clone()]);
    let op = ["set", "unset", "remove"]
        .into_iter()
        .find_map(|op| Some((op, edit.get(op)?.as_str()?)));
    let Some((op, path)) = op else {
        return same();
    };
    let Ok(segs) = super::parse_path(path) else {
        return same();
    };
    let with = |path: String, value: Option<Value>| {
        let mut made = Map::new();
        made.insert(op.to_string(), Value::String(path));
        if let Some(value) = value.or_else(|| edit.get("value").cloned()) {
            made.insert("value".into(), value);
        }
        Value::Object(made)
    };
    let object = |value: &Value| value.as_object().cloned();
    match &segs[..] {
        // A whole exercise, with what it works in it.
        [list, item] if field(list, "exercises") && op == "set" => {
            let Some(mut e) = edit.get("value").and_then(object) else {
                return same();
            };
            if let Some(equipment) = e.get("equipment").cloned().as_ref() {
                let (loads, held) = equipment_known(equipment)?;
                e.insert("equipment".into(), loads);
                if e.get("held").is_none() && held != "usual" {
                    e.insert("held".into(), held);
                }
            }
            let given = e
                .remove("weights")
                .filter(|w| !e.contains_key("trains") || *w != serde_json::json!({}))
                .or_else(|| e.remove("trains"));
            if let Some(given) = given {
                let given = given.as_object().cloned().unwrap_or_default();
                let trains = trains_meant(&given, groups)?;
                e.insert("trains".into(), Value::Object(trains));
            }
            let path = super::describe(&[list.clone(), item.clone()]);
            Ok(vec![with(path, Some(Value::Object(e)))])
        }
        [list, _, what] if field(list, "exercises") && field(what, "equipment") && op == "set" => {
            let (loads, held) = equipment_known(edit.get("value").unwrap_or(&Value::Null))?;
            let exercise = super::describe(&segs[..2]);
            Ok(vec![
                with(path.to_string(), Some(loads)),
                with(format!("{exercise}.held"), Some(held)),
            ])
        }
        // All it works.
        [list, item, what]
            if field(list, "exercises") && (field(what, "trains") || field(what, "weights")) =>
        {
            let path = format!("{}.trains", super::describe(&[list.clone(), item.clone()]));
            if op != "set" {
                return Ok(vec![with(path, None)]);
            }
            let given = edit.get("value").and_then(object).ok_or_else(|| {
                format!("{path}: an object, like {{\"quads\": 1, \"gluteus_maximus\": 0.5}}")
            })?;
            let trains = trains_meant(&given, groups)?;
            Ok(vec![with(path, Some(Value::Object(trains)))])
        }
        // One muscle it works, or a group's.
        [list, item, what, Seg::Field(said)]
            if field(list, "exercises") && (field(what, "trains") || field(what, "weights")) =>
        {
            let at = super::describe(&[list.clone(), item.clone()]);
            let none = edit.get("value").and_then(Value::as_f64) == Some(0.0);
            let muscles = if none || op != "set" {
                muscles_meant(said, groups)?
            } else {
                muscles_worked(said, groups)?
            };
            Ok(muscles
                .into_iter()
                .map(|m| {
                    let path = format!("{at}.trains.{m}");
                    if none {
                        serde_json::json!({ "unset": path })
                    } else {
                        with(path, None)
                    }
                })
                .collect())
        }
        // A whole group, with its muscles in it.
        [list, item] if field(list, "muscle_groups") && op == "set" => {
            let Some(mut g) = edit.get("value").and_then(object) else {
                return same();
            };
            if let Some(given) = g.get("muscles") {
                g.insert("muscles".into(), muscles_listed(given, groups)?);
            }
            let path = super::describe(&[list.clone(), item.clone()]);
            Ok(vec![with(path, Some(Value::Object(g)))])
        }
        [list, _, what] if field(list, "muscle_groups") && field(what, "muscles") => {
            let Some(given) = edit.get("value").filter(|_| op == "set") else {
                return same();
            };
            let muscles = muscles_listed(given, groups)?;
            Ok(vec![with(super::describe(&segs), Some(muscles))])
        }
        // One muscle put in a group, or taken out; a group's, all of them.
        [list, item, what, Seg::Named(said)]
            if field(list, "muscle_groups") && field(what, "muscles") =>
        {
            let at = super::describe(&[list.clone(), item.clone()]);
            Ok(muscles_meant(said, groups)?
                .into_iter()
                .map(|m| {
                    let path = format!("{at}.muscles[{m}]");
                    with(path, (op == "set").then_some(Value::String(m)))
                })
                .collect())
        }
        _ => same(),
    }
}

fn muscles_listed(given: &Value, groups: &MuscleGroups) -> Result<Value, String> {
    let list = given
        .as_array()
        .ok_or("muscles: a list of muscles' ids, like [\"soleus\"]")?;
    let mut out: Vec<String> = Vec::new();
    for said in list {
        let said = said.as_str().ok_or("muscles: each is an id, as text")?;
        for m in muscles_meant(said, groups)? {
            if !out.contains(&m) {
                out.push(m);
            }
        }
    }
    Ok(out.into())
}
