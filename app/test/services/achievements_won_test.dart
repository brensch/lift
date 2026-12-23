/// Achievements as they are won: a workout's summary has its own at once,
/// from this phone, and one won outside a workout is said over the app.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/group.pb.dart';
import 'package:schlift/screens/completed_workout_screen.dart';
import 'package:schlift/services/toast.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/gym_bro/achievement_won.dart';
import 'package:schlift/widgets/gym_bro/plate.dart';

import '../support/provider_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the first workout wins its achievement on its summary', () async {
    final h = await ProviderHarness.boot();
    addTearDown(h.dispose);
    await h.start(['squat']);
    final id = h.provider.workout!.id;
    final set = h.provider.proposedSets.first;
    await h.provider.completeSet(set.id, 10, 20);
    expect((await loadCompletedWorkout(h.service, id)).achievements, isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await h.provider.endWorkout(fireEndedCallback: false);
    final won = (await loadCompletedWorkout(h.service, id)).achievements;
    expect(won.map((a) => a.key), contains('n00b'));
    expect(won.every((a) => a.workoutId == id), isTrue);
  });

  testWidgets('one won outside a workout is said over the app', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        scaffoldMessengerKey: appMessengerKey,
        home: const Scaffold(),
      ),
    );
    showAchievementWon(Achievement(key: 'from_a_later_version'));
    showAchievementWon(Achievement(key: 'picky'));
    await tester.pumpAndSettle();
    final c = copy.achievements;
    expect(find.text(c.won), findsOneWidget);
    expect(find.text(c.picky.name), findsOneWidget);
    expect(find.text(c.picky.said), findsOneWidget);
    expect(find.byType(AchievementPlate), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
