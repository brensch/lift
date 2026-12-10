import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../gen/workout/v1/settings.pbenum.dart';
import '../gen/workout/v1/workout.pbenum.dart' show EquipmentKind;
import '../gen/workout/v1/workout.pb.dart'
    show BodyWeightReading, GetExerciseProgressResponse;
import '../logic/exercises.dart';
import '../logic/utils.dart';
import '../logic/weight_units.dart';
import '../providers/body_weight_provider.dart';
import '../providers/settings_provider.dart';
import '../gen/copy.dart';
import '../services/workout_service.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import '../widgets/dialogs/body_weight_sheet.dart';
import '../widgets/exercise_picker.dart' show bodyPartColor;
import 'exercise_detail_screen.dart';
import 'reload_on_account_change.dart';
import 'open_loaded.dart';

/// Open Progress loaded ([openLoaded]).
Future<void> openProgress(BuildContext context) => openLoaded(
  context,
  '/progress',
  context.read<WorkoutServiceWrapper>().getExerciseProgress,
);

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

  // The table's filters and sort. The sort is null for the core's order
  // (most improved first).
  final _search = TextEditingController();
  String _query = '';
  BodyPart? _part;
  EquipmentKind? _equipment;
  bool? _gaining;
  _Col? _sortBy;
  bool _descending = true;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _filtering =>
      _query.trim().isNotEmpty ||
      _part != null ||
      _equipment != null ||
      _gaining != null;

  void _clearFilters() => setState(() {
    _search.clear();
    _query = '';
    _part = null;
    _equipment = null;
    _gaining = null;
  });

  /// [shown] through the filters, in the chosen order.
  List<_ExerciseProgress> _filtered(List<_ExerciseProgress> shown) {
    final q = _query.trim().toLowerCase();
    final out = shown.where((s) {
      final info = ExerciseCatalog.of(s.exercise);
      if (q.isNotEmpty &&
          !exerciseName(s.exercise).toLowerCase().contains(q) &&
          !exerciseShortName(s.exercise).toLowerCase().contains(q)) {
        return false;
      }
      if (_part != null && !(info?.bodyParts.contains(_part) ?? false)) {
        return false;
      }
      if (_equipment != null && info?.equipment != _equipment) return false;
      if (_gaining != null && (s.gain > 0) != _gaining) return false;
      return true;
    }).toList();
    final by = _sortBy;
    if (by == null) return out;
    int compare(_ExerciseProgress a, _ExerciseProgress b) => switch (by) {
      _Col.lift => exerciseShortName(
        a.exercise,
      ).toLowerCase().compareTo(exerciseShortName(b.exercise).toLowerCase()),
      _Col.now => a.current.compareTo(b.current),
      _Col.gain => a.gain.compareTo(b.gain),
      _Col.max => a.maxNow.compareTo(b.maxNow),
      _Col.best => a.best.compareTo(b.best),
      _Col.last => a.lastDone.compareTo(b.lastDone),
    };
    out.sort((a, b) => _descending ? compare(b, a) : compare(a, b));
    return out;
  }

  /// A tap on a column: sort by it (names A to Z, numbers and dates
  /// highest and latest first), or reverse it if it already is.
  void _sortOn(_Col col) => setState(() {
    if (_sortBy == col) {
      _descending = !_descending;
    } else {
      _sortBy = col;
      _descending = col != _Col.lift;
    }
  });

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
    final rows = _filtered(shown);
    // The body weight's chart spans the window, or for all time from the
    // first lift shown (or weight, if that came first).
    final firsts = [
      for (final s in shown) s.points.first.date,
      ?_firstWeighed(bodyWeight),
    ];
    final (:from, :to) = chartSpan(
      _windowIdx,
      firsts.isEmpty ? null : firsts.reduce((a, b) => a.isBefore(b) ? a : b),
    );
    final t = context.tokens;

    Widget note(String text) => Padding(
      padding: const EdgeInsets.only(top: 40),
      child: Center(
        child: Text(
          text,
          style: TextStyle(color: cs.tertiary, fontSize: t.size.body),
        ),
      ),
    );

    return scaffold(
      LayoutBuilder(
        builder: (context, box) {
          // Best only where there is room for it beside the rest.
          final cols = [
            for (final c in _Col.values)
              if (c != _Col.best || box.maxWidth >= 390) c,
          ];
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: FlatSection(
                  child: _SummaryHeader(
                    workoutCount: _workoutCount,
                    totalVolume: _totalVolume,
                    since: _since,
                    unit: unit,
                    cs: cs,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: FlatTabs(
                  labels: [for (final w in chartWindows) w.label],
                  selected: _windowIdx,
                  onSelect: (i) => setState(() => _windowIdx = i),
                ),
              ),
              SliverToBoxAdapter(
                child: _BodyWeightCard(
                  bodyWeight: bodyWeight,
                  unit: unit,
                  cs: cs,
                  from: from,
                  to: to,
                ),
              ),
              SliverToBoxAdapter(child: _searchLine(context)),
              SliverToBoxAdapter(
                child: FlatScrollTabs(
                  key: const ValueKey('progress-parts'),
                  labels: [
                    copy.progress.all,
                    for (final part in BodyPart.values) bodyPartLabels[part]!,
                  ],
                  colors: [
                    t.text,
                    for (final part in BodyPart.values)
                      bodyPartColor(context, part),
                  ],
                  selected: _part == null ? 0 : _part!.index + 1,
                  onSelect: (i) => setState(
                    () => _part = i == null || i == 0
                        ? null
                        : BodyPart.values[i - 1],
                  ),
                  toggles: true,
                ),
              ),
              SliverToBoxAdapter(
                child: _FilterChips(
                  equipment: _equipment,
                  gaining: _gaining,
                  onEquipment: (e) =>
                      setState(() => _equipment = _equipment == e ? null : e),
                  onGaining: (g) =>
                      setState(() => _gaining = _gaining == g ? null : g),
                ),
              ),
              SliverToBoxAdapter(
                child: _CountLine(
                  shown: rows.length,
                  total: shown.length,
                  onClear: _filtering ? _clearFilters : null,
                ),
              ),
              if (shown.isEmpty)
                SliverToBoxAdapter(
                  child: note(
                    copy.progress.noneInSpan.replaceAll(
                      '{span}',
                      chartWindows[_windowIdx].label,
                    ),
                  ),
                )
              else ...[
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _HeaderDelegate(
                    cols: cols,
                    sortBy: _sortBy,
                    descending: _descending,
                    onSort: _sortOn,
                    background: Theme.of(context).scaffoldBackgroundColor,
                  ),
                ),
                if (rows.isEmpty)
                  SliverToBoxAdapter(child: note(copy.progress.noneMatch))
                else
                  SliverList.builder(
                    itemCount: rows.length,
                    itemBuilder: (context, i) => _LiftRow(
                      // Keyed: a filter that drops a lift doesn't hand its
                      // row to the next one.
                      key: ValueKey(rows[i].exercise),
                      series: rows[i],
                      cols: cols,
                      unit: unit,
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ],
          );
        },
      ),
    );
  }

  /// The search line: full width, hairlines above and below, a cross to
  /// empty it once something is typed.
  Widget _searchLine(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(
        top: BorderSide(color: context.tokens.hairline),
        bottom: BorderSide(color: context.tokens.hairline),
      ),
    ),
    child: TextField(
      key: const ValueKey('progress-search'),
      controller: _search,
      onChanged: (v) => setState(() => _query = v),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: copy.progress.searchHint,
        prefixIcon: const Icon(AppIcons.search, size: 20),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                icon: const Icon(AppIcons.close, size: 18),
                onPressed: () => setState(() {
                  _search.clear();
                  _query = '';
                }),
              ),
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        filled: false,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
      ),
    ),
  );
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

