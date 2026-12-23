/// An achievement as a round plate: each its own picture, faint until it is
/// earned; a secret one a dashed outline.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/theme_spec.dart';
import 'achievement_pictures.dart';
import 'drawing.dart';

class AchievementPlate extends StatelessWidget {
  /// The achievement's key, as the core has it.
  final String achievement;
  final bool earned;
  final double size;

  /// The outline and number of one not earned; muted when null.
  final Color? outline;

  const AchievementPlate(
    this.achievement, {
    super.key,
    required this.earned,
    required this.size,
    this.outline,
  });

  /// The achievements with a design of their own.
  static Iterable<String> get keys =>
      achievementPictures.keys.followedBy(_faces.keys);

  /// What draws [achievement]'s plate; only the picture on it when
  /// [printed], for a plate that has a shape of its own.
  static CustomPainter painterOf(
    ThemeSpec t,
    String achievement, {
    required bool earned,
    Color? outline,
    bool printed = false,
  }) => achievementPictures.containsKey(achievement)
      ? _PicturePainter(
          picture: achievementPictures[achievement]!,
          earned: earned,
          printed: printed,
          outline: outline ?? t.muted,
          words: t.mono(const TextStyle(fontWeight: FontWeight.w500)),
        )
      : _PlatePainter(
          face: _faces[achievement] ?? _secret,
          earned: earned,
          outline: outline ?? t.muted,
          label: t.mono(const TextStyle(fontWeight: FontWeight.w500)),
        );

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: painterOf(t, achievement, earned: earned, outline: outline),
      ),
    );
  }
}

/// A plate's design: what is stamped on its hub, the hub's colours, and
/// everything under it. All of it is drawn a hundred across.
class _Face {
  final String label;
  final Color hub;
  final Color ink;
  final void Function(Canvas) draw;
  const _Face(this.label, this.hub, this.ink, this.draw);
}

const _centre = Offset(50, 50);
const _white = Color(0xFFFFFFFF);
const _black = Color(0xFF111111);
const _red = Color(0xFFC8281E);
const _yellow = Color(0xFFF2B632);
const _blue = Color(0xFF3C5FB0);
const _navy = Color(0xFF24407F);
const _green = Color(0xFF3D8B4A);

Paint _fill(Color c) => Paint()..color = c;

Paint _line(Color c, double width) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

void _disc(Canvas c, double r, Color color) =>
    c.drawCircle(_centre, r, _fill(color));

void _ring(Canvas c, double r, Color color, double width) =>
    c.drawCircle(_centre, r, _line(color, width));

Offset _polar(double degrees, double r) =>
    _centre + Offset.fromDirection(degrees * math.pi / 180, r);

/// A slice of a disc of radius [r], from [from] degrees (0 is right, 90
/// down) through [sweep].
void _slice(Canvas c, double from, double sweep, Color color, {double r = 47}) {
  c.drawArc(
    Rect.fromCircle(center: _centre, radius: r),
    from * math.pi / 180,
    sweep * math.pi / 180,
    true,
    _fill(color),
  );
}

/// [draw] at [n] places evenly round the plate, each turned so that up is
/// outwards and the origin is [r] from the middle.
void _around(
  Canvas c,
  int n,
  double r,
  void Function(Canvas) draw, {
  double offset = 0,
}) {
  for (var i = 0; i < n; i++) {
    c.save();
    c.translate(50, 50);
    c.rotate((offset + 360 * i / n) * math.pi / 180);
    c.translate(0, -r);
    draw(c);
    c.restore();
  }
}

/// A dashed ring: [n] dashes, each [share] of its place.
void _dashes(
  Canvas c,
  double r,
  Color color,
  double width, {
  required int n,
  double share = 0.5,
}) {
  final step = 2 * math.pi / n;
  final paint = _line(color, width)..strokeCap = StrokeCap.butt;
  for (var i = 0; i < n; i++) {
    c.drawArc(
      Rect.fromCircle(center: _centre, radius: r),
      i * step,
      step * share,
      false,
      paint,
    );
  }
}

