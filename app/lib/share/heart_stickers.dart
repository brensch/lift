/// The heart rate sticker, and its line for the stickers that show it too.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../theme/theme_spec.dart';
import 'share_workout.dart';
import 'sticker_ink.dart';

/// The heart rate sticker.
Widget heartSticker(
  ThemeSpec t,
  InkColors i,
  ShareWorkout w,
  bool regions,
  bool figures,
) => SizedBox(
  width: 280,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (figures) ...[
        Text.rich(
          t.figuresIn(
            '${copy.share.avgHr} ${w.avgBpm} · ${copy.share.maxHr} ${w.maxBpm}',
            TextStyle(
              fontSize: t.size.body,
              color: i.quiet,
              shadows: i.shadows,
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
      HeartChart(w: w, i: i, height: 56, regions: regions),
    ],
  ),
);

/// The heart rate's line, and with [regions] each lift's stretch of it
/// shaded, its name under it.
class HeartChart extends StatelessWidget {
  final ShareWorkout w;
  final InkColors i;
  final double height;
  final bool regions;

  const HeartChart({
    super.key,
    required this.w,
    required this.i,
    required this.height,
    required this.regions,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final times = w.bpmAtMs;
    final timed = regions && times.length == w.bpm.length && times.length > 1;
    final from = timed ? times.first : 0;
    final span = timed ? math.max(times.last - from, 1) : 1;
    final bands = [
      if (timed)
        for (final l in w.lifts)
          if (l.toMs > l.fromMs && l.toMs > from && l.fromMs < times.last)
            (
              ((l.fromMs - from) / span).clamp(0.0, 1.0),
              ((l.toMs - from) / span).clamp(0.0, 1.0),
              l.name,
            ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        return SizedBox(
          width: width,
          height: height + (bands.isEmpty ? 0 : 20),
          child: Stack(
            children: [
              for (final (n, (a, b, _)) in bands.indexed)
                Positioned(
                  left: a * width,
                  width: math.max((b - a) * width, 2),
                  top: 0,
                  height: height,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: i.fg.withValues(alpha: n.isEven ? 0.16 : 0.08),
                      borderRadius: t.brXs,
                    ),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: height,
                child: CustomPaint(
                  painter: HeartLine(
                    w.bpm,
                    i.heart,
                    times: timed ? times : null,
                  ),
                ),
              ),
              // Named where there's room for a name.
              for (final (a, b, name) in bands)
                if ((b - a) * width >= 40)
                  Positioned(
                    left: a * width,
                    width: math.max((b - a) * width, 2),
                    top: height + 3,
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      softWrap: false,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: t.size.caption,
                        color: i.quiet,
                        shadows: i.shadows,
                      ),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}

/// The heart rate as one line across its box.
class HeartLine extends CustomPainter {
  final List<int> bpm;
  final Color color;

  /// When each reading was taken: placed along by time, not by count.
  final List<int>? times;

  HeartLine(this.bpm, this.color, {this.times});

  /// Every reading, none skipped or smoothed: the line is as fine as the
  /// watch read it (and the card is drawn at three times its size).
  @override
  void paint(Canvas canvas, Size size) {
    final n = bpm.length;
    if (n < 2) return;
    final lo = bpm.reduce(math.min).toDouble();
    final hi = bpm.reduce(math.max).toDouble();
    final span = math.max(hi - lo, 10);
    final at = times;
    final t0 = at?.first ?? 0;
    final tSpan = at == null ? 1 : math.max(at.last - t0, 1);
    final path = Path();
    for (var k = 0; k < n; k++) {
      final x = at == null
          ? size.width * k / (n - 1)
          : size.width * (at[k] - t0) / tSpan;
      final y = size.height - (bpm[k] - lo) / span * size.height;
      k == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true
        // As bold as Strava's route line: it has to read over a photo.
        ..strokeWidth = 4.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(HeartLine old) => old.bpm != bpm || old.color != color;
}
