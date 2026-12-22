/// The controls the hand editors of the program are built from: a switch
/// row, the save bar, and saving a changed document with its problems
/// shown. Numbers are number lines, choices are choices (widgets/common).
library;

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../logic/say_error.dart';
import '../../gen/copy.dart';
import '../../providers/workout_provider.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/flat.dart';

/// A yes-or-no as a full-width row.
class SwitchRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const SwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(FlatSection.margin, 2, 8, 2),
      decoration: BoxDecoration(border: RowLines(t.hairline)),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: TextStyle(fontSize: t.size.body)),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// An editor that knows when it holds changes not yet saved: Save waits
/// for one, and back with one asks first.
///
/// [editing] is all the page would save, compared as JSON with what it was
/// when the page first had it (or was last [kept]); null while there is
/// nothing yet.
mixin Unsaved<T extends StatefulWidget> on State<T> {
  String? _kept;

  /// All the page would save; null while it has nothing yet.
  Object? get editing;

  static String _encode(Object? o) =>
      jsonEncode(o, toEncodable: (v) => v.toString());

  /// Whether anything changed since the page had it, or since [kept].
  bool get edited {
    final now = editing;
    if (now == null) return false;
    final text = _encode(now);
    _kept ??= text;
    return text != _kept;
  }

  /// What the page holds now is what is saved: after reading it again.
  void kept() => _kept = null;

  /// [page], asking before back leaves changes unsaved.
  Widget guardUnsaved(Widget page) => PopScope(
    canPop: !edited,
    onPopInvokedWithResult: (didPop, result) async {
      if (didPop) return;
      final u = copy.unsaved;
      final leave = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(u.title),
          content: Text(u.body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(u.stay),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(u.leave),
            ),
          ],
        ),
      );
      if (leave == true && mounted) Navigator.pop(context, result);
    },
    child: page,
  );
}

/// The Save button along the bottom, over a hairline; it waits for a
/// change ([edited]).
class SaveBar extends StatelessWidget {
  final VoidCallback? onSave;
  final bool busy;

  /// Whether there is anything to save.
  final bool edited;

  const SaveBar({
    super.key,
    required this.onSave,
    required this.edited,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(border: RowLines(t.hairline, under: false)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            FlatSection.margin,
            12,
            FlatSection.margin,
            12,
          ),
          child: SizedBox(
            height: 54,
            child: FilledButton(
              onPressed: busy || !edited ? null : onSave,
              child: busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      copy.rules.save,
                      style: TextStyle(fontWeight: t.weight.heavy),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The program's document, read before an editor opens so the editor comes
/// in whole on its first frame; null when it can't be read (the editor
/// reads it itself, and shows why).
Future<Map<String, dynamic>?> documentForEditor(BuildContext context) async {
  try {
    return await context.read<WorkoutProvider>().programDocument();
  } catch (_) {
    return null;
  }
}

/// Set [doc] as the program; true when it was. The core's problems, or
/// what went wrong, are shown when it wasn't.
Future<bool> saveDocument(
  BuildContext context,
  Map<String, dynamic> doc,
) async {
  final wp = context.read<WorkoutProvider>();
  final messenger = ScaffoldMessenger.of(context);
  void tell(String text) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  final r = copy.rules;
  try {
    final errors = await wp.setProgramDocument(doc);
    if (errors.isEmpty) {
      return true;
    }
    tell(
      errors
          .map(
            (e) => r.problem
                .replaceAll('{path}', e.path)
                .replaceAll('{message}', e.message),
          )
          .join('\n'),
    );
  } catch (e) {
    tell(r.failed.replaceAll('{error}', sayError(e)));
  }
  return false;
}
