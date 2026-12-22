//! Each fact as it was stored in JSON, read into the message 26.52.3
//! stored it as. Most were the message's own JSON (serde's, on the frozen
//! messages); those that held a program held it as a JSON document of its
//! own, and the heart rate was packed as text.

use std::collections::BTreeMap;
use std::io::Read;

use serde::Deserialize;
use serde_json::Value;

use super::pb;
use super::pb::change_op::Op;
use super::pb::fact::Kind;
use super::pb::program_edited::Edit;

/// A fact as its JSON named it, read into its message.
pub(super) fn read(kind: &str, body: Value) -> Result<pb::Fact, String> {
    let mut one = serde_json::Map::new();
    one.insert(kind.to_string(), body);
    let fact: Fact = serde_json::from_value(Value::Object(one)).map_err(|e| e.to_string())?;
    fact.message()
}

/// Every kind a fact was stored as.
#[derive(Deserialize)]
enum Fact {
    WorkoutStarted(WorkoutStarted),
    SetStarted(pb::SetStarted),
    SetCompleted(pb::SetCompleted),
    SetEdited(pb::SetEdited),
    SetUndone(pb::SetUndone),
    RungAnswered(pb::RungAnswered),
    EffortAnswered(pb::EffortAnswered),
    LiftAnswered(pb::LiftAnswered),
    WarmupsSkipped(pb::WarmupsSkipped),
    ExercisesAdded(ExercisesAdded),
    ExerciseAdjusted(pb::ExerciseAdjusted),
    ExerciseRemoved(pb::ExerciseRemoved),
    ExercisesReordered(pb::ExercisesReordered),
    SessionSet(pb::SessionSet),
    WorkoutEnded(pb::WorkoutEnded),
    HeartRateRecorded(HeartRateRecorded),
    ProgramSet(ProgramSet),
    ProgramEdited(ProgramEdited),
    Onboarded(Onboarded),
    SettingUpdated(pb::SettingUpdated),
    HistoryImported(pb::HistoryImported),
    OverrideSet(pb::OverrideSet),
    WorkoutDiscarded(pb::WorkoutDiscarded),
    WorkoutEndMoved(pb::WorkoutEndMoved),
    WorkoutNoted(pb::WorkoutNoted),
    BodyWeightMeasured(pb::BodyWeightMeasured),
    BodyMeasureAdded(pb::BodyMeasureAdded),
    BodyMeasureEdited(pb::BodyMeasureEdited),
    BodyMeasureRemoved(pb::BodyMeasureRemoved),
    BodyMeasured(pb::BodyMeasured),
    SetsPlanned(pb::SetsPlanned),
    ExercisesGrouped(pb::ExercisesGrouped),
    ExercisesUngrouped(pb::ExercisesUngrouped),
    PhaseStarted(pb::PhaseStarted),
    ChangeProposed(ChangeProposed),
    ChangeAnswered(ChangeAnswered),
    /// Retired before 26.52.3: what was held is let go.
    ProgramSuggested(serde::de::IgnoredAny),
    SuggestionAnswered(serde::de::IgnoredAny),
}

