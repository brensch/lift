/// The 3D figure doing an exercise: drag to turn it, pinch or tap twice to
/// come nearer.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_logger.dart';
import 'figure_hold.dart';
import 'figure_ink.dart';
import 'figure_moves.dart';
import 'figure_renderer.dart';

/// How near the view is as it opens, and the nearest and furthest it goes.
const _asOpened = 1.0;
const _nearest = 0.2;
const _furthest = 1.5;

/// The longest side of the picture: the first pass is twice it, and 4096 is
/// the most some phones can draw.
const _longest = 2048.0;

/// All a picture depends on: while it is the same, there is nothing to draw.
typedef _Seen = (double, double, double, double, double, double, Size, int);

/// Only one is ever on the screen: for lists and cards there is FigureStill.
class FigureView extends StatefulWidget {
  /// The exercise's key; null, or one with no move, is only standing.
  final String? move;

  /// How much each muscle works, 0 to 1, by its id.
  final Map<String, double> shares;

  /// 'm' or 'f'.
  final String body;

  /// Only these muscles, all the way, in place of [shares].
  final Set<String>? focus;
  final FigureSide side;

  /// Called when it can't be drawn.
  final VoidCallback? onFailed;

  const FigureView({
    super.key,
    this.move,
    this.shares = const {},
    this.body = 'm',
    this.focus,
    this.side = FigureSide.front,
    this.onFailed,
  });

  @override
  State<FigureView> createState() => _FigureViewState();
}

