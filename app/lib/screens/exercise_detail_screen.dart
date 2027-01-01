import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/app_logger.dart';
import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/exercises.dart';
import '../logic/plan_text.dart';
import '../logic/utils.dart';
import '../logic/weight_units.dart';
import '../providers/settings_provider.dart';
import '../services/workout_service.dart';
import '../widgets/common/flat.dart';
import '../theme/app_icons.dart';
import 'program/exercise_edit_screen.dart';
import '../theme/theme_spec.dart';
import 'reload_on_account_change.dart';
import 'exercise_log_screen.dart';
import 'open_loaded.dart';
import '../widgets/lift_guide.dart';
import '../logic/clock.dart';
import 'exercise_sessions.dart';
import 'exercise_trend_chart.dart';
import 'exercise_records.dart';

/// One lift, in depth: tap a row on Lifts to see its history over the
/// span picked — the estimated max after each session with the heaviest set
/// under it, the totals, the records and when they happened, and every
/// session by month. Lifts shows the trend across lifts; this is the
/// drill-down for a single one.
class ExerciseDetailScreen extends StatefulWidget {
  final String exercise;

  /// Every lift's progress, loaded before the page opened (see
  /// [openExercise]): the page shows it from the first frame.
  final GetExerciseProgressResponse? loaded;

  const ExerciseDetailScreen({super.key, required this.exercise, this.loaded});

  @override
  State<ExerciseDetailScreen> createState() => _ExerciseDetailScreenState();
}

/// Open a lift's page loaded ([openLoaded]).
Future<void> openExercise(BuildContext context, String exercise) => openLoaded(
  context,
  '/exercise/$exercise',
  context.read<WorkoutServiceWrapper>().getExerciseProgress,
);

/// The least the chart zooms in to.
const _shortestSpan = Duration(days: 7);

