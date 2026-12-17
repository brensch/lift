/// A change to the workout under way, waiting for a yes: always in the
/// bottom bar's drawer, next to your own box, so it never moves the lifts and
/// is in reach of a thumb. Who it's from, a row for each lift it changes, and
/// Deny or Accept. The same for anyone's: only who it's from differs. No
/// timer: it goes when it's answered or lapses.
library;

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

  Future<void> _answer(bool accept) async {
    // A second tap before the buttons are drawn disabled.
    if (_busy) return;
    setState(() => _busy = true);
    String? problem;
    try {
      problem = await widget.onAnswer([widget.change], accept);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    // Said even with the card gone: one that no longer applies goes as it
    // is answered.
    if (problem != null) showToast(msg: problem);
  }

  /// A button's word, whole on its one line however large the phone's text.
  Widget _label(String text) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1));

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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.workoutTitle,
                  style: text.copyWith(fontWeight: t.weight.bold),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        c.workoutFrom.replaceAll('{who}', who),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.copyWith(color: t.muted),
                      ),
                    ),
                    if (widget.user case final user?)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: UserSquare(
                          user: user,
                          size: 22,
                          emojiSize: t.size.small,
                        ),
                      ),
                  ],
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
                  for (final MapEntry(:key, :value) in _byLift(
                    lines,
                  ).entries) ...[_ChangeRow(key, value), rule],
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
                      child: _label(c.notNow),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: _busy ? null : () => _answer(true),
                      child: _label(c.useIt),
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

/// What [lines] say, by what they're about, in order: "Deadlift" with
/// "275 → 285 lb, 3 × 3" and "No warm-ups".
Map<String, List<String>> _byLift(List<String> lines) {
  final rows = <String, List<String>>{};
  for (final line in lines) {
    final at = line.indexOf(': ');
    final about = at < 0 ? line : line.substring(0, at);
    final row = rows[about] ??= [];
    if (at >= 0) row.add(line.substring(at + 2));
  }
  return rows;
}

/// One lift it changes, as a row of its own: the lift on the left and what
/// becomes of it on the right, a line for each thing.
class _ChangeRow extends StatelessWidget {
  final String about;
  final List<String> what;

  const _ChangeRow(this.about, this.what);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final style = TextStyle(fontSize: t.size.bodyLg, color: t.text);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth / 2),
              child: Text(
                about,
                style: style.copyWith(fontWeight: t.weight.bold),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final one in what)
                    Text.rich(
                      t.figuresIn(one, style),
                      textAlign: TextAlign.end,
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
