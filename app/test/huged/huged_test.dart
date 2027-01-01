/// 2026 Huged: what is worked out from a year's workouts, and every page of
/// it at phone sizes. Run with --update-goldens to write the pages as
/// pictures under goldens/, to be looked at.
library;

import 'dart:io';

import 'package:fixnum/fixnum.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/group.pb.dart';
import 'package:schlift/gen/workout/v1/settings.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart' show User;
import 'package:schlift/huged/hidden.dart';
import 'package:schlift/huged/huged_screen.dart';
import 'package:schlift/huged/pages.dart';
import 'package:schlift/huged/pictures.dart';
import 'package:schlift/huged/things.dart';
import 'package:schlift/huged/year.dart';
import 'package:schlift/logic/clock.dart';
import 'package:schlift/providers/settings_provider.dart';
import 'package:schlift/services/workout_service.dart';
import 'package:schlift/theme/app_icons.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/provider_harness.dart';

class _NoAccount implements CoreSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('no account');
}

HugedYear _year(
  List<DateTime> starts, {
  GetYearResponse? sums,
  List<YearBro> bros = const [],
  List<String> achievements = const [],
  WeightUnit unit = WeightUnit.WEIGHT_UNIT_LB,
  DateTime? joined,
}) => HugedYear(
  joinedAtMs: joined?.millisecondsSinceEpoch ?? 0,
  year: 2026,
  name: 'sam',
  unit: unit,
  sums: (sums ?? GetYearResponse())
    ..startedAtMs.addAll([
      for (final at in starts) Int64(at.millisecondsSinceEpoch),
    ]),
  bros: bros,
  achievements: achievements,
);

