/// The stickers of the workout as a whole in its figures: in a row, as
/// numbers, pills, round the story's edge and as a stamp.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../logic/utils.dart';
import '../theme/theme_spec.dart';
import 'share_workout.dart';
import 'sticker_ink.dart';
import 'sticker_words.dart';
import 'sticker_wordmark.dart';
import 'heart_stickers.dart';
import 'split_stickers.dart';

/// A label over its figure.
Widget _stat(
  ThemeSpec t,
  InkColors i,
  String label,
  String value, [
  String unit = '',
]) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  mainAxisSize: MainAxisSize.min,
  children: [
    Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: t.size.small,
        color: i.quiet,
        shadows: i.shadows,
      ),
    ),
    Text.rich(
      TextSpan(
        text: value,
        style: t.mono(
          TextStyle(
            fontSize: t.size.titleLg,
            fontWeight: t.weight.medium,
            color: i.fg,
            shadows: i.shadows,
          ),
        ),
        children: [
          if (unit.isNotEmpty)
            TextSpan(
              text: ' $unit',
              style: t.mono(
                TextStyle(
                  fontSize: t.size.body,
                  color: i.quiet,
                  shadows: i.shadows,
                ),
              ),
            ),
        ],
      ),
    ),
  ],
);

/// The stats sticker: three figures in a row.
Widget statsSticker(ThemeSpec t, InkColors i, ShareWorkout w, bool weights) {
  final avg = w.avgBpm;
  final stats = [
    if (weights)
      (copy.share.volume, volumeFigure(w), unitSuffix(w.unit))
    else
      (copy.share.sets, '${w.sets}', ''),
    (copy.share.time, timeFigure(w), ''),
    if (avg != null)
      (copy.share.avgBpm, '$avg', '')
    else
      (copy.share.reps, '${w.reps}', ''),
  ];
  // All at one size, shrunk together if they must be: one long figure
  // never comes out smaller than the others beside it.
  return SizedBox(
    width: 304,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (n, (label, value, unit)) in stats.indexed) ...[
            if (n > 0) const SizedBox(width: 22),
            _stat(t, i, label, value, unit),
          ],
        ],
      ),
    ),
  );
}

/// The numbers sticker.
Widget numbersSticker(ThemeSpec t, InkColors i, ShareWorkout w, bool weights) {
  Widget row(String label, String figure, String unit) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: t.size.body,
            color: i.quiet,
            shadows: i.shadows,
          ),
        ),
        // Figure and unit as one line, so they share a baseline however
        // far a long figure is shrunk to fit.
        SizedBox(
          height: 46,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.bottomLeft,
            child: Text.rich(
              TextSpan(
                text: figure,
                style: t.mono(
                  TextStyle(
                    fontSize: t.size.display,
                    fontWeight: t.weight.medium,
                    color: i.fg,
                    height: 1,
                    shadows: i.shadows,
                  ),
                ),
                children: [
                  if (unit.isNotEmpty)
                    TextSpan(
                      text: ' $unit',
                      style: t.mono(
                        TextStyle(
                          fontSize: t.size.title,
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
      ],
    ),
  );
  // With heart rate, its line runs behind the numbers, through the middle,
  // as Strava runs a route under its stats.
  return SizedBox(
    width: 230,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        if (w.bpm.length > 1)
          Positioned(
            left: -24,
            right: -40,
            top: 128,
            height: 64,
            child: CustomPaint(
              painter: HeartLine(
                w.bpm,
                i.heart,
                times: w.bpmAtMs.length == w.bpm.length ? w.bpmAtMs : null,
              ),
            ),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            row(
              copy.share.time,
              '${w.durationMs ~/ 60000}',
              copy.share.minutes,
            ),
            if (weights)
              row(copy.share.volume, volumeFigure(w), unitSuffix(w.unit))
            else
              row(copy.share.reps, '${w.reps}', ''),
            row(copy.share.sets, '${w.sets}', ''),
            if (w.kcal > 0) row(copy.share.kcal, '${w.kcal.round()}', ''),
          ],
        ),
      ],
    ),
  );
}

