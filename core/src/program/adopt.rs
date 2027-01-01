//! One account's programme made another's: what `set_program` starts from
//! when it is given someone else's programme, or a draft made for someone
//! else. The target keeps what is its own: every lift its history (and its
//! hand-set weights) names, its own key for a lift both have by another
//! key, and its workouts' ids where a workout is the same by name, so its
//! finished workouts still name theirs.

use std::collections::BTreeSet;

use super::{same_name, ExerciseDef, Program, STRAIGHT};
use crate::account::Account;

/// `source` as `target`'s programme. Hand-set weights are the account's,
/// not the programme's, and stay as they are; phases restart when it is
/// set (`Call::record_program`).
pub fn adopt(source: &Program, target: &Account) -> Program {
    let mine = &target.program;
    let mut program = source.clone();
    // The bar is the one in the target's gym.
    program.equipment.plates.bar = mine.equipment.plates.bar;
    // A lift the target has by another key (the same name): the target's
    // key, so its history is this lift's.
    let source_keys: BTreeSet<String> = source.exercises.iter().map(|e| e.key.clone()).collect();
    let renames: Vec<(String, String)> = source
        .exercises
        .iter()
        .filter(|e| !mine.knows(&e.key))
        .filter_map(|e| {
            mine.exercises
                .iter()
                .find(|m| same_name(&m.name, &e.name) && !source_keys.contains(&m.key))
                .map(|m| (e.key.clone(), m.key.clone()))
        })
        .collect();
    for (from, to) in &renames {
        rename_lift(&mut program, from, to);
    }
    // A workout the target has by name keeps the target's id; one whose id
    // the target uses for another workout takes a new one, so no finished
    // workout comes to name a different workout.
    let taken: BTreeSet<String> = mine.workouts.iter().map(|w| w.id.clone()).collect();
    let mut ids: Vec<(String, String)> = Vec::new();
    let mut used: BTreeSet<String> = BTreeSet::new();
    for w in &program.workouts {
        let id = match mine.workouts.iter().find(|m| same_name(&m.name, &w.name)) {
            Some(m) => m.id.clone(),
            None if taken.contains(&w.id) => (1..)
                .map(|n| format!("{}_{n}", w.id))
                .find(|id| {
                    !taken.contains(id)
                        && !used.contains(id)
                        && !source.workouts.iter().any(|s| &s.id == id)
                })
                .expect("an unused id"),
            None => w.id.clone(),
        };
        used.insert(id.clone());
        ids.push((w.id.clone(), id));
    }
    for (w, (_, id)) in program.workouts.iter_mut().zip(&ids) {
        w.id = id.clone();
    }
    for day in program.schedule.values_mut() {
        if let Some((_, id)) = ids.iter().find(|(from, _)| from == day) {
            *day = id.clone();
        }
    }
    if mine.small() {
        if !program.small() {
            program = super::before::converted(&program, &program).program;
        }
        return under_rules_of(&program, mine);
    }
    keep_lifts(&mut program, mine, target.exercises_used());
    program
}

/// `rules` as the programme of someone with `mine`: how each lift is done
/// (its settings) is the rules', and what an exercise is stays theirs, as do
/// all their own exercises. `rules`' own ones come along.
pub fn under_rules_of(rules: &Program, mine: &Program) -> Program {
    let settings_of = |e: &ExerciseDef| {
        let theirs = rules.exercise(&e.key).filter(|r| r.builtin == e.builtin);
        theirs.map(|r| r.settings.clone()).unwrap_or_default()
    };
    let mut exercises: Vec<ExerciseDef> = mine
        .exercises
        .iter()
        .map(|e| ExerciseDef {
            settings: settings_of(e),
            ..e.clone()
        })
        .collect();
    for e in rules.exercises.iter() {
        if mine.exercises.get(&e.key).is_some() {
            continue;
        }
        exercises.push(match super::catalogue::exercise(&e.key) {
            Some(apps) if e.builtin => ExerciseDef {
                settings: e.settings.clone(),
                ..apps.clone()
            },
            _ => e.clone(),
        });
    }
    exercises.retain(|e| super::catalogue::exercise(&e.key) != Some(e));
    let mut program = rules.clone();
    program.exercises = exercises.into();
    // How long each muscle takes is their body's, not the plan's.
    program.recovery = mine.recovery.clone();
    keep_lifts(&mut program, mine, []);
    program
}

