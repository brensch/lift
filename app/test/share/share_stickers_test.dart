/// The share stickers: what a finished workout becomes on them, each
/// drawn in every ink (which fails on any overflow), and a sheet of them
/// and the story the page opens on (goldens under goldens/, to look at).
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fixnum/fixnum.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/gen/workout/v1/settings.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/clock.dart';
import 'package:schlift/logic/exercises.dart';
import 'package:provider/provider.dart';
import 'package:schlift/providers/settings_provider.dart';
import 'package:schlift/share/share_screen.dart';
import 'package:schlift/share/trim_image.dart';
import 'package:schlift/share/share_stickers.dart';
import 'package:schlift/share/record_stickers.dart';
import 'package:schlift/share/sticker_kinds.dart';
import 'package:schlift/share/share_workout.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/theme/app_icons.dart';
import 'package:schlift/widgets/plate_visualization.dart';
import 'package:schlift/theme/app_theme.dart';

import '../support/provider_harness.dart';

const _start = 1796680000000;

/// The sheet as drawn here against the one kept. Processors round the edge
/// of a slanted or shrunk shape differently (86 pixels of the sheet's 1.3
/// million between this repo's machines), so up to 1 in 2000 may differ;
/// anything moved, missing or recoloured is many times that.
class _SheetComparator extends LocalFileComparator {
  _SheetComparator(LocalFileComparator within)
    : super(within.basedir.resolve('share_stickers_test.dart'));

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (result.passed || result.diffPercent <= 1 / 2000) return true;
    throw FlutterError(await generateFailureOutput(result, golden, basedir));
  }
}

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

/// The squat's estimated max of 215 beat its best of 205: the record the
/// core finds for [_response].
final _squatMax = PersonalRecord(
  kind: RecordKind.RECORD_KIND_ESTIMATED_MAX,
  exercise: 'squat',
  value: 215,
  previous: 205,
);

