//! Exercises: every one there is to pick, one whole, found by what it is
//! called, made and changed.

use super::*;
use crate::muscles::{standard_groups, MuscleGroup};
use crate::pb::{
    EditProblem, EditProgramRequest, EditProgramResponse, ExerciseEffect, GetExerciseRequest,
    GetExerciseResponse, ListExercisesRequest, SearchExercisesRequest, SearchExercisesResponse,
};
use crate::program::search::{self, Search};
use crate::program::stored::StoredExercise;
use crate::program::{catalogue, EquipmentStyle, ExerciseDef, Kit};

/// How many exercises like one being made are named.
const SIMILAR: usize = 3;

/// An exercise as every screen shows it. What it counts for is said by the
/// app's own groups: "Push" is how the person looks at their week, not a
/// muscle a pec deck works.
pub fn exercise_info(program: &Program, e: &ExerciseDef) -> ExerciseInfo {
    let weights = |of: Vec<(String, f32)>| {
        let each = of.into_iter();
        each.map(|(muscle, sets)| MuscleWeight { muscle, sets })
            .collect::<Vec<_>>()
    };
    let small = program.small();
    let by_group = |(g, sets): (&MuscleGroup, f32)| (g.id.clone(), sets);
    ExerciseInfo {
        key: e.key.clone(),
        name: e.name.clone(),
        short_name: e.short_name.clone(),
        equipment: e.equipment.to_proto() as i32,
        shown_as: e.shown_as().to_proto() as i32,
        description: e.description.clone(),
        form: if small {
            e.form.clone()
        } else {
            crate::program::form(e).to_string()
        },
        weights: weights(if small {
            standard_groups()
                .credits(&e.trains)
                .into_iter()
                .map(by_group)
                .collect()
        } else {
            program.weights(&e.key)
        }),
        trains: if small {
            weights(program::amounts(&e.trains))
        } else {
            Vec::new()
        },
        measure: e.measure.to_proto() as i32,
        per_side: e.per_side,
        builtin: if small {
            e.builtin
        } else {
            Program::builtin_before().knows(&e.key)
        },
        one_dumbbell: e.equipment == EquipmentStyle::Dumbbell && e.one_dumbbell,
        unsorted: e.unsorted,
        may_be: if e.unsorted {
            let likely = crate::import::likely(program, &e.name, e.measure).into_iter();
            likely.map(|e| e.key.clone()).collect()
        } else {
            Vec::new()
        },
        easier: e.easier.clone(),
        harder: e.harder.clone(),
        variation_of: family_of(program, e).unwrap_or_default().to_string(),
        variations: if small && e.builtin {
            search::variations()
                .get(e.key.as_str())
                .copied()
                .unwrap_or(0) as i32
        } else {
            0
        },
        changed: changed_fields(e),
        last_done_ms: 0,
        removable: false,
        twin: twin(program, e).unwrap_or_default().to_string(),
    }
}

/// The exercise called what `e` is, or of its key: the app's, of one of the
/// person's own; theirs, of one of the app's.
pub fn twin<'a>(program: &'a Program, e: &'a ExerciseDef) -> Option<&'a str> {
    if !program.small() {
        return None;
    }
    let first = |name: &str| name.chars().next().map(|c| c.to_ascii_lowercase());
    let letter = first(&e.name);
    let named = |o: &&ExerciseDef| {
        o.key != e.key && first(&o.name) == letter && program::same_name(&o.name, &e.name)
    };
    let own = || {
        let own = program.exercises.iter().filter(|o| !o.builtin);
        own.clone().find(named)
    };
    if !e.builtin && catalogue::exercise(&e.key).is_some() {
        return Some(&e.key);
    }
    let found = if e.builtin {
        own()
    } else {
        catalogue::exercises().iter().find(named)
    };
    found.map(|o| o.key.as_str())
}

/// The exercise `e` is a variation of.
fn family_of(program: &Program, e: &ExerciseDef) -> Option<&'static str> {
    let of = catalogue::variation_of(&e.key);
    of.filter(|_| e.builtin && program.small())
}

/// The fields of a built-in exercise that aren't as the app has them.
fn changed_fields(e: &ExerciseDef) -> Vec<String> {
    let Some(apps) = catalogue::exercise(&e.key).filter(|_| e.builtin) else {
        return Vec::new();
    };
    let changes = serde_json::to_value(StoredExercise::between(apps, e));
    let fields = changes.ok().and_then(|v| v.as_object().cloned());
    let named = fields.into_iter().flatten().map(|(field, _)| field);
    named
        .filter(|f| f != "key" && f != "builtin" && f != "held")
        .collect()
}

