//! Which of the account's lifts each of an export's exercises is: by its
//! name, the equipment its parenthesis names and what it measures; and,
//! for one that is none of them, a lift of its own to make, its muscles
//! guessed from its name. Nothing here knows any one app.

use crate::collections::FastSet;
use std::collections::BTreeSet;

use super::Row;
use crate::pb::{ExerciseDraft, MuscleWeight};
use crate::program::{catalogue, search};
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
        ("squat", Some(Bodyweight), "bodyweight_squat"),
        ("squat", Some(Machine), "smith_machine_squat"),
        ("bench press", Some(Machine), "smith_machine_bench_press"),
        ("lunge", Some(Barbell), "barbell_lunge"),
        (
            "romanian deadlift",
            Some(Dumbbell),
            "dumbbell_romanian_deadlift",
        ),
        ("straight leg deadlift", None, "stiff_leg_deadlift"),
        ("trap bar deadlift", None, "trap_bar_deadlift"),
        ("swing", Some(Dumbbell), "kettlebell_swing"),
        ("hip thrust", Some(Machine), "machine_hip_thrust"),
        ("calf raise", Some(Machine), "standing_calf_raise_machine"),
        ("calf press", Some(Machine), "leg_press_calf_raise"),
        (
            "decline bench press",
            Some(Dumbbell),
            "decline_dumbbell_press",
        ),
        (
            "incline chest press",
            Some(Machine),
            "incline_machine_press",
        ),
        ("incline chest fly", Some(Dumbbell), "incline_dumbbell_fly"),
        ("pullover", Some(Dumbbell), "dumbbell_pullover"),
        (
            "chest supported incline row",
            Some(Dumbbell),
            "chest_supported_row",
        ),
        ("seated row", Some(Machine), "machine_row"),
        ("lat pulldown close grip", None, "close_grip_lat_pulldown"),
        ("straight arm lat pulldown", None, "straight_arm_pulldown"),
        ("shrug", Some(Dumbbell), "dumbbell_shrug"),
        ("shoulder press", Some(Machine), "machine_shoulder_press"),
        ("lateral raise", Some(Cable), "cable_lateral_raise"),
        ("lateral raise", Some(Machine), "machine_lateral_raise"),
        ("rear delt reverse fly", Some(Machine), "reverse_pec_deck"),
        ("reverse fly", Some(Machine), "reverse_pec_deck"),
        ("reverse fly", Some(Cable), "cable_rear_delt_fly"),
        ("hammer curl", Some(Cable), "rope_hammer_curl"),
        ("preacher curl", Some(Machine), "machine_preacher_curl"),
        (
            "overhead triceps extension",
            Some(Cable),
            "overhead_cable_extension",
        ),
        ("crunch", Some(Machine), "machine_crunch"),
        (
            "knee raise parallel bars",
            None,
            "captains_chair_knee_raise",
        ),
        ("inverted row", None, "inverted_row"),
        ("farmer walk", None, "farmers_carry"),
        ("farmers walk", None, "farmers_carry"),
        ("jackknife sit up", None, "v_up"),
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
        ("split squat", Some(Dumbbell), "split_squat"),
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
        ("seated leg curl", None, "seated_leg_curl"),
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
        ("bench dip", None, "bench_dip"),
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
        ("ez bar curl", None, "ez_bar_curl"),
        ("barbell curl", None, "barbell_curl"),
        ("dumbbell curl", None, "dumbbell_curl"),
        ("cable curl", None, "cable_curl"),
        ("hammer curl", None, "hammer_curl"),
        ("preacher curl", None, "preacher_curl"),
        ("concentration curl", None, "concentration_curl"),
        ("triceps pushdown", None, "tricep_pushdown"),
        ("tricep pushdown", None, "tricep_pushdown"),
        ("triceps rope pushdown", None, "rope_pushdown"),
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

/// A name as the matcher compares it: its words, each in one spelling,
/// order and repeats aside, and the equipment it names, in its
/// parenthesis or among its words ("Incline press dumb bells").
#[derive(Clone, Debug, PartialEq, Eq)]
pub(super) struct Said {
    pub words: BTreeSet<String>,
    pub equip: Option<Equip>,
    /// It named equipment among its own words (`Dumbbell Row`): a lift's
    /// name that does is that equipment's, and a name saying none isn't it.
    pub names_equipment: bool,
}

