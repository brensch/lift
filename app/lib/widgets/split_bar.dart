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

/// Lifting, resting and yapping as one thick bar from edge to edge of the
/// screen, each part as long as its share. Over it, from the left in the
/// same order, each part's name, percent and time in its colour, a
/// comfortable gap apart, on one line however narrow; the whole at the
/// right. The workout clock's, a
/// workout's summary and the menu's lifetime totals.
class SplitBar extends StatelessWidget {
  /// Each part's name, seconds and colour.
  final List<(String, int, Color)> parts;

  /// A part's time as words.
  final String Function(int seconds) format;

  /// The whole, named, on the labels' line at the right; none if null.
  final (String, String)? total;

  /// Its words and figures a size up: on the Time page, read from further.
  final bool large;

  const SplitBar({
    super.key,
    required this.parts,
    required this.format,
    this.total,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final shown = parts.where((p) => p.$2 > 0).toList();
    final percents = wholePercents([for (final p in shown) p.$2]);
    TextStyle name(Color c) => TextStyle(
      fontSize: large ? t.size.bodyLg : t.size.body,
      fontWeight: t.weight.bold,
      color: c,
    );
    final figure = t.mono(
      TextStyle(
        fontSize: large ? t.size.bodyLg : t.size.small,
        fontWeight: t.weight.bold,
      ),
    );
    final workout = total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: FlatSection.margin),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // One line always: too long for the width, it shrinks to fit
              // rather than wrapping under itself.
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomLeft,
                  child: Row(
                    spacing: 22,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < shown.length; i++)
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(shown[i].$1, style: name(shown[i].$3)),
                            Text(
                              '${percents[i]}% ${format(shown[i].$2)}',
                              style: figure.copyWith(color: shown[i].$3),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              if (workout != null)
                Padding(
                  padding: const EdgeInsets.only(left: 12),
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
        ),
        const SizedBox(height: 6),
        // The bar: true to the shares.
        SizedBox(
          height: 40,
          // Stretched: a colour with nothing in it is otherwise no height
          // at all.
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
  }
}
