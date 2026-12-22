/// A crowd of one emoji that bursts out of a point and then dances: one
/// dance after another, in an order of its own each time, until it is taken
/// away. Over everything, touching nothing.
library;

import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart' show Ticker;
import 'package:material_ui/material_ui.dart';

import '../theme/theme_spec.dart';
import 'emoji_shower.dart' show bounceWithin, emojiSprite;

/// How many dance, in [_columns] where they stand in rows.
const _crowd = 30;
const _columns = 5;
const _rows = _crowd ~/ _columns;

/// Beats a second: 120 a minute.
const double _tempo = 2;

/// How long a dance goes on, and how long the crowd takes to get from one
/// to the next (s).
const double _danceFor = 6;
const double _moveFor = 1.1;

/// How long the burst flies before they fall in for the first dance (s).
const double _burstFor = 0.9;

/// The biggest a dancer gets, to an emoji of the text's size.
const double _biggest = 2.4;

/// Where a dancer is, how far it has turned and how big it is.
class EmojiPose {
  final Offset at;
  final double turn;
  final double scale;
  const EmojiPose(this.at, {this.turn = 0, this.scale = 1.7});

  /// [t] of the way from [a] to [b], turning the short way round: a dance
  /// that spins has turned many times over.
  static EmojiPose lerp(EmojiPose a, EmojiPose b, double t) => EmojiPose(
    Offset.lerp(a.at, b.at, t)!,
    turn: a.turn + ((b.turn - a.turn + pi) % (2 * pi) - pi) * t,
    scale: a.scale + (b.scale - a.scale) * t,
  );
}

/// A dance: where dancer [i] of the crowd is at [t] (s) on [floor].
typedef EmojiDance = EmojiPose Function(int i, double t, Rect floor);

/// Up and down once a beat, 0 (landed) to 1.
double _hop(double beat) => sin(pi * beat).abs();

/// From side to side once in two beats, -1 to 1.
double _sway(double beat) => sin(pi * beat);

/// Where [i] stands in rows across [floor].
Offset _place(int i, Rect floor) => Offset(
  floor.left + floor.width * (i % _columns + 0.5) / _columns,
  floor.top + floor.height * (i ~/ _columns + 0.5) / _rows,
);

