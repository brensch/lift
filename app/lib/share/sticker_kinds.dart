/// The share stickers there are, the ink and card each can be drawn in,
/// and which of them a workout has.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import 'share_workout.dart';
import 'drawn_stickers.dart' show weighsSomething;

class StoryCanvas {
  /// The story every sticker is placed on.
  static const size = Size(360, 640);
}

/// The kinds of sticker, in the order the tray offers them.
enum StickerKind {
  wordmark,
  achievements,
  plate,
  words,
  spin,
  records,
  badge,
  sets,
  pills,
  edge,
  bestSet,
  barbell,
  cars,
  boarding,
  facts,
  strip,
  stats,
  title,
  record,
  together,
  numbers,
  heart,
  muscles,
  split,
  ring,
  yap,
  stamp,
  quote,
  receipt,
}

extension StickerKindName on StickerKind {
  String get label => switch (this) {
    StickerKind.wordmark => copy.share.wordmark,
    StickerKind.achievements => copy.share.achievements,
    StickerKind.plate => copy.share.plate,
    StickerKind.words => copy.share.words,
    StickerKind.spin => copy.share.video,
    StickerKind.records => copy.share.records,
    StickerKind.sets => copy.share.fullWorkout,
    StickerKind.badge => copy.share.badge,
    StickerKind.pills => copy.share.pills,
    StickerKind.edge => copy.share.edge,
    StickerKind.bestSet => copy.share.bestSet,
    StickerKind.barbell => copy.share.barbell,
    StickerKind.cars => copy.share.cars,
    StickerKind.boarding => copy.share.boarding,
    StickerKind.facts => copy.share.facts,
    StickerKind.strip => copy.share.strip,
    StickerKind.stats => copy.share.stats,
    StickerKind.title => copy.share.workout,
    StickerKind.record => copy.share.recordChip,
    StickerKind.together => copy.share.together,
    StickerKind.numbers => copy.share.numbers,
    StickerKind.heart => copy.share.heartRate,
    StickerKind.muscles => copy.share.muscles,
    StickerKind.split => copy.share.split,
    StickerKind.ring => copy.share.ring,
    StickerKind.yap => copy.share.yap,
    StickerKind.stamp => copy.share.stamp,
    StickerKind.quote => copy.share.quote,
    StickerKind.receipt => copy.share.receipt,
  };

  /// Whether it shows a weight, so it has a choice to hide them.
  bool get weighs => switch (this) {
    StickerKind.records ||
    StickerKind.badge ||
    StickerKind.sets ||
    StickerKind.pills ||
    StickerKind.edge ||
    StickerKind.bestSet ||
    StickerKind.barbell ||
    StickerKind.cars ||
    StickerKind.boarding ||
    StickerKind.facts ||
    StickerKind.stats ||
    StickerKind.record ||
    StickerKind.numbers ||
    StickerKind.stamp ||
    StickerKind.receipt => true,
    _ => false,
  };

  /// Whether it shows the heart rate when there is one, so it has a
  /// choice to leave it off.
  bool get beats => switch (this) {
    StickerKind.sets ||
    StickerKind.pills ||
    StickerKind.edge ||
    StickerKind.stats ||
    StickerKind.numbers ||
    StickerKind.strip ||
    StickerKind.receipt => true,
    _ => false,
  };

  /// Whether it can be drawn in each [StickerInk]: the receipt, the boarding
  /// pass and the facts are their own paper, and a plate its own rubber. (The barbell's bar takes the ink only when its plates aren't
  /// in their own colours.)
  bool get inked =>
      this != StickerKind.receipt &&
      this != StickerKind.boarding &&
      this != StickerKind.facts &&
      this != StickerKind.plate &&
      this != StickerKind.spin;
}

/// The stickers [w] has something for, as the page offers them: what it won
/// and its records first, when it has any; the receipt last. Not the mark, which
/// every sticker carries already.
///
/// One achievement is in parts too: its plate, its words and, where the phone
/// [spins] it, its plate turning.
List<StickerKind> stickersFor(ShareWorkout w, {bool spins = false}) => [
  if (w.achievements.isNotEmpty) ...[
    StickerKind.achievements,
    StickerKind.plate,
    StickerKind.words,
    if (spins) StickerKind.spin,
  ],
  // The rest are of a workout.
  if (!w.alone) ..._workoutStickers(w),
];

