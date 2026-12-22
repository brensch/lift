//! An event as it is stored and sent: `Event` in
//! `proto/workout/v1/events.proto`.
//!
//! The envelope (seq, id, time) and the fact are read here, field by field,
//! rather than by prost's `Event`: a fact of a kind this version doesn't
//! know is kept as its fields' bytes (`Fact::Unknown`), and written again
//! exactly as they came, where prost would drop it. So an older phone, or
//! the server before the release that knows it, stores and passes on a
//! newer app's event unchanged; only the seq the server gives it is
//! written anew. A known fact is its message, decoded by prost; a field of
//! it this version doesn't know is not kept, as JSON didn't keep one.
//!
//! The facts that hold a program, or a part of one, are moved to and from
//! their messages here, the program as its JSON document.

use prost::encoding::{decode_key, decode_varint, encode_key, encode_varint, WireType};
use prost::Message;

use super::*;
use crate::pb;

/// An event, as stored and sent.
pub fn encode(event: &Event) -> Vec<u8> {
    let mut out = Vec::new();
    encode_into(event, &mut out);
    out
}

/// [encode], onto the end of `out`.
pub fn encode_into(event: &Event, out: &mut Vec<u8>) {
    pb::Event {
        seq: event.seq,
        id: event.id.clone(),
        at_ms: event.at_ms,
        fact: None,
    }
    .encode_raw(out);
    match &event.fact {
        Fact::Unknown(unknown) => out.extend_from_slice(&unknown.fields),
        fact => {
            let (number, body) = fact_body(fact);
            put_bytes(number, &body, out);
        }
    }
}

/// An event as stored or sent. One whose fact is of a kind this version
/// doesn't know reads, as `Fact::Unknown`; one of a known kind that doesn't
/// read as it, or holding no fact, doesn't.
pub fn decode(bytes: &[u8]) -> Result<Event, String> {
    let (mut seq, mut id, mut at_ms) = (0, String::new(), 0);
    let mut known = None;
    let mut rest = Vec::new();
    let mut at = bytes;
    while !at.is_empty() {
        let start = at;
        let (number, field) = next_field(&mut at)?;
        match (number, field) {
            (1, Field::Varint(v)) => seq = v as i64,
            (2, Field::Bytes(b)) => {
                id = String::from_utf8(b.to_vec()).map_err(|_| "an id that isn't text")?
            }
            (3, Field::Varint(v)) => at_ms = v as i64,
            (1..=3, _) => return Err(format!("field {number} of the wrong type")),
            (n, Field::Bytes(body)) if known_kind(n) => known = Some((n, body)),
            _ => rest.extend_from_slice(&start[..start.len() - at.len()]),
        }
    }
    let fact = match known {
        Some((number, body)) => fact_of(number, body)?,
        None if rest.is_empty() => return Err("an event holds one fact".into()),
        None => Fact::Unknown(UnknownFact { fields: rest }),
    };
    Ok(Event {
        seq,
        id,
        at_ms,
        fact,
    })
}

/// A field of a message, as it came.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Field<'a> {
    Varint(u64),
    Bytes(&'a [u8]),
    Fixed,
}

/// The fields of a message in order, each by its number; stops at the
/// first that doesn't read.
pub fn fields(bytes: &[u8]) -> impl Iterator<Item = Result<(u32, Field<'_>), String>> {
    let mut at = bytes;
    let mut failed = false;
    std::iter::from_fn(move || {
        if at.is_empty() || failed {
            return None;
        }
        let next = next_field(&mut at);
        failed = next.is_err();
        Some(next)
    })
}

fn next_field<'a>(at: &mut &'a [u8]) -> Result<(u32, Field<'a>), String> {
    let bad = |e: prost::DecodeError| e.to_string();
    let (number, wire_type) = decode_key(at).map_err(bad)?;
    let field = match wire_type {
        WireType::Varint => Field::Varint(decode_varint(at).map_err(bad)?),
        WireType::LengthDelimited => {
            let len = usize::try_from(decode_varint(at).map_err(bad)?)
                .map_err(|_| "a field too long")?;
            if len > at.len() {
                return Err("a field past the end".into());
            }
            let (body, after) = at.split_at(len);
            *at = after;
            Field::Bytes(body)
        }
        WireType::ThirtyTwoBit | WireType::SixtyFourBit => {
            let len = if wire_type == WireType::ThirtyTwoBit { 4 } else { 8 };
            if len > at.len() {
                return Err("a field past the end".into());
            }
            *at = &at[len..];
            Field::Fixed
        }
        WireType::StartGroup | WireType::EndGroup => return Err("a group".into()),
    };
    Ok((number, field))
}

