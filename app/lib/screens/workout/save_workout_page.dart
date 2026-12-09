/// Ending a workout, on a page of its own: how it went (a rating, which
/// rains its face down the screen when picked), a last note on it, then
/// Save or Discard (back goes back to it). "End workout" opens it, and
/// its time is the end's: the time spent here writing isn't training.
/// Saved, the summary takes its place. Left without saving (back),
/// the note is kept as a draft and the workout goes on.
library;

import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../providers/workout_provider.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/dialogs/discard_workout_dialog.dart';
import '../../widgets/emoji_shower.dart';

/// Open the save page, the workout ending now: the tap's time.
void openSaveWorkout(BuildContext context) =>
    context.push('/workout/save', extra: DateTime.now().millisecondsSinceEpoch);

/// The answers to "How was it?", worst to best, by rating: 0 to 4. Each a
/// face and its word.
List<(String, String)> get ratingFaces {
  final c = copy.saveWorkout;
  return [
    (c.rating1Face, c.rating1),
    (c.rating2Face, c.rating2),
    (c.rating3Face, c.rating3),
    (c.rating4Face, c.rating4),
    (c.rating5Face, c.rating5),
  ];
}

class SaveWorkoutPage extends StatefulWidget {
  /// When "End workout" was tapped: the time it is saved as ending.
  final int endedAtMs;

  const SaveWorkoutPage({super.key, required this.endedAtMs});

  @override
  State<SaveWorkoutPage> createState() => _SaveWorkoutPageState();
}

class _SaveWorkoutPageState extends State<SaveWorkoutPage> {
  /// Read up front: on the way out (dispose) the page can't look it up.
  late final WorkoutProvider _wp;

  /// A note on the whole workout left as a draft: this page finishes it.
  late final WorkoutNote? _draft;
  late final TextEditingController _text;

  /// 0 to 4; null while none is picked.
  int? _rating;

  /// Saved or thrown away: nothing to keep on the way out.
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _wp = context.read<WorkoutProvider>();
    _draft = _wp.workout?.notes
        .where((n) => n.draft && n.setId.isEmpty)
        .lastOrNull;
    _text = TextEditingController(text: _draft?.text ?? '');
  }

  @override
  void dispose() {
    _keep();
    _text.dispose();
    super.dispose();
  }

  /// Gone back to the workout: what was written is kept as a draft.
  void _keep() {
    if (_done) return;
    final text = _text.text.trim();
    final draft = _draft;
    if (text.isEmpty || text == draft?.text) return;
    final wp = _wp;
    // After the tree is torn down: writing tells the pages to redraw.
    scheduleMicrotask(
      () => wp.writeNote(text, noteId: draft?.id ?? '', draft: true),
    );
  }

  Future<void> _save() async {
    _done = true;
    final text = _text.text.trim();
    final draft = _draft;
    if (text.isNotEmpty) {
      await _wp.writeNote(text, noteId: draft?.id ?? '');
    } else if (draft != null) {
      // Emptied: the draft goes.
      await _wp.writeNote('', noteId: draft.id);
    }
    // The summary takes this page's place once the end is recorded.
    await _wp.endWorkout(endedAtMs: widget.endedAtMs, rating: _rating);
  }

  Future<void> _discard() async {
    if (!await confirmDiscardWorkout(context) || !mounted) return;
    _done = true;
    final router = GoRouter.of(context);
    if (await _wp.discardWorkout() && router.canPop()) router.pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.saveWorkout;
    final wp = context.watch<WorkoutProvider>();
    final workout = wp.workout;
    final faces = ratingFaces;

    return Scaffold(
      appBar: AppBar(title: PageTitle(c.title)),
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                children: [
                  _Label(c.ratingTitle),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      children: [
                        for (var i = 0; i < faces.length; i++)
                          Expanded(
                            child: _Face(
                              face: faces[i].$1,
                              label: faces[i].$2,
                              picked: _rating == i,
                              dimmed: _rating != null && _rating != i,
                              // Tapped again, it's unsaid; picked, it
                              // rains down the screen.
                              onTap: (from) {
                                final picked = _rating != i;
                                setState(() => _rating = picked ? i : null);
                                if (picked) {
                                  showEmojiShower(
                                    context,
                                    faces[i].$1,
                                    from,
                                    level: i / (faces.length - 1),
                                    // Mid (the cheese) squirts.
                                    squirt: i == 1,
                                  );
                                }
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  _Label(c.noteTitle),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: _text,
                      minLines: 4,
                      maxLines: null,
                      maxLength: 2000,
                      textCapitalization: TextCapitalization.sentences,
                      style: TextStyle(fontSize: t.size.bodyLg, color: t.text),
                      decoration: InputDecoration(
                        hintText: c.noteHint,
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    onPressed: workout == null ? null : _save,
                    child: Text(c.save),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: workout == null ? null : _discard,
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                    child: Text(c.discard),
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

/// A part's heading, in the page margins.
class _Label extends StatelessWidget {
  final String text;

  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
    child: SectionLabel(text),
  );
}

/// One answer to "How was it?": its face over its word, the picked one
/// marked and the others faded once one is.
class _Face extends StatelessWidget {
  final String face;
  final String label;
  final bool picked;
  final bool dimmed;

  /// Tapped, with where (its centre, on screen).
  final ValueChanged<Offset> onTap;

  const _Face({
    required this.face,
    required this.label,
    required this.picked,
    required this.dimmed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      selected: picked,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          final box = context.findRenderObject()! as RenderBox;
          onTap(box.localToGlobal(box.size.center(Offset.zero)));
        },
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: dimmed ? 0.35 : 1,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: picked ? t.panel : null,
              border: Border.all(color: picked ? t.text : t.hairline),
              borderRadius: BorderRadius.circular(t.radiusMd),
            ),
            child: Column(
              children: [
                Text(face, style: TextStyle(fontSize: t.size.titleLg)),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: t.size.small,
                    color: picked ? t.primary : t.muted,
                    fontWeight: picked ? t.weight.bold : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
