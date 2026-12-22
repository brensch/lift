import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/group.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/history_filter.dart';
import 'package:schlift/screens/history_filter_screen.dart';
import 'package:schlift/screens/history_screen.dart';
import 'package:schlift/services/account_sync.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/workout_service.dart';
import 'package:schlift/theme/app_theme.dart';

import '../support/provider_harness.dart';

/// History narrowed by who you trained with, the workout and the lifts:
/// a chip for each filter on, the picker to add them, and a page opened
/// already filtered.
void main() {
  final laderino = User(id: 'u-lad', name: 'laderino');
  final sam = User(id: 'u-sam', name: 'sam');

  WorkoutWithSummary workout(
    String id,
    String name,
    int daysAgo,
    List<String> lifts, {
    String sessionId = '',
  }) {
    final start = DateTime.now().millisecondsSinceEpoch - daysAgo * 86400000;
    return WorkoutWithSummary(
      workout: Workout(
        id: id,
        name: name,
        templateId: name.toLowerCase(),
        sessionId: sessionId,
        startedAtMs: Int64(start),
        endedAtMs: Int64(start + 3600000),
      ),
      summary: WorkoutSummary(
        exercises: [for (final l in lifts) ExerciseSummary(exercise: l)],
      ),
    );
  }

  final loaded = HistoryLoaded(
    [
      workout('w1', 'Push', 2, ['bench_press', 'squat'], sessionId: 's1'),
      workout('w2', 'Legs', 3, ['squat'], sessionId: 's2'),
      workout('w3', 'Push', 10, ['bench_press']),
    ],
    [
      SessionRoster(sessionId: 's1', partners: [laderino, sam]),
      SessionRoster(sessionId: 's2', partners: [laderino]),
    ],
  );

  /// History in a page of its own, opened from a button on the page under
  /// it.
  Future<void> boot(
    WidgetTester tester, {
    HistoryFilter? filter,
    HistoryLoaded? shown,
  }) async {
    final grpc = GrpcClient(host: '127.0.0.1', port: 1);
    final h = (await tester.runAsync(ProviderHarness.boot))!;
    addTearDown(h.dispose);
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<WorkoutServiceWrapper>.value(value: h.service),
          Provider<GrpcClient>.value(value: grpc),
          ChangeNotifierProvider.value(value: h.settings),
          ChangeNotifierProvider(create: (_) => AccountSync(grpc)),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                key: const ValueKey('home'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        HistoryScreen(loaded: shown ?? loaded, filter: filter),
                  ),
                ),
                child: const Text('home'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('home')));
    await tester.pumpAndSettle();
  }

  /// A gym bro's chip on History reads their name.
  String withName(String name) => name;

  void expectRows(WidgetTester tester, {required int push, required int legs}) {
    expect(find.text('Push'), findsNWidgets(push));
    expect(find.text('Legs'), findsNWidgets(legs));
  }

  testWidgets('no filter shows every workout, and only the button', (
    tester,
  ) async {
    await boot(tester);
    expectRows(tester, push: 2, legs: 1);
    expect(find.byKey(const ValueKey('history-filter')), findsOneWidget);
    expect(
      find.byWidgetPredicate((w) => '${w.key}'.contains('history-chip-')),
      findsNothing,
    );
  });

  testWidgets('a person picked is a chip; tapping it takes it off', (
    tester,
  ) async {
    await boot(tester);
    await tester.tap(find.byKey(const ValueKey('history-filter')));
    await tester.pumpAndSettle();
    expect(find.text(copy.history.gymBros), findsOneWidget);
    expect(find.text(copy.history.workoutNames), findsOneWidget);
    expect(find.text(copy.history.exercises), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('history-pick-person-u-lad')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('history-filter-show')));
    await tester.pumpAndSettle();

    expect(find.text(withName('laderino')), findsOneWidget);
    expectRows(tester, push: 1, legs: 1);

    await tester.tap(find.byKey(const ValueKey('history-chip-person-u-lad')));
    await tester.pumpAndSettle();
    expect(find.text(withName('laderino')), findsNothing);
    expectRows(tester, push: 2, legs: 1);
  });

  testWidgets('a person and a workout together narrow to what has both', (
    tester,
  ) async {
    await boot(tester);
    await tester.tap(find.byKey(const ValueKey('history-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('history-pick-person-u-sam')));
    await tester.tap(find.byKey(const ValueKey('history-pick-workout-legs')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('history-filter-show')));
    await tester.pumpAndSettle();
    expect(find.text(copy.history.noneMatch), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('history-chip-workout-legs')));
    await tester.pumpAndSettle();
    expectRows(tester, push: 1, legs: 0);
  });

  testWidgets('opened filtered to a person: their chip, their workouts, '
      'editable, and Back goes back', (tester) async {
    await boot(tester, filter: HistoryFilter.trainedWith('u-lad'));
    expect(find.text(withName('laderino')), findsOneWidget);
    expectRows(tester, push: 1, legs: 1);

    await tester.tap(find.byKey(const ValueKey('history-filter')));
    await tester.pumpAndSettle();
    final ticked = tester.widget<HistoryFilterChip>(
      find.byKey(const ValueKey('history-pick-person-u-lad')),
    );
    expect(ticked.selected, isTrue);
    await tester.tap(find.byKey(const ValueKey('history-pick-person-u-lad')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('history-filter-show')));
    await tester.pumpAndSettle();
    expectRows(tester, push: 2, legs: 1);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home')), findsOneWidget);
    expect(find.byType(HistoryScreen), findsNothing);
  });

  testWidgets('opened for someone with no finished workout: still their name', (
    tester,
  ) async {
    await boot(
      tester,
      filter: HistoryFilter.trainedWith('u-new'),
      shown: HistoryLoaded(
        loaded.workouts,
        loaded.rosters,
        people: [User(id: 'u-new', name: 'ladish')],
      ),
    );
    expect(find.textContaining('ladish'), findsOneWidget);
    expect(find.textContaining(copy.history.someone), findsNothing);
  });
}
