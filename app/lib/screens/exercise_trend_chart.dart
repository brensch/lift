/// A lift's chart over time, and the scanline a finger draws on it.
library;

import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:fl_chart/fl_chart.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pbenum.dart';
import '../logic/plan_text.dart';
import '../logic/utils.dart';
import '../logic/weight_units.dart';
import '../theme/theme_spec.dart';
import 'exercise_sessions.dart';

/// The estimated max after each session, and under it the heaviest set
/// lifted (reps, for a bodyweight lift), placed by date and shown from
/// [from] to [to]. Every session is plotted whatever the span, so a new
/// span pans and zooms the same lines rather than morphing them.
class TrendChart extends StatelessWidget {
  final List<LiftSession> sessions;

  /// The sessions from [from] on: what the y axis fits.
  final List<LiftSession> inSpan;
  final DateTime from;
  final DateTime to;

  /// Ease to a new span (a tab); false follows a finger as it moves.
  final bool animate;
  final bool bodyweight;
  final WeightUnit unit;
  final Color maxColor;
  final Color liftedColor;
  final ColorScheme cs;
  const TrendChart({
    super.key,
    required this.sessions,
    required this.inSpan,
    required this.from,
    required this.to,
    required this.animate,
    required this.bodyweight,
    required this.unit,
    required this.maxColor,
    required this.liftedColor,
    required this.cs,
  });

  /// The left axis's labels' width: the plot starts after it.
  static const _axisWidth = 36.0;

  /// The dates' height under the plot.
  static const _datesHeight = 20.0;

  /// How far across the plot `x` is, on a chart `width` wide: 0 at its
  /// left edge, 1 at its right.
  static double across(double x, double width) =>
      ((x - _axisWidth) / (width - _axisWidth)).clamp(0.0, 1.0);

  /// Days since the first session: the x axis, the same for every span.
  double _x(DateTime d) =>
      d.difference(sessions.first.date).inMinutes / Duration.minutesPerDay;

  double _lifted(LiftSession s) =>
      bodyweight ? s.topReps.toDouble() : s.topWeight;

  String _label(double v) =>
      bodyweight ? '${v.round()}' : formatWeight(v, unit);

  /// A line's points, with a gap at each break.
  List<FlSpot> _series(
    Iterable<LiftSession> of,
    double Function(LiftSession) y,
  ) {
    final spots = <FlSpot>[];
    LiftSession? previous;
    for (final s in of) {
      if (previous != null &&
          s.date.difference(previous.date).inDays > sessionBreakDays) {
        spots.add(FlSpot.nullSpot);
      }
      spots.add(FlSpot(_x(s.date), y(s)));
      previous = s;
    }
    return spots;
  }

  /// The y axis: round lines a step apart around the span's sessions.
  static ({double minY, double maxY, double step}) range(
    List<LiftSession> sessions,
    List<LiftSession> inSpan,
    bool bodyweight,
  ) {
    final vals = [
      for (final s in inSpan.isEmpty ? sessions : inSpan) ...[
        bodyweight ? s.topReps.toDouble() : s.topWeight,
        if (s.fittedMax > 0) s.fittedMax,
      ],
    ];
    final minV = vals.reduce((a, b) => a < b ? a : b);
    final maxV = vals.reduce((a, b) => a > b ? a : b);
    final step = _step(maxV - minV);
    final minY = (minV / step).floor() * step;
    var maxY = (maxV / step).ceil() * step;
    if (maxY <= minY) maxY = minY + step;
    return (minY: minY, maxY: maxY, step: step);
  }

  /// A round step that cuts `range` into about four.
  static double _step(double range) {
    final rough = range / 4;
    if (rough <= 0) return 1;
    final magnitude = pow(10, (log(rough) / ln10).floor()).toDouble();
    for (final m in const [1.0, 2.0, 2.5, 5.0]) {
      if (m * magnitude >= rough) return m * magnitude;
    }
    return 10 * magnitude;
  }

  /// The fitted max: one smooth line, its last point marked.
  LineChartBarData _trend(List<FlSpot> spots, Color color) => LineChartBarData(
    spots: spots,
    isCurved: true,
    curveSmoothness: 0.35,
    preventCurveOverShooting: true,
    color: color,
    barWidth: 3,
    isStrokeCapRound: true,
    dotData: FlDotData(
      show: true,
      checkToShowDot: (spot, bar) => spot == spots.last,
      getDotPainter: (spot, pct, bar, i) => FlDotCirclePainter(
        radius: 4,
        color: color,
        strokeWidth: 2,
        strokeColor: cs.surface,
      ),
    ),
  );

