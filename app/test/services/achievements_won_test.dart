/// Achievements as they are won: a workout's summary has its own at once,
/// from this phone, and one won outside a workout is said over the app.
library;

import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/group.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/providers/settings_provider.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/screens/achievements_screen.dart';
import 'package:schlift/screens/completed_workout_screen.dart';
import 'package:schlift/services/account_sync.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/toast.dart';
import 'package:schlift/share/share_screen.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/gym_bro/achievement_pictures.dart';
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

  testWidgets('one on the summary opens the share page on it', (tester) async {
    tester.view.physicalSize = const Size(824, 1830);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    late ProviderHarness h;
    late CompletedWorkoutData data;
    await tester.runAsync(() async {
      h = await ProviderHarness.boot();
      await h.start(['squat']);
      final id = h.provider.workout!.id;
      await h.provider.completeSet(h.provider.proposedSets.first.id, 10, 45);
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await h.provider.endWorkout(fireEndedCallback: false);
      data = await loadCompletedWorkout(h.service, id);
    });
    addTearDown(h.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsProvider>.value(value: h.settings),
          ChangeNotifierProvider<WorkoutProvider>.value(value: h.provider),
          ChangeNotifierProvider(
            create: (_) => AccountSync(GrpcClient(host: '127.0.0.1', port: 1)),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          home: CompletedWorkoutScreen(
            workoutId: data.response.workout.id,
            loaded: (
              response: data.response,
              heartRate: data.heartRate,
              partners: data.partners,
              achievements: [
                Achievement(key: 'n00b'),
                Achievement(key: 'nice'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(copy.achievements.nice.name).first);
    await tester.pumpAndSettle();
    expect(
      tester.widget<ShareScreen>(find.byType(ShareScreen)).achievement,
      'nice',
    );
  });

  testWidgets('every achievement is listed at a phone\'s width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(824, 30000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: AchievementsScreen(
          user: User(id: 'b', name: 'Bob'),
          achievements: [
            for (final key in achievementPictures.keys)
              Achievement(key: key, have: 1, need: 2),
            Achievement(),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byType(AchievementPlate),
      findsNWidgets(achievementPictures.length + 1),
    );
  });

  testWidgets('one earned opens its picture large', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: AchievementsScreen(
          user: User(id: 'b', name: 'Bob'),
          achievements: [
            Achievement(key: 'moon', have: 1, need: 2),
            Achievement(key: 'picky', earnedAtMs: Int64(1)),
          ],
        ),
      ),
    );
    final c = copy.achievements;
    // What each takes is listed; what is said of one, once it is earned.
    expect(find.text(c.moon.body), findsOneWidget);
    expect(find.text(c.moon.said), findsNothing);
    expect(find.text(c.picky.body), findsOneWidget);
    expect(find.text(c.picky.said), findsOneWidget);
    await tester.tap(find.text(c.moon.name));
    await tester.pumpAndSettle();
    expect(find.byType(AchievementScreen), findsNothing);
    await tester.tap(find.text(c.picky.name));
    await tester.pumpAndSettle();
    expect(find.byType(AchievementScreen), findsOneWidget);
    expect(
      tester.getSize(find.byType(AchievementPlate)).width,
      greaterThan(300),
    );
  });
}
