/// The note being written, over the status bar: what it is about (the set
/// you last did, or the whole workout), what you wrote about that lift
/// before, and the words. It lives in the bar, so it stays as you move
/// between pages, and its words are kept by the workout's provider until
/// saved.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../logic/exercises.dart';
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

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.workoutNotes;
    final wp = context.watch<WorkoutProvider>();
    // The set it can be about: the one chosen, or the default.
    final setId = wp.noteSetId.isNotEmpty ? wp.noteSetId : wp.defaultNoteSetId;
    final set = setId.isEmpty ? null : wp.proposedSetById(setId);
    final aboutSet = set != null && wp.noteSetId.isNotEmpty;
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
            if (set != null)
              FlatTabs(
                labels: [
                  c.aboutSet.replaceAll('{lift}', exerciseName(set.exercise)),
                  c.aboutWorkout,
                ],
                selected: aboutSet ? 0 : 1,
                onSelect: (i) => wp.setNoteAbout(i == 0 ? set.id : ''),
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
                autofocus: true,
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
