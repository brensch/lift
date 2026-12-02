/// Writing a workout note: a new one, or one changed. Returns the text to
/// keep ('' to remove the note), or null when nothing changes.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import 'past_notes.dart';

/// [past]: earlier notes on the set's lift, shown above the box.
Future<String?> showWorkoutNoteDialog(
  BuildContext context, {
  String initial = '',
  List<PastNote> past = const [],
}) => showDialog<String>(
  context: context,
  builder: (_) => _NoteDialog(initial: initial, past: past),
);

class _NoteDialog extends StatefulWidget {
  final String initial;
  final List<PastNote> past;

  const _NoteDialog({required this.initial, required this.past});

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = copy.workoutNotes;
    final editing = widget.initial.isNotEmpty;
    return AlertDialog(
      title: Text(editing ? c.editTitle : c.newTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.past.isNotEmpty) ...[
              PastNotes(notes: widget.past, inset: 0, openAll: false),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _text,
              autofocus: true,
              minLines: 3,
              maxLines: 8,
              maxLength: 2000,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(hintText: c.hint, counterText: ''),
            ),
          ],
        ),
      ),
      actions: [
        if (editing)
          TextButton(
            onPressed: () => Navigator.pop(context, ''),
            child: Text(c.delete),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(c.cancel),
        ),
        FilledButton(
          onPressed: () {
            final text = _text.text.trim();
            Navigator.pop(context, text.isEmpty && !editing ? null : text);
          },
          child: Text(c.save),
        ),
      ],
    );
  }
}
