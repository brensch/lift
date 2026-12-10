// Seeds a few progressive workouts, then captures the Progress (graphs) and
// History screens so their design can be reviewed against real data.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:schlift/gen/copy.dart';
import 'package:schlift/logic/clock.dart';

import 'support/scenario.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('history + progress — populated views', (tester) async {
    final s = Scenario(binding, tester, 'history_graphs');
    final username = 'hist_${Clock.nowMs()}';

    await s.launch();
    await s.signIn(username);

    // Seed 5 sessions of Squat / Bench / Row climbing over time.
    final api = await s.api.login(username);
    // One phone's history, recorded offline and synced once.
    await api.offline(() async {
      for (var i = 0; i < 5; i++) {
        await api.doWorkout('Workout ${i + 1}', [
          MapEntry('squat', 45 + i * 5.0),
          MapEntry('bench_press', 45 + i * 2.5),
          MapEntry('barbell_row', 45 + i * 5.0),
        ]);
      }
    });
    s.note('Seeded 5 progressive workouts', kind: 'api');

    // Progress (graphs).
    await s.openMenu();
    await s.tapText(copy.menu.lifts);
    await s.quiet();
    await s.shot('Lifts screen', note: 'Every lift, one row each.');

    // History.
    await s.openMenu();
    await s.tapText('History');
    await s.quiet();
    await s.shot('History screen', note: 'Past workouts list.');

    await s.report();
  });
}
