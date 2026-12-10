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

  /// Now.
  static DateTime now() {
    final system = DateTime.now();
    return _skew == Duration.zero ? system : system.add(_skew);
  }

  /// Now, as unix ms.
  static int nowMs() => now().millisecondsSinceEpoch;

  /// Run the clock on by [by] at once.
  @visibleForTesting
  static void advance(Duration by) => _skew += by;

  /// Set the clock to [to]; it runs on from there.
  @visibleForTesting
  static void set(DateTime to) => _skew = to.difference(DateTime.now());

  /// Back to the system's clock.
  @visibleForTesting
  static void reset() => _skew = Duration.zero;
}
