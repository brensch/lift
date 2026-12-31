import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../services/app_logger.dart';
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
import '../widgets/common/filter_chips.dart';
import '../widgets/common/flat.dart';
import '../widgets/lift_guide.dart' show showLiftInfo;
import '../widgets/sort_table.dart';
import 'exercise_detail_screen.dart';
import 'reload_on_account_change.dart';
import 'open_loaded.dart';
import '../logic/clock.dart';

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
    final cutoff = Clock.now().subtract(Duration(days: days));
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
      AppLogger.instance.warn('Lifts', 'progress not read', error: e);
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

  /// Whether those not done in the span are listed too, under those that are.
  bool _everything = false;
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

  /// [shown], and with [_everything] on every other lift there is.
  List<_ExerciseProgress> _listed(List<_ExerciseProgress> shown) {
    if (!_everything) return shown;
    final there = {for (final s in shown) s.exercise};
    return [
      ...shown,
      for (final e in ExerciseCatalog.all)
        if (!there.contains(e.key))
          _ExerciseProgress(exercise: e.key, bodyweight: false, points: []),
    ];
  }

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
      if (_equipment != null && info?.shownAs != _equipment) return false;
      if (_gaining != null && (!s.done || (s.gain > 0) != _gaining)) {
        return false;
      }
      return true;
    }).toList();
    final by = _sortBy;
    int byName(_ExerciseProgress a, _ExerciseProgress b) => exerciseName(
      a.exercise,
    ).toLowerCase().compareTo(exerciseName(b.exercise).toLowerCase());
    int compare(_ExerciseProgress a, _ExerciseProgress b) => switch (by) {
      _Col.lift => byName(a, b),
      _Col.now => a.current.compareTo(b.current),
      _Col.max => a.maxNow.compareTo(b.maxNow),
      _Col.best => a.best.compareTo(b.best),
      _Col.last => a.lastDone.compareTo(b.lastDone),
    };
    out.sort((a, b) {
      if (by != _Col.lift) {
        // No numbers to go by: always under those that have them.
        if (a.done != b.done) return a.done ? -1 : 1;
        if (!a.done) return byName(a, b);
      }
      return _descending ? compare(b, a) : compare(a, b);
    });
    return out;
  }

  /// A tap on a column: sort by it (names A to Z, numbers highest and
  /// dates latest first), or reverse it if it already is.
  void _sortOn(String id) => setState(() {
    final col = _Col.values.byName(id);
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
    if (_series == null) {
      return scaffold(_EmptyState(cs: cs));
    }

    final none = _series!.isEmpty;
    final shown = _listed(_windowed(_series!));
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

    final columns = _columns();
    return scaffold(
      CustomScrollView(
        slivers: [
          if (!none) ...[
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
          ],
          SliverToBoxAdapter(child: _searchLine(context)),
          SliverToBoxAdapter(
            child: FlatScrollTabs(
              key: const ValueKey('lifts-parts'),
              labels: [
                copy.lifts.all,
                for (final part in BodyPart.values) bodyPartLabels[part]!,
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
              everything: _everything,
              onEverything: () => setState(() => _everything = !_everything),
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
          if (none && shown.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 40),
                child: _EmptyState(cs: cs),
              ),
            )
          else if (shown.isEmpty)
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
              delegate: SortTableHeader(
                columns: columns,
                sortBy: _sortBy.name,
                descending: _descending,
                onSort: _sortOn,
                background: Theme.of(context).scaffoldBackgroundColor,
                keyPrefix: 'lifts',
              ),
            ),
            if (rows.isEmpty)
              SliverToBoxAdapter(child: note(copy.lifts.noneMatch))
            else
              SliverList.builder(
                itemCount: rows.length,
                itemBuilder: (context, i) =>
                    _liftRow(context, rows[i], columns, unit),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ],
      ),
    );
  }

  /// The search line: full width, hairlines above and below, a cross to
  /// empty it once something is typed.
  // No line over it: the tabs above end in theirs.
  Widget _searchLine(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(border: RowLines(context.tokens.hairline)),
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
    // Large text puts what doesn't fit on a line of its own.
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 24,
      runSpacing: 8,
      children: [
        Wrap(
          spacing: 24,
          runSpacing: 8,
          children: [
            HeadStat('$workoutCount', copy.lifts.workouts),
            HeadStat(
              compactVolume(totalVolume, unit),
              copy.lifts.lifted.replaceAll('{unit}', weightUnitSuffix(unit)),
            ),
          ],
        ),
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

/// The columns as the table draws them: the weights fit four digits,
/// Last its three characters, and the name takes what is left.
List<SortColumn> _columns() => [
  for (final c in _Col.values)
    SortColumn(
      c.name,
      switch (c) {
        _Col.lift => copy.lifts.colLift,
        _Col.now => copy.lifts.colNow,
        _Col.max => copy.lifts.max,
        _Col.best => copy.lifts.best,
        _Col.last => copy.lifts.colLast,
      },
      width: switch (c) {
        _Col.lift => null,
        _Col.last => 40,
        _ => 46,
      },
    ),
];

/// One lift's row: its name, its trend over the span, then its numbers,
/// whole, in the user's unit. A tap opens the lift.
Widget _liftRow(
  BuildContext context,
  _ExerciseProgress series,
  List<SortColumn> columns,
  WeightUnit unit,
) {
  String whole(double pounds) =>
      '${displayWeightFromPounds(pounds, unit).round()}';
  return SortTableRow(
    // Keyed: a filter that drops a lift doesn't hand its row to the next.
    key: ValueKey(series.exercise),
    columns: columns,
    name: exerciseName(series.exercise),
    trend: [for (final p in series.points) (at: p.date, value: p.weight)],
    cells: !series.done
        ? const ['–', '–', '–', '–']
        : [
            whole(series.current),
            // A bodyweight lift's max is a rep count, not a weight.
            series.bodyweight
                ? '${series.maxNow.round()}'
                : whole(series.maxNow),
            whole(series.best),
            agoText(series.lastDone),
          ],
    // One with nothing done has no numbers to open: what it is.
    onTap: () => series.done
        ? openExercise(context, series.exercise)
        : showLiftInfo(context, series.exercise),
  );
}

/// The equipment and the trend: one row of toggles, scrolling sideways.
/// A tap picks one, again lets it go; the two kinds combine.
class _FilterChips extends StatelessWidget {
  final EquipmentKind? equipment;
  final bool? gaining;
  final ValueChanged<EquipmentKind> onEquipment;
  final ValueChanged<bool> onGaining;
  final bool everything;
  final VoidCallback onEverything;
  const _FilterChips({
    required this.equipment,
    required this.gaining,
    required this.onEquipment,
    required this.onGaining,
    required this.everything,
    required this.onEverything,
  });

  @override
  Widget build(BuildContext context) => FilterChips(
    children: [
      FilterChipBox(
        key: const ValueKey('lifts-filter-everything'),
        label: copy.lifts.allLifts,
        on: everything,
        onTap: onEverything,
      ),
      FilterChipBox(
        key: const ValueKey('lifts-filter-up'),
        label: copy.lifts.trendUp,
        on: gaining == true,
        onTap: () => onGaining(true),
      ),
      FilterChipBox(
        key: const ValueKey('lifts-filter-flat'),
        label: copy.lifts.trendFlat,
        on: gaining == false,
        onTap: () => onGaining(false),
      ),
      const FilterDivider(),
      ...equipmentChips(
        chosen: equipment,
        onTap: onEquipment,
        keyPrefix: 'lifts-filter',
      ),
    ],
  );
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

  /// Whether it was done in the span; without, it has no numbers.
  bool get done => points.isNotEmpty;

  double get start => points.first.weight;
  double get current => points.last.weight;
  double get best =>
      points.map((p) => p.weight).reduce((a, b) => a > b ? a : b);
  double get maxNow => points.last.estimatedMax;
  double get gain => current - start;

  /// When it was last done: the span's latest is the latest of all.
  DateTime get lastDone => points.last.date;
}