/// A length-delimited field, onto the end of `out`.
pub fn put_bytes(number: u32, body: &[u8], out: &mut Vec<u8>) {
    encode_key(number, WireType::LengthDelimited, out);
    encode_varint(body.len() as u64, out);
    out.extend_from_slice(body);
}

/// Every kind this version knows, by its number in the event's oneof.
fn known_kind(number: u32) -> bool {
    (4..=39).contains(&number)
}

fn json<T: Serialize>(value: &T) -> String {
    // Plain data with text keys: can't fail.
    serde_json::to_string(value).unwrap_or_default()
}

fn from_json<T: serde::de::DeserializeOwned>(json: &str) -> Result<T, String> {
    serde_json::from_str(json).map_err(|e| e.to_string())
}

fn fact_body(fact: &Fact) -> (u32, Vec<u8>) {
    match fact {
        Fact::WorkoutStarted(f) => (4, workout_started(f).encode_to_vec()),
        Fact::SetStarted(f) => (5, f.encode_to_vec()),
        Fact::SetCompleted(f) => (6, f.encode_to_vec()),
        Fact::SetEdited(f) => (7, f.encode_to_vec()),
        Fact::SetUndone(f) => (8, f.encode_to_vec()),
        Fact::RungAnswered(f) => (9, f.encode_to_vec()),
        Fact::EffortAnswered(f) => (10, f.encode_to_vec()),
        Fact::LiftAnswered(f) => (11, f.encode_to_vec()),
        Fact::WarmupsSkipped(f) => (12, f.encode_to_vec()),
        Fact::ExercisesAdded(f) => (13, exercises_added(f).encode_to_vec()),
        Fact::ExerciseAdjusted(f) => (14, f.encode_to_vec()),
        Fact::ExerciseRemoved(f) => (15, f.encode_to_vec()),
        Fact::ExercisesReordered(f) => (16, f.encode_to_vec()),
        Fact::SessionSet(f) => (17, f.encode_to_vec()),
        Fact::WorkoutEnded(f) => (18, f.encode_to_vec()),
        Fact::HeartRateRecorded(f) => (19, f.encode_to_vec()),
        Fact::ProgramSet(f) => (20, program_set(f).encode_to_vec()),
        Fact::ProgramEdited(f) => (21, program_edited(f).encode_to_vec()),
        Fact::Onboarded(f) => (22, onboarded(f).encode_to_vec()),
        Fact::SettingUpdated(f) => (23, f.encode_to_vec()),
        Fact::HistoryImported(f) => (24, f.encode_to_vec()),
        Fact::OverrideSet(f) => (25, f.encode_to_vec()),
        Fact::WorkoutDiscarded(f) => (26, f.encode_to_vec()),
        Fact::WorkoutEndMoved(f) => (27, f.encode_to_vec()),
        Fact::WorkoutNoted(f) => (28, f.encode_to_vec()),
        Fact::BodyWeightMeasured(f) => (29, f.encode_to_vec()),
        Fact::BodyMeasureAdded(f) => (30, f.encode_to_vec()),
        Fact::BodyMeasureEdited(f) => (31, f.encode_to_vec()),
        Fact::BodyMeasureRemoved(f) => (32, f.encode_to_vec()),
        Fact::BodyMeasured(f) => (33, f.encode_to_vec()),
        Fact::SetsPlanned(f) => (34, f.encode_to_vec()),
        Fact::ExercisesGrouped(f) => (35, f.encode_to_vec()),
        Fact::ExercisesUngrouped(f) => (36, f.encode_to_vec()),
        Fact::PhaseStarted(f) => (37, f.encode_to_vec()),
        Fact::ChangeProposed(f) => (38, change_proposed(f).encode_to_vec()),
        Fact::ChangeAnswered(f) => (39, change_answered(f)),
        // Written by `encode_into` as its fields came.
        Fact::Unknown(_) => (0, Vec::new()),
    }
}

