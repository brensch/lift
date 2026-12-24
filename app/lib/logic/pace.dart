/// A paced set being lifted: a count-in from Start, then a rep every so
/// often. Every moment of it is worked out from the start, never from the
/// tick before, so a late one is late alone. The watches do the same sums
/// (`Pace.kt`, tested on the same numbers, and `Pace.swift`).
library;

import '../gen/workout/v1/workout.pb.dart';

/// The count-in before a paced set's first rep, in ms: the core's
/// (`COUNT_IN_MS`), and sent to the watch with each set.
const countInMs = 3000;

/// As long as the cue for the last rep asked for goes on.
const _endCueMs = 1500;

/// How long a paced set with no end (as many as they can) goes on ticking.
const _openEndedMs = 10 * 60 * 1000;

class Pace {
  /// When Start was tapped (unix ms).
  final int startMs;
  final int leadMs;

  /// A rep every this long.
  final int repMs;

  /// The reps asked for, or the least of them ([openEnded]).
  final int target;
  final bool openEnded;

  const Pace({
    required this.startMs,
    this.leadMs = countInMs,
    required this.repMs,
    required this.target,
    this.openEnded = false,
  });

  /// [set]'s pace, started at [startedAtMs]; null for a set with none.
  static Pace? of(ProposedSet set, int startedAtMs) =>
      set.repMs <= 0 ||
          startedAtMs <= 0 ||
          set.measure != Measure.MEASURE_UNSPECIFIED
      ? null
      : Pace(
          startMs: startedAtMs,
          repMs: set.repMs,
          target: set.targetReps,
          openEnded: set.role == SetRole.SET_ROLE_AMRAP,
        );

  /// When the first rep starts.
  int get goMs => startMs + leadMs;

  /// When rep [n] is due done.
  int dueMs(int n) => goMs + n * repMs;

  /// When the last rep asked for is due done.
  int get endMs => dueMs(target);

  /// Still counting in at [nowMs].
  bool countingIn(int nowMs) => nowMs < goMs;

  /// The whole seconds of the count-in left at [nowMs]: 3, 2, 1, then 0.
  int countIn(int nowMs) => nowMs >= goMs ? 0 : (goMs - nowMs + 999) ~/ 1000;

  /// The reps due by [nowMs], for a clock to show; at the target it stays,
  /// unless they are to do as many as they can.
  int repsDue(int nowMs) {
    if (nowMs < goMs) return 0;
    final reps = (nowMs - goMs) ~/ repMs;
    return openEnded || reps < target ? reps : target;
  }

  /// The reps a tap at [atMs] logs: a rep counts from half way to its
  /// moment, so a tap a little early still has it.
  int repsAt(int atMs) {
    final into = atMs - goMs + repMs ~/ 2;
    if (into < 0) return 0;
    final reps = into ~/ repMs;
    return openEnded || reps < target ? reps : target;
  }

  /// How full the circle is at [nowMs], 0 to 1, by the rep being done: a step
  /// each second of the set's clock, full in the rep's last. Empty through the
  /// count-in, full once every rep is done.
  double fill(int nowMs) {
    if (nowMs < goMs) return 0;
    if (nowMs >= _lastMs) return 1;
    final into = nowMs - goMs;
    final secondEnds = (into ~/ 1000 + 1) * 1000;
    final fill = (secondEnds - into ~/ repMs * repMs) / repMs;
    return fill < 1 ? fill : 1;
  }

  /// When it stops ticking.
  int get _lastMs => openEnded ? startMs + _openEndedMs : endMs;

  /// The next moment after [nowMs] that it shows or sounds something: a
  /// second of the count-in, the first rep's start, or a rep done. Null
  /// once there are no more.
  int? nextMs(int nowMs) {
    if (nowMs < startMs) return startMs;
    if (nowMs < goMs) {
      final left = goMs - nowMs;
      return goMs - (left - 1) ~/ 1000 * 1000;
    }
    final next = dueMs((nowMs - goMs) ~/ repMs + 1);
    return next > _lastMs ? null : next;
  }

  /// Whether a tick is due at [atMs], one of [nextMs]'s moments. Not at the
  /// tap on Start, and not at the last rep asked for, which rings as a
  /// rest's end does; nor, going on past it, until that has played out.
  bool cues(int atMs) =>
      atMs > startMs &&
      (atMs < endMs || (openEnded && atMs >= endMs + _endCueMs));

  @override
  bool operator ==(Object other) =>
      other is Pace &&
      other.startMs == startMs &&
      other.leadMs == leadMs &&
      other.repMs == repMs &&
      other.target == target &&
      other.openEnded == openEnded;

  @override
  int get hashCode => Object.hash(startMs, leadMs, repMs, target, openEnded);
}
