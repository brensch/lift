/// The workout's time so far by what it went on, and what is left of it,
/// as a bar.
library;

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/session_state.dart';
import '../../providers/workout_provider.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/split_bar.dart';
import '../../logic/clock.dart';

/// The workout's time in whole seconds: to its end once ended.
int _elapsed(WorkoutProvider wp, int nowMs) {
  final w = wp.workout;
  if (w == null || w.startedAtMs.toInt() == 0) return 0;
  final end = w.endedAtMs.toInt() > 0 ? w.endedAtMs.toInt() : nowMs;
  return secondsUp(end - w.startedAtMs.toInt());
}

/// Every moment the workout's clocks count from: its own start, the
/// stage's ([stageOrigins]), the breakdown's running part and the last
/// set's end, which the time left counts down from. None once it has
/// ended.
List<int> workoutOrigins(WorkoutProvider wp) {
  final w = wp.workout;
  if (w == null || w.startedAtMs.toInt() == 0 || w.endedAtMs.toInt() > 0) {
    return const [];
  }
  final running = _breakdown(wp, Clock.nowMs()).from;
  final lastEnded = wp.left?.lastEndedAtMs.toInt() ?? 0;
  return [
    w.startedAtMs.toInt(),
    ...stageOrigins(wp.stateSnapshot),
    ?running,
    if (lastEnded > 0) lastEnded,
  ];
}

/// Lifting, resting and yapping so far in ms: the summary's sums between
/// sets done, and the stretch running now added to its own. [from] is when
/// the running one would have started had it run all along: its shown
/// seconds turn over on that moment's.
({int lifting, int resting, int yapping, int? from}) _breakdown(
  WorkoutProvider wp,
  int nowMs,
) {
  final summary = wp.summary;
  var lifting = summary?.liftingMs.toInt() ?? 0;
  var resting = summary?.restingMs.toInt() ?? 0;
  var yapping = summary?.yappingMs.toInt() ?? 0;
  final snapshot = wp.stateSnapshot;
  final mine = wp.completedSets.where((c) => c.workoutId == wp.workout?.id);
  final lastEnded = mine.isEmpty
      ? 0
      : mine.map((c) => c.endedAtMs.toInt()).reduce(max);
  final restEnd = snapshot?.restUntilMs.toInt() ?? 0;
  int? from;
  switch (stateAt(snapshot, nowMs)) {
    case WorkoutState.WORKOUT_STATE_LIFTING:
      final start = snapshot!.liftingStartedAtMs.toInt();
      from = start - lifting;
      lifting += max(0, nowMs - start);
    case WorkoutState.WORKOUT_STATE_RESTING when lastEnded > 0:
      from = lastEnded - resting;
      resting += max(0, nowMs - lastEnded);
    case WorkoutState.WORKOUT_STATE_YAPPING when lastEnded > 0:
      resting += max(0, restEnd - lastEnded);
      from = restEnd - yapping;
      yapping += max(0, nowMs - restEnd);
    default:
  }
  return (lifting: lifting, resting: resting, yapping: yapping, from: from);
}

/// Lifting, resting and yapping so far, as the split bar ([_breakdown]),
/// shown in whole seconds; [large], its words and figures a size up.
Widget breakdownBar(
  BuildContext context,
  WorkoutProvider wp,
  int nowMs, {
  bool large = false,
}) {
  final t = context.tokens;
  final c = copy.clockPage;
  final (:lifting, :resting, :yapping, from: _) = _breakdown(wp, nowMs);
  final elapsed = _elapsed(wp, nowMs);
  final ahead = _left(wp, nowMs);
  final planned = wp.workout?.plannedSeconds ?? 0;
  return SplitBar(
    parts: [
      (copy.workout.lifting, secondsUp(lifting), t.lifting),
      (copy.workout.resting, secondsUp(resting), t.resting),
      (copy.workout.yapping, secondsUp(yapping), t.yapping),
    ],
    format: clockText,
    large: large,
    total: (c.workout, formatElapsedClock(elapsed)),
    projection: ahead == null
        ? null
        : (done: elapsed, ahead: ahead, planned: planned),
    legend: ahead == null
        ? null
        : [
            if (planned > 0)
              c.planned.replaceAll('{time}', formatElapsedClock(planned)),
            c.projected.replaceAll(
              '{time}',
              formatElapsedClock(elapsed + ahead),
            ),
            c.left.replaceAll('{time}', formatElapsedClock(ahead)),
          ].join(' · '),
  );
}

/// The seconds the workout under way still needs at [nowMs], as the core
/// estimates them ([WorkoutProvider.left]): the sets left, less what has
/// gone of the one being lifted, and what is still to run of the rest (or
/// move to the next lift) before the next one. Null when it isn't under
/// way.
int? _left(WorkoutProvider wp, int nowMs) {
  final left = wp.left;
  final w = wp.workout;
  if (left == null || w == null || w.endedAtMs.toInt() > 0) return null;
  final lastEnded = left.lastEndedAtMs.toInt();
  final snapshot = wp.stateSnapshot;
  if (stateAt(snapshot, nowMs) == WorkoutState.WORKOUT_STATE_LIFTING) {
    final since = secondsUp(nowMs - snapshot!.liftingStartedAtMs.toInt());
    return max(0, left.seconds - min(since, left.setSeconds));
  }
  final gapMs = lastEnded == 0
      ? 0
      : max(0, left.gapSeconds * 1000 - (nowMs - lastEnded));
  return left.seconds + secondsDown(gapMs);
}
