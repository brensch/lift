/// The stickers that draw the workout: every set a building, what the
/// whole of it weighed in cars, and its time from first set to last.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../theme/theme_spec.dart';
import '../widgets/heart_rate/models.dart';
import 'share_workout.dart';
import 'split_stickers.dart';
import 'sticker_ink.dart';
import 'sticker_words.dart';

const _width = 312.0;

/// The lifts in the order they were done (the summary has them heaviest
/// first).
List<ShareLift> _asDone(ShareWorkout w) => [
  for (final l in w.lifts)
    if (l.done.isNotEmpty) l,
]..sort((a, b) => a.fromMs.compareTo(b.fromMs));

/// The workout as a city at night: a block for each lift, a building for
/// each set, as tall as it was heavy, a lit window a rep, the moon behind.
Widget skylineSticker(ThemeSpec t, InkColors i, ShareWorkout w, bool weights) {
  final quiet = TextStyle(
    fontSize: t.size.body,
    color: i.quiet,
    shadows: i.shadows,
  );
  return SizedBox(
    width: _width,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 190,
          width: _width,
          child: CustomPaint(
            painter: _Skyline(_asDone(w), building: i.fg, moon: i.accent),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          shareTitle(w),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: t.size.titleLg,
            fontWeight: t.weight.bold,
            height: 1.15,
            color: i.fg,
            shadows: i.shadows,
          ),
        ),
        const SizedBox(height: 2),
        Text.rich(
          t.figuresIn(
            [
              '${w.sets} ${copy.share.setsUnit}',
              if (weights && w.volumeLb > 0)
                '${volumeFigure(w)} ${unitSuffix(w.unit)}',
              timeFigure(w),
            ].join(' · '),
            quiet,
          ),
        ),
      ],
    ),
  );
}

class _Skyline extends CustomPainter {
  final List<ShareLift> lifts;
  final Color building;
  final Color moon;

  _Skyline(this.lifts, {required this.building, required this.moon});

  @override
  void paint(Canvas canvas, Size size) {
    final sets = lifts.fold(0, (n, l) => n + l.done.length);
    if (sets == 0) return;
    final ground = size.height - 3;
    // Streets between the lifts, alleys between their sets.
    final street = lifts.length > 6 ? 6.0 : 10.0;
    const alley = 2.0;
    final each = math.min(
      46.0,
      (size.width -
              street * (lifts.length - 1) -
              alley * (sets - lifts.length)) /
          sets,
    );
    final heaviest = lifts
        .expand((l) => l.done)
        .fold<double>(0, (m, s) => math.max(m, s.weightLb));
    double tall(ShareSet s) => heaviest == 0
        ? ground * 0.4
        : ground * (0.16 + 0.68 * s.weightLb / heaviest);

    // Low and to the right, part behind the buildings.
    canvas.drawCircle(
      Offset(size.width * 0.73, size.height * 0.36),
      size.height * 0.27,
      Paint()..color = moon,
    );

    // On a layer of their own: a window is a hole, through to the photo.
    canvas.saveLayer(Offset.zero & size, Paint());
    final wall = Paint()..color = building;
    final hole = Paint()..blendMode = BlendMode.clear;
    var x = 0.0;
    for (final (n, lift) in lifts.indexed) {
      for (final (k, set) in lift.done.indexed) {
        final h = tall(set);
        final top = ground - h;
        canvas.drawRect(Rect.fromLTWH(x, top, each, h + 1), wall);
        if (k == lift.done.length ~/ 2) {
          _roof(canvas, n, Rect.fromLTWH(x, top, each, h), wall);
        }
        _windows(canvas, Rect.fromLTWH(x, top, each, h), set.reps, hole);
        x += each + alley;
      }
      x += street - alley;
    }
    canvas
      ..drawRect(Rect.fromLTWH(0, ground, size.width, 3), wall)
      ..restore();
  }