/// `program`, keeping every lift in `keep` it doesn't have as `from`
/// defines it (its settings left to `program`'s rules, any muscle it trains
/// that `program` lacks taken too), and with a workout's own way naming a
/// scheme `program` doesn't have laid out straight. What going back to
/// other rules (`reset_program`) and taking another's programme (`adopt`)
/// both need, so that nothing the history names is lost.
pub fn keep_lifts(program: &mut Program, from: &Program, keep: impl IntoIterator<Item = String>) {
    for key in keep {
        if program.knows(&key) {
            continue;
        }
        let Some(def) = from.exercise(&key) else {
            continue;
        };
        for muscle in def.weights.keys() {
            if program.muscle(muscle).is_none() {
                if let Some(m) = from.muscle(muscle) {
                    program.muscles.push(m);
                }
            }
        }
        program.exercises.push(ExerciseDef {
            settings: Default::default(),
            ..def.clone()
        });
    }
    let schemes = program.schemes.clone();
    for settings in program
        .workouts
        .iter_mut()
        .flat_map(|w| w.lifts.values_mut())
    {
        if settings
            .scheme
            .as_deref()
            .is_some_and(|n| n != STRAIGHT && !schemes.contains_key(n))
        {
            settings.scheme = None;
        }
    }
}

/// Lift `from` called `to` everywhere the programme names it.
pub fn rename_lift(program: &mut Program, from: &str, to: &str) {
    let swap = |key: &mut String| {
        if key == from {
            *key = to.to_string();
        }
    };
    program
        .exercises
        .edit(|list| list.iter_mut().for_each(|e| swap(&mut e.key)));
    for w in &mut program.workouts {
        w.exercises.iter_mut().for_each(swap);
        for g in &mut w.groups {
            g.exercises.iter_mut().for_each(swap);
        }
        if let Some(settings) = w.lifts.remove(from) {
            w.lifts.insert(to.to_string(), settings);
        }
    }
    for phase in &mut program.phases {
        if let Some(settings) = phase.lifts.remove(from) {
            phase.lifts.insert(to.to_string(), settings);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::program::{ProgramRef, WorkoutDef};

    fn workout(id: &str, name: &str) -> WorkoutDef {
        WorkoutDef {
            id: id.into(),
            name: name.into(),
            exercises: vec!["squat".into()],
            rotation: true,
            notes: String::new(),
            groups: Vec::new(),
            lifts: Default::default(),
            settings: Default::default(),
        }
    }

    #[test]
    fn a_workout_keeps_the_targets_id_by_name_and_never_takes_anothers() {
        let builtin = Program::builtin();
        let target = Account {
            program: ProgramRef::new(
                builtin.with_workouts(vec![workout("a", "Legs"), workout("b", "Push")]),
            ),
            ..Default::default()
        };
        let mut source = builtin.with_workouts(vec![
            workout("x", "push"),
            workout("a", "Pull"),
            workout("c", "Arms"),
        ]);
        source
            .schedule
            .insert(crate::program::Weekday::ALL[0], "x".into());
        let adopted = adopt(&source, &target);
        let ids: Vec<&str> = adopted.workouts.iter().map(|w| w.id.as_str()).collect();
        assert_eq!(ids, ["b", "a_1", "c"]);
        assert_eq!(
            adopted.schedule.get(&crate::program::Weekday::ALL[0]),
            Some(&"b".to_string())
        );
    }
}
