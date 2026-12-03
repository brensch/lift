/// A split of time into parts as one thick bar, with each part's name,
/// share and time over it.
library;

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme/theme_spec.dart';
import 'common/flat.dart';

/// Whole percents of [seconds] that add up to 100: each rounded down, the
/// points left over going to the biggest remainders.
List<int> wholePercents(List<int> seconds) {
  final total = seconds.fold(0, (a, b) => a + b);
  if (total <= 0) return [for (final _ in seconds) 0];
  final exact = [for (final s in seconds) s * 100 / total];
  final out = [for (final e in exact) e.floor()];
  final order = List.generate(seconds.length, (i) => i)
    ..sort((a, b) => (exact[b] - out[b]).compareTo(exact[a] - out[a]));
  var left = 100 - out.fold(0, (a, b) => a + b);
  for (final i in order) {
    if (left == 0) break;
    out[i]++;
    left--;
  }
  return out;
}

/// Widths for labels over a bar's parts: each part's share of [total], but
/// never narrower than its label needs ([least]), the room that takes
/// coming from the parts with room to spare.
List<double> labelWidths(
  List<double> shares,
  List<double> least,
  double total,
) {
  final sum = shares.fold(0.0, (a, b) => a + b);
  final want = [for (final s in shares) sum <= 0 ? 0.0 : total * s / sum];
  final need = least.fold(0.0, (a, b) => a + b);
  // Not even the labels fit: each its share of the room by its need.
  if (need >= total) return [for (final l in least) total * l / need];
  final widths = [for (var i = 0; i < want.length; i++) max(want[i], least[i])];
  var over = widths.fold(0.0, (a, b) => a + b) - total;
  // Take the excess from the parts above their least, in proportion to
  // what they have spare, until it fits.
  while (over > 0.01) {
    final spare = [
      for (var i = 0; i < widths.length; i++) max(0.0, widths[i] - least[i]),
    ];
    final spareSum = spare.fold(0.0, (a, b) => a + b);
    if (spareSum <= 0) break;
    final take = min(over, spareSum);
    for (var i = 0; i < widths.length; i++) {
      widths[i] -= take * spare[i] / spareSum;
    }
    over -= take;
  }
  return widths;
}

/// Lifting, resting and yapping as one thick bar from edge to edge of the
/// screen, each part as long as its share, and over each its name, percent
/// and time in its colour. A small part's
/// words take the room they need from the others rather than overlap.
/// The workout clock's, and the menu's lifetime totals.
class SplitBar extends StatelessWidget {
  /// Each part's name, seconds and colour.
  final List<(String, int, Color)> parts;

  /// A part's time as words.
  final String Function(int seconds) format;

  /// The whole, named, on the labels' line at the right; none if null.
  final (String, String)? total;

  const SplitBar({
    super.key,
    required this.parts,
    required this.format,
    this.total,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final shown = parts.where((p) => p.$2 > 0).toList();
    final percents = wholePercents([for (final p in shown) p.$2]);
    TextStyle name(Color c) =>
        TextStyle(fontSize: t.size.body, fontWeight: t.weight.bold, color: c);
    final figure = t.mono(
      TextStyle(fontSize: t.size.small, fontWeight: t.weight.bold),
    );
    final scaler = MediaQuery.textScalerOf(context);
    double widthOf(String text, TextStyle style) => (TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout()).width;
    // Each label starts a little into its part; the first at the page's
    // margin, and the bar runs to the screen's edges.
    const gap = 8.0;
    double lead(int i) => i == 0 ? FlatSection.margin : gap;
    final lines = [
      for (var i = 0; i < shown.length; i++)
        (shown[i].$1, '${percents[i]}% ${format(shown[i].$2)}'),
    ];
    final workout = total;
    // The whole takes the right of the line; the parts' words share
    // what's left.
    final workoutWidth = workout == null
        ? FlatSection.margin
        : max(widthOf(workout.$1, name(t.text)), widthOf(workout.$2, figure)) +
              gap +
              FlatSection.margin;
    return LayoutBuilder(
      builder: (context, constraints) {
        final widths = labelWidths(
          [for (final p in shown) p.$2.toDouble()],
          [
            for (var i = 0; i < shown.length; i++)
              max(
                    widthOf(lines[i].$1, name(shown[i].$3)),
                    widthOf(lines[i].$2, figure),
                  ) +
                  lead(i) +
                  gap,
          ],
          max(0, constraints.maxWidth - workoutWidth),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < shown.length; i++)
                  Container(
                    width: widths[i],
                    padding: EdgeInsets.only(left: lead(i)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          lines[i].$1,
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: name(shown[i].$3),
                        ),
                        Text(
                          lines[i].$2,
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: figure.copyWith(color: shown[i].$3),
                        ),
                      ],
                    ),
                  ),
                const Spacer(),
                if (workout != null)
                  Padding(
                    padding: const EdgeInsets.only(right: FlatSection.margin),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(workout.$1, maxLines: 1, style: name(t.text)),
                        Text(
                          workout.$2,
                          maxLines: 1,
                          style: figure.copyWith(color: t.text),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            // The bar: true to the shares, whatever room the words took.
            SizedBox(
              height: 40,
              // Stretched: a colour with nothing in it is otherwise no
              // height at all.
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final p in shown)
                    Expanded(
                      flex: max(1, p.$2),
                      child: ColoredBox(color: p.$3),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
