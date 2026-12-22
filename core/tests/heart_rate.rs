//! A workout's heart rate: what a phone sends reads back as the readings it
//! recorded, in about two bytes a reading.

use schlift_core::events::{wire, Event, Fact, HeartRateRecorded};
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
    // Through an event, as stored and sent.
    let event = Event {
        seq: 3,
        id: "e".into(),
        at_ms: 1,
        fact: Fact::HeartRateRecorded(recorded.clone()),
    };
    let bytes = wire::encode(&event);
    assert_eq!(wire::decode(&bytes).unwrap(), event);
    // About two bytes a reading: a gap of a couple of seconds and a change
    // of a few beats.
    assert!(
        bytes.len() < samples.len() * 4,
        "{} bytes for {} readings",
        bytes.len(),
        samples.len()
    );
}

#[test]
fn readings_that_dont_make_a_series_read_as_nothing() {
    let recorded = HeartRateRecorded {
        gaps_ms: vec![1_000, 1_000],
        bpm_changes: vec![90],
        ..Default::default()
    };
    assert!(recorded.samples().is_none());
}
