/// The share stickers: a finished workout in pieces (its best set, its
/// numbers, a receipt, the muscles it trained, who came) that the share
/// page lays over a photo, a colour or nothing, each in the app's own type.
/// Everything is laid out in the units of one [StoryCanvas.size] story,
/// saved at three times it (1080 × 1920).
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart';
import '../gen/workout/v1/workout.pb.dart' show RecordKind;
import '../logic/session_state.dart';
import '../logic/utils.dart';
import '../logic/weight_units.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/lift_lines.dart';
import '../widgets/wordmark.dart';
import '../widgets/plate_visualization.dart';
import 'share_workout.dart';

class StoryCanvas {
  /// The story every sticker is placed on.
  static const size = Size(360, 640);
}

/// The kinds of sticker, in the order the tray offers them.
enum StickerKind {
  wordmark,
  records,
  badge,
  sets,
  pills,
  edge,
  bestSet,
  barbell,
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
    StickerKind.records => copy.share.records,
    StickerKind.sets => copy.share.fullWorkout,
    StickerKind.badge => copy.share.badge,
    StickerKind.pills => copy.share.pills,
    StickerKind.edge => copy.share.edge,
    StickerKind.bestSet => copy.share.bestSet,
    StickerKind.barbell => copy.share.barbell,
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
    StickerKind.receipt => true,
    _ => false,
  };

  /// Whether it can be drawn in each [StickerInk]: the receipt is its own
  /// paper. (The barbell's bar takes the ink only when its plates aren't
  /// in their own colours.)
  bool get inked => this != StickerKind.receipt;
}

/// The stickers [w] has something for, as the page offers them: its
/// records first when it set any, then the receipt. Not the mark, which
/// every sticker carries already.
List<StickerKind> stickersFor(ShareWorkout w) => [
  if (w.records.isNotEmpty) StickerKind.records,
  for (final k in StickerKind.values)
    if (switch (k) {
      StickerKind.wordmark ||
      StickerKind.receipt ||
      StickerKind.records => false,
      StickerKind.sets => w.lifts.any((l) => l.done.isNotEmpty),
      StickerKind.badge => w.records.isNotEmpty,
      StickerKind.barbell => liftsFor(StickerKind.barbell, w).isNotEmpty,
      StickerKind.record => w.highlight != null,
      StickerKind.together => w.friends.isNotEmpty,
      StickerKind.heart => w.bpm.length > 1,
      StickerKind.muscles => w.muscles.isNotEmpty,
      StickerKind.split || StickerKind.ring || StickerKind.yap => w.hasSplit,
      StickerKind.quote => w.motivation.isNotEmpty,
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

  /// The records left off ([WorkoutRecord.key]).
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
  /// Whether the card can pick which lift it shows.
  bool get picksLift =>
      this == StickerKind.bestSet || this == StickerKind.barbell;

  /// Whether its card's mark goes centred under it (it stands in the
  /// middle) rather than over it as a heading (it reads from the left).
  bool get markBelow => switch (this) {
    StickerKind.badge ||
    StickerKind.barbell ||
    StickerKind.record ||
    StickerKind.heart ||
    StickerKind.muscles ||
    StickerKind.ring ||
    StickerKind.yap ||
    StickerKind.quote ||
    StickerKind.together => true,
    _ => false,
  };

  /// Whether the sticker carries the mark itself, so its card needs none.
  bool get marked =>
      this == StickerKind.receipt ||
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

/// The colours one ink paints with.
class _Ink {
  final Color fg;
  final Color quiet;
  final Color accent;
  final Color heart;
  final Color? panel;
  final List<Shadow>? shadows;

  const _Ink({
    required this.fg,
    required this.quiet,
    required this.accent,
    required this.heart,
    this.panel,
    this.shadows,
  });

  factory _Ink.of(ThemeSpec t, StickerInk ink) => switch (ink) {
    StickerInk.light => _Ink(
      fg: t.onPrimary,
      quiet: t.onPrimary,
      // Orange over white, as Strava marks its news.
      accent: t.primary,
      heart: t.primary,
      shadows: [Shadow(color: t.scrim, blurRadius: 10)],
    ),
    StickerInk.dark => _Ink(
      fg: t.text,
      quiet: t.muted,
      accent: t.primary,
      heart: t.primary,
    ),
    StickerInk.paper => _Ink(
      fg: t.text,
      quiet: t.muted,
      accent: t.primary,
      heart: t.primary,
      panel: t.panel,
    ),
    StickerInk.orange => _Ink(
      fg: t.onPrimary,
      quiet: t.onPrimary,
      accent: t.onPrimary,
      heart: t.onPrimary,
      panel: t.primary,
    ),
  };
}

/// One sticker, at its own size in story units.
class Sticker extends StatelessWidget {
  final StickerKind kind;
  final ShareWorkout workout;
  final StickerInk ink;
  final bool weights;
  final Color Function(double plate) plateColor;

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
    required this.plateColor,
    this.weights = true,
    this.plates = false,
    this.heart = true,
    this.regions = false,
    this.warmups = true,
    this.align = WrapAlignment.center,
    this.figures = true,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final i = _Ink.of(t, ink);
    // The edge's switch is its line along the top: its average stays.
    final w = heart || kind == StickerKind.heart || kind == StickerKind.edge
        ? workout
        : workout.withoutHeart();
    final body = switch (kind) {
      StickerKind.wordmark => _wordmark(t, i),
      StickerKind.records => _records(t, i, w, weights),
      StickerKind.sets => _sets(t, i, w, weights, regions, warmups),
      StickerKind.badge => _badge(t, i, w, weights),
      StickerKind.pills => _pills(t, i, w, weights, align),
      StickerKind.edge => _edge(t, i, w, weights, heart),
      StickerKind.bestSet => _bestSet(t, i, w, weights),
      StickerKind.barbell => _barbell(t, i, w, weights, plates),
      StickerKind.stats => _stats(t, i, w, weights),
      StickerKind.title => _titled(t, i, w),
      StickerKind.record => _record(t, i, w, weights),
      StickerKind.together => _together(t, i, w),
      StickerKind.numbers => _numbers(t, i, w, weights),
      StickerKind.heart => _heart(t, i, w, regions, figures),
      StickerKind.muscles => _muscles(t, i, w),
      StickerKind.split => _splitCard(t, i, w),
      StickerKind.ring => _ring(t, i, w),
      StickerKind.yap => _yap(t, i, w),
      StickerKind.stamp => _stamp(t, i, w, weights),
      StickerKind.quote => _quote(t, i, w),
      StickerKind.receipt => _Receipt(w, weights),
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

// ─── Words and figures ─────────────────────────────────────────────────

String _weight(double lb, WeightUnit unit) => formatWeight(lb, unit);
String _unit(WeightUnit unit) => weightUnitSuffix(unit);
String _volumeFigure(ShareWorkout w) =>
    _grouped(displayWeightFromPounds(w.volumeLb, w.unit).round());
String _time(ShareWorkout w) => formatDurationSummary(w.durationMs ~/ 1000);

/// 7350 → "7,350".
String _grouped(int n) {
  final s = n.abs().toString();
  final out = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
    out.write(s[i]);
  }
  return out.toString();
}

/// "Mon 7 Dec".
String _date(DateTime d) {
  final days = copy.share.weekdays.split(' ');
  final months = copy.share.months.split(' ');
  return '${days[(d.weekday - 1) % days.length]} ${d.day} '
      '${months[(d.month - 1) % months.length]}';
}

/// "Sam", "Sam and Alex", "Sam, Alex and Jo".
String _names(List<String> names) {
  if (names.length < 2) return names.join();
  return '${names.take(names.length - 1).join(', ')} '
      '${copy.share.and} ${names.last}';
}

String _subtitle(ShareWorkout w) {
  final parts = [_date(w.startedAt), _time(w)];
  if (w.friends.isNotEmpty) {
    parts.add(copy.share.withNames.replaceAll('{names}', _names(w.friends)));
  }
  return parts.join(' · ');
}

String _title(ShareWorkout w) =>
    w.name.isNotEmpty ? w.name : copy.summary.title;

/// A figure as big as its box lets it be.
Widget _big(ThemeSpec t, String text, _Ink i, {required double box}) =>
    SizedBox(
      height: box,
      child: FittedBox(
        fit: BoxFit.contain,
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          style: t.mono(
            TextStyle(
              fontSize: t.size.giant,
              fontWeight: t.weight.medium,
              color: i.fg,
              height: 1,
              shadows: i.shadows,
            ),
          ),
        ),
      ),
    );

/// A label over its figure.
Widget _stat(
  ThemeSpec t,
  _Ink i,
  String label,
  String value, [
  String unit = '',
]) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  mainAxisSize: MainAxisSize.min,
  children: [
    Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: t.size.small,
        color: i.quiet,
        shadows: i.shadows,
      ),
    ),
    Text.rich(
      TextSpan(
        text: value,
        style: t.mono(
          TextStyle(
            fontSize: t.size.titleLg,
            fontWeight: t.weight.medium,
            color: i.fg,
            shadows: i.shadows,
          ),
        ),
        children: [
          if (unit.isNotEmpty)
            TextSpan(
              text: ' $unit',
              style: t.mono(
                TextStyle(
                  fontSize: t.size.body,
                  color: i.quiet,
                  shadows: i.shadows,
                ),
              ),
            ),
        ],
      ),
    ),
  ],
);