  /// What stands on a block's middle building: each lift's its own.
  void _roof(Canvas canvas, int lift, Rect b, Paint wall) {
    final mid = b.center.dx;
    final w = b.width;
    switch (lift % 4) {
      case 0: // A mast on a step.
        canvas
          ..drawRect(Rect.fromLTWH(mid - w * .28, b.top - 6, w * .56, 7), wall)
          ..drawRect(Rect.fromLTWH(mid - 0.9, b.top - 24, 1.8, 20), wall);
      case 1: // A water tank.
        final r = math.min(w * .3, 7.0);
        canvas
          ..drawRect(Rect.fromLTWH(mid - r, b.top - 14, r * 2, 9), wall)
          ..drawPath(
            Path()
              ..moveTo(mid - r - 1, b.top - 14)
              ..lineTo(mid, b.top - 19)
              ..lineTo(mid + r + 1, b.top - 14)
              ..close(),
            wall,
          )
          ..drawRect(Rect.fromLTWH(mid - r + 1, b.top - 6, 1.5, 7), wall)
          ..drawRect(Rect.fromLTWH(mid + r - 2.5, b.top - 6, 1.5, 7), wall);
      case 2: // A spire.
        canvas.drawPath(
          Path()
            ..moveTo(b.left, b.top + 0.5)
            ..lineTo(mid, b.top - 16)
            ..lineTo(b.right, b.top + 0.5)
            ..close(),
          wall,
        );
      case _: // Two steps.
        canvas
          ..drawRect(Rect.fromLTWH(mid - w * .36, b.top - 5, w * .72, 6), wall)
          ..drawRect(Rect.fromLTWH(mid - w * .2, b.top - 10, w * .4, 6), wall);
    }
  }

  /// A window for each rep, down from the top: as many as there's wall for.
  void _windows(Canvas canvas, Rect b, int reps, Paint hole) {
    final across = b.width >= 30
        ? 3
        : b.width >= 13
        ? 2
        : 1;
    final w = math.min(5.0, b.width / (across * 2 + 1));
    final gap = (b.width - w * across) / (across + 1);
    final rows = math.min((reps / across).ceil(), ((b.height - 8) / 9).floor());
    for (var n = 0; n < math.min(reps, rows * across); n++) {
      canvas.drawRect(
        Rect.fromLTWH(
          b.left + gap + (n % across) * (w + gap),
          b.top + 7 + (n ~/ across) * 9,
          w,
          5,
        ),
        hole,
      );
    }
  }

  @override
  bool shouldRepaint(_Skyline old) =>
      old.lifts != lifts || old.building != building || old.moon != moon;
}

/// What a small car weighs, and a grand piano, lb: near enough.
const _carLb = 3000;
const _pianoLb = 1000;

/// Whether there's a piano's worth in it.
bool weighsSomething(ShareWorkout w) => w.volumeLb >= _pianoLb;

/// The whole workout as cars piled on the bar (pianos, for less than one
/// car's worth): as many whole ones as it comes to.
Widget carsSticker(ThemeSpec t, InkColors i, ShareWorkout w, bool weights) {
  final c = copy.share;
  final car = w.volumeLb >= _carLb;
  final n = w.volumeLb ~/ (car ? _carLb : _pianoLb);
  final what = car
      ? (n == 1 ? c.carsOne : c.carsMany)
      : (n == 1 ? c.pianosOne : c.pianosMany);
  TextStyle text(double size, Color color, [FontWeight? weight]) => TextStyle(
    fontSize: size,
    height: 1.1,
    fontWeight: weight,
    color: color,
    shadows: i.shadows,
  );
  return SizedBox(
    width: _width,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(
          size: Size(_width, _Pile.heightFor(n)),
          painter: _Pile(n, car: car, ink: i.fg, accent: i.accent),
        ),
        const SizedBox(height: 18),
        Text(c.carsLead, style: text(t.size.subtitle, i.fg)),
        const SizedBox(height: 2),
        Text(
          what.replaceAll('{n}', grouped(n)),
          textAlign: TextAlign.center,
          style: text(t.size.display, i.fg, t.weight.bold),
        ),
        if (weights) ...[
          const SizedBox(height: 6),
          Text.rich(
            t.figuresIn(
              c.carsTotal.replaceAll(
                '{weight}',
                '${volumeFigure(w)} ${unitSuffix(w.unit)}',
              ),
              text(t.size.body, i.quiet),
            ),
          ),
        ],
      ],
    ),
  );
}

/// Cars (or pianos) in a pile on a loaded bar, the widest row at the
/// bottom; the top one in the accent.
class _Pile extends CustomPainter {
  final int n;
  final bool car;
  final Color ink;
  final Color accent;

