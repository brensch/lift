import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/screens/workout/rep_fill.dart';

void main() {
  testWidgets('it is full from the bottom up', (tester) async {
    Future<Rect> at(double fill) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: RepFill(
              fill: fill,
              empty: const SizedBox.square(dimension: 100),
              full: const SizedBox.square(dimension: 100),
            ),
          ),
        ),
      );
      final clip = tester.widget<ClipRect>(find.byType(ClipRect));
      return clip.clipper!.getClip(const Size(100, 100));
    }

    expect(await at(0.25), const Rect.fromLTRB(0, 75, 100, 100));
    expect(await at(0), const Rect.fromLTRB(0, 100, 100, 100));
    expect(await at(1), const Rect.fromLTRB(0, 0, 100, 100));
  });
}