fn fact_of(number: u32, body: &[u8]) -> Result<Fact, String> {
    fn read<M: Message + Default>(body: &[u8]) -> Result<M, String> {
        M::decode(body).map_err(|e| e.to_string())
    }
    Ok(match number {
        4 => Fact::WorkoutStarted(workout_started_of(read(body)?)?),
        5 => Fact::SetStarted(read(body)?),
        6 => Fact::SetCompleted(read(body)?),
        7 => Fact::SetEdited(read(body)?),
        8 => Fact::SetUndone(read(body)?),
        9 => Fact::RungAnswered(read(body)?),
        10 => Fact::EffortAnswered(read(body)?),
        11 => Fact::LiftAnswered(read(body)?),
        12 => Fact::WarmupsSkipped(read(body)?),
        13 => Fact::ExercisesAdded(exercises_added_of(read(body)?)?),
        14 => Fact::ExerciseAdjusted(read(body)?),
        15 => Fact::ExerciseRemoved(read(body)?),
        16 => Fact::ExercisesReordered(read(body)?),
        17 => Fact::SessionSet(read(body)?),
        18 => Fact::WorkoutEnded(read(body)?),
        19 => Fact::HeartRateRecorded(read(body)?),
        20 => Fact::ProgramSet(program_set_of(read(body)?)?),
        21 => Fact::ProgramEdited(program_edited_of(read(body)?)?),
        22 => Fact::Onboarded(onboarded_of(read(body)?)?),
        23 => Fact::SettingUpdated(read(body)?),
        24 => Fact::HistoryImported(read(body)?),
        25 => Fact::OverrideSet(read(body)?),
        26 => Fact::WorkoutDiscarded(read(body)?),
        27 => Fact::WorkoutEndMoved(read(body)?),
        28 => Fact::WorkoutNoted(read(body)?),
        29 => Fact::BodyWeightMeasured(read(body)?),
        30 => Fact::BodyMeasureAdded(read(body)?),
        31 => Fact::BodyMeasureEdited(read(body)?),
        32 => Fact::BodyMeasureRemoved(read(body)?),
        33 => Fact::BodyMeasured(read(body)?),
        34 => Fact::SetsPlanned(read(body)?),
        35 => Fact::ExercisesGrouped(read(body)?),
        36 => Fact::ExercisesUngrouped(read(body)?),
        37 => Fact::PhaseStarted(read(body)?),
        38 => Fact::ChangeProposed(change_proposed_of(read(body)?)?),
        39 => Fact::ChangeAnswered(change_answered_of(body)?),
        n => return Err(format!("no fact {n}")),
    })
}

fn workout_started(f: &WorkoutStarted) -> pb::WorkoutStarted {
    pb::WorkoutStarted {
        name: f.name.clone(),
        unit: f.unit,
        started_at_ms: f.started_at_ms,
        template_id: f.template_id.clone(),
        decisions: f.decisions.clone(),
        motivation: f.motivation.clone(),
        motivation_by: f.motivation_by.clone(),
        rules_json: f.rules.as_ref().map(json).unwrap_or_default(),
    }
}

fn workout_started_of(m: pb::WorkoutStarted) -> Result<WorkoutStarted, String> {
    Ok(WorkoutStarted {
        name: m.name,
        unit: m.unit,
        started_at_ms: m.started_at_ms,
        template_id: m.template_id,
        decisions: m.decisions,
        motivation: m.motivation,
        motivation_by: m.motivation_by,
        rules: match m.rules_json.as_str() {
            "" => None,
            rules => Some(Box::new(from_json(rules)?)),
        },
    })
}

fn exercises_added(f: &ExercisesAdded) -> pb::ExercisesAdded {
    pb::ExercisesAdded {
        workout_id: f.workout_id.clone(),
        decisions: f.decisions.clone(),
        definitions_json: f.definitions.iter().map(json).collect(),
    }
}

fn exercises_added_of(m: pb::ExercisesAdded) -> Result<ExercisesAdded, String> {
    Ok(ExercisesAdded {
        workout_id: m.workout_id,
        decisions: m.decisions,
        definitions: m
            .definitions_json
            .iter()
            .map(|d| from_json(d))
            .collect::<Result<_, _>>()?,
    })
}

fn program_set(f: &ProgramSet) -> pb::ProgramSet {
    pb::ProgramSet {
        program_json: json(&f.program),
        author: f.author.clone(),
        note: f.note.clone(),
    }
}

fn program_set_of(m: pb::ProgramSet) -> Result<ProgramSet, String> {
    Ok(ProgramSet {
        program: from_json(&m.program_json)?,
        author: m.author,
        note: m.note,
    })
}

fn program_edited(f: &ProgramEdited) -> pb::ProgramEdited {
    use pb::program_edited::{AddWorkouts, DeleteWorkout, Edit, ReorderWorkouts, SaveWorkout};
    let edit = match &f.edit {
        WorkoutsEdit::Save { workout } => Edit::Save(SaveWorkout {
            workout_json: json(workout),
        }),
        WorkoutsEdit::Delete { workout_id } => Edit::Delete(DeleteWorkout {
            workout_id: workout_id.clone(),
        }),
        WorkoutsEdit::Reorder {
            workout_ids,
            rotation_count,
        } => Edit::Reorder(ReorderWorkouts {
            workout_ids: workout_ids.clone(),
            rotation_count: *rotation_count,
        }),
        WorkoutsEdit::Add { workouts } => Edit::Add(AddWorkouts {
            workouts_json: workouts.iter().map(json).collect(),
        }),
    };
    pb::ProgramEdited { edit: Some(edit) }
}