/// The lifts table's columns, left to right: what a header tap sorts by.
enum _Col { lift, now, gain, max, best, last }

/// A number column's width; the lift's name takes what is left.
const _colWidth = {
  _Col.now: 48.0,
  _Col.gain: 48.0,
  _Col.max: 44.0,
  _Col.best: 44.0,
  _Col.last: 40.0,
};

/// The trend's width, between the name and the numbers.
const _sparkWidth = 40.0;
const _rowHeight = 40.0;
const _headerHeight = 32.0;

String _colLabel(_Col c) => switch (c) {
  _Col.lift => copy.progress.colLift,
  _Col.now => copy.progress.colNow,
  _Col.gain => copy.progress.colGain,
  _Col.max => copy.progress.max,
  _Col.best => copy.progress.best,
  _Col.last => copy.progress.colLast,
};

/// How long ago [d] was, short enough for the Last column.
String _age(DateTime d) {
  final days = calendarDaysBetween(d, DateTime.now());
  final p = copy.progress;
  String n(String s, int v) => s.replaceAll('{n}', '$v');
  if (days <= 0) return p.ageToday;
  if (days < 14) return n(p.ageDays, days);
  if (days < 60) return n(p.ageWeeks, days ~/ 7);
  if (days < 365) return n(p.ageMonths, days ~/ 30);
  return n(p.ageYears, days ~/ 365);
}

