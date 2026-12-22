import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/body/body_figure.dart';

/// The silhouette as a path at [size], filled even-odd as it is painted.
Path _silhouette(BodyChart chart, Size size) {
  final path = Path()..fillType = PathFillType.evenOdd;
  for (final o in chart.regions['']!) {
    for (var i = 0; i + 1 < o.length; i += 2) {
      final p = Offset(o[i] * size.width, o[i + 1] * size.height);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
  }
  return path;
}

void main() {
  for (final (name, chart) in [
    ('men', BodyChart.male),
    ('women', BodyChart.female),
  ]) {
    test("the emoji's box on the $name's chart is inside the head", () {
      final size = Size(1000 * chart.aspect, 1000);
      final body = _silhouette(chart, size);
      final face = Rect.fromLTRB(
        chart.face.left * size.width,
        chart.face.top * size.height,
        chart.face.right * size.width,
        chart.face.bottom * size.height,
      );
      for (final corner in [
        face.topLeft,
        face.topRight,
        face.bottomLeft,
        face.bottomRight,
        face.center,
      ]) {
        expect(body.contains(corner), isTrue, reason: '$corner');
      }
      // On the front, which is the chart's left half.
      expect(face.right, lessThan(size.width / 2));
    });
  }

  testWidgets('the body draws an emoji on its face', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const SizedBox(
          height: 300,
          child: BodyFigure(volume: [], recovery: [], face: '🦆'),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
