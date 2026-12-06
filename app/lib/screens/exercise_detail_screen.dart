import 'dart:math';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../gen/workout/v1/settings.pbenum.dart';
import '../logic/exercises.dart';
import '../logic/plan_text.dart';
import '../logic/utils.dart';
import '../logic/weight_units.dart';
import '../providers/settings_provider.dart';
import '../services/workout_service.dart';
import '../widgets/common/flat.dart';
import '../theme/app_icons.dart';
import 'program/exercise_edit_screen.dart';
import 'program/muscles_screen.dart' show shareText;
import '../theme/theme_spec.dart';
import 'reload_on_account_change.dart';

/// One lift, in depth: tap a card on Progress to see its history over the
/// span picked — the estimated max after each session with the heaviest set
/// under it, the totals, the records and when they happened, and every
/// session by month. Progress shows the trend across lifts; this is the
/// drill-down for a single one.
class ExerciseDetailScreen extends StatefulWidget {
  final String exercise;
  const ExerciseDetailScreen({super.key, required this.exercise});

  @override
  State<ExerciseDetailScreen> createState() => _ExerciseDetailScreenState();
}

/// The least the chart zooms in to.
const _shortestSpan = Duration(days: 7);

class _ExerciseDetailScreenState extends State<ExerciseDetailScreen>
    with ReloadOnAccountChange {
  List<_Session>? _sessions;

  /// A bodyweight lift, by its load style (the core says): its max is a rep
  /// max and its heaviest set is reps, even with added weight.
  bool _bodyweight = false;
  bool _isLoading = true;
  int _windowIdx = 0; // default: All, the first

  /// The span the user panned or pinched the chart to; null while a tab's
  /// span shows.
  ({DateTime from, DateTime to})? _custom;

  /// Where a pan or pinch began: the span then, and the finger's place on
  /// the chart (0 left, 1 right).
  ({DateTime from, DateTime to})? _gestureSpan;

  /// The session under the scanline: held and dragged, or tapped. A pan
  /// or a new span clears it.
  DateTime? _scanned;

  /// Where the finger dragging the scanline's grip is across the chart.
  double _gripX = 0;
  double _gestureAt = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void reload() => _load();

  Future<void> _load() async {
    final service = context.read<WorkoutServiceWrapper>();
    try {
      // One call: the core returns the per-exercise session series (oldest
      // first) with top weight/reps, the estimated max after each session,
      // volume and set count precomputed.
      final resp = await service.getExerciseProgress();
      final ep = resp.exercises.firstWhere(
        (e) => e.exercise == widget.exercise,
        orElse: () => ExerciseProgress(),
      );
      final sessions = ep.points
          .map(
            (p) => _Session(
              date: DateTime.fromMillisecondsSinceEpoch(p.dateMs.toInt()),
              workoutId: p.workoutId,
              topWeight: p.topWeight,
              topReps: p.topReps,
              estimatedMax: p.estimatedMax,
              volume: p.volume,
              sets: p.sets,
            ),
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _sessions = sessions;
        _bodyweight = ep.bodyweight;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      debugPrint('Error loading exercise detail: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final name = exerciseName(widget.exercise);
    // The program's words on how to do it: for a lift it adds, the only
    // guide there is.
    final lift = ExerciseCatalog.of(widget.exercise);
    final description = lift?.description ?? '';
    // What one working set counts for each muscle it trains.
    final counts = [
      for (final w in lift?.weights ?? const <MuscleShare>[])
        '${muscleName(w.muscle)} ${shareText(w.sets)}',
    ].join(' · ');
    final quiet = TextStyle(
      fontSize: context.tokens.size.body,
      color: cs.onSurface.withValues(alpha: 0.7),
    );
    final about = description.isEmpty && counts.isEmpty
        ? null
        : FlatSection(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (description.isNotEmpty) Text(description, style: quiet),
                if (description.isNotEmpty && counts.isNotEmpty)
                  const SizedBox(height: 8),
                if (counts.isNotEmpty)
                  Text(
                    '${copy.exerciseEditor.countsHeading}: $counts',
                    style: quiet,
                  ),
              ],
            ),
          );

    // Every note written on its sets, on a page of their own.
    final notes = FlatRow(
      icon: AppIcons.note,
      label: copy.workoutNotes.allNotes,
      onTap: () => context.push('/exercise/${widget.exercise}/notes'),
    );

    Widget scaffold(Widget body) => Scaffold(
      appBar: AppBar(
        title: PageTitle(name),
        actions: [
          if (lift != null)
            IconButton(
              tooltip: copy.exerciseEditor.editButton,
              icon: const Icon(AppIcons.edit),
              onPressed: () async {
                await editExercise(context, exerciseKey: widget.exercise);
                if (mounted) setState(() {});
              },
            ),
        ],
      ),
      body: body,
    );

    if (_isLoading) {
      return scaffold(const Center(child: CircularProgressIndicator()));
    }
    final sessions = _sessions ?? [];
    if (sessions.isEmpty) {
      final empty = Center(
        child: Text(copy.exercise.empty, style: TextStyle(color: cs.tertiary)),
      );
      return scaffold(
        about == null
            ? Column(
                children: [
                  notes,
                  Expanded(child: empty),
                ],
              )
            : Column(
                children: [
                  about,
                  notes,
                  Expanded(child: empty),
                ],
              ),
      );
    }

    final suffix = weightUnitSuffix(unit);
    final current = sessions.last.topWeight;
    final bodyweight = _bodyweight;
    final maxNow = sessions.last.estimatedMax;
    final (:from, :to) = _custom ?? chartSpan(_windowIdx, sessions.first.date);
    final inSpan = sessions
        .where((s) => !s.date.isBefore(from) && !s.date.isAfter(to))
        .toList();
    final totalVolume = inSpan.fold<double>(0, (a, s) => a + s.volume);
    final totalSets = inSpan.fold<int>(0, (a, s) => a + s.sets);

    final header = <Widget>[
      ?about,
      notes,
      // Headline: the estimated max now, and the heaviest set last time,
      // in the chart's colours.
      FlatSection(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            HeadStat(
              maxText(maxNow, unit, bodyweight: bodyweight),
              copy.exercise.estimatedMax,
              size: context.tokens.size.headline,
              color: context.tokens.series.first,
            ),
            const Spacer(),
            HeadStat(
              bodyweight
                  ? copy.exercise.reps.replaceAll(
                      '{n}',
                      '${sessions.last.topReps}',
                    )
                  : formatWeight(current, unit, includeUnit: true),
              copy.exercise.heaviestLastTime,
              size: context.tokens.size.subtitle,
              color: context.tokens.series[1],
            ),
          ],
        ),
      ),
      // No tab while the chart shows a span of the user's own.
      FlatTabs(
        labels: [for (final w in chartWindows) w.label],
        selected: _custom == null ? _windowIdx : -1,
        onSelect: (i) => setState(() {
          _windowIdx = i;
          _custom = null;
        }),
      ),
      FlatSection(
        child: SizedBox(
          height: 200,
          child: LayoutBuilder(
            builder: (context, constraints) {
              // The session nearest the finger at `x`, within the span.
              void scan(double x) {
                if (inSpan.isEmpty) return;
                final at = from.add(
                  to.difference(from) *
                      _TrendChart.across(x, constraints.maxWidth),
                );
                final nearest = inSpan.reduce(
                  (a, b) =>
                      a.date.difference(at).abs() <= b.date.difference(at).abs()
                      ? a
                      : b,
                );
                if (nearest.date != _scanned) {
                  setState(() => _scanned = nearest.date);
                }
              }

              final scanned = inSpan
                  .where((s) => s.date == _scanned)
                  .firstOrNull;
              return GestureDetector(
                onTapUp: (d) => scan(d.localPosition.dx),
                onLongPressStart: (d) => scan(d.localPosition.dx),
                onLongPressMoveUpdate: (d) => scan(d.localPosition.dx),
                onScaleStart: (d) => _gestureBegan(
                  d.localFocalPoint.dx,
                  constraints.maxWidth,
                  (from: from, to: to),
                ),
                onScaleUpdate: (d) => _gestureMoved(
                  d.localFocalPoint.dx,
                  d.horizontalScale,
                  constraints.maxWidth,
                  sessions.first.date,
                ),
                onScaleEnd: (_) => setState(() => _gestureSpan = null),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: _TrendChart(
                        sessions: sessions,
                        inSpan: inSpan,
                        from: from,
                        to: to,
                        animate: _gestureSpan == null,
                        bodyweight: bodyweight,
                        unit: unit,
                        maxColor: context.tokens.series.first,
                        liftedColor: context.tokens.series[1],
                        cs: cs,
                        scanned: scanned,
                      ),
                    ),
                    if (scanned != null)
                      _ScanReadout(
                        session: scanned,
                        // Where the line is across the chart, 0 to 1.
                        at:
                            scanned.date.difference(from).inMinutes /
                            to.difference(from).inMinutes,
                        bodyweight: bodyweight,
                        unit: unit,
                        // The grip moves the line, not the chart.
                        onGripStart: (x) => _gripX = x,
                        onGripMove: (dx) {
                          _gripX += dx;
                          scan(_gripX);
                        },
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
      if (inSpan.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Center(
            child: Text(
              _custom == null
                  ? copy.exercise.noneInSpan.replaceAll(
                      '{span}',
                      chartWindows[_windowIdx].label,
                    )
                  : copy.exercise.noneHere,
              style: TextStyle(
                color: cs.tertiary,
                fontSize: context.tokens.size.body,
              ),
            ),
          ),
        )
      else ...[
        // Totals over the span.
        FlatSection(
          child: Row(
            children: [
              _footStat(copy.exercise.sessions, '${inSpan.length}', cs),
              const SizedBox(width: 18),
              _footStat(copy.exercise.totalSets, '$totalSets', cs),
              const SizedBox(width: 18),
              _footStat(
                copy.exercise.volume,
                '${compactVolume(totalVolume, unit)} $suffix',
                cs,
              ),
            ],
          ),
        ),
        FlatHeading(copy.exercise.records),
        _Records(
          sessions: inSpan,
          last: sessions.last,
          from: from,
          to: to,
          bodyweight: bodyweight,
          unit: unit,
        ),
      ],
    ];

    // Every session in the span, newest first under its month's heading
    // (a String), as History lists workouts; built as they scroll in.
    final rows = <Object>[];
    (int, int)? month;
    for (final s in inSpan.reversed) {
      final key = (s.date.year, s.date.month);
      if (key != month) {
        month = key;
        rows.add(monthYear(s.date));
      }
      rows.add(s);
    }

    return scaffold(
      ListView.builder(
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: header.length + rows.length,
        itemBuilder: (context, index) {
          if (index < header.length) return header[index];
          final row = rows[index - header.length];
          if (row is String) return FlatHeading(row);
          final session = row as _Session;
          // Each session opens the workout it was in.
          return InkWell(
            onTap: session.workoutId.isEmpty
                ? null
                : () => context.push(
                    '/workout/${session.workoutId}/completed?isHistory=true',
                  ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: context.tokens.hairline),
                ),
              ),
              child: _SessionRow(session: session, unit: unit, cs: cs),
            ),
          );
        },
      ),
    );
  }

  /// A pan or pinch on the chart begins: from the span showing, with the
  /// finger at `x` across a chart `width` wide.
  void _gestureBegan(
    double x,
    double width,
    ({DateTime from, DateTime to}) span,
  ) {
    _gestureSpan = span;
    _scanned = null;
    _gestureAt = _TrendChart.across(x, width);
  }

  /// The finger moved to `x` and the pinch is at `scale`: the date that was
  /// under the finger stays under it, the span narrowing as the fingers
  /// spread. Kept from a week up to the whole history, within it.
  void _gestureMoved(double x, double scale, double width, DateTime first) {
    final start = _gestureSpan;
    if (start == null) return;
    final now = DateTime.now();
    final longest = now.difference(first) + const Duration(days: 7);
    final startMs = start.to.difference(start.from).inMilliseconds;
    final spanMs = (startMs / scale).clamp(
      _shortestSpan.inMilliseconds.toDouble(),
      longest.inMilliseconds.toDouble(),
    );
    final anchor = start.from.millisecondsSinceEpoch + _gestureAt * startMs;
    var fromMs = anchor - _TrendChart.across(x, width) * spanMs;
    final earliest = first.subtract(const Duration(days: 7));
    fromMs = fromMs.clamp(
      earliest.millisecondsSinceEpoch.toDouble(),
      now.millisecondsSinceEpoch - spanMs,
    );
    final from = DateTime.fromMillisecondsSinceEpoch(fromMs.round());
    setState(
      () => _custom = (
        from: from,
        to: from.add(Duration(milliseconds: spanMs.round())),
      ),
    );
  }

  Widget _footStat(String label, String value, ColorScheme cs) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(
          color: cs.tertiary,
          fontSize: context.tokens.size.caption,
          fontWeight: context.tokens.weight.bold,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        value,
        style: TextStyle(
          fontWeight: context.tokens.weight.heavy,
          fontSize: context.tokens.size.body,
        ),
      ),
    ],
  );
}

