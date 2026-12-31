/// Everything about the figure a machine with nobody at it can check: each
/// move held a while for a screenshot, the exercise sheet with it in, its
/// frames timed, and the figure opened and closed twenty times with the
/// memory said each time. `flutter run -t tool/figure_look.dart`.
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' show FramePhase;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/figure/figure_view.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/theme/schlift_spec.dart';
import 'package:schlift/widgets/lift_guide.dart';

void main() {
  runApp(const _Look());
  SchedulerBinding.instance.addTimingsCallback(_timed);
}

final _spans = <FrameTiming>[];

void _timed(List<FrameTiming> timings) {
  _spans.addAll(timings);
  if (_spans.length < 240) return;
  int at(Duration Function(FrameTiming) of, double share) {
    final all = [for (final f in _spans) of(f).inMicroseconds]..sort();
    return all[((all.length - 1) * share).round()];
  }

  final starts = [
    for (final f in _spans) f.timestampInMicroseconds(FramePhase.vsyncStart),
  ];
  final fps = (starts.length - 1) * 1e6 / (starts.last - starts.first);
  debugPrint(
    'LOOK fps ${fps.toStringAsFixed(1)} '
    'build ${at((f) => f.buildDuration, .5)}/${at((f) => f.buildDuration, .99)} '
    'raster ${at((f) => f.rasterDuration, .5)}/${at((f) => f.rasterDuration, .99)} us',
  );
  _spans.clear();
}

String get _memory => '${ProcessInfo.currentRss ~/ (1 << 20)} MB';

class _Look extends StatefulWidget {
  const _Look();

  @override
  State<_Look> createState() => _LookState();
}

class _LookState extends State<_Look> {
  Widget _shown = const SizedBox.expand();

  @override
  void initState() {
    super.initState();
    unawaited(_go());
  }

  Future<void> _show(String name, Widget what, int ms) async {
    if (!mounted) return;
    setState(() => _shown = what);
    await Future<void>.delayed(Duration(milliseconds: ms * 3 ~/ 4));
    debugPrint('LOOK at $name $_memory');
    await Future<void>.delayed(Duration(milliseconds: ms ~/ 4));
  }

  Future<void> _go() async {
    await _show('nothing', const SizedBox.expand(), 4000);
    for (final move in ['squat', 'chin_up', 'push_up', 'crunch']) {
      await _show(move, FigureView(key: ValueKey(move), move: move), 8000);
    }
    await _show('sheet', const LiftInfoPage(exercise: 'squat'), 8000);
    await _show(
      'dark',
      Theme(
        data: AppTheme.build(
          schliftSpec.copyWith(
            background: const Color(0xFF161614),
            text: Colors.white,
          ),
        ),
        child: const ColoredBox(
          color: Color(0xFF161614),
          child: FigureView(key: ValueKey('dark'), move: 'chin_up'),
        ),
      ),
      8000,
    );
    for (var i = 1; i <= 20; i++) {
      await _show('nothing', const SizedBox.expand(), 700);
      await _show('open $i', FigureView(key: ValueKey(i), move: 'squat'), 2000);
    }
    await _show('nothing', const SizedBox.expand(), 12000);
    debugPrint('LOOK done');
    await _show(
      'left on',
      const FigureView(key: ValueKey('on'), move: 'squat'),
      1000,
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.theme,
    home: Scaffold(body: SafeArea(child: _shown)),
  );
}
