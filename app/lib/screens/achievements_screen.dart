/// Everything a gym bro has earned, each a picture of its own: those
/// they have, those they are part way to, and those they haven't started.
library;

import 'dart:math' as math;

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
              _Row(a, user: user, end: _earnedOn(a)),
            if (groups.nearly.isNotEmpty) FlatHeading(c.nearly),
            for (final a in groups.nearly)
              _Row(a, user: user, end: achievementProgress(a)),
            if (groups.notYet.isNotEmpty)
              FlatHeading(groups.comingSoon ? c.comingSoon : c.notYet),
            for (final a in groups.notYet) _Row(a, user: user),
          ],
        ),
      ),
    );
  }
}

/// The day [a] was earned: "Dec 21", or "Dec '25" in another year.
String _earnedOn(Achievement a) {
  final at = DateTime.fromMillisecondsSinceEpoch(a.earnedAtMs.toInt());
  return axisDate(at, withYear: at.year != Clock.now().year);
}

class _Row extends StatelessWidget {
  final Achievement achievement;
  final User user;
  final String end;
  const _Row(this.achievement, {required this.user, this.end = ''});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final earned = achievement.earnedAtMs > 0;
    final (name, takes) = achievementCopy(achievement.key)!;
    final (_, said) = achievementCopy(achievement.key, earned: earned)!;
    final quiet = TextStyle(fontSize: t.size.small, color: t.muted);
    final row = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(border: RowLines(t.hairline)),
      child: Row(
        children: [
          if (earned)
            Hero(
              tag: achievement.key,
              child: AchievementPlate(achievement.key, earned: true, size: 64),
            )
          else
            AchievementPlate(achievement.key, earned: false, size: 64),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: TextStyle(
                          fontSize: t.size.bodyLg,
                          fontWeight: t.weight.bold,
                          color: t.text,
                        ),
                      ),
                    ),
                    if (end.isNotEmpty) ...[
                      const SizedBox(width: 12),
                      Text(end, style: t.mono(quiet)),
                    ],
                  ],
                ),
                if (earned) Text(said, style: quiet),
                Text(takes, style: quiet.copyWith(fontStyle: FontStyle.italic)),
              ],
            ),
          ),
        ],
      ),
    );
    if (!earned) return row;
    return InkWell(
      onTap: () => pushPage<void>(
        context,
        name: '/gym-bro/achievement',
        page: (_) => AchievementScreen(user: user, achievement: achievement),
      ),
      child: row,
    );
  }
}

/// One they have earned, its picture as large as the page is wide.
class AchievementScreen extends StatelessWidget {
  final User user;
  final Achievement achievement;

  const AchievementScreen({
    super.key,
    required this.user,
    required this.achievement,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (name, takes) = achievementCopy(achievement.key)!;
    final (_, said) = achievementCopy(achievement.key, earned: true)!;
    Text line(String text, TextStyle style) =>
        Text(text, textAlign: TextAlign.center, style: style);
    return Scaffold(
      appBar: PersonBar(user: user),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, page) => SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Hero(
                    tag: achievement.key,
                    // Flown between two sizes, it is drawn at each.
                    child: FittedBox(
                      child: AchievementPlate(
                        achievement.key,
                        earned: true,
                        size: math.min(page.maxWidth - 48, 480),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                line(
                  name,
                  TextStyle(
                    fontSize: t.size.headline,
                    fontWeight: t.weight.heavy,
                    color: t.text,
                  ),
                ),
                const SizedBox(height: 8),
                line(said, TextStyle(fontSize: t.size.bodyLg, color: t.text)),
                const SizedBox(height: 8),
                line(
                  takes,
                  TextStyle(
                    fontSize: t.size.body,
                    fontStyle: FontStyle.italic,
                    color: t.muted,
                  ),
                ),
                const SizedBox(height: 16),
                line(
                  _earnedOn(achievement),
                  t.mono(TextStyle(fontSize: t.size.small, color: t.muted)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