/// The workout as a cluster of outlined pills: the mark, the day, its
/// name, its lifts, its volume and heart rate; lined up left, centre or
/// right.
Widget pillsSticker(
  ThemeSpec t,
  InkColors i,
  ShareWorkout w,
  bool weights,
  WrapAlignment align,
) {
  final day = dayDate(w.startedAt).toUpperCase();
  final items = <(String, bool)>[
    ('SCHLIFT', true),
    (day, false),
    (w.name.toUpperCase(), false),
    // The lifts done, by name.
    for (final l in w.lifts)
      if (l.done.isNotEmpty) (l.name.toUpperCase(), false),
    if (weights)
      ('${volumeFigure(w)} ${unitSuffix(w.unit).toUpperCase()}', false),
    if (w.avgBpm != null) ('${w.avgBpm} ${copy.share.bpmUnit}', false),
  ];
  return SizedBox(
    width: 300,
    child: Wrap(
      alignment: align,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (text, strong) in items)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: strong ? i.fg : null,
              border: Border.all(color: i.fg, width: 1.5),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              text,
              style: t.mono(
                TextStyle(
                  fontSize: t.size.small,
                  fontWeight: t.weight.bold,
                  letterSpacing: 0.6,
                  color: strong
                      ? (i.fg == t.onPrimary ? t.text : t.background)
                      : i.fg,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The numbers up the right-hand edge of the story, turned on their side,
/// with the mark at the top: small, out of the photo's way.
Widget edgeSticker(
  ThemeSpec t,
  InkColors i,
  ShareWorkout w,
  bool weights,
  bool heart,
) {
  final line = heart && w.bpm.length > 1;
  final stats = [
    (copy.share.time, timeFigure(w)),
    (copy.share.sets, '${w.sets}'),
    if (weights)
      (copy.share.volume, '${volumeFigure(w)} ${unitSuffix(w.unit)}'),
    if (w.avgBpm != null) (copy.share.avgBpm, '${w.avgBpm}'),
    if (w.hasSplit) (copy.workout.yapping, '${sharePercent(w.yappingMs, w)}%'),
  ];
  // Both edges of the story, as Strava's: the heart rate along the top,
  // the mark upright under it at the left, the numbers on their side down
  // the right, out of the photo's way.
  return SizedBox(
    width: 312,
    height: 560,
    child: Stack(
      children: [
        if (line)
          Positioned(
            left: 0,
            top: 0,
            // Up to the numbers' edge, not under them.
            right: 52,
            child: HeartChart(w: w, i: i, height: 40, regions: false),
          ),
        Positioned(
          left: 0,
          top: line ? 50 : 0,
          child: wobblyWordmark(
            t.wordmark(
              TextStyle(
                fontSize: t.size.title,
                color: i.fg,
                shadows: i.shadows,
              ),
            ),
            card: 2,
          ),
        ),
        Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (label, value) in stats)
                RotatedBox(
                  quarterTurns: 3,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: t.size.caption,
                          color: i.quiet,
                          shadows: i.shadows,
                        ),
                      ),
                      Text.rich(
                        t.figuresIn(
                          value,
                          TextStyle(
                            fontSize: t.size.body,
                            fontWeight: t.weight.bold,
                            color: i.fg,
                            shadows: i.shadows,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A round stamp, as a gym's on a card: the mark, the workout and its day
/// round the rim, its volume (or reps) in the middle.
Widget stampSticker(ThemeSpec t, InkColors i, ShareWorkout w, bool weights) {
  final rim =
      'SCHLIFT · ${w.name.toUpperCase()} · ${dayDate(w.startedAt).toUpperCase()} · ';
  final style = t.mono(
    TextStyle(
      fontSize: t.size.caption,
      fontWeight: t.weight.bold,
      letterSpacing: 1.2,
      color: i.fg,
    ),
  );
  return SizedBox.square(
    dimension: 220,
    child: CustomPaint(
      painter: _Rim(rim, style, i.fg),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text.rich(
              t.figuresIn(
                weights ? volumeFigure(w) : '${w.reps}',
                TextStyle(
                  fontSize: t.size.headline,
                  fontWeight: t.weight.heavy,
                  color: i.fg,
                  shadows: i.shadows,
                ),
              ),
            ),
            Text(
              (weights ? unitSuffix(w.unit) : copy.share.repsUnit)
                  .toUpperCase(),
              style: style,
            ),
            const SizedBox(height: 4),
            Text(timeFigure(w).toUpperCase(), style: style),
          ],
        ),
      ),
    ),
  );
}

/// Two rings and [text] set round between them, letter by letter.
class _Rim extends CustomPainter {
  final String text;
  final TextStyle style;
  final Color colour;
  _Rim(this.text, this.style, this.colour);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final line = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(c, r - 1, line);
    canvas.drawCircle(c, r - 30, line..strokeWidth = 1.2);
    // The letters spread evenly round the rim, however long the text.
    final letters = text.characters.toList();
    final step = 2 * math.pi / letters.length;
    for (var k = 0; k < letters.length; k++) {
      final p = TextPainter(
        text: TextSpan(text: letters[k], style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      final a = -math.pi / 2 + k * step;
      canvas
        ..save()
        ..translate(
          c.dx + (r - 15) * math.cos(a),
          c.dy + (r - 15) * math.sin(a),
        )
        ..rotate(a + math.pi / 2);
      p.paint(canvas, Offset(-p.width / 2, -p.height / 2));
      canvas.restore();
      p.dispose();
    }
  }

  @override
  bool shouldRepaint(_Rim old) => old.text != text || old.colour != colour;
}