List<StickerKind> _workoutStickers(ShareWorkout w) => [
  if (w.records.isNotEmpty) StickerKind.records,
  for (final k in StickerKind.values)
    if (switch (k) {
      StickerKind.wordmark ||
      StickerKind.receipt ||
      StickerKind.achievements ||
      StickerKind.plate ||
      StickerKind.words ||
      StickerKind.spin ||
      StickerKind.records => false,
      StickerKind.sets => w.lifts.any((l) => l.done.isNotEmpty),
      StickerKind.badge => w.records.isNotEmpty,
      StickerKind.barbell => liftsFor(StickerKind.barbell, w).isNotEmpty,
      StickerKind.cars => weighsSomething(w),
      StickerKind.boarding || StickerKind.facts => w.lifts.isNotEmpty,
      StickerKind.strip => w.hasSplit && w.phases.isNotEmpty,
      StickerKind.record => w.highlight != null,
      StickerKind.together => w.friends.isNotEmpty,
      StickerKind.heart => w.bpm.length > 1,
      StickerKind.muscles => w.muscles.isNotEmpty,
      StickerKind.split || StickerKind.ring || StickerKind.yap => w.hasSplit,
      StickerKind.quote => w.motivation.text.isNotEmpty,
      _ => true,
    })
      k,
  StickerKind.receipt,
];

/// How a sticker is coloured: bare light letters (for photos and dark
/// grounds), bare dark ones, or on a panel of its own.
enum StickerInk { light, dark, paper, orange }

/// How one card draws its sticker: the options its settings change.
class CardStyle {
  final StickerInk ink;
  final bool weights;

  /// The lift a one-lift sticker shows ([ShareLift.exercise]); null for
  /// the workout's own highlight.
  final String? lift;

  /// The barbell's plates in their own colours, not all in the ink.
  final bool plates;

  /// The heart rate shown, where the sticker has it.
  final bool heart;

  /// The heart rate's line shaded by the lift being done.
  final bool regions;

  /// The records ([WorkoutRecord.key]) left off.
  final Set<String> hidden;

  /// The warmups shown, where the sticker has them.
  final bool warmups;

  /// How the pills line up: left, centre or right.
  final WrapAlignment align;

  /// The heart card's figures over its line; off, the line alone.
  final bool figures;

  const CardStyle({
    this.ink = StickerInk.light,
    this.weights = true,
    this.lift,
    this.plates = false,
    this.heart = true,
    this.regions = false,
    this.hidden = const {},
    this.warmups = true,
    this.align = WrapAlignment.center,
    this.figures = true,
  });

  CardStyle copyWith({
    StickerInk? ink,
    bool? weights,
    String? lift,
    bool? plates,
    bool? heart,
    bool? regions,
    Set<String>? hidden,
    bool? warmups,
    WrapAlignment? align,
    bool? figures,
  }) => CardStyle(
    ink: ink ?? this.ink,
    weights: weights ?? this.weights,
    lift: lift ?? this.lift,
    plates: plates ?? this.plates,
    heart: heart ?? this.heart,
    regions: regions ?? this.regions,
    hidden: hidden ?? this.hidden,
    warmups: warmups ?? this.warmups,
    align: align ?? this.align,
    figures: figures ?? this.figures,
  );
}

extension StickerChoices on StickerKind {
  /// Whether it is of an achievement: all of these show the same one.
  bool get ofAchievement => switch (this) {
    StickerKind.achievements ||
    StickerKind.plate ||
    StickerKind.words ||
    StickerKind.spin => true,
    _ => false,
  };

  /// Whether the card can pick which lift it shows.
  bool get picksLift =>
      this == StickerKind.bestSet || this == StickerKind.barbell;

  /// Whether its card's mark goes centred under it (it stands in the
  /// middle) rather than over it as a heading (it reads from the left).
  bool get markBelow => switch (this) {
    StickerKind.achievements ||
    StickerKind.words ||
    StickerKind.badge ||
    StickerKind.barbell ||
    StickerKind.cars ||
    StickerKind.record ||
    StickerKind.heart ||
    StickerKind.muscles ||
    StickerKind.ring ||
    StickerKind.yap ||
    StickerKind.quote ||
    StickerKind.together => true,
    _ => false,
  };

  /// Whether its card needs no mark: the sticker carries it, or is a plate
  /// by itself.
  bool get marked =>
      this == StickerKind.plate ||
      this == StickerKind.spin ||
      this == StickerKind.receipt ||
      this == StickerKind.boarding ||
      this == StickerKind.facts ||
      this == StickerKind.pills ||
      this == StickerKind.stamp ||
      this == StickerKind.edge;
}

/// The lifts a one-lift card can show: those with a weighted top set,
/// heaviest first; only barbell lifts for the barbell.
List<ShareLift> liftsFor(StickerKind kind, ShareWorkout w) => [
  for (final l in w.lifts)
    if (l.topWeightLb > 0 &&
        l.topReps > 0 &&
        (kind != StickerKind.barbell || l.barbell))
      l,
]..sort((a, b) => b.topWeightLb.compareTo(a.topWeightLb));