Path _polygon(int sides, double r, {double offset = 0}) => Path()
  ..addPolygon([
    for (var i = 0; i < sides; i++) _polar(offset + 360 * i / sides, r),
  ], true);

/// A star of [points], out to [r] and in to [inner].
Path _star(Offset at, int points, double r, double inner) =>
    Path()..addPolygon([
      for (var i = 0; i < points * 2; i++)
        at +
            Offset.fromDirection(
              -math.pi / 2 + math.pi * i / points,
              i.isEven ? r : inner,
            ),
    ], true);

void _hole(Canvas c, Color color, {double width = 22, double height = 9}) =>
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: width, height: height),
        Radius.circular(height / 2),
      ),
      _fill(color),
    );

const _secret = _Face('?', _black, _white, _drawBlank);
void _drawBlank(Canvas c) => _disc(c, 47, _black);

final Map<String, _Face> _faces = {
  // Cast iron, five spokes: the first plate anyone picks up.
  'workouts_10': _Face('10', const Color(0xFF2F4A46), _white, (c) {
    _disc(c, 47, const Color(0xFF4F7A73));
    _around(c, 5, 35, (c) {
      c.drawPath(
        Path()
          ..moveTo(-13, -4)
          ..quadraticBezierTo(0, -9, 13, -4)
          ..lineTo(7, 7)
          ..lineTo(-7, 7)
          ..close(),
        _fill(const Color(0xFF24403B)),
      );
    });
    _ring(c, 45, const Color(0xFF8DB8B0), 2.5);
  }),
  // A grip plate with three long handles.
  'workouts_50': _Face('50', const Color(0xFF1B4F8F), _white, (c) {
    _disc(c, 47, const Color(0xFF2E9FC0));
    final grip = _line(const Color(0xFF123B5C), 8);
    for (final from in const [-120.0, 0.0, 120.0]) {
      c.drawArc(
        Rect.fromCircle(center: _centre, radius: 37),
        from * math.pi / 180,
        math.pi / 2.6,
        false,
        grip,
      );
    }
    _ring(c, 45.5, const Color(0xFFBCE7F2), 2.5);
  }),
  // A competition bumper.
  'workouts_100': _Face('100', const Color(0xFF8E1710), _white, (c) {
    _disc(c, 47, _red);
    _ring(c, 40, _white, 3);
    _ring(c, 34, const Color(0xFF8E1710), 3);
  }),
  // Furniture: turned from wood.
  'workouts_250': _Face('250', const Color(0xFF4A2A12), _white, (c) {
    c.drawPath(_polygon(8, 49, offset: 22.5), _fill(const Color(0xFF8A5426)));
    c.save();
    c.clipPath(_polygon(8, 49, offset: 22.5));
    for (final (i, r) in const [58.0, 50.0, 43.0, 35.0, 28.0].indexed) {
      c.drawOval(
        Rect.fromCenter(
          center: Offset(46 + i * 1.5, 52),
          width: r * 2,
          height: r * 1.6,
        ),
        _line(const Color(0xFF6B3D18), 2.2),
      );
    }
    c.restore();
    c.drawPath(
      _polygon(8, 46, offset: 22.5),
      _line(const Color(0xFFC98F55), 2.5),
    );
  }),
  // A grip plate with four holes.
  'streak_4': _Face('4', _yellow, _black, (c) {
    _disc(c, 47, _yellow);
    _ring(c, 45, const Color(0xFFB98309), 3);
    _around(c, 4, 37, (c) => _hole(c, const Color(0xFF6B4A00)), offset: 45);
  }),
  // A quarter of a year filled in, then a half, then all of it.
  'streak_13': _Face('13', _navy, _white, (c) {
    _disc(c, 47, _blue);
    _slice(c, -90, 90, const Color(0xFFFFD15C));
    _ring(c, 45.5, _navy, 3);
  }),
  'streak_26': _Face('26', _navy, _white, (c) {
    _disc(c, 47, _blue);
    _slice(c, -90, 180, const Color(0xFFFFD15C));
    _dashes(c, 39, _navy, 3, n: 26, share: 0.35);
    _ring(c, 45.5, _navy, 3);
  }),
  'streak_52': _Face('52', _navy, const Color(0xFFFFD15C), (c) {
    _disc(c, 47, const Color(0xFFFFD15C));
    _around(
      c,
      12,
      37,
      (c) => c.drawPath(_star(Offset.zero, 5, 6, 2.6), _fill(_navy)),
    );
    _ring(c, 45.5, _navy, 3);
  }),
  // Every muscle its own slice.
  'muscles_4': _Face('4', _white, _black, (c) {
    const colours = [
      Color(0xFFE85D75),
      Color(0xFFF08A4B),
      Color(0xFFF2B632),
      Color(0xFF59B36B),
      Color(0xFF24AAA1),
      Color(0xFF4A90E2),
      Color(0xFF7A6FF0),
      Color(0xFFC855BC),
    ];
    for (final (i, colour) in colours.indexed) {
      _slice(c, -90 + 45.0 * i, 45.5, colour);
    }
    _ring(c, 45.5, _white, 3);
  }),
  // Twelve sided iron.
  'legs_8': _Face('0', const Color(0xFF22592C), _white, (c) {
    c.drawPath(_polygon(12, 48, offset: 15), _fill(_green));
    c.drawPath(
      _polygon(12, 40, offset: 15),
      _line(const Color(0xFFA9DDB2), 2.5),
    );
  }),
  // Chrome.
  'sets_1000': _Face('1k', const Color(0xFF5B646C), _white, (c) {
    c.drawCircle(
      _centre,
      47,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF4F7F9),
            Color(0xFF9AA5AE),
            Color(0xFFE6EBEF),
            Color(0xFF7F8A93),
          ],
          stops: [0, 0.4, 0.6, 1],
        ).createShader(const Rect.fromLTWH(3, 3, 94, 94)),
    );
    _ring(c, 45.5, const Color(0xFF5B646C), 2);
    _ring(c, 37, const Color(0xFF6E7881), 2);
  }),
  // Gold, cut like a coin.
  'sets_5000': _Face('5k', const Color(0xFF7A4F00), const Color(0xFFFFE9A8), (
    c,
  ) {
    c.drawPath(_star(_centre, 24, 49, 44), _fill(const Color(0xFFD99A12)));
    c.drawCircle(
      _centre,
      41,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFE9A8), Color(0xFFE0A21C), Color(0xFFFFD873)],
        ).createShader(const Rect.fromLTWH(9, 9, 82, 82)),
    );
    _dashes(c, 35, const Color(0xFF9A6500), 3, n: 20, share: 0.3);
  }),
  // Up, up, up.
  'lift_25': _Face('25', const Color(0xFF9A2F00), _white, (c) {
    _disc(c, 47, const Color(0xFFFF6A1F));
    _around(c, 8, 37, (c) {
      c.drawPath(
        Path()
          ..moveTo(-7, 4)
          ..lineTo(0, -4)
          ..lineTo(7, 4),
        _line(_white, 3.5),
      );
    });
    _ring(c, 45.5, const Color(0xFF9A2F00), 3);
  }),
  // Knurled.
  'lift_50': _Face('50', const Color(0xFF3A1782), _white, (c) {
    _disc(c, 47, const Color(0xFF5B2DB8));
    _dashes(c, 46, const Color(0xFFC9B2F5), 5, n: 20);
  }),
  // One plate become two.
  'lift_100': _Face('×2', _black, const Color(0xFFFF6A1F), (c) {
    for (final x in const [36.0, 64.0]) {
      c.drawCircle(Offset(x, 50), 35, _fill(_black));
      c.drawCircle(Offset(x, 50), 32, _line(const Color(0xFFFF6A1F), 3));
    }
  }),
  // Three stars on navy.
  'records_3': _Face('3', _red, _white, (c) {
    _disc(c, 47, const Color(0xFF17254F));
    _around(
      c,
      3,
      37,
      (c) => c.drawPath(_star(Offset.zero, 5, 10, 4.2), _fill(_white)),
    );
    _around(c, 3, 37, (c) => _hole(c, _red, width: 24, height: 5), offset: 60);
    _ring(c, 45.5, _red, 3);
  }),
  // Sunrise.
  'dawn': _Face('AM', const Color(0xFF1D3F7A), _white, (c) {
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: _centre, radius: 47)));
    c.drawPaint(_fill(const Color(0xFFFF8A2B)));
    const horizon = Offset(50, 58);
    for (var a = -170.0; a < 0; a += 26) {
      Offset ray(double degrees) =>
          horizon + Offset.fromDirection(degrees * math.pi / 180, 90);
      c.drawPath(
        Path()..addPolygon([horizon, ray(a - 6), ray(a + 6)], true),
        _fill(const Color(0xFFFFD15C)),
      );
    }
    c.drawRect(
      const Rect.fromLTWH(0, 58, 100, 42),
      _fill(const Color(0xFF1D3F7A)),
    );
    c.restore();
    _ring(c, 45.5, const Color(0xFF1D3F7A), 3);
  }),
  // A moon and stars.
  'night': _Face('PM', const Color(0xFF0E0B2B), const Color(0xFFFFF1BF), (c) {
    _disc(c, 47, const Color(0xFF2B2366));
    c.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()
          ..addOval(Rect.fromCircle(center: const Offset(27, 24), radius: 12)),
        Path()
          ..addOval(Rect.fromCircle(center: const Offset(33, 20), radius: 11)),
      ),
      _fill(const Color(0xFFFFF1BF)),
    );
    for (final (at, r) in const [
      (Offset(66, 13), 4.0),
      (Offset(85, 36), 5.0),
      (Offset(82, 67), 3.5),
      (Offset(54, 88), 5.0),
      (Offset(22, 74), 4.0),
      (Offset(11, 50), 3.0),
    ]) {
      c.drawPath(_star(at, 4, r, r * 0.35), _fill(const Color(0xFFFFF1BF)));
    }
    _ring(c, 45.5, const Color(0xFF6D62C4), 2.5);
  }),
  // Scalloped: it never stops.
  'yapper': _Face('2×', const Color(0xFF9C2A5E), _white, (c) {
    const pink = Color(0xFFD94F8C);
    _around(c, 12, 38, (c) => c.drawCircle(Offset.zero, 10.5, _fill(pink)));
    _disc(c, 40, pink);
    _around(c, 30, 34, (c) => c.drawCircle(Offset.zero, 1.5, _fill(_white)));
  }),
  // Two halves.
  'bro_25': _Face('25', _black, _white, (c) {
    _slice(c, 90, 180, const Color(0xFF4A90E2));
    _slice(c, -90, 180, const Color(0xFF00796B));
    _ring(c, 38, _white, 3);
  }),
  // One of each colour on the rack.
  'rack_4': _Face('4', _black, _white, (c) {
    for (final (i, colour) in const [_red, _blue, _yellow, _green].indexed) {
      c.save();
      final out = _polar(-45 + 90.0 * i, 3);
      c.translate(out.dx - 50, out.dy - 50);
      _slice(c, -90 + 90.0 * i, 90, colour, r: 45);
      c.restore();
    }
    _ring(c, 34, const Color(0x59000000), 3);
  }),
  // Rusty and chipped, and back anyway.
  'comeback': _Face('21', const Color(0xFF6E3110), _white, (c) {
    c.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: _centre, radius: 47)),
        Path()..addPolygon(const [
          Offset(16, 6),
          Offset(27, 21),
          Offset(33, 0),
        ], true),
      ),
      _fill(const Color(0xFFA4511F)),
    );
    _ring(c, 38, const Color(0xFF6E3110), 3);
    c.drawPath(
      Path()
        ..moveTo(84, 70)
        ..relativeLineTo(-8, -5)
        ..relativeLineTo(1, -7)
        ..relativeLineTo(-7, -3),
      _line(const Color(0xFF6E3110), 3),
    );
    for (final (at, r) in const [
      (Offset(24, 66), 3.5),
      (Offset(64, 17), 2.8),
      (Offset(34, 80), 2.5),
    ]) {
      c.drawCircle(at, r, _fill(const Color(0xFFD98A4E)));
    }
  }),
  // A snowflake.
  'christmas': _Face('25', _red, _white, (c) {
    _disc(c, 47, const Color(0xFF123F3A));
    _around(c, 6, 38, (c) {
      c.drawPath(
        Path()
          ..moveTo(0, 10)
          ..lineTo(0, -5)
          ..moveTo(-6, -4)
          ..lineTo(0, 2)
          ..lineTo(6, -4),
        _line(_white, 3),
      );
    });
    _ring(c, 45.5, _red, 3);
  }),
  // A second helping, behind the first.
  'two_a_day': _Face('2', const Color(0xFF0E5E57), _white, (c) {
    c.drawCircle(const Offset(58, 42), 39, _fill(const Color(0xFF0E5E57)));
    c.drawCircle(const Offset(58, 42), 36, _line(const Color(0xFF7FD9CF), 2));
    c.drawCircle(const Offset(46, 54), 41, _fill(const Color(0xFF2FB08C)));
    c.drawCircle(const Offset(46, 54), 38, _line(const Color(0xFFC9F2E4), 2.5));
  }),
  // A house.
  'moved_in': _Face('3h', const Color(0xFF5A1F14), _white, (c) {
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(13, 34, 74, 61),
        const Radius.circular(4),
      ),
      _fill(const Color(0xFFC75B3B)),
    );
    final mortar = _line(const Color(0xFFE9A48E), 1.8);
    for (final (i, y) in const [48.0, 60.0, 72.0, 84.0].indexed) {
      c.drawLine(Offset(14, y), Offset(86, y), mortar);
      for (var x = i.isEven ? 25.0 : 34.0; x < 86; x += 18) {
        c.drawLine(Offset(x, y), Offset(x, math.min(y + 12, 94)), mortar);
      }
    }
    c.drawPath(
      Path()..addPolygon(const [
        Offset(3, 40),
        Offset(50, 3),
        Offset(97, 40),
      ], true),
      _line(const Color(0xFF5A1F14), 5)..style = PaintingStyle.fill,
    );
  }),
  // Two of them, curled up.
  'workouts_69': _Face('69', const Color(0xFF6B1F6E), _white, (c) {
    const a = Color(0xFFFF8FC0);
    const b = Color(0xFF9B5DE5);
    _slice(c, 90, 180, a);
    _slice(c, -90, 180, b);
    c.drawCircle(const Offset(50, 26.5), 23.5, _fill(a));
    c.drawCircle(const Offset(50, 73.5), 23.5, _fill(b));
    c.drawCircle(const Offset(50, 14), 4, _fill(b));
    c.drawCircle(const Offset(50, 86), 4, _fill(a));
  }),
};

