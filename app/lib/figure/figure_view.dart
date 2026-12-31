/// The 3D figure doing a lift: drag to turn it, pinch to come nearer, and a
/// line to change its shape.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_gpu/gpu.dart' as gpu;
import 'package:material_ui/material_ui.dart';

import '../services/app_logger.dart';
import '../theme/theme_spec.dart';
import 'figure_data.dart';
import 'figure_renderer.dart';

const _files = 'assets/figure';

/// Read once: every lift's figure is the one body.
Future<FigureBody>? _body;

Future<FigureBody> _readBody() async {
  final bytes = await rootBundle.load('$_files/body.bin');
  return Isolate.run(() => FigureBody.read(bytes));
}

Future<FigureRenderer> _open(String move) async {
  final shaders = gpu.ShaderLibrary.fromAsset('$_files/figure.shaderbundle');
  final file = rootBundle.load('$_files/$move.bin');
  final light = rootBundle.loadString('$_files/light.json');
  final use = rootBundle.loadString('$_files/use.json');
  final body = await (_body ??= _readBody());
  final uses = (jsonDecode(await use) as Map)[move] as Map? ?? const {};
  return FigureRenderer(
    shaders: (await shaders)!,
    body: body,
    move: FigureMove.read(await file),
    used: {
      for (final MapEntry(:key, :value) in uses.entries)
        int.parse(key as String): (value as num).toDouble(),
    },
    studio: [
      for (final row in jsonDecode(await light) as List<dynamic>)
        ((row as List<dynamic>).first as num).toDouble(),
    ],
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
  Size _size = Size.zero;
  Duration _last = Duration.zero;
  double _phase = 0;
  double _spin = 0;
  double _nearWas = 1;
  bool _turning = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final figure = await _open(widget.move);
      if (!mounted) return;
      _figure = figure;
      unawaited(_ticker.start());
    } on Exception catch (e) {
      AppLogger.instance.warn('Figure', 'not drawn', error: e);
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
    if (!_turning) {
      figure.yaw += _spin * passed;
      _spin *= math.exp(-4 * passed);
    }
    figure.mix = _mix.value;
    _picture.value = figure.draw(
      _phase,
      _size.width.round(),
      _size.height.round(),
    );
  }

  void _drag(PointerMoveEvent event) {
    final figure = _figure;
    if (!_turning || figure == null) return;
    final height = context.size?.height ?? 1;
    final turn = 2 * math.pi / height;
    figure
      ..yaw -= event.delta.dx * turn
      ..pitch = (figure.pitch + event.delta.dy * turn).clamp(-0.5, 1.2);
  }

  void _letGo(DragEndDetails details) {
    _turning = false;
    final height = context.size?.height ?? 1;
    _spin = -(details.primaryVelocity ?? 0) * 2 * math.pi / height;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      children: [
        Expanded(
          child: Listener(
            onPointerMove: _drag,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragDown: (_) => _spin = 0,
              onHorizontalDragStart: (_) => _turning = true,
              onHorizontalDragEnd: _letGo,
              onHorizontalDragCancel: () => _turning = false,
              onScaleStart: (_) => _nearWas = _figure?.near ?? 1,
              onScaleUpdate: (details) =>
                  _figure?.near = (_nearWas / details.scale).clamp(0.25, 1.5),
              child: LayoutBuilder(
                builder: (context, box) {
                  final dense = math.min(
                    MediaQuery.devicePixelRatioOf(context),
                    2.5,
                  );
                  _size = box.biggest * dense;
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
