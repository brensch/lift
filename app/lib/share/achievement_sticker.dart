/// The stickers of an achievement: all of it, or a part.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../logic/achievements.dart';
import '../theme/theme_spec.dart';
import '../widgets/gym_bro/plate.dart';
import 'share_workout.dart';
import 'sticker_ink.dart';

/// The one [w] won: its picture, large, with its words under it.
Widget achievementSticker(ThemeSpec t, InkColors i, ShareWorkout w) => SizedBox(
  width: 270,
  child: Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      AchievementPlate(w.achievements.first, earned: true, size: 210),
      const SizedBox(height: 14),
      wordsSticker(t, i, w),
    ],
  ),
);

/// The plate alone of the one [w] is of.
Widget plateSticker(ShareWorkout w) =>
    AchievementPlate(w.achievements.first, earned: true, size: 300);

/// Its words alone.
Widget wordsSticker(ThemeSpec t, InkColors i, ShareWorkout w) {
  final said = achievementCopy(w.achievements.first, earned: true);
  if (said == null) return const SizedBox.shrink();
  return SizedBox(width: 270, child: _said(t, i, said));
}

/// An achievement's name and what is said of it, under what it is.
Widget _said(ThemeSpec t, InkColors i, (String, String) achievement) {
  final (name, said) = achievement;
  Text line(String text, double size, FontWeight weight, Color color) =>
      _text(i, text, size, weight, color, TextAlign.center);
  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      line(
        copy.share.achievementsOne,
        t.size.bodyLg,
        t.weight.bold,
        _headed(i),
      ),
      line(name, t.size.headline, t.weight.heavy, i.fg),
      const SizedBox(height: 4),
      line(said, t.size.body, t.weight.regular, i.quiet),
    ],
  );
}

Color _headed(InkColors i) => i.panel == null ? i.accent : i.fg;

Text _text(
  InkColors i,
  String text,
  double size,
  FontWeight weight,
  Color color, [
  TextAlign align = TextAlign.start,
]) => Text(
  text,
  textAlign: align,
  style: TextStyle(
    fontSize: size,
    fontWeight: weight,
    color: color,
    shadows: i.shadows,
  ),
);
