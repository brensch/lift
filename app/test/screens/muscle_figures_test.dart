/// What each page of small muscles gives the 3D figure to show: how much of
/// what, from which side; and what each says or closes up where a phone can't
/// draw it.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/figure/figure_moves.dart';
import 'package:schlift/figure/figure_renderer.dart' show figureAsked;
import 'package:schlift/figure/figure_row.dart';
import 'package:schlift/figure/figure_still.dart';
import 'package:schlift/figure/figure_view.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/exercises.dart';
import 'package:schlift/logic/muscles.dart';
import 'package:schlift/screens/home/home_screen.dart';
import 'package:schlift/screens/muscles/muscles_page.dart';
import 'package:schlift/screens/onboarding/steps/figure_step.dart';
import 'package:schlift/widgets/body/body_figure_picker.dart';
import 'package:schlift/theme/theme_spec.dart' show RowLines;
import 'package:schlift/widgets/change_card.dart';
import 'package:schlift/widgets/exercise_finder.dart';
import 'package:schlift/widgets/exercise_info.dart';
import 'package:schlift/widgets/figure.dart';
import 'package:schlift/widgets/week_bar.dart';
import 'package:schlift/widgets/muscle_ticks.dart';

import '../support/fake_figure.dart';
import '../support/provider_harness.dart';
import '../support/small_muscles.dart';

const _lifts = {'bench_press': (185.0, 8), 'squat': (225.0, 5)};

