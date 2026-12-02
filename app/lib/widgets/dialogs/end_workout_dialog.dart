/// Ending a workout: the confirmation dialog, with a box for a last note on
/// the workout, and the flow that ends it and opens the summary.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../providers/workout_provider.dart';
import '../../gen/copy.dart';
import '../../theme/theme_spec.dart';

/// Ends through the same path as the watch: once the end is recorded,
/// [WorkoutProvider.onWorkoutEnded] opens the summary and any template offer.
/// A note written in the dialog is recorded on the workout first.
Future<void> endWorkout(BuildContext context) async {
  final note = await showEndWorkoutConfirmDialog(context);
  if (note == null || !context.mounted) return;
  final wp = context.read<WorkoutProvider>();
  if (note.isNotEmpty) await wp.writeNote(note);
  await wp.endWorkout();
}

/// The words of a last note ('' for none) once confirmed; null when not.
Future<String?> showEndWorkoutConfirmDialog(BuildContext context) =>
    showDialog<String>(context: context, builder: (_) => const _EndDialog());

class _EndDialog extends StatefulWidget {
  const _EndDialog();

  @override
  State<_EndDialog> createState() => _EndDialogState();
}

class _EndDialogState extends State<_EndDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = copy.endWorkoutDialog;
    final colorScheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(
        c.title,
        style: TextStyle(fontWeight: context.tokens.weight.heavy),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(c.body),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              minLines: 2,
              maxLines: 5,
              maxLength: 2000,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: copy.workoutNotes.endHint,
                counterText: '',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(c.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _note.text.trim()),
          style: FilledButton.styleFrom(
            backgroundColor: colorScheme.error,
            foregroundColor: colorScheme.onError,
          ),
          child: Text(c.confirm),
        ),
      ],
    );
  }
}
