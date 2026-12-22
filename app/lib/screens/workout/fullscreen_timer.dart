/// A clock full screen, turned sideways, its figures as big as the phone.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../logic/exercises.dart';
import '../../logic/set_labels.dart';
import '../../logic/workout_timers.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workout_provider.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/participant_ticker.dart';
import '../../widgets/seconds_builder.dart';
import 'workout_breakdown.dart';

/// What a timer shows at a moment: what it is, its time, and its colour.
typedef TimerReading = ({String label, String text, Color color});

typedef ReadTimer = TimerReading Function(BuildContext context, DateTime now);

/// The full-screen timer's route name: it closes with the workout's pages.
const fullscreenTimerName = '/workout/timer';

/// [read]'s timer alone over the whole screen, sideways.
void openFullscreenTimer(
  BuildContext context,
  ReadTimer read, {
  WidgetBuilder? controls,
}) {
  FocusManager.instance.primaryFocus?.unfocus();
  Navigator.of(context, rootNavigator: true).push(
    _TimerRoute(
      settings: const RouteSettings(name: fullscreenTimerName),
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

/// Whether a timer is full screen now: the one page the workout bar makes
/// way for.
final ValueListenable<bool> timerIsFullscreen = _fullscreen;
final _fullscreen = ValueNotifier(false);

/// The full-screen timer's route: [timerIsFullscreen] for as long as it is
/// there, however it goes.
class _TimerRoute extends PageRouteBuilder<void> {
  _TimerRoute({
    super.settings,
    super.opaque,
    super.transitionDuration,
    super.reverseTransitionDuration,
    super.transitionsBuilder,
    required super.pageBuilder,
  });

  @override
  void install() {
    super.install();
    _fullscreen.value = true;
  }

  @override
  void dispose() {
    // It can go while the tree is being built: said once that's done.
    scheduleMicrotask(() => _fullscreen.value = false);
    super.dispose();
  }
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
