/// The page the workout's clock opens: one clock at a time, chosen by the
/// tabs at its top, as big as the screen allows: the stage you're in (with
/// where the workout's time went), a stopwatch, and a countdown of your own.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/exercises.dart';
import '../../logic/session_state.dart';
import '../../logic/set_labels.dart';
import '../../logic/workout_timers.dart';
import '../../providers/settings_provider.dart';
import '../../providers/sound_provider.dart';
import '../../providers/workout_provider.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/participant_ticker.dart';

class WorkoutClockPage extends StatefulWidget {
  const WorkoutClockPage({super.key});

  @override
  State<WorkoutClockPage> createState() => _WorkoutClockPageState();
}

class _WorkoutClockPageState extends State<WorkoutClockPage> {
  /// The tab last looked at, kept for the next time the page opens.
  static int _lastTab = 0;

  @override
  void initState() {
    super.initState();
    final sound = context.read<SoundProvider>();
    WorkoutTimers.instance.ring = sound.playCurrentSound;
  }

  @override
  Widget build(BuildContext context) {
    final wp = context.watch<WorkoutProvider>();
    final timers = WorkoutTimers.instance;
    final c = copy.clockPage;
    return Scaffold(
      appBar: AppBar(title: PageTitle(c.title)),
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FlatScrollTabs(
              labels: [c.workout, c.stopwatch, c.countdown],
              selected: _lastTab,
              onSelect: (i) {
                if (i == null) return;
                FocusManager.instance.primaryFocus?.unfocus();
                setState(() => _lastTab = i);
              },
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: Listenable.merge([wp.clock, timers]),
                builder: (context, _) {
                  final now = DateTime.now();
                  return switch (_lastTab) {
                    0 => _StageTab(wp: wp, now: now),
                    1 => _StopwatchTab(timers: timers, now: now),
                    _ => _CountdownTab(timers: timers, now: now),
                  };
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What a timer shows at a moment: what it is, its time, and its colour.
typedef TimerReading = ({String label, String text, Color color});

typedef ReadTimer = TimerReading Function(BuildContext context, DateTime now);

/// What goes under a timer when it is fullscreen.
typedef BelowTimer = Widget Function(BuildContext context, DateTime now);

/// Over a tab's clock: what it is at the left (when it says more than the
/// tab does) and, at the right, the button that shows it fullscreen.
class _TimerHeader extends StatelessWidget {
  final String? label;
  final Color? color;
  final ReadTimer read;
  final BelowTimer? below;
  final WidgetBuilder? controls;

  const _TimerHeader({
    required this.read,
    this.label,
    this.color,
    this.below,
    this.controls,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(FlatSection.margin, 8, 4, 0),
      child: Row(
        children: [
          if (label != null) Text(label!, style: t.label(color: color)),
          const Spacer(),
          IconButton(
            tooltip: copy.clockPage.fullscreen,
            onPressed: () => openFullscreenTimer(
              context,
              read,
              below: below,
              controls: controls,
            ),
            icon: Icon(AppIcons.fullscreen, color: t.muted),
          ),
        ],
      ),
    );
  }
}

/// [read]'s timer alone over the whole screen, sideways.
void openFullscreenTimer(
  BuildContext context,
  ReadTimer read, {
  BelowTimer? below,
  WidgetBuilder? controls,
}) {
  FocusManager.instance.primaryFocus?.unfocus();
  Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: true,
      pageBuilder: (_, __, ___) =>
          FullscreenTimer(read: read, below: below, controls: controls),
    ),
  );
}

/// The set in hand: its lift, which of how many, and its weight and reps
/// ("Barbell Row · Set 1 of 3 · 80 lb × 5"). Null with none.
String? setInHand(BuildContext context, DateTime now) {
  final wp = context.read<WorkoutProvider>();
  final set = workoutVisualStatus(
    snapshot: wp.stateSnapshot,
    set: wp.doneTargetSet,
    completedSets: wp.completedSets,
    nowUnix: now.millisecondsSinceEpoch ~/ 1000,
    tokens: context.tokens,
  ).proposedSet;
  if (set == null) return null;
  final unit = context.read<SettingsProvider>().weightUnit;
  return [
    exerciseName(set.exercise),
    setLineFor(set, wp.proposedSets),
    setTextFor(set, unit),
  ].where((p) => p.isNotEmpty).join(' · ');
}

/// One timer and nothing else, sideways and over the whole screen as a
/// video goes fullscreen: the bars hidden, the phone turned, the set in
/// hand along its top, and its buttons (start, pause, reset) under it. Back,
/// a swipe across it, or the button in its corner brings the page back,
/// upright.
class FullscreenTimer extends StatefulWidget {
  final ReadTimer read;
  final BelowTimer? below;

  /// Its buttons, along the bottom; none when null.
  final WidgetBuilder? controls;

  const FullscreenTimer({
    super.key,
    required this.read,
    this.below,
    this.controls,
  });

  @override
  State<FullscreenTimer> createState() => _FullscreenTimerState();
}

class _FullscreenTimerState extends State<FullscreenTimer>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  /// Android shows its bars again as the screen turns: hidden once more
  /// whenever the window changes.
  @override
  void didChangeMetrics() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  /// How near an edge a back swipe starts, and how far in it must go.
  static const _edge = 40.0;
  static const _swipeIn = 60.0;
  double? _swipeFrom;
  double _swipeTo = 0;

  void _leave() {
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final wp = context.read<WorkoutProvider>();
    return Scaffold(
      backgroundColor: t.background,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // With the bars hidden, Android hands the app the first swipe in
        // from an edge (it only shows the bars): back, as the swipe meant.
        // Only a swipe that starts at an edge and goes a way in; a tap, or
        // a finger that wanders on the clock, leaves it be.
        onHorizontalDragStart: (d) {
          final width = MediaQuery.sizeOf(context).width;
          final x = d.globalPosition.dx;
          _swipeFrom = x < _edge || x > width - _edge ? x : null;
          _swipeTo = x;
        },
        onHorizontalDragUpdate: (d) => _swipeTo = d.globalPosition.dx,
        onHorizontalDragEnd: (_) {
          final from = _swipeFrom;
          _swipeFrom = null;
          if (from != null && (_swipeTo - from).abs() > _swipeIn) _leave();
        },
        child: ListenableBuilder(
          listenable: Listenable.merge([wp.clock, WorkoutTimers.instance]),
          builder: (context, _) {
            final now = DateTime.now();
            final r = widget.read(context, now);
            final below = widget.below;
            final controls = widget.controls;
            final set = setInHand(context, now);
            return Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(r.label, style: t.label(color: r.color)),
                      const SizedBox(width: 16),
                      if (set != null)
                        Expanded(
                          child: Text(
                            set,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                            style: t.label(color: t.text),
                          ),
                        )
                      else
                        const Spacer(),
                      IconButton(
                        tooltip: copy.clockPage.exitFullscreen,
                        onPressed: _leave,
                        icon: Icon(AppIcons.exitFullscreen, color: t.muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Center(child: _Huge(r.text, color: r.color)),
                  ),
                  if (below != null) ...[
                    const SizedBox(height: 12),
                    below(context, now),
                  ],
                  if (controls != null) ...[
                    const SizedBox(height: 12),
                    controls(context),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Minutes and seconds (hours too past the hour), for the big clocks.
String _clock(int seconds) => seconds >= 3600
    ? formatElapsedClock(seconds)
    : formatRestClock(max(0, seconds));

// Space Mono Bold's figures, in ems: every one is as wide, its ink
// standing from just under the baseline to its top, with a little room
// either side. From the font's own tables; where the baseline falls is
// asked of the laid-out text.
const _advance = 0.612;
const _inkAboveBaseline = 0.714;
const _inkBelowBaseline = 0.014;
const _bearingLeft = 0.04;
const _bearingRight = 0.028;
const _cursorGap = 0.06;
const _cursorWidth = 0.07;

/// [text] as big as the room it is given allows, the box around nothing
/// but its ink: the seconds you read from across the gym.
class _Huge extends StatelessWidget {
  final String text;
  final Color color;

  /// Sized as if it showed this (when [text] is shorter, or empty).
  final String? sizeAs;

  /// A cursor after the text: shown when true, its room kept (blinking)
  /// when false, none when null.
  final bool? cursor;

  const _Huge(this.text, {required this.color, this.sizeAs, this.cursor});

  static double _inkWidth(int chars) =>
      chars == 0 ? 0 : chars * _advance - _bearingLeft - _bearingRight;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final extra = cursor == null ? 0.0 : _cursorGap + _cursorWidth;
    const inkHeight = _inkAboveBaseline + _inkBelowBaseline;
    return LayoutBuilder(
      builder: (context, box) {
        final sized = max(text.length, (sizeAs ?? '').length);
        var size = box.maxWidth / (max(1, _inkWidth(sized)) + extra);
        if (box.hasBoundedHeight) size = min(size, box.maxHeight / inkHeight);
        final textWidth = _inkWidth(text.length) * size;
        final style = t.mono(
          TextStyle(
            fontSize: size,
            fontWeight: t.weight.bold,
            color: color,
            height: 1,
            // Said here, so the painter measuring it and the text drawn
            // (which would take the app's default) put the baseline alike.
            leadingDistribution: TextLeadingDistribution.even,
          ),
        );
        final painter = TextPainter(
          text: TextSpan(text: text.isEmpty ? '0' : text, style: style),
          textDirection: TextDirection.ltr,
          textScaler: TextScaler.noScaling,
          maxLines: 1,
        )..layout();
        final baseline = painter.computeDistanceToActualBaseline(
          TextBaseline.alphabetic,
        );
        painter.dispose();
        return SizedBox(
          width: textWidth + extra * size,
          height: inkHeight * size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (text.isNotEmpty)
                Positioned(
                  left: -_bearingLeft * size,
                  top: -(baseline - _inkAboveBaseline * size),
                  child: Text(
                    text,
                    maxLines: 1,
                    softWrap: false,
                    textScaler: TextScaler.noScaling,
                    style: style,
                  ),
                ),
              if (cursor == true)
                Positioned(
                  left: textWidth + (text.isEmpty ? 0 : _cursorGap * size),
                  top: 0,
                  bottom: 0,
                  width: _cursorWidth * size,
                  child: ColoredBox(color: t.primary),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// The big clock in the room under a tab's header.
Widget _bigClock(Widget huge) => Expanded(
  child: Padding(
    padding: const EdgeInsets.fromLTRB(
      FlatSection.margin,
      0,
      FlatSection.margin,
      16,
    ),
    child: Center(child: huge),
  ),
);

/// The stage you're in and its clock, then where the workout's time went.
class _StageTab extends StatelessWidget {
  final WorkoutProvider wp;
  final DateTime now;

  const _StageTab({required this.wp, required this.now});

  @override
  Widget build(BuildContext context) {
    final r = _stageReading(context, now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TimerHeader(
          label: r.label,
          color: r.color,
          read: _stageReading,
          below: (context, now) => breakdownBar(
            context,
            context.read<WorkoutProvider>(),
            now.millisecondsSinceEpoch ~/ 1000,
          ),
        ),
        _bigClock(_Huge(r.text, color: r.color)),
        breakdownBar(context, wp, now.millisecondsSinceEpoch ~/ 1000),
      ],
    );
  }
}

/// The stage you're in and its clock (the workout's time when it has none).
TimerReading _stageReading(BuildContext context, DateTime now) {
  final wp = context.read<WorkoutProvider>();
  final nowUnix = now.millisecondsSinceEpoch ~/ 1000;
  final stage = stageOf(wp.stateSnapshot, nowUnix);
  return (
    label: stage.label,
    text: stage.timer ?? _clock(_elapsed(wp, nowUnix)),
    color: stageColor(stage.state, context.tokens),
  );
}

int _elapsed(WorkoutProvider wp, int nowUnix) {
  final w = wp.workout;
  if (w == null || w.startTime.toInt() == 0) return 0;
  final end = w.endTime.toInt() > 0 ? w.endTime.toInt() : nowUnix;
  return max(0, end - w.startTime.toInt());
}

/// Lifting, resting and yapping so far, as the split bar: the summary's
/// sums between sets done, and the stretch running now added to its own.
Widget breakdownBar(BuildContext context, WorkoutProvider wp, int nowUnix) {
  final t = context.tokens;
  final summary = wp.summary;
  var lifting = summary?.liftingSeconds.toInt() ?? 0;
  var resting = summary?.restingSeconds.toInt() ?? 0;
  var yapping = summary?.yappingSeconds.toInt() ?? 0;
  final snapshot = wp.stateSnapshot;
  final mine = wp.completedSets.where((c) => c.workoutId == wp.workout?.id);
  final lastEnded = mine.isEmpty
      ? 0
      : mine.map((c) => c.endedAt.toInt()).reduce(max);
  final restEnd = snapshot?.restUntil.toInt() ?? 0;
  switch (stateAt(snapshot, nowUnix)) {
    case WorkoutState.WORKOUT_STATE_LIFTING:
      lifting += max(0, nowUnix - snapshot!.liftingStartedAt.toInt());
    case WorkoutState.WORKOUT_STATE_RESTING when lastEnded > 0:
      resting += max(0, nowUnix - lastEnded);
    case WorkoutState.WORKOUT_STATE_YAPPING when lastEnded > 0:
      resting += max(0, restEnd - lastEnded);
      yapping += max(0, nowUnix - restEnd);
    default:
  }
  return _SplitBar(
    parts: [
      (copy.workout.lifting, lifting, t.lifting),
      (copy.workout.resting, resting, t.resting),
      (copy.workout.yapping, yapping, t.yapping),
    ],
    workoutSeconds: _elapsed(wp, nowUnix),
  );
}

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

/// Widths for labels over a bar's parts: each part's share of [total], but
/// never narrower than its label needs ([least]), the room that takes
/// coming from the parts with room to spare.
List<double> labelWidths(
  List<double> shares,
  List<double> least,
  double total,
) {
  final sum = shares.fold(0.0, (a, b) => a + b);
  final want = [for (final s in shares) sum <= 0 ? 0.0 : total * s / sum];
  final need = least.fold(0.0, (a, b) => a + b);
  // Not even the labels fit: each its share of the room by its need.
  if (need >= total) return [for (final l in least) total * l / need];
  final widths = [for (var i = 0; i < want.length; i++) max(want[i], least[i])];
  var over = widths.fold(0.0, (a, b) => a + b) - total;
  // Take the excess from the parts above their least, in proportion to
  // what they have spare, until it fits.
  while (over > 0.01) {
    final spare = [
      for (var i = 0; i < widths.length; i++) max(0.0, widths[i] - least[i]),
    ];
    final spareSum = spare.fold(0.0, (a, b) => a + b);
    if (spareSum <= 0) break;
    final take = min(over, spareSum);
    for (var i = 0; i < widths.length; i++) {
      widths[i] -= take * spare[i] / spareSum;
    }
    over -= take;
  }
  return widths;
}

/// Lifting, resting and yapping as one thick bar from edge to edge of the
/// screen, each part as long as its share, and over each its name, percent
/// and time in its colour. A small part's
/// words take the room they need from the others rather than overlap.
class _SplitBar extends StatelessWidget {
  final List<(String, int, Color)> parts;

  /// The whole workout's time, on the labels' line at the right.
  final int workoutSeconds;

  const _SplitBar({required this.parts, required this.workoutSeconds});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final shown = parts.where((p) => p.$2 > 0).toList();
    final percents = wholePercents([for (final p in shown) p.$2]);
    TextStyle name(Color c) =>
        TextStyle(fontSize: t.size.body, fontWeight: t.weight.bold, color: c);
    final figure = t.mono(
      TextStyle(fontSize: t.size.small, fontWeight: t.weight.bold),
    );
    final scaler = MediaQuery.textScalerOf(context);
    double widthOf(String text, TextStyle style) => (TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout()).width;
    // Each label starts a little into its part; the first at the page's
    // margin, and the bar runs to the screen's edges.
    const gap = 8.0;
    double lead(int i) => i == 0 ? FlatSection.margin : gap;
    final lines = [
      for (var i = 0; i < shown.length; i++)
        (shown[i].$1, '${percents[i]}% ${_clock(shown[i].$2)}'),
    ];
    final workout = (
      copy.clockPage.workout,
      formatElapsedClock(workoutSeconds),
    );
    // The workout's time takes the right of the line; the parts' words
    // share what's left.
    final workoutWidth =
        max(widthOf(workout.$1, name(t.text)), widthOf(workout.$2, figure)) +
        gap +
        FlatSection.margin;
    return LayoutBuilder(
      builder: (context, constraints) {
        final widths = labelWidths(
          [for (final p in shown) p.$2.toDouble()],
          [
            for (var i = 0; i < shown.length; i++)
              max(
                    widthOf(lines[i].$1, name(shown[i].$3)),
                    widthOf(lines[i].$2, figure),
                  ) +
                  lead(i) +
                  gap,
          ],
          max(0, constraints.maxWidth - workoutWidth),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < shown.length; i++)
                  Container(
                    width: widths[i],
                    padding: EdgeInsets.only(left: lead(i)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          lines[i].$1,
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: name(shown[i].$3),
                        ),
                        Text(
                          lines[i].$2,
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: figure.copyWith(color: shown[i].$3),
                        ),
                      ],
                    ),
                  ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.only(right: FlatSection.margin),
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
            const SizedBox(height: 6),
            // The bar: true to the shares, whatever room the words took.
            SizedBox(
              height: 40,
              // Stretched: a colour with nothing in it is otherwise no
              // height at all.
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final p in shown)
                    Expanded(
                      flex: max(1, p.$2),
                      child: ColoredBox(color: p.$3),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Start or pause, and reset.
class _Controls extends StatelessWidget {
  final bool running;
  final VoidCallback onToggle;
  final VoidCallback onReset;

  const _Controls({
    required this.running,
    required this.onToggle,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    final c = copy.clockPage;
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: onToggle,
              icon: Icon(running ? AppIcons.pause : AppIcons.play),
              label: Text(running ? c.pause : c.start),
            ),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          height: 52,
          child: OutlinedButton.icon(
            onPressed: onReset,
            icon: const Icon(AppIcons.reset),
            label: Text(c.reset),
          ),
        ),
      ],
    );
  }
}

TimerReading _stopwatchReading(BuildContext context, DateTime now) {
  final timers = WorkoutTimers.instance;
  final t = context.tokens;
  return (
    label: copy.clockPage.stopwatch,
    text: _clock(timers.stopwatchAt(now).inSeconds),
    color: timers.stopwatchRunning ? t.text : t.muted,
  );
}

TimerReading _countdownReading(BuildContext context, DateTime now) {
  final timers = WorkoutTimers.instance;
  final t = context.tokens;
  // Rounded up: it shows 0:00 only once it has run out.
  final seconds = (timers.countdownLeft(now).inMilliseconds + 999) ~/ 1000;
  return (
    label: copy.clockPage.countdown,
    text: _clock(seconds),
    color: timers.countdownRunning
        ? t.resting
        : seconds == 0
        ? t.short
        : t.muted,
  );
}

class _StopwatchTab extends StatelessWidget {
  final WorkoutTimers timers;
  final DateTime now;

  const _StopwatchTab({required this.timers, required this.now});

  @override
  Widget build(BuildContext context) {
    final r = _stopwatchReading(context, now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _TimerHeader(
          read: _stopwatchReading,
          controls: _stopwatchControls,
        ),
        _bigClock(_Huge(r.text, color: r.color)),
        _controlsPadding(_stopwatchControls(context)),
      ],
    );
  }
}

/// The stopwatch's buttons, on its tab and fullscreen alike.
Widget _stopwatchControls(BuildContext context) {
  final timers = WorkoutTimers.instance;
  return _Controls(
    running: timers.stopwatchRunning,
    onToggle: timers.toggleStopwatch,
    onReset: timers.resetStopwatch,
  );
}

/// The countdown's buttons, on its tab and fullscreen alike.
Widget _countdownControls(BuildContext context) {
  final timers = WorkoutTimers.instance;
  return _Controls(
    running: timers.countdownRunning,
    onToggle: () {
      FocusManager.instance.primaryFocus?.unfocus();
      timers.toggleCountdown();
    },
    onReset: timers.resetCountdown,
  );
}

Widget _controlsPadding(Widget controls) => Padding(
  padding: const EdgeInsets.fromLTRB(
    FlatSection.margin,
    0,
    FlatSection.margin,
    24,
  ),
  child: controls,
);

class _CountdownTab extends StatelessWidget {
  final WorkoutTimers timers;
  final DateTime now;

  const _CountdownTab({required this.timers, required this.now});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _TimerHeader(
          read: _countdownReading,
          controls: _countdownControls,
        ),
        // Running: the time left. Stopped: the same big numbers are where
        // you type how long it runs.
        _bigClock(
          timers.countdownRunning
              ? _Huge(
                  _countdownReading(context, now).text,
                  color: _countdownReading(context, now).color,
                )
              : _CountdownEntry(timers: timers, now: now),
        ),
        _controlsPadding(_countdownControls(context)),
      ],
    );
  }
}

/// Digits typed as a microwave takes them, the last two the seconds:
/// "5" is 0:05, "130" is 1:30, "1000" is 10:00. At most four.
String microwaveText(String digits) {
  final d = digits.replaceAll(RegExp(r'[^0-9]'), '');
  final kept = d.length > 4 ? d.substring(d.length - 4) : d;
  final padded = kept.padLeft(3, '0');
  final minutes = int.parse(padded.substring(0, padded.length - 2));
  return '$minutes:${padded.substring(padded.length - 2)}';
}

/// The length [microwaveText] shows ("1:30" is 90 seconds; "0:99" 99).
Duration microwaveLength(String text) {
  final parts = text.split(':');
  final minutes = int.tryParse(parts.first) ?? 0;
  final seconds = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  return Duration(seconds: minutes * 60 + seconds);
}

class _MicrowaveFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    final trimmed = digits.replaceFirst(RegExp(r'^0+'), '');
    final text = trimmed.isEmpty ? '' : microwaveText(trimmed);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// The countdown's big numbers as the place to type its length: tap them,
/// type the time on the number pad (a cursor after it), done. Until you
/// tap, they show what is set. The box typed into is out of sight; what
/// you see is the same numbers the countdown runs in.
class _CountdownEntry extends StatefulWidget {
  final WorkoutTimers timers;
  final DateTime now;

  const _CountdownEntry({required this.timers, required this.now});

  @override
  State<_CountdownEntry> createState() => _CountdownEntryState();
}

class _CountdownEntryState extends State<_CountdownEntry> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  Timer? _blink;
  bool _cursorOn = true;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() => _cursorOn = true));
    _focus.addListener(() {
      _blink?.cancel();
      if (_focus.hasFocus) {
        _cursorOn = true;
        _blink = Timer.periodic(
          const Duration(milliseconds: 530),
          (_) => setState(() => _cursorOn = !_cursorOn),
        );
      } else {
        _commit();
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _blink?.cancel();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// What was typed becomes the countdown; nothing typed changes nothing.
  void _commit() {
    final typed = _text.text;
    _text.clear();
    if (typed.isEmpty) return;
    final length = microwaveLength(typed);
    if (length > Duration.zero) widget.timers.setCountdown(length);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final r = _countdownReading(context, widget.now);
    final editing = _focus.hasFocus;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _focus.requestFocus,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: 0,
            top: 0,
            width: 40,
            height: 40,
            child: Opacity(
              opacity: 0,
              child: TextField(
                controller: _text,
                focusNode: _focus,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                inputFormatters: [_MicrowaveFormatter()],
                enableInteractiveSelection: false,
                onSubmitted: (_) => _focus.unfocus(),
                decoration: const InputDecoration.collapsed(hintText: null),
              ),
            ),
          ),
          editing
              ? _Huge(
                  _text.text,
                  color: t.text,
                  sizeAs: '0:00',
                  cursor: _cursorOn,
                )
              : _Huge(r.text, color: r.color),
        ],
      ),
    );
  }
}
