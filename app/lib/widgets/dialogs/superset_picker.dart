/// Pick the lifts to superset one with, mid-workout: the workout's other
/// lifts that still have sets to do, ticked in the order they're to go.
library;

import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../logic/exercises.dart';
import '../../providers/workout_provider.dart';
import '../../theme/theme_spec.dart';
import '../common/flat.dart';
import 'workout_page.dart';

/// The lifts picked to go with [exercise], in the order ticked; null when
/// the page is put away.
Future<List<String>?> pickSupersetLifts(
  BuildContext context,
  WorkoutProvider wp,
  String exercise,
) {
  final others = [
    for (final b in wp.exerciseBlocks)
      if (b.exercise != exercise &&
          b.sets.any((s) => !s.cancelled && !wp.isSetDone(s.id)))
        b.exercise,
  ];
  return pushWorkoutPage<List<String>>(
    context,
    provider: wp,
    page: _SupersetPicker(exercise: exercise, others: others),
  );
}

class _SupersetPicker extends StatefulWidget {
  final String exercise;
  final List<String> others;
  const _SupersetPicker({required this.exercise, required this.others});

  @override
  State<_SupersetPicker> createState() => _SupersetPickerState();
}

class _SupersetPickerState extends State<_SupersetPicker> {
  final List<String> _picked = [];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return FlatPage(
      title: copy.adjustWeight.supersetPickTitle.replaceAll(
        '{exercise}',
        exerciseName(widget.exercise),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Their own Material: the page's colour would hide their ink.
          for (final other in widget.others)
            Material(
              type: MaterialType.transparency,
              child: CheckboxListTile(
                title: Text(
                  exerciseName(other),
                  style: TextStyle(
                    fontSize: t.size.bodyLg,
                    fontWeight: t.weight.bold,
                    color: t.text,
                  ),
                ),
                value: _picked.contains(other),
                onChanged: (on) => setState(
                  () => on == true ? _picked.add(other) : _picked.remove(other),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: SizedBox(
              height: 56,
              child: FilledButton(
                onPressed: _picked.isEmpty
                    ? null
                    : () => Navigator.pop(context, List.of(_picked)),
                child: Text(copy.adjustWeight.supersetPickConfirm),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
