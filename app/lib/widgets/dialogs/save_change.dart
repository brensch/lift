/// How a change to the workout under way is saved: one button at the foot of
/// its page. It is for this workout only; making the programme match is
/// offered once, on Save workout. Whether it can be made as it stands is the
/// core's answer, asked for as the page is changed.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../providers/workout_provider.dart';
import '../../theme/theme_spec.dart';

/// The button, for [edits]: [onSave] makes them; with none it is
/// [doneLabel], and [onDone] leaves.
class SaveChange extends StatefulWidget {
  final WorkoutProvider provider;
  final List<LiveEdit> edits;
  final Future<void> Function() onSave;

  final String doneLabel;
  final VoidCallback onDone;

  /// What it says in place of "Save".
  final String? saveLabel;

  /// A done set's record: not a change the core is asked about first.
  final bool unchecked;

  /// Why the core refuses it, when it does: the reps at their pace don't fit
  /// before the next set.
  final bool tooLong;

  const SaveChange({
    super.key,
    required this.provider,
    required this.edits,
    required this.onSave,
    required this.doneLabel,
    required this.onDone,
    this.saveLabel,
    this.unchecked = false,
    this.tooLong = false,
  });

  @override
  State<SaveChange> createState() => _SaveChangeState();
}

class _SaveChangeState extends State<SaveChange> {
  /// Whether the change as it stands can be made; null until the core says.
  bool? _ok;
  bool _asking = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    unawaited(_ask());
  }

  @override
  void didUpdateWidget(SaveChange old) {
    super.didUpdateWidget(old);
    unawaited(_ask());
  }

  /// Ask of the latest edits: one question out at a time, then of whatever
  /// they have become since.
  Future<void> _ask() async {
    if (_asking) return;
    _asking = true;
    try {
      while (mounted) {
        final edits = widget.edits;
        if (edits.isEmpty || widget.unchecked) {
          setState(() => _ok = edits.isEmpty ? null : true);
          return;
        }
        final ok = await widget.provider.checkLive(edits) != null;
        if (!mounted) return;
        setState(() => _ok = ok);
        if (_same(edits, widget.edits)) return;
      }
    } finally {
      _asking = false;
    }
  }

  static bool _same(List<LiveEdit> a, List<LiveEdit> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.onSave();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.liveEdit;
    final dirty = widget.edits.isNotEmpty;
    final label = dirty ? widget.saveLabel ?? c.save : widget.doneLabel;
    final onTap = !dirty
        ? widget.onDone
        : (_ok ?? false) && !_saving
        ? _save
        : null;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.background,
        border: Border(top: BorderSide(color: t.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (dirty && _ok == false)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    widget.tooLong ? c.refusedPace : c.refused,
                    style: TextStyle(fontSize: t.size.small, color: t.muted),
                  ),
                ),
              ),
            SizedBox(
              height: 56,
              child: FilledButton(
                onPressed: onTap,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label, maxLines: 1),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
