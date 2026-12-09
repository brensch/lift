/// A shower of one emoji, as excited as its [level]: at 0 a few dribble
/// straight down from a point, one after another; at 1 a big burst is
/// flung up and out, tumbling back down past the bottom of the screen.
/// A [squirt] is a jet instead, fired off to one side. Whatever the
/// level, they bounce off the screen's sides rather than leave by them.
/// Over everything, touching nothing: taps go through it.
library;

import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme_spec.dart';

/// Rain [emoji] from [from] (a point on screen) over whatever is showing,
/// as excited as [level], 0 (a dribble) to 1 (an explosion); a [squirt]
/// fires them off one way as a jet.
void showEmojiShower(
  BuildContext context,
  String emoji,
  Offset from, {
  double level = 1,
  bool squirt = false,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  final size = context.tokens.size.titleLg;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Shower(
      emoji: emoji,
      from: from,
      size: size,
      level: level.clamp(0.0, 1.0),
      squirt: squirt,
      onDone: () => entry.remove(),
    ),
  );
  overlay.insert(entry);
  if (level >= 0.75) {
    HapticFeedback.heavyImpact();
  } else if (level >= 0.25) {
    HapticFeedback.mediumImpact();
  } else {
    HapticFeedback.selectionClick();
  }
}

/// One emoji's flight: where it is flung (px/s), how it spins, its size,
/// and when it sets off.
class _Flake {
  final Offset velocity;
  final double spin;
  final double tilt;
  final double scale;
  final double delay;

  const _Flake(this.velocity, this.spin, this.tilt, this.scale, this.delay);
}

class _Shower extends StatefulWidget {
  final String emoji;
  final Offset from;
  final double size;
  final double level;
  final bool squirt;
  final VoidCallback onDone;

  const _Shower({
    required this.emoji,
    required this.from,
    required this.size,
    required this.level,
    required this.squirt,
    required this.onDone,
  });

  @override
  State<_Shower> createState() => _ShowerState();
}

class _ShowerState extends State<_Shower> with SingleTickerProviderStateMixin {
  static const _seconds = 3.0;

  /// Each one's life after it sets off, the last half second fading.
  static const _life = 1.9;

  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
  )..forward().whenComplete(widget.onDone);

  double get _l => widget.level;

  /// Down, px/s²: a dribble falls lazily, a burst snaps back.
  late final double _gravity = 900 + 1500 * _l;

  late final List<_Flake> _flakes = widget.squirt ? _jet() : _burst();

  /// A squirt: a tight jet fired up and off to one side (which, by
  /// chance), one after another in a quick stream, like a bottle squeezed.
  List<_Flake> _jet() {
    final r = Random();
    const count = 16;
    final side = r.nextBool() ? 1 : -1;
    final aim = -pi / 2 + side * (pi / 4 + r.nextDouble() * pi / 10);
    return [
      for (var i = 0; i < count; i++)
        () {
          final angle = aim + (r.nextDouble() - 0.5) * pi * 0.1;
          // Strongest at the start of the squeeze, weaker as it runs out.
          final v = (1350 - 500 * i / count) * (0.9 + 0.2 * r.nextDouble());
          return _Flake(
            Offset(cos(angle) * v, sin(angle) * v),
            side * (1.5 + r.nextDouble() * 2),
            side * 0.3,
            0.75 + r.nextDouble() * 0.35,
            i / count * 0.4,
          );
        }(),
    ];
  }

  List<_Flake> _burst() {
    final r = Random();
    // From a trickle of 7 to a blast of 48.
    final count = (7 + 41 * _l * _l).round();
    // How wide the fan opens around straight up, and how hard they fly.
    final fan = pi * (0.25 + 0.75 * _l);
    final speed = 1300 * _l;
    // A dribble comes out one after another; a burst all at once.
    final spread = 1.0 - 0.9 * _l;
    return [
      for (var i = 0; i < count; i++)
        () {
          final angle = -pi / 2 + (r.nextDouble() - 0.5) * fan;
          final v = speed * (0.55 + 0.45 * r.nextDouble());
          return _Flake(
            Offset(
              cos(angle) * v + (r.nextDouble() - 0.5) * 30,
              sin(angle) * v,
            ),
            (r.nextDouble() - 0.5) * (0.6 + 6 * _l),
            (r.nextDouble() - 0.5) * (0.2 + 0.5 * _l),
            0.7 + r.nextDouble() * (0.2 + 0.7 * _l),
            i / count * spread + r.nextDouble() * 0.05,
          );
        }(),
    ];
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final now = _c.value * _seconds;
          final width = MediaQuery.sizeOf(context).width;
          return Stack(
            children: [
              for (final f in _flakes)
                if (now > f.delay)
                  () {
                    final t = now - f.delay;
                    final at =
                        widget.from +
                        f.velocity * t +
                        Offset(0, _gravity * t * t / 2);
                    // In at once, out over its last half second.
                    final fade = ((_life - t) / 0.5).clamp(0.0, 1.0);
                    final grow = Curves.easeOutBack.transform(
                      (t / 0.25).clamp(0.0, 1.0),
                    );
                    final side = widget.size * f.scale;
                    // Off a side and back: kept within the screen's width.
                    final x = _bounce(at.dx, side / 2, width - side / 2);
                    return Positioned(
                      left: x - side / 2,
                      top: at.dy - side / 2,
                      child: Opacity(
                        opacity: fade,
                        child: Transform.rotate(
                          angle: f.tilt + f.spin * t,
                          child: Transform.scale(
                            scale: grow,
                            child: Text(
                              widget.emoji,
                              // Over everything, so under no page's text
                              // style: none, not the debug underline.
                              style: TextStyle(
                                fontSize: side,
                                height: 1,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }(),
            ],
          );
        },
      ),
    );
  }
}

/// [x] as if bouncing between [min] and [max]: whatever goes past one
/// edge comes back off it, as far in as it went out.
double _bounce(double x, double min, double max) {
  final span = max - min;
  if (span <= 0) return min;
  final m = (x - min) % (2 * span);
  return min + (m <= span ? m : 2 * span - m);
}
