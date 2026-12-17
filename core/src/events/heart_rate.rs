//! A workout's heart rate, its readings packed.

use super::*;

/// A finished workout's heart rate, whole: every reading, in time order,
/// replacing any recorded before. Compact, as it is most of what an account
/// holds: the first reading's time, then the gap to each one after it (ms)
/// and every reading's bpm, packed.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct HeartRateRecorded {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub workout_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub start_ms: i64,
    /// The gaps and each bpm's change from the one before as varints
    /// (zigzag for the changes), zstd compressed, base64: about a byte a
    /// reading. A workout's heart rate is most of what a phone sends, and
    /// the server stores this as it comes.
    #[serde(skip_serializing_if = "crate::is_default")]
    pub packed: String,
}

fn varint(out: &mut Vec<u8>, mut value: u64) {
    while value >= 0x80 {
        out.push((value as u8) | 0x80);
        value >>= 7;
    }
    out.push(value as u8);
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

/// The most readings a packed series may unpack to: a reading a second for
/// over a day, as a push allows.
const MAX_PACKED_READINGS: usize = 100_000;

impl HeartRateRecorded {
    /// The readings as recorded: sorted, one per time, bpm rounded, packed.
    pub fn new(workout_id: &str, samples: &[WorkoutHeartRatePoint]) -> Self {
        let mut samples = samples.to_vec();
        samples.sort_by_key(|s| s.sampled_at_ms);
        samples.dedup_by_key(|s| s.sampled_at_ms);
        let start_ms = samples.first().map_or(0, |s| s.sampled_at_ms);
        let gaps: Vec<u32> = samples
            .windows(2)
            .map(|w| u32::try_from(w[1].sampled_at_ms - w[0].sampled_at_ms).unwrap_or(u32::MAX))
            .collect();
        let bpm: Vec<u16> = samples
            .iter()
            .map(|s| s.bpm.round().clamp(0.0, f32::from(u16::MAX)) as u16)
            .collect();
        Self {
            workout_id: workout_id.to_string(),
            start_ms,
            packed: pack_readings(&gaps, &bpm),
        }
    }

    /// The gaps and bpm, unpacked; None if they don't make a series.
    pub fn readings(&self) -> Option<(Vec<u32>, Vec<u16>)> {
        if self.packed.is_empty() {
            return Some((Vec::new(), Vec::new()));
        }
        unpack_readings(&self.packed)
    }

    /// The readings, at their times; None if they don't read.
    pub fn samples(&self) -> Option<Vec<WorkoutHeartRatePoint>> {
        let (gaps_ms, bpm) = self.readings()?;
        if gaps_ms.len() + 1 != bpm.len() && !bpm.is_empty() {
            return None;
        }
        let mut at = self.start_ms;
        let gaps = std::iter::once(0).chain(gaps_ms.iter().copied());
        Some(
            gaps.zip(&bpm)
                .map(|(gap, &bpm)| {
                    at = at.saturating_add(i64::from(gap));
                    WorkoutHeartRatePoint {
                        sampled_at_ms: at,
                        bpm: f32::from(bpm),
                    }
                })
                .collect(),
        )
    }
}

/// A series packed: its length, the gaps, then each bpm's change (zigzag),
/// all varints; zstd; base64.
fn pack_readings(gaps: &[u32], bpm: &[u16]) -> String {
    use base64::Engine;
    let mut raw = Vec::with_capacity(bpm.len() * 2 + 8);
    varint(&mut raw, bpm.len() as u64);
    for gap in gaps {
        varint(&mut raw, u64::from(*gap));
    }
    let mut last = 0i32;
    for b in bpm {
        let change = i32::from(*b) - last;
        last = i32::from(*b);
        varint(&mut raw, ((change << 1) ^ (change >> 31)) as u32 as u64);
    }
    let compressed = zstd::encode_all(raw.as_slice(), 3).expect("compressing to memory");
    base64::engine::general_purpose::STANDARD.encode(compressed)
}

fn unpack_readings(packed: &str) -> Option<(Vec<u32>, Vec<u16>)> {
    use base64::Engine;
    use std::io::Read;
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
    let mut bpm = Vec::with_capacity(count);
    let mut last = 0i32;
    for _ in 0..count {
        let z = u32::try_from(read_varint(&raw, &mut at)?).ok()?;
        let change = ((z >> 1) as i32) ^ -((z & 1) as i32);
        last += change;
        bpm.push(u16::try_from(last).ok()?);
    }
    Some((gaps, bpm))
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
        assert_eq!(recorded.readings().unwrap().0, vec![500, 1_500]);
        assert_eq!(recorded.readings().unwrap().1, vec![98, 176, 121]);
        assert_eq!(
            recorded.samples().unwrap(),
            vec![point(1_000, 98.0), point(1_500, 176.0), point(3_000, 121.0)]
        );
        // Gaps and readings that don't match.
        let broken = HeartRateRecorded {
            packed: pack_readings(&[1], &[98, 176, 121]),
            ..recorded
        };
        assert_eq!(broken.samples(), None);
    }
}