/// Every dance there is.
final Map<String, EmojiDance> emojiDances = {
  // One long line round the edge of the floor, swaying as it goes.
  'conga': (i, t, floor) {
    final beat = t * _tempo;
    final angle = 2 * pi * (i / _crowd - t * 0.07);
    final out = 0.92 + 0.08 * _sway(beat + i);
    return EmojiPose(
      floor.center +
          Offset(
            cos(angle) * floor.width / 2 * out,
            sin(angle) * floor.height / 2 * out,
          ),
      turn: 0.35 * _sway(beat + i),
    );
  },
  // Round and round an eight.
  'eight': (i, t, floor) {
    final angle = 2 * pi * (i / _crowd + t * 0.1);
    return EmojiPose(
      floor.center +
          Offset(
            sin(2 * angle) * floor.width * 0.46,
            sin(angle) * floor.height * 0.48,
          ),
      turn: 0.5 * sin(2 * angle),
    );
  },
  // Two rings, one inside the other, turning against each other and
  // jumping out on the beat.
  'rings': (i, t, floor) {
    final inner = i % 3 == 0;
    final angle =
        2 * pi * (inner ? i / _crowd : (i - i ~/ 3 - 1) / (_crowd * 2 / 3)) +
        t * (inner ? 1.1 : -0.7);
    final reach = floor.width / 2 * (inner ? 0.42 : 0.86);
    return EmojiPose(
      floor.center +
          Offset.fromDirection(angle, reach * (0.86 + 0.14 * _hop(t * _tempo))),
      turn: angle + pi / 2,
    );
  },
  // In rows, a jump running through them from corner to corner.
  'wave': (i, t, floor) {
    final late = (i % _columns + i ~/ _columns) / (_columns + _rows - 2);
    final up = max(0.0, sin(2 * pi * (t * 0.6 - late)));
    return EmojiPose(
      _place(i, floor) - Offset(0, 46 * up),
      scale: 1.5 + 0.8 * up,
    );
  },
  // In rows, stepping left and right, each row against the next.
  'two-step': (i, t, floor) {
    final beat = t * _tempo;
    final way = (i ~/ _columns).isEven ? 1 : -1;
    final step = Curves.easeInOut.transform((_sway(beat / 2) + 1) / 2) * 2 - 1;
    return EmojiPose(
      _place(i, floor) + Offset(way * step * 22, -12 * _hop(beat)),
      turn: way * step * 0.4,
    );
  },
  // A heart that beats.
  'heart': (i, t, floor) {
    final a = 2 * pi * (i / _crowd + t * 0.04);
    final beat = 0.88 + 0.12 * pow(_hop(t * _tempo / 2), 6);
    final unit = floor.width / 2 / 17 * beat;
    return EmojiPose(
      floor.center +
          Offset(
            16 * pow(sin(a), 3) * unit,
            -(13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a)) *
                unit,
          ),
      scale: 1.7 * beat,
    );
  },
  // A whirlpool, breathing in and out.
  'whirl': (i, t, floor) {
    final out = sqrt((i + 0.5) / _crowd) * (0.75 + 0.25 * sin(t * 1.6));
    final angle = i * 2.39996 + t * 1.5;
    return EmojiPose(
      floor.center + Offset.fromDirection(angle, out * floor.width / 2),
      turn: angle * 2,
      scale: 1.2 + out,
    );
  },
  // Everyone jumping in their own time, a somersault on each big one.
  'pogo': (i, t, floor) {
    final beat = t * (1.0 + (i * 7 % 5) * 0.12) + i * 0.37;
    final up = _hop(beat);
    final big = beat.floor() % 3 == i % 3;
    final through = beat - beat.floorToDouble();
    return EmojiPose(
      _place(i, floor) - Offset(0, (big ? 90 : 34) * up),
      turn: big ? 2 * pi * Curves.easeInOut.transform(through) : 0,
    );
  },
  // Two strands wound round each other.
  'helix': (i, t, floor) {
    final angle = (i ~/ 2) / (_crowd / 2) * 3 * pi + t * 2.4 + i % 2 * pi;
    return EmojiPose(
      Offset(
        floor.center.dx + cos(angle) * floor.width * 0.36,
        floor.top + floor.height * (i ~/ 2 + 0.5) / (_crowd / 2),
      ),
      // Bigger in front.
      scale: 1.5 + 0.6 * sin(angle),
    );
  },
  // Three claps and a spin, all together.
  'line dance': (i, t, floor) {
    final beat = t * _tempo;
    final count = beat % 4;
    final spin = Curves.easeInOut.transform((count - 3).clamp(0.0, 1.0));
    return EmojiPose(
      _place(i, floor) - Offset(0, 16 * _hop(beat)),
      turn: 2 * pi * spin + (count < 3 ? 0.25 * _sway(beat) : 0),
      scale: 1.6 + 0.3 * _hop(beat),
    );
  },
  // All in the middle, shoving.
  'mosh pit': (i, t, floor) {
    final reach = floor.width * 0.42;
    return EmojiPose(
      floor.center +
          Offset(
            reach * sin(t * (2.1 + i % 7 * 0.31) + i * 1.7),
            reach * sin(t * (2.6 + i % 5 * 0.37) + i * 2.9),
          ),
      turn: 0.9 * sin(t * 7 + i),
      scale: 1.6 + 0.3 * sin(t * 5 + i * 2),
    );
  },
};

/// The crowd: out of [from] (a point on this widget) at once, then dancing.
/// Its size goes by [presence], so it shrinks away as that falls to 0.
class DancingEmojis extends StatefulWidget {
  final String emoji;
  final Offset from;
  final Animation<double> presence;

  const DancingEmojis({
    super.key,
    required this.emoji,
    required this.from,
    this.presence = kAlwaysCompleteAnimation,
  });

  @override
  State<DancingEmojis> createState() => _DancingEmojisState();
}

/// How one of them is flung from the burst: which way and how fast (px/s),
/// and how it spins.
class _Fling {
  final Offset velocity;
  final double spin;

