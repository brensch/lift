/// The share stickers: what a finished workout becomes on them, each
/// drawn in every ink (which fails on any overflow), and a sheet of them
/// and the story the page opens on (goldens under goldens/, to look at).
library;

import 'dart:math' as math;

import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/gen/workout/v1/settings.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/exercises.dart';
import 'package:provider/provider.dart';
import 'package:schlift/share/share_screen.dart';
import 'package:schlift/share/share_stickers.dart';
import 'package:schlift/share/share_workout.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/theme/app_icons.dart';
import 'package:schlift/theme/app_theme.dart';

import '../support/provider_harness.dart';

const _start = 1796680000000;

void _catalog() {
  MuscleCatalog.set([
    for (final (key, name) in [
      ('quads', 'Quads'),
      ('glutes', 'Glutes'),
      ('hamstrings', 'Hams'),
      ('back', 'Back'),
      ('delts', 'Delts'),
      ('triceps', 'Triceps'),
      ('traps', 'Traps'),
    ])
      MuscleInfo()
        ..key = key
        ..shortName = name
        ..name = name,
  ]);
  ExerciseCatalog.setProgram([
    const CatalogExercise(
      key: 'squat',
      name: 'Squat',
      shortName: 'Squat',
      equipment: EquipmentKind.EQUIPMENT_KIND_BARBELL,
      weights: [MuscleShare('quads', 1), MuscleShare('glutes', 1)],
    ),
    const CatalogExercise(
      key: 'press',
      name: 'Overhead press',
      shortName: 'Press',
      equipment: EquipmentKind.EQUIPMENT_KIND_BARBELL,
      weights: [MuscleShare('delts', 1), MuscleShare('triceps', 0.5)],
    ),
    const CatalogExercise(
      key: 'deadlift',
      name: 'Deadlift',
      shortName: 'Deadlift',
      equipment: EquipmentKind.EQUIPMENT_KIND_BARBELL,
      weights: [
        MuscleShare('hamstrings', 1),
        MuscleShare('back', 1),
        MuscleShare('glutes', 0.5),
        MuscleShare('traps', 0.5),
      ],
    ),
  ]);
}

/// StrongLifts B: squat 5×5 at 185 (a best), press 5×5 at 50, deadlift
/// 1×5 at 250, a warmup that doesn't count.
GetWorkoutResponse _response() {
  final r = GetWorkoutResponse()
    ..workout = (Workout()
      ..id = 'w1'
      ..name = 'StrongLifts B'
      ..startedAtMs = Int64(_start)
      ..endedAtMs = Int64(_start + 48 * 60000));
  var n = 0;
  void sets(String exercise, int count, double weight, {bool warmup = false}) {
    for (var i = 0; i < count; i++) {
      final id = 'p${n++}';
      r.proposedSets.add(
        ProposedSet()
          ..id = id
          ..workoutId = 'w1'
          ..exercise = exercise
          ..targetReps = 5
          ..targetWeight = weight
          ..warmup = warmup,
      );
      r.completedSets.add(
        CompletedSet()
          ..id = 'c$id'
          ..workoutId = 'w1'
          ..proposedSetId = id
          ..actualReps = 5
          ..actualWeight = weight,
      );
    }
  }

  sets('squat', 1, 95, warmup: true);
  sets('squat', 5, 185);
  sets('press', 5, 50);
  sets('deadlift', 1, 250);
  r.summary = WorkoutSummary()
    ..totalVolume = 7125
    ..durationMs = Int64(48 * 60000 + 12000)
    ..kcal = 312
    ..exercises.addAll([
      ExerciseSummary()
        ..exercise = 'squat'
        ..name = 'Squat'
        ..totalSets = 5
        ..totalReps = 25
        ..totalVolume = 4625
        ..heaviestSetWeight = 185,
      ExerciseSummary()
        ..exercise = 'deadlift'
        ..name = 'Deadlift'
        ..totalSets = 1
        ..totalReps = 5
        ..totalVolume = 1250
        ..heaviestSetWeight = 250,
      ExerciseSummary()
        ..exercise = 'press'
        ..name = 'Overhead press'
        ..totalSets = 5
        ..totalReps = 25
        ..totalVolume = 1250
        ..heaviestSetWeight = 50,
    ]);
  return r;
}

