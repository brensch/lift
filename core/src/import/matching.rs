//! Which of the account's lifts each of an export's exercises is: by its
//! name, the equipment its parenthesis names and what it measures; and,
//! for one that is none of them, a lift of its own to make, its muscles
//! guessed from its name. Nothing here knows any one app.

use std::collections::HashSet;

use super::Row;
use crate::pb::{ExerciseDraft, MuscleWeight};
use crate::program::{EquipmentStyle, ExerciseDef, Measure as LiftMeasure, Program};

/// An exercise's name in lowercase words, and the equipment its
/// parenthesis names: `Bench Press (Barbell)` is `bench press`, barbell.
pub(super) fn split_name(name: &str) -> (String, Option<Equip>) {
    let (base, equip) = match (name.find('('), name.rfind(')')) {
        (Some(open), Some(close)) if close > open => {
            (name[..open].to_string(), Some(&name[open + 1..close]))
        }
        _ => (name.to_string(), None),
    };
    (words(&base), equip.and_then(|e| equipment(&words(e))))
}

pub(super) fn words(text: &str) -> String {
    text.to_ascii_lowercase()
        .split(|c: char| !c.is_ascii_alphanumeric())
        .filter(|w| !w.is_empty())
        .collect::<Vec<_>>()
        .join(" ")
}

/// Equipment as the exports name it.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) enum Equip {
    Style(EquipmentStyle),
    /// Bodyweight with weight added (a belt, a vest).
    Weighted,
    /// Bodyweight with help (a band, a machine): its weights say nothing.
    Assisted,
}

pub(super) fn equipment(text: &str) -> Option<Equip> {
    let has = |w: &str| text.contains(w);
    Some(if has("assisted") {
        Equip::Assisted
    } else if has("weighted") {
        Equip::Weighted
    } else if has("smith") || has("machine") || has("plate loaded") || has("lever") {
        Equip::Style(EquipmentStyle::Machine)
    } else if has("cable") || has("band") {
        Equip::Style(EquipmentStyle::Cable)
    } else if has("dumbbell") || has("kettlebell") {
        Equip::Style(EquipmentStyle::Dumbbell)
    } else if has("barbell") || has("ez bar") || has("trap bar") || has("bar") {
        Equip::Style(EquipmentStyle::Barbell)
    } else if has("bodyweight") || has("body weight") {
        Equip::Style(EquipmentStyle::Bodyweight)
    } else {
        return None;
    })
}

