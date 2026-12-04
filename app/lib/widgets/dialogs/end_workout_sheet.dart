/// Ending a workout: the sheet that slides up to confirm it, with a box for
/// a last note on the workout, and the flow that ends it and opens the
/// summary.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../gen/copy.dart';
import '../../providers/workout_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/theme_spec.dart';
import '../common/transition_done.dart';

/// Ends through the same path as the watch: once the end is recorded,
/// [WorkoutProvider.onWorkoutEnded] opens the summary and any template offer.
/// A note written in the sheet is recorded on the workout first.
Future<void> endWorkout(BuildContext context) async {
  final wp = context.read<WorkoutProvider>();
  final note = await showEndWorkoutSheet(context);
  if (note == null) return;
  if (note.isNotEmpty) await wp.writeNote(note);
  await wp.endWorkout();
}

/// The words of a last note ('' for none) once confirmed; null when not.
/// Answers once the sheet has slid all the way away, so the summary that
/// follows never comes in while it is still going.
Future<String?> showEndWorkoutSheet(BuildContext context) async {
  final route = ModalBottomSheetRoute<String>(
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    settings: const RouteSettings(name: 'end_workout'),
    builder: (_) => const _EndSheet(),
  );
  final note = await Navigator.of(context, rootNavigator: true).push(route);
  if (note != null) await transitionDone(route);
  return note;
}

class _EndSheet extends StatefulWidget {
  const _EndSheet();

  @override
  State<_EndSheet> createState() => _EndSheetState();
}

class _EndSheetState extends State<_EndSheet> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = copy.endWorkoutSheet;
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      color: AppTheme.sheetColor(context),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTheme.sheetHandle(context, inset: 16),
              Text(
                c.title,
                style: TextStyle(
                  fontSize: context.tokens.size.title,
                  fontWeight: context.tokens.weight.heavy,
                ),
              ),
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
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(context, _note.text.trim()),
                style: FilledButton.styleFrom(
                  backgroundColor: colorScheme.error,
                  foregroundColor: colorScheme.onError,
                ),
                child: Text(c.confirm),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