impl<'a> View<'a> {
    fn info(&self, e: &ExerciseDef) -> ExerciseInfo {
        exercise_info(self.program(), e)
    }

    /// When each exercise was last done.
    fn last_done(&self) -> FastMap<&'a str, i64> {
        let mut out: FastMap<&str, i64> = FastMap::default();
        for r in &self.account.workouts {
            let done = crate::history::done_set_ids(&r.completed_sets);
            for set in r.proposed_sets.iter().filter(|s| s.is_working()) {
                if done.contains(&set.id) {
                    let at = out.entry(&set.exercise).or_insert(0);
                    *at = (*at).max(r.workout.started_at_ms);
                }
            }
        }
        out
    }

    /// Every exercise there is to pick, and the plates.
    pub fn list_exercises(&self) -> ListExercisesResponse {
        self.exercises_listed(false)
    }

    pub fn list_exercises_as(
        &self,
        req: ListExercisesRequest,
    ) -> Result<ListExercisesResponse, CoreError> {
        Ok(self.exercises_listed(req.light))
    }

    fn exercises_listed(&self, light: bool) -> ListExercisesResponse {
        let program = self.program();
        let plates = &program.equipment.plates;
        let last_done = self.last_done();
        let exercises = program.all_exercises().into_iter().map(|e| {
            let mut info = self.info(e);
            info.last_done_ms = last_done.get(e.key.as_str()).copied().unwrap_or(0);
            if light {
                info.description.clear();
                info.form.clear();
            }
            info
        });
        ListExercisesResponse {
            exercises: exercises.collect(),
            lb: Some(PlateProfile {
                bar: plates.bar.lb,
                plates: plates.lb.clone(),
            }),
            kg: Some(PlateProfile {
                bar: plates.bar.kg,
                plates: plates.kg.clone(),
            }),
            muscles: muscle_infos(program, &self.account.muscle_groups),
            small_muscles: program.small(),
        }
    }

    pub fn search_exercises(
        &self,
        req: SearchExercisesRequest,
    ) -> Result<SearchExercisesResponse, CoreError> {
        let wanted = Search {
            words: req.query,
            muscle: req.muscle,
            equipment: req
                .equipment
                .iter()
                .filter_map(|kind| Kit::from_proto(*kind))
                .collect(),
            region: req.region,
            family: req.family,
            short_of: req
                .short_of
                .into_iter()
                .map(|w| (w.muscle, w.sets))
                .collect(),
        };
        let found = search::search(self.program(), &self.account.muscle_groups, &wanted);
        Ok(SearchExercisesResponse {
            near: found.iter().any(|f| f.near),
            keys: found.iter().map(|f| f.exercise.key.clone()).collect(),
        })
    }

    pub fn get_exercise(&self, req: GetExerciseRequest) -> Result<GetExerciseResponse, CoreError> {
        let program = self.program();
        let e = program
            .exercise(&req.key)
            .ok_or_else(|| CoreError::NotFound(format!("no exercise {:?}", req.key)))?;
        let mut info = self.info(e);
        info.last_done_ms = self.last_done().get(e.key.as_str()).copied().unwrap_or(0);
        let in_workout = |w: &WorkoutDef| w.exercises.contains(&e.key);
        info.removable = !e.builtin
            && !self.account.exercises_used().contains(&e.key)
            && !program.workouts.iter().any(in_workout);
        let apps = catalogue::exercise(&e.key).filter(|apps| e.builtin && *apps != e);
        let family = if e.builtin && program.small() {
            family(&e.key)
        } else {
            Vec::new()
        };
        Ok(GetExerciseResponse {
            exercise: Some(info),
            app: apps.map(|apps| self.info(apps)),
            family,
            other_ways: if program.small() {
                search::other_ways(program, &e.key)
            } else {
                Vec::new()
            },
        })
    }

    /// What `after` makes of each exercise it makes or changes, but for its
    /// settings, which are how the programme does it.
    pub fn exercise_effects(&self, after: &Program, settings_too: bool) -> Vec<ExerciseEffect> {
        let now = self.program();
        let used = self.account.exercises_used();
        let mut keys: Vec<&String> = after.exercises.iter().map(|e| &e.key).collect();
        let put_back = now.exercises.iter().map(|e| &e.key);
        keys.extend(put_back.filter(|key| after.exercises.get(key).is_none()));
        let mut out = Vec::new();
        for key in keys {
            let Some(then) = after.exercise(key) else {
                continue;
            };
            let was = now.exercise(key).filter(|was| was.builtin == then.builtin);
            let same = was.is_some_and(|was| {
                *was == *then
                    || !settings_too
                        && ExerciseDef {
                            settings: then.settings.clone(),
                            ..was.clone()
                        } == *then
            });
            if same {
                continue;
            }
            let similar = if was.is_none() {
                search::similar(now, then, SIMILAR)
            } else {
                Vec::new()
            };
            out.push(ExerciseEffect {
                before: was.map(|e| exercise_info(now, e)),
                after: Some(exercise_info(after, then)),
                similar: similar.iter().map(|e| e.key.clone()).collect(),
                changes_past: was.is_some_and(|w| w.trains != then.trains) && used.contains(key),
            });
        }
        out
    }

    /// Each exercise a change makes or changes, as a step of its own.
    pub(super) fn exercise_steps(&self, after: &Program) -> Vec<ChangeStep> {
        let effects = self.exercise_effects(after, false);
        let taken = names_taken(self.program(), after);
        let steps = effects.into_iter().map(|effect| {
            let now = effect.after.clone().unwrap_or_default();
            let other = taken.iter().find(|(e, _)| e.key == now.key);
            let caution = other.map_or("", |_| "name_taken");
            ChangeStep {
                caution: caution.into(),
                other: other.map_or(String::new(), |(_, other)| other.key.clone()),
                kind: "exercise".into(),
                exercise: now.key.clone(),
                lines: vec![self.effect_line(after, &effect)],
                exercise_effect: Some(effect),
                ..Default::default()
            }
        });
        let gone = self
            .program()
            .exercises
            .iter()
            .filter(|e| !e.builtin && after.exercises.get(&e.key).is_none());
        steps
            .chain(gone.map(|e| ChangeStep {
                kind: "exercise".into(),
                exercise: e.key.clone(),
                lines: vec![format!("{}: exercise removed", e.name)],
                exercise_effect: Some(ExerciseEffect {
                    before: Some(self.info(e)),
                    ..Default::default()
                }),
                ..Default::default()
            }))
            .collect()
    }

    fn effect_line(&self, after: &Program, effect: &ExerciseEffect) -> String {
        let now = effect.after.clone().unwrap_or_default();
        let Some(was) = &effect.before else {
            let works = works_words(&now.trains);
            let settings = after.resolve(&now.key, Default::default());
            let sets = super::set_words::settings_words(after, &now.key, &settings);
            let mut out = format!("{}: new exercise. {works}. {}", now.name, sets.join(", "));
            let held = |w: &crate::program::WorkoutDef| w.exercises.contains(&now.key);
            if !after.workouts.iter().any(held) {
                out.push_str(". In no workout yet");
            }
            return out;
        };
        let mut words = Vec::new();
        if was.name != now.name {
            words.push(format!("was {}", was.name));
        }
        if was.trains != now.trains {
            words.extend(moved_words(&was.trains, &now.trains));
        }
        if was.form != now.form || was.description != now.description {
            words.push("its form cues".into());
        }
        if words.is_empty() {
            words.push("details changed".into());
        }
        let mut out = format!(
            "{}: exercise changed. {}",
            now.name,
            capital(&words.join("; "))
        );
        if effect.changes_past {
            out.push_str(". Past weeks count differently too");
            let settings = |p: &Program| p.exercise(&now.key).map(|e| e.settings.clone());
            if was.measure == now.measure && settings(after) == settings(self.program()) {
                out.push_str(". Your weights and reps stay the same");
            }
        }
        out
    }

    /// What a change does to the groups, as one step.
    pub(super) fn groups_step(&self, after: &Program, groups: &MuscleGroups) -> ChangeStep {
        let now = &self.account.muscle_groups;
        let mut lines = Vec::new();
        for g in groups.iter() {
            let names = |ids: &[String]| -> String {
                let ids: Vec<&str> = ids.iter().map(String::as_str).collect();
                let mut others = standard_groups().clone();
                others.0.retain(|other| other.id != g.id);
                listed(&names_of(&ids, &others, false))
            };
            let Some(was) = now.get(&g.id) else {
                let holds = names(&g.muscles);
                lines.push(format!(
                    "{}: new muscle group. {}. {}; {}",
                    g.name,
                    capital(&holds),
                    sets_a_week(g.band(after)),
                    aimed_for(g.on_home),
                ));
                continue;
            };
            let missing = |from: &MuscleGroup, of: &MuscleGroup| -> Vec<String> {
                let not_there = of.muscles.iter().filter(|m| !from.holds(m));
                not_there.cloned().collect()
            };
            let (added, removed) = (missing(was, g), missing(g, was));
            let mut words = Vec::new();
            if was.name != g.name {
                words.push(format!("was {}", was.name));
            }
            if !added.is_empty() {
                words.push(format!("adds {}", names(&added)));
            }
            if !removed.is_empty() {
                words.push(format!("takes out {}", names(&removed)));
            }
            if was.band(self.program()) != g.band(after) {
                words.push(sets_a_week(g.band(after)));
            }
            if was.on_home != g.on_home {
                words.push(aimed_for(g.on_home).into());
            }
            if !words.is_empty() {
                lines.push(format!(
                    "{}: muscle group changed. {}",
                    g.name,
                    capital(&words.join("; "))
                ));
            }
        }
        for g in now.iter().filter(|g| groups.get(&g.id).is_none()) {
            lines.push(format!("{}: muscle group removed", g.name));
        }
        if lines.is_empty() {
            lines.push("Muscle groups: In another order".into());
        }
        ChangeStep {
            kind: "muscle_groups".into(),
            lines,
            groups_before: group_protos(self.program(), now),
            groups_after: group_protos(after, groups),
            ..Default::default()
        }
    }

    /// What is wrong with making `after` of the programme that its own
    /// checks don't say: an exercise called what another is.
    pub fn exercise_problems(&self, after: &Program) -> Vec<Problem> {
        if !after.small() {
            return Vec::new();
        }
        names_taken(self.program(), after)
            .into_iter()
            .map(|(e, other)| Problem {
                path: format!("exercises[{}].name", e.key),
                message: format!(
                    "{:?} is already the name of exercises[{}]: use that one, or call yours \
                     something else",
                    e.name, other.key
                ),
                error: true,
            })
            .collect()
    }

    fn edit_problem(&self, p: &Problem, after: Option<&Program>) -> EditProblem {
        let path = p.path.as_str();
        let taken = after
            .map(|after| names_taken(self.program(), after))
            .unwrap_or_default();
        let clash = taken
            .iter()
            .find(|(e, _)| path == format!("exercises[{}].name", e.key));
        // The key of an exercise to make, taken by one of the app's.
        let apps = p.message.contains(": the app has ");
        let key = path
            .strip_prefix("exercises[")
            .and_then(|p| p.split_once(']'));
        let code = if apps || clash.is_some() || p.message.starts_with("another group is called") {
            "name_taken"
        } else if path.ends_with(".name") || path.ends_with(".short_name") {
            "name"
        } else if path.starts_with("exercises[") && path.ends_with(".trains") {
            "no_muscles"
        } else if path.starts_with("muscle_groups[") && p.message.starts_with("a group holds") {
            "group_empty"
        } else if p.message.contains("no muscle") {
            "not_a_muscle"
        } else if p.message.contains("has history") {
            "has_history"
        } else {
            ""
        };
        EditProblem {
            path: p.path.clone(),
            message: p.message.clone(),
            error: p.error,
            code: code.into(),
            other: match (clash, key) {
                (Some((_, other)), _) => other.key.clone(),
                (None, Some((key, _))) if apps => key.to_string(),
                _ => String::new(),
            },
        }
    }
}

