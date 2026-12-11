/// One lift of the next workout: what it's given today and how that moved
/// since last time, every step of why, the program's rule for it, and how
/// it's done (the guide, the muscles it counts for, the form cues). Opened
/// from the lift on Home's workout and on the Why page; its history is a
/// tap away.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/exercises.dart';
import '../logic/plan_text.dart';
import '../providers/settings_provider.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import '../widgets/lift_guide.dart';
import 'exercise_detail_screen.dart';
import 'open_loaded.dart';

/// Open [plan]'s lift page, its plan in hand.
Future<void> openNextLift(BuildContext context, ExercisePlan plan) =>
    openLoaded(context, '/next/lift', () async {
      await precacheLiftGuide(context, plan.decision.exercise);
      return plan;
    });

class NextLiftScreen extends StatelessWidget {
  final ExercisePlan plan;

  const NextLiftScreen({super.key, required this.plan});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l = copy.next.lift;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final d = plan.decision;
    final delta = planDelta(d, unit);
    final why = reasonLines(d, unit);
    final rule = planRule(d);
    return Scaffold(
      appBar: AppBar(
        title: PageTitle(exerciseName(d.exercise)),
        actions: [
          IconButton(
            tooltip: l.history,
            onPressed: () => openExercise(context, d.exercise),
            icon: const Icon(AppIcons.history),
          ),
        ],
      ),
      // No headings: the page reads in order of what matters. What it's
      // given today first, large; then why, the first step in full and
      // the rest quieter; then, under a line, how it's done.
      body: ListView(
        padding: const EdgeInsets.only(top: 8, bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: FlatSection.margin),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        planLine(d, unit),
                        style: t.mono(
                          TextStyle(
                            fontSize: t.size.headline,
                            fontWeight: t.weight.heavy,
                            color: t.primary,
                          ),
                        ),
                      ),
                    ),
                    if (delta.isNotEmpty) ...[
                      const SizedBox(width: 12),
                      Text(
                        delta,
                        style: t.mono(
                          TextStyle(
                            fontSize: t.size.bodyLg,
                            fontWeight: t.weight.bold,
                            color: t.text,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (rule.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      rule,
                      style: TextStyle(
                        fontSize: t.size.small,
                        fontWeight: t.weight.bold,
                        color: t.muted,
                      ),
                    ),
                  ),
                if (why.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    why.first,
                    style: TextStyle(
                      fontSize: t.size.bodyLg,
                      height: 1.35,
                      color: t.text,
                    ),
                  ),
                  for (final line in why.skip(1))
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        line,
                        style: TextStyle(
                          fontSize: t.size.body,
                          height: 1.35,
                          color: t.muted,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
          // The line across the page, edge to edge.
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Divider(height: 1, color: t.hairline),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: FlatSection.margin),
            child: LiftInfoBody(exercise: d.exercise),
          ),
        ],
      ),
    );
  }
}