// ─── The stickers ──────────────────────────────────────────────────────

/// How the SCHLIFT on the cards wobbles: one still moment of the app's
/// wobble, drawn afresh each time the share screen opens
/// ([newShareWobble]), each card its own.
int _wobbleSeed = 0;

/// A new wobble for the wordmark on the cards: the share screen, opening.
void newShareWobble() => _wobbleSeed = math.Random().nextInt(1 << 31);

/// [card] tells the cards apart: each wobbles its own way.
Widget _wobbly(TextStyle style, {required int card}) => StillWordmark(
  style: style,
  seed: _wobbleSeed + card * 7919,
  // Hardly apart or out of line, so they stay evenly spaced; a little
  // more tilted than the app's, jumbled.
  across: 0.2,
  up: 0.5,
  tilt: 1.6,
);

Widget _wordmark(ThemeSpec t, _Ink i) => _wobbly(
  t.wordmark(
    TextStyle(fontSize: t.size.titleLg, color: i.fg, shadows: i.shadows),
  ),
  card: 1,
);

Widget _bestSet(ThemeSpec t, _Ink i, ShareWorkout w, bool weights) {
  final h = w.highlight;
  final String kicker, figure, unit;
  if (h == null) {
    kicker = weights ? copy.share.volume : copy.share.sets;
    figure = weights ? _volumeFigure(w) : '${w.sets}';
    unit = weights ? _unit(w.unit) : copy.share.setsUnit;
  } else if (!weights) {
    kicker = h.lift.name;
    figure = '${h.lift.reps}';
    unit = copy.share.repsUnit;
  } else {
    kicker =
        '${h.record ? copy.share.record : copy.share.topSet} · ${h.lift.name}';
    figure = _weight(h.lift.topWeightLb, w.unit);
    unit = '${_unit(w.unit)} × ${h.lift.topReps}';
  }
  return SizedBox(
    width: 280,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          kicker,
          maxLines: 2,
          style: TextStyle(
            fontSize: t.size.title,
            fontWeight: t.weight.bold,
            color: h?.record ?? false ? i.accent : i.fg,
            height: 1.15,
            shadows: i.shadows,
          ),
        ),
        const SizedBox(height: 6),
        _big(t, figure, i, box: 130),
        Text.rich(
          t.figuresIn(
            unit,
            TextStyle(
              fontSize: t.size.headline,
              color: i.fg,
              shadows: i.shadows,
            ),
          ),
        ),
      ],
    ),
  );
}