void main() {
  void chip() {
    FigureMoves.startOver(() async => FakeChip().engine);
    addTearDown(
      () => FigureMoves.startOver(() async => throw StateError('no chip')),
    );
  }

  /// An account with a workout to do next, so Home has all of itself.
  Future<ProviderHarness> bootHome(WidgetTester tester) async {
    final h = await bootSmall(tester, lifts: _lifts);
    await tester.runAsync(
      () => h.provider.saveTemplate(
        WorkoutTemplate(name: 'Both', exercises: _lifts.keys, inRotation: true),
      ),
    );
    return h;
  }

  /// All closed, and what the figures drew on let go.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 31));
  }

  FigureView live(WidgetTester tester) =>
      tester.widget(find.byType(FigureView));

  List<FigureStill> stills(WidgetTester tester, Finder within) => tester
      .widgetList<FigureStill>(
        find.descendant(of: within, matching: find.byType(FigureStill)),
      )
      .toList();

  /// A change with one exercise in it, that works [trains].
  Change change(Map<String, double> trains) => Change(
    id: 'c',
    steps: [
      ChangeStep(
        kind: 'exercise',
        exerciseEffect: ExerciseEffect(
          after: ExerciseInfo(
            key: 'my_row',
            name: 'My Row',
            trains: [
              for (final MapEntry(:key, :value) in trains.entries)
                MuscleWeight(muscle: key, sets: value),
            ],
          ),
        ),
      ),
    ],
  );

  Widget card(Map<String, double> trains) => Scaffold(
    body: SingleChildScrollView(
      child: ChangeCard(change: change(trains), onAnswer: (_, _) async => null),
    ),
  );

  Widget ticks(Map<String, double> of) => Scaffold(
    body: MuscleTicks(
      amounts: Amounts(of),
      onChanged: () {},
      hint: '',
      groups: const [],
    ),
  );

  const setup = Scaffold(
    body: FigureStep(
      mix: 0.4,
      emoji: '',
      onSlide: _nothing,
      cake: 0,
      onSlideCake: _nothing,
      onPickCake: _nothing,
      onPick: _nothing,
      onBack: _no,
      onNext: _no,
    ),
  );

  group('coloured as it is', () {
    testWidgets('on Home, the week from both sides', (tester) async {
      chip();
      final h = await bootHome(tester);
      await pumpSmall(tester, h, const Scaffold(body: HomeScreen()));
      final [front, back] = stills(tester, find.byType(BothSides));
      final week = {
        for (final m in h.provider.home!.muscles)
          if (m.level > 0) m.id: m.level,
      };
      expect(week, isNotEmpty);
      for (final side in [front, back]) {
        expect({...side.shares}..removeWhere((_, v) => v == 0), week);
      }
      expect((front.side, back.side), (FigureSide.front, FigureSide.back));
      await close(tester);
    });

    testWidgets('as orange as worked, striped while it recovers', (
      tester,
    ) async {
      chip();
      final h = await bootSmall(tester, lifts: _lifts);
      final all = h.provider.home!.muscles;
      final resting = {
        for (final m in all)
          if (m.hoursLeft > 0) m.id,
      };
      expect(resting, isNotEmpty);
      await pumpSmall(tester, h, const MusclesPage());
      expect(live(tester).shares, {for (final m in all) m.id: m.level});
      expect(live(tester).striped, resting);
      // Its bar is striped with it, one with nothing to recover isn't.
      for (final g in h.provider.home!.groups) {
        final bar = tester.widget<WeekBar>(
          find.descendant(
            of: find.byKey(Key('group-${g.id}'), skipOffstage: false),
            matching: find.byType(WeekBar, skipOffstage: false),
          ),
        );
        expect(bar.striped, g.hoursLeft > 0, reason: g.id);
      }
      await close(tester);
    });

    testWidgets('a group by how full each is, from where it is', (
      tester,
    ) async {
      chip();
      final h = await bootSmall(tester, lifts: _lifts);
      final back = await tester.runAsync(
        () => h.service.getMuscleGroup('hamstrings'),
      );
      await openGroup(tester, h, 'hamstrings');
      expect(live(tester).side, FigureSide.back);
      expect(live(tester).focus, isNull);
      expect(live(tester).shares, {
        for (final m in back!.muscles)
          m.id: m.completion > 0 ? m.completion : figureAsked,
      });
      // One picked out is alone on it, with what is left to know of it.
      final one = back.muscles.first.id;
      final row = find.byKey(Key('group-muscle-$one'));
      await tester.ensureVisible(row);
      await tester.tap(row);
      await turn(tester);
      expect(live(tester).focus, {one});
      await close(tester);
    });

    testWidgets('a group with nothing yet still shows where it is', (
      tester,
    ) async {
      chip();
      final h = await bootSmall(tester, lifts: const {'bench_press': (185, 8)});
      await openGroup(tester, h, 'calves');
      expect(live(tester).shares.values.toSet(), {figureAsked});
      await close(tester);
    });

    testWidgets('an exercise by its shares, a pill by its muscles', (
      tester,
    ) async {
      chip();
      final h = await bootSmall(tester, lifts: _lifts);
      for (final (key, side, pill) in [
        ('bench_press', FigureSide.front, 'Chest  '),
        ('barbell_row', FigureSide.back, 'Back  '),
      ]) {
        final trains = {
          for (final w in ExerciseCatalog.of(key)!.trains) w.muscle: w.sets,
        };
        await pumpSmall(tester, h, ExerciseInfoPage(exercise: key));
        expect(live(tester).move, key);
        expect(live(tester).shares, trains);
        expect(live(tester).side, side);
        expect(live(tester).focus, isNull);
        await tester.tap(find.textContaining(pill).first);
        await turn(tester);
        final focus = live(tester).focus!;
        expect(focus, isNotEmpty);
        expect(trains.keys, containsAll(focus));
        expect(focus.length, lessThan(trains.length));
      }
      await close(tester);
    });

    testWidgets('from one side of the screen to the other, between lines', (
      tester,
    ) async {
      chip();
      final h = await bootSmall(tester, lifts: _lifts);
      for (final page in const <Widget>[ExerciseInfoPage(exercise: 'squat')]) {
        await pumpSmall(tester, h, page);
        final figure = find.byType(LiveFigure);
        final screen = tester.getSize(find.byType(Scaffold).last).width;
        expect(tester.getRect(figure).left, 0, reason: '$page');
        expect(tester.getRect(figure).right, screen, reason: '$page');
        final box = tester.widget<Container>(
          find.descendant(of: figure, matching: find.byType(Container)).first,
        );
        final lines = (box.foregroundDecoration! as BoxDecoration).border;
        expect(lines, isA<RowLines>(), reason: '$page');
      }
      await close(tester);
    });

    testWidgets('a row, and the side it has if it only stands', (tester) async {
      chip();
      final h = await bootSmall(tester, lifts: _lifts);
      for (final (key, side) in [
        ('bench_press', FigureSide.front),
        ('barbell_row', FigureSide.back),
      ]) {
        final e = ExerciseCatalog.of(key)!;
        await pumpSmall(tester, h, ExercisePicture(exercise: e));
        final row = tester.widget<FigureRow>(find.byType(FigureRow));
        expect((row.move, row.side), (key, side));
        expect(row.shares, {for (final w in e.trains) w.muscle: w.sets});
      }
      await close(tester);
    });

    testWidgets('ticks, a proposal and whose body it is', (tester) async {
      chip();
      final h = await bootSmall(tester, lifts: _lifts);
      const works = {'soleus': 1.0, 'triceps_long': 0.5};
      for (final page in [ticks(works), card(works)]) {
        await pumpSmall(tester, h, page);
        final both = stills(tester, find.byType(BothSides));
        expect(both.map((s) => s.side), FigureSide.values);
        for (final side in both) {
          expect(side.shares, works);
        }
      }
      await pumpSmall(tester, h, setup);
      expect(tester.widget<LiveFigure>(find.byType(LiveFigure)).mix, 0.4);
      await close(tester);
    });
  });

  testWidgets('setup shows all of its body page on any screen', (tester) async {
    final h = await bootSmall(tester);
    chip();
    for (final (size, text) in const [
      (Size(320, 480), 1.0),
      (Size(360, 560), 1.6),
      (Size(430, 932), 1.0),
      (Size(800, 1200), 1.0),
    ]) {
      await pumpSmall(tester, h, setup, size: size, text: text);
      expect(tester.takeException(), isNull, reason: '$size');
      expect(find.byType(Scrollable), findsNothing);
      for (final slider in find.byType(Slider).evaluate()) {
        expect(find.byWidget(slider.widget).hitTestable(), findsOneWidget);
      }
      expect(find.byType(Slider), findsNWidgets(2));
      expect(tester.getSize(find.byType(LiveFigure)).height, greaterThan(90));
    }
    await close(tester);
  });

  group('where a phone cannot draw it', () {
    // Read for and refused, or only once a picture is asked for.
    for (final late in [false, true]) {
      final when = late ? 'found as it draws' : 'known already';

      Future<void> none(WidgetTester tester) async {
        final broken = FakeChip()
          ..wrong = Exception('no pass')
          ..at = 'pass'
          ..times = 1000;
        FigureMoves.startOver(
          () async => late ? broken.engine : throw StateError('no chip'),
        );
        addTearDown(
          () => FigureMoves.startOver(() async => throw StateError('no chip')),
        );
        if (!late) await FigureMoves.load();
      }

      void noHole() {
        expect(find.byType(FigureStill), findsNothing);
        expect(find.byType(FigureRow), findsNothing);
        expect(find.byType(FigureView), findsNothing);
      }

      testWidgets('Home says what the panel opens: $when', (tester) async {
        final h = await bootHome(tester);
        await none(tester);
        await pumpSmall(
          tester,
          h,
          const Scaffold(body: HomeScreen()),
          size: const Size(320, 568),
          text: 2,
        );
        expect(find.text(copy.musclePage.noFigure), findsOneWidget);
        expect(tester.takeException(), isNull);
        noHole();
        await close(tester);
      });

      testWidgets('the pages say so, and explain no colours: $when', (
        tester,
      ) async {
        final h = await bootSmall(tester, lifts: _lifts);
        await none(tester);
        final said = find.text(copy.liftInfo.noPicture);
        await pumpSmall(tester, h, const MusclesPage());
        expect(said, findsOneWidget);
        expect(find.text(copy.musclePage.legendNone), findsNothing);
        noHole();
        await openGroup(tester, h, 'chest');
        expect(said, findsOneWidget);
        await pumpSmall(
          tester,
          h,
          const ExerciseInfoPage(exercise: 'stomach_vacuum'),
        );
        expect(said, findsOneWidget);
        expect(find.textContaining('hidden under'), findsNothing);
        noHole();
        await close(tester);
      });

      testWidgets('lists and cards close up, setup says so: $when', (
        tester,
      ) async {
        final h = await bootSmall(tester, lifts: _lifts);
        await none(tester);
        final squat = ExerciseCatalog.of('squat')!;
        await pumpSmall(
          tester,
          h,
          Center(child: ExercisePicture(exercise: squat)),
        );
        expect(tester.getSize(find.byType(ExercisePicture)), Size.zero);
        // It is still the way to its page.
        var looked = false;
        await pumpSmall(
          tester,
          h,
          Center(
            child: ExercisePicture(exercise: squat, onTap: () => looked = true),
          ),
        );
        expect(find.byType(Icon), findsOneWidget);
        await tester.tap(find.byType(ExercisePicture));
        expect(looked, isTrue);
        for (final page in [
          ticks(const {'soleus': 1}),
          card(const {'soleus': 1}),
        ]) {
          await pumpSmall(tester, h, page);
          expect(find.byType(BothSides), findsNothing);
          noHole();
        }
        await pumpSmall(tester, h, setup);
        expect(find.text(copy.liftInfo.noPicture), findsOneWidget);
        expect(find.byType(BodySlider), findsOneWidget);
        noHole();
        await close(tester);
      });
    }
  });
}

void _nothing(double _) {}
void _no() {}
