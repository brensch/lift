import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../gen/workout/v1/settings.pbenum.dart';
import '../gen/workout/v1/workout.pb.dart'
    show BodyWeightReading, GetExerciseProgressResponse;
import '../logic/exercises.dart';
import '../logic/utils.dart';
import '../logic/weight_units.dart';
import '../providers/body_weight_provider.dart';
import '../providers/settings_provider.dart';
import '../gen/copy.dart';
import '../services/workout_service.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import '../widgets/dialogs/body_weight_sheet.dart';
import 'reload_on_account_change.dart';

/// Progress: the person's body weight first, then one card per exercise
/// showing the top working-set weight actually lifted over time, with the
/// current weight, the gain since you started, and a coloured trend chart.
/// Open Progress loaded: the core answers in a few ms, so the page comes
/// in whole rather than as a spinner that fills in.
Future<void> openProgress(BuildContext context) async {
  GetExerciseProgressResponse? loaded;
  try {
    loaded = await context.read<WorkoutServiceWrapper>().getExerciseProgress();
  } catch (_) {
    // The page loads it itself, and says if it can't.
  }
  if (!context.mounted) return;
  await context.push('/progress', extra: loaded);
}

class ProgressScreen extends StatefulWidget {
  /// Already loaded ([openProgress]): shown from the first frame.
  final GetExerciseProgressResponse? loaded;

  const ProgressScreen({super.key, this.loaded});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen>
    with ReloadOnAccountChange {
  List<_ExerciseProgress>? _series;

  /// The core's answer the page shows: a lift's page opens on it, with no
  /// second call.
  GetExerciseProgressResponse? _progress;
  int _workoutCount = 0;
  double _totalVolume = 0;
  DateTime _since = DateTime.fromMillisecondsSinceEpoch(0);
  bool _isLoading = true;

  int _windowIdx = 0; // default: All, the first

  /// Filter each series to the selected window, dropping exercises with nothing
  /// in range. Getters (current/best/max/gain) then read the windowed points.
  List<_ExerciseProgress> _windowed(List<_ExerciseProgress> all) {
    final days = chartWindows[_windowIdx].days;
    if (days == null) return all;
    final cutoff = DateTime.now().subtract(Duration(days: days));
    final out = <_ExerciseProgress>[];
    for (final s in all) {
      final pts = s.points.where((p) => p.date.isAfter(cutoff)).toList();
      if (pts.isEmpty) continue;
      out.add(
        _ExerciseProgress(
          exercise: s.exercise,
          bodyweight: s.bodyweight,
          points: pts,
          history: s.points,
          colorIndex: s.colorIndex,
        ),
      );
    }
    return out;
  }

  @override
  void initState() {
    super.initState();
    final loaded = widget.loaded;
    if (loaded == null) {
      _loadData();
    } else {
      _show(loaded);
    }
  }

  @override
  void reload() {
    _loadData();
    context.read<BodyWeightProvider>().load();
  }

  Future<void> _loadData() async {
    final service = context.read<WorkoutServiceWrapper>();
    try {
      // One call: the core returns the per-exercise series (most-improved
      // first) plus the header totals, all precomputed.
      final resp = await service.getExerciseProgress();
      if (!mounted) return;
      setState(() => _show(resp));
    } catch (e) {
      debugPrint('Error loading progress: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// [resp] on the page (in initState, or with setState around it).
  void _show(GetExerciseProgressResponse resp) {
    _progress = resp;
    final series = <_ExerciseProgress>[];
    for (var i = 0; i < resp.exercises.length; i++) {
      final ep = resp.exercises[i];
      series.add(
        _ExerciseProgress(
          exercise: ep.exercise,
          bodyweight: ep.bodyweight,
          points: ep.points
              .map(
                (p) => _Point(
                  DateTime.fromMillisecondsSinceEpoch(p.dateMs.toInt()),
                  p.topWeight,
                  p.estimatedMax,
                ),
              )
              .toList(),
          colorIndex: i,
        ),
      );
    }
    _series = series;
    _workoutCount = resp.workoutCount;
    _totalVolume = resp.totalVolume;
    _since = DateTime.fromMillisecondsSinceEpoch(resp.sinceMs.toInt());
    _isLoading = false;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final bodyWeight = context.watch<BodyWeightProvider>();

    Widget scaffold(Widget body) => Scaffold(
      appBar: AppBar(title: PageTitle(copy.progress.title)),
      body: body,
    );

    if (_isLoading) {
      return scaffold(const Center(child: CircularProgressIndicator()));
    }
    if (_series == null || _series!.isEmpty) {
      // The body weight still goes first: it needs no workout.
      final (:from, :to) = chartSpan(_windowIdx, _firstWeighed(bodyWeight));
      return scaffold(
        Column(
          children: [
            _BodyWeightCard(
              bodyWeight: bodyWeight,
              unit: unit,
              cs: cs,
              from: from,
              to: to,
            ),
            Expanded(child: _EmptyState(cs: cs)),
          ],
        ),
      );
    }

    final shown = _windowed(_series!);
    // One span for every chart: the window, or for all time from the
    // first lift shown (or weight, if that came first).
    final firsts = [
      for (final s in shown) s.points.first.date,
      ?_firstWeighed(bodyWeight),
    ];
    final (:from, :to) = chartSpan(
      _windowIdx,
      firsts.isEmpty ? null : firsts.reduce((a, b) => a.isBefore(b) ? a : b),
    );

    return scaffold(
      ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          FlatSection(
            child: _SummaryHeader(
              workoutCount: _workoutCount,
              totalVolume: _totalVolume,
              since: _since,
              unit: unit,
              cs: cs,
            ),
          ),
          FlatTabs(
            labels: [for (final w in chartWindows) w.label],
            selected: _windowIdx,
            onSelect: (i) => setState(() => _windowIdx = i),
          ),
          _BodyWeightCard(
            bodyWeight: bodyWeight,
            unit: unit,
            cs: cs,
            from: from,
            to: to,
          ),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 40),
              child: Center(
                child: Text(
                  copy.progress.noneInSpan.replaceAll(
                    '{span}',
                    chartWindows[_windowIdx].label,
                  ),
                  style: TextStyle(
                    color: cs.tertiary,
                    fontSize: context.tokens.size.body,
                  ),
                ),
              ),
            )
          else
            for (final s in shown)
              // Keyed: a span that drops a lift doesn't hand its chart to
              // the next one.
              _ExerciseCard(
                key: ValueKey(s.exercise),
                series: s,
                progress: _progress,
                unit: unit,
                cs: cs,
                from: from,
                to: to,
              ),
        ],
      ),
    );
  }
}

