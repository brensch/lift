import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/last_change.dart';
import 'package:schlift/logic/set_form.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/screens/workout/workout_panels.dart';
import 'package:schlift/services/toast.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/dialogs/match_program_dialog.dart';
import 'package:schlift/widgets/dialogs/sheet_stepper.dart';
import 'package:schlift/widgets/dialogs/weight_adjust_sheet.dart';

import '../support/provider_harness.dart';

/// A workout changed as it is lifted: today's only, the last change undone
/// from its row, and the programme matched to it as it is saved, against the
/// real core.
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
                  TextButton(
                    onPressed: () async {
                      final match = await h.provider.programMatch();
                      if (match == null || !context.mounted) return;
                      if (await askMatchProgram(context, match) ?? false) {
                        await h.provider.matchProgram();
                      }
                    },
                    child: const Text('match'),
                  ),
                  Consumer<WorkoutProvider>(
                    builder: (_, wp, _) => switch (wp.lastChange) {
                      final last? => UndoRow(last, onTap: wp.undoLastChange),
                      null => const Text('nothing to undo'),
                    },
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

  /// Waits for [what], which the core may take a while over on a busy
  /// machine.
  Future<void> appears(WidgetTester tester, Finder what) async {
    for (var i = 0; i < 60 && !tester.any(what); i++) {
      await settle(tester);
    }
    expect(what, findsOneWidget);
  }

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.tap(what);
    await settle(tester);
  }

  /// What the Undo row offers; null when it isn't there.
  String? offered(ProviderHarness h) => switch (h.provider.lastChange) {
    final last? => lastChangeWords(last),
    null => null,
  };

  Future<void> undo(WidgetTester tester) => tap(tester, find.byType(UndoRow));

  Future<void> save(WidgetTester tester) =>
      tap(tester, find.text(copy.liveEdit.save));

  /// Every set still to do, done as planned.
  Future<void> doAll(WidgetTester tester, ProviderHarness h) =>
      tester.runAsync(() async {
        for (final s in [...h.provider.proposedSets]) {
          if (s.warmup ||
              h.provider.completedSets.any((c) => c.proposedSetId == s.id)) {
            continue;
          }
          await h.provider.completeSet(s.id, s.targetReps, s.targetWeight);
        }
      });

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

  testWidgets('a change is for this workout, and is undone whole', (
    tester,
  ) async {
    final h = await boot(tester);
    final before = await kept(tester, h);
    final sets = squats(h).length;
    expect(find.text('nothing to undo'), findsOneWidget);
    await tap(tester, find.text('open'));
    expect(find.text(copy.adjustWeight.done), findsOneWidget);
    await tap(tester, plus(copy.setForm.pace).last);
    await tap(tester, plus(copy.adjustWeight.sets).last);
    await save(tester);
    expect(squats(h).every((s) => s.repMs == 4000), isTrue);
    expect(squats(h).length, sets + 1);
    expect(await kept(tester, h), before);
    expect(offered(h), 'Squat sets and pace');

    await undo(tester);
    expect(squats(h).length, sets);
    expect(squats(h).every((s) => s.repMs == 0), isTrue);
    expect(find.text('nothing to undo'), findsOneWidget);
  });

  testWidgets('undone, the change before it is next', (tester) async {
    final h = await boot(tester);
    await tap(tester, find.text('add'));
    await tap(tester, find.text(copy.adjustWeight.addConfirm));
    expect(offered(h), 'Chin-Up added');
    await tap(tester, find.text('open'));
    await tap(tester, find.text(copy.adjustWeight.remove));
    await tap(tester, find.text(copy.adjustWeight.removeConfirm).last);
    expect(offered(h), 'Squat removed');
    await undo(tester);
    expect(squats(h), isNotEmpty);
    expect(offered(h), 'Chin-Up added');
    await undo(tester);
    expect(offered(h), isNull);
  });

  testWidgets('Undo goes once a set the change added is done', (tester) async {
    final h = await boot(tester);
    await tap(tester, find.text('open'));
    await tap(tester, plus(copy.adjustWeight.sets).last);
    await save(tester);
    expect(offered(h), 'Squat sets');
    final added = squats(h).last;
    await tester.runAsync(
      () => h.provider.completeSet(
        added.id,
        added.targetReps,
        added.targetWeight,
      ),
    );
    await settle(tester);
    expect(find.text('nothing to undo'), findsOneWidget);
  });

  testWidgets('reps turn to seconds, and the last set to as many as they can', (
    tester,
  ) async {
    final h = await boot(tester);
    await tap(tester, find.text('open'));
    await tap(tester, find.text(copy.adjustWeight.amrapLast));
    await save(tester);
    expect(squats(h).map((s) => s.role == SetRole.SET_ROLE_AMRAP).toList(), [
      for (final (i, _) in squats(h).indexed) i == squats(h).length - 1,
    ]);
    await tap(tester, find.text('open'));
    await tap(tester, find.text(copy.setForm.reps));
    expect(find.text(copy.setForm.seconds), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
    expect(find.text(copy.setForm.pace), findsNothing);
    await save(tester);
    expect(
      squats(h).every((s) => s.measure == Measure.MEASURE_SECONDS),
      isTrue,
    );
  });

  testWidgets('the programme is matched only when they say so', (tester) async {
    final h = await boot(tester);
    final before = await kept(tester, h);
    await tap(tester, find.text('match'));
    expect(find.text(copy.matchProgram.yes), findsNothing);

    await tap(tester, find.text('open'));
    await tap(tester, plus(copy.setForm.pace).last);
    await save(tester);
    await tap(tester, find.text('add'));
    await tap(tester, find.text(copy.adjustWeight.addConfirm));
    await doAll(tester, h);

    await tap(tester, find.text('match'));
    await appears(
      tester,
      find.text(copy.matchProgram.title.replaceAll('{workout}', 'Legs')),
    );
    expect(find.text('Squat'), findsOneWidget);
    await tap(tester, find.text(copy.matchProgram.no));
    expect(await kept(tester, h), before);

    await tap(tester, find.text('match'));
    await appears(tester, find.text(copy.matchProgram.yes));
    await tap(tester, find.text(copy.matchProgram.yes));
    final now = await kept(tester, h);
    expect(now['lifts']['squat']['rep_seconds'], 4);
    expect(now['exercises'], contains('chin_up'));
  });

  testWidgets('a workout of no template has nothing to match', (tester) async {
    final h = await boot(tester, template: false);
    await tap(tester, find.text('open'));
    await tap(tester, plus(copy.adjustWeight.sets).last);
    await save(tester);
    await doAll(tester, h);
    await tap(tester, find.text('match'));
    expect(find.text(copy.matchProgram.yes), findsNothing);
  });

  testWidgets('an older server has Save, and no Undo', (tester) async {
    final h = await boot(tester, options: false);
    await tap(tester, find.text('open'));
    expect(find.text(copy.setForm.pace), findsNothing);
    final sets = squats(h).length;
    await tap(tester, plus(copy.adjustWeight.sets).last);
    await save(tester);
    expect(squats(h).length, sets + 1);
    expect(find.text('nothing to undo'), findsOneWidget);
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