  /// Each session's heaviest set: a dot, unjoined, so a light day reads
  /// as one point under the trend rather than a dip in a line.
  LineChartBarData _dots(List<FlSpot> spots, Color color) => LineChartBarData(
    spots: spots,
    color: color.withValues(alpha: 0),
    barWidth: 1,
    dotData: FlDotData(
      show: true,
      getDotPainter: (spot, pct, bar, i) => FlDotCirclePainter(
        radius: 2.5,
        color: color,
        strokeWidth: 0,
        strokeColor: color,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final liftedSpots = _series(sessions, _lifted);
    final maxSpots = _series(
      sessions.where((s) => s.fittedMax > 0),
      (s) => s.fittedMax,
    );
    final (:minY, :maxY, :step) = range(sessions, inSpan, bodyweight);
    final minX = _x(from);
    final maxX = _x(to);
    final span = maxX - minX;
    final withYear = span > 330;
    final labels = spanAxisLabels(from, to, withYear: withYear);

    return LineChart(
      duration: animate ? const Duration(milliseconds: 350) : Duration.zero,
      curve: Curves.easeInOutCubic,
      LineChartData(
        minX: minX,
        maxX: maxX,
        // The dates count from the left edge: one there, mid-span, the right.
        baselineX: minX,
        clipData: const FlClipData.all(),
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: step,
          getDrawingHorizontalLine: (v) =>
              FlLine(color: cs.outline.withValues(alpha: 0.15), strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: _axisWidth,
              interval: step,
              getTitlesWidget: (v, meta) => Text(
                _label(v),
                style: context.tokens.mono(
                  TextStyle(
                    fontSize: context.tokens.size.caption,
                    color: cs.tertiary,
                  ),
                ),
              ),
            ),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: _datesHeight,
              interval: span / 2,
              getTitlesWidget: (v, meta) {
                // No date twice: a short span's middle is one of its ends.
                final i = ((v - minX) / (span / 2)).round().clamp(0, 2);
                final label = labels[i];
                if (label == null) return const SizedBox.shrink();
                return SideTitleWidget(
                  meta: meta,
                  space: 4,
                  fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: context.tokens.size.caption,
                      color: cs.tertiary,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        // Its own touches off: the screen's scan with one finger and move
        // the chart with two (above).
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          _trend(maxSpots, maxColor),
          _dots([
            for (final s in liftedSpots)
              if (!s.isNull()) s,
          ], liftedColor),
        ],
      ),
    );
  }
}

/// The scanline over the chart: a line at the session, a dot where it
/// crosses each of the chart's lines, and beside it (on whichever side has
/// room) the session's date and each line's value, named in its colour.
class ScanOverlay extends StatelessWidget {
  final LiftSession session;

  /// How far across the chart the line is, 0 to 1.
  final double at;

  /// The chart's y axis, to put the dots on its lines.
  final ({double minY, double maxY, double step}) range;
  final bool bodyweight;
  final WeightUnit unit;
  const ScanOverlay({
    super.key,
    required this.session,
    required this.at,
    required this.range,
    required this.bodyweight,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.exercise;
    Widget line(Color color, String label, String value) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          '$label  ',
          style: TextStyle(fontSize: t.size.caption, color: t.muted),
        ),
        Text(
          value,
          style: t.mono(
            TextStyle(
              fontSize: t.size.small,
              fontWeight: t.weight.bold,
              color: t.text,
            ),
          ),
        ),
      ],
    );
    final box = Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
      decoration: BoxDecoration(
        color: t.panel,
        border: Border.all(color: t.hairline),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${shortDate(session.date)} ${session.date.year}',
            style: t.label(),
          ),
          const SizedBox(height: 4),
          if (session.fittedMax > 0)
            line(
              t.outline,
              c.legendMax,
              maxText(session.fittedMax, unit, bodyweight: bodyweight),
            ),
          line(
            t.text,
            bodyweight ? c.legendReps : c.legendHeaviest,
            bodyweight
                ? '${session.topReps}'
                : '${formatWeight(session.topWeight, unit, includeUnit: true)}'
                      ' × ${session.topReps}',
          ),
        ],
      ),
    );
    // Right of a line in the left half, left of one in the right half.
    return LayoutBuilder(
      builder: (context, constraints) {
        final plot = constraints.maxWidth - TrendChart._axisWidth;
        final x = TrendChart._axisWidth + at.clamp(0.0, 1.0) * plot;
        final left = at < 0.5;
        final plotHeight = constraints.maxHeight - TrendChart._datesHeight;
        double y(double v) =>
            (range.maxY - v) / (range.maxY - range.minY) * plotHeight;
        Widget dot(double v, Color color) => Positioned(
          left: x - 5,
          top: y(v) - 5,
          child: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: t.panel, width: 2),
            ),
          ),
        );
        return Stack(
          children: [
            Positioned(
              left: x - 0.5,
              top: 0,
              width: 1,
              height: plotHeight,
              child: ColoredBox(color: t.muted),
            ),
            if (session.fittedMax > 0) dot(session.fittedMax, t.outline),
            dot(
              bodyweight ? session.topReps.toDouble() : session.topWeight,
              t.text,
            ),
            Positioned(
              top: 0,
              left: left ? x + 8 : null,
              right: left ? null : constraints.maxWidth - x + 8,
              child: box,
            ),
          ],
        );
      },
    );
  }
}
