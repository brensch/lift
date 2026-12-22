/// A shower of one emoji, as excited as its level (0 to 4): each level has
/// five patterns of its own, one picked at random each time, and each run
/// of a pattern differs a little again. Low levels are sorry affairs (a
/// drip, a plop); high ones are a show (fireworks, confetti cannons, a
/// downpour). Whatever the pattern, they bounce off the screen's sides
/// rather than leave by them. Over everything, touching nothing: taps go
/// through it.
library;

import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme_spec.dart';

/// Rain [emoji] from [from] (a point on screen) over whatever is showing,
/// in one of [level]'s patterns, 0 (a dribble) to 4 (a show).
void showEmojiShower(
  BuildContext context,
  String emoji,
  Offset from, {
  required int level,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  final size = context.tokens.size.titleLg;
  final screen = MediaQuery.sizeOf(context);
  final r = Random();
  final at = level.clamp(0, _patterns.length - 1);
  final patterns = _patterns[at];
  final flakes = patterns[r.nextInt(patterns.length)](r, from, screen);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) =>
        _Shower(emoji: emoji, size: size, flakes: flakes, onDone: entry.remove),
  );
  overlay.insert(entry);
  switch (at) {
    case 0:
      HapticFeedback.selectionClick();
    case 1:
      HapticFeedback.lightImpact();
    case 2:
      HapticFeedback.mediumImpact();
    default:
      HapticFeedback.heavyImpact();
  }
}

/// One emoji's flight: where it sets off and when (s), how it's flung
/// (px/s), how hard it falls, how it turns, its size, and how long it
/// lives (s; it fades over the end of that).
class _Flake {
  final Offset origin;
  final Offset velocity;
  final double gravity;
  final double spin;
  final double tilt;
  final double scale;
  final double delay;
  final double life;

  const _Flake({
    required this.origin,
    required this.velocity,
    this.gravity = 1800,
    this.spin = 0,
    this.tilt = 0,
    this.scale = 1,
    this.delay = 0,
    this.life = 2.2,
  });
}

typedef _Pattern = List<_Flake> Function(Random r, Offset from, Size screen);

/// -1 to 1.
double _j(Random r) => r.nextDouble() * 2 - 1;

/// [v] give or take [by] of itself.
double _about(Random r, double v, [double by = 0.15]) => v * (1 + _j(r) * by);

/// A velocity [speed] px/s along [angle] (0 is right, -pi/2 straight up).
Offset _at(double angle, double speed) =>
    Offset(cos(angle) * speed, sin(angle) * speed);

const _up = -pi / 2;

