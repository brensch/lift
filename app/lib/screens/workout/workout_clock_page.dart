/// The page the workout's clock opens: where the workout's time went, and
/// the timers and stopwatches you add, which then sit in the bar under
/// every screen (`TimerRow`), each a tap from fullscreen.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../providers/workout_provider.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../tutorial/tutorial_target.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/seconds_builder.dart';
import 'workout_breakdown.dart';

class WorkoutClockPage extends StatelessWidget {
  const WorkoutClockPage({super.key});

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
            TutorialTarget(
              id: 'clock_breakdown',
              child: SecondsBuilder(
                origins: workoutOrigins(wp),
                builder: (context, nowMs) =>
                    breakdownBar(context, wp, nowMs, large: true),
              ),
            ),
            const SizedBox(height: 24),
            // Rows edge to edge, a hairline over the first as under each.
            DecoratedBox(
              decoration: BoxDecoration(
                border: RowLines(t.hairline, under: false),
              ),
              child: Column(
                children: [
                  for (final (id, icon, label, add) in [
                    (
                      'clock_add_timer',
                      AppIcons.hourglass,
                      c.addTimer,
                      () => wp.timers.addTimer(
                        workoutId!,
                        const Duration(minutes: 1),
                      ),
                    ),
                    (
                      'clock_add_stopwatch',
                      AppIcons.timer,
                      c.addStopwatch,
                      () => wp.timers.addStopwatch(workoutId!),
                    ),
                  ])
                    FlatRow(
                      icon: icon,
                      label: label,
                      chevron: false,
                      onTap: workoutId == null ? null : add,
                      trailing: TutorialTarget(
                        id: id,
                        radius: t.brMd,
                        grow: 12,
                        child: Icon(AppIcons.add, color: t.primary),
                      ),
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
