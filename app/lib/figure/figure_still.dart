/// A picture of the figure in an exercise, for lists and cards: drawn once by
/// what draws the moving one, and kept.
library;

import 'dart:async';
import 'dart:collection';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'figure_ink.dart';
import 'figure_moves.dart';
import 'figure_renderer.dart';

/// How much memory the kept pictures may take.
const _mostBytes = 12 * 1024 * 1024;

/// How high a picture is, about, in metres.
const _tall = 3.2;

/// What the lines are smoothed over leaves out all that is thinner than this
/// share of it, and draws in bits what is hardly thicker.
const _seen = 0.95;

/// How long pictures are kept once none is shown.
const _keptFor = Duration(seconds: 30);

/// What a picture is of: two alike are one picture.
@immutable
class _Subject {
  final String? move;
  final Map<String, double> shares;
  final Set<String> striped;
  final double mix;
  final double cake;
  final String face;
  final FigureSide side;
  final FigureInk ink;
  final int width;
  final int height;
  final double dense;
  final String? near;

  const _Subject({
    required this.move,
    required this.shares,
    required this.striped,
    required this.mix,
    required this.cake,
    required this.face,
    required this.side,
    required this.ink,
    required this.width,
    required this.height,
    required this.dense,
    required this.near,
  });

  @override
  bool operator ==(Object other) =>
      other is _Subject &&
      other.move == move &&
      other.mix == mix &&
      other.cake == cake &&
      other.face == face &&
      other.side == side &&
      other.width == width &&
      other.height == height &&
      other.ink == ink &&
      other.near == near &&
      mapEquals(other.shares, shares) &&
      setEquals(other.striped, striped);

  @override
  int get hashCode => Object.hash(
    move,
    mix,
    cake,
    face,
    side,
    width,
    height,
    ink,
    near,
    Object.hashAllUnordered(striped),
    Object.hashAllUnordered([
      for (final MapEntry(:key, :value) in shares.entries)
        Object.hash(key, value),
    ]),
  );
}

/// The pictures drawn so far, those used last at the end, and those asked
/// for, drawn one a frame.
abstract final class _Pictures {
  static final _kept = <_Subject, ui.Image>{};
  static final _asked = Queue<(_Subject, Completer<ui.Image?>)>();
  static int _bytes = 0;
  static bool _drawing = false;
  static int _shown = 0;
  static Timer? _leaving;

  static bool _watching = false;

  static void show() {
    if (!_watching) WidgetsBinding.instance.addObserver(_MemoryShort());
    _watching = true;
    _shown++;
    _leaving?.cancel();
    _leaving = null;
  }

  static void hide() {
    if (--_shown > 0 || _kept.isEmpty) return;
    _leaving = Timer(_keptFor, letGo);
  }

  /// Those on the screen stay: each has its own hold on its picture.
  static void letGo() {
    for (final image in _kept.values) {
      image.dispose();
    }
    _kept.clear();
    _bytes = 0;
  }

  static int _size(ui.Image image) => 4 * image.width * image.height;

  static ui.Image? find(_Subject subject) {
    final image = _kept.remove(subject);
    if (image == null) return null;
    _kept[subject] = image;
    return image.clone();
  }

  static Future<ui.Image?> ask(_Subject subject) {
    final answer = Completer<ui.Image?>();
    _asked.add((subject, answer));
    _next();
    return answer.future;
  }

  static void forget(_Subject subject) => _asked.removeWhere((asked) {
    final (one, answer) = asked;
    if (!identical(one, subject)) return false;
    answer.complete(null);
    return true;
  });