/// Five patterns a level, worst to best.
final List<List<_Pattern>> _patterns = [
  // 0, Cooked: sorry affairs. Nothing goes up.
  [
    // Drip: one after another, straight down.
    (r, from, _) => [
      for (var i = 0; i < 6 + r.nextInt(3); i++)
        _Flake(
          origin: from + Offset(_j(r) * 4, 0),
          velocity: Offset(_j(r) * 8, _about(r, 40)),
          gravity: _about(r, 900),
          tilt: _j(r) * 0.15,
          scale: _about(r, 0.85),
          delay: i * _about(r, 0.16),
          life: 3,
        ),
    ],
    // Drip-drip: two leaks either side, taking turns.
    (r, from, _) {
      final gap = 18 + r.nextDouble() * 14;
      return [
        for (var i = 0; i < 8; i++)
          _Flake(
            origin: from + Offset(i.isEven ? -gap : gap, 0),
            velocity: Offset(0, _about(r, 30)),
            gravity: _about(r, 850),
            scale: _about(r, 0.75),
            delay: i * _about(r, 0.12),
            life: 3,
          ),
      ];
    },
    // Plop: one big one drops, two small ones follow it.
    (r, from, _) => [
      _Flake(
        origin: from,
        velocity: Offset(_j(r) * 10, 0),
        gravity: _about(r, 1300),
        tilt: _j(r) * 0.2,
        scale: _about(r, 1.6, 0.1),
        life: 3,
      ),
      for (var i = 0; i < 2; i++)
        _Flake(
          origin: from + Offset(_j(r) * 10, 0),
          velocity: Offset(_j(r) * 15, 0),
          gravity: _about(r, 1000),
          scale: _about(r, 0.6),
          delay: 0.35 + i * _about(r, 0.25),
          life: 3,
        ),
    ],
    // Sputter: a few barely make it out, and fall.
    (r, from, _) => [
      for (var i = 0; i < 5; i++)
        _Flake(
          origin: from,
          velocity: _at(_up + _j(r) * 0.8, _about(r, 140, 0.4)),
          gravity: _about(r, 1100),
          spin: _j(r) * 0.8,
          scale: _about(r, 0.7),
          delay: i * _about(r, 0.22, 0.4),
          life: 3,
        ),
    ],
    // Leak: oozes off to one side and drops off the edge of it.
    (r, from, _) {
      final side = r.nextBool() ? 1.0 : -1.0;
      return [
        for (var i = 0; i < 6; i++)
          _Flake(
            origin: from,
            velocity: Offset(side * _about(r, 70, 0.3), 0),
            gravity: _about(r, 700),
            spin: side * 0.5,
            scale: _about(r, 0.8),
            delay: i * _about(r, 0.18),
            life: 3,
          ),
      ];
    },
  ],
  // 1, Mid: squirts, never much.
  [
    // Squirt: a jet off to one side, strong then weaker.
    (r, from, _) {
      final side = r.nextBool() ? 1.0 : -1.0;
      final aim = _up + side * (pi / 4 + r.nextDouble() * pi / 10);
      const n = 16;
      return [
        for (var i = 0; i < n; i++)
          _Flake(
            origin: from,
            velocity: _at(aim + _j(r) * 0.15, _about(r, 1250 - 450 * i / n)),
            spin: side * _about(r, 2.5, 0.4),
            tilt: side * 0.3,
            scale: _about(r, 0.9),
            delay: i / n * 0.4,
          ),
      ];
    },
    // Double squirt: one side, then the other.
    (r, from, _) => [
      for (var i = 0; i < 18; i++)
        () {
          final side = i < 9 ? 1.0 : -1.0;
          return _Flake(
            origin: from,
            velocity: _at(
              _up + side * (pi / 4 + _j(r) * 0.12),
              _about(r, 1050),
            ),
            spin: side * 2,
            scale: _about(r, 0.85),
            delay: (i % 9) * 0.035 + (i < 9 ? 0 : 0.35),
          );
        }(),
    ],
    // Weak fountain: up a little, and back down.
    (r, from, _) => [
      for (var i = 0; i < 12; i++)
        _Flake(
          origin: from,
          velocity: _at(_up + _j(r) * 0.25, _about(r, 650)),
          spin: _j(r) * 2,
          scale: _about(r, 0.85),
          delay: i * 0.04,
        ),
    ],
    // Stutter: a squirt that keeps catching.
    (r, from, _) {
      final side = r.nextBool() ? 1.0 : -1.0;
      return [
        for (var burst = 0; burst < 3; burst++)
          for (var i = 0; i < 5; i++)
            _Flake(
              origin: from,
              velocity: _at(
                _up + side * (pi / 5 + _j(r) * 0.15),
                _about(r, 1100 - burst * 200),
              ),
              spin: side * 2,
              scale: _about(r, 0.85),
              delay: burst * 0.3 + i * 0.03,
            ),
      ];
    },
    // Sneeze: all at once, sideways, and done.
    (r, from, _) {
      final side = r.nextBool() ? 1.0 : -1.0;
      return [
        for (var i = 0; i < 14; i++)
          _Flake(
            origin: from,
            velocity: _at(
              _up + side * (pi / 2.6 + _j(r) * 0.35),
              _about(r, 1000, 0.35),
            ),
            spin: _j(r) * 4,
            scale: _about(r, 0.8, 0.3),
            delay: r.nextDouble() * 0.05,
          ),
      ];
    },
  ],
  // 2, Solid: orderly. Even angles, steady beats.
  [
    // Fan: an even arc over the top.
    (r, from, _) {
      const n = 13;
      return [
        for (var i = 0; i < n; i++)
          _Flake(
            origin: from,
            velocity: _at(
              _up - pi / 3 + 2 * pi / 3 * i / (n - 1) + _j(r) * 0.03,
              _about(r, 1100, 0.05),
            ),
            spin: _j(r) * 1.5,
            delay: r.nextDouble() * 0.03,
          ),
      ];
    },
    // Column: straight up, one on another.
    (r, from, _) => [
      for (var i = 0; i < 14; i++)
        _Flake(
          origin: from,
          velocity: Offset(_j(r) * 40, -_about(r, 1500, 0.05)),
          spin: _j(r),
          delay: i * 0.07,
        ),
    ],
    // V: two neat arms.
    (r, from, _) => [
      for (var i = 0; i < 16; i++)
        _Flake(
          origin: from,
          velocity: _at(
            _up + (i.isEven ? 1 : -1) * (pi / 6 + _j(r) * 0.04),
            900 + (i ~/ 2) * 70,
          ),
          spin: (i.isEven ? 1 : -1) * 1.5,
          delay: (i ~/ 2) * 0.03,
        ),
    ],
    // Ring: every way at once, evenly.
    (r, from, _) {
      const n = 16;
      final turn = r.nextDouble() * pi;
      return [
        for (var i = 0; i < n; i++)
          _Flake(
            origin: from,
            velocity: _at(turn + 2 * pi * i / n, _about(r, 750, 0.05)),
            spin: _j(r) * 2,
          ),
      ];
    },
    // Pulses: three even beats up.
    (r, from, _) => [
      for (var beat = 0; beat < 3; beat++)
        for (var i = 0; i < 6; i++)
          _Flake(
            origin: from,
            velocity: _at(_up - 0.5 + i * 0.2 + _j(r) * 0.03, 1150),
            spin: _j(r) * 1.5,
            delay: beat * 0.28,
          ),
    ],
  ],
  // 3, Strong: forceful. Hard, high, heavy.
  [
    // Cannon: a hard blast up.
    (r, from, _) => [
      for (var i = 0; i < 28; i++)
        _Flake(
          origin: from,
          velocity: _at(_up + _j(r) * 0.35, _about(r, 1800, 0.25)),
          gravity: 2200,
          spin: _j(r) * 6,
          tilt: _j(r) * 0.4,
          scale: _about(r, 1.05, 0.3),
          delay: r.nextDouble() * 0.08,
        ),
    ],
    // Twin cannons: up and out both ways.
    (r, from, _) => [
      for (var i = 0; i < 30; i++)
        _Flake(
          origin: from,
          velocity: _at(
            _up + (i.isEven ? 1 : -1) * (pi / 5 + _j(r) * 0.15),
            _about(r, 1700, 0.2),
          ),
          gravity: 2200,
          spin: _j(r) * 6,
          scale: _about(r, 1, 0.3),
          delay: r.nextDouble() * 0.1,
        ),
    ],
    // Sprinkler: a stream that sweeps across and back.
    (r, from, _) {
      const n = 30;
      final start = r.nextBool() ? -1.0 : 1.0;
      return [
        for (var i = 0; i < n; i++)
          _Flake(
            origin: from,
            velocity: _at(
              _up + start * cos(pi * 2 * i / n),
              _about(r, 1500, 0.1),
            ),
            gravity: 2200,
            spin: _j(r) * 5,
            scale: _about(r, 1, 0.2),
            delay: i * 0.025,
          ),
      ];
    },
    // Wide blast: everything up and out.
    (r, from, _) => [
      for (var i = 0; i < 32; i++)
        _Flake(
          origin: from,
          velocity: _at(_up + _j(r) * 1.3, _about(r, 1500, 0.35)),
          gravity: 2200,
          spin: _j(r) * 6,
          tilt: _j(r) * 0.5,
          scale: _about(r, 1, 0.35),
          delay: r.nextDouble() * 0.06,
        ),
    ],
    // Ground pound: low and flat, out both sides, off the walls.
    (r, from, _) => [
      for (var i = 0; i < 30; i++)
        _Flake(
          origin: from,
          velocity: _at(
            _up + (i.isEven ? 1 : -1) * (pi / 2.4 + _j(r) * 0.15),
            _about(r, 1800, 0.25),
          ),
          gravity: 1600,
          spin: (i.isEven ? 1 : -1) * _about(r, 6, 0.4),
          scale: _about(r, 1, 0.3),
          delay: r.nextDouble() * 0.05,
        ),
    ],
  ],
  // 4, Cool: a show. The most, the biggest, the whole screen.
  [
    // Mega burst: every way, all at once.
    (r, from, _) => [
      for (var i = 0; i < 52; i++)
        _Flake(
          origin: from,
          velocity: _at(_up + _j(r) * 1.6, _about(r, 1700, 0.45)),
          gravity: 2300,
          spin: _j(r) * 8,
          tilt: _j(r) * 0.6,
          scale: _about(r, 1.1, 0.45),
          delay: r.nextDouble() * 0.05,
        ),
    ],
    // Fireworks: rockets go up and burst high over the screen.
    (r, from, screen) {
      final shells = 2 + r.nextInt(2);
      return [for (var s = 0; s < shells; s++) ..._shell(r, from, screen, s)];
    },
    // Confetti cannons: from both bottom corners, in toward the middle.
    (r, from, screen) => [
      for (var i = 0; i < 44; i++)
        _Flake(
          origin: Offset(i.isEven ? 0 : screen.width, screen.height),
          velocity: _at(
            _up + (i.isEven ? 1 : -1) * (pi / 7 + _j(r) * 0.18),
            _about(r, 2100, 0.2),
          ),
          gravity: 2000,
          spin: _j(r) * 8,
          tilt: _j(r) * 0.5,
          scale: _about(r, 1, 0.35),
          delay: (i ~/ 2) * 0.02,
          life: 2.6,
        ),
    ],
    // Downpour: it rains from the top of the whole screen.
    (r, from, screen) => [
      for (var i = 0; i < 46; i++)
        _Flake(
          origin: Offset(screen.width * r.nextDouble(), -40),
          velocity: Offset(_j(r) * 60, _about(r, 300, 0.5)),
          gravity: _about(r, 1100, 0.3),
          spin: _j(r) * 3,
          tilt: _j(r) * 0.5,
          scale: _about(r, 1.05, 0.4),
          delay: r.nextDouble() * 0.9,
          life: 3,
        ),
    ],
    // Galaxy: a spiral out from the tap, then everything falls.
    (r, from, _) {
      const n = 48;
      final arm = r.nextBool() ? 1.0 : -1.0;
      return [
        for (var i = 0; i < n; i++)
          _Flake(
            origin: from,
            velocity: _at(
              arm * 4 * pi * i / n + _j(r) * 0.05,
              _about(r, 700 + 900 * i / n, 0.05),
            ),
            gravity: 1500,
            spin: arm * 5,
            scale: _about(r, 0.8 + 0.5 * i / n, 0.1),
            delay: i * 0.012,
          ),
      ];
    },
  ],
];