fn program_edited_of(m: pb::ProgramEdited) -> Result<ProgramEdited, String> {
    use pb::program_edited::Edit;
    let edit = match m.edit.ok_or("an edit that does nothing")? {
        Edit::Save(save) => WorkoutsEdit::Save {
            workout: from_json(&save.workout_json)?,
        },
        Edit::Delete(delete) => WorkoutsEdit::Delete {
            workout_id: delete.workout_id,
        },
        Edit::Reorder(reorder) => WorkoutsEdit::Reorder {
            workout_ids: reorder.workout_ids,
            rotation_count: reorder.rotation_count,
        },
        Edit::Add(add) => WorkoutsEdit::Add {
            workouts: add
                .workouts_json
                .iter()
                .map(|w| from_json(w))
                .collect::<Result<_, _>>()?,
        },
    };
    Ok(ProgramEdited { edit })
}

fn onboarded(f: &Onboarded) -> pb::Onboarded {
    pb::Onboarded {
        unit: f.unit,
        starting_weights: f.starting_weights.clone(),
        workouts_json: f.workouts.iter().map(json).collect(),
    }
}

fn onboarded_of(m: pb::Onboarded) -> Result<Onboarded, String> {
    Ok(Onboarded {
        unit: m.unit,
        starting_weights: m.starting_weights,
        workouts: m
            .workouts_json
            .iter()
            .map(|w| from_json(w))
            .collect::<Result<_, _>>()?,
    })
}