/// The other apps' names for the built-in lifts: their words (without the
/// equipment), the equipment it must be (None: what the lift is, or none
/// named), and the lift.
pub(super) const ALIASES: &[(&str, Option<EquipmentStyle>, &str)] = {
    use EquipmentStyle::*;
    &[
        ("bench press", Some(Dumbbell), "dumbbell_bench_press"),
        ("bench press", None, "bench_press"),
        ("flat bench press", None, "bench_press"),
        (
            "incline bench press",
            Some(Dumbbell),
            "incline_dumbbell_press",
        ),
        ("incline bench press", None, "incline_bench_press"),
        ("incline press", Some(Dumbbell), "incline_dumbbell_press"),
        ("bench press close grip", None, "close_grip_bench_press"),
        ("close grip bench press", None, "close_grip_bench_press"),
        ("squat", None, "squat"),
        ("back squat", None, "squat"),
        ("full squat", None, "squat"),
        ("front squat", None, "front_squat"),
        ("goblet squat", None, "goblet_squat"),
        ("hack squat", None, "hack_squat"),
        ("sumo squat", None, "sumo_squat"),
        ("bulgarian split squat", None, "bulgarian_split_squat"),
        ("split squat", Some(Dumbbell), "bulgarian_split_squat"),
        ("deadlift", None, "deadlift"),
        ("conventional deadlift", None, "deadlift"),
        ("romanian deadlift", None, "romanian_deadlift"),
        ("sumo deadlift", None, "sumo_deadlift"),
        ("overhead press", Some(Dumbbell), "dumbbell_shoulder_press"),
        ("overhead press", None, "overhead_press"),
        ("shoulder press", Some(Dumbbell), "dumbbell_shoulder_press"),
        ("shoulder press", Some(Barbell), "overhead_press"),
        (
            "seated shoulder press",
            Some(Dumbbell),
            "dumbbell_shoulder_press",
        ),
        ("military press", None, "overhead_press"),
        ("strict military press", None, "overhead_press"),
        (
            "seated overhead press",
            Some(Dumbbell),
            "dumbbell_shoulder_press",
        ),
        ("strict press", None, "overhead_press"),
        ("arnold press", None, "arnold_press"),
        ("bent over row", Some(Dumbbell), "dumbbell_row"),
        ("bent over row", None, "barbell_row"),
        ("barbell row", None, "barbell_row"),
        ("bent over one arm row", None, "dumbbell_row"),
        ("dumbbell row", None, "dumbbell_row"),
        ("one arm row", Some(Dumbbell), "dumbbell_row"),
        ("pendlay row", None, "pendlay_row"),
        ("t bar row", None, "t_bar_row"),
        ("seated row", Some(Cable), "seated_cable_row"),
        ("seated cable row", None, "seated_cable_row"),
        ("seated cable row v grip", None, "seated_cable_row"),
        ("hip thrust", None, "hip_thrust"),
        ("single leg hip thrust", None, "single_leg_hip_thrust"),
        ("glute bridge", None, "glute_bridge"),
        ("lunge", None, "lunge"),
        ("walking lunge", None, "walking_lunge"),
        ("curtsy lunge", None, "curtsy_lunge"),
        ("step up", None, "step_up"),
        ("leg curl", None, "leg_curl"),
        ("lying leg curl", None, "leg_curl"),
        ("seated leg curl", None, "leg_curl"),
        ("leg press", None, "leg_press"),
        ("leg extension", None, "leg_extension"),
        ("chest fly", Some(Dumbbell), "dumbbell_fly"),
        ("chest fly", Some(Cable), "cable_fly"),
        ("chest fly", Some(Machine), "pec_deck"),
        ("dumbbell fly", None, "dumbbell_fly"),
        ("fly", Some(Dumbbell), "dumbbell_fly"),
        ("cable fly", None, "cable_fly"),
        ("cable crossover", None, "cable_fly"),
        ("cable fly crossovers", None, "cable_fly"),
        ("pec deck", None, "pec_deck"),
        ("butterfly", None, "pec_deck"),
        ("butterfly pec deck", None, "pec_deck"),
        ("chest press", Some(Machine), "machine_chest_press"),
        ("iso lateral chest press", None, "machine_chest_press"),
        ("push up", None, "push_up"),
        ("pushup", None, "push_up"),
        ("chest dip", None, "chest_dip"),
        ("dip", None, "chest_dip"),
        ("triceps dip", None, "tricep_dip"),
        ("tricep dip", None, "tricep_dip"),
        ("bench dip", None, "tricep_dip"),
        ("pull up", None, "pull_up"),
        ("pullup", None, "pull_up"),
        ("chin up", None, "chin_up"),
        ("chinup", None, "chin_up"),
        ("lat pulldown", None, "lat_pulldown"),
        ("lat pulldown cable", None, "lat_pulldown"),
        ("face pull", None, "face_pull"),
        ("shrug", None, "shrug"),
        ("back extension", None, "back_extension"),
        ("hyperextension", None, "back_extension"),
        ("lateral raise", None, "lateral_raise"),
        ("side lateral raise", None, "lateral_raise"),
        ("front raise", None, "front_raise"),
        ("reverse fly", Some(Dumbbell), "rear_delt_fly"),
        ("rear delt fly", None, "rear_delt_fly"),
        ("rear delt reverse fly", Some(Dumbbell), "rear_delt_fly"),
        ("upright row", None, "upright_row"),
        ("bicep curl", Some(Barbell), "barbell_curl"),
        ("bicep curl", Some(Dumbbell), "dumbbell_curl"),
        ("bicep curl", Some(Cable), "cable_curl"),
        ("biceps curl", Some(Barbell), "barbell_curl"),
        ("biceps curl", Some(Dumbbell), "dumbbell_curl"),
        ("biceps curl", Some(Cable), "cable_curl"),
        ("curl", Some(Barbell), "barbell_curl"),
        ("curl", Some(Dumbbell), "dumbbell_curl"),
        ("ez bar curl", None, "barbell_curl"),
        ("barbell curl", None, "barbell_curl"),
        ("dumbbell curl", None, "dumbbell_curl"),
        ("cable curl", None, "cable_curl"),
        ("hammer curl", None, "hammer_curl"),
        ("preacher curl", None, "preacher_curl"),
        ("concentration curl", None, "concentration_curl"),
        ("triceps pushdown", None, "tricep_pushdown"),
        ("tricep pushdown", None, "tricep_pushdown"),
        ("triceps rope pushdown", None, "tricep_pushdown"),
        (
            "triceps pushdown cable straight bar",
            None,
            "tricep_pushdown",
        ),
        (
            "triceps extension",
            Some(Dumbbell),
            "overhead_tricep_extension",
        ),
        (
            "overhead triceps extension",
            None,
            "overhead_tricep_extension",
        ),
        (
            "overhead tricep extension",
            None,
            "overhead_tricep_extension",
        ),
        ("skullcrusher", None, "skull_crusher"),
        ("skull crusher", None, "skull_crusher"),
        ("lying triceps extension", Some(Barbell), "skull_crusher"),
        ("triceps kickback", None, "tricep_kickback"),
        ("tricep kickback", None, "tricep_kickback"),
        ("calf raise", Some(Dumbbell), "calf_raise"),
        ("standing calf raise", Some(Dumbbell), "calf_raise"),
        ("seated calf raise", None, "seated_calf_raise"),
        ("nordic hamstring curl", None, "nordic_curl"),
        ("nordic curl", None, "nordic_curl"),
        ("good morning", None, "good_morning"),
        ("glute kickback", None, "glute_kickback"),
        ("frog pump", None, "frog_pump"),
        ("cable pull through", None, "cable_pull_through"),
        ("pull through", None, "cable_pull_through"),
        ("hip abductor", None, "hip_abduction"),
        ("hip abduction", None, "hip_abduction"),
        ("hip adductor", None, "hip_adduction"),
        ("hip adduction", None, "hip_adduction"),
        ("plank", None, "plank"),
        ("hanging leg raise", None, "hanging_leg_raise"),
        ("cable crunch", None, "cable_crunch"),
        ("russian twist", None, "russian_twist"),
        ("ab wheel", None, "ab_wheel_rollout"),
        ("ab wheel rollout", None, "ab_wheel_rollout"),
        ("sit up", None, "sit_up"),
        ("situp", None, "sit_up"),
        ("crunch", None, "crunch"),
        ("mountain climber", None, "mountain_climber"),
    ]
};

