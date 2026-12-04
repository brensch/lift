import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';

import '../theme/theme_spec.dart';

/// The SCHLIFT wordmark, in the spec's wordmark font, weight and spacing,
/// each letter wobbling by the spec's amount.
class Wordmark extends StatelessWidget {
  /// Letter size; the app bar's size by default.
  final double? size;

  const Wordmark({super.key, this.size});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fontSize = size ?? t.size.titleLg;
    // How far each letter drifts, in logical pixels; its tilt scales with it.
    final maxOffset = t.wordmarkWobble * fontSize / t.size.titleLg;
    // Fresh every time: each launch wobbles its own way.
    final rng = Random();

    // Shrinks rather than overflows when the slot is narrow (large font
    // scaling, a crowded app bar); never scales up. Its own repaint
    // boundary: the letters move every frame, the page around them doesn't.
    return RepaintBoundary(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (final ch in 'SCHLIFT'.split(''))
              _WobblyLetter(
                char: ch,
                fontSize: fontSize,
                maxOffset: maxOffset,
                rng: rng,
              ),
          ],
        ),
      ),
    );
  }
}

class _WobblyLetter extends StatefulWidget {
  final String char;
  final double fontSize;
  final double maxOffset;
  final Random rng;

  const _WobblyLetter({
    required this.char,
    required this.fontSize,
    required this.maxOffset,
    required this.rng,
  });

  @override
  State<_WobblyLetter> createState() => _WobblyLetterState();
}

class _WobblyLetterState extends State<_WobblyLetter> {
  /// Seconds since the letter appeared. A clock, not a loop: nothing here
  /// repeats, so neither does the motion.
  final _seconds = ValueNotifier<double>(0);
  final _clock = Stopwatch();

  /// A step of the drift each 1/[_fps] s: the app wakes for those alone,
  /// not at every refresh of the screen.
  Timer? _step;

  /// Per axis (x, y, tilt): two phases and the speed of the first wave.
  late final List<double> _phases;
  late final List<double> _speeds;

  /// Frames a second the drift is drawn at. It moves a few pixels over
  /// seconds, so 20 looks as smooth as 60 at a third of the work: the
  /// wordmark is on Home for as long as Home is open.
  static const _fps = 20;

  /// Seconds for the first wave to come round once.
  static const _period = 13.0;

  /// The second wave's speed over the first's. Irrational, so the two never
  /// come back into line and the sum never retraces itself.
  static const _ratio = 1.6180339887;

  @override
  void initState() {
    super.initState();
    _phases = [for (var i = 0; i < 6; i++) widget.rng.nextDouble() * 2 * pi];
    _speeds = [for (var i = 0; i < 3; i++) 0.7 + widget.rng.nextDouble() * 0.6];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Still when nothing would move, the phone asks for no animation, or
    // Home is out of sight (a page over it): the clock waits with it.
    final still =
        widget.maxOffset == 0 ||
        MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled;
    if (still) {
      _step?.cancel();
      _step = null;
      _clock.stop();
    } else if (_step == null) {
      _clock.start();
      _step = Timer.periodic(
        const Duration(microseconds: 1000000 ~/ _fps),
        (_) => _seconds.value = _clock.elapsedMicroseconds / 1e6,
      );
    }
  }

  @override
  void dispose() {
    _step?.cancel();
    _seconds.dispose();
    super.dispose();
  }

  /// -1..1: the sum of two waves whose speeds never line up.
  double _drift(int axis, double t) {
    final w = t * 2 * pi / _period * _speeds[axis];
    return (sin(w + _phases[axis * 2]) +
            sin(w * _ratio + _phases[axis * 2 + 1])) /
        2;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: _seconds,
      builder: (context, t, child) {
        final wobble = widget.maxOffset;
        // One transform, drawn from the letter rasterised once and sampled
        // smoothly. Re-laying the glyph at each sub-pixel offset snapped it
        // to the pixel grid, a shake along the path.
        return Transform(
          alignment: Alignment.center,
          filterQuality: FilterQuality.medium,
          transform: Matrix4.translationValues(
            _drift(0, t) * wobble,
            _drift(1, t) * wobble,
            0,
          )..rotateZ(_drift(2, t) * 0.0125 * wobble),
          child: child,
        );
      },
      child: _letter(context),
    );
  }

  /// The glyph, in the wordmark's style.
  Widget _letter(BuildContext context) {
    return Text(
      widget.char,
      style: context.tokens.wordmark(TextStyle(fontSize: widget.fontSize)),
    );
  }
}
