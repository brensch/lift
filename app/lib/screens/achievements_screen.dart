/// Everything a gym bro has earned, each a picture of its own: those
/// they have, those they are part way to, and those they haven't started.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/group.pb.dart';
import '../gen/workout/v1/workout.pb.dart' show User;
import '../logic/achievements.dart';
import '../logic/clock.dart';
import '../logic/utils.dart' show axisDate;
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import '../widgets/common/person_bar.dart';
import '../widgets/gym_bro/plate.dart';

class AchievementsScreen extends StatelessWidget {
  final User user;
  final List<Achievement> achievements;

  const AchievementsScreen({
    super.key,
    required this.user,
    required this.achievements,
  });

  @override
  Widget build(BuildContext context) {
    final c = copy.achievements;
    final groups = AchievementGroups(achievements);
    return Scaffold(
      appBar: PersonBar(
        user: user,
        detail: groups.comingSoon
            ? ''
            : c.count
                  .replaceAll('{n}', '${groups.earned.length}')
                  .replaceAll('{all}', '${groups.count}'),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            for (final a in groups.earned)
              _Row(a, end: _earned(a.earnedAtMs.toInt())),
            if (groups.nearly.isNotEmpty) FlatHeading(c.nearly),
            for (final a in groups.nearly) _Row(a, end: achievementProgress(a)),
            if (groups.notYet.isNotEmpty)
              FlatHeading(groups.comingSoon ? c.comingSoon : c.notYet),
            for (final a in groups.notYet) _Row(a),
          ],
        ),
      ),
    );
  }

  /// "Dec 21", or "Dec '25" in another year.
  static String _earned(int atMs) {
    final at = DateTime.fromMillisecondsSinceEpoch(atMs);
    return axisDate(at, withYear: at.year != Clock.now().year);
  }
}

class _Row extends StatelessWidget {
  final Achievement achievement;
  final String end;
  const _Row(this.achievement, {this.end = ''});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (name, body) = achievementCopy(
      achievement.key,
      earned: achievement.earnedAtMs > 0,
    )!;
    final quiet = TextStyle(fontSize: t.size.small, color: t.muted);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(border: RowLines(t.hairline)),
      child: Row(
        children: [
          AchievementPlate(
            achievement.key,
            earned: achievement.earnedAtMs > 0,
            size: 64,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontSize: t.size.bodyLg,
                    fontWeight: t.weight.bold,
                    color: t.text,
                  ),
                ),
                Text(body, style: quiet),
              ],
            ),
          ),
          if (end.isNotEmpty) ...[
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 104),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(end, style: t.mono(quiet)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
