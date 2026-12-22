//! A workout's heart rate: its readings as `HeartRateRecorded` holds them,
//! the gaps between them and each bpm's change from the one before.

use crate::pb::{HeartRateRecorded, WorkoutHeartRatePoint};

impl HeartRateRecorded {
    /// The readings as recorded: sorted, one per time, bpm rounded.
    pub fn new(workout_id: &str, samples: &[WorkoutHeartRatePoint]) -> Self {
        let mut samples = samples.to_vec();
        samples.sort_by_key(|s| s.sampled_at_ms);
        samples.dedup_by_key(|s| s.sampled_at_ms);
        let start_ms = samples.first().map_or(0, |s| s.sampled_at_ms);
        let gaps_ms = samples
            .windows(2)
            .map(|w| u32::try_from(w[1].sampled_at_ms - w[0].sampled_at_ms).unwrap_or(u32::MAX))
            .collect();
        let mut last = 0;
        let bpm_changes = samples
            .iter()
            .map(|s| {
                let bpm = i32::from(s.bpm.round().clamp(0.0, f32::from(u16::MAX)) as u16);
                let change = bpm - last;
                last = bpm;
                change
            })
            .collect();
        Self {
            workout_id: workout_id.to_string(),
            start_ms,
            gaps_ms,
            bpm_changes,
        }
    }

    /// The readings, at their times; None if they don't make a series (a
    /// gap too few or too many, a bpm out of range).
    pub fn samples(&self) -> Option<Vec<WorkoutHeartRatePoint>> {
        if self.bpm_changes.is_empty() {
            return self.gaps_ms.is_empty().then(Vec::new);
        }
        if self.gaps_ms.len() + 1 != self.bpm_changes.len() {
            return None;
        }
        let mut at = self.start_ms;
        let mut bpm = 0i32;
        let gaps = std::iter::once(0).chain(self.gaps_ms.iter().copied());
        gaps.zip(&self.bpm_changes)
            .map(|(gap, change)| {
                at = at.saturating_add(i64::from(gap));
                bpm = bpm.checked_add(*change)?;
                Some(WorkoutHeartRatePoint {
                    sampled_at_ms: at,
                    bpm: f32::from(u16::try_from(bpm).ok()?),
                })
            })
            .collect()
    }

    /// Whether it holds no readings.
    pub fn is_empty(&self) -> bool {
        self.bpm_changes.is_empty()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn heart_rate_keeps_every_reading_in_order() {
        let point = |sampled_at_ms, bpm| WorkoutHeartRatePoint { sampled_at_ms, bpm };
        let recorded = HeartRateRecorded::new(
            "w",
            &[
                point(3_000, 121.4),
                point(1_000, 98.0),
                point(3_000, 121.4),
                point(1_500, 175.6),
            ],
        );
        assert_eq!(recorded.start_ms, 1_000);
        assert_eq!(recorded.gaps_ms, vec![500, 1_500]);
        assert_eq!(recorded.bpm_changes, vec![98, 78, -55]);
        assert_eq!(
            recorded.samples().unwrap(),
            vec![point(1_000, 98.0), point(1_500, 176.0), point(3_000, 121.0)]
        );
        // Gaps and readings that don't match, and a bpm below 0.
        let broken = HeartRateRecorded {
            gaps_ms: vec![1],
            ..recorded.clone()
        };
        assert_eq!(broken.samples(), None);
        let below = HeartRateRecorded {
            bpm_changes: vec![98, -100, 2],
            ..recorded
        };
        assert_eq!(below.samples(), None);
    }
}
