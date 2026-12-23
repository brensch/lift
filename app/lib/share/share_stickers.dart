/// The share stickers: a finished workout in pieces (its best set, its
/// numbers, a receipt, the muscles it trained, who came) that the share
/// page lays over a photo, a colour or nothing, each in the app's own type.
/// Everything is laid out in the units of one [StoryCanvas.size] story,
/// drawn at three times it (1080 × 1920) and saved cut down to the sticker.
library;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/theme_spec.dart';
import 'share_workout.dart';
import 'sticker_kinds.dart';
import 'sticker_ink.dart';
import 'sticker_wordmark.dart';
import 'achievement_sticker.dart';
import 'record_stickers.dart';
import 'lift_stickers.dart';
import 'summary_stickers.dart';
import 'title_stickers.dart';
import 'heart_stickers.dart';
import 'drawn_stickers.dart';
import 'paper_stickers.dart';
import 'receipt_sticker.dart';
import 'split_stickers.dart';

/// One sticker, at its own size in story units.
class Sticker extends StatelessWidget {
  final StickerKind kind;
  final ShareWorkout workout;
  final StickerInk ink;
  final bool weights;

  /// The barbell's plates in their own colours; otherwise all in the ink.
  final bool plates;

  /// The heart rate shown where the sticker has it ([StickerKindName.beats]).
  final bool heart;

  /// The heart rate's line shaded by the lift being done.
  final bool regions;

  /// The warmups shown, where the sticker has them.
  final bool warmups;

  /// How the pills line up.
  final WrapAlignment align;

  /// The heart card's figures over its line.
  final bool figures;

  const Sticker({
    super.key,
    required this.kind,
    required this.workout,
    required this.ink,
    this.weights = true,
    this.plates = false,
    this.heart = true,
    this.regions = false,
    this.warmups = true,
    this.align = WrapAlignment.center,
    this.figures = true,
  });

  // It leaves the app: the same whatever the app's page is in.
  @override
  Widget build(BuildContext context) => InLight(child: Builder(builder: _draw));

  Widget _draw(BuildContext context) {
    final t = context.tokens;
    final i = InkColors.of(t, ink);
    // The edge's switch is its line along the top: its average stays.
    final w = heart || kind == StickerKind.heart || kind == StickerKind.edge
        ? workout
        : workout.withoutHeart();
    final body = switch (kind) {
      StickerKind.wordmark => wordmarkSticker(t, i),
      StickerKind.achievements => achievementSticker(t, i, w),
      StickerKind.plate || StickerKind.spin => plateSticker(w),
      StickerKind.words => wordsSticker(t, i, w),
      StickerKind.records => recordsSticker(t, i, w, weights),
      StickerKind.sets => setsSticker(t, i, w, weights, regions, warmups),
      StickerKind.badge => badgeSticker(t, i, w, weights),
      StickerKind.pills => pillsSticker(t, i, w, weights, align),
      StickerKind.edge => edgeSticker(t, i, w, weights, heart),
      StickerKind.bestSet => bestSetSticker(t, i, w, weights),
      StickerKind.barbell => barbellSticker(t, i, w, weights, plates),
      StickerKind.cars => carsSticker(t, i, w, weights),
      StickerKind.boarding => BoardingPassSticker(w, weights),
      StickerKind.facts => FactsSticker(w, weights),
      StickerKind.strip => stripSticker(t, i, w),
      StickerKind.stats => statsSticker(t, i, w, weights),
      StickerKind.title => titleSticker(t, i, w),
      StickerKind.record => recordSticker(t, i, w, weights),
      StickerKind.together => togetherSticker(t, i, w),
      StickerKind.numbers => numbersSticker(t, i, w, weights),
      StickerKind.heart => heartSticker(t, i, w, regions, figures),
      StickerKind.muscles => musclesSticker(t, i, w),
      StickerKind.split => splitSticker(t, i, w),
      StickerKind.ring => ringSticker(t, i, w),
      StickerKind.yap => yapSticker(t, i, w),
      StickerKind.stamp => stampSticker(t, i, w, weights),
      StickerKind.quote => quoteSticker(t, i, w),
      StickerKind.receipt => ReceiptSticker(w, weights),
    };
    final panel = kind.inked ? i.panel : null;
    // The phone's text size is for reading the app, not for a picture.
    return MediaQuery.withNoTextScaling(
      child: Material(
        type: MaterialType.transparency,
        child: panel == null
            ? body
            : DecoratedBox(
                decoration: BoxDecoration(color: panel, borderRadius: t.brLg),
                child: Padding(
                  padding:
                      kind == StickerKind.wordmark || kind == StickerKind.record
                      ? const EdgeInsets.symmetric(horizontal: 14, vertical: 8)
                      : const EdgeInsets.all(18),
                  child: body,
                ),
              ),
      ),
    );
  }
}