/// The span's records, each with when it happened: the peak estimated max,
/// the heaviest set (most reps, bodyweight), the biggest session, the
/// longest break between sessions, how often, the last session, and how
/// far the max moved.
class _Records extends StatelessWidget {
  final List<_Session> sessions;

  /// The lift's last session of all, whatever the span.
  final _Session last;
  final DateTime from;
  final DateTime to;
  final bool bodyweight;
  final WeightUnit unit;
  const _Records({
    required this.sessions,
    required this.last,
    required this.from,
    required this.to,
    required this.bodyweight,
    required this.unit,
  });

  /// The first session to reach the most of `of`.
  _Session _first(double Function(_Session) of) =>
      sessions.reduce((a, b) => of(b) > of(a) ? b : a);

  @override
  Widget build(BuildContext context) {
    final c = copy.exercise;
    final peak = _first((s) => s.estimatedMax);
    final heaviest = _first(
      (s) => bodyweight ? s.topReps.toDouble() : s.topWeight * 1000 + s.topReps,
    );
    final biggest = _first((s) => s.volume);

    // The longest stretch between two sessions in the span.
    ({int days, DateTime from, DateTime to})? gap;
    for (var i = 1; i < sessions.length; i++) {
      final days = calendarDaysBetween(sessions[i - 1].date, sessions[i].date);
      if (gap == null || days > gap.days) {
        gap = (days: days, from: sessions[i - 1].date, to: sessions[i].date);
      }
    }

    final spanStart = sessions.first.date.isAfter(from)
        ? sessions.first.date
        : from;
    final weeks = to.difference(spanStart).inHours / (24 * 7);
    final pace = sessions.length / (weeks < 1 ? 1 : weeks);

    final ago = calendarDaysBetween(last.date, DateTime.now());
    final lastText = switch (ago) {
      0 => c.today,
      1 => c.yesterday,
      _ => c.daysAgo.replaceAll('{days}', '$ago'),
    };

    final gain = sessions.last.estimatedMax - sessions.first.estimatedMax;
    final gainText = bodyweight
        ? '${gain >= 0 ? '+' : '−'}${gain.abs().round()}'
        : '${gain >= 0 ? '+' : '−'}${formatWeight(gain.abs(), unit, includeUnit: true)}';

    final records = <(String, String, Color?, String?)>[
      (
        c.peakMax,
        maxText(peak.estimatedMax, unit, bodyweight: bodyweight),
        null,
        dayDate(peak.date),
      ),
      (
        bodyweight ? c.mostReps : c.heaviestSet,
        bodyweight
            ? c.reps.replaceAll('{n}', '${heaviest.topReps}')
            : '${formatWeight(heaviest.topWeight, unit, includeUnit: true)} × ${heaviest.topReps}',
        null,
        dayDate(heaviest.date),
      ),
      if (!bodyweight)
        (
          c.biggestSession,
          '${compactVolume(biggest.volume, unit)} ${weightUnitSuffix(unit)}',
          null,
          dayDate(biggest.date),
        ),
      if (gap != null && gap.days > 1)
        (
          c.longestBreak,
          c.breakDays.replaceAll('{days}', '${gap.days}'),
          null,
          '${dayDate(gap.from)} → ${dayDate(gap.to)}',
        ),
      (
        c.pace,
        c.perWeek.replaceAll('{n}', pace.toStringAsFixed(1)),
        null,
        null,
      ),
      (c.lastTrained, lastText, null, dayDate(last.date)),
      if (sessions.length >= 2)
        (
          c.gain,
          gainText,
          gain > 0 ? context.tokens.ready : null,
          c.gainSince.replaceAll('{date}', dayDate(sessions.first.date)),
        ),
    ];

    // Two to a row, so each has room for its date.
    return FlatMetricGrid(
      columns: 2,
      bottomLine: true,
      metrics: [for (final r in records) (r.$1, r.$2, r.$3)],
      notes: [for (final r in records) r.$4],
    );
  }
}

