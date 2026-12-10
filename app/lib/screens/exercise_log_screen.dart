/// A lift's log: every session of it and every note written on its sets,
/// newest first in one timeline, each dated in full. Pills at the top show
/// the sessions, the notes or both. A session opens its workout, and so
/// does a note from a finished one.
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

/// What the log shows: the lift's sessions and the notes on it.
typedef ExerciseLog = ({
  List<ExerciseProgressPoint> sessions,
  List<PastNote> notes,
});

/// Read [exercise]'s log.
Future<ExerciseLog> readExerciseLog(
  WorkoutServiceWrapper service,
  String exercise,
) async {
  final progress = await service.getExerciseProgress();
  final notes = await service.listExerciseNotes(exercise);
  final lift = progress.exercises
      .where((e) => e.exercise == exercise)
      .firstOrNull;
  return (sessions: lift?.points ?? <ExerciseProgressPoint>[], notes: notes);
}

/// Open a lift's log loaded ([openLoaded]).
Future<void> openExerciseLog(BuildContext context, String exercise) {
  final service = context.read<WorkoutServiceWrapper>();
  return openLoaded(
    context,
    '/exercise/$exercise/log',
    () => readExerciseLog(service, exercise),
  );
}

class ExerciseLogScreen extends StatefulWidget {
  final String exercise;

  /// The log, read before the page opened ([openExerciseLog]).
  final ExerciseLog? loaded;

  const ExerciseLogScreen({super.key, required this.exercise, this.loaded});

  @override
  State<ExerciseLogScreen> createState() => _ExerciseLogScreenState();
}

class _ExerciseLogScreenState extends State<ExerciseLogScreen>
    with ReloadOnAccountChange {
  late ExerciseLog? _log = widget.loaded;
  bool _lifts = true;
  bool _notes = true;

  @override
  void initState() {
    super.initState();
    if (_log == null) _load();
  }

  @override
  void reload() => _load();

  Future<void> _load() async {
    try {
      final log = await readExerciseLog(
        context.read<WorkoutServiceWrapper>(),
        widget.exercise,
      );
      if (mounted) setState(() => _log = log);
    } catch (e) {
      debugPrint('Loading the log of ${widget.exercise} failed: $e');
      if (mounted) {
        setState(() => _log = (sessions: const [], notes: const []));
      }
    }
  }

  /// A pill turned off or on; one stays on, so the page is never empty
  /// by choice.
  void _toggle({required bool lifts}) => setState(() {
    if (lifts) {
      if (_lifts && !_notes) return;
      _lifts = !_lifts;
    } else {
      if (_notes && !_lifts) return;
      _notes = !_notes;
    }
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.exerciseLog;
    final log = _log;
    // Newest first: sessions and notes by when they were.
    final rows = <(int, Object)>[
      if (log != null && _lifts)
        for (final s in log.sessions) (s.dateMs.toInt(), s),
      if (log != null && _notes)
        for (final n in log.notes) (n.atMs.toInt(), n),
    ]..sort((a, b) => b.$1.compareTo(a.$1));

    Widget pill(String key, String label, bool on, VoidCallback onTap) =>
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: GestureDetector(
            key: ValueKey('log-pill-$key'),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: on ? t.text : Colors.transparent,
                borderRadius: t.brSm,
                border: Border.all(color: on ? t.text : t.hairline),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: t.size.small,
                  fontWeight: t.weight.bold,
                  color: on ? Theme.of(context).colorScheme.surface : t.muted,
                ),
              ),
            ),
          ),
        );

    final Widget list;
    if (log == null) {
      list = const Center(child: CircularProgressIndicator());
    } else if (rows.isEmpty) {
      list = Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            c.empty,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: t.size.body, color: t.muted),
          ),
        ),
      );
    } else {
      list = ListView.builder(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: rows.length,
        itemBuilder: (context, i) => switch (rows[i].$2) {
          final ExerciseProgressPoint s => _SessionRow(session: s),
          final PastNote n => _NoteRow(note: n),
          _ => const SizedBox.shrink(),
        },
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: PageTitle(
          c.title.replaceAll('{lift}', exerciseName(widget.exercise)),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: t.hairline)),
              ),
              child: Row(
                children: [
                  pill('lifts', c.lifts, _lifts, () => _toggle(lifts: true)),
                  pill('notes', c.notes, _notes, () => _toggle(lifts: false)),
                ],
              ),
            ),
            Expanded(child: list),
          ],
        ),
      ),
    );
  }
}

/// One session: the day, the heaviest set, and its sets and volume. It
/// opens the workout it was in.
class _SessionRow extends StatelessWidget {
  final ExerciseProgressPoint session;

  const _SessionRow({required this.session});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final when = DateTime.fromMillisecondsSinceEpoch(session.dateMs.toInt());
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('log-session-${session.dateMs}'),
        onTap: session.workoutId.isEmpty
            ? null
            : () => openPastWorkout(context, session.workoutId),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: t.hairline)),
          ),
          child: Row(
            children: [
              Text(
                numericDate(when),
                style: t.mono(
                  TextStyle(
                    color: t.muted,
                    fontSize: t.size.small,
                    fontWeight: t.weight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  '${formatWeight(session.topWeight, unit, includeUnit: true)} × ${session.topReps}',
                  style: t.mono(
                    TextStyle(
                      fontWeight: t.weight.heavy,
                      fontSize: t.size.body,
                      color: t.text,
                    ),
                  ),
                ),
              ),
              Text.rich(
                t.figuresIn(
                  copy.exercise.sessionLine
                      .replaceAll('{sets}', '${session.sets}')
                      .replaceAll(
                        '{volume}',
                        '${compactVolume(session.volume, unit)} ${weightUnitSuffix(unit)}',
                      ),
                  TextStyle(color: t.muted, fontSize: t.size.small),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One note: the day and time and the set as it was done on a line over
/// it, the note on as many lines as it takes. A finished workout's opens
/// it.
class _NoteRow extends StatelessWidget {
  final PastNote note;

  const _NoteRow({required this.note});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final active = context.watch<WorkoutProvider>().workout?.id;
    final finished = note.workoutId.isNotEmpty && note.workoutId != active;
    final when = DateTime.fromMillisecondsSinceEpoch(note.atMs.toInt());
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
                        '${numericDate(when)} ${two(when.hour)}:${two(when.minute)}'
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
