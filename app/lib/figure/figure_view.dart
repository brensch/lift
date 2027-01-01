/// The 3D figure doing an exercise, slowly turning: drag to turn it, tap to
/// stop it and to start it again, pinch or tap twice to come nearer.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'figure_hold.dart';
import 'figure_ink.dart';
import 'figure_moves.dart';
import 'figure_renderer.dart';

/// How near the view is as it opens, and the nearest and furthest it goes.
const _asOpened = 1.0;
const _nearest = 0.2;
const _furthest = 1.5;

/// How far round from right behind a change of its backside is shown.
const _aside = 0.7;

/// How far it turns by itself in a second, once round in twenty, and how long
/// it is left as somebody turned it before it goes on.
const _turning = 2 * math.pi / 20;
const _leftAlone = 3.0;

/// The longest side of the picture: the first pass is twice it, and 4096 is
/// the most some phones can draw.
const _longest = 2048.0;

/// All a picture depends on: while it is the same, there is nothing to draw.
typedef _Seen = (double, double, double, double, double, double, Size, int);

/// A view of the figure: how far round and over, how near, how far right and
/// up.
typedef _View = (double, double, double, double, double);

/// Only one is ever on the screen: for lists and cards there is FigureStill.
class FigureView extends StatefulWidget {
  /// The exercise's key; null, or one with no move, is only standing.
  final String? move;

  /// How much each muscle works, 0 to 1, by its id.
  final Map<String, double> shares;

  /// Which muscles are striped.
  final Set<String> striped;

  /// How far from M (0) to F (1) its body is, and how much of a backside it
  /// has, -1 to 1.
  final double mix;
  final double cake;

  /// The emoji on its head; none when empty.
  final String face;

  /// Only these muscles, all the way, in place of [shares].
  final Set<String>? focus;

  /// Where one that only stands is seen from.
  final FigureSide side;

  /// What it is shown for: it turns to [side] again when that is another.
  final Object? about;

  /// Called when it can't be drawn.
  final VoidCallback? onFailed;

  const FigureView({
    super.key,
    this.move,
    this.shares = const {},
    this.striped = const {},
    this.mix = 0,
    this.cake = 0,
    this.face = '',
    this.focus,
    this.side = FigureSide.front,
    this.about,
    this.onFailed,
  });

  @override
  State<FigureView> createState() => _FigureViewState();
}

