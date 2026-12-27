/// The timers and stopwatches added on the Time page, shown in the bar
/// under every screen. They run from the time they were started, so they
/// keep going wherever you are and read right whenever they are looked at;
/// a timer rings (the rest-over sound, and a buzz) when it runs out,
/// wherever you are in the app, and the phone shows a notification for it.
/// Only on this phone, for as long as the app is open, and only for the
/// workout they were added in, while it is under way: they are not the
/// workout's.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'clock.dart';
import 'session_state.dart';

/// One timer (counting down from a length) or stopwatch (counting up).
class WorkoutTimer {
  WorkoutTimer._(this.id, this.workoutId, this._length);

  final int id;

  /// The workout it was added in: only shown while that one is open.
  final String workoutId;

  /// How long a timer runs; null for a stopwatch.
  Duration? get length => _length;
  Duration? _length;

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

  /// A sandbox workout's, apart from the app's.
  WorkoutTimers.sandbox();

  /// Rings when a timer runs out; the Time page sets it.
  Future<void> Function()? ring;

  /// The phone's notification for a timer running out. Shown the moment
  /// it does ([notifyNow]); and, in case the app is closed by then, booked
  /// with the phone for that moment when it starts ([notifyAt]), the same
  /// notification, so never both. Taken back ([unnotify]) when it stops,
  /// resets or goes. The Time page sets them.
  void Function(WorkoutTimer w, DateTime at)? notifyAt;
  void Function(WorkoutTimer w)? notifyNow;
  void Function(WorkoutTimer w)? unnotify;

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

  /// The timer whose length is being typed, if one is: the bar comes up
  /// over the keyboard to show it.
  final editing = ValueNotifier<int?>(null);

  /// A stopwatch for [workoutId], stopped at nothing: its play starts it.
  /// Those of other workouts are let go.
  WorkoutTimer addStopwatch(String workoutId) => _add(workoutId, null);

  /// A timer of [length] for [workoutId], stopped: its pencil changes how
  /// long, its play starts it.
  WorkoutTimer addTimer(String workoutId, Duration length) =>
      _add(workoutId, length);

  WorkoutTimer _add(String workoutId, Duration? length) {
    keepOnly(workoutId);
    final w = WorkoutTimer._(_nextId++, workoutId, length);
    _all.add(w);
    notifyListeners();
    roster.value++;
    return w;
  }

  /// Those of any workout but [workoutId] (all, when null) let go: the
  /// workout under way is what they are for, and one that has ended
  /// takes its timers with it, never to ring unseen.
  void keepOnly(String? workoutId) {
    final gone = [
      for (final w in _all)
        if (w.workoutId != workoutId) w,
    ];
    if (gone.isEmpty) return;
    if (gone.any((w) => w.id == editing.value)) editing.value = null;
    gone.forEach(_drop);
    notifyListeners();
    roster.value++;
  }

  /// Start or stop. A timer that has run out starts again from the top.
  /// One already removed (a row still fading out) does nothing.
  void toggle(WorkoutTimer w) {
    if (!_all.contains(w)) return;
    final now = Clock.now();
    if (w.running) {
      w._before = w._run(now);
      w._from = null;
      w._ringer?.cancel();
      w._ringer = null;
      unnotify?.call(w);
    } else {
      if (w.ranOut(now)) w._before = Duration.zero;
      _start(w, now);
    }
    notifyListeners();
  }

  /// Back to the start, stopped.
  void reset(WorkoutTimer w) {
    if (!_all.contains(w)) return;
    w._ringer?.cancel();
    w._ringer = null;
    unnotify?.call(w);
    w._from = null;
    w._before = Duration.zero;
    notifyListeners();
  }

  /// A timer's new length, from the top and stopped.
  void setLength(WorkoutTimer w, Duration length) {
    if (w.isStopwatch) return;
    w._length = length;
    reset(w);
  }

  void remove(WorkoutTimer w) {
    if (editing.value == w.id) editing.value = null;
    _drop(w);
    notifyListeners();
    roster.value++;
  }

  void _drop(WorkoutTimer w) {
    w._ringer?.cancel();
    w._ringer = null;
    w._from = null;
    unnotify?.call(w);
    _all.remove(w);
  }

  void _start(WorkoutTimer w, DateTime now) {
    w._from = now;
    if (w.length != null) {
      final left = w.at(now);
      w._ringer = Timer(left, () => _ranOut(w));
      notifyAt?.call(w, now.add(left));
    }
  }

  /// Back on screen: a sleeping app's timers don't run, and go off late by
  /// as long. What has run out is stopped, and the rest are set again.
  void catchUp() {
    final now = Clock.now();
    for (final w in List.of(_all)) {
      if (!w.running || w.isStopwatch) continue;
      w._ringer?.cancel();
      w._ringer = Timer(w.at(now), () => _ranOut(w));
    }
    // Their times as they are now, at once.
    notifyListeners();
  }

  void _ranOut(WorkoutTimer w) {
    final now = Clock.now();
    final due = w._from!.add(w.length! - w._before);
    w._before = w._run(now);
    w._from = null;
    w._ringer = null;
    notifyListeners();
    // The app slept past it: the phone rang the one booked for its moment.
    if (now.difference(due).inMilliseconds > restEndCueWindowMs) return;
    notifyNow?.call(w);
    unawaited(HapticFeedback.heavyImpact());
    final ring = this.ring;
    if (ring != null) unawaited(ring());
  }
}
