/// A readout of a clock: rebuilt the moment one of its origins' shown
/// seconds turns over, and at no other time. A clock started mid-second
/// turns over mid-second, exactly a second after each tap, not on the time
/// of day's second. Neither builder runs while its page is out of sight (a
/// page under another, a tab not shown): it catches up when it is back.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../logic/pace.dart';
import '../logic/session_state.dart';
import '../logic/clock.dart';

class SecondsBuilder extends _TimedBuilder {
  /// The moments (unix ms) the clocks it shows count up from or down to.
  final List<int> origins;

  const SecondsBuilder({
    super.key,
    required this.origins,
    required super.builder,
  });

  @override
  int? waitFrom(int nowMs) => msToNextSecond(nowMs, origins);
}

/// What changes only at moments: rebuilt as each of [moments] (unix ms)
/// comes, a stage's end, and not between them.
class MomentsBuilder extends _TimedBuilder {
  final List<int> moments;

  const MomentsBuilder({
    super.key,
    required this.moments,
    required super.builder,
  });

  @override
  int? waitFrom(int nowMs) {
    int? wait;
    for (final m in moments) {
      if (m > nowMs && (wait == null || m - nowMs < wait)) wait = m - nowMs;
    }
    return wait;
  }
}

/// What a paced set shows: rebuilt at each second from its start and each
/// rep, until the last.
class PaceBuilder extends _TimedBuilder {
  final Pace pace;

  const PaceBuilder({super.key, required this.pace, required super.builder});

  @override
  int? waitFrom(int nowMs) {
    final next = pace.nextMs(nowMs);
    if (next == null) return null;
    final second = msToNextSecond(nowMs, [pace.startMs]);
    final rep = next - nowMs;
    return second != null && second < rep ? second : rep;
  }
}

abstract class _TimedBuilder extends StatefulWidget {
  /// What it shows at [nowMs].
  final Widget Function(BuildContext context, int nowMs) builder;

  const _TimedBuilder({super.key, required this.builder});

  /// How long from [nowMs] until it must be rebuilt; null, never.
  int? waitFrom(int nowMs);

  @override
  State<_TimedBuilder> createState() => _TimedBuilderState();
}

class _TimedBuilderState extends State<_TimedBuilder> {
  Timer? _next;

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nowMs = Clock.nowMs();
    _next?.cancel();
    _next = null;
    // Out of sight, nothing to keep up: TickerMode turning back on
    // rebuilds it, at the time then.
    if (TickerMode.valuesOf(context).enabled) {
      final wait = widget.waitFrom(nowMs);
      // A millisecond past the turn, so the rebuild reads the new second.
      if (wait != null) {
        _next = Timer(Duration(milliseconds: wait + 1), () {
          if (mounted) setState(() {});
        });
      }
    }
    return widget.builder(context, nowMs);
  }
}
