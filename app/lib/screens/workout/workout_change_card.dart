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

/// The rows' tallest, about six of them: more scroll.
const _rowsMaxHeight = 290.0;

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
    final text = TextStyle(fontSize: t.size.bodyLg, color: t.text);
    final rule = Divider(height: 1, thickness: 1, color: t.hairline);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.panel,
        borderRadius: t.brSm,
        border: Border.all(color: t.outline),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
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
                    style: text.copyWith(color: t.muted),
                  ),
                ),
              ],
            ),
          ),
          rule,
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: _rowsMaxHeight),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final line in lines) ...[_ChangeRow(line), rule],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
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
          ),
        ],
      ),
    );
  }
}

/// One thing it changes, as a row of its own: what it's about on the left
/// ("Deadlift") and what becomes of it on the right ("275 → 285 lb, 3 × 3").
class _ChangeRow extends StatelessWidget {
  final String line;

  const _ChangeRow(this.line);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final style = TextStyle(fontSize: t.size.bodyLg, color: t.text);
    final at = line.indexOf(': ');
    final about = at < 0 ? line : line.substring(0, at);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(about, style: style.copyWith(fontWeight: t.weight.bold)),
          const SizedBox(width: 16),
          if (at >= 0)
            Expanded(
              child: Text.rich(
                t.figuresIn(line.substring(at + 2), style),
                textAlign: TextAlign.end,
              ),
            ),
        ],
      ),
    );
  }
}