/// The bar as loaded for the lift's top set, drawn as the plate
/// calculator draws it, and the lift and that set under it: its weight
/// and reps.
Widget _barbell(
  ThemeSpec t,
  _Ink i,
  ShareWorkout w,
  bool weights,
  bool coloured,
) {
  final h = w.highlight;
  if (h == null) return const SizedBox.shrink();
  return SizedBox(
    width: 300,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // The calculator's bar, one end: loaded as the top set was.
        HalfBarbell(
          weightLb: h.lift.topWeightLb,
          height: 160,
          solid: coloured ? null : i.fg,
        ),
        const SizedBox(height: 14),
        Text(
          h.lift.name,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: TextStyle(
            fontSize: t.size.title,
            fontWeight: t.weight.bold,
            color: i.fg,
            shadows: i.shadows,
          ),
        ),
        Text.rich(
          t.figuresIn(
            weights
                ? '${_weight(h.lift.topWeightLb, w.unit)} ${_unit(w.unit)} × ${h.lift.topReps}'
                : '${h.lift.topReps} ${copy.share.repsUnit}',
            TextStyle(
              fontSize: t.size.headline,
              color: i.fg,
              shadows: i.shadows,
            ),
          ),
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}

Widget _stats(ThemeSpec t, _Ink i, ShareWorkout w, bool weights) {
  final avg = w.avgBpm;
  final stats = [
    if (weights)
      (copy.share.volume, _volumeFigure(w), _unit(w.unit))
    else
      (copy.share.sets, '${w.sets}', ''),
    (copy.share.time, _time(w), ''),
    if (avg != null)
      (copy.share.avgBpm, '$avg', '')
    else
      (copy.share.reps, '${w.reps}', ''),
  ];
  // All at one size, shrunk together if they must be: one long figure
  // never comes out smaller than the others beside it.
  return SizedBox(
    width: 304,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (n, (label, value, unit)) in stats.indexed) ...[
            if (n > 0) const SizedBox(width: 22),
            _stat(t, i, label, value, unit),
          ],
        ],
      ),
    ),
  );
}

/// The workout's quote, nothing else (the mark goes under it).
Widget _quote(ThemeSpec t, _Ink i, ShareWorkout w) => SizedBox(
  width: 280,
  child: Text(
    w.motivation,
    textAlign: TextAlign.center,
    style: TextStyle(
      fontSize: t.size.headline,
      fontWeight: t.weight.heavy,
      color: i.fg,
      height: 1.15,
      shadows: i.shadows,
    ),
  ),
);

Widget _titled(ThemeSpec t, _Ink i, ShareWorkout w) => SizedBox(
  width: 280,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        _title(w),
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
          _subtitle(w),
          TextStyle(fontSize: t.size.body, color: i.quiet, shadows: i.shadows),
        ),
        maxLines: 2,
      ),
    ],
  ),
);

/// What a record is called on the records sticker.
String recordName(RecordKind kind) => switch (kind) {
  RecordKind.RECORD_KIND_HEAVIEST => copy.share.recordHeaviest,
  RecordKind.RECORD_KIND_ESTIMATED_MAX => copy.share.recordMax,
  RecordKind.RECORD_KIND_REPS => copy.share.recordReps,
  RecordKind.RECORD_KIND_LIFT_VOLUME => copy.share.recordVolume,
  // RecordKind.RECORD_KIND_WORKOUT_VOLUME, the one kind left (an unknown
  // kind never gets this far: see [workoutRecords]).
  _ => copy.share.recordWorkoutVolume,
};

/// Every record the workout set: the lift, what kind, and the figure it set
/// beside the one it beat.
/// A record's figure as said: [v] (its value or the one it beat) in reps
/// or in [unit].
String recordFigure(WorkoutRecord r, double v, WeightUnit unit) =>
    switch (r.kind) {
      RecordKind.RECORD_KIND_REPS => '${v.round()} ${copy.share.repsUnit}',
      RecordKind.RECORD_KIND_ESTIMATED_MAX ||
      RecordKind.RECORD_KIND_HEAVIEST => '${_weight(v, unit)} ${_unit(unit)}',
      // The volumes.
      _ =>
        '${_grouped(displayWeightFromPounds(v, unit).round())} ${_unit(unit)}',
    };