/// A picture on a plate, with its steps and the hole through it as the
/// large one has them (`shaders/plate.frag`), seen square on; not earned, a
/// faint grey one, dashed round.
class _PicturePainter extends CustomPainter {
  final String picture;
  final bool earned;
  final bool printed;
  final Color outline;
  final TextStyle words;
  _PicturePainter({
    required this.picture,
    required this.earned,
    required this.printed,
    required this.outline,
    required this.words,
  });

  static const double _rim = 47;
  static const double _bore = 5.6;
  static const double _sleeve = 7.3;

  /// The lamp is above and to the left: what faces it is light, and what
  /// faces away dark.
  static const _light = Color(0x61FFFFFF);
  static const _dark = Color(0x52000000);

  /// Its rolled edge, the ring let into its face, and the steel round its
  /// hole.
  static void _shape(Canvas canvas) {
    void step(double r, double width, Color towards, Color away) =>
        canvas.drawCircle(
          _centre,
          r,
          _line(_white, width)
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                towards,
                towards.withValues(alpha: 0),
                away.withValues(alpha: 0),
                away,
              ],
              stops: const [0.15, 0.5, 0.5, 0.85],
            ).createShader(Rect.fromCircle(center: _centre, radius: r)),
        );
    step(_rim - 0.9, 1.8, _light, _dark);
    step(38.4, 1.3, _dark, _light);
    step(21.6, 1.3, _light, _dark);
    const steel = Color(0xFFC9CED3);
    _ring(canvas, (_bore + _sleeve) / 2, steel, _sleeve - _bore);
    step(_sleeve, 0.9, _light, _dark);
    step(_bore + 0.3, 0.8, _dark, _light);
  }

  /// Greys, by how bright each colour looks, and faint.
  static const _faint = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 0.4, 0,
  ]);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 100);
    final round = Rect.fromCircle(center: _centre, radius: _rim);
    final plate = Path()..addOval(round);
    if (!printed) {
      plate
        ..fillType = PathFillType.evenOdd
        ..addOval(Rect.fromCircle(center: _centre, radius: _bore));
      if (earned) {
        canvas.drawPath(
          plate.shift(const Offset(0, 3)),
          _fill(const Color(0x47000000)),
        );
      }
    }
    canvas.save();
    canvas.clipPath(plate);
    if (!earned) canvas.saveLayer(round, Paint()..colorFilter = _faint);
    Drawing(picture).paint(canvas, words);
    if (!printed) _shape(canvas);
    if (!earned) canvas.restore();
    canvas.restore();
    if (!earned) _dashes(canvas, 47.5, outline, 2.5, n: 26, share: 0.55);
  }

  @override
  bool shouldRepaint(_PicturePainter old) =>
      old.picture != picture ||
      old.earned != earned ||
      old.printed != printed ||
      old.outline != outline;
}