/// When the first body weight was measured, if there is one.
DateTime? _firstWeighed(BodyWeightProvider bodyWeight) =>
    bodyWeight.readings.isEmpty
    ? null
    : DateTime.fromMillisecondsSinceEpoch(
        bodyWeight.readings.first.measuredAtMs.toInt(),
      );

/// The body weight: the latest, when it was weighed, the change over the
/// span and its trend, or a nudge to enter one. A tap enters one now.
class _BodyWeightCard extends StatelessWidget {
  final BodyWeightProvider bodyWeight;
  final WeightUnit unit;
  final ColorScheme cs;
  final DateTime from;
  final DateTime to;
  const _BodyWeightCard({
    required this.bodyWeight,
    required this.unit,
    required this.cs,
    required this.from,
    required this.to,
  });

  /// [kg] in the user's unit.
  double _display(double kg) => isMetricUnit(unit) ? kg : kilogramsToPounds(kg);

  @override
  Widget build(BuildContext context) {
    final kg = bodyWeight.kg;
    final has = kg > 0;
    final history = [
      for (final BodyWeightReading r in bodyWeight.readings)
        _Point(
          DateTime.fromMillisecondsSinceEpoch(r.measuredAtMs.toInt()),
          _display(r.weightKg),
          0,
        ),
    ];
    final points = history
        .where((p) => !p.date.isBefore(from) && !p.date.isAfter(to))
        .toList();
    final change = points.length < 2
        ? 0.0
        : points.last.weight - points.first.weight;
    final changeText = change.abs() < 0.05
        ? ''
        : '${change > 0 ? '+' : '−'}${change.abs().toStringAsFixed(1)}';
    final measuredAtMs = bodyWeight.measuredAtMs;
    final measured = measuredAtMs > 0
        ? copy.progress.bodyweightMeasured.replaceAll(
            '{date}',
            dayDate(DateTime.fromMillisecondsSinceEpoch(measuredAtMs)),
          )
        : '';
    final color = context.tokens.series.first;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey('progress-bodyweight'),
        onTap: () => enterBodyWeight(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: context.tokens.hairline)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      copy.progress.bodyweight,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: context.tokens.weight.bold,
                        fontSize: context.tokens.size.bodyLg,
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                  if (changeText.isNotEmpty) ...[
                    Text(
                      changeText,
                      style: context.tokens.mono(
                        TextStyle(
                          color: cs.tertiary,
                          fontSize: context.tokens.size.small,
                          fontWeight: context.tokens.weight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    has
                        ? bodyWeightText(kg, unit)
                        : copy.progress.bodyweightNone,
                    style: has
                        ? context.tokens.mono(
                            TextStyle(
                              fontWeight: context.tokens.weight.bold,
                              fontSize: context.tokens.size.title,
                              color: color,
                            ),
                          )
                        : TextStyle(
                            fontSize: context.tokens.size.body,
                            color: cs.tertiary,
                          ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (!has)
                Text(
                  copy.progress.bodyweightAdd,
                  style: TextStyle(
                    fontSize: context.tokens.size.small,
                    color: cs.tertiary,
                  ),
                )
              else
                // Like a lift's row: the chart, then beside it what it
                // stands for, level with the dots rather than the dates.
                Row(
                  children: [
                    Expanded(
                      child: points.isEmpty
                          ? const SizedBox.shrink()
                          : SizedBox(
                              height: 56,
                              child: _Chart(
                                points: points,
                                history: history,
                                color: color,
                                from: from,
                                to: to,
                              ),
                            ),
                    ),
                    if (measured.isNotEmpty) ...[
                      const SizedBox(width: 16),
                      Text(
                        measured,
                        key: const ValueKey('progress-bodyweight-measured'),
                        style: TextStyle(
                          fontSize: context.tokens.size.caption,
                          fontWeight: context.tokens.weight.heavy,
                          color: cs.tertiary,
                        ),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryHeader extends StatelessWidget {
  final int workoutCount;
  final double totalVolume;
  final DateTime since;
  final WeightUnit unit;
  final ColorScheme cs;
  const _SummaryHeader({
    required this.workoutCount,
    required this.totalVolume,
    required this.since,
    required this.unit,
    required this.cs,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        HeadStat('$workoutCount', copy.progress.workouts),
        const SizedBox(width: 24),
        HeadStat(
          compactVolume(totalVolume, unit),
          copy.progress.lifted.replaceAll('{unit}', weightUnitSuffix(unit)),
        ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Text(
            copy.progress.since.replaceAll('{date}', shortDate(since)),
            style: TextStyle(
              color: cs.tertiary,
              fontSize: context.tokens.size.small,
            ),
          ),
        ),
      ],
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  final _ExerciseProgress series;

  /// Every lift's progress, handed to the lift's page so it opens whole.
  final GetExerciseProgressResponse? progress;
  final WeightUnit unit;
  final ColorScheme cs;

  /// The span every card's chart covers, so their dates line up.
  final DateTime from;
  final DateTime to;
  const _ExerciseCard({
    super.key,
    required this.series,
    required this.progress,
    required this.unit,
    required this.cs,
    required this.from,
    required this.to,
  });

  @override
  Widget build(BuildContext context) {
    final name = exerciseName(series.exercise);
    final gain = series.gain;
    final gainColor = gain > 0 ? context.tokens.ready : cs.tertiary;
    final gainText = gain == 0
        ? ''
        : '${gain > 0 ? '+' : '−'}${formatWeight(gain.abs(), unit)}';

    // A full-width row, split from the next by a hairline.
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () =>
            context.push('/exercise/${series.exercise}', extra: progress),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: context.tokens.hairline)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The name across the full width, the current weight and the
              // gain on the right.
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: context.tokens.weight.bold,
                        fontSize: context.tokens.size.bodyLg,
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                  if (gainText.isNotEmpty) ...[
                    Text(
                      gainText,
                      style: context.tokens.mono(
                        TextStyle(
                          color: gainColor,
                          fontSize: context.tokens.size.small,
                          fontWeight: context.tokens.weight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    formatWeight(series.current, unit),
                    style: context.tokens.mono(
                      TextStyle(
                        fontWeight: context.tokens.weight.bold,
                        fontSize: context.tokens.size.title,
                        color: series.colorIn(context.tokens),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // The trend, then the bests.
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 56,
                      child: _Chart(
                        points: series.points,
                        history: series.history,
                        color: series.colorIn(context.tokens),
                        from: from,
                        to: to,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _rightStat(
                        context,
                        copy.progress.max,
                        series.bodyweight
                            ? '${series.maxNow.round()}'
                            : formatWeight(series.maxNow, unit),
                        cs,
                      ),
                      const SizedBox(height: 4),
                      _rightStat(
                        context,
                        copy.progress.best,
                        formatWeight(series.best, unit),
                        cs,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rightStat(
    BuildContext context,
    String label,
    String value,
    ColorScheme cs,
  ) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      Text(
        label,
        style: TextStyle(
          fontSize: context.tokens.size.caption,
          fontWeight: context.tokens.weight.heavy,
          color: cs.tertiary,
        ),
      ),
      SizedBox(width: 6),
      Text(
        value,
        style: context.tokens.mono(
          TextStyle(
            fontSize: context.tokens.size.body,
            fontWeight: context.tokens.weight.heavy,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ),
    ],
  );
}

/// One exercise's top weights (or the body weights), a dot each, placed by
/// date between [from] and [to], the same span for every card, with dates
/// along the bottom. The card's InkWell owns the tap.
class _Chart extends StatelessWidget {
  /// The span's points: they fit the y axis.
  final List<_Point> points;

  /// Every point, whatever the span: what is plotted.
  final List<_Point> history;
  final Color color;
  final DateTime from;
  final DateTime to;
  const _Chart({
    required this.points,
    required this.history,
    required this.color,
    required this.from,
    required this.to,
  });

  /// Days since the epoch: the x axis, the same for every span and card.
  static double _x(DateTime d) =>
      d.millisecondsSinceEpoch / Duration.millisecondsPerDay;

  /// The latest dot's radius: the largest drawn.
  static const _dotRadius = 3.5;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // The span's points fit the y axis; every session is plotted, so a new
    // span pans and zooms the same dots rather than morphing them.
    final pts = points;
    final all = history;
    // A dot a session: the gaps between them are the time off.
    final spots = [
      for (var i = 0; i < all.length; i++)
        ScatterSpot(
          _x(all[i].date),
          all[i].weight,
          dotPainter: FlDotCirclePainter(
            radius: i == all.length - 1 ? _dotRadius : 2,
            color: color,
            strokeWidth: 0,
          ),
        ),
    ];
    final start = _x(from);
    final end = _x(to);
    final span = end - start;
    final minW = pts.map((p) => p.weight).reduce((a, b) => a < b ? a : b);
    final maxW = pts.map((p) => p.weight).reduce((a, b) => a > b ? a : b);
    final pad = ((maxW - minW) * 0.25).clamp(2.0, double.infinity);
    final withYear = span > 330;
    final labels = spanAxisLabels(from, to, withYear: withYear);

    return LayoutBuilder(
      builder: (context, box) {
        // A dot's width of room past each end, so one weighed just now
        // (at the right edge) is drawn whole rather than cut in half.
        const room = _dotRadius + 1;
        final padX = box.maxWidth > 2 * room
            ? span * room / (box.maxWidth - 2 * room)
            : 0.0;
        return ScatterChart(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeInOutCubic,
          ScatterChartData(
            scatterSpots: spots,
            minX: start - padX,
            maxX: end + padX,
            // The dates count from the span's start: one there, mid-span,
            // the end. None at the padded edges.
            baselineX: start,
            clipData: const FlClipData.all(),
            minY: minW - pad,
            maxY: maxW + pad,
            gridData: const FlGridData(show: false),
            titlesData: FlTitlesData(
              leftTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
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
                  reservedSize: 16,
                  interval: span / 2,
                  minIncluded: false,
                  maxIncluded: false,
                  getTitlesWidget: (v, meta) {
                    final i = ((v - start) / (span / 2)).round().clamp(0, 2);
                    final label = labels[i];
                    if (label == null) return const SizedBox.shrink();
                    return SideTitleWidget(
                      meta: meta,
                      space: 2,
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
            scatterTouchData: ScatterTouchData(enabled: false),
          ),
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  final ColorScheme cs;
  const _EmptyState({required this.cs});
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('📈', style: TextStyle(fontSize: context.tokens.size.display)),
        const SizedBox(height: 12),
        Text(
          copy.progress.empty,
          style: TextStyle(
            color: cs.onSurface,
            fontWeight: context.tokens.weight.heavy,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          copy.progress.emptyBody,
          style: TextStyle(
            color: cs.tertiary,
            fontSize: context.tokens.size.body,
          ),
        ),
      ],
    ),
  );
}

class _Point {
  final DateTime date;
  final double weight;

  /// The estimated max after the session (a rep max for bodyweight).
  final double estimatedMax;
  _Point(this.date, this.weight, this.estimatedMax);
}

class _ExerciseProgress {
  final String exercise;

  /// A bodyweight lift, by its load style: its maxes are rep maxes, even
  /// with added weight.
  final bool bodyweight;
  final List<_Point> points;

  /// Every session of the lift, whatever the span: what the chart plots.
  final List<_Point> history;

  /// Index into the theme's series palette, so the colour follows the theme.
  final int colorIndex;
  _ExerciseProgress({
    required this.exercise,
    required this.bodyweight,
    required this.points,
    List<_Point>? history,
    required this.colorIndex,
  }) : history = history ?? points;

  Color colorIn(ThemeSpec tokens) =>
      tokens.series[colorIndex % tokens.series.length];

  double get start => points.first.weight;
  double get current => points.last.weight;
  double get best =>
      points.map((p) => p.weight).reduce((a, b) => a > b ? a : b);
  double get maxNow => points.last.estimatedMax;
  double get gain => current - start;
}