GetExerciseProgressResponse _progress({required double squatNow}) =>
    GetExerciseProgressResponse()
      ..exercises.addAll([
        ExerciseProgress()
          ..exercise = 'squat'
          ..points.addAll([
            ExerciseProgressPoint()
              ..workoutId = 'w0'
              ..estimatedMax = 205,
            ExerciseProgressPoint()
              ..workoutId = 'w1'
              ..estimatedMax = squatNow,
          ]),
        ExerciseProgress()
          ..exercise = 'deadlift'
          ..points.addAll([
            ExerciseProgressPoint()
              ..workoutId = 'w0'
              ..estimatedMax = 300,
            ExerciseProgressPoint()
              ..workoutId = 'w1'
              ..estimatedMax = 290,
          ]),
      ]);

List<WorkoutHeartRatePoint> _heart() => [
  for (var i = 0; i < 300; i++)
    WorkoutHeartRatePoint()
      ..sampledAtMs = Int64(_start + i * 10000)
      ..bpm = 105 + 35 * math.max(0, math.sin(i / 9)) + (i % 7),
];

ShareWorkout _workout({List<String> friends = const ['Sam Lee', 'Alex']}) =>
    ShareWorkout.from(
      response: _response(),
      unit: WeightUnit.WEIGHT_UNIT_LB,
      heartRate: _heart(),
      friends: friends,
      progress: _progress(squatNow: 215),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  setUp(_catalog);

  test('a workout is rolled up for the cards', () {
    final w = _workout();
    expect(w.sets, 11);
    expect(w.reps, 55, reason: 'the warmup is not counted');
    expect(w.lifts.map((l) => l.name), ['Squat', 'Deadlift', 'Overhead press']);
    expect(w.lifts.first.topWeightLb, 185);
    expect(w.lifts.first.topReps, 5);
    expect(w.lifts.first.barbell, isTrue);
    expect(w.friends, ['Sam', 'Alex']);
    expect(w.muscles.first, ('Glutes', 5.5));
    expect(w.muscles.map((m) => m.$1), contains('Traps'));
    expect(w.avgBpm, isNotNull);
  });

  test('a lift whose max beats every session before is the record', () {
    final record = _workout().highlight!;
    expect(record.lift.exercise, 'squat');
    expect(record.record, isTrue);
    // No better than before: the heaviest set, not a record.
    final none = ShareWorkout.from(
      response: _response(),
      unit: WeightUnit.WEIGHT_UNIT_LB,
      progress: _progress(squatNow: 200),
    ).highlight!;
    expect(none.lift.exercise, 'deadlift');
    expect(none.record, isFalse);
  });

  test('the stickers offered are the ones the workout has', () {
    final all = stickersFor(_workout());
    expect(all.first, StickerKind.receipt, reason: 'the receipt leads');
    expect(all, isNot(contains(StickerKind.wordmark)), reason: 'always there');
    expect(
      all.toSet(),
      StickerKind.values.toSet()..remove(StickerKind.wordmark),
    );
    final alone = stickersFor(_workout(friends: const []));
    expect(alone, isNot(contains(StickerKind.together)));
    expect(alone, contains(StickerKind.barbell));
  });

  test('a story opens with only the mark, in the bottom right corner', () {
    final opening = openingStickers(_workout(), StickerInk.dark);
    expect(opening.map((s) => s.kind), [StickerKind.wordmark]);
    expect(opening.single.at.dx, greaterThan(StoryCanvas.size.width / 2));
    expect(opening.single.at.dy, greaterThan(StoryCanvas.size.height * 0.9));
  });

  test('a photo always covers the story, however far it is dragged', () {
    const story = StoryCanvas.size;
    // Wider than the story: it fills the height and slides sideways.
    var frame = const PhotoFrame(aspect: 4 / 3);
    frame = frame.moved(const Offset(-5000, 5000), 1, story);
    final r = frame.rect(story);
    expect(r.height, story.height);
    expect(r.right, story.width);
    expect(r.top, 0);
    // Zoomed past the limit: held at it.
    frame = frame.moved(Offset.zero, 100, story);
    expect(frame.zoom, PhotoFrame.maxZoom);
  });

  Color plate(double p) =>
      p >= 45 ? const Color(0xFF1F4FD1) : const Color(0xFFD99A00);

  Future<void> pumpWithFonts(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(MaterialApp(theme: AppTheme.theme, home: child));
    // The bundled fonts, loaded, then laid out again with them (the test
    // binding hears no fonts-changed message to do it).
    await tester.runAsync(GoogleFonts.pendingFonts);
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
  }

  for (final ink in StickerInk.values) {
    for (final weights in [true, false]) {
      testWidgets(
        'every sticker in ${ink.name}${weights ? '' : ', no weights'}',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 3600);
          tester.view.devicePixelRatio = 2;
          addTearDown(tester.view.reset);
          await pumpWithFonts(
            tester,
            RepaintBoundary(
              key: const Key('sheet'),
              child: Material(
                color: ink == StickerInk.light
                    ? const Color(0xFF333333)
                    : const Color(0xFFDBDAD2),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      for (final kind in StickerKind.values)
                        Sticker(
                          kind: kind,
                          workout: _workout(),
                          ink: ink,
                          weights: weights,
                          plateColor: plate,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
          if (weights && ink == StickerInk.dark) {
            await expectLater(
              find.byKey(const Key('sheet')),
              matchesGoldenFile('goldens/stickers.png'),
            );
          }
        },
      );
    }
  }

  testWidgets('the story a workout opens on', (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final w = _workout();
    await pumpWithFonts(
      tester,
      Center(
        child: RepaintBoundary(
          key: const Key('story'),
          child: SizedBox.fromSize(
            size: StoryCanvas.size,
            child: ColoredBox(
              color: const Color(0xFFDBDAD2),
              child: Stack(
                children: [
                  for (final s in openingStickers(w, StickerInk.dark))
                    Positioned(
                      left: s.at.dx,
                      top: s.at.dy,
                      child: FractionalTranslation(
                        translation: const Offset(-0.5, -0.5),
                        child: Transform.scale(
                          scale: s.scale,
                          child: Sticker(
                            kind: s.kind,
                            workout: w,
                            ink: s.ink,
                            plateColor: plate,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await expectLater(
      find.byKey(const Key('story')),
      matchesGoldenFile('goldens/story.png'),
    );
  });

  group('the story editor, by hand', () {
    late ProviderHarness h;
    setUp(() async => h = await ProviderHarness.boot());
    tearDown(() => h.dispose());

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: h.settings,
          child: MaterialApp(
            theme: AppTheme.theme,
            home: ShareScreen(workout: _workout(friends: const [])),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// The sticker of [kind] in the story (not a tray tile, not the copy
    /// drawn while it's held).
    Finder placed(StickerKind kind) => find.byWidgetPredicate(
      (w) => w is Sticker && w.kind == kind && w.key is GlobalKey,
    );

    /// [kind] added from the tray, to the middle of the story.
    Future<Finder> add(WidgetTester tester, StickerKind kind) async {
      final tile = find.byTooltip(kind.label);
      await tester.scrollUntilVisible(
        tile,
        80,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(tile);
      await tester.pumpAndSettle();
      return placed(kind);
    }

    /// Where the sticker is drawn on screen: its corners, turned and
    /// scaled as it is.
    Rect drawn(WidgetTester tester, Finder f) {
      final box = tester.renderObject<RenderBox>(f);
      final corners = [
        Offset.zero,
        box.size.topRight(Offset.zero),
        box.size.bottomLeft(Offset.zero),
        box.size.bottomRight(Offset.zero),
      ].map(box.localToGlobal);
      return Rect.fromPoints(
        Offset(
          corners.map((c) => c.dx).reduce(math.min),
          corners.map((c) => c.dy).reduce(math.min),
        ),
        Offset(
          corners.map((c) => c.dx).reduce(math.max),
          corners.map((c) => c.dy).reduce(math.max),
        ),
      );
    }

    testWidgets('it opens with only the mark, and the receipt leads the tray', (
      tester,
    ) async {
      await open(tester);
      expect(
        find.byWidgetPredicate((w) => w is Sticker && w.key is GlobalKey),
        findsOneWidget,
      );
      expect(placed(StickerKind.wordmark), findsOneWidget);
      final first = find
          .descendant(of: find.byType(ListView), matching: find.byType(Tooltip))
          .first;
      expect(tester.widget<Tooltip>(first).message, StickerKind.receipt.label);
    });

    testWidgets('the receipt moves with the finger, held anywhere in it', (
      tester,
    ) async {
      await open(tester);
      final receipt = await add(tester, StickerKind.receipt);
      final before = drawn(tester, receipt);
      // Its very corner, where the paper is torn away and nothing drawn.
      final finger = await tester.startGesture(
        before.bottomRight - const Offset(3, 3),
      );
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(const Offset(-3, -6));
        await tester.pump();
      }
      await finger.up();
      await tester.pumpAndSettle();
      final after = drawn(tester, receipt);
      expect(after.center.dx, closeTo(before.center.dx - 30, 1));
      expect(after.center.dy, closeTo(before.center.dy - 60, 1));
    });

    testWidgets(
      'a second finger anywhere turns and sizes what the first holds',
      (tester) async {
        await open(tester);
        final stats = await add(tester, StickerKind.stats);
        final before = drawn(tester, stats);
        expect(before.width, greaterThan(before.height));
        final one = await tester.startGesture(before.center);
        await tester.pump();
        // The second finger well off the sticker, below it.
        final two = await tester.startGesture(
          before.center + const Offset(0, 60),
        );
        await tester.pump();
        // Turned a quarter and spread to twice as far apart.
        for (var i = 1; i <= 10; i++) {
          final a = math.pi / 2 * i / 10;
          final r = 60 * (1 + i / 10);
          await two.moveTo(
            before.center + Offset(-math.sin(a) * r, math.cos(a) * r),
          );
          await tester.pump();
        }
        await two.up();
        await one.up();
        await tester.pumpAndSettle();
        final after = drawn(tester, stats);
        // A quarter turn stands it on end; twice as big.
        expect(after.height, closeTo(before.width * 2, 4));
        expect(after.width, closeTo(before.height * 2, 4));
      },
    );

    testWidgets('a finger lifted of two, the other carries on from there', (
      tester,
    ) async {
      await open(tester);
      final stats = await add(tester, StickerKind.stats);
      final start = drawn(tester, stats).center;
      final one = await tester.startGesture(start);
      final two = await tester.startGesture(start + const Offset(80, 0));
      for (var i = 0; i < 5; i++) {
        await one.moveBy(const Offset(0, 10));
        await two.moveBy(const Offset(0, 10));
        await tester.pump();
      }
      await two.up();
      await tester.pump();
      final held = find.byWidgetPredicate(
        (w) => w is Sticker && w.kind == StickerKind.stats && w.key == null,
      );
      final lifted = drawn(tester, held.first).center;
      for (var i = 0; i < 5; i++) {
        await one.moveBy(const Offset(0, 10));
        await tester.pump();
      }
      await one.up();
      await tester.pumpAndSettle();
      final after = drawn(tester, stats).center;
      expect(after.dy, closeTo(lifted.dy + 50, 1));
      expect(after.dx, closeTo(lifted.dx, 1));
    });

    testWidgets('a sticker dropped on the bin is gone', (tester) async {
      await open(tester);
      final stats = await add(tester, StickerKind.stats);
      final from = drawn(tester, stats).center;
      final finger = await tester.startGesture(from);
      await tester.pump();
      await finger.moveBy(const Offset(0, 20));
      await tester.pump();
      final to = tester.getCenter(find.byIcon(AppIcons.delete).last);
      for (var i = 1; i <= 10; i++) {
        await finger.moveTo(Offset.lerp(from, to, i / 10)!);
        await tester.pump(const Duration(milliseconds: 30));
      }
      await tester.pumpAndSettle();
      await finger.up();
      await tester.pumpAndSettle();
      expect(placed(StickerKind.stats), findsNothing);
    });

    testWidgets('the mark moves but never goes', (tester) async {
      await open(tester);
      final mark = placed(StickerKind.wordmark);
      final from = drawn(tester, mark).center;
      final finger = await tester.startGesture(from);
      await tester.pump();
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(const Offset(-10, -10));
        await tester.pump();
      }
      // No bin for it.
      expect(find.byIcon(AppIcons.delete), findsNothing);
      await finger.up();
      await tester.pumpAndSettle();
      expect(drawn(tester, mark).center.dx, closeTo(from.dx - 100, 1));
      // Its options have no Remove.
      await tester.tap(mark);
      await tester.pumpAndSettle();
      expect(find.text(copy.share.straighten), findsOneWidget);
      expect(find.text(copy.share.remove), findsNothing);
    });
  });
}