/// What an exercise's sets count, from what they hold.
pub(super) fn measure_of(rows: &[&Row]) -> LiftMeasure {
    let any = |f: fn(&Row) -> bool| rows.iter().any(|r| f(r));
    if any(|r| r.reps > 0) {
        LiftMeasure::Reps
    } else if any(|r| r.seconds > 0) {
        LiftMeasure::Seconds
    } else {
        LiftMeasure::Metres
    }
}

/// The account's lift an export's exercise is: by the other apps' names
/// for the built-in lifts, then by the lift's own name; one that loads
/// another way (equipment) or counts something else (reps, seconds,
/// metres) isn't it.
pub(super) fn match_exercise(
    program: &Program,
    name: &str,
    measure: LiftMeasure,
) -> Option<String> {
    match_name(program, name, measure).or_else(|| {
        // "Pull Ups", "Calf Raises", "shrugs": each said once.
        let one = singular(name);
        (one != name)
            .then(|| match_name(program, &one, measure))
            .flatten()
    })
}

/// `name` with each word's plural `s` off ("ups", "raises"): not where
/// the s is the word's own ("press", "abs", "bus").
pub(super) fn singular(name: &str) -> String {
    name.split(' ')
        .map(|w| {
            let lower = w.to_ascii_lowercase();
            let own = lower.ends_with("ss") || lower.ends_with("us") || lower == "abs";
            if w.len() >= 3 && lower.ends_with('s') && !own {
                &w[..w.len() - 1]
            } else {
                w
            }
        })
        .collect::<Vec<_>>()
        .join(" ")
}

