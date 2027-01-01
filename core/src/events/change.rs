//! Changes sent to the account, and their answers.

use std::collections::BTreeMap;

use serde_json::Value;

use super::wire::{document, read_document, AsMessage};
use super::Fact;
use crate::pb;
use crate::pb::change_op::{
    BodyWeight, Discard, Op, SetProgram, SortLift, StartPhase, WorkoutChanges,
};
use crate::pb::{OverrideSet, WorkoutMutation};
use crate::program::ProgramRef;

/// Changes sent to the account, by the person's own assistant, a friend
/// they let in or that friend's assistant, waiting for the person: nothing of it happens until they
/// say yes (`ChangeAnswered`), and then all of it, through the same calls
/// the person's own writes make, or none. Recorded by the server in the
/// account it's for. Its id is the event's.
#[derive(Clone, Debug, PartialEq, Default)]
pub struct ChangeProposed {
    /// What it does, in order, as decided when it was sent.
    pub ops: Vec<ChangeOp>,
    /// Their one line on why, to the person.
    pub note: String,
    /// What it's called where it's listed.
    pub title: String,
    /// Whose it is: `person:<user id>`, the account's own person for a
    /// change by their own assistant.
    pub from: String,
    /// What to call them, as they were then.
    pub from_name: String,
    /// The assistant that made it, as it calls itself (a claim, not
    /// checked); empty when the person made it themselves.
    pub via: String,
    /// The programme it was made against (the `ProgramSet` event's id;
    /// empty for the built-in one): when the account's has moved since,
    /// the app says so first.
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
    /// Whether it sets a programme whole: one made as edits goes on the
    /// programme as it is.
    pub fn sets_whole_program(&self) -> bool {
        self.ops
            .iter()
            .any(|op| matches!(op, ChangeOp::SetProgram { edits, .. } if edits.is_empty()))
    }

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
#[derive(Clone, Debug, PartialEq)]
pub enum ChangeOp {
    /// The whole programme, set by the sender with their note. Made as
    /// edits to the one they had then, it holds those too, and they are
    /// what is accepted, on the programme as it is by then: what the
    /// person changed meanwhile stays.
    SetProgram {
        program: ProgramRef,
        edits: Vec<Value>,
        note: String,
    },
    /// A lift's weight and reps set (as `OverrideSet`).
    SetWeight(OverrideSet),
    BodyWeight {
        weight_kg: f32,
        measured_at_ms: i64,
    },
    /// As `StartPhaseRequest`: a phase from now, or a deload now.
    StartPhase {
        phase_id: String,
        deload: bool,
        utc_offset_seconds: Option<i32>,
    },
    Discard {
        workout_id: String,
    },
    /// What a lift an import made is (as `SortExerciseRequest`): `into`,
    /// another lift all along; else one of its own, with the muscles it
    /// trains and what loads it when the import guessed them wrong.
    SortLift {
        exercise: String,
        into: String,
        weights: BTreeMap<String, f32>,
        equipment: String,
    },
    /// Changes to one workout (the one under way, or a finished one's
    /// done sets corrected).
    Workout {
        workout_id: String,
        mutations: Vec<WorkoutMutation>,
    },
}

/// The answer to a sent change: accepted (what it does recorded just
/// before this), declined, or withdrawn (the sender's access taken away,
/// or a newer programme from them replacing it).
#[derive(Clone, Debug, PartialEq, Default)]
pub struct ChangeAnswered {
    pub change_id: String,
    pub accepted: bool,
    pub withdrawn: bool,
    /// Accepted: what it does to the account, as decided when it was
    /// accepted, folded with the answer or not at all. A change withdrawn
    /// or answered on another device before this reached the account
    /// folds as nothing, what it does included. Its changes to a workout
    /// under way are not here: they are that workout's own events, after
    /// this one.
    pub facts: Vec<Fact>,
    /// Withdrawn for another from the same sender, this change, which took
    /// its place: accepted without knowing that (offline), it counts whole
    /// and withdraws the other.
    pub replaced_by: String,
    /// What it did, in lines, as its card said it.
    pub said: Vec<String>,
}

/// The most lines [`ChangeAnswered::said`] holds, and the longest one.
pub const MAX_SAID: (usize, usize) = (40, 400);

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
                | Fact::ExerciseEdited(_)
                | Fact::OwnExerciseRemoved(_)
                | Fact::MuscleGroupEdited(_)
                | Fact::MuscleGroupRemoved(_)
                | Fact::MuscleGroupsOrdered(_)
        )
    }
}

impl AsMessage for ChangeProposed {
    type Message = pb::ChangeProposed;

    fn to_message(&self) -> pb::ChangeProposed {
        let ChangeProposed {
            ops,
            note,
            title,
            from,
            from_name,
            via,
            program_id,
        } = self;
        pb::ChangeProposed {
            ops: ops.iter().map(ChangeOp::to_message).collect(),
            note: note.clone(),
            title: title.clone(),
            from: from.clone(),
            from_name: from_name.clone(),
            via: via.clone(),
            program_id: program_id.clone(),
        }
    }

