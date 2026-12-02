/// The note being written, over the status bar: what it is about (a set,
/// named exactly, or the whole workout), what you wrote about that lift
/// before, and the words. Opened from the Note box on the last set you
/// did, or from the log on the set or note tapped there. It lives in the bar, so it stays as you move
/// between pages, and its words are kept by the workout's provider until
/// saved.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../logic/exercises.dart';
import '../../logic/set_labels.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workout_provider.dart';
import '../../theme/theme_spec.dart';
import '../common/flat.dart';
import '../past_notes.dart';

class NoteComposer extends StatefulWidget {
  const NoteComposer({super.key});

  @override
  State<NoteComposer> createState() => _NoteComposerState();
}

class _NoteComposerState extends State<NoteComposer> {
  late final _text = TextEditingController(
    text: context.read<WorkoutProvider>().noteDraft,
  );

  final _focus = FocusNode();

  /// Opened, the words are where you type: focused (the keyboard up) once
  /// the box is on screen. Asked for in a frame of its own, as a tap on
  /// the page that opened it (a row in the log) may still be taking focus.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.workoutNotes;
    final wp = context.watch<WorkoutProvider>();
    final unit = context.watch<SettingsProvider>().weightUnit;
    // The set its set tab is on, and whether that tab is chosen.
    final target = wp.noteSetTarget;
    final set = target.isEmpty ? null : wp.proposedSetById(target);
    final aboutSet = set != null && wp.noteSetId.isNotEmpty;
    final editing = wp.noteEditing.isNotEmpty;
    // Exactly which set: which of how many, and its weight and reps as
    // done (as planned, if not yet).
    String? setLine() {
      if (set == null) return null;
      final done = wp.completedSets
          .where((c) => c.proposedSetId == set.id && c.endedAt > 0)
          .firstOrNull;
      final asDone = done == null
          ? set
          : (set.clone()
              ..targetWeight = done.actualWeight
              ..targetReps = done.actualReps);
      return [
        setLineFor(set, wp.proposedSets),
        setTextFor(asDone, unit),
      ].where((p) => p.isNotEmpty).join(' · ');
    }

    // A tap that misses the controls is the composer's, not the banner's
    // (which would take you back to the workout page).
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          color: t.panel,
          border: Border.all(color: t.outline.withValues(alpha: 0.5)),
          borderRadius: t.brMd,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // A note being changed stays on what it is about.
            if (set != null && !editing)
              FlatTabs(
                labels: [
                  c.aboutSet.replaceAll('{lift}', exerciseName(set.exercise)),
                  c.aboutWorkout,
                ],
                selected: aboutSet ? 0 : 1,
                onSelect: (i) => wp.setNoteAboutSet(i == 0),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Text(
                [
                  if (editing) c.editTitle,
                  if (aboutSet) ...[
                    if (editing) exerciseName(set.exercise),
                    setLine()!,
                  ] else
                    c.workoutNote,
                ].join(' · '),
                style: TextStyle(
                  fontSize: t.size.body,
                  fontWeight: t.weight.bold,
                  color: t.text,
                ),
              ),
            ),
            if (aboutSet)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 120),
                child: SingleChildScrollView(
                  child: PastNotes(
                    notes: wp.pastNotesFor(set.exercise),
                    inset: 12,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
              child: TextField(
                controller: _text,
                focusNode: _focus,
                minLines: 2,
                maxLines: 5,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (v) => wp.noteDraft = v,
                decoration: InputDecoration(
                  hintText: c.hint,
                  counterText: '',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (editing) ...[
                    TextButton(
                      onPressed: wp.deleteEditedNote,
                      child: Text(c.delete),
                    ),
                    const Spacer(),
                  ],
                  TextButton(onPressed: wp.closeNote, child: Text(c.cancel)),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      _text.clear();
                      wp.saveNote();
                    },
                    child: Text(c.save),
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
