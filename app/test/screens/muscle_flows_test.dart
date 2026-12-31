/// What the small-muscle screens do, on the real core: finding an exercise,
/// making and changing one, making and ordering groups, and what an
/// assistant proposes.
library;

import 'dart:convert';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/gen/copy.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/workout/v1/settings.pb.dart' show WeightUnit;
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/exercises.dart';
import 'package:schlift/logic/muscles.dart';
import 'package:schlift/app_router.dart' show musclesPage;
import 'package:schlift/figure/figure_moves.dart';
import 'package:schlift/figure/figure_still.dart';
import 'package:schlift/figure/figure_view.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/screens/home/home_screen.dart';
import 'package:schlift/screens/home/template_card.dart';
import 'package:schlift/screens/muscle_map_screen.dart';
import 'package:schlift/screens/program/muscles_screen.dart';
import 'package:schlift/screens/program_screen.dart';
import 'package:schlift/screens/settings_screen.dart';
import 'package:schlift/services/workout_service.dart';
import 'package:schlift/widgets/body/body_figure.dart';
import 'package:schlift/widgets/exercise_picker.dart';
import 'package:schlift/screens/workout_tutorial_screen.dart';
import 'package:schlift/screens/muscles/exercise_editor.dart';
import 'package:schlift/screens/muscles/group_screen.dart';
import 'package:schlift/screens/muscles/groups_screen.dart';
import 'package:schlift/widgets/change_card.dart';
import 'package:schlift/widgets/common/flat.dart';
import 'package:schlift/widgets/exercise_finder.dart';
import 'package:schlift/widgets/exercise_info.dart';

import '../support/fake_figure.dart';
import '../support/packed.dart';
import '../support/provider_harness.dart';
import '../support/small_muscles.dart';

const _lifts = {
  'bench_press': (185.0, 8),
  'cable_fly': (40.0, 12),
  'squat': (225.0, 5),
};

/// Notes which exercises are read.
class _Counting extends WorkoutServiceWrapper {
  final read = <String>[];

  _Counting(super.core);

  @override
  Future<GetExerciseResponse> getExercise(String key) {
    read.add(key);
    return super.getExercise(key);
  }
}