/// Names in a sentence: "upper chest, front delts and triceps".
/// Whether they aim for a group: Last 7 days shows it, and the next workout
/// is picked for it.
fn aimed_for(on_home: bool) -> &'static str {
    if on_home {
        "you aim for it"
    } else {
        "not aimed for"
    }
}

/// `text` as a sentence begins.
fn capital(text: &str) -> String {
    let mut letters = text.chars();
    let first = letters.next().into_iter().flat_map(char::to_uppercase);
    first.chain(letters).collect()
}

fn listed(names: &[String]) -> String {
    match names {
        [] => String::new(),
        [one] => one.clone(),
        [first @ .., last] => format!("{} and {last}", first.join(", ")),
    }
}

/// Heads of one muscle said as one: "Triceps outer and deep heads".
fn heads_together<'a>(names: impl Iterator<Item = &'a str>) -> Vec<String> {
    let mut out: Vec<(Option<&str>, Vec<&str>)> = Vec::new();
    for name in names {
        let head = name
            .strip_suffix(" head")
            .and_then(|name| name.rsplit_once(' '));
        let (of, which) = head.map_or((None, name), |(of, which)| (Some(of), which));
        match out.iter_mut().find(|(o, _)| o.is_some() && *o == of) {
            Some((_, all)) => all.push(which),
            None => out.push((of, vec![which])),
        }
    }
    let said = out.into_iter().map(|(of, which)| match (of, &which[..]) {
        (None, _) => which.concat(),
        (Some(of), [one]) => format!("{of} {one} head"),
        (Some(of), _) => {
            let which: Vec<String> = which.iter().map(ToString::to_string).collect();
            format!("{of} {} heads", listed(&which))
        }
    });
    said.collect()
}

