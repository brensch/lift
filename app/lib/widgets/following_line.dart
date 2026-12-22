/// The line at the top of a workout that follows a partner's: whom it
/// follows.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../providers/follow_provider.dart';
import '../theme/theme_spec.dart';

class FollowingLine extends StatelessWidget {
  const FollowingLine({super.key});

  @override
  Widget build(BuildContext context) {
    final name = context.watch<FollowProvider?>()?.followingName;
    if (name == null) return const SizedBox.shrink();
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Text(
        copy.follow.following.replaceAll('{username}', name),
        style: TextStyle(
          fontSize: t.size.small,
          fontWeight: t.weight.bold,
          color: t.muted,
        ),
      ),
    );
  }
}
