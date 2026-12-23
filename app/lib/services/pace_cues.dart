/// The ticks of a paced set on this phone: the count-in, "go", and each rep,
/// heard and felt, and said to a screen reader. The last rep asked for rings
/// as a rest's end does, from the workout itself.
library;

import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../gen/copy.dart';
import '../logic/clock.dart';
import '../logic/pace.dart';
import 'screen_on.dart';

class PaceCues {
  /// Plays the tick.
  final void Function() tick;

  /// Whether this phone buzzes: not while a watch does for this set.
  final bool Function() buzzes;

  PaceCues({required this.tick, required this.buzzes});

  /// A tick later than this has missed its moment: the next one is right.
  static const _lateMs = 200;

  /// Reps slower than this are each said to a screen reader.
  static const _saidFromMs = 2000;

  Pace? _pace;
  Timer? _next;

  /// Tick [pace] from where it is now, or nothing with null. The same one
  /// again goes on as it was.
  void follow(Pace? pace) {
    if (pace == _pace) return;
    _next?.cancel();
    _next = null;
    _pace = pace;
    ScreenOn.keep(pace != null);
    if (pace != null) _schedule();
  }

  void stop() => follow(null);

  void _schedule() {
    final pace = _pace;
    if (pace == null) return;
    final now = Clock.nowMs();
    final at = pace.nextMs(now);
    if (at == null) {
      // Every rep has been ticked: the screen may sleep again.
      ScreenOn.keep(false);
      return;
    }
    _next = Timer(Duration(milliseconds: at - now), () {
      // A timer can fire a little early: the moment is waited out.
      if (Clock.nowMs() >= at && Clock.nowMs() - at <= _lateMs) {
        _cue(pace, at);
      }
      _schedule();
    });
  }

  void _cue(Pace pace, int at) {
    final reps = pace.repsDue(at);
    final go = at == pace.goMs;
    // The last rep's own cue is the workout's.
    if (!pace.openEnded && at >= pace.endMs) return;
    tick();
    if (buzzes()) {
      unawaited(
        go ? HapticFeedback.heavyImpact() : HapticFeedback.mediumImpact(),
      );
    }
    if (go) {
      _say(copy.workout.paceGo);
    } else if (reps > 0 && !pace.openEnded && reps == pace.target - 1) {
      _say(copy.workout.paceLast);
    } else if (reps > 0 && pace.repMs >= _saidFromMs) {
      _say('$reps');
    }
  }

  static void _say(String words) {
    final binding = WidgetsBinding.instance;
    final view = binding.platformDispatcher.implicitView;
    if (view == null || !binding.semanticsEnabled) return;
    unawaited(
      SemanticsService.sendAnnouncement(view, words, TextDirection.ltr),
    );
  }
}