/// The names of `muscles`, one of the app's `groups`' in place of those of it where
/// they are all there (`main`: all it stands for of an exercise); in a
/// sentence, so not capitals (but "TFL").
fn names_of(muscles: &[&str], groups: &MuscleGroups, main: bool) -> Vec<String> {
    let mut left: Vec<&str> = muscles.to_vec();
    let mut out = Vec::new();
    for g in groups.iter() {
        let of = if main { g.main() } else { g.muscles.clone() };
        if of.len() > 1 && of.iter().all(|m| left.contains(&m.as_str())) {
            left.retain(|m| !g.holds(m));
            out.push(g.name.clone());
        }
    }
    let named = left.iter().filter_map(|id| catalogue::muscle(id));
    out.extend(heads_together(named.map(|m| m.name.as_str())));
    let inside = |name: String| {
        // Among others, "Finger flexors, deep" would read as two.
        let name = match name.split_once(", ") {
            Some((of, which)) => {
                let which = which.replace(" (", ", ").replace(')', "");
                format!("{of} ({which})")
            }
            None => name,
        };
        let mut letters = name.chars();
        match (letters.next(), letters.clone().next()) {
            (Some(first), Some(second)) if !second.is_uppercase() => {
                first.to_lowercase().chain(letters).collect()
            }
            _ => name,
        }
    };
    out.into_iter().map(inside).collect()
}

