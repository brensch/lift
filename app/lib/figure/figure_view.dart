/// The 3D figure doing a lift: drag to turn it, pinch or tap twice to come
/// nearer, and a line to change its shape.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_gpu/gpu.dart' as gpu;
import 'package:material_ui/material_ui.dart';

import '../services/app_logger.dart';
import '../theme/theme_spec.dart';
import 'figure_data.dart';
import 'figure_hold.dart';
import 'figure_renderer.dart';

const _files = 'assets/figure';

/// How near the view is as it opens, and the nearest and furthest it goes.
const _asOpened = 0.74;
const _nearest = 0.14;
const _furthest = 1.1;

/// How wide the lines are, and how far around they are smoothed, as opened:
/// nearer by, the model's ragged edges are larger too.
const _line = 0.9;
const _smooth = 1.7;

/// The longest side of the picture: the first pass is twice it, and 4096 is
/// the most some phones can draw.
const _longest = 2048.0;

/// Read once: every lift's figure is the one body.
Future<FigureBody>? _body;

Future<FigureBody> _readBody() async {
  final bytes = await rootBundle.load('$_files/body.bin');
  return Isolate.run(() => FigureBody.read(bytes));
}

Future<FigureRenderer> _open(String move, FigureInk ink) async {
  final shaders = gpu.ShaderLibrary.fromAsset('$_files/figure.shaderbundle');
  final file = rootBundle.load('$_files/$move.bin');
  final use = rootBundle.loadString('$_files/use.json');
  final body = await (_body ??= _readBody());
  final uses = (jsonDecode(await use) as Map)[move] as Map? ?? const {};
  return FigureRenderer(
    shaders: (await shaders)!,
    body: body,
    move: FigureMove.read(await file, body),
    near: _asOpened,
    used: {
      for (final MapEntry(:key, :value) in uses.entries)
        int.parse(key as String): (value as num).toDouble(),
    },
    ink: ink,
  );
}

class FigureView extends StatefulWidget {
  final String move;

  const FigureView({super.key, required this.move});

  @override
  State<FigureView> createState() => _FigureViewState();
}

class _FigureViewState extends State<FigureView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _picture = ValueNotifier<ui.Image?>(null);
  final _mix = ValueNotifier<double>(0);
  FigureRenderer? _figure;
  late FigureInk _ink;
  bool _asked = false;
  Size _box = Size.zero;
  Size _size = Size.zero;
  Duration _last = Duration.zero;
  double _phase = 0;
  double _spin = 0;

  /// Where each finger on it is, and how fast one was turning it.
  final _fingers = <int, Offset>{};
  VelocityTracker? _speed;
  Offset _tapped = Offset.zero;

  /// Where a double tap is taking the view: how near, how far right and up.
  (double, double, double)? _going;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final t = context.tokens;
    final dark = t.brightness == Brightness.dark;
    _ink = FigureInk(
      paper: Color.lerp(t.background, Colors.white, dark ? 0.9 : 0.65)!,
      line: dark ? t.background : Color.lerp(t.background, t.text, 0.56)!,
      little: Color.lerp(t.primary, Colors.white, 0.72)!,
      some: Color.lerp(t.primary, Colors.white, 0.5)!,
      most: t.primary,
    );
    _figure?.ink = _ink;
    if (!_asked) {
      _asked = true;
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    try {
      final figure = await _open(widget.move, _ink);
      if (!mounted) return figure.dispose();
      figure.ink = _ink;
      _figure = figure;
      unawaited(_ticker.start());
    } on Exception catch (e) {
      AppLogger.instance.warn('Figure', 'not drawn', error: e);
      if (!kReleaseMode) debugPrint('figure not drawn: $e');
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _picture.dispose();
    _figure?.dispose();
    _mix.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final figure = _figure;
    if (figure == null || _size.isEmpty) return;
    final passed = math.min((now - _last).inMicroseconds / 1e6, 0.05);
    _last = now;
    _phase = (_phase + passed / figure.pose.move.seconds) % 1;
    if (_going case final to?) _glide(figure, to, passed);
    if (_fingers.isEmpty) {
      figure.yaw += _spin * passed;
      _spin *= math.exp(-4 * passed);
    }
    final dense = _size.height / _box.height;
    figure
      ..mix = _mix.value
      ..line = _line * dense
      ..smooth =
          _smooth * dense * math.max(1, math.sqrt(_asOpened / figure.near));
    _picture.value = figure.draw(
      _phase,
      _size.width.round(),
      _size.height.round(),
    );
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
    final t = context.tokens;
    return Column(
      children: [
        Expanded(
          child: RawGestureDetector(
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
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: ValueListenableBuilder(
            valueListenable: _mix,
            builder: (context, mix, _) => Slider(
              value: mix,
              activeColor: t.text,
              onChanged: (v) => _mix.value = v,
            ),
          ),
        ),
      ],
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
