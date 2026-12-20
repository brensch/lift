import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/theme/app_theme.dart';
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
      theme: AppTheme.theme,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: Scaffold(body: LiftGuide(exercise: exercise, size: 80)),
      ),
    ),
  );

  bool ticking(WidgetTester tester) => tester
      .widget<TickerMode>(
        find
            .ancestor(of: find.byType(Image), matching: find.byType(TickerMode))
            .first,
      )
      .enabled;

  testWidgets('a guide holds still with animation asked away', (tester) async {
    await pump(tester, 'squat', still: true);
    expect(
      find.image(const AssetImage('assets/guides/squat/guide.webp')),
      findsOneWidget,
    );
    expect(ticking(tester), isFalse);
  });

  testWidgets('otherwise it plays', (tester) async {
    await pump(tester, 'bench_press', still: false);
    expect(ticking(tester), isTrue);
  });

  testWidgets('a lift without a guide shows nothing', (tester) async {
    await pump(tester, 'zercher_squat', still: false);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('form cues on lines of their own are numbered', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const LiftSteps('Brace.\nSit down.', style: TextStyle()),
      ),
    );
    expect(find.text('1.'), findsOneWidget);
    expect(find.text('2.'), findsOneWidget);
    expect(find.text('Sit down.'), findsOneWidget);
  });
}
