/// A shower of one emoji: a burst flung up from a point, each tumbling
/// back down past the bottom of the screen under gravity, fading as it
/// goes. Over everything, touching nothing: taps go through it.
library;

import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme_spec.dart';

/// Rain [emoji] from [from] (a point on screen) over whatever is showing.
void showEmojiShower(BuildContext context, String emoji, Offset from) {
  final overlay = Overlay.of(context, rootOverlay: true);
  final size = context.tokens.size.titleLg;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Shower(
      emoji: emoji,
      from: from,
      size: size,
      onDone: () => entry.remove(),
    ),
  );
  overlay.insert(entry);
  HapticFeedback.lightImpact();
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
  final VoidCallback onDone;

  const _Shower({
    required this.emoji,
    required this.from,
    required this.size,
    required this.onDone,
  });

  @override
  State<_Shower> createState() => _ShowerState();
}

class _ShowerState extends State<_Shower> with SingleTickerProviderStateMixin {
  static const _count = 32;
  static const _seconds = 2.2;

  /// Down, px/s².
  static const _gravity = 2200.0;

  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..forward().whenComplete(widget.onDone);

  late final List<_Flake> _flakes = () {
    final r = Random();
    return [
      for (var i = 0; i < _count; i++)
        () {
          // Up and out in a fan, most near straight up.
          final angle = -pi / 2 + (r.nextDouble() - 0.5) * pi * 0.9;
          final speed = 700 + r.nextDouble() * 900;
          return _Flake(
            Offset(cos(angle) * speed, sin(angle) * speed),
            (r.nextDouble() - 0.5) * 6,
            (r.nextDouble() - 0.5) * 0.6,
            0.7 + r.nextDouble() * 0.8,
            r.nextDouble() * 0.12,
          );
        }(),
    ];
  }();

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
                    // In at once, out over the last third.
                    final fade = (1 - (_c.value - 0.66) / 0.34).clamp(0.0, 1.0);
                    final grow = Curves.easeOutBack.transform(
                      (t / 0.25).clamp(0.0, 1.0),
                    );
                    final side = widget.size * f.scale;
                    return Positioned(
                      left: at.dx - side / 2,
                      top: at.dy - side / 2,
                      child: Opacity(
                        opacity: fade,
                        child: Transform.rotate(
                          angle: f.tilt + f.spin * t,
                          child: Transform.scale(
                            scale: grow,
                            child: Text(
                              widget.emoji,
                              style: TextStyle(fontSize: side, height: 1),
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
