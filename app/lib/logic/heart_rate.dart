/// Which heart-rate readings are a heart's. A watch's sensor gives 0 before
/// it has a reading (the first of each session, often), and can give
/// nonsense off the wrist; neither is kept, charted or counted.
library;

import '../gen/workout/v1/workout.pb.dart';

/// The lowest and highest bpm kept: outside them, no lifter's heart.
const double minPlausibleBpm = 25;
const double maxPlausibleBpm = 250;

/// Whether [bpm] is a reading a heart could give.
bool isPlausibleBpm(double bpm) =>
    bpm >= minPlausibleBpm && bpm <= maxPlausibleBpm;

/// [samples] without the readings no heart gives.
List<WorkoutHeartRatePoint> plausibleHeartRate(
  Iterable<WorkoutHeartRatePoint> samples,
) => [
  for (final s in samples)
    if (isPlausibleBpm(s.bpm)) s,
];
