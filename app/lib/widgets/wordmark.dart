import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';

import '../logic/less_motion.dart';
import '../theme/theme_spec.dart';

/// The SCHLIFT wordmark, in the spec's wordmark font, weight and spacing,
/// each letter wobbling by the spec's amount.
class Wordmark extends StatefulWidget {
  /// Letter size; the app bar's size by default.
  final double? size;

  const Wordmark({super.key, this.size});

  /// Frames a second the drift is drawn at, at the app bar's size; a larger
  /// one moves further, and has as many more. A letter's fastest is then a
  /// step of well under a pixel of the screen, so it looks as smooth as every
  /// refresh. The wordmark is on Home for as long as Home is open, and on
  /// Android each step draws the whole screen again: Flutter redraws only
  /// what changed on an iPhone, not there. The page itself isn't built,
  /// laid out or painted again on either.
  static const fps = 10;

  @override
  State<Wordmark> createState() => _WordmarkState();
}

class _WordmarkState extends State<Wordmark> {
  static const _word = 'SCHLIFT';

  /// Seconds the letters have drifted for. Time, not a loop: nothing here
  /// repeats, so neither does the motion. Counted by the step: on a busy
  /// phone one comes late, and is still no further than any other.
  final _seconds = ValueNotifier<double>(0);

  /// A step of the drift ([Wordmark.fps]), for every letter: the app
  /// wakes for those alone, not at every refresh of the screen.
  Timer? _step;

  /// Each letter's. Fresh every time: each launch wobbles its own way.
  late final List<_Drift> _drifts = () {
    final rng = Random();
    return [for (var i = 0; i < _word.length; i++) _Drift(rng)];
  }();

  /// Seconds the drift takes to grow from nothing to all of it: the
  /// letters first show evenly spaced, and drift away from there.
  static const _ease = 2.0;

  static double _arriving(double t) =>
      Curves.easeInOut.transform((t / _ease).clamp(0.0, 1.0));

  /// Its page's own moves: opening, and being covered or uncovered.
  Animation<double>? _opening, _covered;

  double get _fontSize => widget.size ?? context.tokens.size.titleLg;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route?.animation != _opening || route?.secondaryAnimation != _covered) {
      _opening?.removeStatusListener(_moved);
      _covered?.removeStatusListener(_moved);
      _opening = route?.animation?..addStatusListener(_moved);
      _covered = route?.secondaryAnimation?..addStatusListener(_moved);
    }
    _move();
  }

  void _moved(AnimationStatus _) => _move();

  void _move() {
    // Still when nothing would move, the phone asks for no animation, Home
    // is out of sight (a page over it), or its page is moving: a page in
    // a transition is drawn from a snapshot, taken again at each step of
    // a move of its own.
    final still =
        context.tokens.wordmarkWobble == 0 ||
        lessMotion(context) ||
        !TickerMode.valuesOf(context).enabled ||
        (_opening?.isAnimating ?? false) ||
        (_covered?.isAnimating ?? false);
    if (still) {
      _step?.cancel();
      _step = null;
    } else if (_step == null) {
      final step = Duration(
        microseconds:
            1000000 * context.tokens.size.titleLg ~/ (Wordmark.fps * _fontSize),
      );
      _step = Timer.periodic(
        step,
        (_) => _seconds.value += step.inMicroseconds / 1e6,
      );
    }
  }

  @override
  void dispose() {
    _opening?.removeStatusListener(_moved);
    _covered?.removeStatusListener(_moved);
    _step?.cancel();
    _seconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fontSize = _fontSize;
    // How far each letter drifts, in logical pixels; its tilt scales with it.
    final maxOffset = t.wordmarkWobble * fontSize / t.size.titleLg;
    final style = t.wordmark(TextStyle(fontSize: fontSize));

    // Shrinks rather than overflows when the slot is narrow (large font
    // scaling, a crowded app bar); never scales up. Its own repaint
    // boundary: the letters move, the page around them doesn't.
    return RepaintBoundary(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (final (i, ch) in _word.split('').indexed)
              ValueListenableBuilder<double>(
                valueListenable: _seconds,
                // One transform, drawn from the letter rasterised once and
                // sampled smoothly. Re-laying the glyph at each sub-pixel
                // offset snapped it to the pixel grid, a shake along the
                // path.
                builder: (context, t, child) => Transform(
                  alignment: Alignment.center,
                  filterQuality: FilterQuality.medium,
                  transform: _drifts[i].at(t, maxOffset * _arriving(t)),
                  child: child!,
                ),
                child: Text(ch, style: style),
              ),
          ],
        ),
      ),
    );
  }
}

/// A letter's drift: per axis (x, y, tilt) two waves whose speeds never
/// line up, their phases and the first's speed drawn from the rng.
class _Drift {
  _Drift(Random rng)
    : _phases = [for (var i = 0; i < 6; i++) rng.nextDouble() * 2 * pi],
      _speeds = [for (var i = 0; i < 3; i++) 0.7 + rng.nextDouble() * 0.6];

  final List<double> _phases;
  final List<double> _speeds;

  /// Seconds for the first wave to come round once.
  static const _period = 13.0;

  /// The second wave's speed over the first's. Irrational, so the two never
  /// come back into line and the sum never retraces itself.
  static const _ratio = 1.6180339887;

  /// -1..1: the sum of two waves whose speeds never line up.
  double _axis(int axis, double t) {
    final w = t * 2 * pi / _period * _speeds[axis];
    return (sin(w + _phases[axis * 2]) +
            sin(w * _ratio + _phases[axis * 2 + 1])) /
        2;
  }

  /// Where the letter is [t] seconds in, drifting up to [wobble] pixels;
  /// [across], [up] and [tilt] scale each way it moves.
  Matrix4 at(
    double t,
    double wobble, {
    double across = 1,
    double up = 1,
    double tilt = 1,
  }) => Matrix4.translationValues(
    _axis(0, t) * wobble * across,
    _axis(1, t) * wobble * up,
    0,
  )..rotateZ(_axis(2, t) * 0.0125 * wobble * tilt);
}

/// The SCHLIFT wordmark as a picture holds it: each letter where the
/// wobble of [Wordmark] would have it at one moment, still. The moment and
/// the wobble come from [seed], so the same seed draws the same letters
/// (a picture drawn again for sharing matches the one shown).
class StillWordmark extends StatelessWidget {
  /// The wordmark's style, its size included (`ThemeSpec.wordmark`).
  final TextStyle style;
  final int seed;

  /// How much of the app's wobble, each way: 1 all of it.
  final double across;
  final double up;
  final double tilt;

  const StillWordmark({
    super.key,
    required this.style,
    required this.seed,
    this.across = 1,
    this.up = 1,
    this.tilt = 1,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fontSize = style.fontSize ?? t.size.titleLg;
    final wobble = t.wordmarkWobble * fontSize / t.size.titleLg;
    final rng = Random(seed);
    // Somewhere in the first minutes: any moment of the drift.
    final moment = rng.nextDouble() * 600;
    // Shrinks rather than overflows a narrow slot, as [Wordmark] does.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final ch in 'SCHLIFT'.split(''))
            Transform(
              alignment: Alignment.center,
              filterQuality: FilterQuality.medium,
              transform: _Drift(
                rng,
              ).at(moment, wobble, across: across, up: up, tilt: tilt),
              child: Text(ch, style: style),
            ),
        ],
      ),
    );
  }
}