  static void _next() {
    if (_drawing || _asked.isEmpty) return;
    _drawing = true;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      _drawing = false;
      if (_asked.isEmpty) return;
      final (subject, answer) = _asked.removeFirst();
      ui.Image? picture;
      try {
        picture = find(subject) ?? _draw(subject);
      } catch (e) {
        FigureMoves.notDrawn(e);
      }
      answer.complete(picture);
      _next();
    });
  }

  static ui.Image? _draw(_Subject subject) {
    final engine = FigureMoves.ready;
    if (engine == null) return null;
    final move = engine.library.read(subject.move);
    final high = subject.height / subject.dense;
    final smooth = figureSmooth * (high / 240).clamp(0.65, 1) * subject.dense;
    final figure = FigureRenderer(
      engine,
      move,
      shares: subject.shares,
      striped: subject.striped,
      ink: subject.ink,
      use: FigureUse.still,
      least: _tall / subject.height * _seen * smooth / 2,
    );
    figure
      ..mix = subject.mix
      ..cake = subject.cake
      ..face = subject.face;
    figure.yaw += FigureMoves.turnTo(subject.move, subject.side);
    if (subject.near case final near?) {
      figure.closeOn([near], move.hardest, subject.width / subject.height);
    }
    figure
      ..line = figureLine(high) * subject.dense
      ..stripe = figureStripe(high) * subject.dense
      ..smooth = smooth;
    final image = figure.keep(move.hardest, subject.width, subject.height);
    _kept[subject] = image;
    _bytes += _size(image);
    while (_bytes > _mostBytes && _kept.length > 1) {
      final old = _kept.remove(_kept.keys.first)!;
      _bytes -= _size(old);
      old.dispose();
    }
    return image.clone();
  }
}

/// Lets go of what is only kept to be quick, when the phone asks.
class _MemoryShort with WidgetsBindingObserver {
  @override
  void didHaveMemoryPressure() {
    _Pictures.letGo();
    FigureMoves.ready?.letGo();
  }
}

class FigureStill extends StatefulWidget {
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

  /// A muscle to come in on, where it is a small one.
  final String? near;

  /// Called when it can't be drawn.
  final VoidCallback? onFailed;

  const FigureStill({
    super.key,
    this.move,
    this.shares = const {},
    this.striped = const {},
    this.mix = 0,
    this.cake = 0,
    this.face = '',
    this.focus,
    this.side = FigureSide.front,
    this.near,
    this.onFailed,
  });

  @override
  State<FigureStill> createState() => _FigureStillState();
}

class _FigureStillState extends State<FigureStill> {
  _Subject? _subject;
  ui.Image? _picture;

  @override
  void initState() {
    super.initState();
    _Pictures.show();
  }

  @override
  void dispose() {
    if (_subject case final subject?) _Pictures.forget(subject);
    _picture?.dispose();
    _Pictures.hide();
    super.dispose();
  }

  void _see(BuildContext context, Size box) {
    if (box.isEmpty || !box.isFinite) return;
    final dense = MediaQuery.devicePixelRatioOf(context);
    final subject = _Subject(
      move: widget.move,
      shares: figureShares(widget.shares, widget.focus),
      striped: figureStriped(widget.striped, widget.shares),
      mix: widget.mix,
      cake: widget.cake,
      face: widget.face,
      side: widget.side,
      ink: figureInk(context),
      width: (box.width * dense).round(),
      height: (box.height * dense).round(),
      dense: dense,
      near: widget.near,
    );
    if (subject == _subject) return;
    final old = _subject;
    if (old != null) _Pictures.forget(old);
    _subject = subject;
    if (_Pictures.find(subject) case final had?) {
      _picture?.dispose();
      _picture = had;
      return;
    }
    // Nothing, rather than another exercise. The same one's picture stays
    // until the one in its new colours is there.
    if (old?.move != subject.move) {
      _picture?.dispose();
      _picture = null;
    }
    unawaited(_ask(subject));
  }

  Future<void> _ask(_Subject subject) async {
    final engine = await FigureMoves.load();
    await engine?.dress(subject.face);
    if (!mounted || !identical(subject, _subject)) return;
    final picture = await _Pictures.ask(subject);
    if (!mounted || !identical(subject, _subject)) {
      picture?.dispose();
      return;
    }
    setState(() {
      _picture?.dispose();
      _picture = picture;
    });
    if (picture == null) widget.onFailed?.call();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      _see(context, box.biggest);
      return SizedBox.expand(
        child: _picture == null
            ? null
            : RawImage(image: _picture, fit: BoxFit.fill),
      );
    },
  );
}
