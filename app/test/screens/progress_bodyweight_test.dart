import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/logic/exercises.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/body_weight_provider.dart';
import 'package:schlift/screens/progress_screen.dart';
import 'package:schlift/services/account_sync.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/workout_service.dart';
import 'package:schlift/theme/app_theme.dart';

import '../support/provider_harness.dart';

/// Progress opens on the person's body weight: the latest, above every
/// lift, or with none yet a row that enters one.
void main() {
  const squat = 'squat';

  Future<(ProviderHarness, BodyWeightProvider)> boot(
    WidgetTester tester, {
    Map<String, (double, int)> lifts = const {},
    double? weighedKg,
    List<(double, Duration)> weighings = const [],
  }) async {
    final grpc = GrpcClient(host: '127.0.0.1', port: 1);
    final auth = AuthProvider(
      authService: AuthService(grpcClient: grpc),
      grpcClient: grpc,
    );
    final booted = (await tester.runAsync(() async {
      final h = await ProviderHarness.boot();
      if (lifts.isNotEmpty) await h.seedHistory(lifts);
      final now = DateTime.now().millisecondsSinceEpoch;
      if (weighedKg != null) {
        await h.service.recordBodyWeight(
          weighedKg,
          measuredAtMs: now - 3600000,
        );
      }
      // Each (kg, how long ago), oldest first.
      for (final (kg, ago) in weighings) {
        await h.service.recordBodyWeight(
          kg,
          measuredAtMs: now - ago.inMilliseconds,
        );
      }
      await h.settings.load();
      final bodyWeight = BodyWeightProvider(h.service, auth);
      await bodyWeight.load();
      return (h, bodyWeight);
    }))!;
    final (h, bodyWeight) = booted;
    addTearDown(h.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<WorkoutServiceWrapper>.value(value: h.service),
          ChangeNotifierProvider.value(value: h.settings),
          ChangeNotifierProvider(create: (_) => AccountSync(grpc)),
          ChangeNotifierProvider.value(value: bodyWeight),
          ChangeNotifierProvider.value(value: h.provider),
        ],
        child: MaterialApp(theme: AppTheme.theme, home: const ProgressScreen()),
      ),
    );
    await settle(tester);
    return booted;
  }

  testWidgets('the body weight is the first item, in the user\'s unit', (
    tester,
  ) async {
    await boot(tester, lifts: {squat: (185, 5)}, weighedKg: 80);

    final row = find.byKey(const ValueKey('progress-bodyweight'));
    expect(row, findsOneWidget);
    // 80 kg, in pounds: the account's unit.
    expect(find.text('176.4 lb'), findsOneWidget);
    expect(
      find.textContaining(copy.progress.bodyweightMeasured.split(' ').first),
      findsOneWidget,
    );
    final lift = find.text(exerciseShortName(squat));
    expect(lift, findsOneWidget);
    expect(
      tester.getTopLeft(row).dy,
      lessThan(tester.getTopLeft(lift).dy),
      reason: 'above every lift',
    );
  });

  testWidgets('with no weight yet, a tap enters one', (tester) async {
    final (_, bodyWeight) = await boot(tester);

    expect(find.text(copy.progress.bodyweight), findsOneWidget);
    expect(find.text(copy.progress.bodyweightNone), findsOneWidget);
    expect(find.text(copy.progress.bodyweightAdd), findsOneWidget);
    // Still there with no workout done.
    expect(find.text(copy.progress.empty), findsOneWidget);

    await tester.tap(find.text(copy.progress.bodyweight));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '180');
    await tester.tap(find.text(copy.settings.save));
    await settle(tester);

    expect(bodyWeight.readings, hasLength(1));
    expect(bodyWeight.kg, closeTo(81.6, 0.05), reason: '180 lb');
    expect(find.text('180.0 lb'), findsOneWidget);
    expect(find.text(copy.progress.bodyweightNone), findsNothing);
  });

  group('the body weight chart', () {
    final card = find.byKey(const ValueKey('progress-bodyweight'));
    final chart = find.descendant(
      of: card,
      matching: find.byType(ScatterChart),
    );
    final labels = find.descendant(of: chart, matching: find.byType(Text));
    final caption = find.byKey(const ValueKey('progress-bodyweight-measured'));

    /// The dates along the bottom, and where each is.
    List<(String, Rect)> axis(WidgetTester tester) => [
      for (final e in labels.evaluate())
        ((e.widget as Text).data!, tester.getRect(find.byWidget(e.widget))),
    ];

    /// Every date once, none on another or on the caption, the caption
    /// above the dates' row, and the latest dot drawn whole.
    void looksRight(WidgetTester tester) {
      expect(chart, findsOneWidget);
      final dates = axis(tester);
      expect(dates, isNotEmpty);
      final texts = [for (final (t, _) in dates) t];
      expect(texts.toSet().length, texts.length, reason: 'no date twice');
      for (var i = 0; i < dates.length; i++) {
        for (var j = i + 1; j < dates.length; j++) {
          expect(
            dates[i].$2.overlaps(dates[j].$2),
            isFalse,
            reason: '${dates[i].$1} and ${dates[j].$1} collide',
          );
        }
      }
      final said = tester.getRect(caption);
      for (final (text, rect) in dates) {
        expect(said.overlaps(rect), isFalse, reason: 'caption on $text');
        expect(
          said.bottom,
          lessThanOrEqualTo(rect.top),
          reason: 'the caption is level with the dots, not the dates',
        );
      }

      // The latest dot, in pixels on the plot: a radius in from each edge.
      final data = tester.widget<ScatterChart>(chart).data;
      final size = tester.getSize(chart);
      final plotHeight = size.height - 16;
      final last = data.scatterSpots.reduce((a, b) => a.x > b.x ? a : b);
      final px = (last.x - data.minX) / (data.maxX - data.minX) * size.width;
      final py = (data.maxY - last.y) / (data.maxY - data.minY) * plotHeight;
      const radius = 3.5;
      expect(px, inInclusiveRange(radius, size.width - radius));
      expect(py, inInclusiveRange(radius, plotHeight - radius));
    }

    testWidgets('one reading: one whole dot, no date twice', (tester) async {
      await boot(tester, weighings: [(80, const Duration(minutes: 1))]);
      looksRight(tester);
      expect(
        tester.widget<ScatterChart>(chart).data.scatterSpots,
        hasLength(1),
      );
    });

    testWidgets('one reading beside lifts: no date twice', (tester) async {
      await boot(
        tester,
        lifts: {squat: (185, 5)},
        weighings: [(80, const Duration(minutes: 1))],
      );
      looksRight(tester);
    });

    testWidgets('two readings the same day: no date twice', (tester) async {
      await boot(
        tester,
        weighings: [
          (80, const Duration(hours: 3)),
          (79.5, const Duration(minutes: 1)),
        ],
      );
      looksRight(tester);
    });

    testWidgets('readings over months: the start, the middle and the end', (
      tester,
    ) async {
      await boot(
        tester,
        weighings: [
          (84, const Duration(days: 120)),
          (82, const Duration(days: 60)),
          (80, const Duration(days: 2)),
        ],
      );
      looksRight(tester);
      expect(axis(tester), hasLength(3));
    });
  });
}

/// Let the core's answers land: they come back on real async.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
}
