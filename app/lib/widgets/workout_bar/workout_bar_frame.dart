/// The workout bar, under everything else on screen.
///
/// While a workout runs its bar is the one thing nothing covers: every
/// page, dialog, menu and drawer is laid out in the space above it. The
/// app puts this around its navigator (MaterialApp's builder), so that is
/// true of every route on every navigator, and the tutorial puts one
/// around its sandbox app. Only a timer opened full screen has the whole
/// screen: the bar is away while it is up.
library;

import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/workout_provider.dart';
import '../../screens/workout/fullscreen_timer.dart' show timerIsFullscreen;
import '../../tutorial/sandbox_pages.dart';
import 'workout_bottom_bar.dart';

/// The app's own bar put away: the workout tutorial covers the whole screen,
/// with a bar of its own.
final workoutBarAway = ValueNotifier<bool>(false);

/// [child] over the workout bar while a workout runs, and the whole
/// screen when none does. [child] is told the bar is there: no inset at
/// the bottom (the bar keeps clear of the system's edge itself), and of
/// the keyboard only what rises above the bar, since it comes up over it.
class WorkoutBarFrame extends StatefulWidget {
  final Widget child;

  /// Rebuilds the bar when it changes: the route it's under, which says
  /// whether it is on the workout page. The app's router.
  final Listenable? route;

  const WorkoutBarFrame({super.key, required this.child, this.route});

  @override
  State<WorkoutBarFrame> createState() => _WorkoutBarFrameState();
}

class _WorkoutBarFrameState extends State<WorkoutBarFrame> {
  final _bar = GlobalKey();

  /// The bar's height, the system's edge under it included, as last laid
  /// out.
  double _height = 0;

  void _measure() {
    if (!mounted) return;
    final box = _bar.currentContext?.findRenderObject();
    final height = box is RenderBox && box.hasSize ? box.size.height : 0.0;
    if ((height - _height).abs() > 0.5) setState(() => _height = height);
  }

  @override
  void initState() {
    super.initState();
    timerIsFullscreen.addListener(_rebuild);
    workoutBarAway.addListener(_rebuild);
  }

  @override
  void dispose() {
    timerIsFullscreen.removeListener(_rebuild);
    workoutBarAway.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final wp = context.watch<WorkoutProvider>();
    final active = wp.hasActiveWorkout;
    if (active) WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    final media = MediaQuery.of(context);
    final away = workoutBarAway.value && SandboxPages.maybeOf(context) == null;
    final shown = active && !away && !timerIsFullscreen.value;
    final below = shown ? _height : 0.0;
    final key = ValueKey(wp.workout?.id ?? 'none');
    // A new widget each time the route changes, so the bar builds again.
    final bar = switch (widget.route) {
      final route? => ListenableBuilder(
        listenable: route,
        builder: (_, _) => WorkoutBottomBar(key: key),
      ),
      null => WorkoutBottomBar(key: key),
    };
    // The same tree with a workout or without, so the pages above keep
    // their state as one starts and ends.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: MediaQuery(
            data: shown
                ? media.copyWith(
                    padding: media.padding.copyWith(bottom: 0),
                    viewPadding: media.viewPadding.copyWith(bottom: 0),
                    viewInsets: media.viewInsets.copyWith(
                      bottom: max(0.0, media.viewInsets.bottom - below),
                    ),
                  )
                : media,
            child: widget.child,
          ),
        ),
        if (active)
          KeyedSubtree(
            key: _bar,
            // Beside the navigator, not under it: its own overlay for its
            // tooltips and text fields, its own Material for its ink.
            child: Offstage(
              offstage: !shown,
              // Away, its clocks stop: nobody sees them turn over.
              child: TickerMode(
                enabled: shown,
                child: Material(
                  type: MaterialType.transparency,
                  child: Overlay.wrap(
                    // Never taller than the screen: the bar cuts its own
                    // top off.
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: media.size.height),
                      child: bar,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
