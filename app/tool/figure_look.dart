/// Only the figure, going through all it does by itself: to see and measure it
/// on an emulator or a simulator with nobody signed in.
/// `flutter run --profile -t tool/figure_look.dart`. The log says which step
/// it is at.
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' show FramePhase;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/figure/figure_ink.dart';
import 'package:schlift/figure/figure_moves.dart';
import 'package:schlift/figure/figure_renderer.dart';
import 'package:schlift/figure/figure_still.dart';
import 'package:schlift/figure/figure_view.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/theme/schlift_spec.dart';

/// Colours to look at: what a squat works, near enough.
const _shares = {
  'vastus_lateralis': 1.0,
  'vastus_medialis': 1.0,
  'gluteus_maximus': 1.0,
  'adductor_magnus': 0.5,
  'rectus_femoris': 0.25,
  'soleus': 0.25,
  'erector_spinae': 0.25,
};

const _seconds = int.fromEnvironment('EACH', defaultValue: 4);

/// With this, only the moves and stills, so many times over; below nought,
/// only the stills, once.
const _again = int.fromEnvironment('ROUNDS');

/// With this, every move there is, six at a time.
const _every = bool.fromEnvironment('EVERY');

void main() => runApp(const _Look());

class _Look extends StatefulWidget {
  const _Look();

  @override
  State<_Look> createState() => _LookState();
}

