/// The clock page's own timers: a stopwatch and a countdown. They run from
/// the time they were started, so they keep going while the page is shut
/// and read right whenever it is opened again; the countdown rings (the
/// rest-over sound, and a buzz) when it runs out, wherever you are in the
/// app. Only on this phone, for as long as the app is open: they are not
/// the workout's.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'clock.dart';

class WorkoutTimers extends ChangeNotifier {
  WorkoutTimers._();

  static final instance = WorkoutTimers._();

  /// Rings when the countdown runs out; the page sets it.
  Future<void> Function()? ring;

  /// While either runs: listeners told the moment one's seconds change.
  /// The workout's own clock ticks on the second of the time of day, but
  /// these were started at any moment of a second; read only on its tick,
  /// a stopwatch would show a second late, and jump on when anything else
  /// made the page look again.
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
      if (stopwatchRunning) 1000 - stopwatchAt(now).inMilliseconds % 1000,
      // The countdown shows its seconds rounded up: it turns over as what
      // is left passes a whole second.
      if (countdownRunning) countdownLeft(now).inMilliseconds % 1000,
    ].map((w) => w == 0 ? 1000 : w);
    if (waits.isEmpty) return;
    _tick = Timer(
      Duration(milliseconds: waits.reduce((a, b) => a < b ? a : b) + 1),
      notifyListeners,
    );
  }

  // ── Stopwatch ──

  DateTime? _stopwatchFrom;
  Duration _stopwatchBefore = Duration.zero;

  bool get stopwatchRunning => _stopwatchFrom != null;

  Duration stopwatchAt(DateTime now) =>
      _stopwatchBefore +
      (_stopwatchFrom == null
          ? Duration.zero
          : now.difference(_stopwatchFrom!));

  void toggleStopwatch() {
    final now = Clock.now();
    if (_stopwatchFrom == null) {
      _stopwatchFrom = now;
    } else {
      _stopwatchBefore = stopwatchAt(now);
      _stopwatchFrom = null;
    }
    notifyListeners();
  }

  void resetStopwatch() {
    _stopwatchFrom = null;
    _stopwatchBefore = Duration.zero;
    notifyListeners();
  }

  // ── Countdown ──

  Duration _countdownLength = const Duration(seconds: 90);
  DateTime? _countdownEnds;
  Duration? _countdownLeftPaused;
  Timer? _ringer;

  Duration get countdownLength => _countdownLength;
  bool get countdownRunning => _countdownEnds != null;

  /// What is left: all of it before a start, what was left when paused.
  Duration countdownLeft(DateTime now) {
    final ends = _countdownEnds;
    if (ends != null) {
      final left = ends.difference(now);
      return left.isNegative ? Duration.zero : left;
    }
    return _countdownLeftPaused ?? _countdownLength;
  }

  /// A new length, from the top and stopped.
  void setCountdown(Duration length) {
    _countdownLength = length;
    _stopCountdown();
    _countdownLeftPaused = null;
    notifyListeners();
  }

  void toggleCountdown() {
    final now = Clock.now();
    if (_countdownEnds != null) {
      _countdownLeftPaused = countdownLeft(now);
      _stopCountdown();
    } else {
      var left = countdownLeft(now);
      if (left == Duration.zero) left = _countdownLength;
      _countdownEnds = now.add(left);
      _countdownLeftPaused = null;
      _ringer = Timer(left, _ranOut);
    }
    notifyListeners();
  }

  void resetCountdown() {
    _stopCountdown();
    _countdownLeftPaused = null;
    notifyListeners();
  }

  void _stopCountdown() {
    _ringer?.cancel();
    _ringer = null;
    _countdownEnds = null;
  }

  void _ranOut() {
    _stopCountdown();
    _countdownLeftPaused = Duration.zero;
    notifyListeners();
    unawaited(HapticFeedback.heavyImpact());
    final ring = this.ring;
    if (ring != null) unawaited(ring());
  }
}
