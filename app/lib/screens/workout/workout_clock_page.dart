/// The page the workout's clock opens: where the workout's time went, and
/// the timers and stopwatches you add, which then sit in the bar under
/// every screen (`TimerRow`), each a tap from fullscreen.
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
import '../../services/notification_service.dart';
import '../../providers/workout_provider.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/participant_ticker.dart';
import '../../widgets/seconds_builder.dart';
import '../../widgets/split_bar.dart';
import '../../logic/clock.dart';

class WorkoutClockPage extends StatefulWidget {
  const WorkoutClockPage({super.key});

  @override
  State<WorkoutClockPage> createState() => _WorkoutClockPageState();
}

class _WorkoutClockPageState extends State<WorkoutClockPage> {
  @override
  void initState() {
    super.initState();
    final sound = context.read<SoundProvider>();
    final timers = WorkoutTimers.instance;
    timers.ring = sound.playCurrentSound;
    timers.notifyAt = (w, at) => NotificationService.scheduleTimer(
      timerId: w.id,
      atMs: at.millisecondsSinceEpoch,
      soundPresetId: sound.currentPreset,
    );
    timers.notifyNow = (w) => NotificationService.showTimer(
      timerId: w.id,
      soundPresetId: sound.currentPreset,
    );
    timers.unnotify = (w) => NotificationService.cancelTimer(w.id);
  }