/// A break this long between sessions breaks the chart's lines: time off
/// shows as a gap.
const _breakDays = 14;

/// The estimated max after each session, and under it the heaviest set
/// lifted (reps, for a bodyweight lift), placed by date and shown from
/// [from] to [to]. Every session is plotted whatever the span, so a new
/// span pans and zooms the same lines rather than morphing them.
class _TrendChart extends StatelessWidget {
  final List<_Session> sessions;

  /// The sessions from [from] on: what the y axis fits.
  final List<_Session> inSpan;
  final DateTime from;
  final DateTime to;

  /// Ease to a new span (a tab); false follows a finger as it moves.
  final bool animate;
  final bool bodyweight;
  final WeightUnit unit;
  final Color maxColor;
  final Color liftedColor;
  final ColorScheme cs;

  /// The session under the scanline, if one is.
  final _Session? scanned;
  const _TrendChart({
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
    this.scanned,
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

  double _lifted(_Session s) => bodyweight ? s.topReps.toDouble() : s.topWeight;

  String _label(double v) =>
      bodyweight ? '${v.round()}' : formatWeight(v, unit);

  /// A line's points, with a gap at each break.
  List<FlSpot> _series(Iterable<_Session> of, double Function(_Session) y) {
    final spots = <FlSpot>[];
    _Session? previous;
    for (final s in of) {
      if (previous != null &&
          s.date.difference(previous.date).inDays > _breakDays) {
        spots.add(FlSpot.nullSpot);
      }
      spots.add(FlSpot(_x(s.date), y(s)));
      previous = s;
    }
    return spots;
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

  LineChartBarData _line(List<FlSpot> spots, Color color) => LineChartBarData(
    spots: spots,
    isCurved: true,
    curveSmoothness: 0.2,
    preventCurveOverShooting: true,
    color: color,
    barWidth: 2.5,
    dotData: FlDotData(
      show: true,
      checkToShowDot: (spot, bar) =>
          spot == spots.last ||
          (scanned != null && spot.x == _x(scanned!.date)),
      getDotPainter: (spot, pct, bar, i) => FlDotCirclePainter(
        radius: 4,
        color: color,
        strokeWidth: 2,
        strokeColor: cs.surface,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final liftedSpots = _series(sessions, _lifted);
    final maxSpots = _series(
      sessions.where((s) => s.estimatedMax > 0),
      (s) => s.estimatedMax,
    );
    final vals = [
      for (final s in inSpan.isEmpty ? sessions : inSpan) ...[
        _lifted(s),
        if (s.estimatedMax > 0) s.estimatedMax,
      ],
    ];
    final minV = vals.reduce((a, b) => a < b ? a : b);
    final maxV = vals.reduce((a, b) => a > b ? a : b);
    final step = _step(maxV - minV);
    final minY = (minV / step).floor() * step;
    var maxY = (maxV / step).ceil() * step;
    if (maxY <= minY) maxY = minY + step;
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
                style: TextStyle(
                  fontSize: context.tokens.size.caption,
                  color: cs.tertiary,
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
        extraLinesData: ExtraLinesData(
          verticalLines: [
            if (scanned case final s?)
              VerticalLine(
                x: _x(s.date),
                color: cs.onSurface.withValues(alpha: 0.5),
                strokeWidth: 1,
              ),
          ],
        ),
        // Its own touches off: a drag pans, a pinch zooms, and a hold or a
        // tap puts the scanline down (above).
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          _line(liftedSpots, liftedColor),
          _line(maxSpots, maxColor),
        ],
      ),
    );
  }
}

/// What the scanline crosses: the session's date, and each line's value
/// named, in its colour. Beside the line, on whichever side has room.
class _ScanReadout extends StatelessWidget {
  final _Session session;

  /// How far across the chart the line is, 0 to 1.
  final double at;
  final bool bodyweight;
  final WeightUnit unit;

  /// The grip at the line's foot taken, at `x` across the chart; then
  /// moved by `dx`.
  final ValueChanged<double> onGripStart;
  final ValueChanged<double> onGripMove;
  const _ScanReadout({
    required this.session,
    required this.at,
    required this.bodyweight,
    required this.unit,
    required this.onGripStart,
    required this.onGripMove,
  });

  /// The grip's touch area, square; its knob is smaller.
  static const _gripArea = 44.0;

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
          if (session.estimatedMax > 0)
            line(
              t.series.first,
              c.legendMax,
              maxText(session.estimatedMax, unit, bodyweight: bodyweight),
            ),
          line(
            t.series[1],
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
        final plot = constraints.maxWidth - _TrendChart._axisWidth;
        final x = _TrendChart._axisWidth + at.clamp(0.0, 1.0) * plot;
        final left = at < 0.5;
        return Stack(
          children: [
            Positioned(
              top: 0,
              left: left ? x + 8 : null,
              right: left ? null : constraints.maxWidth - x + 8,
              child: IgnorePointer(child: box),
            ),
            // The grip, on the line at the plot's foot (above the dates).
            Positioned(
              left: x - _gripArea / 2,
              top:
                  constraints.maxHeight -
                  _TrendChart._datesHeight -
                  _gripArea / 2,
              width: _gripArea,
              height: _gripArea,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                // A horizontal drag claims the touch before the chart's
                // pan does: the line moves, the chart stays.
                onHorizontalDragStart: (_) => onGripStart(x),
                onHorizontalDragUpdate: (d) => onGripMove(d.delta.dx),
                child: Center(
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: t.panel,
                      shape: BoxShape.circle,
                      border: Border.all(color: t.text, width: 1.5),
                    ),
                    child: Icon(
                      AppIcons.drag,
                      size: t.size.small,
                      color: t.text,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SessionRow extends StatelessWidget {
  final _Session session;
  final WeightUnit unit;
  final ColorScheme cs;
  const _SessionRow({
    required this.session,
    required this.unit,
    required this.cs,
  });

  @override
  Widget build(BuildContext context) {
    final suffix = weightUnitSuffix(unit);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(
              shortDate(session.date),
              style: TextStyle(
                color: cs.tertiary,
                fontSize: context.tokens.size.small,
                fontWeight: context.tokens.weight.bold,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${formatWeight(session.topWeight, unit, includeUnit: true)} × ${session.topReps}',
              style: TextStyle(
                fontWeight: context.tokens.weight.heavy,
                fontSize: context.tokens.size.body,
              ),
            ),
          ),
          Text(
            copy.exercise.sessionLine
                .replaceAll('{sets}', '${session.sets}')
                .replaceAll(
                  '{volume}',
                  '${compactVolume(session.volume, unit)} $suffix',
                ),
            style: TextStyle(
              color: cs.tertiary,
              fontSize: context.tokens.size.small,
            ),
          ),
        ],
      ),
    );
  }
}

class _Session {
  final DateTime date;

  /// The workout it was in, which a tap on its row opens.
  final String workoutId;
  final double topWeight;
  final int topReps;
  final double estimatedMax;
  final double volume;
  final int sets;
  _Session({
    required this.date,
    required this.workoutId,
    required this.topWeight,
    required this.topReps,
    required this.estimatedMax,
    required this.volume,
    required this.sets,
  });
}
