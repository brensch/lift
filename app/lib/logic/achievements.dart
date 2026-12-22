/// The achievements the core works out (core/src/gym_stats/achievements.rs)
/// as the app says them: their names and what each takes are the copy's,
/// their plates' looks `widgets/gym_bro/plate.dart`'s.
library;

import '../gen/copy.dart';
import '../gen/workout/v1/group.pb.dart';

/// The name of the achievement [key] and what it takes; null for one this
/// version of the app doesn't know.
(String, String)? achievementCopy(String key) {
  final a = copy.achievements;
  return switch (key) {
    'workouts_10' => (a.workouts10.name, a.workouts10.body),
    'workouts_50' => (a.workouts50.name, a.workouts50.body),
    'workouts_100' => (a.workouts100.name, a.workouts100.body),
    'workouts_250' => (a.workouts250.name, a.workouts250.body),
    'streak_4' => (a.streak4.name, a.streak4.body),
    'streak_13' => (a.streak13.name, a.streak13.body),
    'streak_26' => (a.streak26.name, a.streak26.body),
    'streak_52' => (a.streak52.name, a.streak52.body),
    'muscles_4' => (a.muscles4.name, a.muscles4.body),
    'legs_8' => (a.legs8.name, a.legs8.body),
    'sets_1000' => (a.sets1000.name, a.sets1000.body),
    'sets_5000' => (a.sets5000.name, a.sets5000.body),
    'lift_25' => (a.lift25.name, a.lift25.body),
    'lift_50' => (a.lift50.name, a.lift50.body),
    'lift_100' => (a.lift100.name, a.lift100.body),
    'records_3' => (a.records3.name, a.records3.body),
    'dawn' => (a.dawn.name, a.dawn.body),
    'night' => (a.night.name, a.night.body),
    'yapper' => (a.yapper.name, a.yapper.body),
    'bro_25' => (a.bro25.name, a.bro25.body),
    'rack_4' => (a.rack4.name, a.rack4.body),
    'comeback' => (a.comeback.name, a.comeback.body),
    'christmas' => (a.christmas.name, a.christmas.body),
    'two_a_day' => (a.twoADay.name, a.twoADay.body),
    'moved_in' => (a.movedIn.name, a.movedIn.body),
    'workouts_69' => (a.workouts69.name, a.workouts69.body),
    // A secret one, not earned: the server says only that there is one.
    '' => (a.secretName, a.secretBody),
    _ => null,
  };
}

/// Someone's achievements by where their page lists them, each in the
/// core's order. One this version of the app doesn't know is left out.
class AchievementGroups {
  /// Latest first.
  final List<Achievement> earned = [];

  /// Started on and not there yet, nearest first.
  final List<Achievement> nearly = [];
  final List<Achievement> notYet = [];

  AchievementGroups(Iterable<Achievement> all) {
    for (final a in all) {
      if (achievementCopy(a.key) == null) continue;
      final group = a.earnedAtMs > 0
          ? earned
          : a.have > 0
          ? nearly
          : notYet;
      group.add(a);
    }
  }

  /// None can be earned yet: every one is a secret.
  bool get comingSoon =>
      earned.isEmpty && nearly.isEmpty && notYet.every((a) => a.key.isEmpty);

  int get count => earned.length + nearly.length + notYet.length;
}