  @override
  Widget build(BuildContext context) {
    final wp = context.watch<WorkoutProvider>();
    final workoutId = wp.workout?.id;
    final c = copy.clockPage;
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(title: PageTitle(c.title)),
      body: SafeArea(
        top: false,
        child: ListView(
          children: [
            SecondsBuilder(
              origins: workoutOrigins(wp),
              builder: (context, nowMs) =>
                  breakdownBar(context, wp, nowMs, large: true),
            ),
            const SizedBox(height: 24),
            // Rows edge to edge, a hairline over the first as under each.
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: t.hairline)),
              ),
              child: Column(
                children: [
                  for (final (icon, label, add) in [
                    (
                      AppIcons.hourglass,
                      c.addTimer,
                      () => WorkoutTimers.instance.addTimer(
                        workoutId!,
                        const Duration(minutes: 1),
                      ),
                    ),
                    (
                      AppIcons.timer,
                      c.addStopwatch,
                      () => WorkoutTimers.instance.addStopwatch(workoutId!),
                    ),
                  ])
                    FlatRow(
                      icon: icon,
                      label: label,
                      chevron: false,
                      onTap: workoutId == null ? null : add,
                      trailing: Icon(AppIcons.add, color: t.primary),
                    ),
                ],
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

/// [read]'s timer alone over the whole screen, sideways.
void openFullscreenTimer(
  BuildContext context,
  ReadTimer read, {
  WidgetBuilder? controls,
}) {
  FocusManager.instance.primaryFocus?.unfocus();
  Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: true,
      transitionDuration: FullscreenTimer.fade,
      reverseTransitionDuration: FullscreenTimer.fade,
      // It fades in over the page, and out to it.
      transitionsBuilder: (_, animation, __, child) =>
          FadeTransition(opacity: animation, child: child),
      pageBuilder: (_, __, ___) =>
          FullscreenTimer(read: read, controls: controls),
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
    nowMs: now.millisecondsSinceEpoch,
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

/// One timer and nothing else over the whole screen: the set in hand
/// along its top, and its buttons (start, pause, reset) under it. It opens upright, the minutes over the seconds; the phone turned,
/// it turns, the time on one line. Back, or the button
/// in its corner brings the page back, upright.
class FullscreenTimer extends StatefulWidget {
  /// How long it takes to fade in, and out.
  static const fade = Duration(milliseconds: 150);

  final ReadTimer read;

  /// Its buttons, along the bottom; none when null.
  final WidgetBuilder? controls;

  const FullscreenTimer({super.key, required this.read, this.controls});

  @override
  State<FullscreenTimer> createState() => _FullscreenTimerState();
}

class _FullscreenTimerState extends State<FullscreenTimer>
    with WidgetsBindingObserver {
  // Nothing on it jumps. It fades in over the page and hides the status
  // bar at once, keeping the room the bars took (see build), so their
  // going moves nothing. Leaving by its button, it brings the bar back and
  // turns upright while still the clock, and fades out only once the
  // screen has settled: the page under it is laid out as it will stay.

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Opens as the phone is held, upright; turned, it turns. All four:
    // Android then follows the phone itself, auto-rotate off or on.
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    // The status bar goes the moment it opens, not once it has faded in.
    _hideBars();
  }

  /// Hides the status bar only: with the navigation bar hidden too, the
  /// first back swipe would only bring it back, and back would take two.
  void _hideBars() {
    if (mounted && _leaving == null) {
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: [SystemUiOverlay.bottom],
      );
    }
  }

  /// Android shows its bars again as the screen turns: hidden once more
  /// whenever the window changes. Leaving, each change puts off going until
  /// the screen has settled.
  @override
  void didChangeMetrics() {
    if (_leaving == null) {
      _hideBars();
    } else {
      _settle();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _settled?.cancel();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  /// The room kept at the edges, upright (true) and sideways: see build.
  final _edges = <bool, EdgeInsets>{};

  /// Leaving: done once the screen is upright, its bars back, and still.
  Completer<void>? _leaving;
  Timer? _settled;

  /// How long the screen is still before it counts as settled.
  static const _still = Duration(milliseconds: 150);

  void _settle() {
    _settled?.cancel();
    _settled = Timer(_still, () {
      final size = View.of(context).physicalSize;
      final leaving = _leaving;
      if (size.height >= size.width && leaving != null) {
        if (!leaving.isCompleted) leaving.complete();
      }
    });
  }

  /// Turns upright with the bars back, still the clock; then fades out to
  /// the page.
  Future<void> _leave() async {
    if (_leaving != null || !mounted) return;
    final leaving = _leaving = Completer<void>();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _settle();
    // Never stuck if the screen won't turn or settle.
    await leaving.future.timeout(const Duration(seconds: 2), onTimeout: () {});
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final wp = context.read<WorkoutProvider>();
    final size = MediaQuery.sizeOf(context);
    final upright = size.height > size.width;
    return PopScope(
      // Back is Android's own, its click and all: it fades out at once,
      // the screen turning upright and its bars coming back meanwhile.
      // Only the collapse button waits for the screen to settle first.
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop || _leaving != null) return;
        _leaving = Completer<void>();
        SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      },
      child: Scaffold(
        backgroundColor: t.background,
        body: ListenableBuilder(
          listenable: Listenable.merge([wp, WorkoutTimers.instance]),
          builder: (context, _) => SecondsBuilder(
            origins: workoutOrigins(wp),
            builder: (context, nowMs) {
              final now = DateTime.fromMillisecondsSinceEpoch(nowMs);
              final r = widget.read(context, now);
              final controls = widget.controls;
              final set = setInHand(context, now);
              // Clear of the system's bars and the camera at the sides
              // and bottom: the most they have taken while turned this
              // way, so their hiding and showing moves nothing. Right to
              // the top: its first line's middle, where the camera is, is
              // empty.
              final seen = MediaQuery.viewPaddingOf(context);
              final kept = _edges[upright] ?? EdgeInsets.zero;
              final edges = _edges[upright] = EdgeInsets.fromLTRB(
                max(seen.left, kept.left),
                0,
                max(seen.right, kept.right),
                max(seen.bottom, kept.bottom),
              );
              return Padding(
                padding: EdgeInsets.fromLTRB(
                  24 + edges.left,
                  8,
                  24 + edges.right,
                  16 + edges.bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(r.label, style: t.label(color: r.color)),
                        const SizedBox(width: 16),
                        if (set != null && !upright)
                          Expanded(
                            child: Text.rich(
                              t.figuresIn(set, t.label(color: t.text)),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                            ),
                          )
                        else
                          const Spacer(),
                        IconButton(
                          tooltip: copy.clockPage.exitFullscreen,
                          onPressed: () => unawaited(_leave()),
                          icon: Icon(AppIcons.exitFullscreen, color: t.muted),
                        ),
                      ],
                    ),
                    // Upright there is no room for it on one line: the
                    // lift, the set and its weight each on their own.
                    if (set != null && upright)
                      for (final part in set.split(' · '))
                        Text.rich(
                          t.figuresIn(part, t.label(color: t.text)),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                    const SizedBox(height: 12),
                    Expanded(
                      // Upright, the minutes over the seconds, as big
                      // as the narrow screen allows.
                      child: upright
                          ? _Stacked(r.text, color: r.color)
                          : Center(child: _Huge(r.text, color: r.color)),
                    ),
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
      ),
    );
  }
}

/// Minutes and seconds (hours too past the hour), for the big clocks.
String _clock(int seconds) => seconds >= 3600
    ? formatElapsedClock(seconds)
    : formatRestClock(max(0, seconds));

// DM Mono Medium's figures (the mono face at its heaviest), in ems: every one is as wide, its ink
// standing from just under the baseline to its top, with a little room
// either side. From the font's own tables; where the baseline falls is
// asked of the laid-out text.
const _advance = 0.6;
const _inkAboveBaseline = 0.712;
const _inkBelowBaseline = 0.012;
const _bearingLeft = 0.032;
const _bearingRight = 0.026;

/// [text] as big as the room it is given allows, the box around nothing
/// but its ink: the seconds you read from across the gym.
class _Huge extends StatelessWidget {
  final String text;
  final Color color;

  /// Sized as if it had this many characters, when more than it has: two
  /// lines kept the same size.
  final int sizeAs;

  const _Huge(this.text, {required this.color, this.sizeAs = 0});

  static double _inkWidth(int chars) =>
      chars == 0 ? 0 : chars * _advance - _bearingLeft - _bearingRight;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const inkHeight = _inkAboveBaseline + _inkBelowBaseline;
    return LayoutBuilder(
      builder: (context, box) {
        var size = box.maxWidth / max(1, _inkWidth(max(text.length, sizeAs)));
        if (box.hasBoundedHeight) size = min(size, box.maxHeight / inkHeight);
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
          width: _inkWidth(text.length) * size,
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
            ],
          ),
        );
      },
    );
  }
}

/// A clock's [text] on two lines: what is before its last colon (the
/// minutes, or hours and minutes) over the seconds, the two the same size.
class _Stacked extends StatelessWidget {
  final String text;
  final Color color;

  const _Stacked(this.text, {required this.color});

  @override
  Widget build(BuildContext context) {
    final at = text.lastIndexOf(':');
    final top = at < 0 ? text : text.substring(0, at).padLeft(2, '0');
    final bottom = at < 0 ? '' : text.substring(at + 1);
    final chars = max(top.length, bottom.length);
    return Column(
      children: [
        for (final line in [top, bottom])
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Center(
                child: _Huge(line, color: color, sizeAs: chars),
              ),
            ),
          ),
      ],
    );
  }
}