/// One firework, the [s]th: a rocket from [from] to a point high over the
/// screen, then a ring bursting out of it there.
List<_Flake> _shell(Random r, Offset from, Size screen, int s) {
  final launch = s * 0.3;
  final fuse = 0.45 + r.nextDouble() * 0.15;
  final pop = Offset(
    screen.width * (0.2 + 0.6 * r.nextDouble()),
    screen.height * (0.15 + 0.2 * r.nextDouble()),
  );
  return [
    _Flake(
      origin: from,
      velocity: (pop - from) / fuse,
      gravity: 0,
      scale: 0.7,
      delay: launch,
      life: fuse,
    ),
    for (var i = 0; i < 18; i++)
      _Flake(
        origin: pop,
        velocity: _at(2 * pi * i / 18 + _j(r) * 0.1, _about(r, 650)),
        gravity: 900,
        spin: _j(r) * 4,
        scale: _about(r, 0.95, 0.25),
        delay: launch + fuse,
        life: 1.6,
      ),
  ];
}

/// [emoji] drawn once to an image [px] pixels square, kept for the next
/// shower of it: every flake is that image, placed, turned and faded.
ui.Image _sprite(String emoji, int px) {
  final key = '$emoji@$px';
  final kept = _sprites[key];
  if (kept != null) return kept;
  final painter = TextPainter(
    text: TextSpan(
      text: emoji,
      style: TextStyle(fontSize: px * 0.8, height: 1),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final recorder = ui.PictureRecorder();
  painter.paint(
    Canvas(recorder),
    Offset((px - painter.width) / 2, (px - painter.height) / 2),
  );
  painter.dispose();
  final picture = recorder.endRecording();
  final image = picture.toImageSync(px, px);
  picture.dispose();
  // A few emoji at a few sizes: the oldest is let go once there are more
  // (not disposed: a shower still falling may be drawing it).
  if (_sprites.length >= 16) _sprites.remove(_sprites.keys.first);
  return _sprites[key] = image;
}

final _sprites = <String, ui.Image>{};

class _Shower extends StatefulWidget {
  final String emoji;
  final double size;
  final List<_Flake> flakes;
  final VoidCallback onDone;

  const _Shower({
    required this.emoji,
    required this.size,
    required this.flakes,
    required this.onDone,
  });

  @override
  State<_Shower> createState() => _ShowerState();
}

class _ShowerState extends State<_Shower> with SingleTickerProviderStateMixin {
  /// Long enough for the last of them to set off and play out.
  late final double _seconds = widget.flakes.fold<double>(
    0,
    (most, f) => max(most, f.delay + f.life),
  );

  late final _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_seconds * 1000).ceil()),
  )..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The sprite as big as the biggest flake gets, at the screen's pixels.
    // Rounded up to a half, so a few sizes serve every shower.
    final biggest =
        (widget.flakes.fold<double>(1, (m, f) => max(m, f.scale)) * 2).ceil() /
        2;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final px = (widget.size * biggest * 1.15 * dpr).ceil();
    // One painter, repainted by the clock: no widgets rebuilt a frame, and
    // every flake in one draw.
    return IgnorePointer(
      key: const Key('emoji-shower'),
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _ShowerPainter(
            clock: _c,
            seconds: _seconds,
            flakes: widget.flakes,
            size: widget.size,
            sprite: _sprite(widget.emoji, px),
          ),
        ),
      ),
    );
  }
}

