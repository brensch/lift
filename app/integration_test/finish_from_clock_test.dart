// Finished from the clock page: the clock is one of the workout's pages,
// and it closes with the workout. Leaving the summary goes home, not back
// to a clock of a workout that is over.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:schlift/gen/copy.dart';
import 'package:schlift/logic/clock.dart';
import 'package:schlift/theme/app_icons.dart';
import 'support/scenario.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('workout — finished from the clock, the summary leads home', (
    tester,
  ) async {
    final s = Scenario(binding, tester, 'finish_from_clock');
    final username = 'clock_${Clock.nowMs()}';

    await s.run(() async {
      await s.launch();
      await s.signIn(username);

      await s.startWorkoutFromHome();
      await s.completeAllWorkingSetsInApp();
      await s.tap(
        find.byTooltip(copy.clockPage.title),
        shot: 'The clock, every set done',
      );

      await s.endWorkoutAndWaitForSummary();
      await s.shot('Summary, over the clock');

      await s.tap(find.byIcon(AppIcons.back), shot: 'Left the summary');
      expect(
        find.text(copy.clockPage.title),
        findsNothing,
        reason: 'the clock closed with the workout',
      );
      expect(s.workout.hasActiveWorkout, isFalse);
      expect(s.workout.workout, isNull, reason: 'home, the workout put away');
      s.note('Home, no clock left behind', kind: 'assert');
    });
  });
}
