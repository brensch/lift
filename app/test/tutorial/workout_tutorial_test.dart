import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/clock.dart';
import 'package:schlift/logic/session_state.dart';
import 'package:schlift/logic/workout_timers.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/settings_provider.dart';
import 'package:schlift/screens/workout/note_page.dart';
import 'package:schlift/screens/workout/workout_clock_page.dart';
import 'package:schlift/screens/workout/workout_pages.dart';
import 'package:schlift/screens/workout_tutorial_screen.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/tutorial/tutorial_card.dart';
import 'package:schlift/tutorial/tutorial_target.dart';
import 'package:schlift/tutorial/workout_labels.dart';
import 'package:schlift/widgets/workout_bar/workout_bar_frame.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/provider_harness.dart';

/// The workout tutorial played from start to end on the real core, each step
/// by doing what its card asks.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderHarness h;

  setUp(() async => h = await ProviderHarness.boot());
  tearDown(() => h.dispose());

  final c = copy.workoutTutorial;

  /// The core answers on real time, the page moves on the test's: a little
  /// of each until [done].
  Future<void> until(
    WidgetTester tester,
    bool Function() done, {
    String? what,
  }) async {
    for (var i = 0; i < 200; i++) {
      if (done()) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    fail('never: ${what ?? 'done'}');
  }

  var shot = 0;
  var size0 = '';

  /// The card saying [words], shown.
  Future<void> says(WidgetTester tester, String words) async {
    await until(
      tester,
      () => find.text(words).hitTestable().evaluate().isNotEmpty,
      what: words,
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    shot++;
    if (autoUpdateGoldenFiles) {
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/workout_tutorial_${size0}_${'$shot'.padLeft(2, '0')}.png',
        ),
      );
    }
  }

  Finder target(String id) =>
      find.byWidgetPredicate((w) => w is TutorialTarget && w.id == id);

  Future<void> open(WidgetTester tester, {Size size = const Size(412, 892)}) {
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final grpc = GrpcClient(host: '127.0.0.1', port: 1);
    return tester
        .pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<SettingsProvider>.value(value: h.settings),
              ChangeNotifierProvider(
                create: (_) => AuthProvider(
                  authService: AuthService(grpcClient: grpc),
                  grpcClient: grpc,
                ),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.theme,
              home: const Scaffold(body: Text('the real workout')),
            ),
          ),
        )
        .then((_) async {
          await tester.runAsync(() async {
            unawaited(openWorkoutTutorial(tester.element(find.byType(Text))));
          });
          await until(
            tester,
            () => find.byType(WorkoutTutorialScreen).evaluate().isNotEmpty,
            what: 'the tutorial open',
          );
        });
  }

  for (final (name, size) in [
    ('a phone', const Size(412, 892)),
    ('a small phone', const Size(360, 640)),
  ]) {
    testWidgets('from start to end on $name', (tester) async {
      shot = 0;
      size0 = name.contains('small') ? 'small' : 'phone';
      final buzzes = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          buzzes.add(call.method);
          return null;
        },
      );
      final real = WorkoutTimers.instance.addStopwatch('the real workout');
      addTearDown(() => WorkoutTimers.instance.keepOnly(null));
      await open(tester, size: size);
      expect(workoutBarAway.value, isTrue);
      final wp = tester
          .widget<WorkoutTutorialScreen>(find.byType(WorkoutTutorialScreen))
          .sandbox
          .workouts;

      // The workout it shows.
      await says(tester, c.today);
      expect(
        [
          for (final b in wp.exerciseBlocks)
            (
              b.exercise,
              b.workingSets.length,
              b.workingSets.first.targetReps,
              b.workingSets.first.targetWeight,
            ),
        ],
        [('squat', 5, 5, 405.0), ('deadlift', 5, 5, 495.0)],
      );
      expect(wp.proposedSets.where((s) => s.warmup), isNotEmpty);
      expect(find.textContaining(c.squatNote), findsOneWidget);
      expect(wp.lastChange, isNull);
      expect(
        stateAt(wp.stateSnapshot, Clock.nowMs()),
        WorkoutState.WORKOUT_STATE_READY,
      );
      final set = wp.doneTargetSet!;
      expect(set.warmup, isFalse);

      // Nothing but the card is touched while it only explains.
      await tester.tapAt(tester.getCenter(target('workout_pencil_squat')));
      await tester.pump();
      for (final words in [
        c.labels.advice,
        c.labels.circles,
        c.labels.info,
        c.labels.edit,
        c.labels.drag,
      ]) {
        expect(find.text(words), findsOneWidget, reason: words);
      }
      expect(find.byType(WorkoutLabels), findsOneWidget);
      await tester.tap(find.text(c.todayButton));

      await says(tester, c.start.replaceAll('{weight}', '405'));
      expect(find.byType(WorkoutLabels), findsNothing);
      expect(wp.workout!.liftingSetId, isEmpty);
      await tester.tapAt(tester.getCenter(target('workout_circle')));
      await says(tester, c.finish);
      await tester.tapAt(tester.getCenter(target('workout_circle')));
      await says(tester, c.missed);
      expect(wp.askingReps, 5);
      // However long it is left, the ring stops short and the set stays.
      await tester.pump(const Duration(minutes: 1));
      final ring = tester.widget<CircularProgressIndicator>(
        find.descendant(
          of: target('workout_circle'),
          matching: find.byType(CircularProgressIndicator),
        ),
      );
      expect(ring.value, closeTo(0.12, 0.001));
      await tester.tapAt(tester.getCenter(target('workout_circle')));
      await says(tester, c.missedAgain);
      expect(wp.askingReps, 4);
      await tester.tapAt(tester.getCenter(target('workout_set_${set.id}')));

      // The longer rest is the programme's, and the clock says so.
      await says(tester, c.clock);
      final done = wp.completedSets.last;
      expect(done.actualReps, 3);
      expect((done.restUntilMs - done.endedAtMs).toInt(), 300000);
      expect(wp.askingSetId, isEmpty);
      await tester.tapAt(tester.getCenter(target('workout_clock_button')));
      await says(tester, c.clocks);
      expect(find.byType(WorkoutClockPage), findsOneWidget);
      final elapsed = (Clock.nowMs() - wp.workout!.startedAtMs.toInt()) ~/ 1000;
      final over =
          elapsed +
          wp.left!.seconds +
          wp.left!.gapSeconds -
          wp.workout!.plannedSeconds;
      expect(over, inInclusiveRange(60, 180), reason: 'longer than planned');
      await tester.tap(find.text(c.clocksButton));

      await says(tester, c.stopwatch);
      await tester.tapAt(tester.getCenter(target('clock_add_stopwatch')));
      await says(tester, c.delete);
      // Lit up where the row came to rest.
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 50));
      final shade = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((p) => p.painter)
          .whereType<SpotlightPainter>()
          .single;
      expect(
        shade.holes.single.outerRect,
        rectMoreOrLessEquals(tester.getRect(target('timer_row')), epsilon: 1),
      );
      await tester.tapAt(tester.getCenter(target('timer_delete')));

      await says(tester, c.note);
      expect(find.byType(WorkoutClockPage), findsNothing);
      // Only the sandbox's own went.
      expect(WorkoutTimers.instance.of('the real workout'), [real]);
      await tester.tapAt(tester.getCenter(target('workout_note')));
      await says(tester, c.submit);
      expect(find.byType(NotePage), findsOneWidget);
      await until(
        tester,
        () => find.text(c.noteText).evaluate().isNotEmpty,
        what: 'the note written',
      );
      await tester.pump();
      await tester.tapAt(tester.getCenter(target('note_submit')));

      await says(tester, c.log);
      final note = wp.workout!.notes.single;
      expect((note.text, note.setId, note.draft), (c.noteText, set.id, false));
      await tester.tapAt(tester.getCenter(target('workout_log_button')));
      await says(tester, c.logged);
      expect(find.byType(WorkoutLogPage), findsOneWidget);
      expect(find.text(c.noteText), findsOneWidget);
      expect(
        tester.getSize(target('log_list')).height,
        lessThan(size.height * 0.6),
        reason: 'only the rows are lit',
      );
      await tester.tap(find.text(c.loggedButton));

      await says(tester, c.motivation);
      expect(find.byType(WorkoutLogPage), findsNothing);
      await tester.tap(find.text(c.motivationButton));
      await says(tester, c.multiplayer);
      expect(
        stateAt(wp.stateSnapshot, Clock.nowMs()),
        WorkoutState.WORKOUT_STATE_RESTING,
      );
      await tester.tap(find.text(c.multiplayerButton));
      await says(tester, c.yapping);
      expect(
        stateAt(wp.stateSnapshot, Clock.nowMs()),
        WorkoutState.WORKOUT_STATE_YAPPING,
      );
      expect(find.text(copy.tutorial.skip), findsNothing);
      await tester.tap(find.text(c.yappingButton));
      await until(
        tester,
        () => find.byType(WorkoutTutorialScreen).evaluate().isEmpty,
        what: 'back at the real workout',
      );
      expect(find.text('the real workout'), findsOneWidget);
      expect(workoutBarAway.value, isFalse);
      await tester.pump(const Duration(seconds: 6));
    });
  }

  testWidgets('Skip leaves it', (tester) async {
    await open(tester);
    await says(tester, c.today);
    await tester.tap(find.text(copy.tutorial.skip));
    await until(
      tester,
      () => find.byType(WorkoutTutorialScreen).evaluate().isEmpty,
      what: 'back at the real workout',
    );
    expect(workoutBarAway.value, isFalse);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets("shown the first time an account opens a workout here, once", (
    tester,
  ) async {
    Future<bool> opens(Map<String, Object> prefs) async {
      SharedPreferences.setMockInitialValues({
        'liftSessionToken': 'token',
        'liftUserId': 'user-1',
        'liftUsername': 'lifter',
        ...prefs,
      });
      final grpc = GrpcClient(host: '127.0.0.1', port: 1);
      final auth = AuthProvider(
        authService: AuthService(grpcClient: grpc),
        grpcClient: grpc,
      );
      await tester.runAsync(auth.loadSession);
      await tester.pumpWidget(
        MultiProvider(
          key: UniqueKey(),
          providers: [
            ChangeNotifierProvider<SettingsProvider>.value(value: h.settings),
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ],
          child: MaterialApp(
            theme: AppTheme.theme,
            home: const Scaffold(body: Text('the real workout')),
          ),
        ),
      );
      final page = tester.element(find.text('the real workout'));
      var asked = false;
      await tester.runAsync(() async {
        unawaited(maybeShowWorkoutTutorial(page).then((_) => asked = true));
      });
      await until(
        tester,
        () => asked || find.byType(WorkoutTutorialScreen).evaluate().isNotEmpty,
      );
      final shown = find.byType(WorkoutTutorialScreen).evaluate().isNotEmpty;
      if (shown) {
        await says(tester, c.today);
        await tester.tap(find.text(copy.tutorial.skip));
        await until(tester, () => asked);
        await tester.pump(const Duration(seconds: 6));
        // Not a second time.
        asked = false;
        await tester.runAsync(() => maybeShowWorkoutTutorial(page));
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(WorkoutTutorialScreen), findsNothing);
      }
      return shown;
    }

    expect(await opens({}), isTrue);
    // Someone who had the app before the tutorial gets it too.
    expect(await opens({'first_workout_done_v1.user-1': true}), isTrue);
    expect(await opens({'workout_tutorial_seen_v1.user-1': true}), isFalse);
  });
}
