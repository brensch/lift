/// A note on the workout under way, on a page of its own: what it is about
/// at the top (the lift and exactly which set, as done or as planned, or
/// the whole workout), the words under it, and Submit. Opened from the Note
/// button by the row in hand, or from the log (a set swiped, a note
/// tapped). Submitted, the note is in the log: from the log the page goes
/// back to it, otherwise the log takes its place. Left without submitting,
/// what was written is kept: a new note (or a draft) as a draft, a change
/// to a submitted note as that note.
library;

import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/exercises.dart';
import '../../logic/set_labels.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workout_provider.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../tutorial/sandbox_pages.dart';
import '../../tutorial/tutorial_target.dart';
import '../../widgets/common/flat.dart';

/// What the note page opens on: the set it is about ('' the whole
/// workout), the note to change (null: a new one), and whether it was
/// opened from the log (to go back to it).
typedef NoteTarget = ({String setId, WorkoutNote? note, bool fromLog});

/// Open the note page on [target].
void openNotePage(BuildContext context, NoteTarget target) {
  final sandbox = SandboxPages.maybeOf(context);
  if (sandbox == null) {
    context.push('/workout/note', extra: target);
    return;
  }
  sandbox.navigator.currentState?.push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/workout/note'),
      builder: (_) => NotePage(target: target, writes: sandbox.note),
    ),
  );
}

class NotePage extends StatefulWidget {
  final NoteTarget target;

  /// The tutorial's: what it writes for you, a letter at a time. Submitted
  /// it only closes; the log is the next thing to open.
  final String? writes;

  const NotePage({super.key, required this.target, this.writes});

  @override
  State<NotePage> createState() => _NotePageState();
}

class _NotePageState extends State<NotePage> {
  /// Read up front: on the way out (dispose) the page can't look it up.
  late final WorkoutProvider _wp;
  late final _text = TextEditingController(
    text: widget.target.note?.text ?? '',
  );

  /// About its set (true) or the whole workout: a new note's choice; a
  /// note written stays on what it is about.
  late bool _aboutSet = widget.target.setId.isNotEmpty;

  /// Writes [NotePage.writes].
  Timer? _typist;
  bool get _writing =>
      widget.writes != null && _text.text.length < widget.writes!.length;

  /// Submitted or deleted: nothing left to keep on the way out.
  bool _done = false;

  WorkoutNote? get _note => widget.target.note;

  @override
  void initState() {
    super.initState();
    _wp = context.read<WorkoutProvider>();
    if (widget.writes case final words?) {
      _typist = Timer.periodic(const Duration(milliseconds: 45), (timer) {
        setState(() => _text.text = words.substring(0, _text.text.length + 1));
        if (!_writing) timer.cancel();
      });
    }
  }

  @override
  void dispose() {
    _typist?.cancel();
    _keep();
    _text.dispose();
    super.dispose();
  }

  String get _setId => _aboutSet ? widget.target.setId : '';

  /// Left without submitting: what was written is kept, not lost. A new
  /// note or a draft as a draft; a submitted note changed as itself.
  void _keep() {
    if (_done || widget.writes != null) return;
    final text = _text.text.trim();
    final note = _note;
    if (text.isEmpty || text == note?.text) return;
    final wp = _wp;
    final setId = note?.setId ?? _setId;
    // After the tree is torn down: writing tells the pages to redraw.
    scheduleMicrotask(
      () =>
          wp.writeNote(text, noteId: note?.id ?? '', setId: setId, draft: true),
    );
  }

  Future<void> _submit() async {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    _done = true;
    final note = _note;
    await _wp.writeNote(
      text,
      noteId: note?.id ?? '',
      setId: note?.setId ?? _setId,
    );
    if (!mounted) return;
    if (widget.writes != null) {
      Navigator.pop(context);
    } else if (widget.target.fromLog) {
      context.pop();
    } else {
      context.pushReplacement('/workout/log');
    }
  }

  Future<void> _delete() async {
    final note = _note;
    if (note == null) return;
    _done = true;
    await _wp.writeNote('', noteId: note.id, setId: note.setId);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.workoutNotes;
    final wp = context.watch<WorkoutProvider>();
    final unit = context.watch<SettingsProvider>().weightUnit;
    final note = _note;
    final set = widget.target.setId.isEmpty
        ? null
        : wp.proposedSetById(widget.target.setId);
    final aboutSet = set != null && _aboutSet;

    // Exactly which set: which of how many, and its weight and reps as
    // done (as planned, if not yet).
    String setLine(ProposedSet set) {
      final done = wp.completedSets
          .where((c) => c.proposedSetId == set.id && c.endedAtMs > 0)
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

    final title = note == null
        ? c.title
        : note.draft
        ? c.draftTitle
        : c.editTitle;

    return Scaffold(
      appBar: AppBar(
        title: PageTitle(title),
        actions: [
          if (note != null)
            IconButton(
              tooltip: c.delete,
              onPressed: _delete,
              icon: Icon(AppIcons.delete, color: t.muted),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: TutorialTarget(
          id: 'note_page',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // A new note on a set can be about the whole workout instead.
              if (set != null && note == null)
                FlatTabs(
                  labels: [exerciseName(set.exercise), c.aboutWorkout],
                  selected: _aboutSet ? 0 : 1,
                  onSelect: (i) => setState(() => _aboutSet = i == 0),
                ),
              // What it is about.
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                decoration: BoxDecoration(
                  color: t.panel,
                  border: RowLines(t.hairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      aboutSet
                          ? exerciseName(set.exercise)
                          : (wp.workout?.name.isNotEmpty ?? false)
                          ? wp.workout!.name
                          : c.workoutNote,
                      style: TextStyle(
                        fontSize: t.size.subtitle,
                        fontWeight: t.weight.bold,
                        color: t.text,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text.rich(
                      t.figuresIn(
                        aboutSet ? setLine(set) : c.workoutNote,
                        TextStyle(fontSize: t.size.body, color: t.muted),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: TextField(
                    controller: _text,
                    autofocus: widget.writes == null,
                    readOnly: widget.writes != null,
                    expands: true,
                    maxLines: null,
                    maxLength: 2000,
                    textAlignVertical: TextAlignVertical.top,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(fontSize: t.size.bodyLg, color: t.text),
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
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: TutorialTarget(
                  id: 'note_submit',
                  radius: t.brMd,
                  grow: 4,
                  child: FilledButton(
                    onPressed: _text.text.trim().isEmpty || _writing
                        ? null
                        : _submit,
                    child: Text(c.submit),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
