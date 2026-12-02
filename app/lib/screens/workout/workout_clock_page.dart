/// The page the workout's clock opens: the stage you're in with its time
/// as big as the screen allows, the workout's time, where it went (lifting,
/// resting, yapping), and a stopwatch and countdown of your own.
library;

import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/session_state.dart';
import '../../logic/workout_timers.dart';
import '../../providers/sound_provider.dart';
import '../../providers/workout_provider.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/flat.dart';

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
    WorkoutTimers.instance.ring = sound.playCurrentSound;
  }

  @override
  Widget build(BuildContext context) {
    final wp = context.watch<WorkoutProvider>();
    final timers = WorkoutTimers.instance;
    return Scaffold(
      appBar: AppBar(title: PageTitle(copy.clockPage.title)),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([wp.clock, timers]),
          builder: (context, _) {
            final now = DateTime.now();
            final nowUnix = now.millisecondsSinceEpoch ~/ 1000;
            return ListView(
              physics: const ClampingScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                _Stage(wp: wp, nowUnix: nowUnix),
                _Breakdown(wp: wp, nowUnix: nowUnix),
                _Stopwatch(timers: timers, now: now),
                _Countdown(timers: timers, now: now),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// What a timer shows at a moment: what it is, its time, and its colour.
typedef TimerReading = ({String label, String text, Color color});

/// [_Huge] with a button in its corner that shows it fullscreen.
/// What goes under a timer when it is fullscreen.
typedef BelowTimer = Widget Function(BuildContext context, DateTime now);

class _Timer extends StatelessWidget {
  final TimerReading Function(BuildContext context, DateTime now) read;
  final DateTime now;

  /// Under it fullscreen; nothing when null.
  final BelowTimer? below;

  const _Timer({required this.read, required this.now, this.below});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final r = read(context, now);
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 36),
          child: _Huge(r.text, color: r.color),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: IconButton(
            tooltip: copy.clockPage.fullscreen,
            onPressed: () => Navigator.of(context, rootNavigator: true).push(
              PageRouteBuilder<void>(
                opaque: true,
                pageBuilder: (_, __, ___) =>
                    FullscreenTimer(read: read, below: below),
              ),
            ),
            icon: Icon(AppIcons.fullscreen, color: t.muted),
          ),
        ),
      ],
    );
  }
}

/// One timer and nothing else, sideways and over the whole screen as a
/// video goes fullscreen: the bars hidden, the phone turned. A tap (or
/// back) brings the page back, upright.
class FullscreenTimer extends StatefulWidget {
  final TimerReading Function(BuildContext context, DateTime now) read;
  final BelowTimer? below;

  const FullscreenTimer({super.key, required this.read, this.below});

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

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final wp = context.read<WorkoutProvider>();
    return Scaffold(
      backgroundColor: t.background,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).pop(),
        child: ListenableBuilder(
          listenable: Listenable.merge([wp.clock, WorkoutTimers.instance]),
          builder: (context, _) {
            final now = DateTime.now();
            final r = widget.read(context, now);
            final below = widget.below;
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    r.label,
                    textAlign: TextAlign.center,
                    style: t.label(color: r.color),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: Center(child: _Huge(r.text, color: r.color)),
                  ),
                  if (below != null) ...[
                    const SizedBox(height: 8),
                    below(context, now),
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

/// [text] as wide as the page: the seconds you read from across the gym.
class _Huge extends StatelessWidget {
  final String text;
  final Color color;

  const _Huge(this.text, {required this.color});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        maxLines: 1,
        style: t.mono(
          TextStyle(
            fontSize: t.size.giant * 3,
            fontWeight: t.weight.bold,
            color: color,
            height: 1,
          ),
        ),
      ),
    );
  }
}

/// The stage you're in and its clock, huge.
class _Stage extends StatelessWidget {
  final WorkoutProvider wp;
  final int nowUnix;

