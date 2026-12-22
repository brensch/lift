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
///
/// With a [projection] (the Time page's workout under way) the bar is the
/// whole workout as it now looks: its track as long as the larger of the
/// time it will take and the time it was planned to take, the time so far
/// filled with the parts as their shares of it, what is left after them in
/// a light fill, and a tick through the bar where the plan ended. The
/// [legend] under it says those numbers.
class SplitBar extends StatelessWidget {
  /// Each part's name, seconds and colour.
  final List<(String, int, Color)> parts;

  /// A part's time as words.
  final String Function(int seconds) format;

  /// The whole, named, on the labels' line at the right; none if null.
  final (String, String)? total;

  /// Its words and figures a size up: on the Time page, read from further.
  final bool large;

  /// The time so far ([done], which the parts share), the time still to
  /// come ([ahead]) and the time it was planned to take ([planned], 0:
  /// none), in seconds; the bar is the parts alone if null.
  final ({int done, int ahead, int planned})? projection;

  /// The bar on top and the words under it: for right under a block of
  /// colour, which the words would part it from.
  final bool barFirst;

  /// The line under the bar; none if null.
  final String? legend;

  const SplitBar({
    super.key,
    required this.parts,
    required this.format,
    this.total,
    this.large = false,
    this.projection,
    this.legend,
    this.barFirst = false,
  });

  /// The track: the parts filling [done] seconds, then [ahead] in a light
  /// fill, then nothing to the larger of the two and [planned], whose end
  /// is a tick through the bar.
  Widget _track(
    BuildContext context,
    List<(String, int, Color)> shown,
    ({int done, int ahead, int planned}) p,
  ) {
    final t = context.tokens;
    final done = max(0, p.done);
    final ahead = max(0, p.ahead);
    final scale = max(1, max(done + ahead, p.planned));
    final shares = shown.fold(0, (a, b) => a + b.$2);
    final filled = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (done > 0)
          Expanded(
            flex: done,
            child: shares > 0
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final part in shown)
                        Expanded(
                          flex: max(1, part.$2),
                          child: ColoredBox(color: part.$3),
                        ),
                    ],
                  )
                // Started, nothing done yet: the time so far, uncoloured.
                : ColoredBox(color: t.outline),
          ),
        if (ahead > 0)
          Expanded(
            flex: ahead,
            child: ColoredBox(color: t.surfaceHigh),
          ),
        if (scale - done - ahead > 0)
          Expanded(flex: scale - done - ahead, child: const SizedBox()),
      ],
    );
    if (p.planned <= 0) return filled;
    return LayoutBuilder(
      builder: (context, box) {
        const tick = 3.0;
        final at = box.maxWidth * min(1.0, p.planned / scale);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: filled),
            Positioned(
              // Over the bar a little either side, inside the screen at
              // its right edge.
              left: (at - tick / 2).clamp(0.0, max(0.0, box.maxWidth - tick)),
              top: -6,
              bottom: -6,
              width: tick,
              child: ColoredBox(color: t.text),
            ),
          ],
        );
      },
    );
  }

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
    final projected = projection;
    final line = legend;
    final labels = Padding(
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
    );
    // True to the shares.
    final bar = SizedBox(
      height: 40,
      // Stretched: a colour with nothing in it is otherwise no height
      // at all.
      child: projected != null
          ? _track(context, shown, projected)
          : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final p in shown)
                  Expanded(
                    flex: max(1, p.$2),
                    child: ColoredBox(color: p.$3),
                  ),
              ],
            ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (barFirst) ...[
          bar,
          const SizedBox(height: 8),
          labels,
        ] else ...[
          const SizedBox(height: 14),
          labels,
          const SizedBox(height: 6),
          bar,
        ],
        if (line != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FlatSection.margin,
              12,
              FlatSection.margin,
              0,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                line,
                maxLines: 1,
                style: figure.copyWith(color: t.muted),
              ),
            ),
          ),
      ],
    );
  }
}