/// The workout's time in whole seconds: to its end once ended.
int _elapsed(WorkoutProvider wp, int nowMs) {
  final w = wp.workout;
  if (w == null || w.startedAtMs.toInt() == 0) return 0;
  final end = w.endedAtMs.toInt() > 0 ? w.endedAtMs.toInt() : nowMs;
  return secondsUp(end - w.startedAtMs.toInt());
}

/// Every moment the workout's clocks count from: its own start, the
/// stage's ([stageOrigins]), the breakdown's running part and the last
/// set's end, which the time left counts down from. None once it has
/// ended.
List<int> workoutOrigins(WorkoutProvider wp) {
  final w = wp.workout;
  if (w == null || w.startedAtMs.toInt() == 0 || w.endedAtMs.toInt() > 0) {
    return const [];
  }
  final running = _breakdown(wp, Clock.nowMs()).from;
  final lastEnded = wp.left?.lastEndedAtMs.toInt() ?? 0;
  return [
    w.startedAtMs.toInt(),
    ...stageOrigins(wp.stateSnapshot),
    ?running,
    if (lastEnded > 0) lastEnded,
  ];
}

/// Lifting, resting and yapping so far in ms: the summary's sums between
/// sets done, and the stretch running now added to its own. [from] is when
/// the running one would have started had it run all along: its shown
/// seconds turn over on that moment's.
({int lifting, int resting, int yapping, int? from}) _breakdown(
  WorkoutProvider wp,
  int nowMs,
) {
  final summary = wp.summary;
  var lifting = summary?.liftingMs.toInt() ?? 0;
  var resting = summary?.restingMs.toInt() ?? 0;
  var yapping = summary?.yappingMs.toInt() ?? 0;
  final snapshot = wp.stateSnapshot;
  final mine = wp.completedSets.where((c) => c.workoutId == wp.workout?.id);
  final lastEnded = mine.isEmpty
      ? 0
      : mine.map((c) => c.endedAtMs.toInt()).reduce(max);
  final restEnd = snapshot?.restUntilMs.toInt() ?? 0;
  int? from;
  switch (stateAt(snapshot, nowMs)) {
    case WorkoutState.WORKOUT_STATE_LIFTING:
      final start = snapshot!.liftingStartedAtMs.toInt();
      from = start - lifting;
      lifting += max(0, nowMs - start);
    case WorkoutState.WORKOUT_STATE_RESTING when lastEnded > 0:
      from = lastEnded - resting;
      resting += max(0, nowMs - lastEnded);
    case WorkoutState.WORKOUT_STATE_YAPPING when lastEnded > 0:
      resting += max(0, restEnd - lastEnded);
      from = restEnd - yapping;
      yapping += max(0, nowMs - restEnd);
    default:
  }
  return (lifting: lifting, resting: resting, yapping: yapping, from: from);
}

