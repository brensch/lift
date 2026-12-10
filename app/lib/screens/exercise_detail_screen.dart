import 'dart:math';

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
import 'completed_workout_screen.dart';
import 'exercise_notes_screen.dart';
import 'open_loaded.dart';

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

  double _gestureAt = 0;

  /// The session under a finger on the chart. Only the scanline's layer
  /// listens, so a finger's move repaints that and nothing else.
  final _scan = ValueNotifier<_Session?>(null);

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
      debugPrint('Error loading exercise detail: $e');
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
    _fitMax(sessions);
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
    // What one working set counts for each muscle it trains, as pills,
    // then the program's words on it: below the numbers, not above them.
    final shares = lift?.weights ?? const <MuscleShare>[];
    final about = <Widget>[
      if (shares.isNotEmpty) ...[
        FlatHeading(copy.exerciseEditor.countsHeading),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final w in shares)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: t.brSm,
                    border: Border.all(color: t.hairline),
                  ),
                  child: Text.rich(
                    TextSpan(
                      text: muscleName(w.muscle),
                      children: [
                        TextSpan(
                          text: '  ${shareText(w.sets)}',
                          style: TextStyle(color: t.muted),
                        ),
                      ],
                    ),
                    style: TextStyle(
                      fontSize: t.size.small,
                      fontWeight: t.weight.bold,
                      color: t.text,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
      if (description.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Text(
            description,
            style: TextStyle(fontSize: t.size.body, color: t.muted),
          ),
        ),
    ];

    // Every note written on its sets, on a page of their own.
    final notes = FlatRow(
      icon: AppIcons.note,
      label: copy.workoutNotes.allNotes,
      onTap: () => openExerciseNotes(context, widget.exercise),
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
        Column(
          children: [
            Expanded(child: empty),
            ...about,
            notes,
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
    final maxColor = t.muted;
    final header = <Widget>[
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
              color: maxColor,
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
              color: liftedColor,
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
                      _TrendChart.across(x, constraints.maxWidth),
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
                        child: _TrendChart(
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
                          child: ValueListenableBuilder<_Session?>(
                            valueListenable: _scan,
                            builder: (context, scanned, _) => scanned == null
                                ? const SizedBox.shrink()
                                : _ScanOverlay(
                                    session: scanned,
                                    // Where the line is across, 0 to 1.
                                    at:
                                        scanned.date
                                            .difference(from)
                                            .inMinutes /
                                        to.difference(from).inMinutes,
                                    range: _TrendChart.range(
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
      // What it trains, how to do it and its notes, under the numbers,
      // before every session.
      ...about,
      notes,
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
                : () => openPastWorkout(context, session.workoutId),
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

    // One line each: what it is and when, then the figure on the right,
    // so they all show without scrolling.
    final t = context.tokens;
    return Column(
      children: [
        for (final (label, value, color, date) in records)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: t.hairline)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: t.size.body,
                    fontWeight: t.weight.bold,
                    color: t.text,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    date ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: t.size.caption, color: t.muted),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  value,
                  style: t.mono(
                    TextStyle(
                      fontSize: t.size.body,
                      fontWeight: t.weight.heavy,
                      color: color ?? t.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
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

  /// The y axis: round lines a step apart around the span's sessions.
  static ({double minY, double maxY, double step}) range(
    List<_Session> sessions,
    List<_Session> inSpan,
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
class _ScanOverlay extends StatelessWidget {
  final _Session session;

  /// How far across the chart the line is, 0 to 1.
  final double at;

  /// The chart's y axis, to put the dots on its lines.
  final ({double minY, double maxY, double step}) range;
  final bool bodyweight;
  final WeightUnit unit;
  const _ScanOverlay({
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
              t.muted,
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
        final plot = constraints.maxWidth - _TrendChart._axisWidth;
        final x = _TrendChart._axisWidth + at.clamp(0.0, 1.0) * plot;
        final left = at < 0.5;
        final plotHeight = constraints.maxHeight - _TrendChart._datesHeight;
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
            if (session.fittedMax > 0) dot(session.fittedMax, t.muted),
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
              style: context.tokens.mono(
                TextStyle(
                  fontWeight: context.tokens.weight.heavy,
                  fontSize: context.tokens.size.body,
                ),
              ),
            ),
          ),
          Text.rich(
            context.tokens.figuresIn(
              copy.exercise.sessionLine
                  .replaceAll('{sets}', '${session.sets}')
                  .replaceAll(
                    '{volume}',
                    '${compactVolume(session.volume, unit)} $suffix',
                  ),
              TextStyle(
                color: cs.tertiary,
                fontSize: context.tokens.size.small,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// How far either side a session's neighbours count toward its fitted
/// max: a Gaussian in time, this many days to one standard deviation.
const _fitDays = 10.0;

/// Sets each session's [_Session.fittedMax]: the estimated maxes of the
/// sessions around it, weighted by how close in time they are (both
/// sides, so the line doesn't lag), never across a break.
void _fitMax(List<_Session> sessions) {
  final withMax = [
    for (final s in sessions)
      if (s.estimatedMax > 0) s,
  ];
  for (var i = 0; i < withMax.length; i++) {
    final at = withMax[i].date;
    var sum = 0.0;
    var weights = 0.0;
    void add(_Session s) {
      final days = s.date.difference(at).inHours / Duration.hoursPerDay;
      final w = exp(-0.5 * pow(days / _fitDays, 2));
      sum += w * s.estimatedMax;
      weights += w;
    }

    add(withMax[i]);
    // Outward each way, to a break or three deviations off.
    for (final step in const [-1, 1]) {
      for (var j = i + step; j >= 0 && j < withMax.length; j += step) {
        final near = withMax[j - step].date;
        final gap = withMax[j].date.difference(near).abs().inDays;
        final off = withMax[j].date.difference(at).abs().inDays;
        if (gap > _breakDays || off > 3 * _fitDays) break;
        add(withMax[j]);
      }
    }
    withMax[i].fittedMax = sum / weights;
  }
}

class _Session {
  final DateTime date;

  /// The workout it was in, which a tap on its row opens.
  final String workoutId;
  final double topWeight;
  final int topReps;
  final double estimatedMax;

  /// The estimated max smoothed over the sessions around it (see
  /// [_fitMax]): what the chart's trend line draws, so one light day or
  /// one good one doesn't swing it. 0 when [estimatedMax] is.
  double fittedMax = 0;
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
