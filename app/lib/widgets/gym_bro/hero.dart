/// The top of a gym bro's page, all in their colour and on from the bar with
/// their name: how much huger they got, what they have put in, their
/// streaks, and the plates they earned; then where their time went.
library;

import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/group.pb.dart';
import '../../gen/workout/v1/workout.pb.dart' show User;
import '../../logic/achievements.dart';
import '../../logic/clock.dart';
import '../../logic/foods.dart';
import '../../logic/gym_stats_text.dart';
import '../../logic/session_state.dart';
import '../../logic/user_profile.dart';
import '../../logic/weight_units.dart' show compactNumber;
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../split_bar.dart';
import 'plate.dart';
import 'unlock_all.dart';

/// The plates shown: a row of them across a small phone.
const _plates = 6;
const double _plate = 50;

/// Their emoji, big behind the top right corner.
const double _emoji = 124;

/// It, in the top right corner under a bar ending at [barBottom].
Widget _bigEmoji(User user, double barBottom) => Positioned(
  right: -18,
  top: barBottom - 34,
  child: ExcludeSemantics(
    child: Text(
      normalizedProfileEmoji(user.profileEmoji),
      textScaler: TextScaler.noScaling,
      style: const TextStyle(fontSize: _emoji, height: 1.1),
    ),
  ),
);

/// The part of that emoji which has scrolled up into the bar with their
/// name: over the bar's colour, which would cut it off, and under its words.
/// It goes behind the phone's own bar at the very top.
class GymBroBarEmoji extends StatelessWidget {
  final User user;
  final ScrollController scroll;
  const GymBroBarEmoji({super.key, required this.user, required this.scroll});

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
    child: ClipRect(
      child: LayoutBuilder(
        builder: (context, bar) => AnimatedBuilder(
          animation: scroll,
          builder: (context, emoji) => Transform.translate(
            offset: Offset(0, scroll.hasClients ? -scroll.offset : 0),
            child: emoji,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [_bigEmoji(user, bar.maxHeight)],
          ),
        ),
      ),
    ),
  );
}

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
    // The bar with their name lies over the page.
    final top = MediaQuery.paddingOf(context).top;
    final big = _headline(stats);
    final block = Container(
      color: colour,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: ink, fontWeight: t.weight.bold),
        child: Stack(
          children: [
            _bigEmoji(user, top),
            Padding(
              padding: EdgeInsets.only(top: top + 4, bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (big != null) ...[
                          _Big(value: big.$1, label: big.$2),
                          const SizedBox(height: 12),
                        ],
                        _Totals(stats: stats),
                        const SizedBox(height: 10),
                        _Streaks(stats: stats, colour: colour, ink: ink),
                      ],
                    ),
                  ),
                  if (stats.achievements.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    // The page repaints as it scrolls; the plates needn't.
                    RepaintBoundary(
                      child: ValueListenableBuilder(
                        valueListenable: unlockAll,
                        builder: (context, _, _) => _Shelf(
                          achievements: asShown(stats.achievements),
                          ink: ink,
                          onTap: onAchievements,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (!_timed) return block;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        block,
        _Time(stats: stats),
      ],
    );
  }

  /// They have a finished workout with time in it to split.
  bool get _timed => stats.liftingMs + stats.restingMs + stats.yappingMs > 0;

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

/// That number, and what it is on the two lines beside it.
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
              TextStyle(
                fontSize: t.size.giant,
                fontWeight: t.weight.regular,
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

/// What they have put in: workouts, sets, calories in their food, and this
/// month's days.
class _Totals extends StatelessWidget {
  final GymStats stats;
  const _Totals({required this.stats});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.gymBro;
    final s = stats;
    Widget total(String value, String label, {String? spoken}) =>
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: t.mono(
                  TextStyle(
                    fontSize: t.size.headline,
                    fontWeight: t.weight.regular,
                    height: 1.15,
                    letterSpacing: -1,
                  ),
                ),
              ),
              Text(
                label,
                maxLines: 1,
                semanticsLabel: spoken,
                style: TextStyle(fontSize: t.size.small),
              ),
            ],
          ),
        );
    // Together at the left, clear of their emoji.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 20,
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
              foodEmoji(s.food.key),
              spoken: foodName(s.food.key),
            ),
          total(
            '${s.gymDaysThisMonth}',
            s.gymDaysThisMonth == 1 ? c.dayThisMonth : c.daysThisMonth,
          ),
        ],
      ),
    );
  }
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
    // Darker, or on a colour too dark for that, lighter.
    final missed = Color.lerp(
      colour,
      colour.computeLuminance() < 0.05 ? Colors.white : Colors.black,
      0.24,
    );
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
                        fontWeight: t.weight.regular,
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
              for (final (i, hit) in recent.indexed)
                Expanded(
                  child: Container(
                    height: 9,
                    decoration: BoxDecoration(
                      // This week, last, isn't missed until it is over.
                      color: hit
                          ? ink
                          : i == recent.length - 1
                          ? null
                          : missed,
                      border: hit || i < recent.length - 1
                          ? null
                          : Border.all(color: ink, width: 1.5),
                      borderRadius: t.brSm,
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

/// Where all their time went, as the menu shows yours: the bar right under
/// their colour, its words on the page below.
class _Time extends StatelessWidget {
  final GymStats stats;
  const _Time({required this.stats});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: SplitBar(
          barFirst: true,
          parts: [
            (copy.workout.lifting, stats.liftingMs.toInt() ~/ 1000, t.lifting),
            (copy.workout.resting, stats.restingMs.toInt() ~/ 1000, t.resting),
            (copy.workout.yapping, stats.yappingMs.toInt() ~/ 1000, t.yapping),
          ],
          format: formatHoursMinutes,
          total: (
            copy.gymBro.totalTime,
            formatHoursMinutes(stats.totalMs.toInt() ~/ 1000),
          ),
        ),
      ),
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
      ...groups.notYet.where((a) => groups.comingSoon || a.key.isNotEmpty),
    ].take(_plates);
    return Semantics(
      button: true,
      onTap: onTap,
      label: groups.comingSoon
          ? copy.achievements.comingSoon
          : groups.earned.length == 1
          ? copy.gymBro.achievement
          : copy.gymBro.achievements.replaceAll(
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
            padding: const EdgeInsets.fromLTRB(16, 8, 10, 4),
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
                              outline: ink,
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