class _FigureViewState extends State<FigureView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _picture = ValueNotifier<ui.Image?>(null);
  FigureRenderer? _figure;

  /// The move before, whose picture is on the screen until this one's first:
  /// let go any sooner, an iPhone's screen stops for good.
  FigureRenderer? _before;
  late FigureInk _ink;
  Size _box = Size.zero;
  Size _size = Size.zero;
  Duration _last = Duration.zero;
  double _phase = 0;
  double _spin = 0;

  /// Whether it stands at its hardest point: it has no move, or the phone is
  /// set to show less.
  bool _still = false;

  /// What the last picture was of, and how often its colours have changed.
  _Seen? _seen;
  int _painted = 0;

  /// Where each finger on it is, and how fast one was turning it.
  final _fingers = <int, Offset>{};
  VelocityTracker? _speed;
  Offset _tapped = Offset.zero;

  /// Where a double tap is taking the view: how near, how far right and up.
  (double, double, double)? _going;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ink = figureInk(context);
    if (_figure case final figure?) {
      figure.ink = _ink;
      _painted++;
      _hasMove(figure);
    } else if (FigureMoves.ready != null) {
      _begin();
    } else {
      unawaited(_load());
    }
  }

  @override
  void didUpdateWidget(FigureView old) {
    super.didUpdateWidget(old);
    final figure = _figure;
    if (figure == null) return;
    if (old.move != widget.move) {
      if (_before == null) {
        _before = figure;
      } else {
        figure.dispose();
      }
      _begin();
    } else {
      if (old.side != widget.side) figure.yaw += math.pi;
      _dress(figure);
    }
  }

  Future<void> _load() async {
    try {
      await FigureMoves.load();
      if (mounted && _figure == null) _begin();
    } on Exception catch (e) {
      AppLogger.instance.warn('Figure', 'not drawn', error: e);
      if (!kReleaseMode) debugPrint('figure not drawn: $e');
      if (mounted) widget.onFailed?.call();
    }
  }

  void _begin() {
    final engine = FigureMoves.ready!;
    final move = engine.library.read(widget.move);
    final figure = _figure = FigureRenderer(
      engine,
      move,
      shares: const {},
      ink: _ink,
    );
    if (widget.side == FigureSide.back) figure.yaw += math.pi;
    _dress(figure);
    _hasMove(figure);
    _phase = _still ? move.hardest : 0;
    _going = null;
    if (!_ticker.isActive) unawaited(_ticker.start());
  }

  void _dress(FigureRenderer figure) {
    figure
      ..shares = figureShares(widget.shares, widget.focus)
      ..mix = figureMix(widget.body);
    _painted++;
  }

  void _hasMove(FigureRenderer figure) {
    _still =
        MediaQuery.disableAnimationsOf(context) ||
        !FigureMoves.has(widget.move ?? '');
    if (_still) _phase = figure.pose.move.hardest;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _picture.dispose();
    _figure?.dispose();
    _before?.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final figure = _figure;
    if (figure == null || _size.isEmpty) return;
    final passed = math.min((now - _last).inMicroseconds / 1e6, 0.05);
    _last = now;
    if (!_still) _phase = (_phase + passed / figure.pose.move.seconds) % 1;
    if (_going case final to?) _glide(figure, to, passed);
    if (_fingers.isEmpty && _spin != 0) {
      figure.yaw += _spin * passed;
      _spin = _spin.abs() < 0.01 ? 0 : _spin * math.exp(-4 * passed);
    }
    final seen = (
      _phase,
      figure.yaw,
      figure.pitch,
      figure.near,
      figure.right,
      figure.up,
      _size,
      _painted,
    );
    if (seen == _seen) return;
    _seen = seen;
    final dense = _size.height / _box.height;
    figure
      ..line = figureLine(_box.height) * dense
      ..smooth =
          figureSmooth *
          dense *
          math.max(1, math.sqrt(_asOpened / figure.near));
    _picture.value = figure.draw(
      _phase,
      _size.width.round(),
      _size.height.round(),
    );
    _before?.dispose();
    _before = null;
  }

  void _glide(
    FigureRenderer figure,
    (double, double, double) to,
    double passed,
  ) {
    final share = 1 - math.exp(-12 * passed);
    final (near, right, up) = to;
    figure
      ..near += (near - figure.near) * share
      ..right += (right - figure.right) * share
      ..up += (up - figure.up) * share;
    if ((near - figure.near).abs() < 0.001) _going = null;
  }

  void _hold(PointerDownEvent event) {
    _fingers[event.pointer] = event.localPosition;
    _spin = 0;
    _going = null;
    _speed = VelocityTracker.withKind(event.kind);
  }

  void _drag(PointerMoveEvent event) {
    final figure = _figure;
    final was = _fingers[event.pointer];
    if (figure == null || was == null) return;
    if (_fingers.length == 1) {
      final turn = 2 * math.pi / _box.height;
      final by = event.localPosition - was;
      _speed?.addPosition(event.timeStamp, event.localPosition);
      figure
        ..yaw -= by.dx * turn
        ..pitch = (figure.pitch + by.dy * turn).clamp(-0.5, 1.2);
      _fingers[event.pointer] = event.localPosition;
      return;
    }
    final (before, apart) = _pinch();
    _fingers[event.pointer] = event.localPosition;
    final (after, now) = _pinch();
    if (apart > 0 && now > 0) _zoom(figure, apart / now, before, after);
  }

  /// The middle of the first two fingers, and how far apart they are.
  (Offset, double) _pinch() {
    final [a, b, ...] = _fingers.values.toList();
    return ((a + b) / 2, (a - b).distance);
  }

  /// Comes nearer by [by], what was under [from] now under [to].
  void _zoom(FigureRenderer figure, double by, Offset from, Offset to) {
    final middle = _box.center(Offset.zero);
    final aspect = _box.aspectRatio;
    final was = (from - middle) * (figure.spans(aspect) / _box.height);
    figure.near = (figure.near * by).clamp(_nearest, _furthest);
    final now = (to - middle) * (figure.spans(aspect) / _box.height);
    figure
      ..right += was.dx - now.dx
      ..up -= was.dy - now.dy
      ..keepNear();
  }

  void _lift(PointerEvent event) {
    if (_fingers.remove(event.pointer) == null || _fingers.isNotEmpty) return;
    if (event is PointerCancelEvent) return;
    final speed = _speed?.getVelocity().pixelsPerSecond.dx ?? 0;
    _spin = -speed * 2 * math.pi / _box.height;
  }

  /// Comes in on what was tapped, or goes back to where it was.
  void _doubleTap() {
    final figure = _figure;
    if (figure == null) return;
    if (figure.near < _asOpened * 0.9) {
      _going = (_asOpened, 0, 0);
      return;
    }
    final (near, right, up) = (figure.near, figure.right, figure.up);
    _zoom(figure, 0.45, _tapped, _box.center(Offset.zero));
    _going = (figure.near, figure.right, figure.up);
    figure
      ..near = near
      ..right = right
      ..up = up;
  }

  @override
  Widget build(BuildContext context) {
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        FigureHold: GestureRecognizerFactoryWithHandlers<FigureHold>(
          FigureHold.new,
          (hold) => hold
            ..onDown = _hold
            ..onMove = _drag
            ..onUp = _lift,
        ),
      },
      child: GestureDetector(
        // Once the finger is up: as it lands it is also a hold, which
        // stops what the view is doing.
        onDoubleTapDown: (details) => _tapped = details.localPosition,
        onDoubleTap: _doubleTap,
        child: LayoutBuilder(
          builder: (context, box) {
            final dense = math.min(
              MediaQuery.devicePixelRatioOf(context),
              math.min(2.5, _longest / box.biggest.longestSide),
            );
            _box = box.biggest;
            _size = _box * dense;
            return RepaintBoundary(
              child: CustomPaint(
                size: box.biggest,
                painter: _FigurePainter(_picture),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FigurePainter extends CustomPainter {
  final ValueNotifier<ui.Image?> picture;

  _FigurePainter(this.picture) : super(repaint: picture);

  @override
  void paint(Canvas canvas, Size size) {
    final image = picture.value;
    if (image == null) return;
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  @override
  bool shouldRepaint(_FigurePainter old) => old.picture != picture;
}
