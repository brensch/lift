/// The stickers in words: its title, its quote and who came.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../logic/motivation.dart';
import '../theme/theme_spec.dart';
import 'share_workout.dart';
import 'sticker_ink.dart';
import 'sticker_words.dart';

/// The workout's quote and who it is by, nothing else (the mark goes under it).
Widget quoteSticker(ThemeSpec t, InkColors i, ShareWorkout w) => SizedBox(
  width: 280,
  child: Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        w.motivation.text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: t.size.headline,
          fontWeight: t.weight.heavy,
          color: i.fg,
          height: 1.15,
          shadows: i.shadows,
        ),
      ),
      if (w.motivation.by.isNotEmpty) ...[
        const SizedBox(height: 6),
        Text(
          motivationBy(w.motivation),
          style: TextStyle(
            fontSize: t.size.body,
            color: i.quiet,
            shadows: i.shadows,
          ),
        ),
      ],
    ],
  ),
);

/// The title sticker: what it was, and when.
Widget titleSticker(ThemeSpec t, InkColors i, ShareWorkout w) => SizedBox(
  width: 280,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        shareTitle(w),
        maxLines: 2,
        style: TextStyle(
          fontSize: t.size.headlineLg,
          fontWeight: t.weight.heavy,
          color: i.fg,
          height: 1.05,
          shadows: i.shadows,
        ),
      ),
      const SizedBox(height: 4),
      Text.rich(
        t.figuresIn(
          shareSubtitle(w),
          TextStyle(fontSize: t.size.body, color: i.quiet, shadows: i.shadows),
        ),
        maxLines: 2,
      ),
    ],
  ),
);

/// The together sticker: who came.
Widget togetherSticker(ThemeSpec t, InkColors i, ShareWorkout w) {
  final names = w.friends.take(4).toList();
  return SizedBox(
    width: 280,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          copy.share.together,
          style: TextStyle(
            fontSize: t.size.title,
            fontWeight: t.weight.bold,
            color: i.accent,
            shadows: i.shadows,
          ),
        ),
        for (final name in names)
          SizedBox(
            height: names.length > 2 ? 48 : 72,
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                name,
                style: TextStyle(
                  fontSize: t.size.giant * 1.4,
                  fontWeight: t.weight.heavy,
                  color: i.fg,
                  height: 1,
                  shadows: i.shadows,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
