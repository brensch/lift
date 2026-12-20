/// The receipt sticker: the workout rung up, on its own paper.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../logic/weight_units.dart';
import '../theme/theme_spec.dart';
import 'share_workout.dart';
import 'sticker_words.dart';
import 'sticker_wordmark.dart';
import 'split_stickers.dart';

/// The receipt sticker.
class ReceiptSticker extends StatelessWidget {
  final ShareWorkout w;
  final bool weights;
  const ReceiptSticker(this.w, this.weights, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final ink = t.text;
    final style = TextStyle(fontSize: t.size.body, color: ink, height: 1.35);
    final quiet = style.copyWith(color: t.muted, fontSize: t.size.small);
    const shown = 6;
    Widget line(String left, String right, {bool strong = false}) {
      final s = strong
          ? style.copyWith(fontWeight: t.weight.bold, fontSize: t.size.subtitle)
          : style;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              left,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: s,
            ),
          ),
          const SizedBox(width: 12),
          Text(right, style: t.mono(s)),
        ],
      );
    }

    final avg = w.avgBpm;
    final h = w.highlight;
    return Container(
      width: 280,
      decoration: BoxDecoration(
        boxShadow: [BoxShadow(color: t.scrim, blurRadius: 18)],
      ),
      child: ClipPath(
        clipper: _TornEdge(),
        child: ColoredBox(
          color: t.panel,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                wobblyWordmark(
                  t.wordmark(TextStyle(fontSize: t.size.titleLg, color: ink)),
                  card: 3,
                ),
                const SizedBox(height: 4),
                Text(
                  shareTitle(w),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style.copyWith(fontWeight: t.weight.bold),
                ),
                Text.rich(
                  t.figuresIn(shareSubtitle(w), quiet),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                ),
                Dashes(ink),
                for (final l in w.lifts.take(shown)) ...[
                  line(
                    l.name,
                    weights
                        ? grouped(
                            displayWeightFromPounds(l.volumeLb, w.unit).round(),
                          )
                        : '${l.reps}',
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text.rich(
                      t.figuresIn(
                        weights && l.topWeightLb > 0
                            ? '${l.sets} × ${l.topReps} @ ${weightFigure(l.topWeightLb, w.unit)}'
                            : '${l.sets} × ${l.topReps}',
                        quiet,
                      ),
                    ),
                  ),
                ],
                if (w.lifts.length > shown)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text.rich(
                      t.figuresIn('+ ${w.lifts.length - shown}', quiet),
                    ),
                  ),
                Dashes(ink),
                if (weights)
                  line(
                    '${copy.share.total} ${unitSuffix(w.unit)}',
                    volumeFigure(w),
                    strong: true,
                  )
                else
                  line(copy.share.reps, '${w.reps}', strong: true),
                line(copy.share.sets, '${w.sets}'),
                line(copy.share.time, timeFigure(w)),
                if (w.hasSplit)
                  for (final (label, ms, _) in splitParts(t, w))
                    line(
                      '  $label',
                      '${sharePercent(ms, w)}% · ${spanText(ms)}',
                    ),
                if (avg != null) line(copy.share.avgHr, '$avg'),
                if (h != null && h.record)
                  line(
                    '${copy.share.record} · ${h.lift.name}',
                    weights
                        ? '${weightFigure(h.lift.topWeightLb, w.unit)}×${h.lift.topReps}'
                        : '${h.lift.topReps} ${copy.share.repsUnit}',
                  ),
                Dashes(ink),
                SizedBox(
                  height: 36,
                  width: double.infinity,
                  child: CustomPaint(painter: Barcode(w.id, ink)),
                ),
                // The last word, under the barcode.
                const SizedBox(height: 10),
                Text(copy.share.thanks, style: quiet),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A dashed line across, [gap] above and below it.
class Dashes extends StatelessWidget {
  final Color color;
  final double gap;
  const Dashes(this.color, {super.key, this.gap = 10});

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: gap),
    child: SizedBox(
      height: 1.5,
      width: double.infinity,
      child: CustomPaint(painter: _DashPainter(color)),
    ),
  );
}

class _DashPainter extends CustomPainter {
  final Color color;
  _DashPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height;
    for (var x = 0.0; x < size.width; x += 7) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset(math.min(x + 4, size.width), size.height / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// Bars from the workout's id: each workout its own, the same every time.
class Barcode extends CustomPainter {
  final String seed;
  final Color color;
  Barcode(this.seed, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    var s = seed.codeUnits.fold(7, (a, c) => (a * 31 + c) & 0x7fffffff) | 1;
    int next() => s = (s * 16807) % 2147483647;
    final paint = Paint()..color = color;
    var x = 0.0;
    while (x < size.width) {
      final w = 1.0 + next() % 3;
      if (next() % 3 != 0) {
        canvas.drawRect(Rect.fromLTWH(x, 0, w, size.height), paint);
      }
      x += w + 1 + next() % 2;
    }
  }

  @override
  bool shouldRepaint(Barcode old) => old.seed != seed || old.color != color;
}

/// Paper torn off the till: a zigzag along the bottom.
class _TornEdge extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    const tooth = 8.0;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - tooth);
    var x = size.width;
    var down = true;
    while (x > 0) {
      x = math.max(0, x - tooth);
      path.lineTo(x, down ? size.height : size.height - tooth);
      down = !down;
    }
    return path..close();
  }

  @override
  bool shouldReclip(_TornEdge old) => false;
}
