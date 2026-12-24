/// 2026 Huged's drawings on the page, and how what is on a page arrives.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/theme_spec.dart';
import '../widgets/gym_bro/drawing.dart';
import 'pictures.dart';
import 'things.dart';

/// [svg] drawn in [box] of its own units, as large as it is given room for.
class HugedArt extends StatelessWidget {
  final String svg;
  final Rect box;

  /// Said to who can't see it; null when the words by it say it.
  final String? label;

  const HugedArt(this.svg, this.box, {super.key, this.label});

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    image: label != null,
    child: FittedBox(
      child: CustomPaint(
        size: box.size,
        painter: _ArtPainter(context, [svg], box),
      ),
    ),
  );
}

class _ArtPainter extends CustomPainter {
  /// Drawn over each other, the first [_moving] of them raised by [raised].
  final List<String> svgs;
  final Rect box;
  final int moving;
  final Animation<double>? raised;
  final TextStyle words;

  _ArtPainter(
    BuildContext context,
    this.svgs,
    this.box, {
    this.moving = 0,
    this.raised,
  }) : words = context.tokens.bodyFont.style(
         fontWeight: context.tokens.weight.heavy,
       ),
       super(repaint: raised);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(-box.left, -box.top);
    for (final (i, svg) in svgs.indexed) {
      canvas.save();
      if (i < moving) canvas.translate(0, -(raised?.value ?? 0));
      Drawing(svg).paint(canvas, words);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.svgs != svgs || old.box != box;
}

/// Someone pressing [thing] overhead, over and over.
class Lifter extends StatefulWidget {
  final Thing thing;
  const Lifter(this.thing, {super.key});

  @override
  State<Lifter> createState() => _LifterState();
}

class _LifterState extends State<Lifter> with SingleTickerProviderStateMixin {
  late final _press = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  late final _raised = _press.drive(
    Tween(begin: 0.0, end: 14.0).chain(CurveTween(curve: Curves.easeInOut)),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _press.stop();
    } else if (!_press.isAnimating) {
      _press.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.tokens.posters;
    final ground = widget.thing.ground(p);
    final box = const Rect.fromLTRB(-2, -104, 344, 342);
    return RepaintBoundary(
      child: FittedBox(
        child: CustomPaint(
          size: box.size,
          painter: _ArtPainter(
            context,
            [
              hugedThings[widget.thing.name]!,
              hugedArms,
              ground == p.black
                  ? hugedLifterOnDark
                  : ground == p.orange
                  ? hugedLifterOnOrange
                  : hugedLifter,
            ],
            box,
            moving: 2,
            raised: _raised,
          ),
        ),
      ),
    );
  }
}

/// [child] coming up into place, [order]th of what is on the page.
class Rise extends StatefulWidget {
  /// How long until all of any page is in its place.
  static final Duration settled = _RiseState._takes + _RiseState._each * 7;

  final int order;
  final Widget child;
  const Rise(this.order, {super.key, required this.child});

  @override
  State<Rise> createState() => _RiseState();
}

class _RiseState extends State<Rise> with SingleTickerProviderStateMixin {
  static const _each = Duration(milliseconds: 90);
  static const _takes = Duration(milliseconds: 480);

  late final _rise = AnimationController(
    vsync: this,
    duration: _takes + _each * widget.order,
  );
  late final _in = CurvedAnimation(
    parent: _rise,
    curve: Interval(
      (_each * widget.order).inMicroseconds /
          (_takes + _each * widget.order).inMicroseconds,
      1,
      curve: Curves.easeOutCubic,
    ),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _rise.value = 1;
    } else if (!_rise.isCompleted) {
      _rise.forward();
    }
  }

  @override
  void dispose() {
    _in.dispose();
    _rise.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _in,
    child: AnimatedBuilder(
      animation: _in,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, 28 * (1 - _in.value)),
        child: child,
      ),
      child: widget.child,
    ),
  );
}

/// The letters of [text] thrown about, as the wordmark's are on the
/// website: tilted and hopping, each its own way.
class Jumbled extends StatelessWidget {
  final String text;
  final TextStyle style;
  final int seed;
  const Jumbled(this.text, {super.key, required this.style, this.seed = 3});

  /// Each letter of [text], how far down it hops (in its own size) and how
  /// far round it is.
  static Iterable<(String, double, double)> _thrown(String text, int seed) {
    final rng = math.Random(seed);
    double either(double least, double most) =>
        (rng.nextBool() ? 1 : -1) * (least + rng.nextDouble() * (most - least));
    return [
      for (final letter in text.split(''))
        (letter, either(0.01, 0.05), either(2.5, 6.5) * math.pi / 180),
    ];
  }

  /// The same drawn on [canvas], its middle at [at].
  static void paint(
    Canvas canvas,
    String text,
    TextStyle style,
    Offset at, {
    int seed = 3,
  }) {
    final letters = [
      for (final (letter, hop, turn) in _thrown(text, seed))
        (
          TextPainter(
            text: TextSpan(text: letter, style: style),
            textDirection: TextDirection.ltr,
          )..layout(),
          hop * style.fontSize!,
          turn,
        ),
    ];
    var x = at.dx - letters.fold(0.0, (w, l) => w + l.$1.width) / 2;
    for (final (letter, hop, turn) in letters) {
      canvas
        ..save()
        ..translate(x + letter.width / 2, at.dy + hop)
        ..rotate(turn);
      letter.paint(canvas, Offset(-letter.width / 2, -letter.height / 2));
      canvas.restore();
      x += letter.width;
      letter.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = style.fontSize!;
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (letter, hop, turn) in _thrown(text, seed))
              Transform.translate(
                offset: Offset(0, hop * size),
                child: Transform.rotate(
                  angle: turn,
                  child: Text(letter, style: style),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
