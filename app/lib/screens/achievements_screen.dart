/// Everything a gym bro has earned, each a picture of its own: those
/// they have, those they are part way to, and those they haven't started.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/group.pb.dart';
import '../gen/workout/v1/workout.pb.dart' show User;
import '../logic/achievements.dart';
import '../logic/clock.dart';
import '../logic/utils.dart' show axisDate;
import '../providers/auth_provider.dart';
import '../share/share_screen.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import '../widgets/common/person_bar.dart';
import '../widgets/gym_bro/plate.dart';
import '../widgets/gym_bro/spinning_plate.dart';
import '../widgets/gym_bro/unlock_all.dart';

class AchievementsScreen extends StatelessWidget {
  final User user;
  final List<Achievement> achievements;

  const AchievementsScreen({
    super.key,
    required this.user,
    required this.achievements,
  });

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: unlockAll,
    builder: (context, _, _) => _page(context),
  );

  Widget _page(BuildContext context) {
    final c = copy.achievements;
    final groups = AchievementGroups(asShown(achievements));
    final count = groups.comingSoon
        ? ''
        : c.count
              .replaceAll('{n}', '${groups.earned.length}')
              .replaceAll('{all}', '${groups.count}');
    return Scaffold(
      appBar: PersonBar(user: user, detail: count),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            if (kDebugMode)
              SwitchListTile(
                title: Text(c.unlockAll),
                value: unlockAll.value,
                onChanged: (on) => unlockAll.value = on,
              ),
            for (final a in groups.earned)
              _Row(
                a,
                user: user,
                count: count,
                end: _earnedOn(a),
                unlocked: [for (final a in groups.earned) a.key],
              ),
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

  /// How many they have, said on the bar here and on its page.
  final String count;

  /// All they have, any of which can be shared from its page.
  final List<String> unlocked;
  const _Row(
    this.achievement, {
    required this.user,
    this.end = '',
    this.count = '',
    this.unlocked = const [],
  });

  static bool _opening = false;

  /// Its page, opened with its plate ready.
  Future<void> _open(BuildContext context) async {
    if (_opening) return;
    _opening = true;
    final plate = await LoadedPlate.load(
      context,
      achievement.key,
      name: user.name,
    );
    _opening = false;
    if (!context.mounted) return plate?.dispose();
    final route = PageRouteBuilder<void>(
      settings: const RouteSettings(name: '/gym-bro/achievement'),
      pageBuilder: (_, _, _) => AchievementScreen(
        user: user,
        achievement: achievement,
        count: count,
        plate: plate,
        unlocked: unlocked,
      ),
      // The two pages have the same bar at the top: faded, it stays where it
      // is, and only the plate moves.
      transitionsBuilder: (_, opening, _, page) => FadeTransition(
        opacity: CurvedAnimation(parent: opening, curve: Curves.easeOut),
        child: page,
      ),
    );
    unawaited(Navigator.of(context).push(route));
    // Closed, and the plate back in its row.
    await route.completed;
    WidgetsBinding.instance.addPostFrameCallback((_) => plate?.dispose());
  }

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
    return InkWell(onTap: () => _open(context), child: row);
  }
}

/// One they have earned, as large as the page is wide: a plate to turn.
class AchievementScreen extends StatelessWidget {
  final User user;
  final Achievement achievement;

  /// How many they have, on the bar as the list has it, so it stays put.
  final String count;

  /// Null where the phone can't draw one: its flat picture instead.
  final LoadedPlate? plate;

  /// All they have, to pick another from when sharing.
  final List<String> unlocked;

  const AchievementScreen({
    super.key,
    required this.user,
    required this.achievement,
    this.count = '',
    this.plate,
    this.unlocked = const [],
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (name, takes) = achievementCopy(achievement.key)!;
    final (_, said) = achievementCopy(achievement.key, earned: true)!;
    Text line(String text, TextStyle style) =>
        Text(text, textAlign: TextAlign.center, style: style);
    // It says they won it: only theirs to share.
    final own = context.read<AuthProvider?>()?.userId == user.id;
    return Scaffold(
      appBar: PersonBar(user: user, detail: count),
      bottomNavigationBar: !own
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  icon: const Icon(AppIcons.export),
                  label: Text(copy.share.button),
                  onPressed: () => openShareAchievement(
                    context,
                    achievement.key,
                    plate: plate,
                    name: user.name,
                    unlocked: unlocked,
                  ),
                ),
              ),
            ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, page) {
            final size = math.min(page.maxWidth - 48, 480.0);
            return SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Hero(
                      tag: achievement.key,
                      flightShuttleBuilder: switch (plate) {
                        final plate? => SpinningPlate.flight(plate, size),
                        null => null,
                      },
                      child: switch (plate) {
                        final plate? => SpinningPlate(plate, size: size),
                        // Flown between two sizes, it is drawn at each.
                        null => FittedBox(
                          child: AchievementPlate(
                            achievement.key,
                            earned: true,
                            size: size,
                          ),
                        ),
                      },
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
            );
          },
        ),
      ),
    );
  }
}
