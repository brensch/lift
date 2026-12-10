import 'package:fl_chart/fl_chart.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/body_provider.dart';
import 'package:schlift/screens/body_record_screen.dart';
import 'package:schlift/screens/body_screen.dart';
import 'package:schlift/services/account_sync.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/workout_service.dart';
import 'package:schlift/theme/app_theme.dart';

import '../support/provider_harness.dart';

/// Body: the weight and whatever else the person measures, each with its
/// latest and its chart, and Record new to take them all at once.
void main() {
  Future<(ProviderHarness, BodyProvider)> boot(
    WidgetTester tester, {
    double? weighedKg,
    List<(String, String)> measures = const [],
    List<(double, Duration)> weighings = const [],
  }) async {
    final grpc = GrpcClient(host: '127.0.0.1', port: 1);
    final auth = AuthProvider(
      authService: AuthService(grpcClient: grpc),
      grpcClient: grpc,
    );
    final booted = (await tester.runAsync(() async {
      final h = await ProviderHarness.boot();
      for (final (name, unit) in measures) {
        await h.service.addBodyMeasure(name, unit);
      }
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
      final bodyWeight = BodyProvider(h.service, auth);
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
        child: MaterialApp.router(
          theme: AppTheme.theme,
          routerConfig: GoRouter(
            routes: [
              GoRoute(path: '/', builder: (_, _) => const BodyScreen()),
              GoRoute(
                path: '/body/record',
                builder: (_, _) => const BodyRecordScreen(),
              ),
            ],
          ),
        ),
      ),
    );
    await settle(tester);
    return booted;
  }

  testWidgets('the weight is the first row, in the user\'s unit', (
    tester,
  ) async {
    await boot(tester, weighedKg: 80, measures: [('Waist', 'cm')]);

    final row = find.byKey(const ValueKey('body-weight'));
    expect(row, findsOneWidget);
    // 80 kg, in pounds: the account's unit.
    expect(find.text('176.4 lb'), findsOneWidget);
    expect(find.byKey(const ValueKey('body-weight-measured')), findsOneWidget);
    final waist = find.text('Waist');
    expect(waist, findsOneWidget);
    expect(tester.getTopLeft(row).dy, lessThan(tester.getTopLeft(waist).dy));
    expect(find.text(copy.body.notMeasured), findsOneWidget, reason: 'waist');
  });

  testWidgets('Record new takes a new measure and the weight at once', (
    tester,
  ) async {
    final (_, body) = await boot(tester);
    expect(find.text(copy.body.notMeasured), findsOneWidget);
    expect(find.text(copy.body.addHint), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('body-record')));
    await tester.pumpAndSettle();
    // Nothing typed: nothing to save.
    final save = find.byKey(const ValueKey('body-record-save'));
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    await tester.tap(find.byKey(const ValueKey('body-record-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('measure-name')), 'Waist');
    await tester.enterText(find.byKey(const ValueKey('measure-unit')), 'in');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('measure-add')));
    await settle(tester);
    expect(body.measures.single.name, 'Waist');
    final waist = find.byKey(
      ValueKey('body-record-${body.measures.single.id}'),
    );
    expect(waist, findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('body-record-weight')),
      '180',
    );
    await tester.enterText(waist, '33.5');
    await tester.pump();
    await tester.tap(save);
    await settle(tester);
    await tester.pumpAndSettle();

    expect(body.kg, closeTo(81.6, 0.05), reason: '180 lb');
    expect(body.measures.single.readings.single.value, 33.5);
    // Back on Body, both shown.
    expect(find.text('180 lb'), findsOneWidget);
    expect(find.text('33.5 in'), findsOneWidget);
    expect(find.text(copy.body.notMeasured), findsNothing);
  });

  testWidgets('a name already measured can\'t be added again', (tester) async {
    await boot(tester, measures: [('Waist', 'cm')]);
    await tester.tap(find.byKey(const ValueKey('body-record')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('body-record-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('measure-name')), 'waist');
    await tester.pump();
    final add = find.byKey(const ValueKey('measure-add'));
    expect(tester.widget<FilledButton>(add).onPressed, isNull);
  });

  testWidgets('a measure tapped can be removed', (tester) async {
    final (_, body) = await boot(tester, measures: [('Waist', 'cm')]);
    await tester.tap(find.text('Waist'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('body-measure-remove')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, copy.body.remove));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(body.measures, isEmpty);
    expect(find.text('Waist'), findsNothing);
  });

  group('the body weight chart', () {
    final card = find.byKey(const ValueKey('body-weight'));
    final chart = find.descendant(
      of: card,
      matching: find.byType(ScatterChart),
    );
    final labels = find.descendant(of: chart, matching: find.byType(Text));
    final caption = find.byKey(const ValueKey('body-weight-measured'));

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

    testWidgets('one reading beside a measure: no date twice', (tester) async {
      await boot(
        tester,
        measures: [('Waist', 'cm')],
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
