/// Every note written about a set of one lift, newest first under the month
/// it was written in: when, the set as it was done, and the note. A note
/// from a finished workout opens that workout.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/exercises.dart';
import '../logic/utils.dart';
import '../logic/weight_units.dart';
import '../providers/settings_provider.dart';
import '../providers/workout_provider.dart';
import '../services/workout_service.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import 'reload_on_account_change.dart';
import 'completed_workout_screen.dart';
import 'open_loaded.dart';

/// Open a lift's notes loaded ([openLoaded]).
Future<void> openExerciseNotes(BuildContext context, String exercise) {
  final service = context.read<WorkoutServiceWrapper>();
  return openLoaded(
    context,
    '/exercise/$exercise/notes',
    () => service.listExerciseNotes(exercise),
  );
}

class ExerciseNotesScreen extends StatefulWidget {
  final String exercise;

  /// The notes, read before the page opened ([openExerciseNotes]).
  final List<PastNote>? loaded;

  const ExerciseNotesScreen({super.key, required this.exercise, this.loaded});

  @override
  State<ExerciseNotesScreen> createState() => _ExerciseNotesScreenState();
}

class _ExerciseNotesScreenState extends State<ExerciseNotesScreen>
    with ReloadOnAccountChange {
  late List<PastNote>? _notes = widget.loaded;

  @override
  void initState() {
    super.initState();
    if (_notes == null) _load();
  }

  @override
  void reload() => _load();

  Future<void> _load() async {
    try {
      final notes = await context
          .read<WorkoutServiceWrapper>()
          .listExerciseNotes(widget.exercise);
      if (mounted) setState(() => _notes = notes);
    } catch (e) {
      debugPrint('Loading the notes on ${widget.exercise} failed: $e');
      if (mounted) setState(() => _notes = const []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final notes = _notes;
    final title = copy.workoutNotes.liftNotesTitle.replaceAll(
      '{lift}',
      exerciseName(widget.exercise),
    );
    final Widget body;
    if (notes == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (notes.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            copy.workoutNotes.liftNotesEmpty,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: t.size.body, color: t.muted),
          ),
        ),
      );
    } else {
      // Newest first, under the month each was written in.
      final rows = <Object>[];
      String? month;
      for (final n in notes) {
        final m = monthYear(_when(n));
        if (m != month) rows.add(month = m);
        rows.add(n);
      }
      body = ListView.builder(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: rows.length,
        itemBuilder: (context, i) => switch (rows[i]) {
          final String heading => FlatHeading(heading),
          final PastNote n => _NoteRow(note: n),
          _ => const SizedBox.shrink(),
        },
      );
    }
    return Scaffold(
      appBar: AppBar(title: PageTitle(title)),
      body: SafeArea(top: false, child: body),
    );
  }
}

DateTime _when(PastNote n) =>
    DateTime.fromMillisecondsSinceEpoch(n.atMs.toInt());

/// One note: the day and the set as it was done on a line over it, the note
/// on as many lines as it takes. A finished workout's opens it.
class _NoteRow extends StatelessWidget {
  final PastNote note;

  const _NoteRow({required this.note});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final active = context.watch<WorkoutProvider>().workout?.id;
    final finished = note.workoutId.isNotEmpty && note.workoutId != active;
    final when = _when(note);
    String two(int n) => n.toString().padLeft(2, '0');
    final set = note.weight > 0
        ? '${formatWeight(note.weight, unit, includeUnit: true)} × ${note.reps}'
        : '${note.reps}';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: finished ? () => openPastWorkout(context, note.workoutId) : null,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: t.hairline)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2, right: 12),
                child: Icon(AppIcons.note, size: t.size.body, color: t.muted),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      t.figuresIn(
                        '${relativeDay(when)} ${two(when.hour)}:${two(when.minute)}'
                        ' · $set',
                        TextStyle(
                          fontSize: t.size.small,
                          fontWeight: t.weight.bold,
                          color: t.muted,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      note.text,
                      style: TextStyle(fontSize: t.size.body, color: t.text),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
