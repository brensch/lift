/// Changes a friend (or their AI) sent, waiting for a yes: one row per
/// sender, on Home and the Program screen, saying who and what ("From Sam
/// (via Claude): Programme changes + 2 more"). Tapped, their page: every
/// step of every change, answered all at once, Use these or No thanks. A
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
      ),
  ];
}

class WaitingChangeCard extends StatelessWidget {
  /// One sender's waiting changes, oldest first.
  final List<Change> changes;

  /// The sender, when they're a gym bro: their name and square.
  final User? user;

  const WaitingChangeCard({super.key, required this.changes, this.user});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.changes;
    final first = changes.first;
    final fits = changes.any((ch) => ch.problem.isEmpty);
    final more = changes.length > 1
        ? c.moreLine.replaceAll('{n}', '${changes.length - 1}')
        : '';
    // "From {user}:": what is either side of the person, as a suggestion's
    // row on Home says it.
    final [before, after] = copy.suggestions.homeFrom.split('{user}');
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChangesScreen(from: first.from, user: user),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          FlatSection.margin,
          14,
          FlatSection.margin - 4,
          14,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontSize: t.size.bodyLg,
                    fontWeight: t.weight.bold,
                    color: fits ? t.text : t.muted,
                  ),
                  children: [
                    TextSpan(
                      text: '${before.trimRight()} ',
                      style: TextStyle(color: t.muted),
                    ),
                    if (user case final user?)
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: UserSquare(
                            user: user,
                            size: 22,
                            emojiSize: t.size.small,
                          ),
                        ),
                      ),
                    TextSpan(text: '${senderName(first, user)}$after '),
                    TextSpan(
                      text: '${titleOfChange(first)}$more',
                      style: TextStyle(color: fits ? t.primary : t.muted),
                    ),
                  ],
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Icon(AppIcons.opensPage, size: 16, color: t.muted),
          ],
        ),
      ),
    );
  }
}

/// One sender's waiting changes, whole: who, each change's note and
/// steps, and the answer at the bottom, in reach however long they are.
/// Read from the provider, so it opens whole and closes once answered.
class ChangesScreen extends StatefulWidget {
  /// Whose changes: a change's `from`.
  final String from;

  /// The sender, when they're a gym bro: their name and square.
  final User? user;

  /// Answers changes in order, saying why one didn't apply; the
  /// provider's own unless given (a test's).
  final Future<String?> Function(List<Change> changes, bool accept)? onAnswer;

  const ChangesScreen({
    super.key,
    required this.from,
    this.user,
    this.onAnswer,
  });

  @override
  State<ChangesScreen> createState() => _ChangesScreenState();
}

class _ChangesScreenState extends State<ChangesScreen> {
  bool _busy = false;

  Future<void> _answer(List<Change> changes, bool accept) async {
    setState(() => _busy = true);
    final answer =
        widget.onAnswer ?? context.read<WorkoutProvider>().answerChanges;
    String? problem;
    try {
      problem = await answer(changes, accept);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted) return;
    if (problem != null) {
      showToast(msg: problem);
      return;
    }
    if (!context.read<WorkoutProvider>().pendingChanges.any(
      (ch) => ch.from == widget.from,
    )) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.changes;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final changes = [
      for (final ch in context.watch<WorkoutProvider>().pendingChanges)
        if (ch.from == widget.from) ch,
    ];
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
    final body = TextStyle(fontSize: t.size.body, color: t.text);
    final muted = TextStyle(fontSize: t.size.body, color: t.muted);
    return Scaffold(
      appBar: AppBar(title: PageTitle(c.pageTitle)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          if (changes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                FlatSection.margin,
                10,
                FlatSection.margin,
                12,
              ),
              child: Row(
                children: [
                  if (widget.user case final user?)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: UserSquare(
                        user: user,
                        size: 28,
                        emojiSize: t.size.body,
                      ),
                    ),
                  Expanded(
                    child: Text(
                      senderName(changes.first, widget.user),
                      style: TextStyle(
                        fontSize: t.size.titleLg,
                        fontWeight: t.weight.heavy,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (moved)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                FlatSection.margin,
                0,
                FlatSection.margin,
                10,
              ),
              child: Text(
                c.programMoved,
                style: TextStyle(fontSize: t.size.body, color: t.overdue),
              ),
            ),
          for (final ch in changes)
            ChangeBody(
              change: ch,
              unit: unit,
              busy: _busy,
              onDismiss: fitting.isEmpty ? null : () => _answer([ch], false),
              body: body,
              muted: muted,
            ),
        ],
      ),
      bottomNavigationBar: changes.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (fitting.isNotEmpty) ...[
                      SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed: _busy
                              ? null
                              : () => _answer(fitting, true),
                          child: Text(
                            fitting.length == 1 ? c.acceptOne : c.acceptAll,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _busy ? null : () => _answer(fitting, false),
                        child: Text(c.decline),
                      ),
                    ] else
                      TextButton(
                        onPressed: _busy ? null : () => _answer(stale, false),
                        child: Text(c.dismiss),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// What a change is called on its row: its title; for the programme
/// changed, that; else its first step's words.
String titleOfChange(Change change) {
  if (change.title.isNotEmpty) return change.title;
  if (change.steps.any((s) => s.kind == 'set_program')) {
    return copy.changes.programChanged;
  }
  for (final s in change.steps) {
    if (s.lines.isNotEmpty) return s.lines.first;
  }
  return copy.changes.untitled;
}

/// One change on its sender's page: its title (if it has one) and
/// note, then each step; greyed with why when it no longer applies.
class ChangeBody extends StatelessWidget {
  final Change change;
  final WeightUnit unit;
  final bool busy;

  /// Declines this one alone: a stale change in a card with others that
  /// still apply. Null when the card's own button does it.
  final VoidCallback? onDismiss;
  final TextStyle body;
  final TextStyle muted;

  const ChangeBody({
    super.key,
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
        // Its own title when it has one; its steps say what it does.
        if (change.title.isNotEmpty)
          padded(
            Text(change.title, style: text.copyWith(fontWeight: t.weight.bold)),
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
