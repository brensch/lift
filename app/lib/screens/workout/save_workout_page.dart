/// Ending a workout, on a page of its own: what was done (its time, sets
/// and volume, and what of the plan wasn't), how it went (a rating), a last
/// note on it, then Save, Resume or Discard. "End workout" opens it, and
/// its time is the end's: the time spent here writing isn't training.
/// Saved, the summary takes its place. Left without saving (Resume, back),
/// the note is kept as a draft and the workout goes on.
library;

import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/session_state.dart';
import '../../logic/weight_units.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workout_provider.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/dialogs/discard_workout_dialog.dart';

/// Open the save page, the workout ending now: the tap's time.
void openSaveWorkout(BuildContext context) =>
    context.push('/workout/save', extra: DateTime.now().millisecondsSinceEpoch);

/// The answers to "How was it?", worst to best: rating 1 is the first.
/// Each a face and its word.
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

  /// 1 to 5; 0 while none is picked.
  int _rating = 0;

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
    final unit = context.watch<SettingsProvider>().weightUnit;
    final workout = wp.workout;
    final summary = wp.summary;

    final seconds = workout == null
        ? 0
        : ((widget.endedAtMs - workout.startedAtMs.toInt()) ~/ 1000)
              .clamp(0, 1 << 31)
              .toInt();
    final sets =
        summary?.exercises.fold<int>(0, (n, e) => n + e.totalSets) ?? 0;
    final volume = summary?.totalVolume.toDouble() ?? 0;
    final left = wp.proposedSets
        .where((s) => !wp.isSetDone(s.id) && !wp.isPassedWarmup(s))
        .length;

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
                  FlatMetricGrid(
                    bottomLine: true,
                    metrics: [
                      (c.time, formatDurationSummary(seconds), null),
                      (c.sets, '$sets', null),
                      (
                        c.volume,
                        formatWeight(volume, unit, includeUnit: true),
                        null,
                      ),
                    ],
                  ),
                  if (left > 0)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                      child: Text(
                        left == 1
                            ? c.setsLeftOne
                            : c.setsLeft.replaceAll('{n}', '$left'),
                        style: TextStyle(fontSize: t.size.body, color: t.muted),
                      ),
                    ),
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
                              picked: _rating == i + 1,
                              dimmed: _rating != 0 && _rating != i + 1,
                              // Tapped again, it's unsaid.
                              onTap: () => setState(
                                () => _rating = _rating == i + 1 ? 0 : i + 1,
                              ),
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
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => context.pop(),
                          child: Text(c.resume),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextButton(
                          onPressed: workout == null ? null : _discard,
                          style: TextButton.styleFrom(
                            foregroundColor: Theme.of(
                              context,
                            ).colorScheme.error,
                          ),
                          child: Text(c.discard),
                        ),
                      ),
                    ],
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
  final VoidCallback onTap;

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
        onTap: onTap,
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
                    color: picked ? t.text : t.muted,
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
