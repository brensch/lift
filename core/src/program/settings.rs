//! A lift's settings, in layers. One bag of fields — sets, reps, rest,
//! warmups, how it progresses, its set layout, what an answer to how it
//! went does, a hint — that a programme sets at a few levels; each field comes from the first level that sets it:
//!
//! 1. the lift in the workout being planned (`workouts[x].lifts`),
//! 2. the running phase, for this lift (`phases[p].lifts`),
//! 3. the running phase, for every lift (`phases[p].settings`),
//! 4. the workout being planned, for every lift in it (`workouts[x].settings`),
//! 5. the lift's usual settings (`exercises[key].settings`),
//! 6. the programme's `defaults`, which set every field.
//!
//! A running phase's `scale` multiplies the planned weight last.

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

use super::{Program, Progression};

/// Some of a lift's settings: what one level says.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct Settings {
    #[serde(skip_serializing_if = "Option::is_none")]
    pub sets: Option<i32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub reps: Option<Reps>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub rest_seconds: Option<i32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub warmups: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub progression: Option<Progression>,
    /// A name in the programme's `schemes`.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub scheme: Option<String>,
    /// What each answer to how the lift went does, or `"none"`: not asked.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub answers: Option<Answers>,
    /// A line under the lift's name while it is done; "" for none.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub hint: Option<String>,
    /// Its pace: a rep every this many seconds; 0 for none.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub rep_seconds: Option<f32>,
}

impl Settings {
    /// Its fields, by their names in the programme.
    pub const FIELDS: [&'static str; 9] = [
        "sets",
        "reps",
        "rest_seconds",
        "warmups",
        "progression",
        "scheme",
        "answers",
        "hint",
        "rep_seconds",
    ];

    pub fn is_empty(&self) -> bool {
        *self == Settings::default()
    }

    /// These settings laid over [under]: each field this sets, else
    /// [under]'s.
    pub fn over(&self, under: &Settings) -> Settings {
        Settings {
            sets: self.sets.or(under.sets),
            reps: self.reps.or(under.reps),
            rest_seconds: self.rest_seconds.or(under.rest_seconds),
            warmups: self.warmups.or(under.warmups),
            progression: self.progression.clone().or(under.progression.clone()),
            scheme: self.scheme.clone().or(under.scheme.clone()),
            answers: self.answers.or(under.answers),
            hint: self.hint.clone().or(under.hint.clone()),
            rep_seconds: self.rep_seconds.or(under.rep_seconds),
        }
    }

    /// Whether it sets `field` (one of [`Settings::FIELDS`]).
    pub fn sets_field(&self, field: &str) -> bool {
        match field {
            "sets" => self.sets.is_some(),
            "reps" => self.reps.is_some(),
            "rest_seconds" => self.rest_seconds.is_some(),
            "warmups" => self.warmups.is_some(),
            "progression" => self.progression.is_some(),
            "scheme" => self.scheme.is_some(),
            "answers" => self.answers.is_some(),
            "hint" => self.hint.is_some(),
            "rep_seconds" => self.rep_seconds.is_some(),
            _ => false,
        }
    }
}

/// What the person saying how a lift went does to its next session: how
/// many steps of its own progression it moves after every rep hit, by the
/// answer. Nothing but the programme says what an answer does.
#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(
    untagged,
    expecting = "answers: steps for each, like {\"easy\": 2, \"perfect\": 1, \"hard\": 0}, or \"none\" to not ask"
)]
pub enum Answers {
    Steps(AnswerSteps),
    Word(NoAnswers),
}

/// The word that stops a lift asking.
#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
pub enum NoAnswers {
    None,
}

#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub struct AnswerSteps {
    pub easy: i32,
    /// No answer counts as this one.
    pub perfect: i32,
    pub hard: i32,
}

impl Answers {
    pub const NONE: Answers = Answers::Word(NoAnswers::None);

    pub fn steps(self) -> Option<AnswerSteps> {
        match self {
            Answers::Steps(steps) => Some(steps),
            Answers::Word(_) => None,
        }
    }
}

impl AnswerSteps {
    pub fn to_proto(self) -> crate::pb::AnswerSteps {
        crate::pb::AnswerSteps {
            easy: self.easy,
            perfect: self.perfect,
            hard: self.hard,
        }
    }
}

fn no_answers() -> Answers {
    Answers::NONE
}

/// A number of reps, or a range: `5`, `[6, 10]`.
#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(
    untagged,
    expecting = "reps: a number, like 5, or a range, like [6, 10]"
)]
pub enum Reps {
    One(i32),
    Range(i32, i32),
}

impl Reps {
    pub fn low(self) -> i32 {
        match self {
            Reps::One(n) | Reps::Range(n, _) => n,
        }
    }

    pub fn high(self) -> i32 {
        match self {
            Reps::One(n) | Reps::Range(_, n) => n,
        }
    }
}

/// The programme's settings for every lift: each field set.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Defaults {
    pub sets: i32,
    pub reps: Reps,
    pub rest_seconds: i32,
    pub warmups: bool,
    pub progression: Progression,
    pub scheme: String,
    /// Always written, so a programme stored before it (`rewrite`) is told
    /// from one that doesn't ask.
    #[serde(default = "no_answers")]
    pub answers: Answers,
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub hint: String,
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub rep_seconds: f32,
}

/// A stretch of training: run in order with the others, repeating, for
/// `weeks` weeks trained, changing settings while it runs.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Phase {
    /// Stable: the position and every workout planned in it name it.
    pub id: String,
    pub name: String,
    pub weeks: i32,
    /// Every planned weight times this while it runs: a deload's 0.6.
    #[serde(default = "one", skip_serializing_if = "is_one")]
    pub scale: f32,
    /// For every lift.
    #[serde(default, skip_serializing_if = "Settings::is_empty")]
    pub settings: Settings,
    /// For named lifts, over `settings`.
    #[serde(default, skip_serializing_if = "crate::is_default")]
    pub lifts: BTreeMap<String, Settings>,
}

