/// A page of the live workout never outlives it: once the workout is over,
/// closeWorkoutPages takes every one away, wherever it is in the stack, and
/// leaves the rest (the summary on top, home under it) where they are.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/screens/workout/fullscreen_timer.dart';
import 'package:schlift/screens/workout/workout_pages.dart';
import 'package:schlift/services/error_modal_service.dart';
import 'package:schlift/theme/app_theme.dart';

import '../support/provider_harness.dart';

void main() {
  late GoRouter router;
  late ProviderHarness h;

  Widget page(String name) => Scaffold(body: Text(name));

  Future<void> boot(WidgetTester tester) async {
    await tester.runAsync(() async => h = await ProviderHarness.boot());
    router = GoRouter(
      navigatorKey: ErrorModalService.rootNavigatorKey,
      routes: [
        ShellRoute(
          builder: (_, __, child) => child,
          routes: [
            GoRoute(path: '/', builder: (_, __) => page('home')),
            for (final path in [
              '/workout/clock',
              '/workout/log',
              '/workout/save',
              '/lifts',
            ])
              GoRoute(path: path, builder: (_, __) => page(path)),
            GoRoute(
              path: '/workout/:id/completed',
              builder: (_, __) => page('summary'),
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.settings),
          ChangeNotifierProvider<WorkoutProvider>.value(value: h.provider),
        ],
        child: MaterialApp.router(theme: AppTheme.theme, routerConfig: router),
      ),
    );
  }

  tearDown(() => h.dispose());

  List<String> stack() {
    final paths = <String>[];
    void add(List<RouteMatchBase> matches) {
      for (final match in matches) {
        if (match is ShellRouteMatch) add(match.matches);
        if (match is RouteMatch) paths.add(match.matchedLocation);
      }
    }

    add(router.routerDelegate.currentConfiguration.matches);
    return paths;
  }

  testWidgets('Finished from the clock: leaving the summary goes home', (
    tester,
  ) async {
    await boot(tester);
    router.push('/workout/clock');
    await tester.pumpAndSettle();
    router.push('/workout/save');
    await tester.pumpAndSettle();
    router.push('/workout/w1/completed');
    await tester.pumpAndSettle();

    closeWorkoutPages(router);
    await tester.pumpAndSettle();
    expect(stack(), ['/', '/workout/w1/completed']);
    expect(find.text('summary'), findsOneWidget);
    expect(router.state.uri.path, '/workout/w1/completed');

    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(find.text('/workout/clock'), findsNothing);
  });

  testWidgets('A page that is not the workout\'s stays', (tester) async {
    await boot(tester);
    router.push('/lifts');
    await tester.pumpAndSettle();
    router.push('/workout/log');
    await tester.pumpAndSettle();
    router.push('/workout/w1/completed');
    await tester.pumpAndSettle();

    closeWorkoutPages(router);
    await tester.pumpAndSettle();
    expect(stack(), ['/', '/lifts', '/workout/w1/completed']);
  });

  testWidgets('Thrown away from the save page: home, its location too', (
    tester,
  ) async {
    await boot(tester);
    router.push('/workout/clock');
    await tester.pumpAndSettle();
    router.push('/workout/save');
    await tester.pumpAndSettle();

    closeWorkoutPages(router);
    await tester.pumpAndSettle();
    expect(stack(), ['/']);
    expect(find.text('home'), findsOneWidget);
    expect(router.state.uri.path, '/');
  });

  testWidgets('The full-screen timer closes with them', (tester) async {
    await boot(tester);
    router.push('/workout/clock');
    await tester.pumpAndSettle();
    final context = tester.element(find.text('/workout/clock'));
    openFullscreenTimer(
      context,
      (_, __) => (label: 'Timer', text: '0:30', color: const Color(0xFF000000)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(FullscreenTimer), findsOneWidget);
    router.push('/workout/w1/completed');
    await tester.pumpAndSettle();

    closeWorkoutPages(router);
    await tester.pumpAndSettle();
    expect(find.byType(FullscreenTimer), findsNothing);
    expect(stack(), ['/', '/workout/w1/completed']);
    expect(find.text('summary'), findsOneWidget);
  });
}