class _ShowerPainter extends CustomPainter {
  final Animation<double> clock;
  final double seconds;
  final List<_Flake> flakes;
  final double size;
  final ui.Image sprite;

  _ShowerPainter({
    required this.clock,
    required this.seconds,
    required this.flakes,
    required this.size,
    required this.sprite,
  }) : super(repaint: clock);

  // Kept between frames: one each a flake on screen.
  final _transforms = <RSTransform>[];
  final _rects = <Rect>[];
  final _colors = <Color>[];
  final _paint = Paint()..filterQuality = FilterQuality.low;

  @override
  void paint(Canvas canvas, Size screen) {
    final now = clock.value * seconds;
    final px = sprite.width.toDouble();
    final whole = Rect.fromLTWH(0, 0, px, px);
    _transforms.clear();
    _rects.clear();
    _colors.clear();
    for (final f in flakes) {
      if (now <= f.delay || now >= f.delay + f.life) continue;
      final t = now - f.delay;
      final y = f.origin.dy + f.velocity.dy * t + f.gravity * t * t / 2;
      // Fallen off the bottom: nothing to draw.
      if (y > screen.height + size * 2) continue;
      // In at once, out over the end of its life.
      final fadeFor = min(0.5, f.life * 0.3);
      final fade = ((f.life - t) / fadeFor).clamp(0.0, 1.0);
      if (fade <= 0) continue;
      final grow = Curves.easeOutBack.transform((t / 0.2).clamp(0.0, 1.0));
      final side = size * f.scale;
      // Off a side and back: kept within the screen's width.
      final x = _bounce(
        f.origin.dx + f.velocity.dx * t,
        side / 2,
        screen.width - side / 2,
      );
      // The sprite is drawn [px] logical pixels wide at scale 1; it is
      // [side] wide here, times its pop.
      final scale = side * 1.15 / px * grow;
      _transforms.add(
        RSTransform.fromComponents(
          rotation: f.tilt + f.spin * t,
          scale: scale,
          anchorX: px / 2,
          anchorY: px / 2,
          translateX: x,
          translateY: y,
        ),
      );
      _rects.add(whole);
      // White, faded: the sprite's own colours, at that alpha.
      _colors.add(Color.fromRGBO(255, 255, 255, fade));
    }
    if (_transforms.isEmpty) return;
    canvas.drawAtlas(
      sprite,
      _transforms,
      _rects,
      _colors,
      BlendMode.modulate,
      null,
      _paint,
    );
  }

