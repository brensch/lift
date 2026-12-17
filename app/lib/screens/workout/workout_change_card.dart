/// A change to the workout under way, waiting for a yes: always in the
/// bottom bar, right above your own box, so it never moves the lifts and is
/// in reach of a thumb. Who it's from, a line for each thing it changes, and
/// Deny or Accept. The same for anyone's: only who it's from differs. A light
/// buzz when it turns up; no timer: it goes when it's answered or lapses.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../services/toast.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/user_square.dart';

/// Lines shown before the rest wait behind a tap.
const _linesShown = 3;

class WorkoutChangeCard extends StatefulWidget {
  final Change change;

  /// The sender, when they're a gym bro: their name and square.
  final User? user;

  /// Answers it; says why when it doesn't apply.
  final Future<String?> Function(List<Change> changes, bool accept) onAnswer;

  const WorkoutChangeCard({
    super.key,
    required this.change,
    required this.onAnswer,
    this.user,
  });

  @override
  State<WorkoutChangeCard> createState() => _WorkoutChangeCardState();
}

class _WorkoutChangeCardState extends State<WorkoutChangeCard> {
  bool _busy = false;

  /// Every line shown, not only the first few.
  bool _open = false;

  @override
  void initState() {
    super.initState();
    // Each change is a card of its own (keyed by its id): this buzzes once
    // as it appears, never on a rebuild.
    HapticFeedback.lightImpact();
  }

  Future<void> _answer(bool accept) async {
    setState(() => _busy = true);
    String? problem;
    try {
      problem = await widget.onAnswer([widget.change], accept);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (problem != null && mounted) showToast(msg: problem);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.changes;
    final change = widget.change;
    final person = widget.user?.name ?? change.fromName;
    final who = change.via.isEmpty
        ? person
        : c.senderVia
              .replaceAll('{name}', person)
              .replaceAll('{via}', change.via);
    final lines = [
      for (final s in change.steps) ...s.lines,
    ].where((l) => l.isNotEmpty).toList();
    final shown = _open || lines.length <= _linesShown + 1
        ? lines
        : lines.take(_linesShown).toList();
    final hidden = lines.length - shown.length;
    final text = TextStyle(fontSize: t.size.bodyLg, color: t.text);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.panel,
        borderRadius: t.brSm,
        border: Border.all(color: t.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (widget.user case final user?)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: UserSquare(
                      user: user,
                      size: 24,
                      emojiSize: t.size.small,
                    ),
                  ),
                Expanded(
                  child: Text(
                    who,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.copyWith(fontWeight: t.weight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final line in shown)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _ChangeLine(line),
              ),
            if (hidden > 0)
              InkWell(
                onTap: () => setState(() => _open = true),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    c.moreLine.replaceAll('{n}', '$hidden').trim(),
                    style: text.copyWith(color: t.primary),
                  ),
                ),
              ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: _busy ? null : () => _answer(false),
                      child: Text(c.notNow),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: _busy ? null : () => _answer(true),
                      child: Text(c.useIt),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One thing it changes: the lift on the left and what becomes of it on the
/// right ("Squat", "185 → 195 lb from here"); words alone when it's not a
/// lift's numbers ("Add Barbell Row").
class _ChangeLine extends StatelessWidget {
  final String line;

  const _ChangeLine(this.line);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final style = TextStyle(fontSize: t.size.bodyLg, color: t.text);
    final at = line.indexOf(': ');
    if (at < 0) return Text.rich(t.figuresIn(line, style));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(line.substring(0, at), style: style),
        const SizedBox(width: 16),
        Expanded(
          child: Text.rich(
            t.figuresIn(line.substring(at + 2), style),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}