Widget _records(ThemeSpec t, _Ink i, ShareWorkout w, bool weights) {
  String figure(WorkoutRecord r, double v) => recordFigure(r, v, w.unit);
  final shown = w.records
      .where((r) => weights || r.kind == RecordKind.RECORD_KIND_REPS)
      .take(6)
      .toList();
  // Every one switched off: an empty card.
  if (shown.isEmpty) return const SizedBox.shrink();
  return SizedBox(
    width: 290,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          shown.length == 1 ? copy.share.recordsOne : copy.share.recordsMany,
          style: TextStyle(
            fontSize: t.size.headline,
            fontWeight: t.weight.heavy,
            color: i.panel == null ? i.accent : i.fg,
            shadows: i.shadows,
          ),
        ),
        for (final r in shown) ...[
          const SizedBox(height: 10),
          Text(
            r.lift?.name ?? w.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: t.size.title,
              fontWeight: t.weight.bold,
              color: i.fg,
              shadows: i.shadows,
            ),
          ),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${recordName(r.kind)}  '),
                TextSpan(
                  text: figure(r, r.value),
                  style: t.mono(
                    TextStyle(fontWeight: t.weight.bold, color: i.fg),
                  ),
                ),
              ],
              style: TextStyle(
                fontSize: t.size.body,
                color: i.quiet,
                shadows: i.shadows,
              ),
            ),
          ),
          // What it beat, on a line of its own under the figure.
          if (weights || r.kind == RecordKind.RECORD_KIND_REPS)
            Text(
              copy.share.recordWas.replaceAll('{was}', figure(r, r.previous)),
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
}

/// The whole workout as the summary has it: each lift in a line, its name
/// at the left, its sets as circles (warmups small) and its weight at the
/// right; no rules between. The heart rate under it all.
Widget _sets(
  ThemeSpec t,
  _Ink i,
  ShareWorkout w,
  bool weights,
  bool regions,
  bool warmups,
) {
  final lifts = [
    for (final l in w.lifts)
      if (l.done.isNotEmpty) warmups ? l : l.withoutWarmups(),
  ];
  return SizedBox(
    width: 300,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        LiftLines(
          lifts: lifts,
          unit: w.unit,
          look: LiftLinesLook(
            ink: i.fg,
            // On a filled circle, the colour behind the sticker's letters.
            onInk: i.fg == t.onPrimary ? t.text : t.background,
            quiet: i.quiet,
            shadows: i.shadows,
            ruled: false,
            pad: 0,
            vertical: 6,
            weights: weights,
            // The card's width to fill: fewer circles (warmups off) are
            // bigger ones.
            most: 1.15,
          ),
        ),
        // The heart through it all, under the lifts.
        if (w.bpm.length > 1) ...[
          const SizedBox(height: 12),
          _HeartChart(w: w, i: i, height: 40, regions: regions),
        ],
      ],
    ),
  );
}

Widget _record(ThemeSpec t, _Ink i, ShareWorkout w, bool weights) {
  final h = w.highlight!;
  final kicker = h.record ? copy.share.record : copy.share.topSet;
  final text = weights
      ? '$kicker · ${h.lift.name} ${_weight(h.lift.topWeightLb, w.unit)} × ${h.lift.topReps}'
      : '$kicker · ${h.lift.name}';
  return Text.rich(
    t.figuresIn(
      text,
      TextStyle(
        fontSize: t.size.bodyLg,
        fontWeight: t.weight.bold,
        color: i.panel == null ? i.accent : i.fg,
        shadows: i.shadows,
      ),
    ),
  );
}

