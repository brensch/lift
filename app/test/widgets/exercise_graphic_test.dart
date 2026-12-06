import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/theme/schlift_spec.dart';
import 'package:schlift/widgets/exercise_graphic.dart';

/// The drawing moves, unless the phone asks for no animation: then it holds
/// still, so the app can settle (and a test or UI dump sees it idle).
void main() {
  Future<void> pump(WidgetTester tester, {required bool still}) =>
      tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(schliftSpec),
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: still),
            child: const Scaffold(
              body: ExerciseGraphic(exercise: 'bench_press', size: 80),
            ),
          ),
        ),
      );

  testWidgets('with animation asked away, it holds still', (tester) async {
    await pump(tester, still: true);
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('otherwise it keeps moving', (tester) async {
    await pump(tester, still: false);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
