/// A table of rows that sorts by any column, as Lifts and Body draw it: a
/// name and its trend as a thin line on the left, then numbers in columns
/// of fixed widths, every cell in one style so the columns line up. The
/// headings stay pinned over the rows; a tap sorts by one.
library;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../logic/clock.dart';

const _rowHeight = 40.0;
const _headerHeight = 32.0;

/// The trend's width, with a gap before it so a long name's ellipsis
/// doesn't touch it.
const _sparkWidth = 36.0;
const _sparkGap = 8.0;

/// One column: what its heading says and how wide it is. The name's
/// column has no width: it takes what the others leave.
class SortColumn {
  /// What it is called in keys and sorts: `now`, `last`.
  final String id;
  final String label;
  final double? width;
  const SortColumn(this.id, this.label, {this.width});

  bool get isName => width == null;
}

/// A reading on a trend: when, and what.
typedef TrendPoint = ({DateTime at, double value});

/// How long ago [d] was, in at most three characters: 16h, 23d, 6w, 8m,
/// 4y.
String agoText(DateTime d) {
  final a = copy.ago;
  final since = Clock.now().difference(d);
  final days = since.inDays;
  String n(String s, int v) => s.replaceAll('{n}', '$v');
  if (days < 1) return n(a.hours, since.inHours.clamp(0, 23));
  if (days < 30) return n(a.days, days);
  if (days < 91) return n(a.weeks, days ~/ 7);
  if (days < 365) return n(a.months, days ~/ 30);
  return n(a.years, (days ~/ 365).clamp(1, 99));
}

/// The cells' style: the body font, digits all one width, in ink.
TextStyle _cellStyle(ThemeSpec t) => TextStyle(
  fontSize: t.size.body,
  fontWeight: t.weight.regular,
  color: t.text,
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// The headings, pinned over the rows as they scroll: a tap sorts by one,
/// the sorted one in ink with a caret for its direction. Each is keyed
/// `[keyPrefix]-sort-[id]`.
class SortTableHeader extends SliverPersistentHeaderDelegate {
  final List<SortColumn> columns;
  final String? sortBy;
  final bool descending;
  final ValueChanged<String> onSort;
  final Color background;
  final String keyPrefix;
  SortTableHeader({
    required this.columns,
    required this.sortBy,
    required this.descending,
    required this.onSort,
    required this.background,
    required this.keyPrefix,
  });

  @override
  double get minExtent => _headerHeight;
  @override
  double get maxExtent => _headerHeight;

  @override
  bool shouldRebuild(SortTableHeader old) =>
      old.columns.length != columns.length ||
      old.sortBy != sortBy ||
      old.descending != descending ||
      old.background != background;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final t = context.tokens;
    Widget head(SortColumn c) {
      final on = c.id == sortBy;
      // Shrinks to its column before it overflows it.
      final label = Flexible(
        child: Text(
          c.label,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.fade,
          style: TextStyle(
            fontSize: t.size.caption,
            fontWeight: t.weight.heavy,
            color: on ? t.text : t.muted,
          ),
        ),
      );
      final caret = Icon(
        descending ? AppIcons.expandDown : AppIcons.expandUp,
        size: 12,
        color: on ? t.text : Colors.transparent,
      );
      return GestureDetector(
        key: ValueKey('$keyPrefix-sort-${c.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onSort(c.id),
        child: SizedBox(
          height: _headerHeight,
          child: Row(
            mainAxisAlignment: c.isName
                ? MainAxisAlignment.start
                : MainAxisAlignment.end,
            children: c.isName ? [label, caret] : [caret, label],
          ),
        ),
      );
    }

    // The hairline under the headings runs edge to edge, like the rows'.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: background,
        border: RowLines(t.hairline),
      ),
      child: Row(
        children: [
          for (final c in columns)
            if (c.isName) ...[
              Expanded(child: head(c)),
              const SizedBox(width: _sparkGap + _sparkWidth),
            ] else
              SizedBox(width: c.width, child: head(c)),
        ],
      ),
    );
  }
}

/// One row: [name] (with [unit] after it, quieter), its [trend], then
/// [cells] in the number columns' order. A tap opens it.
class SortTableRow extends StatelessWidget {
  final List<SortColumn> columns;
  final String name;
  final String unit;
  final List<TrendPoint> trend;
  final List<String> cells;
  final VoidCallback onTap;
  const SortTableRow({
    super.key,
    required this.columns,
    required this.name,
    this.unit = '',
    required this.trend,
    required this.cells,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final style = _cellStyle(t);
    var i = 0;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: _rowHeight,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(border: RowLines(t.hairline)),
          child: Row(
            children: [
              for (final c in columns)
                if (c.isName) ...[
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: name,
                        children: [
                          if (unit.isNotEmpty)
                            TextSpan(
                              text: ' $unit',
                              style: TextStyle(color: t.muted),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                  const SizedBox(width: _sparkGap),
                  SizedBox(
                    width: _sparkWidth,
                    height: 20,
                    child: TrendLine([
                      for (final p in trend)
                        (p.at.millisecondsSinceEpoch.toDouble(), p.value),
                    ]),
                  ),
                ] else
                  SizedBox(
                    width: c.width,
                    child: Text(
                      cells[i++],
                      maxLines: 1,
                      softWrap: false,
                      textAlign: TextAlign.end,
                      style: style,
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A trend as one thin line, the latest a dot: its shape, not its numbers
/// (the columns have those). Each point is how far along it is, and what.
class TrendLine extends StatelessWidget {
  final List<(double, double)> points;

  /// The least its height stands for: a smaller change is drawn smaller.
  final double least;
  const TrendLine(this.points, {super.key, this.least = 0});

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Trend(points: points, least: least, color: context.tokens.muted),
  );
}

class _Trend extends CustomPainter {
  final List<(double, double)> points;
  final double least;
  final Color color;
  _Trend({required this.points, required this.least, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final (from, to) = (points.first.$1, points.last.$1);
    var lo = points.first.$2, hi = lo;
    for (final (_, value) in points) {
      if (value < lo) lo = value;
      if (value > hi) hi = value;
    }
    final spare = (least - (hi - lo)) / 2;
    if (spare > 0) {
      lo -= spare;
      hi += spare;
    }
    const inset = 3.0;
    final w = size.width - 2 * inset, h = size.height - 2 * inset;
    Offset at((double, double) p) => Offset(
      inset + (to == from ? w : w * (p.$1 - from) / (to - from)),
      inset + (hi == lo ? h / 2 : h * (1 - (p.$2 - lo) / (hi - lo))),
    );
    final line = Path()..moveTo(at(points.first).dx, at(points.first).dy);
    for (final p in points.skip(1)) {
      final o = at(p);
      line.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(at(points.last), 2.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Trend old) =>
      old.color != color ||
      old.least != least ||
      !listEquals(old.points, points);
}