/// Words written apart that are one ("dumb bells", "pull ups"), each pair
/// and the word it is. Looked at after each word is singular.
const JOINED: &[(&str, &str, &str)] = &[
    ("dumb", "bell", "dumbbell"),
    ("kettle", "bell", "kettlebell"),
    ("bar", "bell", "barbell"),
    ("body", "weight", "bodyweight"),
    ("plate", "loaded", "plateloaded"),
    ("pull", "up", "pullup"),
    ("chin", "up", "chinup"),
    ("push", "up", "pushup"),
    ("sit", "up", "situp"),
    ("step", "up", "stepup"),
    ("pull", "down", "pulldown"),
    ("push", "down", "pushdown"),
    ("skull", "crusher", "skullcrusher"),
    ("cross", "over", "crossover"),
    ("hyper", "extension", "hyperextension"),
    ("pec", "deck", "pecdeck"),
    ("iso", "lateral", "isolateral"),
    ("t", "bar", "tbar"),
    ("ez", "bar", "ezbar"),
    ("trap", "bar", "trapbar"),
];

/// Other spellings and shorthands of one word: the word as compared.
const SPELLED: &[(&str, &[&str])] = &[
    ("db", &["dumbbell"]),
    ("dumbell", &["dumbbell"]),
    ("dumbel", &["dumbbell"]),
    ("bb", &["barbell"]),
    ("kb", &["kettlebell"]),
    ("triceps", &["tricep"]),
    ("biceps", &["bicep"]),
    ("flye", &["fly"]),
    ("ext", &["extension"]),
    ("rdl", &["romanian", "deadlift"]),
    ("sldl", &["stiff", "leg", "deadlift"]),
    ("ohp", &["overhead", "press"]),
];

/// Words that say nothing about which lift it is.
const FILLER: &[&str] = &[
    "the", "a", "an", "with", "on", "of", "and", "to", "in", "for", "at", "x", "exercise",
];

/// Words of where or how the body is that a name may leave out ("Seated
/// Leg Press" is the leg press): dropped, on both sides, when nothing
/// matches with them.
const POSITIONS: &[&str] = &[
    "seated",
    "standing",
    "lying",
    "flat",
    "strict",
    "full",
    "conventional",
    "regular",
];

/// One word as the matcher spells it: singular ("raises", "crunches",
/// "presses", "flies"), not where the s is the word's own ("press", "abs").
fn one(word: &str) -> String {
    let w = word;
    let plural = w.len() >= 3 && w.ends_with('s') && !w.ends_with("ss") && !w.ends_with("us");
    if w.len() >= 5 && (w.ends_with("sses") || w.ends_with("ches") || w.ends_with("shes")) {
        w[..w.len() - 2].to_string()
    } else if w.len() >= 4 && w.ends_with("ies") {
        format!("{}y", &w[..w.len() - 3])
    } else if plural && w != "abs" {
        w[..w.len() - 1].to_string()
    } else {
        w.to_string()
    }
}

/// The equipment a word is, if it is one.
fn equipment_word(word: &str) -> Option<Equip> {
    use EquipmentStyle::*;
    Some(match word {
        "assisted" => Equip::Assisted,
        "weighted" => Equip::Weighted,
        "machine" | "smith" | "lever" | "plateloaded" => Equip::Style(Machine),
        "cable" | "band" => Equip::Style(Cable),
        "dumbbell" | "kettlebell" => Equip::Style(Dumbbell),
        "barbell" | "ezbar" | "trapbar" => Equip::Style(Barbell),
        "bodyweight" => Equip::Style(Bodyweight),
        _ => return None,
    })
}

/// Which of two pieces of equipment a name means: help or added weight
/// over the rest, then a machine, a cable, a dumbbell, a barbell.
fn rank(e: Equip) -> u8 {
    use EquipmentStyle::*;
    match e {
        Equip::Assisted => 0,
        Equip::Weighted => 1,
        Equip::Style(Machine) => 2,
        Equip::Style(Cable) => 3,
        Equip::Style(Dumbbell) => 4,
        Equip::Style(Barbell) => 5,
        Equip::Style(Bodyweight | Band) => 6,
    }
}

