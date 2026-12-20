/// The stickers of what was lifted: the best set, the bar it was on, every
/// set, and the muscles they trained.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../theme/theme_spec.dart';
import '../widgets/lift_lines.dart';
import '../widgets/plate_visualization.dart';
import 'share_workout.dart';
import 'sticker_ink.dart';
import 'sticker_words.dart';
import 'heart_stickers.dart';

/// A figure as big as its box lets it be.
Widget _big(ThemeSpec t, String text, InkColors i, {required double box}) =>
    SizedBox(
      height: box,
      child: FittedBox(
        fit: BoxFit.contain,
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          style: t.mono(
            TextStyle(
              fontSize: t.size.giant,
              fontWeight: t.weight.medium,
              color: i.fg,
              height: 1,
              shadows: i.shadows,
            ),
          ),
        ),
      ),
    );

/// The best set sticker.
Widget bestSetSticker(ThemeSpec t, InkColors i, ShareWorkout w, bool weights) {
  final h = w.highlight;
  final String kicker, figure, unit;
  if (h == null) {
    kicker = weights ? copy.share.volume : copy.share.sets;
    figure = weights ? volumeFigure(w) : '${w.sets}';
    unit = weights ? unitSuffix(w.unit) : copy.share.setsUnit;
  } else if (!weights) {
    kicker = h.lift.name;
    figure = '${h.lift.reps}';
    unit = copy.share.repsUnit;
  } else {
    kicker =
        '${h.record ? copy.share.record : copy.share.topSet} · ${h.lift.name}';
    figure = weightFigure(h.lift.topWeightLb, w.unit);
    unit = '${unitSuffix(w.unit)} × ${h.lift.topReps}';
  }
  return SizedBox(
    width: 280,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          kicker,
          maxLines: 2,
          style: TextStyle(
            fontSize: t.size.title,
            fontWeight: t.weight.bold,
            color: h?.record ?? false ? i.accent : i.fg,
            height: 1.15,
            shadows: i.shadows,
          ),
        ),
        const SizedBox(height: 6),
        _big(t, figure, i, box: 130),
        Text.rich(
          t.figuresIn(
            unit,
            TextStyle(
              fontSize: t.size.headline,
              color: i.fg,
              shadows: i.shadows,
            ),
          ),
        ),
      ],
    ),
  );
}

/// The bar as loaded for the lift's top set, drawn as the plate
/// calculator draws it, and the lift and that set under it: its weight
/// and reps.
Widget barbellSticker(
  ThemeSpec t,
  InkColors i,
  ShareWorkout w,
  bool weights,
  bool coloured,
) {
  final h = w.highlight;
  if (h == null) return const SizedBox.shrink();
  return SizedBox(
    width: 300,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // The calculator's bar, one end: loaded as the top set was.
        HalfBarbell(
          weightLb: h.lift.topWeightLb,
          height: 160,
          solid: coloured ? null : i.fg,
        ),
        const SizedBox(height: 14),
        Text(
          h.lift.name,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: TextStyle(
            fontSize: t.size.title,
            fontWeight: t.weight.bold,
            color: i.fg,
            shadows: i.shadows,
          ),
        ),
        Text.rich(
          t.figuresIn(
            weights
                ? '${weightFigure(h.lift.topWeightLb, w.unit)} ${unitSuffix(w.unit)} × ${h.lift.topReps}'
                : '${h.lift.topReps} ${copy.share.repsUnit}',
            TextStyle(
              fontSize: t.size.headline,
              color: i.fg,
              shadows: i.shadows,
            ),
          ),
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}

/// The whole workout as the summary has it: each lift in a line, its name
/// at the left, its sets as circles (warmups small) and its weight at the
/// right; no rules between. The heart rate under it all.
Widget setsSticker(
  ThemeSpec t,
  InkColors i,
  ShareWorkout w,
  bool weights,
  bool regions,
  bool warmups,
) {
  final lifts = [
    for (final l in w.lifts)
      if (l.done.isNotEmpty) warmups ? l : l.withoutWarmups(),
  ];
  return SizedBox(
    width: 312,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Laid out as wide as the summary has them and shrunk whole, so the
        // lines break as they do there, not in the card's narrower width.
        FittedBox(
          child: SizedBox(
            width: 380,
            child: LiftLines(
              lifts: lifts,
              unit: w.unit,
              look: LiftLinesLook(
                ink: i.fg,
                // On a filled circle, the colour behind the sticker's letters.
                onInk: i.fg == t.onPrimary ? t.text : t.background,
                quiet: i.quiet,
                shadows: i.shadows,
                ruled: false,
                pad: 0,
                vertical: 8,
                weights: weights,
                // The card's width to fill: fewer circles (warmups off) are
                // bigger ones.
                most: 1.15,
              ),
            ),
          ),
        ),
        // The heart through it all, under the lifts.
        if (w.bpm.length > 1) ...[
          const SizedBox(height: 12),
          HeartChart(w: w, i: i, height: 40, regions: regions),
        ],
      ],
    ),
  );
}

/// The muscles sticker.
Widget musclesSticker(ThemeSpec t, InkColors i, ShareWorkout w) {
  final shown = w.muscles.take(6).toList();
  final most = shown.isEmpty ? 1.0 : shown.first.$2;
  String sets(double s) => s % 1 == 0 ? '${s.toInt()}' : s.toStringAsFixed(1);
  return SizedBox(
    width: 260,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          copy.share.musclesWorked,
          style: TextStyle(
            fontSize: t.size.title,
            fontWeight: t.weight.heavy,
            color: i.fg,
            shadows: i.shadows,
          ),
        ),
        const SizedBox(height: 10),
        for (final (name, s) in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: t.size.bodyLg,
                          fontWeight: t.weight.bold,
                          color: i.fg,
                          shadows: i.shadows,
                        ),
                      ),
                    ),
                    Text.rich(
                      t.figuresIn(
                        '${sets(s)} ${copy.share.setsUnit}',
                        TextStyle(
                          fontSize: t.size.small,
                          color: i.quiet,
                          shadows: i.shadows,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: t.brXs,
                  child: SizedBox(
                    height: 7,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(color: i.quiet.withValues(alpha: 0.3)),
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: (s / most).clamp(0.04, 1.0),
                          child: ColoredBox(color: i.accent),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
