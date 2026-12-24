/// Ending on the phone goes the watch's way: the save page records the end
/// (with how it went), then the app shell's onWorkoutEnded opens the
/// summary, which carries any template offer. Left without saving, its
/// note is kept as a draft.
/// Accepting an offer for an existing template changes only its lifts.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/weight_units.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/body_provider.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/screens/workout/save_workout_page.dart';

import '../support/provider_harness.dart';

void main() {
  late ProviderHarness h;
  late BodyProvider body;
  late AuthProvider auth;
  final navigator = GlobalKey<NavigatorState>();

  const squat = 'squat';
  const raise = 'lateral_raise';

  Future<void> boot(WidgetTester tester) async {
    await tester.runAsync(() async {
      h = await ProviderHarness.boot();
      await h.seedHistory({squat: (185, 5), raise: (20, 10)});
    });
    final grpc = GrpcClient(host: '127.0.0.1', port: 1);
    auth = AuthProvider(
      authService: AuthService(grpcClient: grpc),
      grpcClient: grpc,
    );
    body = BodyProvider(h.service, auth);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.settings),
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: body),
          ChangeNotifierProvider<WorkoutProvider>.value(value: h.provider),
        ],
        child: MaterialApp(
          navigatorKey: navigator,
          theme: AppTheme.theme,
          home: const Scaffold(body: SizedBox()),
        ),
      ),
    );
  }

  /// Pumps until [done]: the core answers on another thread, and the
  /// dialogs spin while it does, so pumpAndSettle would never settle.
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(done(), isTrue, reason: 'timed out');
  }

  tearDown(() => h.dispose());

  testWidgets(
    'Save opens the summary, and the workout under it moves on once it is in',
    (tester) async {
      await boot(tester);
      await tester.runAsync(() => h.start([raise]));
      final workoutId = h.provider.workout!.id;
      final opened = <(String, bool)>[];
      final summaryIn = Completer<void>();
      h.provider.onWorkoutEnded = (id) {
        opened.add((id, h.provider.isWorkoutEnded));
        return summaryIn.future;
      };
      var told = 0;
      h.provider.addListener(() => told++);

      var ended = false;
      h.provider.addListener(() => ended = h.provider.isWorkoutEnded);
      final at = DateTime.now().millisecondsSinceEpoch;
      unawaited(
        navigator.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => SaveWorkoutPage(endedAtMs: at),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Save waits for a rating.
      await tester.tap(find.text(copy.saveWorkout.rating4));
      await tester.pump();
      await tester.tap(find.text(copy.saveWorkout.save));
      await until(tester, () => opened.isNotEmpty);

      // Pushed over the workout as it was: nothing under it changes while
      // it slides in.
      expect(opened, [(workoutId, false)]);
      // Sliding in: the pages under the summary have not been told yet, so
      // none of them rebuilds in its transition.
      told = 0;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      expect(told, 0);
      expect(ended, isFalse);
      summaryIn.complete();
      await until(tester, () => ended);
      expect(told, greaterThan(0));
      expect(h.provider.isWorkoutEnded, isTrue);
      // Good: the fourth face, 3 of 0 to 4.
      expect(h.provider.workout!.rating, 3);
      expect(h.provider.workout!.endedAtMs.toInt(), at);
    },
  );

  testWidgets('Save asks about the programme first, and back stays', (
    tester,
  ) async {
    await boot(tester);
    await tester.runAsync(() async {
      await h.provider.keepOptions(setOptions: true, revertChanges: true);
      final saved = await h.provider.saveTemplate(
        WorkoutTemplate(name: 'Legs', exercises: [squat, raise]),
      );
      await h.provider.startWorkout('Legs', templateId: saved.id);
      await h.provider.saveLive([
        LiveEdit(
          adjust: LiftAsk(exercise: squat, all: SetAsk(repMs: 4000)),
        ),
      ]);
      final first = h.provider.proposedSets.firstWhere(
        (s) => s.exercise == squat && !s.warmup,
      );
      await h.provider.completeSet(
        first.id,
        first.targetReps,
        first.targetWeight,
      );
    });
    h.provider.onWorkoutEnded = (_) async {};
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) =>
              SaveWorkoutPage(endedAtMs: DateTime.now().millisecondsSinceEpoch),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(copy.saveWorkout.rating4));
    await tester.pump();
    bool asked() => find.text(copy.matchProgram.yes).evaluate().isNotEmpty;

    await tester.tap(find.text(copy.saveWorkout.save));
    await until(tester, asked);
    await tester.binding.handlePopRoute();
    await until(tester, () => !asked());
    expect(h.provider.isWorkoutEnded, isFalse);

    await tester.tap(find.text(copy.saveWorkout.save));
    await until(tester, asked);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text(copy.matchProgram.yes));
    await until(tester, () => h.provider.isWorkoutEnded);
    final legs = await tester.runAsync(() => legsOf(h));
    expect(legs!['lifts'][squat]['rep_seconds'], 4);
  });

  testWidgets('the weight box holds the latest, and Save records a new one', (
    tester,
  ) async {
    await boot(tester);
    await tester.runAsync(() => h.start([raise]));
    h.provider.onWorkoutEnded = (_) async {};
    final at = DateTime.now().millisecondsSinceEpoch;
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => SaveWorkoutPage(endedAtMs: at)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(copy.saveWorkout.rating4));
    await tester.pump();
    final box = find.widgetWithText(
      TextField,
      copy.saveWorkout.latestWeightAdd,
    );
    String shown() => tester.widget<TextField>(box).controller!.text;
    String inUnit(double kg) =>
        bodyWeightText(kg, h.settings.weightUnit).split(' ').first;
    expect(shown(), isEmpty);

    // Health's comes in while the page is open.
    await tester.runAsync(() => body.enter(82.5, atMs: at, toProfile: false));
    await tester.pumpAndSettle();
    expect(shown(), inUnit(82.5));

    // One being typed is never written over.
    await tester.enterText(box, inUnit(80));
    await tester.runAsync(() => body.enter(83, atMs: at + 1, toProfile: false));
    await tester.pump();
    expect(shown(), inUnit(80));

    await tester.tap(find.text(copy.saveWorkout.save));
    await until(tester, () => h.provider.isWorkoutEnded);
    expect(body.readings, hasLength(3));
    expect(body.kg, closeTo(80, 0.05));
  });

  testWidgets('Back from the save page keeps its note as a draft', (
    tester,
  ) async {
    await boot(tester);
    await tester.runAsync(() => h.start([raise]));
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) =>
              SaveWorkoutPage(endedAtMs: DateTime.now().millisecondsSinceEpoch),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Felt strong');
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    await until(tester, () => h.provider.workout!.notes.isNotEmpty);
    final note = h.provider.workout!.notes.single;
    expect((note.text, note.draft, note.setId), ('Felt strong', true, ''));
    expect(h.provider.isWorkoutEnded, isFalse);
  });
}