/// The words of `text` as the matcher spells them, in order.
fn spelled(text: &str) -> Vec<String> {
    let mut out: Vec<String> = Vec::new();
    for raw in words(text).split(' ').filter(|w| !w.is_empty()) {
        let w = one(raw);
        match SPELLED.iter().find(|(from, _)| *from == w) {
            Some((_, to)) => out.extend(to.iter().map(|t| t.to_string())),
            None => out.push(w),
        }
    }
    let mut joined: Vec<String> = Vec::with_capacity(out.len());
    for w in out {
        let pair = joined
            .last()
            .and_then(|prev| JOINED.iter().find(|(a, b, _)| a == prev && *b == w));
        match pair {
            Some((_, _, whole)) => {
                joined.pop();
                joined.push(whole.to_string());
            }
            None => joined.push(w),
        }
    }
    joined
}

/// How the matcher reads a name: `Incline press dumb bells` is the words
/// incline and press, with a dumbbell.
pub(super) fn said(name: &str) -> Said {
    let (base, inside) = match (name.find('('), name.rfind(')')) {
        (Some(open), Some(close)) if close > open => (
            format!("{} {}", &name[..open], &name[close + 1..]),
            Some(&name[open + 1..close]),
        ),
        _ => (name.to_string(), None),
    };
    let mut kept = BTreeSet::new();
    let mut named: Option<Equip> = None;
    for w in spelled(&base) {
        if let Some(e) = equipment_word(&w) {
            named = Some(match named {
                Some(n) if rank(n) <= rank(e) => n,
                _ => e,
            });
        } else if !FILLER.contains(&w.as_str()) {
            kept.insert(w);
        }
    }
    // The parenthesis says it when it says any: `(Barbell)`, `(Smith
    // Machine)`, `(Plate Loaded)`.
    let bracketed = inside.and_then(|e| {
        spelled(e)
            .iter()
            .filter_map(|w| equipment_word(w))
            .min_by_key(|e| rank(*e))
            .or_else(|| equipment(&words(e)))
    });
    Said {
        words: kept,
        equip: bracketed.or(named),
        names_equipment: named.is_some(),
    }
}

/// The same lift's words: equal, or (with `typo`) equal but for one word
/// of five letters or more a letter off.
fn same_words(a: &BTreeSet<String>, b: &BTreeSet<String>, typo: bool) -> bool {
    if a == b {
        return true;
    }
    if !typo || a.len() != b.len() {
        return false;
    }
    let only_a: Vec<&String> = a.difference(b).collect();
    let only_b: Vec<&String> = b.difference(a).collect();
    only_a.len() == 1
        && only_b.len() == 1
        && only_a[0].len() >= 5
        && only_b[0].len() >= 5
        && one_edit(only_a[0], only_b[0])
}

/// One letter added, dropped, changed or two swapped.
fn one_edit(a: &str, b: &str) -> bool {
    let (a, b): (Vec<char>, Vec<char>) = (a.chars().collect(), b.chars().collect());
    if a.len().abs_diff(b.len()) > 1 {
        return false;
    }
    let start = a.iter().zip(&b).take_while(|(x, y)| x == y).count();
    let end = a[start..]
        .iter()
        .rev()
        .zip(b[start..].iter().rev())
        .take_while(|(x, y)| x == y)
        .count();
    let (ra, rb) = (a.len() - start - end, b.len() - start - end);
    match (ra, rb) {
        (0, 1) | (1, 0) | (1, 1) => true,
        (2, 2) => a[start] == b[start + 1] && a[start + 1] == b[start],
        _ => false,
    }
}

/// Without the position words.
fn placeless(words: &BTreeSet<String>) -> BTreeSet<String> {
    words
        .iter()
        .filter(|w| !POSITIONS.contains(&w.as_str()))
        .cloned()
        .collect()
}

/// What a lift is called, for the matcher: its name, its key, the names
/// it was sorted from, and the other apps' names for a built-in lift
/// (with the equipment such a name must come with).
struct Called<'a> {
    def: &'a ExerciseDef,
    said: Said,
    /// It is its own name, not another it goes by.
    by_name: bool,
    /// The name is only it with every word: nothing of it may be left out.
    whole: bool,
    /// The equipment the export must name (the other apps' names say).
    must: Option<EquipmentStyle>,
}

fn called(program: &Program) -> Vec<Called<'_>> {
    let mut out = Vec::new();
    for def in program.all_exercises() {
        let key = def.key.replace('_', " ");
        let also = def.also_called.iter().map(|text| (text.as_str(), false));
        let own = [(def.name.as_str(), true), (key.as_str(), false)];
        for (n, (text, by_name)) in own.into_iter().chain(also).enumerate() {
            out.push(Called {
                def,
                said: said(text),
                by_name: by_name && program.small(),
                whole: program.small()
                    && def.builtin
                    && (n > 1 || catalogue::variation_of(&def.key).is_some()),
                must: None,
            });
        }
    }
    for (alias, style, key) in ALIASES {
        if let Some(def) = program.exercise(key) {
            out.push(Called {
                def,
                said: said(alias),
                by_name: false,
                whole: false,
                must: *style,
            });
        }
    }
    out
}

