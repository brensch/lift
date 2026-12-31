/// Why the next workout: when it's due and by what rule, why this one of
/// the rotation (the muscles behind their week's band that it trains, the
/// ones still recovering), and its plan lift by lift: the sets, reps and
/// weight, the program's progression that set them, and each step that
/// moved them since last time. Opened from Home's line for it, the plan
/// read first.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/app_logger.dart';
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
      AppLogger.instance.warn('Home', 'next workout not planned', error: e);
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

    // A line with its name in front: "When  Today".
    Widget line(String label, Widget value) => Padding(
      padding: const EdgeInsets.fromLTRB(
        FlatSection.margin,
        4,
        FlatSection.margin,
        4,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 104,
            child: Text(label, style: quiet.copyWith(height: 1.6)),
          ),
          Expanded(child: value),
        ],
      ),
    );
    // Muscles and a number each, on one line: "Chest 4/10 · Back 3/10".
    Widget muscles(Iterable<(String, String)> each) => Text.rich(
      TextSpan(
        children: [
          for (final (i, (name, n)) in each.indexed) ...[
            if (i > 0) const TextSpan(text: ' · '),
            TextSpan(text: '$name '),
            TextSpan(
              text: n,
              style: TextStyle(fontWeight: t.weight.bold, color: t.primaryText),
            ),
          ],
        ],
      ),
      style: body,
    );

    return Scaffold(
      appBar: AppBar(title: PageTitle(template.name)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          // When, by what rule, and why this one of the rotation: a line
          // each, its name in front.
          if (reason != null) ...[
            const SizedBox(height: 8),
            line(
              w.whenHeading,
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: dueLabel(reason.dueAtMs.toInt(), now),
                      style: TextStyle(
                        fontWeight: t.weight.heavy,
                        color: dueNow(reason.dueAtMs.toInt(), now)
                            ? t.primaryText
                            : t.text,
                      ),
                    ),
                    TextSpan(
                      text:
                          '  ${switch (reason.rule) {
                            NextRule.NEXT_RULE_SEQUENCE => w.dueInOrder,
                            NextRule.NEXT_RULE_SCHEDULE => w.dueByDay,
                            _ => w.dueByVolume,
                          }}',
                      style: quiet,
                    ),
                  ],
                ),
                style: body,
              ),
            ),
            line(w.pickedHeading, Text(suggestionLine(reason), style: body)),
            if (reason.behind.isNotEmpty)
              line(
                MuscleCatalog.small ? w.behindAndIn : w.behindHeading,
                muscles([
                  for (final m in reason.behind)
                    (
                      muscleName(m.key),
                      MuscleCatalog.small
                          ? standingOf(m)
                          : w.setsOfTarget.replaceAll(
                              '{standing}',
                              standingOf(m),
                            ),
                    ),
                ]),
              ),
            if (reason.recovering.isNotEmpty)
              line(
                w.recoveringHeading,
                muscles([
                  for (final m in waitingOf(reason))
                    (
                      m.muscle.isEmpty ? muscleName(m.key) : waitingName(m),
                      w.hoursLeft.replaceAll('{hours}', '${m.hoursRemaining}'),
                    ),
                ]),
              ),
            const SizedBox(height: 4),
            Divider(height: 1, color: t.hairline),
          ],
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
}