/// How much of a set, as the exercise page's choices are called.
fn amount_word(amount: f32) -> String {
    if amount == 1.0 {
        "main".into()
    } else if amount == 0.5 {
        "helps".into()
    } else if amount == 0.25 {
        "a bit".into()
    } else {
        format!("{amount} of a set")
    }
}

/// What an exercise works, for the person: "Main: upper chest. Helps: front
/// delts and triceps. A bit: 3 more".
fn works_words(trains: &[MuscleWeight]) -> String {
    let mut amounts: Vec<f32> = trains.iter().map(|w| w.sets).collect();
    amounts.sort_by(|a, b| b.total_cmp(a));
    amounts.dedup();
    let mut out: Vec<String> = Vec::new();
    for amount in amounts {
        let at = trains.iter().filter(|w| w.sets == amount);
        let at: Vec<&str> = at.map(|w| w.muscle.as_str()).collect();
        let names = names_of(&at, standard_groups(), true);
        let said = if amount < 0.5 && !out.is_empty() && names.len() > 2 {
            format!("{} more", names.len())
        } else {
            listed(&names)
        };
        let mut word = amount_word(amount);
        if let Some(first) = word.get_mut(..1) {
            first.make_ascii_uppercase();
        }
        out.push(format!("{word}: {said}"));
    }
    if out.is_empty() {
        return "Counts for no muscle".into();
    }
    out.join(". ")
}

/// What moves of what an exercise works, for the person: "triceps from
/// helps to a bit", "triceps long head no longer counted", "forearms now a
/// bit".
/// Muscles that move alike are said together, the most worked first.
fn moved_words(was: &[MuscleWeight], now: &[MuscleWeight]) -> Vec<String> {
    let of = |all: &[MuscleWeight], id: &str| {
        let found = all.iter().find(|w| w.muscle == id);
        found.map_or(0.0, |w| w.sets)
    };
    let mut moves: Vec<((f32, f32), Vec<&str>)> = Vec::new();
    for w in now.iter().chain(was) {
        let id = w.muscle.as_str();
        let moved = (of(was, id), of(now, id));
        if moved.0 == moved.1 || moves.iter().any(|(_, ids)| ids.contains(&id)) {
            continue;
        }
        match moves.iter_mut().find(|(m, _)| *m == moved) {
            Some((_, ids)) => ids.push(id),
            None => moves.push((moved, vec![id])),
        }
    }
    moves.sort_by(|(a, _), (b, _)| b.1.total_cmp(&a.1).then(b.0.total_cmp(&a.0)));
    let said = moves.iter().map(|((from, to), ids)| {
        let names = listed(&names_of(ids, standard_groups(), true));
        if *from == 0.0 {
            format!("{names} now {}", amount_word(*to))
        } else if *to == 0.0 {
            format!("{names} no longer counted")
        } else {
            format!(
                "{names} from {} to {}",
                amount_word(*from),
                amount_word(*to)
            )
        }
    });
    said.collect()
}