  _Pile(this.n, {required this.car, required this.ink, required this.accent});

  /// As many as are drawn: past it the number says the rest.
  static const _most = 15;
  static const _bar = 46.0;

  /// The rows, bottom first, each one fewer than the one it stands on
  /// where there are enough.
  static List<int> _rows(int n) {
    var left = math.min(n, _most);
    var wide = 1;
    while (wide * (wide + 1) / 2 < left) {
      wide++;
    }
    return [
      for (; left > 0; left -= math.min(wide + 1, left), wide = wide)
        math.min(wide--, left),
    ];
  }

  static double _each(int n) => math.min(150, 216 / _rows(n).first);
  static double heightFor(int n) =>
      _rows(n).length * _each(n) * 0.44 + _bar + 6;

  @override
  void paint(Canvas canvas, Size size) {
    final wall = Paint()..color = ink;
    final y = size.height - _bar;
    final each = _each(n);
    final tall = each * 0.44;
    // The bar, bending under it, and its plates.
    final sag = math.min(8.0, 2.0 + n);
    canvas.drawPath(
      Path()
        ..moveTo(2, y + 4)
        ..quadraticBezierTo(
          size.width / 2,
          y + 4 + sag * -1,
          size.width - 2,
          y + 4,
        ),
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    for (final (dx, h, w) in [(14.0, 74.0, 10.0), (27.0, 92.0, 12.0)]) {
      for (final left in [dx, size.width - dx - w]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left, y + 4 - h / 2, w, h),
            const Radius.circular(3),
          ),
          wall,
        );
      }
    }
    final rows = _rows(n);
    for (final (r, count) in rows.indexed) {
      final left = (size.width - count * each) / 2;
      for (var k = 0; k < count; k++) {
        final top = r == rows.length - 1 && k == count ~/ 2;
        canvas
          ..save()
          ..translate(left + k * each, y - sag / 2 + 2 - (r + 1) * tall)
          ..scale(each / 100);
        (car ? _car : _piano)(canvas, top ? accent : ink);
        canvas.restore();
      }
    }
  }

  /// A small hatchback, 100 wide and 44 tall, its glass and wheel arches
  /// cut out.
  static void _car(Canvas canvas, Color color) {
    final paint = Paint()..color = color;
    final hole = Paint()..blendMode = BlendMode.clear;
    canvas.saveLayer(const Rect.fromLTWH(-2, -2, 104, 50), Paint());
    canvas
      ..drawPath(
        Path()
          ..moveTo(5, 36)
          ..cubicTo(2, 30, 3, 23, 8, 18)
          ..cubicTo(12, 8, 18, 2, 31, 2)
          ..lineTo(48, 2)
          ..cubicTo(59, 2, 66, 8, 74, 16)
          ..cubicTo(86, 18, 95, 20, 97, 27)
          ..cubicTo(98.5, 31, 98, 34, 96, 36)
          ..close(),
        paint,
      )
      // The glass: back and front.
      ..drawPath(
        Path()
          ..moveTo(15, 17)
          ..cubicTo(18, 9.5, 23, 6.5, 31, 6.5)
          ..lineTo(39, 6.5)
          ..lineTo(39, 17)
          ..close(),
        hole,
      )
      ..drawPath(
        Path()
          ..moveTo(43, 6.5)
          ..lineTo(48, 6.5)
          ..cubicTo(56, 6.5, 61, 10.5, 67, 17)
          ..lineTo(43, 17)
          ..close(),
        hole,
      )
      // The headlight, the door's handle.
      ..drawOval(const Rect.fromLTWH(88, 22, 6, 5), hole)
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(45, 21.5, 7, 1.8),
          const Radius.circular(1),
        ),
        hole,
      );
    for (final x in [23.0, 78.0]) {
      canvas
        ..drawCircle(Offset(x, 35), 10.5, hole)
        ..drawCircle(Offset(x, 35), 8.5, paint)
        ..drawCircle(Offset(x, 35), 3.6, hole);
    }
    canvas.restore();
  }

  /// A grand piano with its lid up, as wide and tall.
  static void _piano(Canvas canvas, Color color) {
    final paint = Paint()..color = color;
    canvas
      ..drawPath(
        Path()
          ..moveTo(24, 20)
          ..lineTo(84, 0)
          ..lineTo(86, 2.5)
          ..lineTo(32, 22)
          ..close(),
        paint,
      )
      ..drawRect(const Rect.fromLTWH(69, 6, 1.8, 16), paint)
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(16, 21, 74, 9),
          const Radius.circular(2),
        ),
        paint,
      )
      ..drawRect(const Rect.fromLTWH(8, 25, 12, 5), paint)
      ..drawRect(const Rect.fromLTWH(21, 12, 2, 10), paint);
    for (final x in [20.0, 52.0, 82.0]) {
      canvas
        ..drawPath(
          Path()
            ..moveTo(x - 2.5, 30)
            ..lineTo(x + 2.5, 30)
            ..lineTo(x + 1.2, 41)
            ..lineTo(x - 1.2, 41)
            ..close(),
          paint,
        )
        ..drawCircle(Offset(x, 42), 1.9, paint);
    }
  }

  @override
  bool shouldRepaint(_Pile old) =>
      old.n != n || old.car != car || old.ink != ink || old.accent != accent;
}