/// The account's lift an export's exercise is, or none: a name it was
/// sorted from or one of its own lifts' names exactly; else the one lift
/// whose words are the name's, then without position words, then with a
/// letter off. A lift that loads another way (its equipment) or counts
/// something else (reps, seconds, metres) is never it, and when two lifts
/// would be, it's neither: the import makes it a lift of its own, to be
/// sorted, rather than guess.
#[cfg(test)]
pub(super) fn match_exercise(
    program: &Program,
    name: &str,
    measure: LiftMeasure,
) -> Option<String> {
    Matcher::new(program).find(name, measure)
}

/// [match_exercise] for many names against one program: the program's
/// names are read once ([called]), not again for each name.
pub(super) struct Matcher<'a> {
    program: &'a Program,
    lifts: Vec<Called<'a>>,
}

impl<'a> Matcher<'a> {
    pub(super) fn new(program: &'a Program) -> Self {
        Matcher {
            program,
            lifts: called(program),
        }
    }

    /// The lift [name] is ([match_exercise]).
    pub(super) fn find(&self, name: &str, measure: LiftMeasure) -> Option<String> {
        find(self.program, &self.lifts, name, measure)
    }
}

fn find(program: &Program, lifts: &[Called], name: &str, measure: LiftMeasure) -> Option<String> {
    let exact = words(name);
    let known: Vec<&ExerciseDef> = program
        .all_exercises()
        .into_iter()
        .filter(|e| e.measure == measure)
        .filter(|e| words(&e.name) == exact || e.also_called.iter().any(|a| words(a) == exact))
        .collect();
    if let Some(key) = only(known.iter().map(|e| e.key.as_str())) {
        return Some(key);
    }
    let it = said(name);
    let named = name.chars().any(char::is_alphabetic);
    if it.equip == Some(Equip::Assisted) || it.words.is_empty() || !named {
        return None;
    }
    // The equipment the name says is the lift's; a name saying none is
    // not a lift whose name says one (`Dumbbell Row`), nor one of the
    // other apps' names that needs one said (`Curl (Dumbbell)`).
    let fits = |c: &Called| {
        let def = c.def;
        let equipped = match it.equip {
            None => !c.said.names_equipment && c.must.is_none(),
            Some(Equip::Style(given)) => {
                given == def.equipment && c.must.is_none_or(|must| must == given)
            }
            Some(Equip::Weighted) => {
                def.equipment == EquipmentStyle::Bodyweight && c.must.is_none()
            }
            Some(Equip::Assisted) => false,
        };
        def.measure == measure && equipped
    };
    // Each tier looser than the last: the words as said; without the
    // name's position words ("Standing Calf Raise" is the calf raise, not
    // the seated one); without the lift's, when the name gives none (a
    // "Cable Row" is the seated cable row; a standing one never the seated
    // one); then with a letter off.
    let bare = placeless(&it.words);
    let placed = bare.len() != it.words.len();
    let loose = |s: &Said, typo: bool| !placed && same_words(&placeless(&s.words), &bare, typo);
    // Of the app's thousand, another name is only it whole ("Triceps
    // Extension" isn't the skull crusher for being called the lying one), and
    // so is a variation's ("Curl" isn't the strict one).
    let loose = |c: &Called, typo: bool| !c.whole && loose(&c.said, typo);
    let tiers: [&dyn Fn(&Called) -> bool; 4] = [
        &|c| same_words(&c.said.words, &it.words, false),
        &|c| same_words(&c.said.words, &bare, false),
        &|c| loose(c, false),
        &|c| same_words(&c.said.words, &it.words, true) || loose(c, true),
    ];
    for tier in tiers {
        let found = lifts.iter().filter(|c| fits(c) && tier(c));
        let found: Vec<&Called> = found.collect();
        if !found.is_empty() {
            return the_one(&found);
        }
    }
    // A name that gives no equipment, whose words are only lifts that need
    // some said ("Triceps Extension": the dumbbell's): the one such lift,
    // never a pick of several ("Chest Fly": dumbbell, cable or machine).
    if it.equip.is_none() {
        let named: Vec<&Called> = lifts
            .iter()
            .filter(|c| c.def.measure == measure && (tiers[0](c) || tiers[1](c)))
            .collect();
        // With the thousand many a variation is so called too: what the
        // other apps mean by it comes first.
        let theirs = named.iter().filter(|c| program.small() && c.must.is_some());
        let theirs = theirs.map(|c| c.def.key.as_str());
        return only(named.iter().map(|c| c.def.key.as_str())).or_else(|| only(theirs));
    }
    None
}

