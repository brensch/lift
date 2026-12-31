/// Changes waiting for a yes, from friends, their assistants or the
/// person's own: one line per sender on Home, saying who and what ("From
/// Sam's Claude: Programme changes + 2 more"), and the page it opens, a
/// card for each ([ChangeCard]). The Program screen and setup show the
/// same cards ([waitingChangeCards]).
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/group.pb.dart' show TrainingPartner;
import '../gen/workout/v1/workout.pb.dart';
import '../logic/change_rows.dart';
import '../providers/multiplayer_provider.dart';
import '../providers/workout_provider.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import 'change_card.dart';
import 'common/flat.dart';
import 'user_square.dart';

/// [changes] by who sent them, each sender's in the order they came.
List<List<Change>> changesBySender(List<Change> changes) {
  final by = <String, List<Change>>{};
  for (final c in changes) {
    (by[c.from] ??= []).add(c);
  }
  return by.values.toList();
}

/// [from] among the gym bros, for their square; null when not one.
User? senderUser(List<TrainingPartner> partners, String from) => partners
    .where((p) => 'person:${p.user.id}' == from)
    .map((p) => p.user)
    .firstOrNull;

List<TrainingPartner> _partners(BuildContext context) =>
    context.select<MultiplayerProvider, List<TrainingPartner>>(
      (m) => m.trainingPartners,
    );

/// Home's lines for the waiting changes, one a sender. Empty while nothing
/// waits.
List<Widget> waitingChangeLines(BuildContext context) {
  final pending = context.watch<WorkoutProvider>().pendingChanges;
  if (pending.isEmpty) return const [];
  final partners = _partners(context);
  return [
    for (final group in changesBySender(pending))
      WaitingChangeLine(
        key: ValueKey('changes-${group.first.from}'),
        changes: group,
        user: senderUser(partners, group.first.from),
      ),
  ];
}

/// The waiting changes' cards, oldest first: [from]'s, or everyone's when
/// null. Empty while nothing waits.
List<Widget> waitingChangeCards(BuildContext context, {String? from}) {
  final wp = context.watch<WorkoutProvider>();
  final pending = [
    for (final change in wp.pendingChanges)
      if (from == null || change.from == from) change,
  ];
  if (pending.isEmpty) return const [];
  final partners = _partners(context);
  return [
    for (final change in pending)
      Padding(
        key: ValueKey('change-${change.id}'),
        padding: const EdgeInsets.fromLTRB(
          FlatSection.margin,
          12,
          FlatSection.margin,
          0,
        ),
        child: ChangeCard(
          change: change,
          user: senderUser(partners, change.from),
          onAnswer: wp.answerChanges,
        ),
      ),
    const SizedBox(height: 12),
  ];
}

class WaitingChangeLine extends StatelessWidget {
  /// One sender's waiting changes, oldest first.
  final List<Change> changes;

  /// The sender, when they're a gym bro: their name and square.
  final User? user;

  const WaitingChangeLine({super.key, required this.changes, this.user});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.changes;
    final first = changes.first;
    final fits = changes.any((ch) => ch.problem.isEmpty);
    // The rest of what the first does, and the others.
    final titled = first.title.isNotEmpty;
    final rest =
        changes.length -
        1 +
        (titled ? 0 : math.max(0, changeThings(first).length - 1));
    final more = rest > 0 ? c.moreLine.replaceAll('{n}', '$rest') : '';
    final mine = context.read<WorkoutProvider>().isMine(first);
    // "From {user}:": what is either side of the person.
    final [before, after] = c.homeFrom.split('{user}');
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChangesScreen(from: first.from),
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
                    TextSpan(
                      text: '${senderName(first, user, mine: mine)}$after ',
                    ),
                    TextSpan(
                      text: '${titleOfChange(first)}$more',
                      style: TextStyle(color: fits ? t.primaryText : t.muted),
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

/// One sender's waiting changes, a card each. Read from the provider, so it
/// opens whole and closes once the last is answered.
class ChangesScreen extends StatefulWidget {
  /// Whose changes: a change's `from`.
  final String from;

  const ChangesScreen({super.key, required this.from});

  @override
  State<ChangesScreen> createState() => _ChangesScreenState();
}

class _ChangesScreenState extends State<ChangesScreen> {
  bool _closing = false;

  @override
  Widget build(BuildContext context) {
    final cards = waitingChangeCards(context, from: widget.from);
    if (cards.isEmpty && !_closing) {
      _closing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) Navigator.of(context).pop();
      });
    }
    return Scaffold(
      appBar: AppBar(title: PageTitle(copy.changes.pageTitle)),
      body: SafeArea(child: ListView(children: cards)),
    );
  }
}
