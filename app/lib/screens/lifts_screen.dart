import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../gen/workout/v1/settings.pbenum.dart';
import '../gen/workout/v1/workout.pbenum.dart' show EquipmentKind;
import '../gen/workout/v1/workout.pb.dart' show GetExerciseProgressResponse;
import '../logic/exercises.dart';
import '../logic/utils.dart';
import '../logic/weight_units.dart';
import '../providers/settings_provider.dart';
import '../gen/copy.dart';
import '../services/workout_service.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import '../widgets/exercise_picker.dart' show bodyPartColor;
import 'exercise_detail_screen.dart';
import 'reload_on_account_change.dart';
import 'open_loaded.dart';

/// Open Lifts loaded ([openLoaded]).
Future<void> openLifts(BuildContext context) => openLoaded(
  context,
  '/lifts',
  context.read<WorkoutServiceWrapper>().getExerciseProgress,
);

class LiftsScreen extends StatefulWidget {
  /// Already loaded ([openLifts]): shown from the first frame.
  final GetExerciseProgressResponse? loaded;

  const LiftsScreen({super.key, this.loaded});

  @override
  State<LiftsScreen> createState() => _LiftsScreenState();
}

class _LiftsScreenState extends State<LiftsScreen> with ReloadOnAccountChange {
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
  void reload() => _loadData();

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
    for (final ep in resp.exercises) {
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
        ),
      );
    }
    _series = series;
    _workoutCount = resp.workoutCount;
    _totalVolume = resp.totalVolume;
    _since = DateTime.fromMillisecondsSinceEpoch(resp.sinceMs.toInt());
    _isLoading = false;
  }

  // The table's filters and sort: last done, latest first, to begin with.
  final _search = TextEditingController();
  String _query = '';
  BodyPart? _part;
  EquipmentKind? _equipment;
  bool? _gaining;
  _Col _sortBy = _Col.last;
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
    int compare(_ExerciseProgress a, _ExerciseProgress b) => switch (by) {
      _Col.lift => exerciseName(
        a.exercise,
      ).toLowerCase().compareTo(exerciseName(b.exercise).toLowerCase()),
      _Col.now => a.current.compareTo(b.current),
      _Col.max => a.maxNow.compareTo(b.maxNow),
      _Col.best => a.best.compareTo(b.best),
      _Col.last => a.lastDone.compareTo(b.lastDone),
    };
    out.sort((a, b) => _descending ? compare(b, a) : compare(a, b));
    return out;
  }

  /// A tap on a column: sort by it (names A to Z, numbers highest and
  /// dates latest first), or reverse it if it already is.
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

    Widget scaffold(Widget body) => Scaffold(
      appBar: AppBar(title: PageTitle(copy.lifts.title)),
      body: body,
    );

    if (_isLoading) {
      return scaffold(const Center(child: CircularProgressIndicator()));
    }
    if (_series == null || _series!.isEmpty) {
      return scaffold(_EmptyState(cs: cs));
    }

    final shown = _windowed(_series!);
    final rows = _filtered(shown);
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

    const cols = _Col.values;
    return scaffold(
      CustomScrollView(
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
          SliverToBoxAdapter(child: _searchLine(context)),
          SliverToBoxAdapter(
            child: FlatScrollTabs(
              key: const ValueKey('lifts-parts'),
              labels: [
                copy.lifts.all,
                for (final part in BodyPart.values) bodyPartLabels[part]!,
              ],
              colors: [
                t.text,
                for (final part in BodyPart.values)
                  bodyPartColor(context, part),
              ],
              selected: _part == null ? 0 : _part!.index + 1,
              onSelect: (i) => setState(
                () =>
                    _part = i == null || i == 0 ? null : BodyPart.values[i - 1],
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
                copy.lifts.noneInSpan.replaceAll(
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
              SliverToBoxAdapter(child: note(copy.lifts.noneMatch))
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
      key: const ValueKey('lifts-search'),
      controller: _search,
      onChanged: (v) => setState(() => _query = v),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: copy.lifts.searchHint,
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
        HeadStat('$workoutCount', copy.lifts.workouts),
        const SizedBox(width: 24),
        HeadStat(
          compactVolume(totalVolume, unit),
          copy.lifts.lifted.replaceAll('{unit}', weightUnitSuffix(unit)),
        ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Text(
            copy.lifts.since.replaceAll('{date}', shortDate(since)),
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
enum _Col { lift, now, max, best, last }

/// A column's width: the weights' fit four digits, Last its three
/// characters; the lift's name takes what is left.
double _colWidth(_Col c) => c == _Col.last ? 40 : 46;

/// The trend's width, between the name and the numbers, with a gap before
/// it so a long name's ellipsis doesn't touch it.
const _sparkWidth = 36.0;
const _sparkGap = 8.0;
const _rowHeight = 40.0;
const _headerHeight = 32.0;

/// How long ago [d] was, in at most three characters: 16h, 23d, 6w, 8m,
/// 4y.
String _ago(DateTime d) {
  final p = copy.lifts;
  final since = DateTime.now().difference(d);
  final days = since.inDays;
  String n(String s, int v) => s.replaceAll('{n}', '$v');
  if (days < 1) return n(p.agoHours, since.inHours.clamp(0, 23));
  if (days < 30) return n(p.agoDays, days);
  if (days < 91) return n(p.agoWeeks, days ~/ 7);
  if (days < 365) return n(p.agoMonths, days ~/ 30);
  return n(p.agoYears, (days ~/ 365).clamp(1, 99));
}

String _colLabel(_Col c) => switch (c) {
  _Col.lift => copy.lifts.colLift,
  _Col.now => copy.lifts.colNow,
  _Col.max => copy.lifts.max,
  _Col.best => copy.lifts.best,
  _Col.last => copy.lifts.colLast,
};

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
        key: ValueKey('lifts-sort-${c.name}'),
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
                const SizedBox(width: _sparkGap + _sparkWidth),
              ] else
                SizedBox(width: _colWidth(c), child: head(c)),
          ],
        ),
      ),
    );
  }
}

/// One lift: its name, its trend over the span, then the columns.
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
    // One style for every cell: the body font, digits all one width so
    // the columns line up, in ink.
    final style = TextStyle(
      fontSize: t.size.body,
      fontWeight: t.weight.regular,
      color: t.text,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    // Whole numbers in the user's unit: no decimals on this page.
    String whole(double pounds) =>
        '${displayWeightFromPounds(pounds, unit).round()}';
    Widget cell(_Col c) => SizedBox(
      width: _colWidth(c),
      child: Text(
        switch (c) {
          _Col.lift => '',
          _Col.now => whole(series.current),
          // A bodyweight lift's max is a rep count, not a weight.
          _Col.max =>
            series.bodyweight
                ? '${series.maxNow.round()}'
                : whole(series.maxNow),
          _Col.best => whole(series.best),
          _Col.last => _ago(series.lastDone),
        },
        maxLines: 1,
        softWrap: false,
        textAlign: TextAlign.end,
        style: style,
      ),
    );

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
                      exerciseName(series.exercise),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                  const SizedBox(width: _sparkGap),
                  SizedBox(
                    width: _sparkWidth,
                    height: 20,
                    child: CustomPaint(
                      painter: _Spark(points: series.points, color: t.muted),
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
            key: ValueKey('lifts-filter-$key'),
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
            copy.lifts.trendUp,
            gaining == true,
            () => onGaining(true),
          ),
          chip(
            'flat',
            copy.lifts.trendFlat,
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
                copy.lifts.showing
                    .replaceAll('{shown}', '$shown')
                    .replaceAll('{total}', '$total'),
                key: const ValueKey('lifts-count'),
                style: TextStyle(fontSize: t.size.small, color: t.muted),
              ),
            ),
            if (onClear != null)
              TextButton(
                key: const ValueKey('lifts-clear'),
                onPressed: onClear,
                child: Text(copy.lifts.clear),
              ),
          ],
        ),
      ),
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
          copy.lifts.empty,
          style: TextStyle(
            color: cs.onSurface,
            fontWeight: context.tokens.weight.heavy,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          copy.lifts.emptyBody,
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
  _ExerciseProgress({
    required this.exercise,
    required this.bodyweight,
    required this.points,
  });

  double get start => points.first.weight;
  double get current => points.last.weight;
  double get best =>
      points.map((p) => p.weight).reduce((a, b) => a > b ? a : b);
  double get maxNow => points.last.estimatedMax;
  double get gain => current - start;

  /// When it was last done: the span's latest is the latest of all.
  DateTime get lastDone => points.last.date;
}