/// Lifting, resting and yapping so far, as the split bar ([_breakdown]),
/// shown in whole seconds; [large], its words and figures a size up.
Widget breakdownBar(
  BuildContext context,
  WorkoutProvider wp,
  int nowMs, {
  bool large = false,
}) {
  final t = context.tokens;
  final c = copy.clockPage;
  final (:lifting, :resting, :yapping, from: _) = _breakdown(wp, nowMs);
  final elapsed = _elapsed(wp, nowMs);
  final ahead = _left(wp, nowMs);
  final planned = wp.workout?.plannedSeconds ?? 0;
  return SplitBar(
    parts: [
      (copy.workout.lifting, secondsUp(lifting), t.lifting),
      (copy.workout.resting, secondsUp(resting), t.resting),
      (copy.workout.yapping, secondsUp(yapping), t.yapping),
    ],
    format: _clock,
    large: large,
    total: (c.workout, formatElapsedClock(elapsed)),
    projection: ahead == null
        ? null
        : (done: elapsed, ahead: ahead, planned: planned),
    legend: ahead == null
        ? null
        : [
            if (planned > 0)
              c.planned.replaceAll('{time}', formatElapsedClock(planned)),
            c.projected.replaceAll(
              '{time}',
              formatElapsedClock(elapsed + ahead),
            ),
            c.left.replaceAll('{time}', formatElapsedClock(ahead)),
          ].join(' · '),
  );
}

