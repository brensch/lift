// Scenario: the full workout lifecycle — onboard, start the proposed workout,
// log a set, then End workout through the confirm dialog and land on the
// summary. Ending a workout is what drives progression, so this exercises the
// whole loop.

import 'package:schlift/gen/copy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:schlift/logic/clock.dart';

import 'support/scenario.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('solo — start, log a set, and finish the workout', (
    tester,
  ) async {
    final s = Scenario(binding, tester, 'solo_workout_finish');

    await s.run(() async {
      await s.launch();
      await s.devLogin('e2e_finish_${Clock.nowMs()}');
      await s.completeOnboarding();

      // Home → live workout; a tap starts the first set (a calibration
      // rung), a tap logs it in full, and the banner's question is answered
      // Hard: the ramp ends and the working sets follow.
      await s.startWorkoutFromHome();
      await s.liftSet();
      expect(s.questionShowing, isFalse, reason: 'the question is answered');
      await s.settle(seconds: 2);
      await s.shot('One set logged, mid-workout');

      // End the workout on the save page (the link under the list).
      await s.tapText(copy.workout.endWorkout);
      await s.mustSee(copy.saveWorkout.title, seconds: 6);
      await s.shot('Save-workout page');
      await s.rateWorkout();
      await s.tap(find.text(copy.saveWorkout.save).last);

      // Land on the workout summary.
      await s.mustSee(copy.summary.duration, seconds: 15);
      await s.shot(
        'Session snapshot',
        note: 'Workout ended; the time split bar, then the totals line.',
      );
      // The time and where it went, then the totals in a line.
      for (final label in [copy.summary.duration, copy.workout.lifting]) {
        expect(
          s.isVisible(label),
          isTrue,
          reason: 'the summary should show $label',
        );
      }
      expect(
        find.textContaining('${copy.summary.total} ').evaluate(),
        isNotEmpty,
        reason: 'the summary should show the totals line',
      );

      s.note(
        'Full workout lifecycle verified',
        detail: 'onboard → start → a set on its circle → end → summary',
        kind: 'assert',
      );
    });
  });
}
