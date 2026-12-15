/// A change to the workout under way, sent by a friend (or their AI), as a
/// slim card on the lift it changes: their square, the numbers ("Brend's
/// Claude: Squat: 205 → 225 lb × 5 from set 3"), Use it or No. A light
/// buzz when it turns up; no timer: it goes when it's answered or lapses.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../services/toast.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/user_square.dart';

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
    final what = [
      for (final s in change.steps) ...s.lines,
    ].where((l) => l.isNotEmpty).join('; ');
    final line = c.workoutLine
        .replaceAll('{name}', who)
        .replaceAll('{what}', what);
    final style = TextStyle(fontSize: t.size.body, color: t.text);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.panel,
          borderRadius: t.brSm,
          border: Border.all(color: t.primary),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
          child: Row(
            children: [
              if (widget.user case final user?)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: UserSquare(
                    user: user,
                    size: 22,
                    emojiSize: t.size.small,
                  ),
                ),
              Expanded(child: Text.rich(t.figuresIn(line, style))),
              TextButton(
                onPressed: _busy ? null : () => _answer(false),
                child: Text(c.notNow, style: TextStyle(color: t.muted)),
              ),
              FilledButton(
                onPressed: _busy ? null : () => _answer(true),
                child: Text(c.useIt),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
