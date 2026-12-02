/// Writing a workout note: a new one, or one changed. Returns the text to
/// keep ('' to remove the note), or null when nothing changes.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';

Future<String?> showWorkoutNoteDialog(
  BuildContext context, {
  String initial = '',
}) => showDialog<String>(
  context: context,
  builder: (_) => _NoteDialog(initial: initial),
);

class _NoteDialog extends StatefulWidget {
  final String initial;

  const _NoteDialog({required this.initial});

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
      content: TextField(
        controller: _text,
        autofocus: true,
        minLines: 3,
        maxLines: 8,
        maxLength: 2000,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: c.hint, counterText: ''),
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
