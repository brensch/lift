import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/set_form.dart';
import 'package:schlift/services/toast.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/dialogs/sheet_stepper.dart';
import 'package:schlift/widgets/dialogs/weight_adjust_sheet.dart';

import '../support/provider_harness.dart';

/// A lift changed mid-workout, today or from now on, against the real core.
void main() {
  Future<ProviderHarness> boot(
    WidgetTester tester, {
    bool options = true,
    bool template = true,
  }) async {
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final h = (await tester.runAsync(() async {
      final h = await ProviderHarness.boot();
      await h.seedHistory({
        'squat': (185, 5),
        'bench_press': (135, 5),
        'barbell_row': (115, 5),
      });
      await h.provider.keepOptions(setOptions: options, revertChanges: options);
      await h.settings.load();
      final saved = await h.provider.saveTemplate(
        WorkoutTemplate(
          name: 'Legs',
          exercises: ['squat', 'bench_press', 'barbell_row'],
        ),
      );
      if (template) {
        await h.provider.startWorkout('Legs', templateId: saved.id);
      } else {
        await h.start(['squat', 'bench_press']);
      }
      return h;
    }))!;
    addTearDown(h.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.provider),
          ChangeNotifierProvider.value(value: h.settings),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          scaffoldMessengerKey: appMessengerKey,
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  TextButton(
                    onPressed: () => showWeightAdjustSheet(
                      context,
                      block: h.provider.exerciseBlocks.first,
                      provider: h.provider,
                    ),
                    child: const Text('open'),
                  ),
                  TextButton(
                    onPressed: () => addLifts(context, h.provider, ['chin_up']),
                    child: const Text('add'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return h;
  }

  /// The core answers on real time, outside the test's clock.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.tap(what);
    await settle(tester);
  }

  /// Undo, once the page has gone from over it.
  Future<void> undo(WidgetTester tester) async {
    for (
      var i = 0;
      i < 20 && find.byType(SnackBarAction).hitTestable().evaluate().isEmpty;
      i++
    ) {
      await settle(tester);
    }
    await tap(tester, find.byType(SnackBarAction));
  }

  Finder plus(String label) => find.descendant(
    of: find.ancestor(
      of: find.text(label),
      matching: find.byType(SheetStepper),
    ),
    matching: find.byType(StepButton),
  );

  List<ProposedSet> squats(ProviderHarness h) =>
      workingSetsOf(h.provider.proposedSets, 'squat');

  Future<Map<String, dynamic>> kept(
    WidgetTester tester,
    ProviderHarness h,
  ) async => (await tester.runAsync(() => legsOf(h)))!;

  testWidgets('a pace kept changes today and the programme, and comes back', (
    tester,
  ) async {
    final h = await boot(tester);
    await tap(tester, find.text('open'));
    expect(find.text(copy.adjustWeight.done), findsOneWidget);
    await tap(tester, plus(copy.setForm.pace).last);
    expect(find.text(copy.keep.today), findsOneWidget);
    expect(find.text(copy.keep.always), findsOneWidget);
    await tap(tester, find.text(copy.keep.always));
    expect(squats(h).every((s) => s.repMs == 4000), isTrue);
    expect((await kept(tester, h))['lifts']['squat']['rep_seconds'], 4);
    expect(
      find.text(
        copy.keep.changed
            .replaceAll('{exercise}', 'Squat')
            .replaceAll('{what}', copy.keep.whatPace),
      ),
      findsWidgets,
    );
    // Undone: the programme and today, as they were.
    await undo(tester);
    expect((await kept(tester, h))['lifts']?['squat'], isNull);
    expect(squats(h).every((s) => s.repMs == 0), isTrue);
  });

  testWidgets('just today leaves the programme alone', (tester) async {
    final h = await boot(tester);
    final before = await kept(tester, h);
    await tap(tester, find.text('open'));
    await tap(tester, plus(copy.adjustWeight.sets).last);
    final sets = squats(h).length;
    await tap(tester, find.text(copy.keep.today));
    expect(squats(h).length, sets + 1);
    expect(await kept(tester, h), before);
    // And comes back whole.
    await undo(tester);
    expect(squats(h).length, sets);
  });

  testWidgets('a change a set was done on since is not undone', (tester) async {
    final h = await boot(tester);
    final sets = squats(h).length;
    await tap(tester, find.text('open'));
    await tap(tester, plus(copy.adjustWeight.sets).last);
    await tap(tester, find.text(copy.keep.today));
    final added = squats(h).last;
    await tester.runAsync(
      () => h.provider.completeSet(
        added.id,
        added.targetReps,
        added.targetWeight,
      ),
    );
    await undo(tester);
    expect(squats(h).length, sets + 1);
    expect(find.text(copy.keep.undoRefused), findsOneWidget);
  });

  testWidgets('a weight that carries on by itself has one Save', (
    tester,
  ) async {
    await boot(tester);
    await tap(tester, find.text('open'));
    await tap(tester, find.text('+5'));
    expect(find.text(copy.keep.save), findsOneWidget);
    expect(find.text(copy.keep.always), findsNothing);
  });

  testWidgets('reps turn to seconds, and the last set to as many as they can', (
    tester,
  ) async {
    final h = await boot(tester);
    await tap(tester, find.text('open'));
    await tap(tester, find.text(copy.adjustWeight.amrapLast));
    await tap(tester, find.text(copy.keep.always));
    expect(squats(h).map((s) => s.role == SetRole.SET_ROLE_AMRAP).toList(), [
      for (final (i, _) in squats(h).indexed) i == squats(h).length - 1,
    ]);
    await tap(tester, find.text('open'));
    await tap(tester, find.text(copy.setForm.reps));
    expect(find.text(copy.setForm.seconds), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
    expect(find.text(copy.setForm.pace), findsNothing);
    await tap(tester, find.text(copy.keep.today));
    expect(
      squats(h).every((s) => s.measure == Measure.MEASURE_SECONDS),
      isTrue,
    );
  });

  testWidgets('a lift is added, and taken out, from now on', (tester) async {
    final h = await boot(tester);
    await tap(tester, find.text('add'));
    expect(
      find.text(copy.adjustWeight.addTitle.replaceAll('{exercise}', 'Chin-Up')),
      findsOneWidget,
    );
    await tap(tester, find.text(copy.keep.always));
    expect((await kept(tester, h))['exercises'], contains('chin_up'));
    expect(
      h.provider.exerciseBlocks.map((b) => b.exercise),
      contains('chin_up'),
    );
    await tap(tester, find.text('open'));
    await tap(tester, find.text(copy.adjustWeight.remove));
    await tap(tester, find.text(copy.keep.always).last);
    expect((await kept(tester, h))['exercises'], [
      'bench_press',
      'barbell_row',
      'chin_up',
    ]);
  });

  testWidgets('a workout of no template, or an older server, has only Save', (
    tester,
  ) async {
    for (final (options, template) in [(true, false), (false, true)]) {
      await boot(tester, options: options, template: template);
      await tap(tester, find.text('open'));
      expect(
        find.text(copy.setForm.pace),
        options ? findsOneWidget : findsNothing,
      );
      await tap(tester, plus(copy.adjustWeight.sets).last);
      expect(find.text(copy.keep.save), findsOneWidget);
      expect(find.text(copy.keep.always), findsNothing);
      await tap(tester, find.text(copy.keep.save));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a paced set tapped before a rep is not started after all', (
    tester,
  ) async {
    final h = await boot(tester);
    await tester.runAsync(() async {
      final set = squats(h).first;
      await h.provider.planSets([SetPlan(proposedSetId: set.id, repMs: 4000)]);
      const at = 1700000000000;
      await h.provider.startSet(set.id, startedAtMs: at);
      final started = h.provider.workout!.liftingStartedAtMs.toInt();
      expect(h.provider.workout!.liftingSetId, set.id);
      // Another start's tap changes nothing.
      await h.provider.takeStartBack(set.id, startedAtMs: started + 1);
      expect(h.provider.workout!.liftingSetId, set.id);
      await h.provider.takeStartBack(set.id, startedAtMs: started);
      expect(h.provider.workout!.liftingSetId, isEmpty);
      expect(
        squats(h).map((s) => s.id),
        contains(set.id),
        reason: 'still to do',
      );
    });
  });
}