pub(super) fn match_name(program: &Program, name: &str, measure: LiftMeasure) -> Option<String> {
    let (base, equip) = split_name(name);
    if equip == Some(Equip::Assisted) {
        return None;
    }
    let fits = |def: &ExerciseDef| {
        def.measure == measure
            && match equip {
                None => true,
                Some(Equip::Style(style)) => style == def.equipment,
                Some(Equip::Weighted) => def.equipment == EquipmentStyle::Bodyweight,
                Some(Equip::Assisted) => false,
            }
    };
    // The account's own lift of this name first: an earlier import's.
    let own = program
        .exercises
        .iter()
        .find(|e| words(&e.name) == words(name) && e.measure == measure);
    if let Some(own) = own {
        return Some(own.key.clone());
    }
    for (alias, style, key) in ALIASES {
        if *alias != base {
            continue;
        }
        if let (Some(style), Some(Equip::Style(given))) = (style, equip) {
            if *style != given {
                continue;
            }
        }
        if let Some(def) = program.exercise(key) {
            if fits(def) {
                return Some(def.key.clone());
            }
        }
    }
    program
        .exercises
        .iter()
        .find(|e| {
            let ours = words(&e.name);
            (ours == base || ours.replace(' ', "") == base.replace(' ', "")) && fits(e)
        })
        .map(|e| e.key.clone())
}

/// Muscles a name's words say it trains, most first: a guess the person
/// checks.
pub(super) fn guess_weights(base: &str) -> Vec<(&'static str, f32)> {
    let has = |w: &str| base.contains(w);
    let rules: &[(bool, &[(&str, f32)])] = &[
        (
            has("leg curl") || has("hamstring") || has("nordic"),
            &[("hamstrings", 1.0)],
        ),
        (has("calf"), &[("calves", 1.0)]),
        (has("adduct"), &[("adductors", 1.0)]),
        (has("abduct"), &[("glutes", 1.0)]),
        (
            has("wrist") || has("farmer") || has("grip") || has("forearm"),
            &[("forearms", 1.0)],
        ),
        (
            has("crunch")
                || has("plank")
                || has("sit up")
                || has("leg raise")
                || has("twist")
                || has("hollow")
                || has("ab ")
                || base.starts_with("ab")
                || has("oblique")
                || has("core"),
            &[("core", 1.0)],
        ),
        (has("shrug"), &[("traps", 1.0)]),
        (
            has("face pull") || has("reverse fly") || has("rear delt"),
            &[("rear_delts", 1.0), ("traps", 0.5)],
        ),
        (
            has("clean") || has("snatch") || has("jerk"),
            &[
                ("glutes", 1.0),
                ("quads", 0.5),
                ("hamstrings", 0.5),
                ("traps", 0.5),
            ],
        ),
        (
            has("romanian") || has("rdl") || has("stiff") || has("good morning"),
            &[("hamstrings", 1.0), ("glutes", 0.5)],
        ),
        (
            has("deadlift"),
            &[("back", 1.0), ("hamstrings", 0.5), ("glutes", 0.5)],
        ),
        (
            has("thrust") || has("glute") || has("bridge") || (has("kickback") && !has("tricep")),
            &[("glutes", 1.0), ("hamstrings", 0.25)],
        ),
        (
            has("lunge") || has("split squat") || has("step up"),
            &[("quads", 1.0), ("glutes", 0.5), ("adductors", 0.5)],
        ),
        (
            has("squat") || has("leg press"),
            &[("quads", 1.0), ("glutes", 0.5), ("adductors", 0.5)],
        ),
        (has("leg extension") || has("sissy"), &[("quads", 1.0)]),
        (
            has("pulldown") || has("pull up") || has("chin up") || has("pullover") || has("lat "),
            &[("back", 1.0), ("biceps", 0.5)],
        ),
        (
            has("row"),
            &[("back", 1.0), ("biceps", 0.5), ("rear_delts", 0.5)],
        ),
        (
            has("lateral raise")
                || has("front raise")
                || has("upright")
                || has("rotator")
                || has("rotation")
                || has("full can")
                || has("raise to face")
                || has("side lying"),
            &[("shoulders", 1.0)],
        ),
        (
            has("overhead press")
                || has("shoulder press")
                || has("military")
                || has("arnold")
                || has("push press"),
            &[("shoulders", 1.0), ("triceps", 0.5)],
        ),
        (
            has("tricep") || has("skull") || has("pushdown") || has("close grip"),
            &[("triceps", 1.0)],
        ),
        // `21`/`21s`: curls in sevens.
        (
            has("curl") || base == "21" || base == "21s",
            &[("biceps", 1.0)],
        ),
        (has("fly") || has("pec"), &[("chest", 1.0)]),
        (
            has("bench") || has("chest") || has("push up") || has("dip") || has("press"),
            &[("chest", 1.0), ("triceps", 0.5), ("shoulders", 0.5)],
        ),
        (
            has("back extension") || has("hyperextension"),
            &[("back", 1.0), ("glutes", 0.5), ("hamstrings", 0.5)],
        ),
    ];
    rules
        .iter()
        .find(|(hit, _)| *hit)
        .map(|(_, w)| w.to_vec())
        .unwrap_or_default()
}

