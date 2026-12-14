/// A lift planned under a phase, in the workout: a small tag by its name,
/// and tapped, why it's what it is today (the phase, the week, how much
/// lighter), with "Deload now" to run a deload from here.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../providers/workout_provider.dart';
import '../theme/theme_spec.dart';
import 'common/flat.dart';

/// Whether [d] was planned under a phase: a tag goes by it.
bool plannedInPhase(ExerciseDecision d) =>
    d.phaseId.isNotEmpty || (d.scale > 0 && d.scale < 1);

/// The phase [d] was planned under, by name: the running one's, else its
/// id.
String _phaseName(ExerciseDecision d, PhaseStatus? status) =>
    status != null && status.phaseId == d.phaseId ? status.name : d.phaseId;

class PhaseTag extends StatelessWidget {
  final ExerciseDecision decision;

  const PhaseTag({super.key, required this.decision});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final status = context.watch<WorkoutProvider>().phase;
    return GestureDetector(
      onTap: () => _showWhy(context, decision),
      child: Container(
        margin: const EdgeInsets.only(left: 8),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: t.primary,
          borderRadius: BorderRadius.circular(t.radiusXs),
        ),
        child: Text(
          _phaseName(decision, status),
          style: TextStyle(
            fontSize: t.size.caption,
            fontWeight: t.weight.bold,
            color: t.onPrimary,
          ),
        ),
      ),
    );
  }
}

Future<void> _showWhy(BuildContext context, ExerciseDecision d) {
  final wp = context.read<WorkoutProvider>();
  return showModalBottomSheet<void>(
    context: context,
    builder: (sheet) {
      final p = copy.phases;
      final t = sheet.tokens;
      final status = wp.phase;
      Widget row(String label, String value) => FlatRow(
        label: label,
        trailing: Text(
          value,
          style: t.mono(TextStyle(fontSize: t.size.body, color: t.text)),
        ),
      );
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FlatHeading(
              p.whyTitle
                  .replaceAll('{sets}', '${d.sets}')
                  .replaceAll('{reps}', '${d.reps}'),
            ),
            row(
              p.whyPhase.replaceAll('{phase}', _phaseName(d, status)),
              '${d.sets} × ${d.reps}',
            ),
            if (status != null && status.phaseId == d.phaseId)
              row(
                p.whyWeek,
                p.whyWeekValue
                    .replaceAll('{week}', '${status.week}')
                    .replaceAll('{weeks}', '${status.weeks}'),
              ),
            if (d.scale > 0 && d.scale < 1)
              row(p.whyLighter, '${(d.scale * 100).round()}%'),
            if (status != null && !status.detour)
              FlatRow(
                label: p.deloadNow,
                onTap: () async {
                  Navigator.pop(sheet);
                  await wp.startPhase(deload: true);
                },
              ),
          ],
        ),
      );
    },
  );
}
