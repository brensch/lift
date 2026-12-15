/// Changes a friend (or their AI) sent, waiting for a yes: one card per
/// sender, on Home and the Program screen. The card says who and what
/// ("Sam (via Claude): New programme + 2 more"), opens to every step of
/// every change, and answers them all at once: Use these, or No thanks. A
/// change that no longer applies is greyed with why, and only dismissed.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/group.pb.dart' show TrainingPartner;
import '../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../gen/workout/v1/workout.pb.dart';
import '../logic/utils.dart' show dayDate;
import '../providers/multiplayer_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/workout_provider.dart';
import '../services/toast.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import 'common/flat.dart';
import 'suggestion_screen.dart' show programDiffRows;
import 'user_square.dart';

/// [changes] by who sent them, each sender's in the order they came.
List<List<Change>> changesBySender(List<Change> changes) {
  final by = <String, List<Change>>{};
  for (final c in changes) {
    (by[c.from] ??= []).add(c);
  }
  return by.values.toList();
}

/// Who sent [change] as a card names them: "Sam", or "Sam (via Claude)".
String senderName(Change change, User? user) {
  final name = user?.name ?? change.fromName;
  return change.via.isEmpty
      ? name
      : copy.changes.fromVia
            .replaceAll('{name}', name)
            .replaceAll('{via}', change.via);
}

/// [from] among the gym bros, for their square; null when not one.
User? senderUser(List<TrainingPartner> partners, String from) => partners
    .where((p) => 'person:${p.user.id}' == from)
    .map((p) => p.user)
    .firstOrNull;

/// The waiting changes' cards, a sender each, from the provider. Empty
/// while nothing waits.
List<Widget> waitingChangeCards(BuildContext context) {
  final wp = context.watch<WorkoutProvider>();
  final pending = wp.pendingChanges;
  if (pending.isEmpty) return const [];
  final partners = context.select<MultiplayerProvider, List<TrainingPartner>>(
    (m) => m.trainingPartners,
  );
  return [
    for (final group in changesBySender(pending))
      WaitingChangeCard(
        key: ValueKey('changes-${group.first.from}'),
        changes: group,
        user: senderUser(partners, group.first.from),
        onAnswer: wp.answerChanges,
      ),
  ];
}

class WaitingChangeCard extends StatefulWidget {
  /// One sender's waiting changes, oldest first.
  final List<Change> changes;

  /// The sender, when they're a gym bro: their name and square.
  final User? user;

  /// Answers these changes in order; says why when one doesn't apply.
  final Future<String?> Function(List<Change> changes, bool accept) onAnswer;

  const WaitingChangeCard({
    super.key,
    required this.changes,
    required this.onAnswer,
    this.user,
  });

  @override
  State<WaitingChangeCard> createState() => _WaitingChangeCardState();
}

class _WaitingChangeCardState extends State<WaitingChangeCard> {
  bool _open = false;
  bool _busy = false;

