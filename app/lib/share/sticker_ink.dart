/// The colours a sticker is painted with, for each ink.
library;

import 'package:material_ui/material_ui.dart';

import '../theme/theme_spec.dart';
import 'sticker_kinds.dart';

/// The colours one ink paints with.
class InkColors {
  final Color fg;
  final Color quiet;
  final Color accent;
  final Color heart;
  final Color? panel;
  final List<Shadow>? shadows;

  const InkColors({
    required this.fg,
    required this.quiet,
    required this.accent,
    required this.heart,
    this.panel,
    this.shadows,
  });

  factory InkColors.of(ThemeSpec t, StickerInk ink) => switch (ink) {
    StickerInk.light => InkColors(
      fg: t.onPrimary,
      quiet: t.onPrimary,
      // Orange over white, as Strava marks its news.
      accent: t.primary,
      heart: t.primary,
      shadows: [Shadow(color: t.scrim, blurRadius: 10)],
    ),
    StickerInk.dark => InkColors(
      fg: t.text,
      quiet: t.muted,
      accent: t.primary,
      heart: t.primary,
    ),
    StickerInk.paper => InkColors(
      fg: t.text,
      quiet: t.muted,
      accent: t.primary,
      heart: t.primary,
      panel: t.panel,
    ),
    StickerInk.orange => InkColors(
      fg: t.onPrimary,
      quiet: t.onPrimary,
      accent: t.onPrimary,
      heart: t.onPrimary,
      panel: t.primary,
    ),
  };
}