/// StrongLifts B: squat 5×5 at 185 (a best, unless [records] says none),
/// press 5×5 at 50, deadlift 1×5 at 250, a warmup that doesn't count.
GetWorkoutResponse _response({List<PersonalRecord>? records}) {
  final r = GetWorkoutResponse()
    ..records.addAll(records ?? [_squatMax])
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
          ..actualWeight = weight
          // A set every four minutes, forty seconds of lifting.
          ..startedAtMs = Int64(_start + (n - 1) * 240000)
          ..endedAtMs = Int64(_start + (n - 1) * 240000 + 40000),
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
    ..liftingMs = Int64(6 * 60000)
    ..restingMs = Int64(17 * 60000)
    ..yappingMs = Int64(25 * 60000)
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

List<WorkoutHeartRatePoint> _heart() => [
  for (var i = 0; i < 300; i++)
    WorkoutHeartRatePoint()
      ..sampledAtMs = Int64(_start + i * 10000)
      ..bpm = 105 + 35 * math.max(0, math.sin(i / 9)) + (i % 7),
];

ShareWorkout _workout({
  List<String> friends = const ['Sam Lee', 'Alex'],
  List<String> achievements = const [],
}) => ShareWorkout.from(
  response: _response(),
  unit: WeightUnit.WEIGHT_UNIT_LB,
  heartRate: _heart(),
  friends: friends,
  achievements: achievements,
);

/// All but the parts of an achievement shared by itself.
final _ofWorkouts = [
  for (final kind in StickerKind.values)
    if (kind != StickerKind.plate &&
        kind != StickerKind.words &&
        kind != StickerKind.spin)
      kind,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  setUp(_catalog);
  // The workouts here are from 2026, and a date from another year says so.
  setUp(() => Clock.set(DateTime(2026, 12, 12)));
  tearDown(Clock.reset);

  test('a workout is rolled up for the cards', () {
    final w = _workout();
    expect(w.sets, 11);
    expect(w.reps, 55, reason: 'the warmup is not counted');
    expect(w.lifts.first.warmups.map((s) => s.reps), [
      5,
    ], reason: 'the warmup is kept apart, for the summary\'s small circles');
    expect(
      const ShareSet(0, 30, measure: Measure.MEASURE_SECONDS).figure,
      '30s',
    );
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
      response: _response(records: const []),
      unit: WeightUnit.WEIGHT_UNIT_LB,
    ).highlight!;
    expect(none.lift.exercise, 'deadlift');
    expect(none.record, isFalse);
  });

  test('the stickers offered are the ones the workout has', () {
    expect(stickersFor(_workout()).first, StickerKind.records);
    final won = _workout(achievements: const ['n00b']);
    final all = stickersFor(won, spins: true);
    expect(all.take(4), const [
      StickerKind.achievements,
      StickerKind.plate,
      StickerKind.words,
      StickerKind.spin,
    ], reason: 'what it won leads');
    expect(stickersFor(won), isNot(contains(StickerKind.spin)));
    expect(all.last, StickerKind.receipt, reason: 'the receipt is last');
    expect(all, isNot(contains(StickerKind.wordmark)), reason: 'always there');
    expect(
      all.toSet(),
      StickerKind.values.toSet()..remove(StickerKind.wordmark),
    );
    final alone = stickersFor(_workout(friends: const []));
    expect(alone, isNot(contains(StickerKind.together)));
    expect(alone, contains(StickerKind.barbell));
  });

  test('the core\'s records go on their lifts, in its order', () {
    const squat = ShareLift(
      exercise: 'squat',
      name: 'Squat',
      sets: 5,
      reps: 25,
      volumeLb: 4500,
      topWeightLb: 185,
      topReps: 5,
    );
    PersonalRecord record(RecordKind kind, String exercise, double v) =>
        PersonalRecord(kind: kind, exercise: exercise, value: v, previous: 1);
    final records = workoutRecords(
      [squat],
      [
        record(RecordKind.RECORD_KIND_ESTIMATED_MAX, 'squat', 215),
        // A lift not in the workout's lifts, and a kind this app doesn't
        // know: left out.
        record(RecordKind.RECORD_KIND_HEAVIEST, 'press', 60),
        record(RecordKind.RECORD_KIND_UNSPECIFIED, 'squat', 9),
        record(RecordKind.RECORD_KIND_WORKOUT_VOLUME, '', 5750),
      ],
    );
    expect(
      [for (final r in records) (r.kind, r.lift?.exercise, r.value)],
      [
        (RecordKind.RECORD_KIND_ESTIMATED_MAX, 'squat', 215.0),
        (RecordKind.RECORD_KIND_WORKOUT_VOLUME, null, 5750.0),
      ],
    );
  });

  test('a card can feature another lift, never as a record', () {
    final w = _workout();
    final lifts = liftsFor(StickerKind.bestSet, w).map((l) => l.exercise);
    expect(lifts, contains(w.highlight!.lift.exercise));
    final other = lifts.firstWhere((e) => e != w.highlight!.lift.exercise);
    final featured = w.featuring(other);
    expect(featured.highlight!.lift.exercise, other);
    expect(featured.highlight!.record, isFalse);
    expect(identical(w.featuring(null), w), isTrue);
    expect(liftsFor(StickerKind.barbell, w).every((l) => l.barbell), isTrue);
  });

  Future<void> pumpWithFonts(WidgetTester tester, Widget child) async {
    // The settings: the barbell is drawn in its plates' colours and unit.
    final h = (await tester.runAsync(ProviderHarness.boot))!;
    addTearDown(h.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: h.settings,
        child: MaterialApp(theme: AppTheme.theme, home: child),
      ),
    );
    // The bundled fonts, loaded, then laid out again with them (the test
    // binding hears no fonts-changed message to do it).
    await tester.runAsync(GoogleFonts.pendingFonts);
    final app = tester.widget<ChangeNotifierProvider<SettingsProvider>>(
      find.byType(ChangeNotifierProvider<SettingsProvider>),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
  }

  test('a picture is cut down to what is drawn, faint edges and all', () {
    final rgba = Uint8List(6 * 5 * 4);
    expect(drawnBounds(rgba, 6, 5), null);
    void dot(int x, int y, int alpha) => rgba[(y * 6 + x) * 4 + 3] = alpha;
    dot(2, 1, 255);
    dot(4, 3, 1);
    expect(drawnBounds(rgba, 6, 5), const Rect.fromLTRB(2, 1, 5, 4));
  });

  testWidgets('each lift is a pill with its name', (tester) async {
    final w = ShareWorkout(
      id: 'w',
      name: 'B',
      startedAt: DateTime(2026, 12, 5),
      durationMs: 3600000,
      volumeLb: 5000,
      sets: 10,
      reps: 48,
      kcal: 0,
      unit: WeightUnit.WEIGHT_UNIT_LB,
      lifts: const [
        ShareLift(
          exercise: 'squat',
          name: 'Squat',
          sets: 5,
          reps: 25,
          volumeLb: 3125,
          topWeightLb: 125,
          topReps: 5,
          done: [
            ShareSet(125, 5),
            ShareSet(125, 5),
            ShareSet(125, 5),
            ShareSet(125, 5),
            ShareSet(125, 5),
          ],
        ),
        ShareLift(
          exercise: 'bench',
          name: 'Bench Press',
          sets: 5,
          reps: 23,
          volumeLb: 2185,
          topWeightLb: 95,
          topReps: 5,
          done: [
            ShareSet(95, 4, hit: false),
            ShareSet(95, 4, hit: false),
            ShareSet(95, 5),
            ShareSet(95, 5),
            ShareSet(95, 5),
          ],
        ),
      ],
      highlight: null,
      muscles: const [],
      bpm: const [],
      friends: const [],
    );
    await pumpWithFonts(
      tester,
      Sticker(kind: StickerKind.pills, workout: w, ink: StickerInk.dark),
    );
    expect(find.text('SQUAT'), findsOneWidget);
    expect(find.text('BENCH PRESS'), findsOneWidget);
  });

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
                      for (final kind in _ofWorkouts)
                        Sticker(
                          kind: kind,
                          workout: _workout(
                            achievements: const ['nice', 'dat_ass'],
                          ),
                          ink: ink,
                          weights: weights,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
          if (weights && ink == StickerInk.dark) {
            final usual = goldenFileComparator;
            if (usual is LocalFileComparator && !autoUpdateGoldenFiles) {
              goldenFileComparator = _SheetComparator(usual);
              addTearDown(() => goldenFileComparator = usual);
            }
            await expectLater(
              find.byKey(const Key('sheet')),
              matchesGoldenFile('goldens/stickers.png'),
            );
          }
        },
      );
    }
  }

  group('the share page', () {
    late ProviderHarness h;
    final calls = <MethodCall>[];
    setUp(() async {
      resetShareCards();
      h = await ProviderHarness.boot();
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('schlift/images'), (
            call,
          ) async {
            calls.add(call);
            return true;
          });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => Directory.systemTemp.path,
          );
    });
    tearDown(() => h.dispose());

    Future<void> open(
      WidgetTester tester, {
      ShareWorkout? workout,
      String? record,
      String? achievement,
    }) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: h.settings,
          child: MaterialApp(
            theme: AppTheme.theme,
            home: ShareScreen(
              workout: workout ?? _workout(friends: const []),
              record: record,
              achievement: achievement,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder card(StickerKind kind) => find.byKey(ValueKey(kind));

    /// Whether [kind]'s card is the one picked: its tick shows.
    bool picked(WidgetTester tester, StickerKind kind) => find
        .descendant(of: card(kind), matching: find.byIcon(AppIcons.check))
        .evaluate()
        .isNotEmpty;

    testWidgets('opened on a record: the records card, with it alone', (
      tester,
    ) async {
      final workout = ShareWorkout.from(
        response: _response(
          records: [
            _squatMax,
            PersonalRecord(
              kind: RecordKind.RECORD_KIND_WORKOUT_VOLUME,
              value: 7000,
              previous: 6000,
            ),
          ],
        ),
        unit: WeightUnit.WEIGHT_UNIT_LB,
      );
      final volume = workout.records.last;
      await open(tester, workout: workout, record: volume.key);
      expect(picked(tester, StickerKind.records), isTrue);
      Finder on(String text) => find.descendant(
        of: card(StickerKind.records),
        matching: find.textContaining(text, findRichText: true),
      );
      expect(on(recordName(volume.kind)), findsOneWidget);
      expect(on(recordName(_squatMax.kind)), findsNothing);
    });

    testWidgets('opened on a record, it is at the records under any '
        'achievements', (tester) async {
      final workout = ShareWorkout.from(
        response: _response(records: [_squatMax]),
        unit: WeightUnit.WEIGHT_UNIT_LB,
        achievements: const ['nice', 'dat_ass'],
      );
      final grid = find.byType(GridView);
      await open(tester, workout: workout);
      expect(
        tester.getTopLeft(card(StickerKind.achievements)).dy,
        greaterThanOrEqualTo(tester.getTopLeft(grid).dy),
      );
      await tester.pumpWidget(const SizedBox());

      await open(tester, workout: workout, record: workout.records.single.key);
      expect(picked(tester, StickerKind.records), isTrue);
      final (page, records) = (
        tester.getRect(grid),
        tester.getRect(card(StickerKind.records)),
      );
      expect(records.top, closeTo(page.top + 4, 1));
      expect(records.bottom, lessThanOrEqualTo(page.bottom));
    });

    testWidgets('opened from an achievement, its card shows it alone', (
      tester,
    ) async {
      await open(
        tester,
        workout: _workout(achievements: const ['nice', 'dat_ass']),
        achievement: 'dat_ass',
      );
      expect(picked(tester, StickerKind.achievements), isTrue);
      Finder on(String text) => find.descendant(
        of: card(StickerKind.achievements),
        matching: find.text(text),
      );
      final c = copy.achievements;
      expect(on(c.datAss.name), findsOneWidget);
      expect(on(c.datAss.said), findsOneWidget);
      expect(on(c.nice.name), findsNothing);
      // So do its parts.
      expect(
        tester
            .widgetList<Sticker>(find.byType(Sticker))
            .where(
              (s) => s.kind == StickerKind.plate || s.kind == StickerKind.words,
            )
            .map((s) => s.workout.achievements),
        [
          ['dat_ass'],
          ['dat_ass'],
        ],
      );
    });

    testWidgets('a card for each sticker, the records first and picked', (
      tester,
    ) async {
      await open(tester);
      // The records' card first: top left.
      final receipt = tester.getTopLeft(card(StickerKind.records));
      for (final kind in stickersFor(_workout(friends: const []))) {
        final at = card(kind).evaluate().isEmpty
            ? null
            : tester.getTopLeft(card(kind));
        if (at == null) continue;
        expect(at.dy, greaterThanOrEqualTo(receipt.dy));
        if (at.dy == receipt.dy) {
          expect(at.dx, greaterThanOrEqualTo(receipt.dx));
        }
      }
      expect(picked(tester, StickerKind.records), isTrue);
      // Each card has one sticker, and the mark unless it carries its own.
      expect(
        find.byWidgetPredicate(
          (w) => w is Sticker && w.kind == StickerKind.badge,
        ),
        findsOneWidget,
      );
      await tester.tap(card(StickerKind.badge));
      await tester.pump();
      expect(picked(tester, StickerKind.badge), isTrue);
      expect(picked(tester, StickerKind.records), isFalse);
    });

    testWidgets('a card\'s options change how its sticker is drawn', (
      tester,
    ) async {
      await open(tester);
      await tester.scrollUntilVisible(card(StickerKind.bestSet), 200);
      final gear = find.byTooltip(
        '${copy.share.options}: ${StickerKind.bestSet.label}',
      );
      await tester.ensureVisible(gear);
      await tester.pumpAndSettle();
      await tester.tap(gear);
      await tester.pumpAndSettle();
      await tester.tap(find.text(copy.share.inkOrange));
      await tester.pump();
      // The lift's chip (the receipt behind shows the name too).
      await tester.tap(
        find.descendant(
          of: find.byType(ChoiceChip),
          matching: find.text('Overhead press'),
        ),
      );
      await tester.pump();
      await tester.tap(find.text(copy.share.showWeights));
      await tester.pumpAndSettle();
      // The options are a page over the cards: back to them.
      await tester.pageBack();
      await tester.pumpAndSettle();
      final sticker = tester.widget<Sticker>(
        find.byWidgetPredicate(
          (w) =>
              w is Sticker &&
              w.kind == StickerKind.bestSet &&
              w.workout.highlight?.lift.exercise == 'press',
        ),
      );
      expect(sticker.ink, StickerInk.orange);
      expect(sticker.weights, isFalse);
    });

    testWidgets('the barbell is white, its lift and weight under it', (
      tester,
    ) async {
      await open(tester);
      await tester.scrollUntilVisible(card(StickerKind.barbell), 200);
      bool coloured() =>
          tester
              .widget<HalfBarbell>(
                find
                    .descendant(
                      of: card(StickerKind.barbell),
                      matching: find.byType(HalfBarbell),
                    )
                    .first,
              )
              .solid ==
          null;
      expect(coloured(), isFalse);
      // Under the bar: the lift and its weight.
      expect(
        find.descendant(
          of: card(StickerKind.barbell),
          matching: find.text('Squat'),
        ),
        findsOneWidget,
      );
      final gear = find.byTooltip(
        '${copy.share.options}: ${StickerKind.barbell.label}',
      );
      await tester.ensureVisible(gear);
      await tester.pumpAndSettle();
      await tester.tap(gear);
      await tester.pumpAndSettle();
      await tester.tap(find.text(copy.share.plateColours));
      await tester.pumpAndSettle();
      // The options are a page over the cards: back to them.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(coloured(), isTrue);
      await tester.ensureVisible(gear);
      await tester.pumpAndSettle();
      await tester.tap(gear);
      await tester.pumpAndSettle();
      await tester.tap(find.text(copy.share.inkLight));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(coloured(), isFalse);
    });

    testWidgets('save and copy hand the picked card over as a PNG', (
      tester,
    ) async {
      // Drawing the PNG takes real time, more on a busy machine.
      Future<void> handedOver(int count) async {
        final waited = Stopwatch()..start();
        while (calls.length < count && waited.elapsed.inSeconds < 10) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      }

      await open(tester);
      await tester.runAsync(() async {
        await tester.tap(find.text(copy.share.save));
        await handedOver(1);
      });
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text(copy.share.copy));
        await handedOver(2);
      });
      await tester.pumpAndSettle();
      expect(calls.map((c) => c.method), ['saveToPhotos', 'copyImage']);
      final path = (calls.first.arguments as Map)['path'] as String;
      expect(path, endsWith('-records.png'));
      expect(path, contains('/share/'));
      final bytes = File(path).readAsBytesSync();
      final image = await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(bytes);
        return (await codec.getNextFrame()).image;
      });
      // Large, for a story to blow up, but no larger than a phone can draw;
      // and no more than the sticker: drawn on up to every side.
      expect(image!.width, greaterThan(1080));
      expect(math.max(image.width, image.height), lessThanOrEqualTo(4096));
      final pixels = await tester.runAsync(image.toByteData);
      expect(
        drawnBounds(pixels!.buffer.asUint8List(), image.width, image.height),
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      );
    });
  });
}
