import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/widgets/lift_guide.dart';

/// A guide moves, unless the phone asks for no animation: then it holds
/// still, so the app can settle (and a test or UI dump sees it idle).
void main() {
  Future<void> pump(
    WidgetTester tester,
    String exercise, {
    required bool still,
  }) => tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: Scaffold(body: LiftGuide(exercise: exercise, size: 80)),
      ),
    ),
  );

  testWidgets('drawn frames hold still with animation asked away', (
    tester,
  ) async {
    await pump(tester, 'squat', still: true);
    await tester.pump(const Duration(seconds: 3));
    expect(
      find.image(const AssetImage('assets/guides/squat/1.webp')),
      findsOneWidget,
    );
  });

  testWidgets('otherwise they step through the rep', (tester) async {
    await pump(tester, 'squat', still: false);
    await tester.pump(const Duration(milliseconds: 750));
    expect(
      find.image(const AssetImage('assets/guides/squat/2.webp')),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('an animated guide stops its ticker', (tester) async {
    await pump(tester, 'bench_press', still: true);
    expect(
      tester
          .widget<TickerMode>(
            find
                .ancestor(
                  of: find.byType(Image),
                  matching: find.byType(TickerMode),
                )
                .first,
          )
          .enabled,
      isFalse,
    );
  });

  testWidgets('a lift without a guide shows nothing', (tester) async {
    await pump(tester, 'zercher_squat', still: false);
    expect(find.byType(Image), findsNothing);
  });
}
