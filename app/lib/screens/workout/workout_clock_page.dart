/// The page the workout's clock opens: the stage you're in with its time
/// as big as the screen allows, the workout's time, where it went (lifting,
/// resting, yapping), and a stopwatch and countdown of your own.
library;

import 'dart:math';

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

/// The stage you're in and its clock, huge; the workout's time under it.
class _Stage extends StatelessWidget {
  final WorkoutProvider wp;
  final int nowUnix;

  const _Stage({required this.wp, required this.nowUnix});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final stage = stageOf(wp.stateSnapshot, nowUnix);
    final color = stageColor(stage.state, t);
    final elapsed = _elapsed(wp, nowUnix);
    return FlatSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(stage.label, style: t.label(color: color)),
          const SizedBox(height: 8),
          _Huge(stage.timer ?? _clock(elapsed), color: color),
          const SizedBox(height: 12),
          HeadStat(formatElapsedClock(elapsed), copy.clockPage.workout),
        ],
      ),
    );
  }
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
  Widget build(BuildContext context) {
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
    final parts = [
      (copy.workout.lifting, lifting, t.lifting),
      (copy.workout.resting, resting, t.resting),
      (copy.workout.yapping, yapping, t.yapping),
    ];
    final total = max(1, lifting + resting + yapping);
    return FlatSection(
      label: copy.clockPage.breakdown,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // One bar, each part as long as its share.
          SizedBox(
            height: 10,
            child: Row(
              children: [
                for (final (_, seconds, color) in parts)
                  if (seconds > 0)
                    Expanded(
                      flex: max(1, seconds * 1000 ~/ total),
                      child: ColoredBox(color: color),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          for (final (label, seconds, color) in parts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: t.size.bodyLg,
                        fontWeight: t.weight.bold,
                        color: color,
                      ),
                    ),
                  ),
                  Text(
                    _clock(seconds),
                    style: t.mono(
                      TextStyle(
                        fontSize: t.size.title,
                        fontWeight: t.weight.bold,
                        color: t.text,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 56,
                    child: Text(
                      '${seconds * 100 ~/ total}%',
                      textAlign: TextAlign.right,
                      style: t.mono(
                        TextStyle(fontSize: t.size.small, color: t.muted),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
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

class _Stopwatch extends StatelessWidget {
  final WorkoutTimers timers;
  final DateTime now;

  const _Stopwatch({required this.timers, required this.now});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return FlatSection(
      label: copy.clockPage.stopwatch,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Huge(
            _clock(timers.stopwatchAt(now).inSeconds),
            color: timers.stopwatchRunning ? t.text : t.muted,
          ),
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
    final t = context.tokens;
    final presets = [
      for (final p in copy.clockPage.presets) int.tryParse(p) ?? 60,
    ];
    final length = timers.countdownLength.inSeconds;
    final left = timers.countdownLeft(now);
    // Rounded up: it shows 0:00 only once it has run out.
    final seconds = (left.inMilliseconds + 999) ~/ 1000;
    return FlatSection(
      label: copy.clockPage.countdown,
      flush: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FlatScrollTabs(
            labels: [for (final p in presets) _clock(p)],
            selected: presets.contains(length) ? presets.indexOf(length) : null,
            onSelect: (i) {
              if (i != null) {
                timers.setCountdown(Duration(seconds: presets[i]));
              }
            },
          ),
          Padding(
            padding: const EdgeInsets.all(FlatSection.margin),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Huge(
                  _clock(seconds),
                  color: timers.countdownRunning
                      ? t.resting
                      : seconds == 0
                      ? t.short
                      : t.muted,
                ),
                const SizedBox(height: 12),
                _Controls(
                  running: timers.countdownRunning,
                  onToggle: timers.toggleCountdown,
                  onReset: timers.resetCountdown,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