impl Fact {
    fn message(self) -> Result<pb::Fact, String> {
        let kind = match self {
            Fact::WorkoutStarted(f) => Kind::WorkoutStarted(f.message()),
            Fact::SetStarted(f) => Kind::SetStarted(f),
            Fact::SetCompleted(f) => Kind::SetCompleted(f),
            Fact::SetEdited(f) => Kind::SetEdited(f),
            Fact::SetUndone(f) => Kind::SetUndone(f),
            Fact::RungAnswered(f) => Kind::RungAnswered(f),
            Fact::EffortAnswered(f) => Kind::EffortAnswered(f),
            Fact::LiftAnswered(f) => Kind::LiftAnswered(f),
            Fact::WarmupsSkipped(f) => Kind::WarmupsSkipped(f),
            Fact::ExercisesAdded(f) => Kind::ExercisesAdded(f.message()),
            Fact::ExerciseAdjusted(f) => Kind::ExerciseAdjusted(f),
            Fact::ExerciseRemoved(f) => Kind::ExerciseRemoved(f),
            Fact::ExercisesReordered(f) => Kind::ExercisesReordered(f),
            Fact::SessionSet(f) => Kind::SessionSet(f),
            Fact::WorkoutEnded(f) => Kind::WorkoutEnded(f),
            Fact::HeartRateRecorded(f) => Kind::HeartRateRecorded(f.message()?),
            Fact::ProgramSet(f) => Kind::ProgramSet(f.message()),
            Fact::ProgramEdited(f) => Kind::ProgramEdited(f.message()),
            Fact::Onboarded(f) => Kind::Onboarded(f.message()),
            Fact::SettingUpdated(f) => Kind::SettingUpdated(f),
            Fact::HistoryImported(f) => Kind::HistoryImported(f),
            Fact::OverrideSet(f) => Kind::OverrideSet(f),
            Fact::WorkoutDiscarded(f) => Kind::WorkoutDiscarded(f),
            Fact::WorkoutEndMoved(f) => Kind::WorkoutEndMoved(f),
            Fact::WorkoutNoted(f) => Kind::WorkoutNoted(f),
            Fact::BodyWeightMeasured(f) => Kind::BodyWeightMeasured(f),
            Fact::BodyMeasureAdded(f) => Kind::BodyMeasureAdded(f),
            Fact::BodyMeasureEdited(f) => Kind::BodyMeasureEdited(f),
            Fact::BodyMeasureRemoved(f) => Kind::BodyMeasureRemoved(f),
            Fact::BodyMeasured(f) => Kind::BodyMeasured(f),
            Fact::SetsPlanned(f) => Kind::SetsPlanned(f),
            Fact::ExercisesGrouped(f) => Kind::ExercisesGrouped(f),
            Fact::ExercisesUngrouped(f) => Kind::ExercisesUngrouped(f),
            Fact::PhaseStarted(f) => Kind::PhaseStarted(f),
            Fact::ChangeProposed(f) => Kind::ChangeProposed(f.message()),
            Fact::ChangeAnswered(f) => Kind::ChangeAnswered(f.message()?.into()),
            Fact::ProgramSuggested(_) | Fact::SuggestionAnswered(_) => {
                Kind::Retired(pb::Retired {})
            }
        };
        Ok(pb::Fact { kind: Some(kind) })
    }
}

/// A document as it was held, as the text 26.52.3 holds it.
fn document(value: &Value) -> String {
    value.to_string()
}

#[derive(Deserialize, Default)]
#[serde(default)]
struct WorkoutStarted {
    name: String,
    unit: i32,
    started_at_ms: i64,
    template_id: String,
    decisions: Vec<pb::ExerciseDecision>,
    motivation: String,
    motivation_by: String,
    rules: Option<Value>,
}

impl WorkoutStarted {
    fn message(self) -> pb::WorkoutStarted {
        pb::WorkoutStarted {
            name: self.name,
            unit: self.unit,
            started_at_ms: self.started_at_ms,
            template_id: self.template_id,
            decisions: self.decisions,
            motivation: self.motivation,
            motivation_by: self.motivation_by,
            rules_json: self.rules.as_ref().map(document).unwrap_or_default(),
        }
    }
}

#[derive(Deserialize, Default)]
#[serde(default)]
struct ExercisesAdded {
    workout_id: String,
    decisions: Vec<pb::ExerciseDecision>,
    definitions: Vec<Value>,
}

impl ExercisesAdded {
    fn message(self) -> pb::ExercisesAdded {
        pb::ExercisesAdded {
            workout_id: self.workout_id,
            decisions: self.decisions,
            definitions_json: self.definitions.iter().map(document).collect(),
        }
    }
}

#[derive(Deserialize)]
struct ProgramSet {
    program: Value,
    #[serde(default)]
    author: String,
    #[serde(default)]
    note: String,
}

impl ProgramSet {
    fn message(self) -> pb::ProgramSet {
        pb::ProgramSet {
            program_json: document(&self.program),
            author: self.author,
            note: self.note,
        }
    }
}