/// The one lift among `found`: all the same one; else, of the app's
/// thousand, the only one whose own name it is (the rest are also called
/// so), or that the other apps mean by it, or the one all the others are
/// ways of doing.
fn the_one(found: &[&Called]) -> Option<String> {
    let keys = |of: &dyn Fn(&Called) -> bool| {
        let of = found.iter().filter(|c| of(c));
        only(of.map(|c| c.def.key.as_str()))
    };
    if let Some(key) = keys(&|_| true) {
        return Some(key);
    }
    let base = |c: &Called| catalogue::variation_of(&c.def.key).filter(|_| c.def.builtin);
    let said_by_others = || keys(&|c| c.must.is_some());
    keys(&|c| c.by_name).or_else(said_by_others).or_else(|| {
        let key = keys(&|c| base(c).is_none())?;
        let is_it = |c: &&Called| c.def.key == key || base(c) == Some(key.as_str());
        found.iter().all(is_it).then_some(key)
    })
}

/// The one key among `keys`, if they are all the same one.
fn only<'a>(keys: impl Iterator<Item = &'a str>) -> Option<String> {
    let keys: BTreeSet<&str> = keys.collect();
    (keys.len() == 1).then(|| keys.into_iter().next().unwrap_or_default().to_string())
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
        (has("shoulder") || has("delt"), &[("shoulders", 1.0)]),
    ];
    rules
        .iter()
        .find(|(hit, _)| *hit)
        .map(|(_, w)| w.to_vec())
        .unwrap_or_default()
}

/// Whether nothing in `name` says what it trains.
pub fn says_no_muscle(name: &str) -> bool {
    guess_weights(&split_name(name).0).is_empty()
}

/// A word this many exercises' names have at most says which one it is.
const DISTINCTIVE: usize = 8;

/// The lifts one called `name` may be, likest first: by the words of its
/// name that few others have ("viking"), then by the part of the body, and
/// last by what loads it.
pub fn likely<'a>(program: &'a Program, name: &str, measure: LiftMeasure) -> Vec<&'a ExerciseDef> {
    let scored = scored(program, name, measure).into_iter();
    scored.map(|(_, _, e)| e).collect()
}

