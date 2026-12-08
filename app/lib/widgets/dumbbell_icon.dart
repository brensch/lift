/// A dumbbell as one plate on each end of a short bar, outlined as the
/// Phosphor icons are: the mark beside a workout's totals.
library;

import 'package:material_ui/material_ui.dart';

class DumbbellIcon extends StatelessWidget {
  final double size;
  final Color color;

  const DumbbellIcon({super.key, required this.size, required this.color});

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _Dumbbell(color)),
  );
}

class _Dumbbell extends CustomPainter {
  final Color color;
  _Dumbbell(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    // Phosphor's regular weight: a sixteenth of the icon.
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s / 16
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final mid = s / 2;
    final plateW = s * 0.22;
    final plateH = s * 0.62;
    final radius = Radius.circular(s * 0.07);
    for (final left in [s * 0.12, s * 0.88 - plateW]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, mid - plateH / 2, plateW, plateH),
          radius,
        ),
        stroke,
      );
    }
    // The bar between the plates, and a stub past each.
    canvas
      ..drawLine(Offset(s * 0.34, mid), Offset(s * 0.66, mid), stroke)
      ..drawLine(Offset(s * 0.03, mid), Offset(s * 0.12, mid), stroke)
      ..drawLine(Offset(s * 0.88, mid), Offset(s * 0.97, mid), stroke);
  }

  @override
  bool shouldRepaint(_Dumbbell old) => old.color != color;
}