fn one() -> f32 {
    1.0
}

fn is_one(value: &f32) -> bool {
    *value == 1.0
}

impl Phase {
    /// A deload: it scales the weight down.
    pub fn is_deload(&self) -> bool {
        self.scale < 1.0
    }
}

/// "Deload now" when the programme has no phase that deloads: how long and
/// how light.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Deload {
    pub weeks: i32,
    pub scale: f32,
}

/// Where a lift is being planned: which workout (none for a lift on its
/// own) and which phase is running (none outside phases).
#[derive(Clone, Copy, Debug, Default)]
pub struct Context<'a> {
    pub workout: Option<&'a str>,
    pub phase: Option<&'a Phase>,
}

/// A lift's settings, every field resolved, and what set it.
#[derive(Clone, Debug, PartialEq)]
pub struct Resolved {
    pub sets: i32,
    pub rep_low: i32,
    pub rep_high: i32,
    pub rest_seconds: i32,
    pub warmups: bool,
    pub progression: Progression,
    pub scheme: String,
    /// None: how it went isn't asked.
    pub answers: Option<AnswerSteps>,
    pub hint: String,
    /// A rep every this many ms; 0 for none.
    pub rep_ms: i32,
    /// The phase running, when there is one.
    pub phase: Option<String>,
    /// The phase's scale (1 outside phases).
    pub scale: f32,
}

impl Resolved {
    /// The way these settings do a lift: a lift progresses from its last
    /// session done the same way.
    pub fn track(&self) -> crate::exercise_progress::Track<'_> {
        crate::exercise_progress::Track::new(
            self.progression.kind(),
            self.rep_low,
            self.rep_high,
            &self.scheme,
        )
    }
}

impl Program {
    /// The settings of lift `key` planned in `at`.
    pub fn resolve(&self, key: &str, at: Context) -> Resolved {
        let here = at
            .workout
            .and_then(|id| self.workout(id))
            .and_then(|w| w.lifts.get(key));
        let phase_lift = at.phase.and_then(|p| p.lifts.get(key));
        let phase_all = at.phase.map(|p| &p.settings);
        let workout_all = at
            .workout
            .and_then(|id| self.workout(id))
            .map(|w| &w.settings);
        let usual = self.exercise(key).map(|e| &e.settings);
        let layers: Vec<&Settings> = [here, phase_lift, phase_all, workout_all, usual]
            .into_iter()
            .flatten()
            .collect();
        fn pick<T>(layers: &[&Settings], field: impl Fn(&Settings) -> Option<T>) -> Option<T> {
            layers.iter().find_map(|s| field(s))
        }
        let d = &self.defaults;
        let reps = pick(&layers, |s| s.reps).unwrap_or(d.reps);
        Resolved {
            sets: pick(&layers, |s| s.sets).unwrap_or(d.sets),
            rep_low: reps.low(),
            rep_high: reps.high(),
            rest_seconds: pick(&layers, |s| s.rest_seconds).unwrap_or(d.rest_seconds),
            warmups: pick(&layers, |s| s.warmups).unwrap_or(d.warmups),
            progression: pick(&layers, |s| s.progression.clone())
                .unwrap_or_else(|| d.progression.clone()),
            scheme: pick(&layers, |s| s.scheme.clone()).unwrap_or_else(|| d.scheme.clone()),
            answers: pick(&layers, |s| s.answers).unwrap_or(d.answers).steps(),
            hint: pick(&layers, |s| s.hint.clone()).unwrap_or_else(|| d.hint.clone()),
            rep_ms: (pick(&layers, |s| s.rep_seconds).unwrap_or(d.rep_seconds) * 1000.0).round()
                as i32,
            phase: at.phase.map(|p| p.id.clone()),
            scale: at.phase.map_or(1.0, |p| p.scale),
        }
    }

    /// Where each of `key`'s settings comes from at `at`, by field: the
    /// path of the level that sets it, as an edit names it
    /// (`workouts[a].lifts.squat`, `phases[strength].settings`,
    /// `exercises[squat].settings`, `defaults`).
    pub fn sources(&self, key: &str, at: Context) -> Vec<(&'static str, String)> {
        let mut layers: Vec<(String, &Settings)> = Vec::new();
        if let Some((id, s)) = at.workout.and_then(|id| {
            self.workout(id)
                .and_then(|w| w.lifts.get(key))
                .map(|s| (id, s))
        }) {
            layers.push((format!("workouts[{id}].lifts.{key}"), s));
        }
        if let Some(p) = at.phase {
            if let Some(s) = p.lifts.get(key) {
                layers.push((format!("phases[{}].lifts.{key}", p.id), s));
            }
            layers.push((format!("phases[{}].settings", p.id), &p.settings));
        }
        if let Some(w) = at.workout.and_then(|id| self.workout(id)) {
            layers.push((format!("workouts[{}].settings", w.id), &w.settings));
        }
        if let Some(e) = self.exercise(key) {
            layers.push((format!("exercises[{key}].settings"), &e.settings));
        }
        Settings::FIELDS
            .into_iter()
            .map(|field| {
                let from = layers
                    .iter()
                    .find(|(_, s)| s.sets_field(field))
                    .map_or_else(|| "defaults".to_string(), |(path, _)| path.clone());
                (field, from)
            })
            .collect()
    }

    /// The phase named `id`.
    pub fn phase(&self, id: &str) -> Option<&Phase> {
        self.phases.iter().find(|p| p.id == id)
    }
}