/// [`likely`], each with its score and whether a distinctive word says it.
fn scored<'a>(
    program: &'a Program,
    name: &str,
    measure: LiftMeasure,
) -> Vec<(f32, bool, &'a ExerciseDef)> {
    const PARTS: [(&str, &str); 14] = [
        ("shoulder", "delt"),
        ("delt", "delt"),
        ("chest", "chest"),
        ("pec", "chest"),
        ("back", "lat"),
        ("lat", "lat"),
        ("trap", "trap"),
        ("bicep", "bicep"),
        ("tricep", "tricep"),
        ("quad", "quad"),
        ("hamstring", "hamstring"),
        ("glute", "glute"),
        ("calf", "calf"),
        ("ab", "ab"),
    ];
    let mut asked = search::words(name);
    asked.sort();
    asked.dedup();
    let lifts: Vec<(&ExerciseDef, Vec<String>)> = program
        .all_exercises()
        .into_iter()
        .filter(|e| !e.unsorted)
        .map(|e| {
            let mut all = search::words(&e.name);
            // A programme of before keeps no other names: the app's has them.
            let apps = catalogue::exercise(&e.key).filter(|_| e.builtin || !program.small());
            let also = apps.unwrap_or(e).also_called.iter();
            all.extend(also.flat_map(|n| search::words(n)));
            (e, all)
        })
        .collect();
    let having = |w: &String| lifts.iter().filter(|(_, all)| all.contains(w)).count();
    // Each word asked for: how many have it, and what having it is worth.
    let worth: Vec<(&String, usize, f32)> = asked
        .iter()
        .map(|w| {
            let n = having(w);
            let part = PARTS.iter().any(|(said, _)| said == w);
            let worth = if search::LOADING.contains(&w.as_str()) {
                0.2
            } else if part {
                2.0
            } else {
                (lifts.len() as f32 / n.max(1) as f32).ln()
            };
            (w, n, worth)
        })
        .collect();
    let mut out: Vec<(f32, bool, &ExerciseDef)> = Vec::new();
    for (e, all) in &lifts {
        if e.measure != measure {
            continue;
        }
        let (mut score, mut distinctive, mut says) = (0.0, false, false);
        for (w, n, worth) in &worth {
            let loading = search::LOADING.contains(&w.as_str());
            if all.contains(w) {
                score += worth;
                distinctive |= *n <= DISTINCTIVE && !loading;
                says |= !loading;
                continue;
            }
            // The part of the body, by what it works.
            let part = PARTS.iter().find(|(said, _)| said == w);
            let works = part.is_some_and(|(_, muscle)| {
                let main = e.trains.iter().filter(|(_, amount)| **amount >= 1.0);
                let mut names = main.filter_map(|(id, _)| catalogue::muscle(id));
                names.any(|m| {
                    let mut name = search::words(&m.name).into_iter();
                    name.any(|t| t == *muscle)
                })
            });
            if works {
                score += worth * 0.75;
                says = true;
            }
        }
        if says {
            let more = all.iter().filter(|w| !asked.contains(w)).count();
            out.push((score - 0.05 * more as f32, distinctive, e));
        }
    }
    out.sort_by(|a, b| b.0.total_cmp(&a.0).then_with(|| a.2.key.cmp(&b.2.key)));
    out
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
/// measure from the export, its muscles guessed, and a lift it is done
/// like (whose usual settings it starts with).
pub(super) fn draft_for(
    program: &Program,
    name: &str,
    rows: &[&Row],
    taken: &FastSet<String>,
) -> ExerciseDraft {
    let (base, _) = split_name(name);
    let equip = said(name).equip;
    let measure = measure_of(rows);
    let loaded = rows.iter().any(|r| r.weight_lb > 0.0);
    let style = match equip {
        Some(Equip::Style(style)) => style,
        Some(Equip::Weighted) | Some(Equip::Assisted) => EquipmentStyle::Bodyweight,
        None if !loaded => EquipmentStyle::Bodyweight,
        None => EquipmentStyle::Machine,
    };
    // A heavy barbell lift is done like the squat; a bodyweight one like
    // the pull-up; anything else by the programme's defaults.
    let like = if style == EquipmentStyle::Bodyweight {
        "pull_up"
    } else if style == EquipmentStyle::Barbell
        && [
            "squat", "deadlift", "press", "row", "thrust", "clean", "snatch", "jerk",
        ]
        .iter()
        .any(|w| base.contains(w))
    {
        "squat"
    } else {
        ""
    };
    let like = if program.knows(like) { like } else { "" }.to_string();
    let list = &program.muscles;
    // Small muscles: a guess names groups, read as their muscles when it is
    // made one of the account's.
    let known = |m: &str| {
        let group = || crate::muscles::standard_groups().get(m).is_some();
        list.iter().any(|d| d.key == m) || program.small() && group()
    };
    let mut weights: Vec<MuscleWeight> = Vec::new();
    // One a word of its name is nearly alone in works what that one does.
    let scored = if program.small() {
        scored(program, name, measure)
    } else {
        Vec::new()
    };
    let like_it = scored.first().filter(|(_, distinctive, _)| *distinctive);
    if let Some((_, _, e)) = like_it {
        let works = e.trains.iter().map(|(muscle, sets)| MuscleWeight {
            muscle: muscle.clone(),
            sets: *sets,
        });
        weights.extend(works);
    }
    let guessed = like_it.map_or_else(|| guess_weights(&base), |_| Vec::new());
    for (muscle, sets) in guessed {
        if muscle == "shoulders" && program.small() {
            for (muscle, sets) in [("front_delts", sets), ("side_delts", sets / 2.0)] {
                let muscle = muscle.to_string();
                weights.push(MuscleWeight { muscle, sets });
            }
            continue;
        }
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
    // (and the whole import with it). By small muscles one that isn't sorted
    // yet may say nothing, and counts for nothing until it does.
    if weights.is_empty() && !program.small() {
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
        like,
        weights,
        per_side: base.contains("single") || base.contains("one arm") || base.contains("one leg"),
        description: String::new(),
    }
}