/// A year with something on every page: two runs of six weeks, 88 days off
/// between them.
HugedYear _full({
  double volume = 409160,
  WeightUnit unit = WeightUnit.WEIGHT_UNIT_LB,
}) {
  YearSet set(String key, String name, double lb, int reps, DateTime at) =>
      YearSet(
        exercise: key,
        name: name,
        weight: lb,
        reps: reps,
        atMs: Int64(at.millisecondsSinceEpoch),
      );
  final starts = [
    for (final monday in [DateTime(2026, 7, 20), DateTime(2026, 11, 16)])
      for (var w = 0; w < 6; w++)
        for (final day in [1, if (w.isEven) 3, 5])
          DateTime(
            monday.year,
            monday.month,
            monday.day + w * 7 + day,
            day == 1 ? 18 : 11,
            20,
          ),
  ];
  return _year(
    starts,
    joined: DateTime(2026, 11, 23, 12, 4),
    unit: unit,
    bros: const [(name: 'Alex', workouts: 5), (name: 'Jo', workouts: 5)],
    achievements: const [
      'gainz',
      'streaker',
      'yapfessional',
      'gymmas',
      'squad_goals',
    ],
    sums: GetYearResponse(
      sets: 673,
      volume: volume,
      gymMs: Int64(117000000),
      liftingMs: Int64(27360000),
      yappedMs: Int64(16800000),
      longestRestMs: Int64(1500000),
      longestRestAtMs: Int64(DateTime(2026, 8, 23).millisecondsSinceEpoch),
      mostDone: YearLift(
        exercise: 'squat',
        name: 'Squat',
        workouts: starts.length - 2,
      ),
      grew: YearGrowth(
        percent: 62.4,
        from: set('squat', 'Squat', 185, 5, DateTime(2026, 6)),
        to: set('squat', 'Squat', 300, 5, DateTime(2026, 8, 25)),
        weights: [185, 195, 205, 215, 225, 220, 235, 245, 255, 265, 280, 300],
        newBests: 12,
      ),
      bests: [
        set('squat', 'Squat', 300, 5, DateTime(2026, 8, 25)),
        set('deadlift', 'Deadlift', 275, 5, DateTime(2026, 8, 25)),
        set('bench_press', 'Bench Press', 175, 5, DateTime(2026, 8, 25)),
        set('barbell_row', 'Barbell Row', 155, 5, DateTime(2026, 8, 25)),
        set('overhead_press', 'Overhead Press', 95, 5, DateTime(2026, 8, 25)),
      ],
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  setUpAll(loadFonts);

  test('the year: the time away, the usual day and hour, the streaks', () {
    final y = _full();
    expect(y.away!.days, 80);
    expect(y.usualDay, DateTime.tuesday - 1);
    expect(y.usualHour, 11);
    expect(y.streak, (weeks: 6, times: 2));
    expect(y.length, 365);
    expect(_year([DateTime(2026, 1, 5), DateTime(2026, 1, 25)]).away, isNull);
    // Sunday and the Monday after it are two weeks; clocks going forward
    // between two weeks don't part them.
    final spring = _year([DateTime(2026, 3, 8, 0, 30), DateTime(2026, 3, 9)]);
    expect(spring.streak.weeks, 2);
    expect(_year([]).streak, (weeks: 0, times: 0));
  });

  test('on Home from December 20 to January 10', () {
    expect(hugedOnHome(DateTime(2026, 12, 19, 23, 59)), isFalse);
    expect(hugedOnHome(DateTime(2026, 12, 20)), isTrue);
    expect(hugedYear(DateTime(2026, 12, 20)), 2026);
    expect(hugedOnHome(DateTime(2027, 1, 10, 23, 59)), isTrue);
    expect(hugedYear(DateTime(2027, 1, 10)), 2026);
    expect(hugedOnHome(DateTime(2027, 1, 11)), isFalse);
    // Still on their own page.
    expect(hugedYear(DateTime(2027, 12, 19)), 2026);
  });

  test('the day they joined, only in the year they did', () {
    expect(_full().joined, DateTime(2026, 11, 23));
    expect(_year([], joined: DateTime(2025, 12, 31, 23)).joined, isNull);
    expect(_year([]).joined, isNull);
  });

  test('gym bros are counted by who they are, most first', () {
    final a = User(id: 'a', name: 'Alex');
    final b = User(id: 'b', name: 'Jo');
    final bros = HugedYear.brosOf([
      SessionRoster(partners: [b]),
      SessionRoster(partners: [a, b]),
      SessionRoster(partners: [User(id: 'c')]),
    ]);
    expect(bros, [(name: 'Jo', workouts: 2), (name: 'Alex', workouts: 1)]);
  });

  test('a lift in the middle of a sentence, and more than one of it', () {
    expect(liftInWords('Bench Press'), 'bench press');
    expect(liftInWords('T-Bar Row'), 't-bar row');
    expect(liftsInWords('Bench Press'), 'bench presses');
    expect(liftsInWords('Squat'), 'squats');
    expect(liftsInWords('Cable Fly'), 'cable flies');
    expect(liftsInWords('Kettlebell Swings'), 'kettlebell swings');
  });

  test('the heaviest thing a year is enough for, each with a picture', () {
    expect(Thing.of(0), isNull);
    expect(Thing.of(999), Thing.chickens);
    expect(Thing.of(999)!.said(999), startsWith("That's 333 rotisserie"));
    expect(Thing.of(1000), Thing.piano);
    expect(Thing.of(409160), Thing.jumboJet);
    expect(Thing.of(1e9), Thing.pool);
    for (final thing in Thing.values) {
      expect(hugedThings, contains(thing.name));
    }
  });

  test('one workout has the short of it', () {
    expect(HugedPage.of(_year([DateTime(2026, 5)])), [
      HugedPage.cover,
      HugedPage.times,
      HugedPage.summary,
    ]);
  });

  Future<void> open(WidgetTester tester, HugedYear year, Size size) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => SettingsProvider(WorkoutServiceWrapper(_NoAccount())),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.theme,
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              disableAnimations: true,
              padding: const EdgeInsets.only(top: 40, bottom: 20),
            ),
            child: HugedScreen(year, key: UniqueKey()),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> shoot(WidgetTester tester, String name) async {
    if (!autoUpdateGoldenFiles) return;
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  for (final (name, size) in const [
    ('phone', Size(412, 915)),
    ('small', Size(360, 640)),
    ('tablet', Size(1024, 768)),
  ]) {
    testWidgets('every page fits, on a $name', (tester) async {
      final year = _full();
      await open(tester, year, size);
      final pages = HugedPage.of(year);
      expect(pages, HugedPage.values);
      for (final page in pages) {
        await tester.pump();
        expect(tester.takeException(), isNull, reason: page.name);
        await shoot(tester, '${name}_${page.index}_${page.name}');
        if (page != HugedPage.summary) {
          await tester.tapAt(Offset(size.width * 0.7, size.height * 0.2));
          await tester.pump();
        }
      }
      // Its weights only when asked for.
      expect(find.text(copy.huged.rowWeight), findsNothing);
      await tester.tap(find.text(copy.huged.weightsShow));
      await tester.pump();
      expect(find.text(copy.huged.rowWeight), findsOneWidget);
      await shoot(tester, '${name}_weights');
      await tester.tap(find.text(copy.huged.again));
      await tester.pump();
      expect(find.text(copy.huged.coverGo), findsOneWidget);
    });
  }

  testWidgets('a history imported with Home up shows the year', (tester) async {
    // Early January: last year's is on Home.
    Clock.set(DateTime(2027, 1, 10, 12));
    addTearDown(Clock.reset);
    final h = (await tester.runAsync(ProviderHarness.boot))!;
    addTearDown(h.dispose);
    await tester.runAsync(h.provider.refreshHome);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: h.provider,
        child: Provider.value(
          value: h.service,
          child: MaterialApp(
            theme: AppTheme.theme,
            home: const Scaffold(body: HugedOnHome()),
          ),
        ),
      ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
    }

    await settle();
    expect(find.byType(HugedBand), findsNothing);
    final ago = DateTime.now().difference(DateTime(2026, 12, 20)).inDays;
    await tester.runAsync(() async {
      await h.seedHistory({'squat': (185, 5)}, daysAgo: ago);
      await h.provider.refreshHome();
    });
    await settle();
    expect(find.byType(HugedBand), findsOneWidget);
    expect(find.text('2026 Huged'), findsOneWidget);

    // Put away, it slides off, and stays away when Home is read again.
    final before = tester.getSize(find.byType(HugedOnHome)).height;
    await tester.tap(find.byIcon(AppIcons.close));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getTopLeft(find.byType(HugedBand)).dx, lessThan(0));
    expect(
      tester.getSize(find.byType(HugedOnHome)).height,
      inExclusiveRange(0, before),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await settle();
    expect(find.byType(HugedBand), findsNothing);
    await tester.runAsync(h.provider.refreshHome);
    await settle();
    expect(find.byType(HugedBand), findsNothing);
    expect(await HugedHidden.has(2026, null), isTrue);
    expect(await HugedHidden.has(2027, null), isFalse);
  });

  testWidgets('any page is shared as a story', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final dir = Directory.systemTemp.createTempSync('huged');
    addTearDown(() => dir.deleteSync(recursive: true));
    final shared = <String>[];
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => dir.path,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/share'),
      (call) async {
        final args = call.arguments as Map;
        shared.add((args['paths'] as List).single as String);
        return 'somewhere';
      },
    );
    final year = _full();
    await open(tester, year, const Size(412, 915));
    for (final page in HugedPage.of(year)) {
      await tester.tap(
        page == HugedPage.summary
            ? find.text(copy.share.button)
            : find.byTooltip(copy.share.button),
      );
      // Drawing it takes real time, a step of it at a time.
      for (var i = 0; i < 200 && shared.length <= page.index; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pump();
      expect(shared.last, endsWith('-${page.name}.png'));
      // Its size, from the file's header.
      final png = File(shared.last).readAsBytesSync();
      final header = ByteData.sublistView(png, 16, 24);
      expect((header.getUint32(0), header.getUint32(4)), (1080, 1920));
      if (Platform.environment['HUGED_PICTURES'] case final keep?) {
        File('$keep/${page.index}.png').writeAsBytesSync(png);
      }
      // Sharing a page doesn't turn it.
      if (page != HugedPage.summary) {
        await tester.tapAt(const Offset(300, 180));
        await tester.pump();
      }
    }
  });

  testWidgets('every thing is held up, in either unit', (tester) async {
    for (final thing in Thing.values) {
      final pounds = thing == Thing.chickens ? 900.0 : thing.pounds + 1;
      await open(
        tester,
        _full(volume: pounds, unit: WeightUnit.WEIGHT_UNIT_KG),
        const Size(412, 915),
      );
      for (var i = 0; i < 2; i++) {
        await tester.tapAt(const Offset(300, 180));
        await tester.pump();
      }
      expect(find.text(thing.said(pounds)), findsOneWidget);
      await shoot(tester, 'thing_${thing.name}');
    }
  });
}
