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

/// Progress lists the lifts as a table: a row each, sorted by any column,
/// narrowed by the search and the filters.
void main() {
  const lifts = {
    'squat': (185.0, 5),
    'bench_press': (225.0, 5),
    'barbell_curl': (65.0, 10),
  };

  Future<void> boot(WidgetTester tester) async {
    final grpc = GrpcClient(host: '127.0.0.1', port: 1);
    final auth = AuthProvider(
      authService: AuthService(grpcClient: grpc),
      grpcClient: grpc,
    );
    final (h, bodyWeight) = (await tester.runAsync(() async {
      final h = await ProviderHarness.boot();
      await h.seedHistory(lifts);
      await h.settings.load();
      final bodyWeight = BodyWeightProvider(h.service, auth);
      await bodyWeight.load();
      return (h, bodyWeight);
    }))!;
    addTearDown(h.dispose);
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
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
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  /// The lifts' rows, top to bottom.
  List<String> order(WidgetTester tester) {
    final names = [for (final k in lifts.keys) exerciseShortName(k)];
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

  String short(String k) => exerciseShortName(k);

  testWidgets('a column sorts, and again reverses', (tester) async {
    await boot(tester);
    await tester.tap(find.byKey(const ValueKey('progress-sort-now')));
    await tester.pumpAndSettle();
    expect(order(tester), [
      short('bench_press'),
      short('squat'),
      short('barbell_curl'),
    ]);
    await tester.tap(find.byKey(const ValueKey('progress-sort-now')));
    await tester.pumpAndSettle();
    expect(order(tester), [
      short('barbell_curl'),
      short('squat'),
      short('bench_press'),
    ]);
  });

  testWidgets('the search narrows, and clear brings them back', (tester) async {
    await boot(tester);
    final total = copy.progress.showing
        .replaceAll('{shown}', '3')
        .replaceAll('{total}', '3');
    expect(find.text(total), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('progress-search')),
      short('squat').substring(0, 3),
    );
    await tester.pumpAndSettle();
    expect(order(tester), [short('squat')]);
    await tester.tap(find.byKey(const ValueKey('progress-clear')));
    await tester.pumpAndSettle();
    expect(order(tester).length, 3);
    expect(find.byKey(const ValueKey('progress-clear')), findsNothing);
  });

  testWidgets('a filter with no lift says so', (tester) async {
    await boot(tester);
    await tester.tap(find.byKey(const ValueKey('progress-filter-up')));
    await tester.pumpAndSettle();
    expect(order(tester), isEmpty);
    expect(find.text(copy.progress.noneMatch), findsOneWidget);
  });
}
