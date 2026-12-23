/// The achievements the core works out (core/src/gym_stats/achievements.rs)
/// as the app says them: their names and what each takes are the copy's,
/// their plates' looks `widgets/gym_bro/plate.dart`'s.
library;

import '../gen/copy.dart';
import '../gen/workout/v1/group.pb.dart';

/// The name of the achievement [key], and what it takes or, once [earned],
/// what is said of it; null for one this version of the app doesn't know.
(String, String)? achievementCopy(String key, {bool earned = false}) {
  final a = copy.achievements;
  (String, String) of(String name, String body, String said) =>
      (name, earned ? said : body);
  return switch (key) {
    'n00b' => of(a.n00b.name, a.n00b.body, a.n00b.said),
    'gainz' => of(a.gainz.name, a.gainz.body, a.gainz.said),
    'diverse_gainz' => of(
      a.diverseGainz.name,
      a.diverseGainz.body,
      a.diverseGainz.said,
    ),
    'bucket_gainz' => of(
      a.bucketGainz.name,
      a.bucketGainz.body,
      a.bucketGainz.said,
    ),
    'streaker' => of(a.streaker.name, a.streaker.body, a.streaker.said),
    'kilostreaker' => of(
      a.kilostreaker.name,
      a.kilostreaker.body,
      a.kilostreaker.said,
    ),
    'megastreaker' => of(
      a.megastreaker.name,
      a.megastreaker.body,
      a.megastreaker.said,
    ),
    'gigastreaker' => of(
      a.gigastreaker.name,
      a.gigastreaker.body,
      a.gigastreaker.said,
    ),
    'moon' => of(a.moon.name, a.moon.body, a.moon.said),
    'deciwerkout' => of(
      a.deciwerkout.name,
      a.deciwerkout.body,
      a.deciwerkout.said,
    ),
    'toe_workout' => of(
      a.toeWorkout.name,
      a.toeWorkout.body,
      a.toeWorkout.said,
    ),
    'body_temperature' => of(
      a.bodyTemperature.name,
      a.bodyTemperature.body,
      a.bodyTemperature.said,
    ),
    'nice' => of(a.nice.name, a.nice.body, a.nice.said),
    'lifer' => of(a.lifer.name, a.lifer.body, a.lifer.said),
    'ready_player_2' => of(
      a.readyPlayer2.name,
      a.readyPlayer2.body,
      a.readyPlayer2.said,
    ),
    'squad_goals' => of(
      a.squadGoals.name,
      a.squadGoals.body,
      a.squadGoals.said,
    ),
    'influencer' => of(a.influencer.name, a.influencer.body, a.influencer.said),
    'dat_ass' => of(a.datAss.name, a.datAss.body, a.datAss.said),
    'curls_for_da_boys' => of(
      a.curlsForDaBoys.name,
      a.curlsForDaBoys.body,
      a.curlsForDaBoys.said,
    ),
    'first' => of(a.first.name, a.first.body, a.first.said),
    'bench_1_you' => of(a.bench1You.name, a.bench1You.body, a.bench1You.said),
    'squat_2_you' => of(a.squat2You.name, a.squat2You.body, a.squat2You.said),
    'squat_1_you' => of(a.squat1You.name, a.squat1You.body, a.squat1You.said),
    'deadlift_3_you' => of(
      a.deadlift3You.name,
      a.deadlift3You.body,
      a.deadlift3You.said,
    ),
    'good_achievement' => of(
      a.goodAchievement.name,
      a.goodAchievement.body,
      a.goodAchievement.said,
    ),
    'quiche' => of(a.quiche.name, a.quiche.body, a.quiche.said),
    'gold_standard' => of(
      a.goldStandard.name,
      a.goldStandard.body,
      a.goldStandard.said,
    ),
    'magic_pudding' => of(
      a.magicPudding.name,
      a.magicPudding.body,
      a.magicPudding.said,
    ),
    'prodigal_bro' => of(
      a.prodigalBro.name,
      a.prodigalBro.body,
      a.prodigalBro.said,
    ),
    'more_is_more' => of(
      a.moreIsMore.name,
      a.moreIsMore.body,
      a.moreIsMore.said,
    ),
    'benchmaxxing' => of(
      a.benchmaxxing.name,
      a.benchmaxxing.body,
      a.benchmaxxing.said,
    ),
    'motivational_tweaker' => of(
      a.motivationalTweaker.name,
      a.motivationalTweaker.body,
      a.motivationalTweaker.said,
    ),
    'no_llms_allowed' => of(
      a.noLlmsAllowed.name,
      a.noLlmsAllowed.body,
      a.noLlmsAllowed.said,
    ),
    'clout' => of(a.clout.name, a.clout.body, a.clout.said),
    'many_releases' => of(
      a.manyReleases.name,
      a.manyReleases.body,
      a.manyReleases.said,
    ),
    'vibe_peruser' => of(
      a.vibePeruser.name,
      a.vibePeruser.body,
      a.vibePeruser.said,
    ),
    'picky' => of(a.picky.name, a.picky.body, a.picky.said),
    'new_year' => of(a.newYear.name, a.newYear.body, a.newYear.said),
    'gymmas' => of(a.gymmas.name, a.gymmas.body, a.gymmas.said),
    'yapfessional' => of(
      a.yapfessional.name,
      a.yapfessional.body,
      a.yapfessional.said,
    ),
    'huge_bird' => of(a.hugeBird.name, a.hugeBird.body, a.hugeBird.said),
    'huge_owl' => of(a.hugeOwl.name, a.hugeOwl.body, a.hugeOwl.said),
    'da_club' => of(a.daClub.name, a.daClub.body, a.daClub.said),
    'infinite_growth' => of(
      a.infiniteGrowth.name,
      a.infiniteGrowth.body,
      a.infiniteGrowth.said,
    ),
    'best_gym_bros' => of(
      a.bestGymBros.name,
      a.bestGymBros.body,
      a.bestGymBros.said,
    ),
    'tour_de_france' => of(
      a.tourDeFrance.name,
      a.tourDeFrance.body,
      a.tourDeFrance.said,
    ),
    'grim_spotter' => of(
      a.grimSpotter.name,
      a.grimSpotter.body,
      a.grimSpotter.said,
    ),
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

/// How far along [a] is: "4 / 13", or "62%" for one that isn't a count.
String achievementProgress(Achievement a) => _shares.contains(a.key)
    ? '${a.have * 100 ~/ a.need}%'
    : '${a.have} / ${a.need}';

const _shares = {
  'gainz',
  'moon',
  'bench_1_you',
  'squat_1_you',
  'squat_2_you',
  'deadlift_3_you',
  'gold_standard',
  'yapfessional',
  'da_club',
  'infinite_growth',
};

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