  _Fling(Random r)
    : velocity = Offset.fromDirection(
        // Mostly down the screen: it bursts at the top.
        r.nextDouble() * 1.3 * pi - 0.15 * pi,
        260 + r.nextDouble() * 620,
      ),
      spin = (r.nextDouble() - 0.5) * 14;
}

class _DancingEmojisState extends State<DancingEmojis>
    with SingleTickerProviderStateMixin {
  late final List<EmojiDance> _order;
  late final List<_Fling> _flings;

  /// Seconds since it began: the painter repaints as it moves, and nothing
  /// else is rebuilt.
  final _seconds = ValueNotifier<double>(0);

  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    final r = Random();
    _order = emojiDances.values.toList()..shuffle(r);
    _flings = [for (var i = 0; i < _crowd; i++) _Fling(r)];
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
    return IgnorePointer(
      key: const Key('emoji-dance'),
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _DancePainter(
            seconds: _seconds,
            presence: widget.presence,
            order: _order,
            flings: _flings,
            from: widget.from,
            size: size,
            sprite: emojiSprite(
              widget.emoji,
              (size * _biggest * 1.15 * dpr).ceil(),
            ),
          ),
        ),
      ),
    );
  }
}

class _DancePainter extends CustomPainter {
  final ValueNotifier<double> seconds;
  final Animation<double> presence;
  final List<EmojiDance> order;
  final List<_Fling> flings;
  final Offset from;
  final double size;
  final ui.Image sprite;

  _DancePainter({
    required this.seconds,
    required this.presence,
    required this.order,
    required this.flings,
    required this.from,
    required this.size,
    required this.sprite,
  }) : super(repaint: Listenable.merge([seconds, presence]));

  // Kept between frames: one each a dancer.
  final _transforms = <RSTransform>[];
  final _rects = <Rect>[];
  final _paint = Paint()..filterQuality = FilterQuality.low;

  /// Dancer [i] flung from the burst, [t] seconds after it, bouncing off
  /// the sides of a screen [width] wide.
  EmojiPose _flung(int i, double t, double width) {
    final fling = flings[i];
    // Fast out, slowing in the air, and falling.
    final gone = (1 - exp(-3 * t)) / 3 * 2;
    final to = from + fling.velocity * gone + Offset(0, 220 * t * t);
    return EmojiPose(
      Offset(bounceWithin(to.dx, size, width - size), to.dy),
      turn: fling.spin * t,
      scale: 0.3 + 1.6 * Curves.easeOutBack.transform(min(1, t / 0.35)),
    );
  }

  EmojiPose _pose(int i, double t, Rect floor, double width) {
    final danced = t - _burstFor;
    if (danced < 0) return _flung(i, t, width);
    final n = danced ~/ _danceFor;
    final into = danced - n * _danceFor;
    final pose = order[n % order.length](i, danced, floor);
    // One after another they make their way over from the last dance.
    final late = i / _crowd * 0.4 * _moveFor;
    final moved = ((into - late) / (_moveFor * 0.6)).clamp(0.0, 1.0);
    if (moved == 1) return pose;
    final last = n == 0
        ? _flung(i, t, width)
        : order[(n - 1) % order.length](i, danced, floor);
    return EmojiPose.lerp(last, pose, Curves.easeInOutCubic.transform(moved));
  }

  @override
  void paint(Canvas canvas, Size screen) {
    final floor = Rect.fromLTRB(
      size,
      screen.height * 0.27,
      screen.width - size,
      screen.height * 0.93,
    );
    final px = sprite.width.toDouble();
    final whole = Rect.fromLTWH(0, 0, px, px);
    _transforms.clear();
    _rects.clear();
    for (var i = 0; i < _crowd; i++) {
      final pose = _pose(i, seconds.value, floor, screen.width);
      _transforms.add(
        RSTransform.fromComponents(
          rotation: pose.turn,
          scale: size * pose.scale * presence.value * 1.15 / px,
          anchorX: px / 2,
          anchorY: px / 2,
          translateX: pose.at.dx,
          translateY: pose.at.dy,
        ),
      );
      _rects.add(whole);
    }
    canvas.drawAtlas(sprite, _transforms, _rects, null, null, null, _paint);
  }

  @override
  bool shouldRepaint(_DancePainter old) =>
      old.sprite != sprite || old.from != from || old.presence != presence;
}
