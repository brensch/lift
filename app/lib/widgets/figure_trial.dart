/// The 3D figure's trial, never in the shipped app: the lifts it moves
/// through show it where their guide would be.
library;

import 'dart:ui' show FramePhase;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../figure/figure_view.dart';

/// The figure's move for a lift.
const _moves = {
  'squat': 'squat',
  'bodyweight_squat': 'squat',
  'push_up': 'push_up',
  'chin_up': 'chin_up',
  'crunch': 'crunch',
};

class FigureTrial extends StatefulWidget {
  final String exercise;

  const FigureTrial({super.key, required this.exercise});

  static bool shows(String exercise) =>
      !kReleaseMode && _moves.containsKey(exercise);

  @override
  State<FigureTrial> createState() => _FigureTrialState();
}

class _FigureTrialState extends State<FigureTrial> {
  final _spans = <FrameTiming>[];

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_timed);
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_timed);
    super.dispose();
  }

  /// How the frames went, every 240 of them.
  void _timed(List<FrameTiming> timings) {
    _spans.addAll(timings);
    if (_spans.length < 240) return;
    final starts = [
      for (final f in _spans) f.timestampInMicroseconds(FramePhase.vsyncStart),
    ];
    var late = 0;
    for (var i = 1; i < starts.length; i++) {
      if (starts[i] - starts[i - 1] > 12500) late++;
    }
    int at(Duration Function(FrameTiming) of, double share) {
      final all = [for (final f in _spans) of(f).inMicroseconds]..sort();
      return all[((all.length - 1) * share).round()];
    }

    final fps = (starts.length - 1) * 1e6 / (starts.last - starts.first);
    debugPrint(
      'figure fps ${fps.toStringAsFixed(1)} late $late '
      'build ${at((f) => f.buildDuration, .5)}/${at((f) => f.buildDuration, .99)} '
      'raster ${at((f) => f.rasterDuration, .5)}/${at((f) => f.rasterDuration, .99)} us',
    );
    _spans.clear();
  }

  @override
  Widget build(BuildContext context) =>
      FigureView(move: _moves[widget.exercise]!);
}