/// The workout from its first set to its last, every stretch of it where
/// it fell, its lifts marked off under it, and what it all came to.
Widget stripSticker(ThemeSpec t, InkColors i, ShareWorkout w) {
  final from = w.phases.first.x1;
  final to = w.phases.fold(from, (m, p) => math.max(m, p.x2));
  final small = TextStyle(
    fontSize: t.size.caption,
    height: 1.2,
    color: i.quiet,
    shadows: i.shadows,
  );
  final startSec = w.startedAt.millisecondsSinceEpoch / 1000;
  double at(double sec) => (sec - from) / (to - from) * _width;
  // A lift among others' sets (a superset) has no stretch of its own.
  final lifts = [
    for (final l in _asDone(w))
      if (l.group.isEmpty && l.fromMs > 0)
        (
          exerciseLabel(l),
          math.max(0.0, at(l.fromMs / 1000 - startSec)),
          math.min(_width, at(l.toMs / 1000 - startSec)),
        ),
  ];
  return SizedBox(
    width: _width,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                shareTitle(w),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: t.size.titleLg,
                  height: 1.15,
                  fontWeight: t.weight.bold,
                  color: i.fg,
                  shadows: i.shadows,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text.rich(
              t.figuresIn(
                timeFigure(w),
                TextStyle(
                  fontSize: t.size.title,
                  color: i.fg,
                  shadows: i.shadows,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: t.brXs,
          child: CustomPaint(
            size: const Size(_width, 72),
            painter: _Strip([
              for (final p in w.phases)
                (
                  at(p.x1),
                  at(p.x2),
                  switch (p.phase) {
                    WorkoutPhase.lifting => t.lifting,
                    WorkoutPhase.resting => t.resting,
                    WorkoutPhase.yapping => t.yapping,
                  },
                ),
            ], ground: i.fg.withValues(alpha: 0.25)),
          ),
        ),
        if (lifts.isNotEmpty)
          SizedBox(
            height: 24,
            child: Stack(
              children: [
                for (final (name, x1, x2) in lifts)
                  if (x2 - x1 > 12)
                    Positioned(
                      left: x1,
                      width: x2 - x1 - 3,
                      top: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(height: 1.5, color: i.fg),
                          const SizedBox(height: 2),
                          if (x2 - x1 > 34)
                            Text(
                              name,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: small,
                            ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (label, ms, colour) in splitParts(t, w))
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: colour,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: t.size.small,
                            color: i.fg,
                            shadows: i.shadows,
                          ),
                        ),
                      ],
                    ),
                    Text.rich(
                      t.figuresIn(
                        spanText(ms),
                        TextStyle(
                          fontSize: t.size.titleLg,
                          height: 1.25,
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
      ],
    ),
  );
}

class _Strip extends CustomPainter {
  final List<(double, double, Color)> parts;

  /// Under any stretch nobody timed.
  final Color ground;
  _Strip(this.parts, {required this.ground});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = ground);
    for (final (x1, x2, colour) in parts) {
      canvas.drawRect(
        // Over the edge of the next by a hair: no seams between them.
        Rect.fromLTRB(x1, 0, x2 + 0.3, size.height),
        Paint()..color = colour,
      );
    }
  }

  @override
  bool shouldRepaint(_Strip old) => old.parts != parts || old.ground != ground;
}