/// The column headings, pinned over the rows as they scroll: a tap sorts
/// by one, the sorted one in ink with a caret for its direction.
class _HeaderDelegate extends SliverPersistentHeaderDelegate {
  final List<_Col> cols;
  final _Col? sortBy;
  final bool descending;
  final ValueChanged<_Col> onSort;
  final Color background;
  _HeaderDelegate({
    required this.cols,
    required this.sortBy,
    required this.descending,
    required this.onSort,
    required this.background,
  });

  @override
  double get minExtent => _headerHeight;
  @override
  double get maxExtent => _headerHeight;

  @override
  bool shouldRebuild(_HeaderDelegate old) =>
      old.cols.length != cols.length ||
      old.sortBy != sortBy ||
      old.descending != descending ||
      old.background != background;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final t = context.tokens;
    Widget head(_Col c) {
      final on = c == sortBy;
      final label = Text(
        _colLabel(c),
        maxLines: 1,
        style: TextStyle(
          fontSize: t.size.caption,
          fontWeight: t.weight.heavy,
          color: on ? t.text : t.muted,
        ),
      );
      final caret = Icon(
        descending ? AppIcons.expandDown : AppIcons.expandUp,
        size: 12,
        color: on ? t.text : Colors.transparent,
      );
      final number = c != _Col.lift;
      return GestureDetector(
        key: ValueKey('progress-sort-${c.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onSort(c),
        child: SizedBox(
          height: _headerHeight,
          child: Row(
            mainAxisAlignment: number
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            children: number ? [caret, label] : [label, caret],
          ),
        ),
      );
    }

    return Container(
      color: background,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: t.hairline)),
        ),
        child: Row(
          children: [
            for (final c in cols)
              if (c == _Col.lift) ...[
                Expanded(child: head(c)),
                const SizedBox(width: _sparkWidth),
              ] else
                SizedBox(width: _colWidth[c], child: head(c)),
          ],
        ),
      ),
    );
  }
}