/// Where a muscle the program doesn't have counts instead: the nearest one
/// of the ten every program has.
pub(super) fn nearest(muscle: &str) -> &str {
    match muscle {
        "traps" => "back",
        "rear_delts" => "shoulders",
        "forearms" => "biceps",
        "adductors" => "quads",
        other => other,
    }
}

/// A lift of the account's own for an exercise no lift is: its key from
/// its name (unique in the program and among `taken`), its equipment and
/// measure from the export, its class and muscles guessed.
pub(super) fn draft_for(
    program: &Program,
    name: &str,
    rows: &[&Row],
    taken: &HashSet<String>,
) -> ExerciseDraft {
    let (base, equip) = split_name(name);
    let measure = measure_of(rows);
    let loaded = rows.iter().any(|r| r.weight_lb > 0.0);
    let style = match equip {
        Some(Equip::Style(style)) => style,
        Some(Equip::Weighted) | Some(Equip::Assisted) => EquipmentStyle::Bodyweight,
        None if !loaded => EquipmentStyle::Bodyweight,
        None => EquipmentStyle::Machine,
    };
    let class = if style == EquipmentStyle::Bodyweight {
        "bodyweight"
    } else if style == EquipmentStyle::Barbell
        && [
            "squat", "deadlift", "press", "row", "thrust", "clean", "snatch", "jerk",
        ]
        .iter()
        .any(|w| base.contains(w))
    {
        "heavy"
    } else {
        "standard"
    };
    let class = if program.classes.contains_key(class) {
        class.to_string()
    } else {
        program.classes.keys().next().cloned().unwrap_or_default()
    };
    let list = &program.muscles;
    let known = |m: &str| list.iter().any(|d| d.key == m);
    let mut weights: Vec<MuscleWeight> = Vec::new();
    for (muscle, sets) in guess_weights(&base) {
        let muscle = if known(muscle) {
            muscle
        } else {
            nearest(muscle)
        };
        if known(muscle) && !weights.iter().any(|w| w.muscle == muscle) {
            weights.push(MuscleWeight {
                muscle: muscle.to_string(),
                sets,
            });
        }
    }
    // A program's lift trains something: a name that says nothing is core,
    // a guess the person can change, rather than a lift the program refuses
    // (and the whole import with it).
    if weights.is_empty() {
        let fallback = if known("core") {
            Some("core")
        } else {
            list.first().map(|m| m.key.as_str())
        };
        if let Some(muscle) = fallback {
            weights.push(MuscleWeight {
                muscle: muscle.to_string(),
                sets: 1.0,
            });
        }
    }
    let mut key: String = words(name).replace(' ', "_");
    if !key.starts_with(|c: char| c.is_ascii_lowercase()) {
        key = format!("lift_{key}");
    }
    key.truncate(44);
    let key = key.trim_end_matches('_').to_string();
    let mut unique = key.clone();
    let mut n = 2;
    while program.knows(&unique) || taken.contains(&unique) {
        unique = format!("{key}_{n}");
        n += 1;
    }
    let display: String = name.trim().chars().take(60).collect();
    let short: String = {
        let (base_name, _) = name.split_once('(').unwrap_or((name, ""));
        base_name
            .trim()
            .chars()
            .take(12)
            .collect::<String>()
            .trim()
            .to_string()
    };
    ExerciseDraft {
        key: unique,
        name: display,
        short_name: if short.is_empty() {
            "Lift".into()
        } else {
            short
        },
        equipment: style.to_proto() as i32,
        measure: measure.to_proto() as i32,
        class_name: class,
        weights,
        per_side: base.contains("single") || base.contains("one arm") || base.contains("one leg"),
        description: String::new(),
    }
}
