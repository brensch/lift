/// A lift's sessions as its page reads them, and the trend fitted to
/// their maxes.
library;

import 'dart:math';

/// A break this long between sessions breaks the chart's lines: time off
/// shows as a gap.
const sessionBreakDays = 14;

/// How far either side a session's neighbours count toward its fitted
/// max: a Gaussian in time, this many days to one standard deviation.
const _fitDays = 10.0;

/// Sets each session's [LiftSession.fittedMax]: the estimated maxes of the
/// sessions around it, weighted by how close in time they are (both
/// sides, so the line doesn't lag), never across a break.
void fitMax(List<LiftSession> sessions) {
  final withMax = [
    for (final s in sessions)
      if (s.estimatedMax > 0) s,
  ];
  for (var i = 0; i < withMax.length; i++) {
    final at = withMax[i].date;
    var sum = 0.0;
    var weights = 0.0;
    void add(LiftSession s) {
      final days = s.date.difference(at).inHours / Duration.hoursPerDay;
      final w = exp(-0.5 * pow(days / _fitDays, 2));
      sum += w * s.estimatedMax;
      weights += w;
    }

    add(withMax[i]);
    // Outward each way, to a break or three deviations off.
    for (final step in const [-1, 1]) {
      for (var j = i + step; j >= 0 && j < withMax.length; j += step) {
        final near = withMax[j - step].date;
        final gap = withMax[j].date.difference(near).abs().inDays;
        final off = withMax[j].date.difference(at).abs().inDays;
        if (gap > sessionBreakDays || off > 3 * _fitDays) break;
        add(withMax[j]);
      }
    }
    withMax[i].fittedMax = sum / weights;
  }
}

/// One session of the lift.
class LiftSession {
  final DateTime date;

  final double topWeight;
  final int topReps;
  final double estimatedMax;

  /// The estimated max smoothed over the sessions around it (see
  /// [fitMax]): what the chart's trend line draws, so one light day or
  /// one good one doesn't swing it. 0 when [estimatedMax] is.
  double fittedMax = 0;
  final double volume;
  final int sets;
  LiftSession({
    required this.date,
    required this.topWeight,
    required this.topReps,
    required this.estimatedMax,
    required this.volume,
    required this.sets,
  });
}
