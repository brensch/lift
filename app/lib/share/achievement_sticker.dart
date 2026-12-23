/// The sticker of the achievements the workout won.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../logic/achievements.dart';
import '../theme/theme_spec.dart';
import '../widgets/gym_bro/plate.dart';
import 'share_workout.dart';
import 'sticker_ink.dart';

/// The most it has room for.
const _most = 4;

/// One won: its picture, large, with its name and what is said of it under
/// it. More: smaller, each beside its name.
Widget achievementsSticker(ThemeSpec t, InkColors i, ShareWorkout w) {
  final won = [
    for (final key in w.achievements)
      if (achievementCopy(key, earned: true) case final said?) (key, said),
  ].take(_most).toList();
  // Every one switched off: an empty card.
  if (won.isEmpty) return const SizedBox.shrink();
  Text words(String text, double size, FontWeight weight, Color color) => Text(
    text,
    textAlign: won.length == 1 ? TextAlign.center : TextAlign.start,
    style: TextStyle(
      fontSize: size,
      fontWeight: weight,
      color: color,
      shadows: i.shadows,
    ),
  );
  final heading = words(
    won.length == 1 ? copy.share.achievementsOne : copy.share.achievementsMany,
    t.size.bodyLg,
    t.weight.bold,
    i.panel == null ? i.accent : i.fg,
  );
  if (won.length == 1) {
    final (key, (name, said)) = won.single;
    return SizedBox(
      width: 270,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AchievementPlate(key, earned: true, size: 210),
          const SizedBox(height: 14),
          heading,
          words(name, t.size.headline, t.weight.heavy, i.fg),
          const SizedBox(height: 4),
          words(said, t.size.body, t.weight.regular, i.quiet),
        ],
      ),
    );
  }
  return SizedBox(
    width: 290,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        heading,
        for (final (key, (name, _)) in won)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                AchievementPlate(key, earned: true, size: 76),
                const SizedBox(width: 14),
                Expanded(
                  child: words(name, t.size.title, t.weight.heavy, i.fg),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
