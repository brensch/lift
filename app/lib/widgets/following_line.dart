/// The line at the top of a workout that follows a partner's: whom it
/// follows.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import 'participant_ticker.dart';
import '../providers/follow_provider.dart';
import '../theme/theme_spec.dart';

class FollowingLine extends StatelessWidget {
  const FollowingLine({super.key});

  @override
  Widget build(BuildContext context) {
    final follow = context.watch<FollowProvider?>();
    final name = follow?.followingName;
    if (name == null) return const SizedBox.shrink();
    final t = context.tokens;
    final text = copy.follow.following.replaceAll('{username}', name);
    final them = follow!.followed;
    if (them == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Text(
          text,
          style: TextStyle(
            fontSize: t.size.small,
            fontWeight: t.weight.bold,
            color: t.muted,
          ),
        ),
      );
    }
    // On their colour, their emoji first: as their chip on Home was.
    final fill = participantProfileColor(them);
    return Container(
      color: fill,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Text(
            participantProfileEmoji(them),
            style: TextStyle(fontSize: t.size.body, height: 1),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: t.size.small,
                fontWeight: t.weight.bold,
                color: t.inkOn(fill),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
