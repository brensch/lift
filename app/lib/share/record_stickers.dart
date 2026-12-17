/// The stickers of what the workout beat: its records, the one best of
/// them and its badge.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart';
import '../gen/workout/v1/workout.pb.dart' show RecordKind;
import '../logic/weight_units.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import 'share_workout.dart';
import 'sticker_ink.dart';
import 'sticker_words.dart';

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
String recordFigure(
  WorkoutRecord r,
  double v,
  WeightUnit unit,
) => switch (r.kind) {
  RecordKind.RECORD_KIND_REPS => '${v.round()} ${copy.share.repsUnit}',
  RecordKind.RECORD_KIND_ESTIMATED_MAX || RecordKind.RECORD_KIND_HEAVIEST =>
    '${weightFigure(v, unit)} ${unitSuffix(unit)}',
  // The volumes.
  _ =>
    '${grouped(displayWeightFromPounds(v, unit).round())} ${unitSuffix(unit)}',
};

/// The records sticker.
Widget recordsSticker(ThemeSpec t, InkColors i, ShareWorkout w, bool weights) {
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

/// The record sticker: the one best.
Widget recordSticker(ThemeSpec t, InkColors i, ShareWorkout w, bool weights) {
  final h = w.highlight!;
  final kicker = h.record ? copy.share.record : copy.share.topSet;
  final text = weights
      ? '$kicker · ${h.lift.name} ${weightFigure(h.lift.topWeightLb, w.unit)} × ${h.lift.topReps}'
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

/// The biggest record, as a medal: a trophy in rays, the record under it.
Widget badgeSticker(ThemeSpec t, InkColors i, ShareWorkout w, bool weights) {
  final r = w.records.firstWhere(
    (r) => weights || r.kind == RecordKind.RECORD_KIND_REPS,
    orElse: () => w.records.first,
  );
  final lift = r.lift;
  final what = switch (r.kind) {
    RecordKind.RECORD_KIND_REPS => '${r.value.round()} ${copy.share.repsUnit}',
    RecordKind.RECORD_KIND_HEAVIEST || RecordKind.RECORD_KIND_ESTIMATED_MAX =>
      '${weightFigure(r.value, w.unit)} ${unitSuffix(w.unit)}',
    // The volumes.
    _ =>
      '${grouped(displayWeightFromPounds(r.value, w.unit).round())} ${unitSuffix(w.unit)}',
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