class _LookState extends State<_Look> {
  Widget _shown = const SizedBox.expand();
  final _spans = <FrameTiming>[];

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_spans.addAll);
    unawaited(_run());
  }

  Future<void> _wait([int seconds = _seconds]) =>
      Future.delayed(Duration(seconds: seconds));

  void _show(Widget shown) => setState(() => _shown = shown);

  void _say(String step) {
    final spans = _spans.toList();
    _spans.clear();
    var times = '';
    if (spans.length > 20) {
      final starts = [
        for (final f in spans) f.timestampInMicroseconds(FramePhase.vsyncStart),
      ];
      int at(Duration Function(FrameTiming) of, double share) {
        final all = [for (final f in spans) of(f).inMicroseconds]..sort();
        return all[((all.length - 1) * share).round()];
      }

      final fps = (starts.length - 1) * 1e6 / (starts.last - starts.first);
      times =
          ' fps ${fps.toStringAsFixed(1)} '
          'build ${at((f) => f.buildDuration, .5)}/'
          '${at((f) => f.buildDuration, .99)} '
          'raster ${at((f) => f.rasterDuration, .5)}/'
          '${at((f) => f.rasterDuration, .99)} us';
    }
    debugPrint('LOOK $step ${ProcessInfo.currentRss ~/ (1 << 20)} MB$times');
  }

  /// Spread over the whole file: its neighbours are each other's variations.
  List<String> _some(List<String> keys, int count) => [
    for (var i = 0; i < count; i++) keys[i * keys.length ~/ count],
  ];

  /// The same moves and stills over and over: does memory level off?
  Future<void> _rounds(List<String> keys) async {
    for (var round = 1; round <= _again; round++) {
      for (final (i, key) in _some(keys, 25).indexed) {
        _show(
          FigureView(move: key, shares: _shares, body: i.isEven ? 'm' : 'f'),
        );
        await Future<void>.delayed(const Duration(milliseconds: 1200));
      }
      _show(_stills(keys));
      await _wait(4);
      _show(const SizedBox.expand());
      await _wait(8);
      _say('round$round');
      await _wait(3);
    }
    await _wait(40);
    _say('after');
  }

  /// Every move, six on the screen at once: says which, and which took longest
  /// to read.
  Future<void> _all(FigureEngine engine, List<String> keys) async {
    var longest = Duration.zero;
    var slowest = '';
    var read = 0;
    for (final key in keys) {
      final took = Stopwatch()..start();
      final move = engine.library.read(key);
      if (took.elapsed > longest) (longest, slowest) = (took.elapsed, key);
      if (FigureMoves.has(key) && move.seconds > 0) read++;
    }
    _say('read:$read:of:${keys.length}:$slowest:${longest.inMicroseconds}us');
    for (var i = 0; i < keys.length; i += 6) {
      final six = keys.skip(i).take(6).toList();
      _show(
        GridView.count(
          crossAxisCount: 2,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final key in six)
              FigureView(
                key: ValueKey(key),
                move: key,
                shares: _shares,
                body: i % 12 == 0 ? 'm' : 'f',
              ),
          ],
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 600));
      debugPrint('LOOK six ${six.join(' ')}');
      await Future<void>.delayed(const Duration(milliseconds: 2900));
    }
    _say('every');
    _show(const SizedBox.expand());
    await _wait(20);
    _say('after');
  }

  Future<void> _run() async {
    await _wait(6);
    _say('before');
    await _wait(3);
    final engine = (await FigureMoves.load())!;
    final keys = engine.library.keys.where((k) => !k.startsWith('_')).toList();
    await _wait(4);
    _say('loaded');
    await _wait(3);
    if (_again < 0) {
      _show(_stills(keys));
      await _wait(8);
      _say('stills');
      return;
    }
    if (_again > 0) return _rounds(keys);
    if (_every) return _all(engine, keys);
    _show(const FigureView(move: 'squat', shares: _shares));
    await _wait(8);
    _say('open');
    await _wait(3);
    for (var i = 0; i < 20; i++) {
      _show(const SizedBox.expand());
      await Future<void>.delayed(const Duration(milliseconds: 250));
      _show(FigureView(key: ValueKey(i), move: 'squat', shares: _shares));
      await Future<void>.delayed(const Duration(milliseconds: 700));
    }
    await _wait(4);
    _say('reopened');
    await _wait(3);
    for (final (i, key) in _some(keys, 25).indexed) {
      debugPrint('LOOK move $key');
      _show(FigureView(move: key, shares: _shares, body: i.isEven ? 'm' : 'f'));
      await _wait();
    }
    _say('moves');
    await _wait(3);
    _show(const FigureView(shares: _shares));
    await _wait(3);
    _say('standing');
    await _wait(3);
    _show(
      Theme(
        data: AppTheme.build(
          schliftSpec.copyWith(
            background: const Color(0xFF161614),
            text: Colors.white,
          ),
        ),
        child: const ColoredBox(
          color: Color(0xFF161614),
          child: FigureView(move: 'squat', shares: _shares),
        ),
      ),
    );
    await _wait(6);
    _say('dark');
    for (final key in [
      'band_ankle_eversion',
      'hand_gripper',
      'neck_side_raise',
      'wrist_curl',
      'squat',
      'pallof_press',
      'overhead_shrug',
      'landmine_squat',
      'deadlift',
    ]) {
      _show(
        Center(
          child: AspectRatio(
            aspectRatio: 1,
            child: FigureView(move: key, shares: _shares),
          ),
        ),
      );
      await _wait(1);
      debugPrint('LOOK move $key');
      await _wait();
    }
    await _wait(3);
    _show(_stills(keys));
    await _wait(6);
    _say('stills');
    await _wait(4);
    _show(const SizedBox.expand());
    await _wait(6);
    _say('after');
  }

  Widget _stills(List<String> keys) => Column(
    children: [
      for (final side in FigureSide.values)
        SizedBox(
          height: 220,
          child: Row(
            children: [
              for (final body in ['m', 'f'])
                Expanded(
                  child: FigureStill(shares: _shares, side: side, body: body),
                ),
            ],
          ),
        ),
      Wrap(
        children: [
          for (final key in _some(keys, 30))
            SizedBox.square(
              dimension: 56,
              child: FigureStill(move: key, shares: _shares),
            ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.theme,
    home: Scaffold(body: SafeArea(child: _shown)),
  );
}
