/// The pieces the multiplayer page is made of: the buttons on its card, and
/// its rows of people and switches. None holds any state.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/workout/v1/workout.pb.dart' show User;
import '../theme/theme_spec.dart';
import 'user_square.dart';

/// A button on the accent card: the page's colour on white, rounded.
class CardChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const CardChip({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: t.onPrimary,
      borderRadius: t.brXl,
      child: InkWell(
        onTap: onTap,
        borderRadius: t.brXl,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: t.primary),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: t.size.small,
                  fontWeight: t.weight.bold,
                  color: t.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rows split by hairlines, with one above the first: a list that reads as
/// part of the page rather than a box on it.
class MultiplayerRows extends StatelessWidget {
  final List<Widget> children;

  /// A line over the first row; false straight under a heading, which
  /// ends in one.
  final bool topLine;

  const MultiplayerRows({
    super.key,
    required this.children,
    this.topLine = true,
  });

  @override
  Widget build(BuildContext context) {
    final line = BorderSide(color: context.tokens.hairline);
    return DecoratedBox(
      decoration: BoxDecoration(border: topLine ? Border(top: line) : null),
      child: Column(
        children: [
          for (final c in children)
            DecoratedBox(
              decoration: BoxDecoration(border: Border(bottom: line)),
              // Its own surface: a tappable row's ink shows over the
              // sheet's colour rather than under it.
              child: Material(type: MaterialType.transparency, child: c),
            ),
        ],
      ),
    );
  }
}

/// Someone in your session: their emoji on their colour, their name over
/// what they are lifting, and their stage on a block of its colour, as on
/// the workout's status box.
class SessionRow extends StatelessWidget {
  final VoidCallback onTap;
  final User user;
  final String name;

  /// Their workout's title; empty when they haven't started one.
  final String workout;
  final String? doing;
  final String stage;
  final Color stageColor;

  const SessionRow({
    super.key,
    required this.onTap,
    required this.user,
    required this.name,
    required this.workout,
    required this.doing,
    required this.stage,
    required this.stageColor,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            UserSquare(user: user, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: t.size.bodyLg,
                      fontWeight: t.weight.bold,
                      color: t.text,
                    ),
                  ),
                  if (workout.isNotEmpty)
                    Text(
                      workout,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: t.size.body,
                        fontWeight: t.weight.bold,
                        color: t.muted,
                      ),
                    ),
                  if (doing != null)
                    Text.rich(
                      t.figuresIn(
                        doing!,
                        TextStyle(fontSize: t.size.body, color: t.muted),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: stageColor,
                borderRadius: t.brSm,
              ),
              child: Text(
                stage,
                style: TextStyle(
                  fontSize: t.size.body,
                  fontWeight: t.weight.bold,
                  color: t.inkOn(stageColor),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A setting in a friend's panel: its icon, what it is (and, under that,
/// what it means), and its switch. The whole row flips it.
class FriendSwitchRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? body;
  final bool value;
  final ValueChanged<bool> onChanged;

  const FriendSwitchRow({
    super.key,
    required this.icon,
    required this.label,
    this.body,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: t.hairline)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: value ? t.primary : t.muted),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: t.size.body,
                      fontWeight: t.weight.bold,
                      color: t.text,
                    ),
                  ),
                  if (body != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      body!,
                      style: TextStyle(
                        fontSize: t.size.small,
                        height: 1.35,
                        color: t.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}
