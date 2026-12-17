/// The stickers of where the time went: lifting, resting, yapping.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../logic/session_state.dart';
import '../theme/theme_spec.dart';
import 'share_workout.dart';
import 'sticker_ink.dart';
import 'sticker_words.dart';

/// The workout's time three ways, as the app splits it, each in the
/// colour the live workout shows it in.
List<(String, int, Color)> splitParts(ThemeSpec t, ShareWorkout w) => [
  (copy.workout.lifting, w.liftingMs, t.lifting),
  (copy.workout.resting, w.restingMs, t.resting),
  (copy.workout.yapping, w.yappingMs, t.yapping),
];

/// [ms] as a whole percent of the split's total.
int sharePercent(int ms, ShareWorkout w) {
  final all = w.liftingMs + w.restingMs + w.yappingMs;
  return all == 0 ? 0 : (ms * 100 / all).round();
}

/// [ms] as the app writes a stretch of time: "6m", "1h 2m".
String spanText(int ms) => formatDurationSummary(ms ~/ 1000);

/// The split as one thick bar, then each part under it: its name, its
/// share and its time, in its colour.
Widget splitSticker(ThemeSpec t, InkColors i, ShareWorkout w) {
  final parts = splitParts(t, w);
  return SizedBox(
    width: 300,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: t.brXs,
          child: SizedBox(
            height: 26,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (_, ms, colour) in parts)
                  if (ms > 0)
                    Expanded(
                      flex: math.max(1, ms ~/ 1000),
                      child: ColoredBox(color: colour),
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final (label, ms, colour) in parts)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: t.size.body,
                      fontWeight: t.weight.bold,
                      color: colour,
                      shadows: i.shadows,
                    ),
                  ),
                  Text.rich(
                    t.figuresIn(
                      '${sharePercent(ms, w)}%',
                      TextStyle(
                        fontSize: t.size.headline,
                        fontWeight: t.weight.bold,
                        color: i.fg,
                        shadows: i.shadows,
                      ),
                    ),
                  ),
                  Text(
                    spanText(ms),
                    style: TextStyle(
                      fontSize: t.size.small,
                      color: i.quiet,
                      shadows: i.shadows,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    ),
  );
}

/// The split as a ring, the workout's length in the middle, the parts'
/// names around under it.
Widget ringSticker(ThemeSpec t, InkColors i, ShareWorkout w) {
  final parts = splitParts(t, w);
  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox.square(
        dimension: 200,
        child: CustomPaint(
          painter: _Ring([for (final (_, ms, c) in parts) (ms, c)]),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text.rich(
                  t.figuresIn(
                    timeFigure(w),
                    TextStyle(
                      fontSize: t.size.headline,
                      fontWeight: t.weight.bold,
                      color: i.fg,
                      shadows: i.shadows,
                    ),
                  ),
                ),
                SizedBox(
                  width: 120,
                  child: Text(
                    w.name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: t.size.small,
                      color: i.quiet,
                      shadows: i.shadows,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 14),
      SizedBox(
        width: 260,
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            for (final (label, ms, colour) in parts)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: colour,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '$label ${sharePercent(ms, w)}%',
                    style: TextStyle(
                      fontSize: t.size.small,
                      fontWeight: t.weight.bold,
                      color: i.fg,
                      shadows: i.shadows,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    ],
  );
}

/// Arcs round a circle, each as long as its share, a gap between them.
class _Ring extends CustomPainter {
  final List<(int, Color)> parts;
  _Ring(this.parts);

  @override
  void paint(Canvas canvas, Size size) {
    final all = parts.fold<int>(0, (a, p) => a + p.$1);
    if (all == 0) return;
    const stroke = 18.0;
    const gap = 0.06;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    var at = -math.pi / 2;
    final shown = parts.where((p) => p.$1 > 0).length;
    for (final (ms, colour) in parts) {
      if (ms == 0) continue;
      final sweep = ms / all * 2 * math.pi;
      canvas.drawArc(
        rect,
        at + (shown > 1 ? gap / 2 : 0),
        math.max(0.01, sweep - (shown > 1 ? gap : 0)),
        false,
        Paint()
          ..color = colour
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.butt,
      );
      at += sweep;
    }
  }

  @override
  bool shouldRepaint(_Ring old) => old.parts != parts;
}

/// How much of it was yapping, said big: the point of all this.
Widget yapSticker(ThemeSpec t, InkColors i, ShareWorkout w) => SizedBox(
  width: 280,
  child: Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text.rich(
        t.figuresIn(
          '${sharePercent(w.yappingMs, w)}%',
          TextStyle(
            fontSize: t.size.giant,
            fontWeight: t.weight.heavy,
            height: 1,
            color: t.yapping,
            shadows: i.shadows,
          ),
        ),
      ),
      const SizedBox(height: 6),
      Text(
        copy.share.yapLine.replaceAll('{name}', w.name),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: t.size.subtitle,
          fontWeight: t.weight.bold,
          color: i.fg,
          shadows: i.shadows,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        copy.share.yapSub
            .replaceAll('{lifting}', spanText(w.liftingMs))
            .replaceAll('{yapping}', spanText(w.yappingMs)),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: t.size.small,
          color: i.quiet,
          shadows: i.shadows,
        ),
      ),
    ],
  ),
);
