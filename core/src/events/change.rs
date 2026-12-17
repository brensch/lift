//! Changes sent to the account, and their answers.

use super::*;

/// Changes sent to the account, by the person's own assistant, a friend
/// they let in or that friend's assistant, waiting for the person: nothing of it happens until they
/// say yes (`ChangeAnswered`), and then all of it, through the same calls
/// the person's own writes make, or none. Recorded by the server in the
/// account it's for. Its id is the event's.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct ChangeProposed {
    /// What it does, in order, as decided when it was sent.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub ops: Vec<ChangeOp>,
    /// Their one line on why, to the person.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub note: String,
    /// What it's called where it's listed.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub title: String,
    /// Whose it is: `person:<user id>`, the account's own person for a
    /// change by their own assistant.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub from: String,
    /// What to call them, as they were then.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub from_name: String,
    /// The assistant that made it, as it calls itself (a claim, not
    /// checked); empty when the person made it themselves.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub via: String,
    /// The programme it was made against (the `ProgramSet` event's id;
    /// empty for the built-in one): when the account's has moved since,
    /// the app says so first.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub program_id: String,
}

/// The most ops one change holds.
pub const MAX_CHANGE_OPS: usize = 20;

/// The most workout changes one op holds.
pub const MAX_CHANGE_MUTATIONS: usize = 100;

/// The largest programme one op holds, as compact JSON: several times any
/// real one.
pub const MAX_CHANGE_PROGRAM_BYTES: usize = 200_000;

impl ChangeProposed {
    /// Within the caps, and every programme in it one the core would set.
    pub fn is_sane(&self) -> bool {
        (1..=MAX_CHANGE_OPS).contains(&self.ops.len())
            && self.ops.iter().all(|op| match op {
                ChangeOp::SetProgram { program, edits, .. } => {
                    edits.len() <= crate::program::edit::MAX_EDITS
                        && serde_json::to_vec(edits)
                            .is_ok_and(|b| b.len() <= MAX_CHANGE_PROGRAM_BYTES)
                        && serde_json::to_vec(program)
                            .is_ok_and(|b| b.len() <= MAX_CHANGE_PROGRAM_BYTES)
                        && crate::program::check(program).iter().all(|p| !p.error)
                }
                ChangeOp::Workout { mutations, .. } => {
                    (1..=MAX_CHANGE_MUTATIONS).contains(&mutations.len())
                }
                _ => true,
            })
    }
}

/// One thing a sent change does: a call the person could have made
/// themselves, decided when it was sent (a library plan already its
/// programme, every time filled in).
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub enum ChangeOp {
    /// The whole programme, set by the sender with their note. Made as
    /// edits to the one they had then, it holds those too, and they are
    /// what is accepted, on the programme as it is by then: what the
    /// person changed meanwhile stays.
    SetProgram {
        program: ProgramRef,
        #[serde(default, skip_serializing_if = "Vec::is_empty")]
        edits: Vec<serde_json::Value>,
        #[serde(default, skip_serializing_if = "crate::is_default")]
        note: String,
    },
    /// A lift's weight and reps by hand (as `OverrideSet`).
    SetByHand(OverrideSet),
    BodyWeight {
        #[serde(default, skip_serializing_if = "crate::is_default")]
        weight_kg: f32,
        #[serde(default, skip_serializing_if = "crate::is_default")]
        measured_at_ms: i64,
    },
    /// As `StartPhaseRequest`: a phase from now, or a deload now.
    StartPhase {
        #[serde(default, skip_serializing_if = "crate::is_default")]
        phase_id: String,
        #[serde(default, skip_serializing_if = "crate::is_default")]
        deload: bool,
        #[serde(default, skip_serializing_if = "crate::is_default")]
        utc_offset_seconds: Option<i32>,
    },
    Discard {
        #[serde(default, skip_serializing_if = "crate::is_default")]
        workout_id: String,
    },
    /// What a lift an import made is (as `SortExerciseRequest`): `into`,
    /// another lift all along; else one of its own, with the muscles it
    /// trains and what loads it when the import guessed them wrong.
    SortLift {
        #[serde(default, skip_serializing_if = "crate::is_default")]
        exercise: String,
        #[serde(default, skip_serializing_if = "crate::is_default")]
        into: String,
        #[serde(default, skip_serializing_if = "crate::is_default")]
        weights: std::collections::BTreeMap<String, f32>,
        #[serde(default, skip_serializing_if = "crate::is_default")]
        equipment: String,
    },
    /// Changes to one workout (the one under way, or a finished one's
    /// done sets corrected).
    Workout {
        #[serde(default, skip_serializing_if = "crate::is_default")]
        workout_id: String,
        #[serde(default, skip_serializing_if = "crate::is_default")]
        mutations: Vec<WorkoutMutation>,
    },
}

/// The answer to a sent change: accepted (what it does recorded just
/// before this), declined, or withdrawn (the sender's access taken away,
/// or a newer programme from them replacing it).
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct ChangeAnswered {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub change_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub accepted: bool,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub withdrawn: bool,
    /// Accepted: what it does to the account, as decided when it was
    /// accepted, folded with the answer or not at all. A change withdrawn
    /// or answered on another device before this reached the account
    /// folds as nothing, what it does included. Its changes to a workout
    /// under way are not here: they are that workout's own events, after
    /// this one.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub facts: Vec<Fact>,
}

/// The most facts an accepted change carries: a lift sorted into another
/// throws away each workout it was in and imports it again.
pub const MAX_ANSWER_FACTS: usize = 10_000;

impl ChangeAnswered {
    /// Whether `fact` is one an accepted change carries: what changes the
    /// account outside a workout under way.
    pub fn carries(fact: &Fact) -> bool {
        matches!(
            fact,
            Fact::ProgramSet(_)
                | Fact::OverrideSet(_)
                | Fact::BodyWeightMeasured(_)
                | Fact::PhaseStarted(_)
                | Fact::WorkoutDiscarded(_)
                | Fact::HistoryImported(_)
        )
    }
}
