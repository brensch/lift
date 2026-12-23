/// How a change to the workout under way is saved: "Just today" or "From now
/// on", pinned at the foot of its page, or the one of them that means
/// something. What can be kept is the core's answer, asked for as the page is
/// changed, and so is the line said before it is tapped.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../providers/workout_provider.dart';
import '../../theme/theme_spec.dart';

/// Which buttons a change is given.
enum KeepChoice {
  /// One, "Save": nothing to choose.
  save,

  /// Only "Just today": none of it can be kept.
  today,

  /// Both.
  both;

  /// What the core's answer to a change, asked as if it were kept, leaves
  /// to choose.
  static KeepChoice of(EditLiveResponse checked) {
    if (!checked.canKeep) return save;
    final states = checked.fields.map((f) => f.state).toSet();
    if (states.contains(KeptState.KEPT_STATE_KEPT)) return both;
    if (states.isNotEmpty &&
        states.every((s) => s == KeptState.KEPT_STATE_CARRIES_ON)) {
      return save;
    }
    return today;
  }
}

/// The buttons, for [edits]. [onSave] makes them, kept or not; with no edits
/// there is one, [doneLabel], and [onDone] leaves.
class KeepButtons extends StatefulWidget {
  final WorkoutProvider provider;
  final List<LiveEdit> edits;
  final Future<void> Function(bool keep) onSave;

  /// What the one button says, and does, with nothing changed; none when
  /// null.
  final String? doneLabel;
  final VoidCallback? onDone;

  /// What "Save" says where there is nothing to choose.
  final String? saveLabel;

  /// Nothing here can be kept (a warmup, a done set): "Save".
  final bool plain;

  /// A done set's record: not a change the core is asked about first.
  final bool unchecked;

  /// Why the core refuses it, when it does: the reps at their pace don't fit
  /// before the next set.
  final bool tooLong;

  const KeepButtons({
    this.unchecked = false,
    this.tooLong = false,
    super.key,
    required this.provider,
    required this.edits,
    required this.onSave,
    this.doneLabel,
    this.onDone,
    this.saveLabel,
    this.plain = false,
  });

  @override
  State<KeepButtons> createState() => _KeepButtonsState();
}

class _KeepButtonsState extends State<KeepButtons> {
  /// What the core last said; null until it has.
  KeepChoice? _choice;
  List<String> _lines = const [];

  /// The change as it stands can't be made.
  bool _refused = false;
  bool _asking = false;
  bool _saving = false;

  bool get _plain => widget.plain || !widget.provider.mayKeep;

  @override
  void initState() {
    super.initState();
    unawaited(_ask());
  }

  @override
  void didUpdateWidget(KeepButtons old) {
    super.didUpdateWidget(old);
    unawaited(_ask());
  }

  /// Ask what the latest edits come to: one question out at a time, then
  /// whatever they have become since.
  Future<void> _ask() async {
    if (_asking) return;
    _asking = true;
    try {
      while (mounted) {
        final edits = widget.edits;
        if (edits.isEmpty) {
          setState(() {
            _choice = null;
            _lines = const [];
            _refused = false;
          });
          return;
        }
        if (widget.unchecked) {
          setState(() => _choice = KeepChoice.save);
          return;
        }
        final keep = await widget.provider.checkLive(edits, keep: !_plain);
        final checked =
            keep ?? (_plain ? null : await widget.provider.checkLive(edits));
        if (!mounted) return;
        setState(() {
          _refused = checked == null;
          _choice = _plain
              ? KeepChoice.save
              : keep == null
              ? KeepChoice.today
              : KeepChoice.of(keep);
          _lines = keep?.lines ?? const [];
        });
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

  Future<void> _save(bool keep) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(keep);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.keep;
    final dirty = widget.edits.isNotEmpty;
    final choice = _choice;
    final ready = !_saving && !_refused && choice != null;
    Widget filled(String label, VoidCallback? onTap) =>
        FilledButton(onPressed: onTap, child: _label(label));
    final List<Widget> buttons;
    if (!dirty) {
      buttons = [
        if (widget.doneLabel case final label?) filled(label, widget.onDone),
      ];
    } else {
      buttons = switch (choice ??
          (_plain ? KeepChoice.save : KeepChoice.both)) {
        KeepChoice.save => [
          filled(widget.saveLabel ?? c.save, ready ? () => _save(false) : null),
        ],
        KeepChoice.today => [
          filled(c.today, ready ? () => _save(false) : null),
        ],
        KeepChoice.both => [
          OutlinedButton(
            onPressed: ready ? () => _save(false) : null,
            child: _label(c.today),
          ),
          filled(c.always, ready ? () => _save(true) : null),
        ],
      };
    }
    if (buttons.isEmpty) return const SizedBox.shrink();
    // Side by side; one over the other where big text wouldn't fit.
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final lines = _refused
        ? [widget.tooLong ? c.refusedPace : c.refused]
        : _lines;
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
            if (dirty)
              for (final line in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      line,
                      style: TextStyle(fontSize: t.size.small, color: t.muted),
                    ),
                  ),
                ),
            if (stacked)
              for (final (i, b) in buttons.indexed)
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: b,
                  ),
                )
            else
              Row(
                children: [
                  for (final (i, b) in buttons.indexed) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Expanded(child: SizedBox(height: 56, child: b)),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }

  static Widget _label(String text) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1));
}

/// Ask before [edits] (a lift taken out, swapped or added): what they do, and
/// the same choice as a page's. The answer is whether to keep them; null when
/// put away.
Future<bool?> askKeep(
  BuildContext context,
  WorkoutProvider provider, {
  required String title,
  String body = '',
  required String confirm,
  required List<LiveEdit> edits,
}) => showDialog<bool>(
  context: context,
  builder: (dialog) {
    final t = dialog.tokens;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: t.size.titleLg,
                      fontWeight: t.weight.heavy,
                      color: t.text,
                    ),
                  ),
                  if (body.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      body,
                      style: TextStyle(fontSize: t.size.body, color: t.muted),
                    ),
                  ],
                ],
              ),
            ),
            KeepButtons(
              provider: provider,
              edits: edits,
              saveLabel: confirm,
              onSave: (keep) async => Navigator.pop(dialog, keep),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(copy.keep.cancel),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  },
);