  @override
  bool shouldRepaint(_ShowerPainter old) =>
      old.sprite != sprite || old.flakes != flakes;
}

/// [x] as if bouncing between [min] and [max]: whatever goes past one
/// edge comes back off it, as far in as it went out.
double _bounce(double x, double min, double max) {
  final span = max - min;
  if (span <= 0) return min;
  final m = (x - min) % (2 * span);
  return min + (m <= span ? m : 2 * span - m);
}

/// [emoji] falling down the whole screen until this is taken away: each
/// of [count] at its own place, speed, size and spin, round again from the
/// top once off the bottom. Over everything, touching nothing.
class EmojiRain extends StatefulWidget {
  final String emoji;
  final int count;

  const EmojiRain({super.key, required this.emoji, this.count = 36});

  @override
  State<EmojiRain> createState() => _EmojiRainState();
}

/// One emoji of the rain: where across the screen it falls (0 to 1), how
/// far through its fall it starts (0 to 1), how fast it falls (px/s), how
/// big it is, how it turns, and how far and how fast it sways.
class _Drop {
  final double across;
  final double phase;
  final double speed;
  final double scale;
  final double tilt;
  final double spin;
  final double sway;
  final double swaySpeed;

  _Drop(Random r)
    : across = r.nextDouble(),
      phase = r.nextDouble(),
      speed = 140 + r.nextDouble() * 260,
      scale = 0.6 + r.nextDouble() * 1.2,
      tilt = _j(r) * 0.5,
      spin = _j(r) * 1.5,
      sway = r.nextDouble() * 18,
      swaySpeed = 0.5 + r.nextDouble() * 1.5;

