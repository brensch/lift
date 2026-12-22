/// The top of a gym bro's page, all in their colour and on from the bar with
/// their name: how much huger they got, what they have put in, their
/// streaks, and the plates they earned.
library;

import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/group.pb.dart';
import '../../gen/workout/v1/workout.pb.dart' show User;
import '../../logic/achievements.dart';
import '../../logic/clock.dart';
import '../../logic/foods.dart';
import '../../logic/gym_stats_text.dart';
import '../../logic/user_profile.dart';
import '../../logic/weight_units.dart' show compactNumber;
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import 'plate.dart';

/// The number the page leads with.
const double _bigNumber = 64;

/// The plates shown: a row of them across a small phone.
const _plates = 6;
const double _plate = 50;

/// Their emoji, and the least of the top that is kept clear for it.
const double _emoji = 92;
const double _emojiDepth = 90;

class GymBroHero extends StatelessWidget {
  final User user;
  final GymStats stats;
  final VoidCallback onAchievements;

  const GymBroHero({
    super.key,
    required this.user,
    required this.stats,
    required this.onAchievements,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final colour = profileColorFromHex(user.profileColorHex);
    final ink = t.inkOn(colour);
    final big = _headline(stats);
    return Container(
      color: colour,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: ink, fontWeight: t.weight.bold),
        child: Stack(
          children: [
            Positioned(
              right: -14,
              top: 3,
              child: ExcludeSemantics(
                child: Text(
                  normalizedProfileEmoji(user.profileEmoji),
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(fontSize: _emoji, height: 1.1),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 16, bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    constraints: const BoxConstraints(minHeight: _emojiDepth),
                    padding: const EdgeInsets.only(right: _emoji),
                    alignment: Alignment.centerLeft,
                    child: big == null
                        ? null
                        : _Big(value: big.$1, label: big.$2),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: _Totals(stats: stats),
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: _Streaks(stats: stats, colour: colour, ink: ink),
                  ),
                  if (stats.achievements.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _Shelf(
                      achievements: stats.achievements,
                      ink: ink,
                      onTap: onAchievements,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// What they have to show for it: how much huger they got, else their
  /// streak, else nothing.
  (String, String)? _headline(GymStats s) {
    final c = copy.gymBro;
    if (s.hasHugerPercent() && s.hugerPercent.round() > 0) {
      final now = Clock.now();
      final month = DateTime(now.year, now.month - 6).month;
      return (
        percentText(s.hugerPercent),
        s.hugerSinceStart
            ? c.hugerSinceStart
            : c.huger.replaceAll('{month}', copy.next.months[month - 1]),
      );
    }
    if (s.gymStreakWeeks > 1) return ('${s.gymStreakWeeks}', c.streakBig);
    return null;
  }
}

/// That number, and what it is on the two lines beside
/// it.
class _Big extends StatelessWidget {
  final String value;
  final String label;
  const _Big({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            value,
            style: t.mono(
              const TextStyle(
                fontSize: _bigNumber,
                fontWeight: FontWeight.w400,
                height: 0.9,
                letterSpacing: -3,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(label, style: TextStyle(fontSize: t.size.subtitle, height: 1.1)),
        ],
      ),
    );
  }
}

/// What they have put in: workouts, sets, calories in their food, and this month's
/// days.
class _Totals extends StatelessWidget {
  final GymStats stats;
  const _Totals({required this.stats});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.gymBro;
    final s = stats;
    Widget total(String value, String label) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: t.mono(
            TextStyle(
              fontSize: t.size.headline,
              fontWeight: FontWeight.w400,
              height: 1.15,
            ),
          ),
        ),
        Text(label, maxLines: 1, style: TextStyle(fontSize: t.size.small)),
      ],
    );
    return _Spread(
      children: [
        total(
          compactNumber(s.totalWorkouts.toDouble()),
          s.totalWorkouts == 1 ? c.workoutDone : c.workoutsDone,
        ),
        total(
          compactNumber(s.totalSets.toDouble()),
          s.totalSets == 1 ? c.setDone : c.setsDone,
        ),
        if (s.hasFood())
          total(
            countIn(s.totalKcal, s.food),
            c.burned.replaceAll('{emoji}', foodEmoji(s.food.key)),
          ),
        total(
          '${s.gymDaysThisMonth}',
          s.gymDaysThisMonth == 1 ? c.dayThisMonth : c.daysThisMonth,
        ),
      ],
    );
  }
}

/// [children] spread over the width, made smaller together before they
/// would run off it.
class _Spread extends StatelessWidget {
  final List<Widget> children;
  const _Spread({required this.children});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: box.maxWidth),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: children,
        ),
      ),
    ),
  );
}

/// The two streaks side by side, each over its last ten weeks.
class _Streaks extends StatelessWidget {
  final GymStats stats;
  final Color colour;
  final Color ink;
  const _Streaks({
    required this.stats,
    required this.colour,
    required this.ink,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final missed = Color.lerp(colour, const Color(0xFF000000), 0.24);
    Widget streak(int weeks, String label, List<bool> recent) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$weeks',
                    style: t.mono(
                      TextStyle(
                        fontSize: t.size.headline,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                  TextSpan(
                    text: ' $label',
                    style: TextStyle(fontSize: t.size.small),
                  ),
                ],
              ),
              maxLines: 1,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            spacing: 3,
            children: [
              for (final hit in recent)
                Expanded(
                  child: Container(
                    height: 9,
                    decoration: BoxDecoration(
                      color: hit ? ink : missed,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 20,
      children: [
        streak(stats.gymStreakWeeks, copy.gymBro.gymStreak, stats.recentWeeks),
        streak(
          stats.muscleStreakWeeks,
          copy.gymBro.muscleStreak,
          stats.recentMuscleWeeks,
        ),
      ],
    );
  }
}

/// A row of plates: those they earned, latest first, then the outlines of
/// the ones they are nearest. A tap opens them all.
class _Shelf extends StatelessWidget {
  final List<Achievement> achievements;
  final Color ink;
  final VoidCallback onTap;
  const _Shelf({
    required this.achievements,
    required this.ink,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final groups = AchievementGroups(achievements);
    final shown = [
      ...groups.earned,
      ...groups.nearly,
      ...groups.notYet.where((a) => a.key.isNotEmpty),
    ].take(_plates);
    return Semantics(
      button: true,
      label: copy.gymBro.achievements.replaceAll(
        '{n}',
        '${groups.earned.length}',
      ),
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const Key('gym-bro-achievements'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 8, 10, 4),
            child: Row(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      const gap = 6.0;
                      final fits =
                          (box.maxWidth - gap * (_plates - 1)) / _plates;
                      final size = fits < _plate ? fits : _plate;
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (final a in shown)
                            AchievementPlate(
                              a.key,
                              earned: a.earnedAtMs > 0,
                              size: size,
                              outline: ink.withValues(alpha: 0.7),
                            ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Icon(AppIcons.forward, size: t.size.title, color: ink),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
