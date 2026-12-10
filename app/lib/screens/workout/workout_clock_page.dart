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
import '../../widgets/seconds_builder.dart';
import '../../widgets/split_bar.dart';
import '../../logic/clock.dart';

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
                listenable: timers,
                builder: (context, _) => SecondsBuilder(
                  origins: _lastTab == 0 ? workoutOrigins(wp) : const [],
                  builder: (context, nowMs) {
                    final now = DateTime.fromMillisecondsSinceEpoch(nowMs);
                    return switch (_lastTab) {
                      0 => _StageTab(wp: wp, now: now),
                      1 => _StopwatchTab(timers: timers, now: now),
                      _ => _CountdownTab(timers: timers, now: now),
                    };
                  },
                ),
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
          listenable: Listenable.merge([wp, WorkoutTimers.instance]),
          builder: (context, _) => SecondsBuilder(
            origins: workoutOrigins(wp),
            builder: (context, nowMs) {
              final now = DateTime.fromMillisecondsSinceEpoch(nowMs);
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
            now.millisecondsSinceEpoch,
          ),
        ),
        _bigClock(_Huge(r.text, color: r.color)),
        breakdownBar(context, wp, now.millisecondsSinceEpoch),
      ],
    );
  }
}

/// The stage you're in and its clock (the workout's time when it has none).
TimerReading _stageReading(BuildContext context, DateTime now) {
  final wp = context.read<WorkoutProvider>();
  final nowMs = now.millisecondsSinceEpoch;
  final stage = stageOf(wp.stateSnapshot, nowMs);
  return (
    label: stage.label,
    text: stage.timer ?? _clock(_elapsed(wp, nowMs)),
    color: stageColor(stage.state, context.tokens),
  );
}

/// The workout's time in whole seconds: to its end once ended.
int _elapsed(WorkoutProvider wp, int nowMs) {
  final w = wp.workout;
  if (w == null || w.startedAtMs.toInt() == 0) return 0;
  final end = w.endedAtMs.toInt() > 0 ? w.endedAtMs.toInt() : nowMs;
  return secondsUp(end - w.startedAtMs.toInt());
}

/// Every moment the workout's clocks count from: its own start, the
/// stage's ([stageOrigins]) and the breakdown's running part. None once it
/// has ended.
List<int> workoutOrigins(WorkoutProvider wp) {
  final w = wp.workout;
  if (w == null || w.startedAtMs.toInt() == 0 || w.endedAtMs.toInt() > 0) {
    return const [];
  }
  final running = _breakdown(wp, Clock.nowMs()).from;
  return [w.startedAtMs.toInt(), ...stageOrigins(wp.stateSnapshot), ?running];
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
/// shown in whole seconds.
Widget breakdownBar(BuildContext context, WorkoutProvider wp, int nowMs) {
  final t = context.tokens;
  final (:lifting, :resting, :yapping, from: _) = _breakdown(wp, nowMs);
  return SplitBar(
    parts: [
      (copy.workout.lifting, secondsUp(lifting), t.lifting),
      (copy.workout.resting, secondsUp(resting), t.resting),
      (copy.workout.yapping, secondsUp(yapping), t.yapping),
    ],
    format: _clock,
    total: (copy.clockPage.workout, formatElapsedClock(_elapsed(wp, nowMs))),
  );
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
