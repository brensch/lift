/// The figure doing an exercise in a list's row: small, seen from one side,
/// and moving beside as many others as are on the screen.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/less_motion.dart';
import 'figure_ink.dart';
import 'figure_moves.dart';
import 'figure_renderer.dart';

/// How long a row's picture is shown before its next: small as it is, thirty a
/// second are as smooth as more.
const _each = Duration(microseconds: 33000);

/// How much of a beat of the screen the rows take between them. Those left
/// over are drawn in the next, so a slow phone's move in fewer steps and its
/// list scrolls as well as ever.
const _share = Duration(microseconds: 2500);

/// How high a picture is, about, in metres.
const _tall = 3.2;

/// What lines are smoothed over leaves out all that is thinner than this share
/// of it, and draws in bits what is hardly thicker.
const _seen = 0.95;

/// Draws every row on the screen in turn, whichever has waited longest first.
abstract final class _Rows {
  static final _all = <_FigureRowState>[];
  static Timer? _later;
  static int? _asked;

  static void add(_FigureRowState row) {
    if (!_all.contains(row)) _all.insert(0, row);
    _ask();
  }

  static void remove(_FigureRowState row) {
    _all.remove(row);
    if (_all.isNotEmpty) return;
    _later?.cancel();
    _later = null;
    if (_asked case final asked?) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(asked);
    }
    _asked = null;
  }

  static void _ask() {
    _later?.cancel();
    _later = null;
    _asked ??= SchedulerBinding.instance.scheduleFrameCallback(_draw);
  }

  static void _draw(Duration now) {
    _asked = null;
    final spent = Stopwatch()..start();
    var begun = false;
    for (final row in [..._all]) {
      if (!row._due(now)) continue;
      // The first picture takes far longer than the next: one a beat.
      final first = row._figure == null;
      if (first && begun) continue;
      if (spent.elapsed > _share) break;
      begun |= first;
      _all.remove(row);
      if (row._draw(now)) _all.add(row);
    }
    if (_all.isEmpty) return;
    if (_all.any((row) => row._due(now))) return _ask();
    // Not at every beat: a list that only lies there would have the whole app
    // drawn at each.
    _later = Timer(_each ~/ 2, _ask);
  }
}

class FigureRow extends StatefulWidget {
  /// The exercise's key; one with no move only stands.
  final String? move;

  /// How much each muscle works, 0 to 1, by its id.
  final Map<String, double> shares;

  /// How far from F (0) to M (1) its body is, and how much of a backside it
  /// has, -1 to 1.
  final double mix;
  final double cake;

  /// The emoji on its head; none when empty.
  final String face;

  /// Where one that only stands is seen from.
  final FigureSide side;

  /// Called when it can't be drawn.
  final VoidCallback? onFailed;

  const FigureRow({
    super.key,
    this.move,
    this.shares = const {},
    this.mix = 0,
    this.cake = 0,
    this.face = '',
    this.side = FigureSide.front,
    this.onFailed,
  });

  @override
  State<FigureRow> createState() => _FigureRowState();
}

class _FigureRowState extends State<FigureRow> {
  final _picture = ValueNotifier<ui.Image?>(null);
  FigureRenderer? _figure;
  late FigureInk _ink;
  late double _dense;
  Size _size = Size.zero;

  /// When it was last drawn, and how far through its move.
  Duration? _last;
  double _phase = 0;

  /// Whether the phone is set to show less, and whether another page is over it.
  bool _calm = false;
  bool _covered = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final engine = await FigureMoves.load();
    await engine?.dress(widget.face);
    if (!mounted) return;
    if (engine == null) return _fail();
    _wake();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ink = figureInk(context);
    _dense = MediaQuery.devicePixelRatioOf(context);
    _calm = lessMotion(context);
    _covered = !TickerMode.valuesOf(context).enabled;
    _figure?.ink = _ink;
    if (_covered) {
      _Rows.remove(this);
      _figure?.rest();
    } else {
      _wake();
    }
  }

  @override
  void didUpdateWidget(FigureRow old) {
    super.didUpdateWidget(old);
    if (old.move != widget.move || old.side != widget.side) {
      _picture.value = null;
      _figure?.dispose();
      _figure = null;
      _last = null;
    } else if (!mapEquals(old.shares, widget.shares)) {
      _figure?.colour(figureShares(widget.shares, null));
    } else if (old.mix == widget.mix &&
        old.cake == widget.cake &&
        old.face == widget.face) {
      return;
    }
    if (old.face != widget.face) {
      unawaited(_load());
    } else {
      _wake();
    }
  }

  bool get _moves => !_calm && FigureMoves.has(widget.move ?? '');

  void _wake() {
    if (_failed || _covered || _size.isEmpty || FigureMoves.ready == null) {
      return;
    }
    _Rows.add(this);
  }

  void _fail() {
    _failed = true;
    _Rows.remove(this);
    scheduleMicrotask(() {
      if (mounted) widget.onFailed?.call();
    });
  }

  @override
  void dispose() {
    _Rows.remove(this);
    _picture.dispose();
    _figure?.dispose();
    super.dispose();
  }

  /// Whether its next picture is to be drawn: not while the list has it ready
  /// beyond the screen's edge, once it has one. One that only stands is asked
  /// for once and is done, wherever it is.
  bool _due(Duration now) {
    final last = _last;
    if (last == null || !_moves) return true;
    if (now - last < _each) return false;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return false;
    final top = box.localToGlobal(Offset.zero).dy;
    return top < MediaQuery.sizeOf(context).height && top + box.size.height > 0;
  }

  /// Draws it, and answers whether it is to be drawn again.
  bool _draw(Duration now) {
    final width = (_size.width * _dense).round();
    final height = (_size.height * _dense).round();
    try {
      final figure = _figure ??= _begin(height);
      final passed = now - (_last ?? now);
      // One that was out of sight goes on from where it was.
      final step = math.min(passed.inMicroseconds / 1e6, 0.1);
      if (_moves) _phase = (_phase + step / figure.pose.move.seconds) % 1;
      _last = now;
      figure
        ..mix = widget.mix
        ..cake = widget.cake
        ..face = widget.face;
      _picture.value = figure.draw(_phase, width, height);
      return _moves;
    } catch (e) {
      FigureMoves.notDrawn(e);
      _fail();
      return false;
    }
  }

  FigureRenderer _begin(int height) {
    final engine = FigureMoves.ready!;
    final move = engine.library.read(widget.move);
    final high = height / _dense;
    final smooth = figureSmooth * (high / 240).clamp(0.65, 1) * _dense;
    _phase = move.hardest;
    final figure = FigureRenderer(
      engine,
      move,
      shares: figureShares(widget.shares, null),
      ink: _ink,
      use: FigureUse.row,
      least: _tall / height * _seen * smooth / 2,
    );
    return figure
      ..yaw += FigureMoves.turnTo(widget.move, widget.side)
      ..line = figureLine(high) * _dense
      ..smooth = smooth;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (box.biggest != _size && box.biggest.isFinite) {
        _size = box.biggest;
        _wake();
      }
      // On its own, or every picture would have its row drawn again.
      return RepaintBoundary(
        child: ValueListenableBuilder(
          valueListenable: _picture,
          builder: (context, picture, _) => SizedBox.expand(
            child: picture == null
                ? null
                : RawImage(image: picture, fit: BoxFit.fill),
          ),
        ),
      );
    },
  );
}
