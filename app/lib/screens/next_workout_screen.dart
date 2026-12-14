/// Why the next workout: when it's due and by what rule, why this one of
/// the rotation (the muscles behind their week's band that it trains, the
/// ones still recovering), and its plan lift by lift: the sets, reps and
/// weight, the program's progression that set them, and each step that
/// moved them since last time. Opened from Home's line for it, the plan
/// read first.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/clock.dart';
import '../logic/exercises.dart';
import '../logic/next_due.dart';
import '../logic/rotation_text.dart';
import '../logic/program_doc.dart';
import '../providers/workout_provider.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import '../widgets/compiled_workout.dart';
import 'open_loaded.dart';

/// What the next workout's page opens with: the template, its plan and
/// the programme it was planned from.
class NextWorkoutLoaded {
  final WorkoutTemplate template;
  final TemplatePlan? plan;
  final Json? program;

  const NextWorkoutLoaded(this.template, this.plan, this.program);
}

/// Open the next workout's page loaded ([openLoaded]): [template]'s plan
/// read first. If it can't be read the page has no plan.
Future<void> openNextWorkout(BuildContext context, WorkoutTemplate template) {
  final wp = context.read<WorkoutProvider>();
  return openLoaded(context, '/next', () async {
    TemplatePlan? plan;
    Json? program;
    try {
      plan = await wp.planTemplate(template.exercises, templateId: template.id);
      program = await wp.programDocument();
    } catch (e) {
      debugPrint('Planning the next workout failed: $e');
    }
    return NextWorkoutLoaded(template, plan, program);
  });
}

class NextWorkoutScreen extends StatelessWidget {
  final WorkoutTemplate template;
  final TemplatePlan? plan;

  /// The programme the plan came from.
  final Json? program;

  const NextWorkoutScreen({
    super.key,
    required this.template,
    this.plan,
    this.program,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final n = copy.next;
    final w = n.why;
    final home = context.watch<WorkoutProvider>().home;
    final now = Clock.now();
    final reason = home != null && home.hasSuggestionReason()
        ? home.suggestionReason
        : null;
    final body = TextStyle(fontSize: t.size.body, color: t.text);
    final quiet = TextStyle(fontSize: t.size.small, color: t.muted);

    Widget row(String label, String value, {Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(child: Text(label, style: body)),
          Text(
            value,
            style: t.mono(
              TextStyle(
                fontSize: t.size.small,
                fontWeight: t.weight.bold,
                color: color ?? t.text,
              ),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: PageTitle(template.name)),
      body: ListView(
        padding: const EdgeInsets.only(top: 1, bottom: 24),
        children: [
          // When, and by what rule.
          if (reason != null)
            FlatSection(
              label: w.whenHeading,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dueLabel(reason.dueAtMs.toInt(), now),
                    style: TextStyle(
                      fontSize: t.size.headline,
                      fontWeight: t.weight.heavy,
                      color: dueNow(reason.dueAtMs.toInt(), now)
                          ? t.primary
                          : t.text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(switch (reason.rule) {
                    NextRule.NEXT_RULE_SEQUENCE => w.dueInOrder,
                    NextRule.NEXT_RULE_SCHEDULE => w.dueByDay,
                    _ => w.dueByVolume,
                  }, style: quiet),
                ],
              ),
            ),
          // Why this one of the rotation.
          if (reason != null)
            FlatSection(
              label: w.pickedHeading,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(suggestionLine(reason), style: body),
                  if (reason.behind.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(w.behindHeading, style: quiet),
                    for (final m in reason.behind)
                      row(
                        muscleName(m.key),
                        w.setsOfTarget
                            .replaceAll('{sets}', _sets(m.sets7d))
                            .replaceAll('{target}', '${m.target}'),
                        color: t.primary,
                      ),
                  ],
                  if (reason.recovering.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(w.recoveringHeading, style: quiet),
                    for (final m in reason.recovering)
                      row(
                        muscleName(m.key),
                        w.hoursLeft.replaceAll(
                          '{hours}',
                          '${m.hoursRemaining}',
                        ),
                      ),
                  ],
                ],
              ),
            ),
          // The workout compiled: each lift as it will run, and where
          // each of its settings comes from in the programme.
          if ((plan, program) case (final plan?, final program?))
            CompiledWorkout(
              workoutId: template.id,
              plan: plan,
              doc: ProgramDoc(program),
            ),
        ],
      ),
    );
  }

  static String _sets(double sets) => sets == sets.roundToDouble()
      ? '${sets.toInt()}'
      : sets.toStringAsFixed(1);
}