class _FigureViewState extends State<FigureView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _picture = ValueNotifier<ui.Image?>(null);
  FigureRenderer? _figure;
  late FigureInk _ink;
  Size _box = Size.zero;
  Size _size = Size.zero;
  Duration _last = Duration.zero;
  double _phase = 0;
  double _spin = 0;

  /// Whether it stands at its hardest point: it has no move, or the phone is
  /// set to show less.
  bool _still = false;

  /// Whether it turns by itself: not where the phone is set to show less.
  bool _turns = false;

  /// How much of its own speed it turns at, 0 to 1, and the seconds until it
  /// starts to.
  double _pace = 0;
  double _wait = 0;

  /// Whether a tap has stopped it where it is.
  bool _paused = false;

  /// Whether it couldn't be drawn, and isn't tried again.
  bool _failed = false;

  /// What the last picture was of, and how often its colours have changed.
  _Seen? _seen;
  int _painted = 0;

  /// The emoji it was last drawn wearing.
  String _worn = '';

  /// Where each finger on it is, and how fast one was turning it.
  final _fingers = <int, Offset>{};
  VelocityTracker? _speed;
  Offset _tapped = Offset.zero;

  /// Where the view is on its way to.
  _View? _going;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ink = figureInk(context);
    // Another page is over it: its last picture is all it needs.
    if (!TickerMode.valuesOf(context).enabled) _figure?.rest();
    if (_figure case final figure?) {
      figure.ink = _ink;
      _painted++;
      _hasMove(figure);
      _wake();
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
    if (figure == null || _failed) return;
    if (old.move != widget.move) return _begin();
    try {
      if (old.side != widget.side ||
          old.about != widget.about ||
          !setEquals(old.focus, widget.focus)) {
        _face(figure);
      }
      // What is being changed is seen: the whole body from in front, its
      // backside from behind and to a side.
      if (old.mix != widget.mix) {
        _show(figure, FigureSide.front, 0);
      } else if (old.cake != widget.cake) {
        _show(figure, FigureSide.back, _aside);
      }
      _dress(figure);
      _wake();
    } catch (e) {
      FigureMoves.notDrawn(e);
      _fail();
    }
  }

  /// Turns to the side asked for, or to where the muscles picked out are
  /// seen, all of it in view again.
  void _face(FigureRenderer figure) {
    final move = figure.pose.move;
    final opened =
        move.view * math.pi / 180 +
        FigureMoves.turnTo(widget.move, widget.side);
    // Muscles picked out may be turned away in this move, whichever side
    // they are on standing.
    final to = switch (widget.focus) {
      final focus? when focus.isNotEmpty => figure.facing(
        figureShares(const {}, focus).keys,
        opened,
      ),
      _ => opened,
    };
    const round = 2 * math.pi;
    _spin = 0;
    _wait = _leftAlone;
    _going = (
      to + round * ((figure.yaw - to) / round).round(),
      move.tilt * math.pi / 180,
      _asOpened,
      0,
      0,
    );
  }

  Future<void> _load() async {
    final engine = await FigureMoves.load();
    if (!mounted || _figure != null) return;
    if (engine == null) {
      _fail();
    } else {
      _begin();
    }
  }

  void _begin() {
    if (_failed) return;
    try {
      final engine = FigureMoves.ready!;
      final move = engine.library.read(widget.move);
      final figure = FigureRenderer(engine, move, shares: const {}, ink: _ink);
      figure.yaw += FigureMoves.turnTo(widget.move, widget.side);
      _dress(figure);
      if (_figure case final before?) figure.follow(before);
      _figure = figure;
      _phase = 0;
      _paused = false;
      _hasMove(figure);
      // A muscle picked out before there was a figure to turn: it opens there.
      if (widget.focus?.isNotEmpty ?? false) {
        _face(figure);
        figure.yaw = _going!.$1;
      }
      _going = null;
      _wake();
    } catch (e) {
      FigureMoves.notDrawn(e);
      _fail();
    }
  }

  /// Stops trying, and says so once what is being built is built.
  void _fail() {
    _failed = true;
    _ticker.stop();
    scheduleMicrotask(() {
      if (mounted) widget.onFailed?.call();
    });
  }

  /// Draws again, for as long as there is something new to draw.
  void _wake() {
    if (_failed || _figure == null || _ticker.isActive) return;
    _last = Duration.zero;
    unawaited(_ticker.start());
  }

  void _dress(FigureRenderer figure) {
    figure
      ..colour(
        figureShares(widget.shares, widget.focus),
        figureStriped(widget.striped, widget.shares),
      )
      ..mix = widget.mix
      ..cake = widget.cake
      ..face = widget.face;
    _painted++;
    unawaited(_putOn(widget.face));
  }

  /// Draws again once [face] is ready to go on the head.
  Future<void> _putOn(String face) async {
    if (face.isEmpty) return;
    await FigureMoves.ready?.dress(face);
    if (!mounted || widget.face != face || face == _worn) return;
    _worn = face;
    _painted++;
    _wake();
  }

  /// Turns to be seen level from [side], and [aside] of it.
  void _show(FigureRenderer figure, FigureSide side, double aside) {
    final move = figure.pose.move;
    final to =
        FigureMoves.turnTo(widget.move, side) +
        move.view * math.pi / 180 +
        aside;
    const round = 2 * math.pi;
    final at = to + round * ((figure.yaw - to) / round).round();
    _spin = 0;
    _wait = _leftAlone;
    _going = (
      at,
      move.tilt * math.pi / 180,
      figure.near,
      figure.right,
      figure.up,
    );
  }

  void _hasMove(FigureRenderer figure) {
    _turns = !MediaQuery.disableAnimationsOf(context);
    _still = !_turns || !FigureMoves.has(widget.move ?? '');
    if (_still) _phase = figure.pose.move.hardest;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _picture.dispose();
    _figure?.dispose();
    super.dispose();
  }

  /// Whether it is to turn by itself: not once stopped, nor while somebody
  /// looks at a part of it from near, which would turn out of view.
  bool _turnsNow(FigureRenderer figure) =>
      _turns && !_paused && figure.near > _asOpened * 0.9;

  /// Turns it a little further by itself, from standstill and back gently.
  void _turn(FigureRenderer figure, double passed) {
    if (_fingers.isNotEmpty || _spin != 0 || _going != null) {
      _pace = 0;
      return;
    }
    if (!_turnsNow(figure)) {
      _pace = 0;
    } else if (_wait > 0) {
      _wait -= passed;
    } else {
      _pace += (1 - _pace) * (1 - math.exp(-2 * passed));
      figure.yaw += _turning * _pace * passed;
    }
  }

  void _tick(Duration now) {
    final figure = _figure;
    if (figure == null || _size.isEmpty) return _ticker.stop();
    final passed = math.min((now - _last).inMicroseconds / 1e6, 0.05);
    _last = now;
    if (!_still && !_paused) {
      _phase = (_phase + passed / figure.pose.move.seconds) % 1;
    }
    if (_going case final to?) _glide(figure, to, passed);
    if (_fingers.isEmpty && _spin != 0) {
      figure.yaw += _spin * passed;
      _spin = _spin.abs() < 0.01 ? 0 : _spin * math.exp(-4 * passed);
    }
    _turn(figure, passed);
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
    if (seen == _seen) {
      // Until a finger, a size or a colour wakes it: a ticker that runs has
      // the whole app drawn at every beat of the screen.
      final moves = !_still && !_paused || _turnsNow(figure);
      if (!moves && _spin == 0 && _going == null) _ticker.stop();
      return;
    }
    final dense = _size.height / _box.height;
    figure
      ..line = figureLine(_box.height) * dense
      ..stripe = figureStripe(_box.height) * dense
      ..smooth =
          figureSmooth *
          dense *
          math.max(1, math.sqrt(_asOpened / figure.near));
    try {
      _picture.value = figure.draw(
        _phase,
        _size.width.round(),
        _size.height.round(),
      );
      _seen = seen;
    } catch (e) {
      FigureMoves.notDrawn(e);
      _fail();
    }
  }

  void _glide(FigureRenderer figure, _View to, double passed) {
    final share = MediaQuery.disableAnimationsOf(context)
        ? 1.0
        : 1 - math.exp(-12 * passed);
    final (yaw, pitch, near, right, up) = to;
    figure
      ..yaw += (yaw - figure.yaw) * share
      ..pitch += (pitch - figure.pitch) * share
      ..near += (near - figure.near) * share
      ..right += (right - figure.right) * share
      ..up += (up - figure.up) * share;
    final left = math.max(
      (near - figure.near).abs(),
      math.max((yaw - figure.yaw).abs(), (pitch - figure.pitch).abs()),
    );
    if (left < 0.001) _going = null;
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
      _wake();
      return;
    }
    final (before, apart) = _pinch();
    _fingers[event.pointer] = event.localPosition;
    final (after, now) = _pinch();
    if (apart > 0 && now > 0) _zoom(figure, apart / now, before, after);
    _wake();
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
    final whole = figure.whole(aspect);
    figure.near = (figure.near * by).clamp(
      _nearest * math.sqrt(whole),
      _furthest * whole,
    );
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
    _wait = _leftAlone;
    _wake();
  }

  /// Stops where it is, or goes on from there.
  void _tap() {
    if (_still && !_turns) return;
    _paused = !_paused;
    _wait = 0;
    _wake();
  }

  /// Comes in on what was tapped, or goes back to where it was.
  void _doubleTap() {
    final figure = _figure;
    if (figure == null) return;
    if (figure.near < _asOpened * 0.9) {
      _going = (figure.yaw, figure.pitch, _asOpened, 0, 0);
      return _wake();
    }
    final (near, right, up) = (figure.near, figure.right, figure.up);
    _zoom(figure, 0.45, _tapped, _box.center(Offset.zero));
    _going = (figure.yaw, figure.pitch, figure.near, figure.right, figure.up);
    figure
      ..near = near
      ..right = right
      ..up = up;
    _wake();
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
        onTap: _tap,
        child: LayoutBuilder(
          builder: (context, box) {
            final dense = math.min(
              MediaQuery.devicePixelRatioOf(context),
              math.min(2.5, _longest / box.biggest.longestSide),
            );
            _box = box.biggest;
            if (_size != _box * dense) {
              _size = _box * dense;
              _wake();
            }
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
