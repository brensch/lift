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
import 'package:schlift/share/share_stickers.dart';
import 'package:schlift/share/share_workout.dart';
import 'package:schlift/theme/app_theme.dart';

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
    expect(stickersFor(_workout()), StickerKind.values);
    final alone = stickersFor(_workout(friends: const []));
    expect(alone, isNot(contains(StickerKind.together)));
    expect(alone, contains(StickerKind.barbell));
  });

  test('a story opens with the mark, the best set and the numbers', () {
    final kinds = openingStickers(
      _workout(friends: const []),
      StickerInk.dark,
    ).map((s) => s.kind);
    expect(kinds, [
      StickerKind.wordmark,
      StickerKind.bestSet,
      StickerKind.barbell,
      StickerKind.stats,
    ]);
    expect(
      openingStickers(_workout(), StickerInk.dark).map((s) => s.kind),
      contains(StickerKind.together),
    );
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
}
