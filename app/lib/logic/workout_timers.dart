/// The timers and stopwatches added on the Time page, shown in the bar
/// under every screen. They run from the time they were started, so they
/// keep going wherever you are and read right whenever they are looked at;
/// a timer rings (the rest-over sound, and a buzz) when it runs out,
/// wherever you are in the app. Only on this phone, for as long as the app
/// is open, and only for the workout they were added in: they are not the
/// workout's.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'clock.dart';

/// One timer (counting down from a length) or stopwatch (counting up).
class WorkoutTimer {
  WorkoutTimer._(this.id, this.workoutId, this.length);

  final int id;

  /// The workout it was added in: only shown while that one is open.
  final String workoutId;

  /// How long a timer runs; null for a stopwatch.
  final Duration? length;

  bool get isStopwatch => length == null;

  /// When it was last started; null while it is stopped.
  DateTime? _from;

  /// Its time up to the last stop: run so far (a stopwatch), or used up
  /// (a timer).
  Duration _before = Duration.zero;
  Timer? _ringer;

  bool get running => _from != null;

  Duration _run(DateTime now) =>
      _before + (_from == null ? Duration.zero : now.difference(_from!));

  /// What it shows: the time run (a stopwatch), or what is left (a timer),
  /// never under nothing.
  Duration at(DateTime now) {
    final length = this.length;
    if (length == null) return _run(now);
    final left = length - _run(now);
    return left.isNegative ? Duration.zero : left;
  }

  /// A timer with nothing left.
  bool ranOut(DateTime now) => length != null && at(now) == Duration.zero;
}

class WorkoutTimers extends ChangeNotifier {
  WorkoutTimers._();

  static final instance = WorkoutTimers._();

  /// Rings when a timer runs out; the Time page sets it.
  Future<void> Function()? ring;

  final _all = <WorkoutTimer>[];

  /// Told only when one is added or removed, not on every second: what
  /// the bar listens to for which rows it has.
  final roster = ValueNotifier<int>(0);
  var _nextId = 1;

  /// The ones added in [workoutId], first added first.
  List<WorkoutTimer> of(String workoutId) => [
    for (final w in _all)
      if (w.workoutId == workoutId) w,
  ];

  /// While any runs: listeners told the moment one's seconds change. The
  /// workout's own clock ticks on the second of the time of day, but these
  /// were started at any moment of a second; read only on its tick, a
  /// stopwatch would show a second late.
  Timer? _tick;

  @override
  void notifyListeners() {
    super.notifyListeners();
    _scheduleTick();
  }

  void _scheduleTick() {
    _tick?.cancel();
    _tick = null;
    final now = Clock.now();
    final waits = <int>[
      for (final w in _all)
        if (w.running)
          // A timer shows its seconds rounded up: it turns over as what is
          // left passes a whole second.
          w.isStopwatch
              ? 1000 - w.at(now).inMilliseconds % 1000
              : w.at(now).inMilliseconds % 1000,
    ].map((w) => w == 0 ? 1000 : w);
    if (waits.isEmpty) return;
    _tick = Timer(
      Duration(milliseconds: waits.reduce((a, b) => a < b ? a : b) + 1),
      notifyListeners,
    );
  }

  /// A stopwatch for [workoutId], running from now. Those of other
  /// workouts are let go.
  WorkoutTimer addStopwatch(String workoutId) => _add(workoutId, null);

  /// A timer of [length] for [workoutId], running from now.
  WorkoutTimer addTimer(String workoutId, Duration length) =>
      _add(workoutId, length);

  WorkoutTimer _add(String workoutId, Duration? length) {
    for (final w in _all.where((w) => w.workoutId != workoutId).toList()) {
      _drop(w);
    }
    final w = WorkoutTimer._(_nextId++, workoutId, length);
    _all.add(w);
    _start(w, Clock.now());
    notifyListeners();
    roster.value++;
    return w;
  }

  /// Start or stop. A timer that has run out starts again from the top.
  void toggle(WorkoutTimer w) {
    final now = Clock.now();
    if (w.running) {
      w._before = w._run(now);
      w._from = null;
      w._ringer?.cancel();
      w._ringer = null;
    } else {
      if (w.ranOut(now)) w._before = Duration.zero;
      _start(w, now);
    }
    notifyListeners();
  }

  /// Back to the start, stopped.
  void reset(WorkoutTimer w) {
    w._ringer?.cancel();
    w._ringer = null;
    w._from = null;
    w._before = Duration.zero;
    notifyListeners();
  }

  void remove(WorkoutTimer w) {
    _drop(w);
    notifyListeners();
    roster.value++;
  }

  void _drop(WorkoutTimer w) {
    w._ringer?.cancel();
    _all.remove(w);
  }

  void _start(WorkoutTimer w, DateTime now) {
    w._from = now;
    if (w.length != null) {
      w._ringer = Timer(w.at(now), () => _ranOut(w));
    }
  }

  void _ranOut(WorkoutTimer w) {
    final now = Clock.now();
    w._before = w._run(now);
    w._from = null;
    w._ringer = null;
    notifyListeners();
    unawaited(HapticFeedback.heavyImpact());
    final ring = this.ring;
    if (ring != null) unawaited(ring());
  }
}