class _ExerciseDetailScreenState extends State<ExerciseDetailScreen>
    with ReloadOnAccountChange {
  List<LiftSession>? _sessions;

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

  double _gestureAt = 0;

  /// The session under a finger on the chart. Only the scanline's layer
  /// listens, so a finger's move repaints that and nothing else.
  final _scan = ValueNotifier<LiftSession?>(null);

  /// Fingers on the chart, where the one scanning went down, and whether
  /// it turned out to be scrolling the page.
  int _pointers = 0;
  Offset _scanFrom = Offset.zero;
  bool _scrolling = false;

  @override
  void initState() {
    super.initState();
    final loaded = widget.loaded;
    if (loaded == null) {
      _load();
    } else {
      _show(loaded);
    }
  }

  @override
  void dispose() {
    _scan.dispose();
    super.dispose();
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
      if (!mounted) return;
      setState(() => _show(resp));
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      AppLogger.instance.warn('Lifts', 'lift not read', error: e);
    }
  }

  /// This lift's sessions from [resp] (every lift's progress).
  void _show(GetExerciseProgressResponse resp) {
    final ep = resp.exercises.firstWhere(
      (e) => e.exercise == widget.exercise,
      orElse: () => ExerciseProgress(),
    );
    final sessions = ep.points
        .map(
          (p) => LiftSession(
            date: DateTime.fromMillisecondsSinceEpoch(p.dateMs.toInt()),
            topWeight: p.topWeight,
            topReps: p.topReps,
            estimatedMax: p.estimatedMax,
            volume: p.volume,
            sets: p.sets,
          ),
        )
        .toList();
    fitMax(sessions);
    _sessions = sessions;
    _bodyweight = ep.bodyweight;
    _isLoading = false;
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
    final t = context.tokens;
    // The program's words on it: below the numbers, not above them. What
    // a set counts for is in its info page.
    final about = <Widget>[
      if (description.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Text(
            description,
            style: TextStyle(fontSize: t.size.body, color: t.muted),
          ),
        ),
    ];

    // Every session and every note, on a page of their own: a line over
    // it as under it, set apart from what comes before.
    // Under the records, at the right: a button its own size, with the
    // workout's note icon after its word.
    final log = Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Align(
        alignment: Alignment.centerRight,
        child: OutlinedButton.icon(
          key: const Key('exercise-log'),
          onPressed: () => openExerciseLog(context, widget.exercise),
          iconAlignment: IconAlignment.end,
          // Even on both sides: the icon'd button's own padding is wider at
          // the end, for an icon at the start.
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 16),
          ),
          icon: const Icon(AppIcons.note),
          label: Text(copy.exerciseLog.row),
        ),
      ),
    );

    Widget scaffold(Widget body) => Scaffold(
      appBar: AppBar(
        title: PageTitle(name),
        actions: [
          if (hasLiftInfo(widget.exercise))
            IconButton(
              key: const Key('exercise-info'),
              tooltip: copy.liftInfo.open,
              icon: const Icon(AppIcons.info),
              onPressed: () => showLiftInfo(context, widget.exercise),
            ),
          if (lift != null)
            IconButton(
              tooltip: copy.exerciseEditor.editButton,
              icon: const Icon(AppIcons.edit),
              onPressed: () async {
                await editExercise(context, exerciseKey: widget.exercise);
                if (!context.mounted) return;
                // Taken away: there is no page of it.
                if (MuscleCatalog.small &&
                    ExerciseCatalog.all.every(
                      (e) => e.key != widget.exercise,
                    )) {
                  return Navigator.pop(context);
                }
                setState(() {});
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
        Column(
          children: [
            Expanded(child: empty),
            log,
            ...about,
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

    // The chart's lines: the heaviest set solid ink, the estimated max
    // quieter, fitted to it.
    final liftedColor = t.text;
    final maxColor = t.outline;
    final header = <Widget>[
      // Headline: the heaviest set last time, and on the right the
      // estimated max now, in the chart's colours.
      FlatSection(
        // Large text puts the second under the first.
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 24,
          runSpacing: 12,
          children: [
            HeadStat(
              bodyweight
                  ? copy.exercise.reps.replaceAll(
                      '{n}',
                      '${sessions.last.topReps}',
                    )
                  : formatWeight(current, unit, includeUnit: true),
              copy.exercise.heaviestLastTime,
              size: context.tokens.size.headlineLg,
              color: liftedColor,
            ),
            HeadStat(
              maxText(maxNow, unit, bodyweight: bodyweight),
              copy.exercise.estimatedMax,
              size: context.tokens.size.headlineLg,
              color: maxColor,
              end: true,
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
          height: 150,
          child: LayoutBuilder(
            builder: (context, constraints) {
              // The session nearest the finger at `x`, within the span.
              void scan(double x) {
                if (inSpan.isEmpty) return;
                final at = from.add(
                  to.difference(from) *
                      TrendChart.across(x, constraints.maxWidth),
                );
                final nearest = inSpan.reduce(
                  (a, b) =>
                      a.date.difference(at).abs() <= b.date.difference(at).abs()
                      ? a
                      : b,
                );
                if (_scan.value != nearest) _scan.value = nearest;
              }

              // One finger scans, from the touch and as it moves, read from
              // the raw pointer so the line keeps up with it; it goes when
              // the finger lifts, or when the finger sets off up or down
              // (the page scrolls). Two fingers move the chart: pinch to
              // zoom, both across to pan.
              return Listener(
                onPointerDown: (e) {
                  _pointers++;
                  if (_pointers == 1) {
                    _scanFrom = e.localPosition;
                    _scrolling = false;
                    scan(e.localPosition.dx);
                  } else {
                    _scan.value = null;
                  }
                },
                onPointerMove: (e) {
                  if (_pointers != 1 || _scrolling || _gestureSpan != null) {
                    return;
                  }
                  final moved = e.localPosition - _scanFrom;
                  if (moved.dx.abs() < 12 && moved.dy.abs() > 12) {
                    _scrolling = true;
                    _scan.value = null;
                    return;
                  }
                  scan(e.localPosition.dx);
                },
                onPointerUp: (_) => _pointerLifted(),
                onPointerCancel: (_) => _pointerLifted(),
                child: GestureDetector(
                  onScaleUpdate: (d) {
                    if (d.pointerCount < 2) return;
                    if (_gestureSpan == null) {
                      _scan.value = null;
                      _gestureBegan(
                        d.localFocalPoint.dx,
                        constraints.maxWidth,
                        (from: from, to: to),
                      );
                    }
                    _gestureMoved(
                      d.localFocalPoint.dx,
                      d.horizontalScale,
                      constraints.maxWidth,
                      sessions.first.date,
                    );
                  },
                  onScaleEnd: (_) => setState(() => _gestureSpan = null),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: TrendChart(
                          sessions: sessions,
                          inSpan: inSpan,
                          from: from,
                          to: to,
                          animate: _gestureSpan == null,
                          bodyweight: bodyweight,
                          unit: unit,
                          maxColor: maxColor,
                          liftedColor: liftedColor,
                          cs: cs,
                        ),
                      ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: ValueListenableBuilder<LiftSession?>(
                            valueListenable: _scan,
                            builder: (context, scanned, _) => scanned == null
                                ? const SizedBox.shrink()
                                : ScanOverlay(
                                    session: scanned,
                                    // Where the line is across, 0 to 1.
                                    at:
                                        scanned.date
                                            .difference(from)
                                            .inMinutes /
                                        to.difference(from).inMinutes,
                                    range: TrendChart.range(
                                      sessions,
                                      inSpan,
                                      bodyweight,
                                    ),
                                    bodyweight: bodyweight,
                                    unit: unit,
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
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
          child: Wrap(
            spacing: 18,
            runSpacing: 8,
            children: [
              _footStat(copy.exercise.sessions, '${inSpan.length}', cs),
              _footStat(copy.exercise.totalSets, '$totalSets', cs),
              _footStat(
                copy.exercise.volume,
                '${compactVolume(totalVolume, unit)} $suffix',
                cs,
              ),
            ],
          ),
        ),
        ExerciseRecords(
          sessions: inSpan,
          last: sessions.last,
          from: from,
          to: to,
          bodyweight: bodyweight,
          unit: unit,
        ),
      ],
      log,
      // What it trains and how to do it, under the numbers.
      ...about,
    ];

    return scaffold(
      ListView(padding: const EdgeInsets.only(bottom: 24), children: header),
    );
  }

  /// A finger left the chart: with the last one, the scanline goes.
  void _pointerLifted() {
    _pointers = max(0, _pointers - 1);
    if (_pointers == 0) _scan.value = null;
  }

  /// A pan or pinch on the chart begins: from the span showing, with the
  /// finger at `x` across a chart `width` wide.
  void _gestureBegan(
    double x,
    double width,
    ({DateTime from, DateTime to}) span,
  ) {
    _gestureSpan = span;
    _gestureAt = TrendChart.across(x, width);
  }

  /// The finger moved to `x` and the pinch is at `scale`: the date that was
  /// under the finger stays under it, the span narrowing as the fingers
  /// spread. Kept from a week up to the whole history, within it.
  void _gestureMoved(double x, double scale, double width, DateTime first) {
    final start = _gestureSpan;
    if (start == null) return;
    final now = Clock.now();
    final longest = now.difference(first) + const Duration(days: 7);
    final startMs = start.to.difference(start.from).inMilliseconds;
    final spanMs = (startMs / scale).clamp(
      _shortestSpan.inMilliseconds.toDouble(),
      longest.inMilliseconds.toDouble(),
    );
    final anchor = start.from.millisecondsSinceEpoch + _gestureAt * startMs;
    var fromMs = anchor - TrendChart.across(x, width) * spanMs;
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
        style: context.tokens.mono(
          TextStyle(
            fontWeight: context.tokens.weight.heavy,
            fontSize: context.tokens.size.body,
          ),
        ),
      ),
    ],
  );
}