class _PlatePainter extends CustomPainter {
  final _Face face;
  final bool earned;
  final Color outline;
  final TextStyle label;
  _PlatePainter({
    required this.face,
    required this.earned,
    required this.outline,
    required this.label,
  });

  /// How far the hub the label is on reaches.
  static const double _hub = 27;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 100);
    if (earned) {
      // Its own shape again, in shade, a little below it.
      canvas.save();
      canvas.translate(0, 3.5);
      canvas.saveLayer(
        const Rect.fromLTWH(-2, -2, 104, 104),
        Paint()
          ..colorFilter = const ColorFilter.mode(
            Color(0x47000000),
            BlendMode.srcIn,
          ),
      );
      face.draw(canvas);
      canvas.restore();
      canvas.restore();
      face.draw(canvas);
      _disc(canvas, _hub, face.hub);
    } else {
      _dashes(canvas, 46, outline, 2.5, n: 26, share: 0.55);
    }
    final text = TextPainter(
      text: TextSpan(
        text: face.label,
        style: label.copyWith(
          fontSize: face.label.length < 3 ? 27 : 23,
          height: 1,
          letterSpacing: -1,
          color: earned ? face.ink : outline,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, _centre - Offset(text.width / 2 - 0.5, text.height / 2));
    text.dispose();
  }

  @override
  bool shouldRepaint(_PlatePainter old) =>
      old.face != face || old.earned != earned || old.outline != outline;
}
