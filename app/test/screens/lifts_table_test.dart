import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/logic/exercises.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/body_provider.dart';
import 'package:schlift/screens/lifts_screen.dart';
import 'package:schlift/services/account_sync.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/workout_service.dart';
import 'package:schlift/theme/app_theme.dart';

import '../support/provider_harness.dart';

/// Lifts lists the lifts as a table: a row each, sorted by any column,
/// narrowed by the search and the filters.
void main() {
  const lifts = {
    'squat': (185.0, 5),
    'bench_press': (225.0, 5),
    'barbell_curl': (65.0, 10),
  };

  Future<void> boot(
    WidgetTester tester, {
    bool smallLarge = false,
    Map<String, (double, int)> more = const {},
  }) async {
    final grpc = GrpcClient(host: '127.0.0.1', port: 1);
    final auth = AuthProvider(
      authService: AuthService(grpcClient: grpc),
      grpcClient: grpc,
    );
    final (h, bodyWeight) = (await tester.runAsync(() async {
      final h = await ProviderHarness.boot();
      if (more.isNotEmpty) {
        // Each like a dumbbell lift there is, but for its name.
        final doc =
            jsonDecode((await h.service.getProgram()).programJson)
                as Map<String, dynamic>;
        final all = (doc['exercises'] as List).cast<Map<String, dynamic>>();
        final like = all.firstWhere((e) => e['equipment'] == 'dumbbell');
        for (final key in more.keys) {
          final name = readableKey(key);
          all.add({...like, 'key': key, 'name': name, 'short_name': name});
        }
        await h.service.setProgram(jsonEncode(doc));
      }
      await h.seedHistory({...lifts, ...more});
      await h.settings.load();
      final bodyWeight = BodyProvider(h.service, auth);
      await bodyWeight.load();
      return (h, bodyWeight);
    }))!;
    addTearDown(h.dispose);
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    if (smallLarge) {
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<WorkoutServiceWrapper>.value(value: h.service),
          ChangeNotifierProvider.value(value: h.settings),
          ChangeNotifierProvider(create: (_) => AccountSync(grpc)),
          ChangeNotifierProvider.value(value: bodyWeight),
          ChangeNotifierProvider.value(value: h.provider),
        ],
        child: MaterialApp(theme: AppTheme.theme, home: const LiftsScreen()),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  /// The lifts' rows, top to bottom.
  List<String> order(WidgetTester tester) {
    final names = [for (final k in lifts.keys) exerciseName(k)];
    final found = [
      for (final n in names)
        if (find.text(n).evaluate().isNotEmpty) n,
    ];
    found.sort(
      (a, b) => tester
          .getTopLeft(find.text(a))
          .dy
          .compareTo(tester.getTopLeft(find.text(b)).dy),
    );
    return found;
  }

  String short(String k) => exerciseName(k);

  testWidgets('large text on a small phone fits the head', (tester) async {
    await boot(tester, smallLarge: true);
    expect(tester.takeException(), isNull);
    expect(find.text(copy.lifts.workouts), findsOneWidget);
  });

  testWidgets('a column sorts, and again reverses', (tester) async {
    await boot(tester);
    await tester.tap(find.byKey(const ValueKey('lifts-sort-now')));
    await tester.pumpAndSettle();
    expect(order(tester), [
      short('bench_press'),
      short('squat'),
      short('barbell_curl'),
    ]);
    await tester.tap(find.byKey(const ValueKey('lifts-sort-now')));
    await tester.pumpAndSettle();
    expect(order(tester), [
      short('barbell_curl'),
      short('squat'),
      short('bench_press'),
    ]);
  });

  testWidgets('the search narrows, and clear brings them back', (tester) async {
    await boot(tester);
    final total = copy.lifts.showing
        .replaceAll('{shown}', '3')
        .replaceAll('{total}', '3');
    expect(find.text(total), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('lifts-search')),
      short('squat').substring(0, 3),
    );
    await tester.pumpAndSettle();
    expect(order(tester), [short('squat')]);
    await tester.tap(find.byKey(const ValueKey('lifts-clear')));
    await tester.pumpAndSettle();
    expect(order(tester).length, 3);
    expect(find.byKey(const ValueKey('lifts-clear')), findsNothing);
  });

  testWidgets(
    'a kettlebell lift of their own is under Dumbbell, where there is '
    'no Kettlebell',
    (tester) async {
      await boot(tester, more: {'kettlebell_swing': (50, 10)});
      final swing = find.text(exerciseName('kettlebell_swing'));
      expect(swing, findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('lifts-filter-dumbbell')),
      );
      await tester.tap(find.byKey(const ValueKey('lifts-filter-dumbbell')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('lifts-filter-kettlebell')),
        findsNothing,
      );
      expect(swing, findsOneWidget);
    },
  );

  testWidgets('a filter with no lift says so', (tester) async {
    await boot(tester);
    await tester.tap(find.byKey(const ValueKey('lifts-filter-up')));
    await tester.pumpAndSettle();
    expect(order(tester), isEmpty);
    expect(find.text(copy.lifts.noneMatch), findsOneWidget);
  });

  testWidgets(
    'all lifts, off at first, lists those never done under the rest',
    (tester) async {
      await boot(tester);
      String count(int shown, int total) => copy.lifts.showing
          .replaceAll('{shown}', '$shown')
          .replaceAll('{total}', '$total');
      final toggle = find.byKey(const ValueKey('lifts-filter-everything'));
      final all = ExerciseCatalog.all.length;
      expect(find.text(count(3, 3)), findsOneWidget);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text(count(all, all)), findsOneWidget);
      // Whichever way it is sorted, those with numbers come first.
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byKey(const ValueKey('lifts-sort-now')));
        await tester.pumpAndSettle();
        expect(order(tester), hasLength(3));
        final undone = find.text('–').first;
        for (final name in order(tester)) {
          expect(
            tester.getTopLeft(find.text(name)).dy,
            lessThan(tester.getTopLeft(undone).dy),
          );
        }
      }
      // One never done isn't stalled.
      await tester.tap(find.byKey(const ValueKey('lifts-filter-flat')));
      await tester.pumpAndSettle();
      expect(find.text(count(3, all)), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('lifts-filter-flat')));
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text(count(3, 3)), findsOneWidget);
    },
  );
}