fn change_proposed(f: &ChangeProposed) -> pb::ChangeProposed {
    use pb::change_op::{BodyWeight, Discard, Op, SetProgram, SortLift, StartPhase};
    let ops = f
        .ops
        .iter()
        .map(|op| {
            let op = match op {
                ChangeOp::SetProgram {
                    program,
                    edits,
                    note,
                } => Op::SetProgram(SetProgram {
                    program_json: json(program),
                    edits_json: edits.iter().map(json).collect(),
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
                } => Op::Workout(pb::change_op::WorkoutChanges {
                    workout_id: workout_id.clone(),
                    mutations: mutations.clone(),
                }),
            };
            pb::ChangeOp { op: Some(op) }
        })
        .collect();
    pb::ChangeProposed {
        ops,
        note: f.note.clone(),
        title: f.title.clone(),
        from: f.from.clone(),
        from_name: f.from_name.clone(),
        via: f.via.clone(),
        program_id: f.program_id.clone(),
    }
}

fn change_proposed_of(m: pb::ChangeProposed) -> Result<ChangeProposed, String> {
    use pb::change_op::Op;
    let ops = m
        .ops
        .into_iter()
        .map(|op| {
            Ok(match op.op.ok_or("a change that does nothing")? {
                Op::SetProgram(set) => ChangeOp::SetProgram {
                    program: from_json(&set.program_json)?,
                    edits: set
                        .edits_json
                        .iter()
                        .map(|e| from_json(e))
                        .collect::<Result<_, _>>()?,
                    note: set.note,
                },
                Op::SetWeight(set) => ChangeOp::SetWeight(set),
                Op::BodyWeight(body) => ChangeOp::BodyWeight {
                    weight_kg: body.weight_kg,
                    measured_at_ms: body.measured_at_ms,
                },
                Op::StartPhase(start) => ChangeOp::StartPhase {
                    phase_id: start.phase_id,
                    deload: start.deload,
                    utc_offset_seconds: start.utc_offset_seconds,
                },
                Op::Discard(discard) => ChangeOp::Discard {
                    workout_id: discard.workout_id,
                },
                Op::SortLift(sort) => ChangeOp::SortLift {
                    exercise: sort.exercise,
                    into: sort.into,
                    weights: sort.weights,
                    equipment: sort.equipment,
                },
                Op::Workout(workout) => ChangeOp::Workout {
                    workout_id: workout.workout_id,
                    mutations: workout.mutations,
                },
            })
        })
        .collect::<Result<_, String>>()?;
    Ok(ChangeProposed {
        ops,
        note: m.note,
        title: m.title,
        from: m.from,
        from_name: m.from_name,
        via: m.via,
        program_id: m.program_id,
    })
}

/// Written by hand, as its facts are events of their own (each only its
/// fact): one of a kind this version doesn't know is kept as it came.
fn change_answered(f: &ChangeAnswered) -> Vec<u8> {
    let mut out = pb::ChangeAnswered {
        change_id: f.change_id.clone(),
        accepted: f.accepted,
        withdrawn: f.withdrawn,
        facts: Vec::new(),
    }
    .encode_to_vec();
    for fact in &f.facts {
        let event = Event {
            seq: 0,
            id: String::new(),
            at_ms: 0,
            fact: fact.clone(),
        };
        put_bytes(4, &encode(&event), &mut out);
    }
    out
}

fn change_answered_of(body: &[u8]) -> Result<ChangeAnswered, String> {
    let mut answered = ChangeAnswered::default();
    for field in fields(body) {
        match field? {
            (1, Field::Bytes(id)) => {
                answered.change_id =
                    String::from_utf8(id.to_vec()).map_err(|_| "an id that isn't text")?
            }
            (2, Field::Varint(v)) => answered.accepted = v != 0,
            (3, Field::Varint(v)) => answered.withdrawn = v != 0,
            (4, Field::Bytes(event)) => answered.facts.push(decode(event)?.fact),
            (1..=4, _) => return Err("a change's answer that doesn't read".into()),
            _ => {}
        }
    }
    Ok(answered)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn event(fact: Fact) -> Event {
        Event {
            seq: 7,
            id: "e7".into(),
            at_ms: 1_800_000_000_000,
            fact,
        }
    }

    #[test]
    fn an_event_reads_back_as_it_was() {
        let events = [
            event(Fact::SetCompleted(SetCompleted {
                workout_id: "w".into(),
                proposed_set_id: "p".into(),
                actual_reps: 5,
                actual_weight: 135.5,
                completed_at_ms: 1_800_000_000_100,
            })),
            event(Fact::ChangeAnswered(ChangeAnswered {
                change_id: "c".into(),
                accepted: true,
                withdrawn: false,
                facts: vec![Fact::WorkoutDiscarded(WorkoutDiscarded {
                    workout_id: "w".into(),
                    author: "person:sam".into(),
                })],
            })),
            event(Fact::ProgramEdited(ProgramEdited {
                edit: WorkoutsEdit::Reorder {
                    workout_ids: vec!["a".into(), "b".into()],
                    rotation_count: Some(1),
                },
            })),
        ];
        for event in events {
            assert_eq!(decode(&encode(&event)).unwrap(), event);
        }
    }

    /// A newer app's kind of fact, and a field of the envelope this version
    /// doesn't know: kept, their bytes unchanged, also inside an accepted
    /// change.
    #[test]
    fn a_fact_of_an_unknown_kind_is_written_again_as_it_came() {
        let mut newer = pb::Event {
            seq: 3,
            id: "e3".into(),
            at_ms: 5,
            fact: None,
        }
        .encode_to_vec();
        put_bytes(99, b"\x0a\x01w\x10\x2a", &mut newer);
        encode_key(60, WireType::Varint, &mut newer);
        encode_varint(1, &mut newer);
        let read = decode(&newer).unwrap();
        assert!(matches!(read.fact, Fact::Unknown(_)));
        assert_eq!(read.fact.name(), "Unknown");
        assert_eq!(encode(&read), newer, "unchanged");

        let mut answer = pb::ChangeAnswered {
            change_id: "c".into(),
            accepted: true,
            ..Default::default()
        }
        .encode_to_vec();
        put_bytes(4, &newer, &mut answer);
        let mut event = pb::Event {
            seq: 4,
            id: "e4".into(),
            at_ms: 6,
            fact: None,
        }
        .encode_to_vec();
        put_bytes(39, &answer, &mut event);
        let read = decode(&event).unwrap();
        let Fact::ChangeAnswered(answered) = &read.fact else {
            panic!("{read:?}");
        };
        assert!(matches!(answered.facts[0], Fact::Unknown(_)));
        let written = encode(&read);
        let again = decode(&written).unwrap();
        assert_eq!(again, read);
        assert_eq!(encode(&again), written);
    }

    #[test]
    fn what_is_not_an_event_does_not_read() {
        // No fact; a known kind that isn't its message; cut short.
        let empty = pb::Event {
            seq: 1,
            id: "e".into(),
            at_ms: 1,
            fact: None,
        }
        .encode_to_vec();
        assert!(decode(&empty).is_err());
        let mut wrong = empty.clone();
        put_bytes(6, b"\xff\xff", &mut wrong);
        assert!(decode(&wrong).is_err());
        let whole = encode(&event(Fact::SetUndone(SetUndone::default())));
        assert!(decode(&whole[..whole.len() - 1]).is_err());
    }
}
