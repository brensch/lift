//! A workout's heart rate, packed: what a phone sends reads back as the
//! readings it recorded, and a packed series is a fraction of the size of
//! the same readings as JSON arrays.

use schlift_core::events::{Event, Fact, HeartRateRecorded};
use schlift_core::pb::WorkoutHeartRatePoint;

fn readings(count: usize) -> Vec<WorkoutHeartRatePoint> {
    (0..count)
        .map(|n| WorkoutHeartRatePoint {
            sampled_at_ms: 1_790_000_000_000 + n as i64 * 2_000 + (n as i64 % 7) * 13,
            bpm: 100.0 + ((n as f32) / 30.0).sin() * 40.0,
        })
        .collect()
}

#[test]
fn packed_heart_rate_reads_back_as_recorded() {
    let samples = readings(1_800);
    let recorded = HeartRateRecorded::new("w", &samples);
    let back = recorded.samples().unwrap();
    assert_eq!(back.len(), samples.len());
    for (b, s) in back.iter().zip(&samples) {
        assert_eq!(b.sampled_at_ms, s.sampled_at_ms);
        assert_eq!(b.bpm, s.bpm.round());
    }
    assert_eq!(recorded.len(), 1_800);
    // Through an event, as stored and sent.
    let event = Event {
        seq: 3,
        id: "e".into(),
        at_ms: 1,
        fact: Fact::HeartRateRecorded(recorded.clone()),
    };
    let json = serde_json::to_string(&event).unwrap();
    let read: Event = serde_json::from_str(&json).unwrap();
    assert_eq!(read, event);
    // Far smaller than the arrays it replaces.
    let (gaps_ms, bpm) = recorded.readings().unwrap();
    let arrays = serde_json::to_string(&serde_json::json!({
        "workout_id": recorded.workout_id,
        "start_ms": recorded.start_ms,
        "gaps_ms": gaps_ms,
        "bpm": bpm,
    }))
    .unwrap()
    .len();
    assert!(
        recorded.packed.len() * 3 < arrays,
        "packed {} bytes, arrays {arrays}",
        recorded.packed.len()
    );
}

#[test]
fn a_damaged_packed_series_reads_as_nothing() {
    let recorded = HeartRateRecorded {
        packed: "not base64 at all!".into(),
        ..Default::default()
    };
    assert!(recorded.samples().is_none());
    assert_eq!(recorded.len(), 0);
}
