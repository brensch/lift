/// What the workout bar opens is what comes up: the bar is beside the
/// app's navigator and can be tapped with anything open over the pages,
/// and none of it may stay on top of what was asked for.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/screens/workout/save_workout_page.dart';
import 'package:schlift/screens/workout/workout_pages.dart';
import 'package:schlift/services/app_navigation.dart';
import 'package:schlift/services/error_modal_service.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/common/flat.dart';
import 'package:schlift/widgets/common/unsaved_guard.dart';

void main() {
  late GoRouter router;

  Widget page(String name) => Scaffold(body: Text(name));

  /// Home in the app's shell, with the bar's buttons under the navigator
  /// as the bar is.
  Future<void> pump(WidgetTester tester) async {
    router = GoRouter(
      navigatorKey: ErrorModalService.rootNavigatorKey,
      routes: [
        ShellRoute(
          navigatorKey: shellNavigatorKey,
          builder: (_, _, child) => child,
          routes: [
            for (final path in [
              '/',
              '/lifts',
              '/workout/clock',
              '/workout/log',
              '/workout/save',
            ])
              GoRoute(path: path, builder: (_, _) => page('page $path')),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        theme: AppTheme.theme,
        routerConfig: router,
        builder: (_, child) => Column(
          children: [
            Expanded(child: child!),
            Material(
              child: Builder(
                builder: (bar) => Row(
                  children: [
                    TextButton(
                      onPressed: () => fromBar(bar, openWorkoutClock),
                      child: const Text('Clock'),
                    ),
                    TextButton(
                      onPressed: () => fromBar(bar, openWorkoutLog),
                      child: const Text('Log'),
                    ),
                    TextButton(
                      onPressed: () => fromBar(bar, openSaveWorkout),
                      child: const Text('End'),
                    ),
                    TextButton(
                      onPressed: () =>
                          fromBar(bar, (page) => page.go('/'), home: true),
                      child: const Text('Back to it'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  BuildContext shell() => shellNavigatorKey.currentContext!;

  testWidgets('the workout ended from the clock: the save page shows', (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, 'Clock');
    expect(router.state.uri.path, '/workout/clock');
    await tap(tester, 'End');
    expect(find.text('page /workout/save').hitTestable(), findsOneWidget);
    // Tapped again, there is still the one.
    await tap(tester, 'End');
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('page /workout/clock').hitTestable(), findsOneWidget);
  });

  testWidgets('one side page takes another\'s place', (tester) async {
    await pump(tester);
    await tap(tester, 'Clock');
    await tap(tester, 'Log');
    expect(find.text('page /workout/log').hitTestable(), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('page /').hitTestable(), findsOneWidget);
  });

  testWidgets('a dialog or a page over the app closes first', (tester) async {
    await pump(tester);
    showDialog<void>(
      context: shell(),
      builder: (_) => const AlertDialog(content: Text('a dialog')),
    );
    await tester.pumpAndSettle();
    await tap(tester, 'Log');
    expect(find.text('a dialog'), findsNothing);
    expect(find.text('page /workout/log').hitTestable(), findsOneWidget);

    pushPage<void>(shell(), root: true, page: (_) => page('over the app'));
    await tester.pumpAndSettle();
    await tap(tester, 'End');
    expect(find.text('over the app'), findsNothing);
    expect(find.text('page /workout/save').hitTestable(), findsOneWidget);
  });

  testWidgets('back to the workout leaves nothing over it', (tester) async {
    await pump(tester);
    router.push('/lifts');
    await tester.pumpAndSettle();
    pushPage<void>(shell(), page: (_) => page('over lifts'));
    await tester.pumpAndSettle();
    pushPage<void>(shell(), root: true, page: (_) => page('over the app'));
    await tester.pumpAndSettle();
    await tap(tester, 'Back to it');
    expect(find.text('page /').hitTestable(), findsOneWidget);

    // Over home itself, where the location is home's already.
    pushPage<void>(shell(), page: (_) => page('over home'));
    await tester.pumpAndSettle();
    await tap(tester, 'Back to it');
    expect(find.text('over home'), findsNothing);
    expect(find.text('page /').hitTestable(), findsOneWidget);
  });

  testWidgets('a page with changes not saved asks, and nothing opens over it', (
    tester,
  ) async {
    await pump(tester);
    for (final root in [true, false]) {
      pushPage<void>(
        shell(),
        root: root,
        page: (_) => UnsavedGuard(edited: true, child: page('half edited')),
      );
      await tester.pumpAndSettle();
      await tap(tester, 'Back to it');
      expect(find.text(copy.unsaved.title), findsOneWidget);
      await tap(tester, copy.unsaved.stay);
      expect(find.text('half edited').hitTestable(), findsOneWidget);

      await tap(tester, 'Back to it');
      await tap(tester, copy.unsaved.leave);
      expect(find.text('half edited'), findsNothing);
      expect(find.text('page /').hitTestable(), findsOneWidget);
    }
  });
}