#[derive(Deserialize)]
struct ProgramEdited {
    edit: WorkoutsEdit,
}

#[derive(Deserialize)]
#[serde(tag = "op", rename_all = "snake_case")]
enum WorkoutsEdit {
    Save {
        workout: Value,
    },
    Delete {
        workout_id: String,
    },
    Reorder {
        workout_ids: Vec<String>,
        rotation_count: Option<i32>,
    },
    Add {
        workouts: Vec<Value>,
    },
}

impl ProgramEdited {
    fn message(self) -> pb::ProgramEdited {
        let edit = match self.edit {
            WorkoutsEdit::Save { workout } => Edit::Save(pb::program_edited::SaveWorkout {
                workout_json: document(&workout),
            }),
            WorkoutsEdit::Delete { workout_id } => {
                Edit::Delete(pb::program_edited::DeleteWorkout { workout_id })
            }
            WorkoutsEdit::Reorder {
                workout_ids,
                rotation_count,
            } => Edit::Reorder(pb::program_edited::ReorderWorkouts {
                workout_ids,
                rotation_count,
            }),
            WorkoutsEdit::Add { workouts } => Edit::Add(pb::program_edited::AddWorkouts {
                workouts_json: workouts.iter().map(document).collect(),
            }),
        };
        pb::ProgramEdited { edit: Some(edit) }
    }
}

#[derive(Deserialize, Default)]
#[serde(default)]
struct Onboarded {
    unit: i32,
    starting_weights: Vec<pb::ExerciseWeight>,
    workouts: Vec<Value>,
}

impl Onboarded {
    fn message(self) -> pb::Onboarded {
        pb::Onboarded {
            unit: self.unit,
            starting_weights: self.starting_weights,
            workouts_json: self.workouts.iter().map(document).collect(),
        }
    }
}

#[derive(Deserialize, Default)]
#[serde(default)]
struct ChangeProposed {
    ops: Vec<ChangeOp>,
    note: String,
    title: String,
    from: String,
    from_name: String,
    via: String,
    program_id: String,
}

#[derive(Deserialize)]
enum ChangeOp {
    SetProgram {
        program: Value,
        #[serde(default)]
        edits: Vec<Value>,
        #[serde(default)]
        note: String,
    },
    SetWeight(pb::OverrideSet),
    BodyWeight {
        #[serde(default)]
        weight_kg: f32,
        #[serde(default)]
        measured_at_ms: i64,
    },
    StartPhase {
        #[serde(default)]
        phase_id: String,
        #[serde(default)]
        deload: bool,
        #[serde(default)]
        utc_offset_seconds: Option<i32>,
    },
    Discard {
        #[serde(default)]
        workout_id: String,
    },
    SortLift {
        #[serde(default)]
        exercise: String,
        #[serde(default)]
        into: String,
        #[serde(default)]
        weights: BTreeMap<String, f32>,
        #[serde(default)]
        equipment: String,
    },
    Workout {
        #[serde(default)]
        workout_id: String,
        #[serde(default)]
        mutations: Vec<pb::WorkoutMutation>,
    },
}

impl ChangeProposed {
    fn message(self) -> pb::ChangeProposed {
        pb::ChangeProposed {
            ops: self.ops.into_iter().map(ChangeOp::message).collect(),
            note: self.note,
            title: self.title,
            from: self.from,
            from_name: self.from_name,
            via: self.via,
            program_id: self.program_id,
        }
    }
}