    fn from_message(message: pb::ChangeProposed) -> Result<Self, String> {
        let pb::ChangeProposed {
            ops,
            note,
            title,
            from,
            from_name,
            via,
            program_id,
        } = message;
        Ok(ChangeProposed {
            ops: ops
                .into_iter()
                .map(ChangeOp::from_message)
                .collect::<Result<_, _>>()?,
            note,
            title,
            from,
            from_name,
            via,
            program_id,
        })
    }
}

impl AsMessage for ChangeOp {
    type Message = pb::ChangeOp;

    fn to_message(&self) -> pb::ChangeOp {
        let op = match self {
            ChangeOp::SetProgram {
                program,
                edits,
                note,
            } => Op::SetProgram(SetProgram {
                program_json: document(&**program),
                edits_json: edits.iter().map(Value::to_string).collect(),
                note: note.clone(),
            }),
            ChangeOp::SetWeight(set) => Op::SetWeight(set.clone()),
            ChangeOp::BodyWeight {
                weight_kg,
                measured_at_ms,
            } => Op::BodyWeight(BodyWeight {
                weight_kg: *weight_kg,
                measured_at_ms: *measured_at_ms,
            }),
            ChangeOp::StartPhase {
                phase_id,
                deload,
                utc_offset_seconds,
            } => Op::StartPhase(StartPhase {
                phase_id: phase_id.clone(),
                deload: *deload,
                utc_offset_seconds: *utc_offset_seconds,
            }),
            ChangeOp::Discard { workout_id } => Op::Discard(Discard {
                workout_id: workout_id.clone(),
            }),
            ChangeOp::SortLift {
                exercise,
                into,
                weights,
                equipment,
            } => Op::SortLift(SortLift {
                exercise: exercise.clone(),
                into: into.clone(),
                weights: weights.clone(),
                equipment: equipment.clone(),
            }),
            ChangeOp::Workout {
                workout_id,
                mutations,
            } => Op::Workout(WorkoutChanges {
                workout_id: workout_id.clone(),
                mutations: mutations.clone(),
            }),
        };
        pb::ChangeOp { op: Some(op) }
    }

    fn from_message(message: pb::ChangeOp) -> Result<Self, String> {
        Ok(match message.op.ok_or("a change that does nothing")? {
            Op::SetProgram(SetProgram {
                program_json,
                edits_json,
                note,
            }) => ChangeOp::SetProgram {
                program: ProgramRef::new(read_document(&program_json)?),
                edits: edits_json
                    .iter()
                    .map(|json| read_document(json))
                    .collect::<Result<_, _>>()?,
                note,
            },
            Op::SetWeight(set) => ChangeOp::SetWeight(set),
            Op::BodyWeight(BodyWeight {
                weight_kg,
                measured_at_ms,
            }) => ChangeOp::BodyWeight {
                weight_kg,
                measured_at_ms,
            },
            Op::StartPhase(StartPhase {
                phase_id,
                deload,
                utc_offset_seconds,
            }) => ChangeOp::StartPhase {
                phase_id,
                deload,
                utc_offset_seconds,
            },
            Op::Discard(Discard { workout_id }) => ChangeOp::Discard { workout_id },
            Op::SortLift(SortLift {
                exercise,
                into,
                weights,
                equipment,
            }) => ChangeOp::SortLift {
                exercise,
                into,
                weights,
                equipment,
            },
            Op::Workout(WorkoutChanges {
                workout_id,
                mutations,
            }) => ChangeOp::Workout {
                workout_id,
                mutations,
            },
        })
    }
}

impl AsMessage for ChangeAnswered {
    type Message = pb::ChangeAnswered;

    fn to_message(&self) -> pb::ChangeAnswered {
        let ChangeAnswered {
            change_id,
            accepted,
            withdrawn,
            facts,
            replaced_by,
            said,
        } = self;
        pb::ChangeAnswered {
            change_id: change_id.clone(),
            accepted: *accepted,
            withdrawn: *withdrawn,
            facts: facts.iter().map(Fact::to_message).collect(),
            replaced_by: replaced_by.clone(),
            said: said.clone(),
        }
    }

    /// An answer carrying an answer doesn't read: what a change carries is
    /// never one, so a fact nests at most once.
    fn from_message(message: pb::ChangeAnswered) -> Result<Self, String> {
        let pb::ChangeAnswered {
            change_id,
            accepted,
            withdrawn,
            facts,
            replaced_by,
            said,
        } = message;
        let facts = facts
            .into_iter()
            .map(Fact::from_message)
            .collect::<Result<Vec<_>, _>>()?;
        if facts.iter().any(|f| matches!(f, Fact::ChangeAnswered(_))) {
            return Err("an answer carrying an answer".into());
        }
        Ok(ChangeAnswered {
            change_id,
            accepted,
            withdrawn,
            facts,
            replaced_by,
            said,
        })
    }
}