void main() {
  final p = copy.exercisePicker;

  Future<void> tapOn(WidgetTester tester, Finder what) async {
    if (what.hitTestable().evaluate().isEmpty) {
      await tester.ensureVisible(what);
      await tester.pump();
    }
    await tester.tap(what);
    await turn(tester);
  }

  Future<void> search(WidgetTester tester, String words) async {
    await tester.enterText(find.byType(TextField).first, words);
    await turn(tester);
  }

  /// Types [words] on the page [row] opens, and keeps them.
  Future<void> fill(WidgetTester tester, String row, String words) async {
    await tapOn(tester, find.text(row));
    await tester.enterText(find.byType(TextField).last, words);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await turn(tester);
  }

  group('finding one', () {
    Future<List<List<String>>> open(
      WidgetTester tester, {
      Set<String> already = const {},
    }) async {
      final h = await bootSmall(tester, lifts: _lifts);
      final added = <List<String>>[];
      await pumpSmall(
        tester,
        h,
        FindExercisesPage(already: already, onAdd: added.add),
      );
      return added;
    }

    testWidgets('theirs first, then everything with its variations folded', (
      tester,
    ) async {
      await open(tester);
      expect(find.text(p.yours), findsOneWidget);
      expect(find.text('Cable Fly'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Bench Press', skipOffstage: false),
        400,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Close-Grip Bench Press'), findsNothing);
      await shot(tester, 'picker_everything');
    });

    testWidgets('a chip leaves only what matches', (tester) async {
      await open(tester);
      await tapOn(tester, find.byKey(const ValueKey('picker-filter-cable')));
      expect(find.text('Cable Fly'), findsWidgets);
      expect(find.text('Bench Press'), findsNothing);
      await shot(tester, 'picker_filtered');
      // Off again.
      await tapOn(tester, find.byKey(const ValueKey('picker-filter-cable')));
      expect(find.text('Bench Press'), findsWidgets);
    });

    testWidgets('words find by the core, and what is not there can be made', (
      tester,
    ) async {
      await open(tester);
      await search(tester, 'rdl');
      expect(find.text('Romanian Deadlift'), findsOneWidget);
      expect(find.text(p.yours), findsNothing);
      await shot(tester, 'picker_search');

      await search(tester, 'quux flail');
      expect(find.text(p.nothingCalled), findsOneWidget);
      expect(
        find.text(p.make.replaceAll('{name}', 'quux flail')),
        findsOneWidget,
      );
      await shot(tester, 'picker_nothing');
    });

    testWidgets('with no match for every word, the nearest are said to be so', (
      tester,
    ) async {
      await open(tester);
      await search(tester, 'bench press quux');
      expect(find.text(p.nearest), findsOneWidget);
      expect(find.text('Bench Press'), findsOneWidget);
      await shot(tester, 'picker_nearest');
      await search(tester, 'bench press');
      expect(find.text(p.nearest), findsNothing);
    });

    testWidgets('one in the workout is said to be, not offered', (
      tester,
    ) async {
      final added = await open(tester, already: {'bench_press'});
      await search(tester, 'bench press');
      expect(find.text(p.inWorkout), findsOneWidget);
      await tapOn(tester, find.text('Bench Press').first);
      expect(find.text(p.title), findsWidgets);
      expect(added, isEmpty);
      // Found by another of its names, it is said to be there too.
      await search(tester, 'flat bench');
      expect(find.text('Bench Press'), findsOneWidget);
      expect(find.text(p.inWorkout), findsOneWidget);
    });

    testWidgets('a picked row says so aloud, and the button comes with it', (
      tester,
    ) async {
      final aloud = tester.ensureSemantics();
      await open(tester);
      expect(find.byType(FilledButton), findsNothing);
      final row = find.bySemanticsLabel(RegExp('^Squat\n'));
      bool selected() =>
          tester.getSemantics(row.first).flagsCollection.isSelected ==
          Tristate.isTrue;
      expect(selected(), isFalse);
      await tapOn(tester, find.text('Squat').first);
      expect(selected(), isTrue);
      expect(find.text(p.addOne), findsOneWidget);
      aloud.dispose();
    });

    testWidgets('large text on a small phone leaves room for exercises', (
      tester,
    ) async {
      final h = await bootSmall(tester, lifts: _lifts);
      await pumpSmall(
        tester,
        h,
        FindExercisesPage(already: const {}, onAdd: (_) {}),
        size: const Size(360, 480),
        text: 1.6,
      );
      expect(find.text('All'), findsOneWidget);
      await shot(tester, 'picker_small');
      await tester.drag(find.byType(ListView), const Offset(0, -220));
      await tester.pump();
      // All that narrows the list has gone with it.
      expect(find.text('All').hitTestable(), findsNothing);
      expect(
        find.text(copy.exerciseEditor.newButton).hitTestable(),
        findsNothing,
      );
      expect(find.byType(ExercisePicture).hitTestable(), findsWidgets);
      await shot(tester, 'picker_small_scrolled');
    });

    testWidgets('one looked at is added from its page, or another way of it', (
      tester,
    ) async {
      final h = await bootSmall(tester, lifts: _lifts);
      await pumpSmall(
        tester,
        h,
        FindExercisesPage(already: const {'push_up'}, onAdd: (_) {}),
      );
      await tapOn(tester, find.byKey(const Key('look-squat')).first);
      final add = find.byKey(const Key('choose-exercise'));
      expect(add, findsOneWidget);
      await shot(tester, 'info_add');
      await tapOn(tester, find.text(copy.liftInfo.others));
      await tapOn(tester, find.byType(FlatRow).hitTestable().first);
      expect(find.byType(ExerciseInfoPage), findsOneWidget);
      await tapOn(tester, add);
      await turn(tester);
      expect(find.byType(ExerciseInfoPage), findsNothing);
      expect(find.text(p.addOne), findsOneWidget);
      // Picked already: nothing to add.
      await tapOn(tester, find.byKey(const Key('look-squat')).first);
      await tapOn(tester, add);
      expect(find.text(p.addMany.replaceAll('{n}', '2')), findsOneWidget);
      await tapOn(tester, find.byKey(const Key('look-squat')).first);
      expect(add, findsNothing);
    });

    testWidgets('narrowed to muscles, until they are put out', (tester) async {
      final h = await bootSmall(tester, lifts: _lifts);
      await pumpSmall(
        tester,
        h,
        const FindExercisesPage(
          already: {},
          muscles: ['teres_minor'],
          looks: true,
        ),
      );
      expect(find.text('Cable Fly'), findsNothing);
      await shot(tester, 'picker_muscles');
      await tapOn(
        tester,
        find.byKey(const ValueKey('picker-muscle-teres_minor')),
      );
      expect(find.text('Cable Fly'), findsWidgets);
      // With nothing to pick for, a tap only shows it.
      await tapOn(tester, find.text('Cable Fly').first);
      expect(find.byType(ExerciseInfoPage), findsOneWidget);
      expect(find.byKey(const Key('choose-exercise')), findsNothing);
    });

    testWidgets('picks are added in the order tapped', (tester) async {
      final added = await open(tester);
      await tapOn(tester, find.text('Squat').first);
      await tapOn(tester, find.text('Cable Fly').first);
      await shot(tester, 'picker_picked');
      await tapOn(tester, find.text(p.addMany.replaceAll('{n}', '2')));
      expect(added.single, ['squat', 'cable_fly']);
    });

    testWidgets('swapping offers others of its family first', (tester) async {
      final h = await bootSmall(tester, lifts: _lifts);
      await pumpSmall(
        tester,
        h,
        FindExercisesPage(
          already: const {'bench_press'},
          title: 'Swap Bench Press',
          first: {'push_up': copy.adjustWeight.easier},
          insteadOf: 'bench_press',
        ),
      );
      expect(find.text(p.sameIdea), findsOneWidget);
      // Loaded another way first.
      final list = tester
          .widgetList<ExercisePicture>(find.byType(ExercisePicture))
          .map((w) => w.exercise);
      expect(
        list.skip(1).first.equipment,
        isNot(EquipmentKind.EQUIPMENT_KIND_BARBELL),
      );
      expect(find.text(copy.adjustWeight.easier), findsOneWidget);
      await shot(tester, 'picker_swap');
    });
  });

  testWidgets('a tutorial gives the exercises back when it closes', (
    tester,
  ) async {
    final h = await bootSmall(tester, lifts: _lifts);
    List<String> done() => [
      for (final e in ExerciseCatalog.all)
        if (e.lastDoneMs > 0) e.key,
    ];
    final mine = done();
    expect(mine, isNotEmpty);
    await pumpSmall(
      tester,
      h,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => openWorkoutTutorial(context),
          child: const Text('go'),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    for (
      var i = 0;
      i < 200 && find.byType(WorkoutTutorialScreen).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(MuscleCatalog.small && done().join() == mine.join(), isFalse);
    Navigator.of(tester.element(find.byType(WorkoutTutorialScreen))).pop();
    for (var i = 0; i < 200 && done().join() != mine.join(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(done(), mine);
    expect(MuscleCatalog.small, isTrue);
  });

  testWidgets('one is made from a search and is theirs', (tester) async {
    final h = await bootSmall(tester, lifts: _lifts);
    final added = <List<String>>[];
    final e = copy.exerciseEditor;
    await pumpSmall(
      tester,
      h,
      FindExercisesPage(already: const {}, onAdd: added.add),
    );
    await search(tester, 'Quux flail');
    await tapOn(tester, find.byKey(const Key('picker-new-exercise')));
    expect(find.text(e.newTitle), findsOneWidget);

    // Not without a muscle, which is said.
    final save = find.ancestor(
      of: find.text(copy.rules.save),
      matching: find.byType(FilledButton),
    );
    expect(find.text(e.tickOne), findsOneWidget);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    await tapOn(tester, find.text(e.muscles));
    await tapOn(tester, find.byKey(const Key('tick-chest')));
    await tapOn(tester, find.byKey(const Key('tick-triceps')));
    await shot(tester, 'ticks_two');
    await tester.pageBack();
    await turn(tester);
    expect(find.text('Main: Chest · Helps: Triceps'), findsOneWidget);
    expect(find.text(e.tickOne), findsNothing);
    // Nor before its equipment is picked: none is guessed.
    expect(find.text(e.equipmentPrompt), findsOneWidget);
    expect(find.text(e.equipmentNeeded), findsOneWidget);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tapOn(tester, find.text(e.equipment));
    await tapOn(tester, find.text(e.equipmentNames.machine).last);
    await shot(tester, 'editor_ready');
    await tapOn(tester, find.text(copy.rules.save));

    // Back at the list, picked, and first of theirs.
    expect(find.text(p.addOne), findsOneWidget);
    expect(find.text('Quux flail'), findsWidgets);
    final made = ExerciseCatalog.all.firstWhere((e) => e.name == 'Quux flail');
    expect(made.builtin, isFalse);
    expect(made.trains, isNotEmpty);
    await shot(tester, 'picker_own');
    await tapOn(tester, find.text(p.addOne));
    expect(added.single, [made.key]);

    // Taken away again from its own page.
    await pumpSmall(tester, h, const SizedBox());
    await pumpSmall(
      tester,
      h,
      FindExercisesPage(already: const {}, onAdd: (_) {}),
    );
    await tapOn(tester, find.byKey(Key('look-${made.key}')).first);
    await shot(tester, 'info_own');
    await tapOn(tester, find.byTooltip(e.editButton));
    await tapOn(tester, find.text(e.remove));
    await tapOn(tester, find.text(e.removeConfirm));
    await turn(tester);
    expect(ExerciseCatalog.all.any((e) => e.key == made.key), isFalse);
    expect(find.text('Quux flail'), findsNothing);
  });

  testWidgets("one of the app's is changed, and put back", (tester) async {
    final h = await bootSmall(tester, lifts: _lifts);
    final e = copy.exerciseEditor;
    await tester.runAsync(
      () => h.provider.editProgram([
        {'set': 'exercises[bench_press].name', 'value': 'Flat Bench'},
      ]),
    );
    await pumpSmall(tester, h, const ExerciseInfoPage(exercise: 'bench_press'));
    expect(find.text('Flat Bench'), findsOneWidget);
    await tapOn(tester, find.byTooltip(e.editButton));
    await shot(tester, 'editor_changed');
    await tapOn(tester, find.byTooltip(e.schlifts));
    await tapOn(tester, find.text(copy.rules.save));
    expect(find.text('Bench Press'), findsWidgets);
    expect(find.text('Flat Bench'), findsNothing);
    expect(ExerciseCatalog.of('bench_press')!.changed, isEmpty);
  });

  testWidgets("theirs, called what one of the app's is, moves into it", (
    tester,
  ) async {
    final h = await bootSmall(tester);
    await tester.runAsync(() async {
      await h.core.receive(
        packed([
          event(2, 'mine', 2, {
            'exerciseEdited': {
              'exercise': 'my_chin_negative',
              'create': true,
              'changesJson': jsonEncode({
                'name': 'Chin-Up Negative',
                'short_name': 'Chin neg',
                'equipment': 'bodyweight',
                'trains': {'latissimus_dorsi': 1},
              }),
            },
          }),
        ]),
      );
      await h.provider.refreshHome();
    });
    await pumpSmall(
      tester,
      h,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showExerciseInfo(context, 'my_chin_negative'),
          child: const Text('open'),
        ),
      ),
    );
    await tapOn(tester, find.text('open'));
    await shot(tester, 'info_twin');
    await tapOn(tester, find.byKey(const Key('fold-twin')));
    await shot(tester, 'info_twin_asks');
    await tapOn(tester, find.text(copy.liftInfo.twinConfirm));
    await shot(tester, 'info_twin_moved');
    expect(
      ExerciseCatalog.all.any((e) => e.key == 'my_chin_negative'),
      isFalse,
    );
    expect(ExerciseCatalog.of('chin_up_negative'), isNotNull);
    expect(find.text('Chin-Up Negative'), findsOneWidget);
    expect(find.byKey(const Key('fold-twin')), findsNothing);
  });

  testWidgets('a pill shows its muscles, by name and amount', (tester) async {
    final h = await bootSmall(tester, lifts: _lifts);
    await pumpSmall(tester, h, const ExerciseInfoPage(exercise: 'bench_press'));
    expect(find.textContaining('Middle chest'), findsNothing);
    await tapOn(tester, find.textContaining('Chest').first);
    expect(
      find.textContaining(RegExp('^Main: .*Middle chest')),
      findsOneWidget,
    );
    expect(
      find.textContaining('Under the chest (pec minor, deep)'),
      findsOneWidget,
    );
    await shot(tester, 'info_pill');
  });

  testWidgets('what the figure cannot show is said under it', (tester) async {
    final h = await bootSmall(tester, lifts: _lifts);
    final said = find.textContaining(
      copy.liftInfo.hidden.replaceAll('{muscles}', ''),
    );
    await pumpSmall(
      tester,
      h,
      const ExerciseInfoPage(exercise: 'stomach_vacuum'),
    );
    expect(said, findsOneWidget);
    expect(find.textContaining('Deep abs:'), findsOneWidget);
    await shot(tester, 'info_hidden');
    await pumpSmall(tester, h, const ExerciseInfoPage(exercise: 'bench_press'));
    expect(said, findsNothing);
  });

  testWidgets('a group is made, leaves Home, and is removed', (tester) async {
    final h = await bootSmall(tester, lifts: _lifts);
    final g = copy.muscleGroups;
    await pumpSmall(tester, h, const MuscleGroupsScreen());
    await tapOn(tester, find.text(g.add));
    await fill(tester, copy.muscles.name, 'Push');
    await tapOn(tester, find.text(g.members));
    for (final id in ['chest', 'front_delts', 'triceps']) {
      await tapOn(tester, find.byKey(Key('tick-$id')));
    }
    await shot(tester, 'members');
    await tester.pageBack();
    await turn(tester);
    expect(find.text('Chest, Front delts, Triceps'), findsOneWidget);
    await shot(tester, 'group_push');
    await tapOn(tester, find.text(copy.rules.save));
    final push = Muscles.group('my_push')!;
    expect(push.onHome, isTrue);
    // Its row is on the screen and lit, for a moment.
    final mine = find.byKey(const ValueKey('my_push'));
    expect(mine.hitTestable(), findsOneWidget);
    Color? lit() =>
        (tester.widget<AnimatedContainer>(mine).decoration! as BoxDecoration)
            .color;
    expect(lit()!.a, greaterThan(0));
    await shot(tester, 'groups_lit');
    await tester.pump(const Duration(seconds: 3));
    expect(lit()!.a, 0);
    expect(Muscles.groups.last.id == 'my_push' || push.onHome, isTrue);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('my_push')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tapOn(tester, find.byKey(const ValueKey('my_push')));
    await tapOn(tester, find.text(copy.rules.off));
    await tapOn(tester, find.text(copy.rules.save));
    expect(Muscles.group('my_push')!.onHome, isFalse);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('my_push')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await shot(tester, 'groups_end');
    await tapOn(tester, find.byKey(const ValueKey('my_push')));
    await tapOn(tester, find.text(g.remove));
    await tapOn(tester, find.text(g.removeConfirm));
    expect(Muscles.group('my_push'), isNull);
  });

  testWidgets('Save wakes as a target is typed', (tester) async {
    final h = await bootSmall(tester, lifts: _lifts);
    final aloud = tester.ensureSemantics();
    await pumpSmall(tester, h, MuscleGroupEditor(group: Muscles.groups.first));
    final m = copy.muscleGroups;
    final save = find.ancestor(
      of: find.text(copy.rules.save),
      matching: find.byType(FilledButton),
    );
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    expect(find.text(m.targetMostNote), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '7');
    await tester.pump();
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
    // More than the most sets is as many as those, at once.
    await tester.enterText(find.byType(TextField).first, '80');
    await tester.pump();
    expect(
      tester.widget<Slider>(find.byType(Slider).first).value,
      Muscles.groups.first.targetHigh,
    );
    // The two boxes are told apart aloud.
    final said = [
      for (final box in find.byType(TextField).evaluate())
        tester.getSemantics(find.byWidget(box.widget)).label,
    ];
    expect(said.toSet(), hasLength(2));
    expect(said, everyElement(isNotEmpty));
    aloud.dispose();
  });

  testWidgets('a group says what it is short on, and finds it', (tester) async {
    final h = await bootSmall(tester, lifts: _lifts);
    await pumpSmall(tester, h, const MuscleGroupScreen(id: 'back'));
    final g = copy.muscleGroups;
    expect(find.textContaining(g.shortOn.split('{').first), findsOneWidget);
    await shot(tester, 'group_short');
    await tapOn(tester, find.byKey(const Key('find-exercises')));
    expect(find.text(g.findTitle), findsOneWidget);
    expect(find.text('Cable Fly'), findsNothing);
    await shot(tester, 'group_find');
  });

  testWidgets('adductors only squats reached are said to be half done', (
    tester,
  ) async {
    final half = find.text(copy.muscleGroups.adductorsHalf);
    var h = await bootSmall(tester, lifts: const {'squat': (225, 5)});
    await pumpSmall(tester, h, const MuscleGroupScreen(id: 'adductors'));
    expect(half, findsOneWidget);
    await shot(tester, 'group_adductors');
    await pumpSmall(tester, h, const MuscleGroupScreen(id: 'quads'));
    expect(half, findsNothing);
    h = await bootSmall(
      tester,
      lifts: const {'squat': (225, 5), 'hip_adduction': (90, 12)},
    );
    await pumpSmall(tester, h, const MuscleGroupScreen(id: 'adductors'));
    expect(half, findsNothing);
  });

  testWidgets('kettlebells and other things are found, and picked as such', (
    tester,
  ) async {
    final h = await bootSmall(tester, lifts: _lifts);
    final n = copy.exerciseEditor.equipmentNames;
    late List<String> order;
    await pumpSmall(
      tester,
      h,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            order = await everydayFirst(context);
            if (!context.mounted) return;
            await showExercisePicker(
              context: context,
              already: const {},
              onAdd: (_) {},
            );
          },
          child: const Text('go'),
        ),
      ),
    );
    await tapOn(tester, find.text('go'));
    expect(order.length, greaterThan(100));
    await shot(tester, 'picker_order');
    await tapOn(tester, find.byKey(const ValueKey('picker-filter-kettlebell')));
    final kinds = {
      for (final w in tester.widgetList<ExercisePicture>(
        find.byType(ExercisePicture),
      ))
        w.exercise.shownAs,
    };
    expect(kinds, {EquipmentKind.EQUIPMENT_KIND_KETTLEBELL});
    expect(find.textContaining('${n.kettlebell} ·'), findsWidgets);
    await shot(tester, 'picker_kettlebells');

    // Saved as something else, it is still that when opened again.
    final made = await tester.runAsync(
      () => h.provider.editProgram([
        {
          'set': 'exercises[tyre]',
          'value': {
            'name': 'Tyre Flip Again',
            'short_name': 'Tyre',
            'equipment': 'other',
            'trains': {'gluteus_maximus': 1},
          },
        },
      ]),
    );
    expect(made, isEmpty);
    expect(equipmentOf(ExerciseCatalog.of('tyre')!.shownAs), n.other);
  });

  testWidgets("one's own come once at the top, not again right below", (
    tester,
  ) async {
    final h = await bootSmall(tester, lifts: _lifts);
    await tester.runAsync(
      () => h.provider.editProgram([
        {
          'set': 'exercises[tyre]',
          'value': {
            'name': 'Tyre Flip Again',
            'short_name': 'Tyre',
            'equipment': 'other',
            'trains': {'gluteus_maximus': 1},
          },
        },
      ]),
    );
    await pumpSmall(
      tester,
      h,
      const FindExercisesPage(already: {}, order: ['tyre', 'squat']),
    );
    // The first row under Everything is what most people do.
    final under = tester.getTopLeft(find.text(copy.exercisePicker.everything));
    final below = [
      for (final name in ['Squat', 'Tyre Flip Again'])
        for (final at in find.text(name).evaluate())
          if (tester.getTopLeft(find.byElementPredicate((e) => e == at)).dy >
              under.dy)
            name,
    ];
    expect(below, ['Squat']);
  });

  testWidgets('how to turn the figure is said once', (tester) async {
    final h = await bootSmall(tester, lifts: _lifts);
    FigureMoves.startOver(() async => FakeChip().engine);
    // None of the other tests has a chip.
    addTearDown(
      () => FigureMoves.startOver(() async => throw StateError('no chip')),
    );
    final hint = find.text(copy.liftInfo.figureHint);
    await pumpSmall(tester, h, const ExerciseInfoPage(exercise: 'squat'));
    await shot(tester, 'info_hint');
    expect(hint, findsOneWidget);
    await tester.drag(find.byType(FigureView), const Offset(40, 0));
    await tester.pump(const Duration(milliseconds: 400));
    expect(hint, findsNothing);
    await pumpSmall(tester, h, const ExerciseInfoPage(exercise: 'deadlift'));
    expect(hint, findsNothing);
    await pumpSmall(tester, h, const SizedBox());
    // What the figure drew on waits this long for the next.
    await tester.pump(const Duration(seconds: 31));
  });

  testWidgets('a group dragged goes where it is dropped', (tester) async {
    final h = await bootSmall(tester, lifts: _lifts);
    await pumpSmall(tester, h, const MuscleGroupsScreen());
    expect(Muscles.groups.first.id, 'chest');
    final handle = find.descendant(
      of: find.byKey(const ValueKey('chest')),
      matching: find.byType(ReorderableDragStartListener),
    );
    final drag = await tester.startGesture(tester.getCenter(handle));
    await tester.pump(const Duration(milliseconds: 200));
    for (var i = 0; i < 12; i++) {
      await drag.moveBy(const Offset(0, 9));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await drag.up();
    await turn(tester);
    await shot(tester, 'groups_dragged');
    expect(Muscles.groups.first.id, isNot('chest'));
    expect(Muscles.groups.indexWhere((g) => g.id == 'chest'), 2);
  });

  testWidgets('where a set came from narrows to a muscle', (tester) async {
    final h = await bootSmall(tester, lifts: _lifts);
    await pumpSmall(tester, h, const MuscleGroupScreen(id: 'chest'));
    final row = find.byKey(
      const Key('group-muscle-pectoralis_major_sternocostal'),
    );
    await tapOn(tester, row);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await turn(tester);
    expect(find.text('Bench Press'), findsOneWidget);
    await shot(tester, 'group_muscle');
  });

  group('an assistant proposes', () {
    Future<ProviderHarness> propose(
      WidgetTester tester,
      List<Map<String, Object>> edits,
    ) async {
      final h = await bootSmall(tester, lifts: _lifts);
      await tester.runAsync(() async {
        final program = await h.service.getProgram();
        await h.core.receive(
          packed([
            event(2, 'c1', DateTime.now().millisecondsSinceEpoch, {
              'changeProposed': {
                'ops': [
                  {
                    'setProgram': {
                      'programJson': program.programJson,
                      'editsJson': [for (final e in edits) jsonEncode(e)],
                    },
                  },
                ],
                'note': 'For the carries you asked about.',
                'from': 'person:test',
                'fromName': 'Test',
                'via': 'Claude',
              },
            }),
          ]),
        );
        await h.provider.refreshChanges();
      });
      await pumpSmall(
        tester,
        h,
        Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              spacing: 12,
              children: [
                for (final change in h.provider.pendingChanges)
                  ChangeCard(
                    change: change,
                    onAnswer: h.provider.answerChanges,
                  ),
              ],
            ),
          ),
        ),
      );
      return h;
    }

    Map<String, Object> own(String key, String name) => {
      'set': 'exercises[$key]',
      'value': {
        'name': name,
        'short_name': 'Yoke',
        'equipment': 'barbell',
        'measure': 'metres',
        'trains': {
          'rectus_abdominis': 1,
          'gluteus_maximus': 0.5,
          'trapezius_upper': 0.25,
        },
        'description': 'Walking with a yoke.',
        'form': 'Brace.\nWalk.',
      },
    };

    testWidgets('an exercise, to be looked at first', (tester) async {
      await propose(tester, [own('yoke_walk', 'Yoke Wander')]);
      expect(find.text(copy.changes.headingExercise), findsOneWidget);
      expect(find.text(Amount.main.label), findsOneWidget);
      await shot(tester, 'change_exercise');
      await tapOn(tester, find.textContaining('Yoke Wander ·'));
      expect(find.text('Walking with a yoke.'), findsOneWidget);
      await shot(tester, 'change_exercise_open');
    });

    testWidgets('many, by name alone', (tester) async {
      await propose(tester, [
        for (var i = 0; i < 7; i++) own('yoke_$i', 'Yoke Wander $i'),
      ]);
      expect(find.textContaining('Yoke Wander 6 ·'), findsOneWidget);
      expect(find.text(Amount.main.label), findsNothing);
    });

    testWidgets('a change to one says what it was', (tester) async {
      await propose(tester, [
        {'set': 'exercises[bench_press].name', 'value': 'Flat Bench'},
        {
          'set': 'exercises[bench_press].trains',
          'value': {'pectoralis_major_sternocostal': 1},
        },
      ]);
      expect(find.text(copy.changes.headingExerciseUpdate), findsOneWidget);
      expect(find.text('Was: Bench Press'), findsOneWidget);
      expect(find.textContaining(copy.changes.countsPast), findsOneWidget);
      await shot(tester, 'change_exercise_update');
    });

    testWidgets('a group', (tester) async {
      await propose(tester, [
        {
          'set': 'muscle_groups[my_push]',
          'value': {
            'name': 'Push',
            'short_name': 'Push',
            'on_home': true,
            'muscles': [
              'pectoralis_major_sternocostal',
              'deltoid_anterior',
              'triceps_long',
            ],
          },
        },
      ]);
      expect(find.text(copy.changes.headingGroups), findsOneWidget);
      expect(find.text('Push · ${copy.changes.groupNew}'), findsOneWidget);
      await shot(tester, 'change_group');
    });

    testWidgets('one that can no longer be made says why', (tester) async {
      final h = await propose(tester, [
        {'set': 'muscle_groups[my_gone].name', 'value': 'Pull'},
      ]);
      final change = h.provider.pendingChanges.single;
      expect(change.problem, isNotEmpty);
      expect(find.text(copy.changes.gone), findsOneWidget);
      expect(find.text(copy.changes.accept), findsNothing);
      await shot(tester, 'change_gone');
    });
  });

  test('ticks: all, some, shared and an old share', () {
    TickGroup group(String id, List<String> muscles, [List<String>? main]) =>
        (id: id, name: id, muscles: muscles, main: main ?? muscles);
    final arms = group('arms', ['a', 'b', 'c'], ['a', 'b']);
    final other = group('other', ['b', 'd']);
    final works = Amounts();
    expect(works.state(arms), TickState.off);

    // The first is what it's for, on the group's main muscles alone.
    works.toggle(arms);
    expect(works.of, {'a': 1, 'b': 1});
    expect(works.state(arms), TickState.on);
    // One muscle of it is in another group, which so is worked in part.
    expect(works.state(other), TickState.mixed);

    works.setGroup(other, Amount.helps.sets);
    expect(works.of, {'a': 1, 'b': 0.5, 'd': 0.5});
    expect(works.state(arms), TickState.mixed);

    // A share from before that is none of the amounts stays as it was.
    works.setAll(['a', 'b'], 0.3);
    expect(works.same(arms), 0.3);
    expect(Amount.of(0.3), isNull);
    expect(works.state(arms), TickState.on);

    works.toggle(arms);
    expect(works.of, {'d': 0.5});
  });

  test('a completion never rounds to what it is not', () {
    expect(percentText(0), '0%');
    expect(percentText(0.001), '1%');
    expect(percentText(0.997), '99%');
    expect(percentText(1), '100%');
  });

  group('a group removed on another phone', () {
    /// The group's page over another, and what takes the group away.
    late FakeSync sync;
    Future<Future<void> Function()> open(WidgetTester tester) async {
      final h = await bootSmall(tester, lifts: _lifts);
      sync = FakeSync();
      await tester.runAsync(
        () => h.provider.editProgram([
          {
            'set': 'muscle_groups[my_press]',
            'value': {
              'name': 'Press',
              'short_name': 'Press',
              'muscles': ['triceps_long'],
              'on_home': true,
            },
          },
        ]),
      );
      await pumpSmall(
        tester,
        h,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const MuscleGroupScreen(id: 'my_press'),
                ),
              ),
              child: const Text('under'),
            ),
          ),
        ),
        sync: sync,
      );
      await tapOn(tester, find.text('under'));
      expect(find.byType(MuscleGroupScreen), findsOneWidget);
      return () async {
        await tester.runAsync(
          () => h.provider.editProgram([
            {'remove': 'muscle_groups[my_press]'},
          ]),
        );
        // Once: the first change is one too.
        sync.changed();
        await turn(tester);
      };
    }

    testWidgets('closes its page, and only that', (tester) async {
      final remove = await open(tester);
      await remove();
      expect(find.byType(MuscleGroupScreen), findsNothing);
      expect(find.text('under'), findsOneWidget);
    });

    testWidgets('leaves its editor open with what was typed, and says so', (
      tester,
    ) async {
      final remove = await open(tester);
      await tapOn(tester, find.byTooltip(copy.muscleGroups.edit));
      await fill(tester, copy.muscles.name, 'Pressing');
      await remove();
      expect(find.byType(MuscleGroupEditor), findsOneWidget);
      expect(find.text('Pressing'), findsOneWidget);
      expect(find.text(copy.muscleGroups.removedElsewhere), findsOneWidget);
      // Another change after it says nothing more.
      sync.changed();
      await turn(tester);
      expect(find.byType(MuscleGroupEditor), findsOneWidget);
      // Closed by the person, it goes with the page under it.
      Navigator.of(tester.element(find.byType(MuscleGroupEditor))).pop();
      await turn(tester);
      await turn(tester);
      expect(find.byType(MuscleGroupEditor), findsNothing);
      expect(find.byType(MuscleGroupScreen), findsNothing);
      expect(find.text('under'), findsOneWidget);
    });
  });

  testWidgets('Home reads each lift ahead once, however often it is drawn', (
    tester,
  ) async {
    final h = await bootSmall(tester, lifts: _lifts);
    final counting = _Counting(FixedCore(h.core));
    final provider = WorkoutProvider(counting, h.settings, sandbox: true);
    addTearDown(provider.dispose);
    final plan = (await tester.runAsync(
      () => h.service.getTemplatePlan(_lifts.keys.toList()),
    ))!;
    Widget card(String note) => ChangeNotifierProvider.value(
      value: provider,
      child: Scaffold(
        body: SingleChildScrollView(
          child: SelectedTemplateCard(
            template: WorkoutTemplate(id: 't', name: 'Mine'),
            plan: plan,
            unit: WeightUnit.WEIGHT_UNIT_LB,
            recommended: false,
            isStarting: false,
            onStart: () {},
            note: note,
          ),
        ),
      ),
    );
    final note = ValueNotifier('one');
    addTearDown(note.dispose);
    await pumpSmall(
      tester,
      h,
      ValueListenableBuilder(
        valueListenable: note,
        builder: (_, note, _) => card(note),
      ),
    );
    expect(counting.read, unorderedEquals(_lifts.keys));
    note.value = 'two';
    await turn(tester);
    expect(find.text('two'), findsOneWidget);
    expect(counting.read, unorderedEquals(_lifts.keys));
  });

  group('without small muscles nothing of them shows', () {
    Future<ProviderHarness> open(WidgetTester tester, Widget page) async {
      final h = (await tester.runAsync(() async {
        final h = await ProviderHarness.boot();
        await h.service.completeOnboarding(
          unit: WeightUnit.WEIGHT_UNIT_LB,
          libraryIds: ['stronglifts_a', 'stronglifts_b'],
        );
        await h.seedHistory(_lifts);
        await h.provider.loadActiveWorkout('test');
        return h;
      }))!;
      addTearDown(h.dispose);
      expect(MuscleCatalog.small, isFalse);
      expect(Muscles.groups, isEmpty);
      await pumpSmall(tester, h, page);
      return h;
    }

    void none() {
      expect(find.byType(FigureView), findsNothing);
      expect(find.byType(FigureStill), findsNothing);
      expect(find.textContaining('%'), findsNothing);
    }

    testWidgets('on Home', (tester) async {
      await open(tester, const Scaffold(body: HomeScreen()));
      expect(find.byType(SelectedTemplateCard), findsOneWidget);
      expect(find.byType(BodyFigure), findsWidgets);
      none();
    });

    testWidgets('in the programme', (tester) async {
      await open(tester, const ProgramScreen());
      await tester.scrollUntilVisible(find.text(copy.muscles.row), 200);
      expect(find.text(copy.muscles.row), findsOneWidget);
      await tapOn(tester, find.text(copy.muscles.row));
      expect(find.byType(MusclesScreen), findsOneWidget);
      expect(find.byType(MuscleGroupsScreen), findsNothing);
      none();
    });

    testWidgets('on the Muscles page', (tester) async {
      await open(tester, musclesPage());
      expect(find.byType(MuscleMapScreen), findsOneWidget);
      expect(find.byType(BodyFigure), findsWidgets);
      none();
    });

    testWidgets('where exercises are added', (tester) async {
      await open(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showExercisePicker(
                context: context,
                already: const {},
                onAdd: (_) {},
              ),
              child: const Text('add'),
            ),
          ),
        ),
      );
      await tapOn(tester, find.text('add'));
      expect(find.byType(FindExercisesPage), findsNothing);
      await search(tester, 'Close');
      expect(find.text(exerciseName('close_grip_bench_press')), findsOneWidget);
      none();
    });

    testWidgets('in Settings, but whose figure it is', (tester) async {
      await open(tester, const SettingsGroupScreen(group: SettingsGroup.learn));
      none();
      // The app has the figure in it already, and its licence asks this.
      await tapOn(tester, find.text(copy.credits.title));
      expect(find.textContaining('CC BY 4.0'), findsOneWidget);
    });
  });
}