  const _Stage({required this.wp, required this.nowUnix});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final stage = stageOf(wp.stateSnapshot, nowUnix);
    final color = stageColor(stage.state, t);
    return FlatSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(stage.label, style: t.label(color: color)),
          const SizedBox(height: 8),
          _Timer(
            read: _stageReading,
            now: DateTime.fromMillisecondsSinceEpoch(nowUnix * 1000),
            below: (context, now) => breakdownBar(
              context,
              context.read<WorkoutProvider>(),
              now.millisecondsSinceEpoch ~/ 1000,
            ),
          ),
        ],
      ),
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

/// Lifting, resting and yapping so far: the summary's sums between sets
/// done, and the stretch running now added to its own.
class _Breakdown extends StatelessWidget {
  final WorkoutProvider wp;
  final int nowUnix;

  const _Breakdown({required this.wp, required this.nowUnix});

  @override
  Widget build(BuildContext context) =>
      FlatSection(flush: true, child: breakdownBar(context, wp, nowUnix));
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

class _Stopwatch extends StatelessWidget {
  final WorkoutTimers timers;
  final DateTime now;

  const _Stopwatch({required this.timers, required this.now});

  @override
  Widget build(BuildContext context) {
    return FlatSection(
      label: copy.clockPage.stopwatch,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Timer(read: _stopwatchReading, now: now),
          const SizedBox(height: 12),
          _Controls(
            running: timers.stopwatchRunning,
            onToggle: timers.toggleStopwatch,
            onReset: timers.resetStopwatch,
          ),
        ],
      ),
    );
  }
}

class _Countdown extends StatelessWidget {
  final WorkoutTimers timers;
  final DateTime now;

  const _Countdown({required this.timers, required this.now});

  @override
  Widget build(BuildContext context) {
    return FlatSection(
      label: copy.clockPage.countdown,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Running: the time left. Stopped: the same big numbers are where
          // you type how long it runs.
          timers.countdownRunning
              ? _Timer(read: _countdownReading, now: now)
              : _CountdownEntry(timers: timers, now: now),
          const SizedBox(height: 12),
          _Controls(
            running: timers.countdownRunning,
            onToggle: () {
              FocusManager.instance.primaryFocus?.unfocus();
              timers.toggleCountdown();
            },
            onReset: timers.resetCountdown,
          ),
        ],
      ),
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

/// The countdown's big numbers as a box to type into: tap them, type the
/// time on the number pad, done. Until you type, they show what is set.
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

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _commit();
      setState(() {});
    });
  }

  @override
  void dispose() {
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
    return LayoutBuilder(
      builder: (context, constraints) {
        // As big as the numbers shown when it runs: five mono characters
        // ("10:00") across the room the big clocks have.
        final room = constraints.maxWidth - 72;
        final size = min(t.size.giant * 3, room / 5 / 0.62);
        final style = t.mono(
          TextStyle(
            fontSize: size,
            fontWeight: t.weight.bold,
            color: editing ? t.text : r.color,
            height: 1,
          ),
        );
        return Stack(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36),
              child: TextField(
                controller: _text,
                focusNode: _focus,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                inputFormatters: [_MicrowaveFormatter()],
                textAlign: TextAlign.center,
                cursorColor: t.primary,
                cursorWidth: 4,
                style: style,
                onSubmitted: (_) => _focus.unfocus(),
                decoration: InputDecoration(
                  // Until you tap it: what is set. Tapped: empty, the
                  // cursor waiting for the digits.
                  hintText: editing ? null : r.text,
                  hintStyle: style.copyWith(color: r.color),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  isCollapsed: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: IconButton(
                tooltip: copy.clockPage.fullscreen,
                onPressed: () =>
                    Navigator.of(context, rootNavigator: true).push(
                      PageRouteBuilder<void>(
                        opaque: true,
                        pageBuilder: (_, __, ___) =>
                            const FullscreenTimer(read: _countdownReading),
                      ),
                    ),
                icon: Icon(AppIcons.fullscreen, color: t.muted),
              ),
            ),
          ],
        );
      },
    );
  }
}
