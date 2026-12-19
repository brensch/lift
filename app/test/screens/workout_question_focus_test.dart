import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/workout/v1/wearable.pbenum.dart';
import 'package:schlift/providers/settings_provider.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/screens/workout/exercise_section.dart';
import 'package:schlift/screens/workout/workout_screen.dart';
import 'package:schlift/theme/app_theme.dart';

import '../support/provider_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the lift being asked Easy or Hard stays the one in hand', (
    tester,
  ) async {
    final h = (await tester.runAsync(ProviderHarness.boot))!;
    addTearDown(h.dispose);
    final p = h.provider;
    // Neither ever done: both ramp.
    await tester.runAsync(() => h.start(['deadlift', 'overhead_press']));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<WorkoutProvider>.value(value: p),
          ChangeNotifierProvider<SettingsProvider>.value(value: h.settings),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          home: const Scaffold(body: WorkoutScreen()),
        ),
      ),
    );
    List<String> inHand() => [
      for (final s in tester.widgetList<ExerciseSection>(
        find.byType(ExerciseSection),
      ))
        if (s.focused) s.blocks.first.exercise,
    ];

    final first = p.doneTargetSet!;
    expect(first.exercise, 'deadlift');
    await tester.runAsync(
      () => p.completeSet(first.id, first.targetReps, first.targetWeight),
    );
    await tester.pump();
    expect(p.questionSetId, first.id);
    expect(p.doneTargetSet?.exercise, 'overhead_press', reason: 'up next');
    expect(inHand(), ['deadlift']);

    await tester.runAsync(
      () => p.answerQuick(first.id, QuickAnswer.QUICK_ANSWER_EASY),
    );
    await tester.pump();
    expect(p.questionSetId, isEmpty);
    expect(inHand(), [p.doneTargetSet!.exercise]);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });
}