  /// The largest [scale] a drop is given.
  static const most = 1.8;
}

class _EmojiRainState extends State<EmojiRain>
    with SingleTickerProviderStateMixin {
  late final List<_Drop> _drops = () {
    final r = Random();
    return [for (var i = 0; i < widget.count; i++) _Drop(r)];
  }();

  /// Seconds since it began: the painter repaints as it moves, and nothing
  /// else is rebuilt.
  final _seconds = ValueNotifier<double>(0);

  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(
      (elapsed) => _seconds.value = elapsed.inMicroseconds / 1e6,
    )..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _seconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = context.tokens.size.titleLg;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final px = (size * _Drop.most * 1.15 * dpr).ceil();
    return IgnorePointer(
      key: const Key('emoji-rain'),
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _RainPainter(
            seconds: _seconds,
            drops: _drops,
            size: size,
            sprite: _sprite(widget.emoji, px),
          ),
        ),
      ),
    );
  }
}

class _RainPainter extends CustomPainter {
  final ValueNotifier<double> seconds;
  final List<_Drop> drops;
  final double size;
  final ui.Image sprite;

  _RainPainter({
    required this.seconds,
    required this.drops,
    required this.size,
    required this.sprite,
  }) : super(repaint: seconds);

  // Kept between frames: one each a drop.
  final _transforms = <RSTransform>[];
  final _rects = <Rect>[];
  final _paint = Paint()..filterQuality = FilterQuality.low;

  @override
  void paint(Canvas canvas, Size screen) {
    final t = seconds.value;
    final px = sprite.width.toDouble();
    final whole = Rect.fromLTWH(0, 0, px, px);
    _transforms.clear();
    _rects.clear();
    for (final d in drops) {
      final side = size * d.scale;
      // From just above the top to just below the bottom, and round again.
      final fall = screen.height + 2 * side;
      final y = (d.phase * fall + d.speed * t) % fall - side;
      final x = d.across * screen.width + sin(t * d.swaySpeed) * d.sway;
      _transforms.add(
        RSTransform.fromComponents(
          rotation: d.tilt + d.spin * t,
          scale: side * 1.15 / px,
          anchorX: px / 2,
          anchorY: px / 2,
          translateX: x,
          translateY: y,
        ),
      );
      _rects.add(whole);
    }
    canvas.drawAtlas(sprite, _transforms, _rects, null, null, null, _paint);
  }

  @override
  bool shouldRepaint(_RainPainter old) =>
      old.sprite != sprite || old.drops != drops;
}