/// "10–20 sets a week for each muscle", or "8 sets a week for each
/// muscle" where both are the same: the target is each one's, not theirs
/// together.
fn sets_a_week((low, high): (i32, i32)) -> String {
    if low == high {
        format!("{low} sets a week for each muscle")
    } else {
        format!("{low}–{high} sets a week for each muscle")
    }
}

/// Each exercise of `after` that is new or renamed since `before` and is
/// called what another is, with that one.
fn names_taken<'p>(
    before: &Program,
    after: &'p Program,
) -> Vec<(&'p ExerciseDef, &'p ExerciseDef)> {
    let named: Vec<&ExerciseDef> = after
        .exercises
        .iter()
        .filter(|e| {
            let was = before
                .exercise(&e.key)
                .filter(|was| was.builtin == e.builtin);
            !e.unsorted && was.is_none_or(|was| !program::same_name(&was.name, &e.name))
        })
        .collect();
    if named.is_empty() {
        return Vec::new();
    }
    let changed = |key: &str| after.exercises.get(key);
    let apps = catalogue::exercises().iter();
    let mut others: Vec<&ExerciseDef> = apps.map(|e| changed(&e.key).unwrap_or(e)).collect();
    others.extend(after.exercises.iter().filter(|e| !e.builtin));
    named
        .into_iter()
        .filter_map(|e| {
            let is_it = |o: &&&ExerciseDef| o.key != e.key && program::same_name(&o.name, &e.name);
            others.iter().find(is_it).map(|other| (e, *other))
        })
        .collect()
}

/// A built-in exercise's family by key, its base first.
fn family(key: &str) -> Vec<String> {
    let base = catalogue::variation_of(key).unwrap_or(key);
    let of_it = catalogue::exercises()
        .iter()
        .filter(|e| catalogue::variation_of(&e.key) == Some(base));
    std::iter::once(base.to_string())
        .chain(of_it.map(|e| e.key.clone()))
        .filter(|k| k != key)
        .collect()
}

impl<'a> Call<'a> {
    /// Edits to exercises, muscle groups and the programme, made at once: the
    /// app's own way to do what an assistant asks for. With `check`, nothing
    /// is recorded, and the answer says what would be.
    pub fn edit_program(
        &mut self,
        req: EditProgramRequest,
    ) -> Result<EditProgramResponse, CoreError> {
        let small = self.account.program.small();
        if !small {
            return Err(CoreError::FailedPrecondition(
                "Small muscles aren't counted yet".into(),
            ));
        }
        let edits: Vec<serde_json::Value> = req
            .edits_json
            .iter()
            .map(|json| serde_json::from_str(json))
            .collect::<Result<_, _>>()
            .map_err(|e| CoreError::InvalidArgument(format!("an edit isn't JSON: {e}")))?;
        let view = self.view();
        let made = program::edit::apply_all(view.program(), &self.account.muscle_groups, &edits);
        let (doc, groups) = match made {
            Ok(made) => made,
            Err(e) => {
                let problem = Problem {
                    path: e.path,
                    message: e.message,
                    error: true,
                };
                return Ok(EditProgramResponse {
                    problems: vec![view.edit_problem(&problem, None)],
                    ..Default::default()
                });
            }
        };
        let (program, mut problems) = program::validate_for(&doc.to_string(), small);
        let mut out = EditProgramResponse::default();
        if let Some(program) = &program {
            problems.extend(view.exercise_problems(program));
            problems.extend(as_set(self.account, program, self.now_ms));
            out.exercises = view.exercise_effects(program, true);
            if groups != self.account.muscle_groups {
                out.groups = group_protos(program, &groups);
            }
        }
        out.problems = problems
            .iter()
            .map(|p| view.edit_problem(p, program.as_ref()))
            .collect();
        let refused = problems.iter().any(|p| p.error);
        if let Some(program) = program.filter(|_| !refused && !req.check) {
            self.all_or_none(|call| call.record_edited(program, Some(groups), AUTHOR_APP, ""))?;
            out.saved = true;
        }
        Ok(out)
    }
}