/// The seconds the workout under way still needs at [nowMs], as the core
/// estimates them ([WorkoutProvider.left]): the sets left, less what has
/// gone of the one being lifted, and what is still to run of the rest (or
/// move to the next lift) before the next one. Null when it isn't under
/// way.
int? _left(WorkoutProvider wp, int nowMs) {
  final left = wp.left;
  final w = wp.workout;
  if (left == null || w == null || w.endedAtMs.toInt() > 0) return null;
  final lastEnded = left.lastEndedAtMs.toInt();
  final snapshot = wp.stateSnapshot;
  if (stateAt(snapshot, nowMs) == WorkoutState.WORKOUT_STATE_LIFTING) {
    final since = secondsUp(nowMs - snapshot!.liftingStartedAtMs.toInt());
    return max(0, left.seconds - min(since, left.setSeconds));
  }
  final gapMs = lastEnded == 0
      ? 0
      : max(0, left.gapSeconds * 1000 - (nowMs - lastEnded));
  return left.seconds + secondsDown(gapMs);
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

/// What [w] shows at a moment: what it is, its time, and its colour.
TimerReading _reading(BuildContext context, WorkoutTimer w, DateTime now) {
  final t = context.tokens;
  final c = copy.clockPage;
  if (w.isStopwatch) {
    return (
      label: c.stopwatch,
      text: _clock(w.at(now).inSeconds),
      color: w.running ? t.text : t.muted,
    );
  }
  // Rounded up: it shows 0:00 only once it has run out.
  final seconds = (w.at(now).inMilliseconds + 999) ~/ 1000;
  return (
    label: c.timer,
    text: _clock(seconds),
    color: w.running
        ? t.resting
        : seconds == 0
        ? t.short
        : t.muted,
  );
}

/// A timer or stopwatch in the bar under every screen: one row, its time
/// in the big clocks' figures, and its buttons (start or stop, fullscreen,
/// remove) at the right. A timer's pencil types its length in place of its
/// time, microwave style, the row staying the size it is.
class TimerRow extends StatefulWidget {
  final WorkoutTimer timer;

  const TimerRow({super.key, required this.timer});

  @override
  State<TimerRow> createState() => _TimerRowState();
}

class _TimerRowState extends State<TimerRow> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  Timer? _blink;
  bool _cursorOn = true;

  WorkoutTimers get _timers => WorkoutTimers.instance;
  bool get _editing => _focus.hasFocus;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() => _cursorOn = true));
    _focus.addListener(() {
      _blink?.cancel();
      if (_focus.hasFocus) {
        _text.clear();
        _cursorOn = true;
        _blink = Timer.periodic(
          const Duration(milliseconds: 530),
          (_) => setState(() => _cursorOn = !_cursorOn),
        );
        _timers.editing.value = widget.timer.id;
      } else {
        _commit();
        if (_timers.editing.value == widget.timer.id) {
          _timers.editing.value = null;
        }
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _blink?.cancel();
    if (_timers.editing.value == widget.timer.id) {
      _timers.editing.value = null;
    }
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// What was typed becomes the timer's length; nothing typed changes
  /// nothing.
  void _commit() {
    final typed = _text.text;
    _text.clear();
    if (typed.isEmpty) return;
    final length = microwaveLength(typed);
    if (length > Duration.zero) _timers.setLength(widget.timer, length);
  }

  void _edit() {
    if (_editing) {
      _focus.unfocus();
    } else {
      _focus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.clockPage;
    final w = widget.timer;
    return ListenableBuilder(
      listenable: _timers,
      builder: (context, _) {
        final r = _reading(context, w, Clock.now());
        final figures = t.mono(
          TextStyle(
            fontSize: t.size.headline,
            fontWeight: t.weight.bold,
            color: _editing ? t.text : r.color,
            height: 1,
          ),
        );
        Widget button(String tip, IconData icon, VoidCallback onTap) =>
            IconButton(
              tooltip: tip,
              visualDensity: VisualDensity.compact,
              onPressed: onTap,
              icon: Icon(icon, size: 22, color: t.text),
            );
        // Its own taps: none of them is the banner's (back to the workout).
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: w.isStopwatch ? () {} : _focus.requestFocus,
          child: Container(
            decoration: BoxDecoration(
              color: t.panel,
              borderRadius: t.brMd,
              border: Border.all(color: t.outline.withValues(alpha: 0.5)),
            ),
            padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
            child: Row(
              children: [
                Icon(
                  w.isStopwatch ? AppIcons.timer : AppIcons.hourglass,
                  size: t.size.bodyLg,
                  color: r.color,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      // The box typed into is out of sight; what you see
                      // is the typing in the timer's own figures.
                      if (!w.isStopwatch)
                        Positioned(
                          left: 0,
                          top: 0,
                          width: 1,
                          height: 1,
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
                              decoration: const InputDecoration.collapsed(
                                hintText: null,
                              ),
                            ),
                          ),
                        ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _editing
                                ? (_text.text.isEmpty ? '0:00' : _text.text)
                                : r.text,
                            maxLines: 1,
                            style: figures,
                          ),
                          if (_editing)
                            Container(
                              width: 3,
                              height: t.size.headline,
                              margin: const EdgeInsets.only(left: 2),
                              color: t.primary.withValues(
                                alpha: _cursorOn ? 1 : 0,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (!w.isStopwatch)
                  button(
                    _editing ? c.done : c.edit,
                    _editing ? AppIcons.check : AppIcons.edit,
                    _edit,
                  ),
                button(
                  w.running ? c.pause : c.start,
                  w.running ? AppIcons.pause : AppIcons.play,
                  () {
                    _focus.unfocus();
                    _timers.toggle(w);
                  },
                ),
                button(c.reset, AppIcons.reset, () {
                  _focus.unfocus();
                  _timers.reset(w);
                }),
                button(
                  c.fullscreen,
                  AppIcons.fullscreen,
                  () => openFullscreenTimer(
                    context,
                    (context, now) => _reading(context, w, now),
                    controls: (context) => _Controls(
                      running: w.running,
                      onToggle: () => _timers.toggle(w),
                      onReset: () => _timers.reset(w),
                    ),
                  ),
                ),
                button(c.remove, AppIcons.delete, () => _timers.remove(w)),
              ],
            ),
          ),
        );
      },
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