  Future<void> _answer(List<Change> changes, bool accept) async {
    setState(() => _busy = true);
    final problem = await widget.onAnswer(changes, accept);
    if (!mounted) return;
    setState(() => _busy = false);
    if (problem != null) showToast(msg: problem);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.changes;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final changes = widget.changes;
    final first = changes.first;
    final fitting = [
      for (final ch in changes)
        if (ch.problem.isEmpty) ch,
    ];
    final stale = [
      for (final ch in changes)
        if (ch.problem.isNotEmpty) ch,
    ];
    final moved = fitting.any(
      (ch) => ch.programMoved && ch.steps.any((s) => s.kind == 'set_program'),
    );
    final title = c.cardTitle
        .replaceAll('{from}', senderName(first, widget.user))
        .replaceAll('{title}', _titleOf(first));
    final more = changes.length > 1
        ? c.moreLine.replaceAll('{n}', '${changes.length - 1}')
        : '';
    final body = TextStyle(fontSize: t.size.body, color: t.text);
    final muted = TextStyle(fontSize: t.size.body, color: t.muted);
    const pad = EdgeInsets.symmetric(horizontal: FlatSection.margin);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              FlatSection.margin,
              14,
              FlatSection.margin - 4,
              8,
            ),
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
                Expanded(
                  child: Text(
                    '$title$more',
                    style: TextStyle(
                      fontSize: t.size.bodyLg,
                      fontWeight: t.weight.bold,
                      color: fitting.isEmpty ? t.muted : t.text,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  _open ? AppIcons.expandUp : AppIcons.expandDown,
                  size: 16,
                  color: t.muted,
                  semanticLabel: _open ? c.collapse : c.expand,
                ),
              ],
            ),
          ),
        ),
        if (moved)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FlatSection.margin,
              0,
              FlatSection.margin,
              8,
            ),
            child: Text(
              c.programMoved,
              style: TextStyle(fontSize: t.size.body, color: t.overdue),
            ),
          ),
        // Shut, a card of nothing that applies still says why.
        if (!_open && fitting.isEmpty)
          for (final ch in stale)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                FlatSection.margin,
                0,
                FlatSection.margin,
                8,
              ),
              child: Text(
                c.noLongerApplies.replaceAll('{problem}', ch.problem),
                style: muted,
              ),
            ),
        if (_open)
          for (final ch in changes)
            _ChangeBody(
              change: ch,
              unit: unit,
              busy: _busy,
              onDismiss: fitting.isEmpty ? null : () => _answer([ch], false),
              body: body,
              muted: muted,
            ),
        Padding(
          padding: pad.copyWith(bottom: 10),
          child: Row(
            children: [
              if (fitting.isNotEmpty) ...[
                FilledButton(
                  onPressed: _busy ? null : () => _answer(fitting, true),
                  child: Text(fitting.length == 1 ? c.acceptOne : c.acceptAll),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _busy ? null : () => _answer(fitting, false),
                  child: Text(c.decline, style: TextStyle(color: t.text)),
                ),
              ] else
                TextButton(
                  onPressed: _busy ? null : () => _answer(stale, false),
                  child: Text(c.dismiss, style: TextStyle(color: t.text)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// What a change is called on its card: its title, else what it does.
String _titleOf(Change change) {
  if (change.title.isNotEmpty) return change.title;
  for (final s in change.steps) {
    if (s.lines.isNotEmpty) return s.lines.first;
  }
  return copy.changes.untitled;
}

/// One change opened: its title and note, then each step; greyed with
/// why when it no longer applies.
class _ChangeBody extends StatelessWidget {
  final Change change;
  final WeightUnit unit;
  final bool busy;

  /// Declines this one alone: a stale change in a card with others that
  /// still apply. Null when the card's own button does it.
  final VoidCallback? onDismiss;
  final TextStyle body;
  final TextStyle muted;

  const _ChangeBody({
    required this.change,
    required this.unit,
    required this.busy,
    required this.onDismiss,
    required this.body,
    required this.muted,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.changes;
    final stale = change.problem.isNotEmpty;
    final text = stale ? muted : body;
    Widget padded(Widget child) => Padding(
      padding: const EdgeInsets.fromLTRB(
        FlatSection.margin,
        0,
        FlatSection.margin,
        6,
      ),
      child: child,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        padded(
          Text(
            _titleOf(change),
            style: text.copyWith(fontWeight: t.weight.bold),
          ),
        ),
        if (change.note.isNotEmpty) padded(Text(change.note, style: text)),
        if (stale) ...[
          padded(
            Text(
              c.noLongerApplies.replaceAll('{problem}', change.problem),
              style: muted,
            ),
          ),
          if (onDismiss != null)
            padded(
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: busy ? null : onDismiss,
                  child: Text(c.dismiss, style: TextStyle(color: t.text)),
                ),
              ),
            ),
        ],
        for (final step in change.steps)
          ..._step(context, step, stale: stale, text: text, padded: padded),
        const SizedBox(height: 6),
      ],
    );
  }

  List<Widget> _step(
    BuildContext context,
    ChangeStep step, {
    required bool stale,
    required TextStyle text,
    required Widget Function(Widget) padded,
  }) {
    final t = context.tokens;
    switch (step.kind) {
      case 'discard':
        final day = dayDate(
          DateTime.fromMillisecondsSinceEpoch(step.workoutStartedAtMs.toInt()),
        );
        return [
          padded(
            Text(
              copy.changes.discard
                  .replaceAll('{name}', step.workoutName)
                  .replaceAll('{date}', day),
              style: text.copyWith(color: stale ? t.muted : t.error),
            ),
          ),
        ];
      case 'set_program':
        return [
          for (final line in step.lines) padded(Text(line, style: text)),
          if (step.note.isNotEmpty && step.note != change.note)
            padded(Text(step.note, style: text)),
          if (step.hasDiff() && !stale)
            ...programDiffRows(context, step.diff, unit),
        ];
      default:
        return [
          for (final line in step.lines)
            padded(Text.rich(t.figuresIn(line, text))),
        ];
    }
  }
}