impl ChangeOp {
    fn message(self) -> pb::ChangeOp {
        let op = match self {
            ChangeOp::SetProgram {
                program,
                edits,
                note,
            } => Op::SetProgram(pb::change_op::SetProgram {
                program_json: document(&program),
                edits_json: edits.iter().map(document).collect(),
                note,
            }),
            ChangeOp::SetWeight(set) => Op::SetWeight(set),
            ChangeOp::BodyWeight {
                weight_kg,
                measured_at_ms,
            } => Op::BodyWeight(pb::change_op::BodyWeight {
                weight_kg,
                measured_at_ms,
            }),
            ChangeOp::StartPhase {
                phase_id,
                deload,
                utc_offset_seconds,
            } => Op::StartPhase(pb::change_op::StartPhase {
                phase_id,
                deload,
                utc_offset_seconds,
            }),
            ChangeOp::Discard { workout_id } => Op::Discard(pb::change_op::Discard { workout_id }),
            ChangeOp::SortLift {
                exercise,
                into,
                weights,
                equipment,
            } => Op::SortLift(pb::change_op::SortLift {
                exercise,
                into,
                weights,
                equipment,
            }),
            ChangeOp::Workout {
                workout_id,
                mutations,
            } => Op::Workout(pb::change_op::WorkoutChanges {
                workout_id,
                mutations,
            }),
        };
        pb::ChangeOp { op: Some(op) }
    }
}

#[derive(Deserialize, Default)]
#[serde(default)]
struct ChangeAnswered {
    change_id: String,
    accepted: bool,
    withdrawn: bool,
    facts: Vec<Fact>,
}

impl ChangeAnswered {
    fn message(self) -> Result<pb::ChangeAnswered, String> {
        Ok(pb::ChangeAnswered {
            change_id: self.change_id,
            accepted: self.accepted,
            withdrawn: self.withdrawn,
            facts: self
                .facts
                .into_iter()
                .map(Fact::message)
                .collect::<Result<_, _>>()?,
        })
    }
}

/// A workout's heart rate, its readings packed as text: the count, the
/// gaps and each bpm's change (zigzag), varints, zstd, base64.
#[derive(Deserialize, Default)]
#[serde(default)]
pub(super) struct HeartRateRecorded {
    pub(super) workout_id: String,
    pub(super) start_ms: i64,
    pub(super) packed: String,
}

/// The most readings a packed series unpacked to: a reading a second for
/// over a day.
const MAX_PACKED_READINGS: usize = 100_000;

impl HeartRateRecorded {
    pub(super) fn message(self) -> Result<pb::HeartRateRecorded, String> {
        let (gaps_ms, bpm_changes) = if self.packed.is_empty() {
            (Vec::new(), Vec::new())
        } else {
            unpack(&self.packed).ok_or("heart rate whose readings don't read")?
        };
        Ok(pb::HeartRateRecorded {
            workout_id: self.workout_id,
            start_ms: self.start_ms,
            gaps_ms,
            bpm_changes,
        })
    }
}

fn read_varint(bytes: &[u8], at: &mut usize) -> Option<u64> {
    let mut value = 0u64;
    for shift in (0..64).step_by(7) {
        let byte = *bytes.get(*at)?;
        *at += 1;
        value |= u64::from(byte & 0x7f) << shift;
        if byte & 0x80 == 0 {
            return Some(value);
        }
    }
    None
}

/// The gaps and each bpm's change from the one before.
fn unpack(packed: &str) -> Option<(Vec<u32>, Vec<i32>)> {
    use base64::Engine;
    let compressed = base64::engine::general_purpose::STANDARD
        .decode(packed)
        .ok()?;
    let mut raw = Vec::new();
    zstd::Decoder::new(compressed.as_slice())
        .ok()?
        .take((MAX_PACKED_READINGS * 12) as u64)
        .read_to_end(&mut raw)
        .ok()?;
    let mut at = 0;
    let count = usize::try_from(read_varint(&raw, &mut at)?).ok()?;
    if count > MAX_PACKED_READINGS {
        return None;
    }
    let mut gaps = Vec::with_capacity(count.saturating_sub(1));
    for _ in 1..count.max(1) {
        gaps.push(u32::try_from(read_varint(&raw, &mut at)?).ok()?);
    }
    let mut changes = Vec::with_capacity(count);
    for _ in 0..count {
        let z = u32::try_from(read_varint(&raw, &mut at)?).ok()?;
        changes.push(((z >> 1) as i32) ^ -((z & 1) as i32));
    }
    Some((gaps, changes))
}