Widget _together(ThemeSpec t, _Ink i, ShareWorkout w) {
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

Widget _numbers(ThemeSpec t, _Ink i, ShareWorkout w, bool weights) {
  Widget row(String label, String figure, String unit) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: t.size.body,
            color: i.quiet,
            shadows: i.shadows,
          ),
        ),
        // Figure and unit as one line, so they share a baseline however
        // far a long figure is shrunk to fit.
        SizedBox(
          height: 46,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.bottomLeft,
            child: Text.rich(
              TextSpan(
                text: figure,
                style: t.mono(
                  TextStyle(
                    fontSize: t.size.display,
                    fontWeight: t.weight.medium,
                    color: i.fg,
                    height: 1,
                    shadows: i.shadows,
                  ),
                ),
                children: [
                  if (unit.isNotEmpty)
                    TextSpan(
                      text: ' $unit',
                      style: t.mono(
                        TextStyle(
                          fontSize: t.size.title,
                          color: i.quiet,
                          shadows: i.shadows,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
  // With heart rate, its line runs behind the numbers, through the middle,
  // as Strava runs a route under its stats.
  return SizedBox(
    width: 230,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        if (w.bpm.length > 1)
          Positioned(
            left: -24,
            right: -40,
            top: 128,
            height: 64,
            child: CustomPaint(
              painter: _HeartLine(
                w.bpm,
                i.heart,
                times: w.bpmAtMs.length == w.bpm.length ? w.bpmAtMs : null,
              ),
            ),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            row(
              copy.share.time,
              '${w.durationMs ~/ 60000}',
              copy.share.minutes,
            ),
            if (weights)
              row(copy.share.volume, _volumeFigure(w), _unit(w.unit))
            else
              row(copy.share.reps, '${w.reps}', ''),
            row(copy.share.sets, '${w.sets}', ''),
            if (w.kcal > 0) row(copy.share.kcal, '${w.kcal.round()}', ''),
          ],
        ),
      ],
    ),
  );
}

Widget _heart(
  ThemeSpec t,
  _Ink i,
  ShareWorkout w,
  bool regions,
  bool figures,
) => SizedBox(
  width: 280,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (figures) ...[
        Text.rich(
          t.figuresIn(
            '${copy.share.avgHr} ${w.avgBpm} · ${copy.share.maxHr} ${w.maxBpm}',
            TextStyle(
              fontSize: t.size.body,
              color: i.quiet,
              shadows: i.shadows,
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
      _HeartChart(w: w, i: i, height: 56, regions: regions),
    ],
  ),
);

/// The heart rate's line, and with [regions] each lift's stretch of it
/// shaded, its name under it.
class _HeartChart extends StatelessWidget {
  final ShareWorkout w;
  final _Ink i;
  final double height;
  final bool regions;

  const _HeartChart({
    required this.w,
    required this.i,
    required this.height,
    required this.regions,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final times = w.bpmAtMs;
    final timed = regions && times.length == w.bpm.length && times.length > 1;
    final from = timed ? times.first : 0;
    final span = timed ? math.max(times.last - from, 1) : 1;
    final bands = [
      if (timed)
        for (final l in w.lifts)
          if (l.toMs > l.fromMs && l.toMs > from && l.fromMs < times.last)
            (
              ((l.fromMs - from) / span).clamp(0.0, 1.0),
              ((l.toMs - from) / span).clamp(0.0, 1.0),
              l.name,
            ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        return SizedBox(
          width: width,
          height: height + (bands.isEmpty ? 0 : 20),
          child: Stack(
            children: [
              for (final (n, (a, b, _)) in bands.indexed)
                Positioned(
                  left: a * width,
                  width: math.max((b - a) * width, 2),
                  top: 0,
                  height: height,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: i.fg.withValues(alpha: n.isEven ? 0.16 : 0.08),
                      borderRadius: t.brXs,
                    ),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: height,
                child: CustomPaint(
                  painter: _HeartLine(
                    w.bpm,
                    i.heart,
                    times: timed ? times : null,
                  ),
                ),
              ),
              // Named where there's room for a name.
              for (final (a, b, name) in bands)
                if ((b - a) * width >= 40)
                  Positioned(
                    left: a * width,
                    width: math.max((b - a) * width, 2),
                    top: height + 3,
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      softWrap: false,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: t.size.caption,
                        color: i.quiet,
                        shadows: i.shadows,
                      ),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}

/// The biggest record, as a medal: a trophy in rays, the record under it.
Widget _badge(ThemeSpec t, _Ink i, ShareWorkout w, bool weights) {
  final r = w.records.firstWhere(
    (r) => weights || r.kind == RecordKind.RECORD_KIND_REPS,
    orElse: () => w.records.first,
  );
  final lift = r.lift;
  final what = switch (r.kind) {
    RecordKind.RECORD_KIND_REPS => '${r.value.round()} ${copy.share.repsUnit}',
    RecordKind.RECORD_KIND_HEAVIEST || RecordKind.RECORD_KIND_ESTIMATED_MAX =>
      '${_weight(r.value, w.unit)} ${_unit(w.unit)}',
    // The volumes.
    _ =>
      '${_grouped(displayWeightFromPounds(r.value, w.unit).round())} ${_unit(w.unit)}',
  };
  return SizedBox(
    width: 220,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: 110,
          child: CustomPaint(
            painter: _Rays(i.accent),
            child: Center(
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i.accent,
                ),
                child: Icon(
                  AppIcons.trophy,
                  size: 30,
                  color: i.accent == t.onPrimary ? t.primary : t.onPrimary,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          recordName(r.kind).toUpperCase(),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: t.size.small,
            fontWeight: t.weight.bold,
            letterSpacing: 1.2,
            color: i.quiet,
            shadows: i.shadows,
          ),
        ),
        Text(
          lift?.name ?? w.name,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: TextStyle(
            fontSize: t.size.title,
            fontWeight: t.weight.bold,
            color: i.fg,
            shadows: i.shadows,
          ),
        ),
        if (weights || r.kind == RecordKind.RECORD_KIND_REPS)
          Text.rich(
            t.figuresIn(
              what,
              TextStyle(
                fontSize: t.size.headlineLg,
                fontWeight: t.weight.bold,
                color: i.fg,
                shadows: i.shadows,
              ),
            ),
            textAlign: TextAlign.center,
          ),
      ],
    ),
  );
}

/// Short strokes standing out round a circle, as a medal shines.
class _Rays extends CustomPainter {
  final Color color;
  _Rays(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    // Two fans, either side, as a sun drawn by hand.
    for (final side in [-1.0, 1.0]) {
      for (var k = -2; k <= 2; k++) {
        final a = (side < 0 ? math.pi : 0) + k * 0.32;
        final d = Offset(math.cos(a), math.sin(a));
        canvas.drawLine(c + d * (r * 0.66), c + d * (r * 0.94), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Rays old) => old.color != color;
}

/// The workout as a cluster of outlined pills: the mark, the day, its
/// name, its lifts, its volume and heart rate; lined up left, centre or
/// right.
Widget _pills(
  ThemeSpec t,
  _Ink i,
  ShareWorkout w,
  bool weights,
  WrapAlignment align,
) {
  final day = dayDate(w.startedAt).toUpperCase();
  final items = <(String, bool)>[
    ('SCHLIFT', true),
    (day, false),
    (w.name.toUpperCase(), false),
    // The lifts done, by name.
    for (final l in w.lifts)
      if (l.done.isNotEmpty) (l.name.toUpperCase(), false),
    if (weights) ('${_volumeFigure(w)} ${_unit(w.unit).toUpperCase()}', false),
    if (w.avgBpm != null) ('${w.avgBpm} ${copy.share.bpmUnit}', false),
  ];
  return SizedBox(
    width: 300,
    child: Wrap(
      alignment: align,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (text, strong) in items)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: strong ? i.fg : null,
              border: Border.all(color: i.fg, width: 1.5),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              text,
              style: t.mono(
                TextStyle(
                  fontSize: t.size.small,
                  fontWeight: t.weight.bold,
                  letterSpacing: 0.6,
                  color: strong
                      ? (i.fg == t.onPrimary ? t.text : t.background)
                      : i.fg,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The numbers up the right-hand edge of the story, turned on their side,
/// with the mark at the top: small, out of the photo's way.
Widget _edge(ThemeSpec t, _Ink i, ShareWorkout w, bool weights, bool heart) {
  final line = heart && w.bpm.length > 1;
  final stats = [
    (copy.share.time, _time(w)),
    (copy.share.sets, '${w.sets}'),
    if (weights) (copy.share.volume, '${_volumeFigure(w)} ${_unit(w.unit)}'),
    if (w.avgBpm != null) (copy.share.avgBpm, '${w.avgBpm}'),
    if (w.hasSplit) (copy.workout.yapping, '${_pct(w.yappingMs, w)}%'),
  ];
  // Both edges of the story, as Strava's: the heart rate along the top,
  // the mark upright under it at the left, the numbers on their side down
  // the right, out of the photo's way.
  return SizedBox(
    width: 312,
    height: 560,
    child: Stack(
      children: [
        if (line)
          Positioned(
            left: 0,
            top: 0,
            // Up to the numbers' edge, not under them.
            right: 52,
            child: _HeartChart(w: w, i: i, height: 40, regions: false),
          ),
        Positioned(
          left: 0,
          top: line ? 50 : 0,
          child: _wobbly(
            t.wordmark(
              TextStyle(
                fontSize: t.size.title,
                color: i.fg,
                shadows: i.shadows,
              ),
            ),
            card: 2,
          ),
        ),
        Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (label, value) in stats)
                RotatedBox(
                  quarterTurns: 3,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: t.size.caption,
                          color: i.quiet,
                          shadows: i.shadows,
                        ),
                      ),
                      Text.rich(
                        t.figuresIn(
                          value,
                          TextStyle(
                            fontSize: t.size.body,
                            fontWeight: t.weight.bold,
                            color: i.fg,
                            shadows: i.shadows,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget _muscles(ThemeSpec t, _Ink i, ShareWorkout w) {
  final shown = w.muscles.take(6).toList();
  final most = shown.isEmpty ? 1.0 : shown.first.$2;
  String sets(double s) => s % 1 == 0 ? '${s.toInt()}' : s.toStringAsFixed(1);
  return SizedBox(
    width: 260,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          copy.share.musclesWorked,
          style: TextStyle(
            fontSize: t.size.title,
            fontWeight: t.weight.heavy,
            color: i.fg,
            shadows: i.shadows,
          ),
        ),
        const SizedBox(height: 10),
        for (final (name, s) in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: t.size.bodyLg,
                          fontWeight: t.weight.bold,
                          color: i.fg,
                          shadows: i.shadows,
                        ),
                      ),
                    ),
                    Text.rich(
                      t.figuresIn(
                        '${sets(s)} ${copy.share.setsUnit}',
                        TextStyle(
                          fontSize: t.size.small,
                          color: i.quiet,
                          shadows: i.shadows,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: t.brXs,
                  child: SizedBox(
                    height: 7,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(color: i.quiet.withValues(alpha: 0.3)),
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: (s / most).clamp(0.04, 1.0),
                          child: ColoredBox(color: i.accent),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// The heart rate as one line across its box.
class _HeartLine extends CustomPainter {
  final List<int> bpm;
  final Color color;

  /// When each reading was taken: placed along by time, not by count.
  final List<int>? times;

  _HeartLine(this.bpm, this.color, {this.times});

  /// Every reading, none skipped or smoothed: the line is as fine as the
  /// watch read it (and the card is drawn at three times its size).
  @override
  void paint(Canvas canvas, Size size) {
    final n = bpm.length;
    if (n < 2) return;
    final lo = bpm.reduce(math.min).toDouble();
    final hi = bpm.reduce(math.max).toDouble();
    final span = math.max(hi - lo, 10);
    final at = times;
    final t0 = at?.first ?? 0;
    final tSpan = at == null ? 1 : math.max(at.last - t0, 1);
    final path = Path();
    for (var k = 0; k < n; k++) {
      final x = at == null
          ? size.width * k / (n - 1)
          : size.width * (at[k] - t0) / tSpan;
      final y = size.height - (bpm[k] - lo) / span * size.height;
      k == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true
        // As bold as Strava's route line: it has to read over a photo.
        ..strokeWidth = 4.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_HeartLine old) => old.bpm != bpm || old.color != color;
}

// ─── Receipt: the workout rung up, on its own paper ───────────────────

class _Receipt extends StatelessWidget {
  final ShareWorkout w;
  final bool weights;
  const _Receipt(this.w, this.weights);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final ink = t.text;
    final style = TextStyle(fontSize: t.size.body, color: ink, height: 1.35);
    final quiet = style.copyWith(color: t.muted, fontSize: t.size.small);
    const shown = 6;
    Widget line(String left, String right, {bool strong = false}) {
      final s = strong
          ? style.copyWith(fontWeight: t.weight.bold, fontSize: t.size.subtitle)
          : style;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              left,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: s,
            ),
          ),
          const SizedBox(width: 12),
          Text(right, style: t.mono(s)),
        ],
      );
    }

    final avg = w.avgBpm;
    final h = w.highlight;
    return Container(
      width: 280,
      decoration: BoxDecoration(
        boxShadow: [BoxShadow(color: t.scrim, blurRadius: 18)],
      ),
      child: ClipPath(
        clipper: _TornEdge(),
        child: ColoredBox(
          color: t.panel,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _wobbly(
                  t.wordmark(TextStyle(fontSize: t.size.titleLg, color: ink)),
                  card: 3,
                ),
                const SizedBox(height: 4),
                Text(
                  _title(w),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style.copyWith(fontWeight: t.weight.bold),
                ),
                Text.rich(
                  t.figuresIn(_subtitle(w), quiet),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                ),
                _Dashes(ink),
                for (final l in w.lifts.take(shown)) ...[
                  line(
                    l.name,
                    weights
                        ? _grouped(
                            displayWeightFromPounds(l.volumeLb, w.unit).round(),
                          )
                        : '${l.reps}',
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text.rich(
                      t.figuresIn(
                        weights && l.topWeightLb > 0
                            ? '${l.sets} × ${l.topReps} @ ${_weight(l.topWeightLb, w.unit)}'
                            : '${l.sets} × ${l.topReps}',
                        quiet,
                      ),
                    ),
                  ),
                ],
                if (w.lifts.length > shown)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text.rich(
                      t.figuresIn('+ ${w.lifts.length - shown}', quiet),
                    ),
                  ),
                _Dashes(ink),
                if (weights)
                  line(
                    '${copy.share.total} ${_unit(w.unit)}',
                    _volumeFigure(w),
                    strong: true,
                  )
                else
                  line(copy.share.reps, '${w.reps}', strong: true),
                line(copy.share.sets, '${w.sets}'),
                line(copy.share.time, _time(w)),
                if (w.hasSplit)
                  for (final (label, ms, _) in _split(t, w))
                    line('  $label', '${_pct(ms, w)}% · ${_span(ms)}'),
                if (avg != null) line(copy.share.avgHr, '$avg'),
                if (h != null && h.record)
                  line(
                    '${copy.share.record} · ${h.lift.name}',
                    weights
                        ? '${_weight(h.lift.topWeightLb, w.unit)}×${h.lift.topReps}'
                        : '${h.lift.topReps} ${copy.share.repsUnit}',
                  ),
                _Dashes(ink),
                SizedBox(
                  height: 36,
                  width: double.infinity,
                  child: CustomPaint(painter: _Barcode(w.id, ink)),
                ),
                // The last word, under the barcode.
                const SizedBox(height: 10),
                Text(copy.share.thanks, style: quiet),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Dashes extends StatelessWidget {
  final Color color;
  const _Dashes(this.color);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: SizedBox(
      height: 1.5,
      width: double.infinity,
      child: CustomPaint(painter: _DashPainter(color)),
    ),
  );
}

class _DashPainter extends CustomPainter {
  final Color color;
  _DashPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height;
    for (var x = 0.0; x < size.width; x += 7) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset(math.min(x + 4, size.width), size.height / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// Bars from the workout's id: each workout its own, the same every time.
class _Barcode extends CustomPainter {
  final String seed;
  final Color color;
  _Barcode(this.seed, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    var s = seed.codeUnits.fold(7, (a, c) => (a * 31 + c) & 0x7fffffff) | 1;
    int next() => s = (s * 16807) % 2147483647;
    final paint = Paint()..color = color;
    var x = 0.0;
    while (x < size.width) {
      final w = 1.0 + next() % 3;
      if (next() % 3 != 0) {
        canvas.drawRect(Rect.fromLTWH(x, 0, w, size.height), paint);
      }
      x += w + 1 + next() % 2;
    }
  }

  @override
  bool shouldRepaint(_Barcode old) => old.seed != seed || old.color != color;
}

/// Paper torn off the till: a zigzag along the bottom.
class _TornEdge extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    const tooth = 8.0;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - tooth);
    var x = size.width;
    var down = true;
    while (x > 0) {
      x = math.max(0, x - tooth);
      path.lineTo(x, down ? size.height : size.height - tooth);
      down = !down;
    }
    return path..close();
  }

  @override
  bool shouldReclip(_TornEdge old) => false;
}

// ─── Lifting, resting, yapping ──────────────────────────────────────────

/// The workout's time three ways, as the app splits it, each in the
/// colour the live workout shows it in.
List<(String, int, Color)> _split(ThemeSpec t, ShareWorkout w) => [
  (copy.workout.lifting, w.liftingMs, t.lifting),
  (copy.workout.resting, w.restingMs, t.resting),
  (copy.workout.yapping, w.yappingMs, t.yapping),
];

/// [ms] as a whole percent of the split's total.
int _pct(int ms, ShareWorkout w) {
  final all = w.liftingMs + w.restingMs + w.yappingMs;
  return all == 0 ? 0 : (ms * 100 / all).round();
}

/// [ms] as the app writes a stretch of time: "6m", "1h 2m".
String _span(int ms) => formatDurationSummary(ms ~/ 1000);

/// The split as one thick bar, then each part under it: its name, its
/// share and its time, in its colour.
Widget _splitCard(ThemeSpec t, _Ink i, ShareWorkout w) {
  final parts = _split(t, w);
  return SizedBox(
    width: 300,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: t.brXs,
          child: SizedBox(
            height: 26,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (_, ms, colour) in parts)
                  if (ms > 0)
                    Expanded(
                      flex: math.max(1, ms ~/ 1000),
                      child: ColoredBox(color: colour),
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final (label, ms, colour) in parts)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: t.size.body,
                      fontWeight: t.weight.bold,
                      color: colour,
                      shadows: i.shadows,
                    ),
                  ),
                  Text.rich(
                    t.figuresIn(
                      '${_pct(ms, w)}%',
                      TextStyle(
                        fontSize: t.size.headline,
                        fontWeight: t.weight.bold,
                        color: i.fg,
                        shadows: i.shadows,
                      ),
                    ),
                  ),
                  Text(
                    _span(ms),
                    style: TextStyle(
                      fontSize: t.size.small,
                      color: i.quiet,
                      shadows: i.shadows,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    ),
  );
}

/// The split as a ring, the workout's length in the middle, the parts'
/// names around under it.
Widget _ring(ThemeSpec t, _Ink i, ShareWorkout w) {
  final parts = _split(t, w);
  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox.square(
        dimension: 200,
        child: CustomPaint(
          painter: _Ring([for (final (_, ms, c) in parts) (ms, c)]),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text.rich(
                  t.figuresIn(
                    _time(w),
                    TextStyle(
                      fontSize: t.size.headline,
                      fontWeight: t.weight.bold,
                      color: i.fg,
                      shadows: i.shadows,
                    ),
                  ),
                ),
                SizedBox(
                  width: 120,
                  child: Text(
                    w.name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: t.size.small,
                      color: i.quiet,
                      shadows: i.shadows,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 14),
      SizedBox(
        width: 260,
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            for (final (label, ms, colour) in parts)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: colour,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '$label ${_pct(ms, w)}%',
                    style: TextStyle(
                      fontSize: t.size.small,
                      fontWeight: t.weight.bold,
                      color: i.fg,
                      shadows: i.shadows,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    ],
  );
}

/// Arcs round a circle, each as long as its share, a gap between them.
class _Ring extends CustomPainter {
  final List<(int, Color)> parts;
  _Ring(this.parts);

  @override
  void paint(Canvas canvas, Size size) {
    final all = parts.fold<int>(0, (a, p) => a + p.$1);
    if (all == 0) return;
    const stroke = 18.0;
    const gap = 0.06;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    var at = -math.pi / 2;
    final shown = parts.where((p) => p.$1 > 0).length;
    for (final (ms, colour) in parts) {
      if (ms == 0) continue;
      final sweep = ms / all * 2 * math.pi;
      canvas.drawArc(
        rect,
        at + (shown > 1 ? gap / 2 : 0),
        math.max(0.01, sweep - (shown > 1 ? gap : 0)),
        false,
        Paint()
          ..color = colour
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.butt,
      );
      at += sweep;
    }
  }

  @override
  bool shouldRepaint(_Ring old) => old.parts != parts;
}

/// How much of it was yapping, said big: the point of all this.
Widget _yap(ThemeSpec t, _Ink i, ShareWorkout w) => SizedBox(
  width: 280,
  child: Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text.rich(
        t.figuresIn(
          '${_pct(w.yappingMs, w)}%',
          TextStyle(
            fontSize: t.size.giant,
            fontWeight: t.weight.heavy,
            height: 1,
            color: t.yapping,
            shadows: i.shadows,
          ),
        ),
      ),
      const SizedBox(height: 6),
      Text(
        copy.share.yapLine.replaceAll('{name}', w.name),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: t.size.subtitle,
          fontWeight: t.weight.bold,
          color: i.fg,
          shadows: i.shadows,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        copy.share.yapSub
            .replaceAll('{lifting}', _span(w.liftingMs))
            .replaceAll('{yapping}', _span(w.yappingMs)),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: t.size.small,
          color: i.quiet,
          shadows: i.shadows,
        ),
      ),
    ],
  ),
);

/// A round stamp, as a gym's on a card: the mark, the workout and its day
/// round the rim, its volume (or reps) in the middle.
Widget _stamp(ThemeSpec t, _Ink i, ShareWorkout w, bool weights) {
  final rim =
      'SCHLIFT · ${w.name.toUpperCase()} · ${dayDate(w.startedAt).toUpperCase()} · ';
  final style = t.mono(
    TextStyle(
      fontSize: t.size.caption,
      fontWeight: t.weight.bold,
      letterSpacing: 1.2,
      color: i.fg,
    ),
  );
  return SizedBox.square(
    dimension: 220,
    child: CustomPaint(
      painter: _Rim(rim, style, i.fg),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text.rich(
              t.figuresIn(
                weights ? _volumeFigure(w) : '${w.reps}',
                TextStyle(
                  fontSize: t.size.headline,
                  fontWeight: t.weight.heavy,
                  color: i.fg,
                  shadows: i.shadows,
                ),
              ),
            ),
            Text(
              (weights ? _unit(w.unit) : copy.share.repsUnit).toUpperCase(),
              style: style,
            ),
            const SizedBox(height: 4),
            Text(_time(w).toUpperCase(), style: style),
          ],
        ),
      ),
    ),
  );
}

/// Two rings and [text] set round between them, letter by letter.
class _Rim extends CustomPainter {
  final String text;
  final TextStyle style;
  final Color colour;
  _Rim(this.text, this.style, this.colour);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final line = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(c, r - 1, line);
    canvas.drawCircle(c, r - 30, line..strokeWidth = 1.2);
    // The letters spread evenly round the rim, however long the text.
    final letters = text.characters.toList();
    final step = 2 * math.pi / letters.length;
    for (var k = 0; k < letters.length; k++) {
      final p = TextPainter(
        text: TextSpan(text: letters[k], style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      final a = -math.pi / 2 + k * step;
      canvas
        ..save()
        ..translate(
          c.dx + (r - 15) * math.cos(a),
          c.dy + (r - 15) * math.sin(a),
        )
        ..rotate(a + math.pi / 2);
      p.paint(canvas, Offset(-p.width / 2, -p.height / 2));
      canvas.restore();
      p.dispose();
    }
  }

  @override
  bool shouldRepaint(_Rim old) => old.text != text || old.colour != colour;
}
