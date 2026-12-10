// Seeds progressive workouts, opens Lifts, taps an exercise to open the
// per-lift detail view: the latest set and the estimated max over the
// trend, then its log, one row per session.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/logic/clock.dart';

import 'support/scenario.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('progress — exercise detail drill-down', (tester) async {
    final s = Scenario(binding, tester, 'exercise_detail');
    final username = 'exdet_${Clock.nowMs()}';

    await s.launch();
    await s.signIn(username);

    // Seed 5 climbing Squat sessions so the trend + est-1RM have data.
    final api = await s.api.login(username);
    // One phone's history, recorded offline and synced once.
    await api.offline(() async {
      for (var i = 0; i < 5; i++) {
        await api.doWorkout('Workout ${i + 1}', [
          MapEntry('squat', 45 + i * 5.0),
          MapEntry('bench_press', 45 + i * 2.5),
        ]);
      }
    });
    s.note('Seeded 5 progressive workouts', kind: 'api');
    await s.waitForAppToCatchUp(api);

    await s.openMenu();
    await s.tapText(copy.menu.lifts);
    await s.mustSee('Squat', seconds: 10);
    await s.shot('Lifts table');

    // Open the Squat detail: the latest set beside the estimated max.
    await s.tapText('Squat');
    await s.mustSee(copy.exercise.estimatedMax, seconds: 6);
    s.expectVisible(copy.exercise.heaviestLastTime);
    await s.shot('Squat detail — the max and its trend');

    // Its log: one row per seeded session, newest first.
    await s.tap(find.byKey(const Key('exercise-log')));
    expect(
      await s.waitFor(
        find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('log-session-'),
        ),
      ),
      isTrue,
      reason: 'the log opens on its sessions',
    );
    expect(
      find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('log-session-'),
      ),
      findsNWidgets(5),
      reason: 'every seeded session has its row in the log',
    );
    await s.shot('Squat log — every session');

    s.note('String detail drill-down verified', kind: 'assert');
    await s.report();
  });
}
