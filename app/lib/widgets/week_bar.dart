import 'package:material_ui/material_ui.dart';

import '../figure/figure_ink.dart' show figureInk;
import '../theme/theme_spec.dart';

/// How much of something is done, 0 to 1, as a thin bar across its room:
/// striped, as on the figure, while it still recovers.
class WeekBar extends StatelessWidget {
  final double share;
  final bool striped;

  const WeekBar({super.key, required this.share, this.striped = false});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox(
      height: 7,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: t.surfaceHigh,
              borderRadius: t.brXs,
            ),
          ),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: share.clamp(0.0, 1.0),
            child: ClipRRect(
              borderRadius: t.brXs,
              child: striped ? const Stripes() : ColoredBox(color: t.primary),
            ),
          ),
        ],
      ),
    );
  }
}

/// The figure's stripes for what still recovers, filling their room.
class Stripes extends StatelessWidget {
  const Stripes({super.key});

  @override
  Widget build(BuildContext context) {
    final ink = figureInk(context);
    return CustomPaint(
      painter: _StripesPainter(
        ink.most,
        Color.lerp(ink.most, ink.paper, 0.78)!,
      ),
    );
  }
}

/// A piece of them, before the words that say what they are.
class StripeKey extends StatelessWidget {
  const StripeKey({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 18,
    height: 12,
    child: ClipRRect(borderRadius: context.tokens.brXs, child: const Stripes()),
  );
}

class _StripesPainter extends CustomPainter {
  final Color line;
  final Color between;

  const _StripesPainter(this.line, this.between);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = between);
    final paint = Paint()
      ..color = line
      ..strokeWidth = 3.4;
    final h = size.height;
    for (var x = -h; x < size.width + h; x += 7.8) {
      canvas.drawLine(Offset(x - 2, h + 2), Offset(x + h + 2, -2), paint);
    }
  }

  @override
  bool shouldRepaint(_StripesPainter old) =>
      old.line != line || old.between != between;
}
