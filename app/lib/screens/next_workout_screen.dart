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
import '../gen/workout/v1/settings.pb.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/clock.dart';
import '../logic/exercises.dart';
import '../logic/next_due.dart';
import '../logic/plan_text.dart';
import '../logic/rotation_text.dart';
import '../providers/settings_provider.dart';
import '../providers/workout_provider.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import 'next_lift_screen.dart';
import 'open_loaded.dart';

/// What the next workout's page opens with: the template and its plan.
class NextWorkoutLoaded {
  final WorkoutTemplate template;
  final TemplatePlan? plan;

  const NextWorkoutLoaded(this.template, this.plan);
}

/// Open the next workout's page loaded ([openLoaded]): [template]'s plan
/// read first. If it can't be read the page has no plan.
Future<void> openNextWorkout(BuildContext context, WorkoutTemplate template) {
  final wp = context.read<WorkoutProvider>();
  return openLoaded(context, '/next', () async {
    TemplatePlan? plan;
    try {
      plan = await wp.planTemplate(template.exercises, templateId: template.id);
    } catch (e) {
      debugPrint('Planning the next workout failed: $e');
    }
    return NextWorkoutLoaded(template, plan);
  });
}

class NextWorkoutScreen extends StatelessWidget {
  final WorkoutTemplate template;
  final TemplatePlan? plan;

  const NextWorkoutScreen({super.key, required this.template, this.plan});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final n = copy.next;
    final w = n.why;
    final home = context.watch<WorkoutProvider>().home;
    final unit = context.watch<SettingsProvider>().weightUnit;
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
          // The plan, lift by lift, and what in the program set it.
          if (plan case final plan?) ...[
            FlatSection(
              label: w.planHeading.replaceAll(
                '{minutes}',
                '${planMinutes(plan.estimatedSeconds)}',
              ),
              flush: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, p) in plan.plans.indexed)
                    _LiftWhy(plan: p, unit: unit, first: i == 0),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _sets(double sets) => sets == sets.roundToDouble()
      ? '${sets.toInt()}'
      : sets.toStringAsFixed(1);
}

/// One lift of the plan: its name, the program's progression that set it
/// and its kind, and why in words; on the right what it's given and how
/// that moved since last time.
class _LiftWhy extends StatelessWidget {
  final ExercisePlan plan;
  final WeightUnit unit;
  final bool first;

  const _LiftWhy({required this.plan, required this.unit, required this.first});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final d = plan.decision;
    final rule = planRule(d);
    final why = planWhy(d, unit);
    final delta = planDelta(d, unit);
    return InkWell(
      onTap: () => openNextLift(context, plan),
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          FlatSection.margin,
          8,
          FlatSection.margin,
          8,
        ),
        decoration: BoxDecoration(
          border: first ? null : Border(top: BorderSide(color: t.hairline)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, c) => Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // The lift, and why it's what it is.
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          exerciseName(d.exercise),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: t.size.body,
                            fontWeight: t.weight.heavy,
                            color: t.text,
                          ),
                        ),
                        if (rule.isNotEmpty)
                          Text(
                            rule,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: t.size.small,
                              fontWeight: t.weight.bold,
                              color: t.muted,
                            ),
                          ),
                        if (why.isNotEmpty)
                          Text(
                            why,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: t.size.small,
                              color: t.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // What it's given, and how that moved since last time:
                  // at most most of the row, wrapping past that.
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: c.maxWidth * 0.6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          planLine(d, unit),
                          textAlign: TextAlign.right,
                          style: t.mono(
                            TextStyle(
                              fontSize: t.size.small,
                              fontWeight: t.weight.bold,
                              color: t.primary,
                            ),
                          ),
                        ),
                        if (delta.isNotEmpty)
                          Text(
                            delta,
                            style: t.mono(
                              TextStyle(
                                fontSize: t.size.small,
                                fontWeight: t.weight.bold,
                                color: t.text,
                              ),
                            ),
                          ),
                      ],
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
