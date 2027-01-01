/// The app's one clock. Every "now" in the app is read here, never from
/// `DateTime.now()` (the lint fails on one anywhere else: see
/// `scripts/check_clock.sh`).
///
/// In the app it is the system's clock: one comparison on top of
/// `DateTime.now()`, no zones, nothing allocated. A test moves it on
/// ([advance], [set]) to run time forward without waiting for it: a rest
/// over at once, a workout two days later.
library;

import 'package:flutter/foundation.dart';

abstract final class Clock {
  /// How far the clock runs from the system's: zero but in a test.
  static Duration _skew = Duration.zero;

  /// The moment it stands still at, in a test; else null.
  static DateTime? _still;

  /// Now.
  static DateTime now() {
    if (_still case final still?) return still;
    final system = DateTime.now();
    return _skew == Duration.zero ? system : system.add(_skew);
  }

  /// Now, as unix ms.
  static int nowMs() => now().millisecondsSinceEpoch;

  /// Run the clock on by [by] at once.
  @visibleForTesting
  static void advance(Duration by) {
    _still = _still?.add(by);
    _skew += by;
  }

  /// Set the clock to [to]; it runs on from there.
  @visibleForTesting
  static void set(DateTime to) {
    _still = null;
    _skew = to.difference(DateTime.now());
  }

  /// Stand the clock still at [at], however long the machine takes.
  @visibleForTesting
  static void hold(DateTime at) => _still = at;

  /// Back to the system's clock.
  @visibleForTesting
  static void reset() {
    _still = null;
    _skew = Duration.zero;
  }
}