/// One lift: its short name, its trend over the span, then the columns.
/// A tap opens the lift.
class _LiftRow extends StatelessWidget {
  final _ExerciseProgress series;
  final List<_Col> cols;
  final WeightUnit unit;
  const _LiftRow({
    super.key,
    required this.series,
    required this.cols,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cs = Theme.of(context).colorScheme;
    final color = series.colorIn(t);
    final gain = series.gain;
    TextStyle mono(Color c, {bool heavy = false}) => t.mono(
      TextStyle(
        fontSize: t.size.small,
        fontWeight: heavy ? t.weight.heavy : t.weight.bold,
        color: c,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    Widget cell(_Col c) {
      final (text, style) = switch (c) {
        _Col.lift => ('', mono(cs.onSurface)),
        _Col.now => (
          formatWeight(series.current, unit),
          mono(color, heavy: true),
        ),
        _Col.gain => (
          gain == 0
              ? '–'
              : '${gain > 0 ? '+' : '−'}${formatWeight(gain.abs(), unit)}',
          mono(gain > 0 ? t.ready : cs.tertiary),
        ),
        _Col.max => (
          series.bodyweight
              ? '${series.maxNow.round()}'
              : formatWeight(series.maxNow, unit),
          mono(cs.onSurface),
        ),
        _Col.best => (formatWeight(series.best, unit), mono(cs.onSurface)),
        _Col.last => (_age(series.lastDone), mono(cs.tertiary)),
      };
      return SizedBox(
        width: _colWidth[c],
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.fade,
          textAlign: TextAlign.end,
          style: style,
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => openExercise(context, series.exercise),
        child: Container(
          height: _rowHeight,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: t.hairline)),
          ),
          child: Row(
            children: [
              for (final c in cols)
                if (c == _Col.lift) ...[
                  Expanded(
                    child: Text(
                      exerciseShortName(series.exercise),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: t.size.body,
                        fontWeight: t.weight.bold,
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: _sparkWidth,
                    height: 20,
                    child: CustomPaint(
                      painter: _Spark(points: series.points, color: color),
                    ),
                  ),
                ] else
                  cell(c),
            ],
          ),
        ),
      ),
    );
  }
}

/// A lift's top weights over the span as one thin line, the latest a dot:
/// its shape, not its numbers (the columns have those).
class _Spark extends CustomPainter {
  final List<_Point> points;
  final Color color;
  _Spark({required this.points, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final t0 = points.first.date.millisecondsSinceEpoch.toDouble();
    final t1 = points.last.date.millisecondsSinceEpoch.toDouble();
    var lo = points.first.weight, hi = lo;
    for (final p in points) {
      if (p.weight < lo) lo = p.weight;
      if (p.weight > hi) hi = p.weight;
    }
    const inset = 3.0;
    final w = size.width - 2 * inset, h = size.height - 2 * inset;
    Offset at(_Point p) => Offset(
      inset +
          (t1 == t0 ? w : w * (p.date.millisecondsSinceEpoch - t0) / (t1 - t0)),
      inset + (hi == lo ? h / 2 : h * (1 - (p.weight - lo) / (hi - lo))),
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
  bool shouldRepaint(_Spark old) =>
      old.color != color || !identical(old.points, points);
}

/// The equipment and the trend: one row of toggles, scrolling sideways.
/// A tap picks one, again lets it go; the two kinds combine.
class _FilterChips extends StatelessWidget {
  final EquipmentKind? equipment;
  final bool? gaining;
  final ValueChanged<EquipmentKind> onEquipment;
  final ValueChanged<bool> onGaining;
  const _FilterChips({
    required this.equipment,
    required this.gaining,
    required this.onEquipment,
    required this.onGaining,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final n = copy.exerciseEditor.equipmentNames;
    Widget chip(String key, String label, bool on, VoidCallback onTap) =>
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: GestureDetector(
            key: ValueKey('progress-filter-$key'),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: on ? t.text : Colors.transparent,
                borderRadius: t.brSm,
                border: Border.all(color: on ? t.text : t.hairline),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: t.size.small,
                  fontWeight: t.weight.bold,
                  color: on ? Theme.of(context).colorScheme.surface : t.muted,
                ),
              ),
            ),
          ),
        );
    final kinds = [
      (EquipmentKind.EQUIPMENT_KIND_BARBELL, 'barbell', n.barbell),
      (EquipmentKind.EQUIPMENT_KIND_DUMBBELL, 'dumbbell', n.dumbbell),
      (EquipmentKind.EQUIPMENT_KIND_MACHINE, 'machine', n.machine),
      (EquipmentKind.EQUIPMENT_KIND_CABLE, 'cable', n.cable),
      (EquipmentKind.EQUIPMENT_KIND_BODYWEIGHT, 'bodyweight', n.bodyweight),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 4),
      child: Row(
        children: [
          chip(
            'up',
            copy.progress.trendUp,
            gaining == true,
            () => onGaining(true),
          ),
          chip(
            'flat',
            copy.progress.trendFlat,
            gaining == false,
            () => onGaining(false),
          ),
          Container(
            width: 1,
            height: 20,
            margin: const EdgeInsets.only(right: 6),
            color: t.hairline,
          ),
          for (final (kind, key, label) in kinds)
            chip(key, label, equipment == kind, () => onEquipment(kind)),
        ],
      ),
    );
  }
}

/// How many lifts the filters leave of the span's, and a way to clear
/// them when any is on.
class _CountLine extends StatelessWidget {
  final int shown;
  final int total;
  final VoidCallback? onClear;
  const _CountLine({required this.shown, required this.total, this.onClear});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 4, 0),
      child: SizedBox(
        height: 36,
        child: Row(
          children: [
            Expanded(
              child: Text(
                copy.progress.showing
                    .replaceAll('{shown}', '$shown')
                    .replaceAll('{total}', '$total'),
                key: const ValueKey('progress-count'),
                style: TextStyle(fontSize: t.size.small, color: t.muted),
              ),
            ),
            if (onClear != null)
              TextButton(
                key: const ValueKey('progress-clear'),
                onPressed: onClear,
                child: Text(copy.progress.clear),
              ),
          ],
        ),
      ),
    );
  }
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

  /// When it was last done, whatever the span.
  DateTime get lastDone => history.last.date;
}
