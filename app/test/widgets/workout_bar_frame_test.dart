/// While a workout runs nothing covers its bar but the side menu: every
/// page, dialog and choice lays out above it, and the keyboard rises over
/// it.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/logic/clock.dart';
import 'package:schlift/screens/workout/fullscreen_timer.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/multiplayer_provider.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/error_modal_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/multiplayer_service.dart';
import 'package:schlift/services/workout_service.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/common/choice.dart';
import 'package:schlift/widgets/exit_guard.dart';
import 'package:schlift/widgets/lift_guide.dart';
import 'package:schlift/widgets/main_layout.dart';
import 'package:schlift/widgets/workout_bar/workout_bar_frame.dart';
import 'package:schlift/widgets/workout_bar/workout_bottom_bar.dart';

import '../support/packed.dart';
import '../support/provider_harness.dart';

void main() {
  const screen = Size(390, 844);
  late ProviderHarness h;
  final bar = find.byType(WorkoutBottomBar);

  /// The page's keyboard inset, as the page sees it.
  late double pageKeyboard;

  /// The bar's clocks keep running, so it never settles: long enough for
  /// anything opening to be open.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// A workout of squats under way, the app built as it is: the bar under
  /// the navigator. Its page opens the lift's info, a dialog, a menu and
  /// the end drawer.
  Future<void> pump(WidgetTester tester, {Size size = screen}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    addTearDown(Clock.reset);
    await tester.runAsync(() async {
      h = await ProviderHarness.boot();
      await h.seedHistory({'squat': (200, 5)});
      await h.start(['squat']);
    });
    addTearDown(h.dispose);
    final grpc = GrpcClient(host: '127.0.0.1', port: 1);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.settings),
          ChangeNotifierProvider<WorkoutProvider>.value(value: h.provider),
          Provider<WorkoutServiceWrapper>.value(value: h.provider.service),
          ChangeNotifierProvider<MultiplayerProvider>(
            create: (_) => MultiplayerProvider(MultiplayerServiceWrapper(grpc)),
          ),
          ChangeNotifierProvider(
            create: (_) => AuthProvider(
              authService: AuthService(grpcClient: grpc),
              grpcClient: grpc,
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          navigatorKey: ErrorModalService.rootNavigatorKey,
          builder: (context, child) =>
              AppMenuHost(child: WorkoutBarFrame(child: child!)),
          home: Builder(
            builder: (context) {
              // Read over the page's Scaffold, which takes the inset.
              pageKeyboard = MediaQuery.viewInsetsOf(context).bottom;
              return ExitGuard(
                child: Scaffold(
                  body: Builder(
                    builder: (context) {
                      return Column(
                        children: [
                          TextButton(
                            onPressed: () => showLiftInfo(context, 'squat'),
                            child: const Text('info'),
                          ),
                          TextButton(
                            onPressed: () => showDialog<void>(
                              context: context,
                              builder: (_) =>
                                  const AlertDialog(content: Text('dialog')),
                            ),
                            child: const Text('dialog'),
                          ),
                          const Spacer(),
                          // At the bottom of the page: its menu has to go up.
                          Choice<int>(
                            title: 'Pick',
                            selected: 0,
                            options: [
                              for (var i = 0; i < 6; i++) (i, 'Opt $i', ''),
                            ],
                            onPicked: (_) {},
                            row: (_, open) => SizedBox(
                              height: 48,
                              child: InkWell(
                                onTap: open,
                                child: const Text('menu'),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await settle(tester);
  }

  /// The bar is whole along the bottom, can be tapped, and [over] (what
  /// opened) ends above it.
  void barClear(WidgetTester tester, Finder over) {
    final r = tester.getRect(bar);
    expect(r.bottom, screen.height);
    expect(r.height, greaterThan(0));
    expect(bar.hitTestable(), findsOneWidget);
    expect(over, findsWidgets);
    for (final e in over.evaluate()) {
      final box = e.renderObject! as RenderBox;
      final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
      expect(bottom, lessThanOrEqualTo(r.top + 0.01));
    }
  }

  testWidgets('the lift\'s info opens above the bar', (tester) async {
    await pump(tester);
    await tester.tap(find.text('info'));
    // The guide is read before the page opens.
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    await settle(tester);
    expect(tester.takeException(), isNull);
    barClear(tester, find.byKey(const Key('lift-info')));
  });

  testWidgets('leaving is asked in full on a small phone with a change '
      'waiting, which is back after', (tester) async {
    await pump(tester, size: const Size(320, 568));
    await tester.runAsync(() async {
      await h.core.receive(
        packed([
          event(1, 'w1', DateTime.now().millisecondsSinceEpoch, {
            'changeProposed': {
              'ops': [
                {
                  'workout': {
                    'workoutId': h.provider.workout!.id,
                    'mutations': [
                      for (final weight in [185, 205, 225])
                        {
                          'adjustExerciseWeight': {
                            'workoutId': h.provider.workout!.id,
                            'exercise': 'squat',
                            'workingWeight': weight,
                            'targetReps': 5,
                          },
                        },
                    ],
                  },
                },
              ],
              'note': 'You asked for more room in the day, so fewer sets. ' * 3,
              'from': 'person:u2',
              'fromName': 'Sam',
              'via': 'Claude',
            },
          }),
        ]),
      );
      await h.provider.refreshChanges();
    });
    await settle(tester);
    expect(h.provider.workoutChange, isNotNull);
    final tall = tester.getSize(bar).height;
    // This test's own page, a column that can't scroll, has no room either.
    tester.takeException();
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(find.text(copy.startup.exitConfirm)).bottom,
      lessThan(tester.getRect(bar).top),
    );
    expect(tester.getSize(bar).height, lessThan(tall));
    await tester.tap(find.text(copy.startup.exitCancel));
    await settle(tester);
    expect(tester.getSize(bar).height, tall);
  });

  testWidgets('a dialog and its shade stop at the bar', (tester) async {
    await pump(tester);
    await tester.tap(find.text('dialog'));
    await settle(tester);
    barClear(tester, find.byType(ModalBarrier));
    barClear(tester, find.byType(AlertDialog));
  });

  testWidgets('a choice\'s menu opens above the bar', (tester) async {
    await pump(tester);
    await tester.tap(find.text('menu'));
    await settle(tester);
    barClear(tester, find.byKey(const Key('choice-menu')));
  });

  testWidgets('the app fills the screen under its closed menu', (tester) async {
    await pump(tester);
    expect(tester.getSize(find.byType(WorkoutBarFrame)), screen);
  });

  testWidgets('the side menu, alone, covers the bar', (tester) async {
    await pump(tester);
    tester.state<AppMenuHostState>(find.byType(AppMenuHost)).open();
    await settle(tester);
    final drawer = tester.getRect(find.byType(Drawer));
    final r = tester.getRect(bar);
    expect(drawer.overlaps(r), isTrue);
    expect(drawer.bottom, screen.height);
    // A menu's width from the right edge, not the whole screen.
    expect(drawer.right, screen.width);
    expect(drawer.width, lessThan(screen.width));
    // Under its shade, the bar can't be tapped.
    expect(bar.hitTestable(), findsNothing);
    tester.state<AppMenuHostState>(find.byType(AppMenuHost)).close();
    await settle(tester);
    expect(find.byType(Drawer), findsNothing);
    expect(bar.hitTestable(), findsOneWidget);
  });

  testWidgets('the keyboard rises over the bar: the page makes room for '
      'only what is above it', (tester) async {
    await pump(tester);
    final height = tester.getRect(bar).height;
    tester.view.viewInsets = const FakeViewPadding(bottom: 400);
    await settle(tester);
    expect(pageKeyboard, closeTo(400 - height, 0.5));
    expect(tester.getRect(bar).bottom, screen.height);
    tester.view.viewInsets = FakeViewPadding(bottom: height / 2);
    await settle(tester);
    expect(pageKeyboard, 0);
  });

  testWidgets('the log-out question comes up over the pages, the menu closed', (
    tester,
  ) async {
    await pump(tester);
    tester.state<AppMenuHostState>(find.byType(AppMenuHost)).open();
    await settle(tester);
    await tester.tap(find.byTooltip(copy.menu.logout));
    await settle(tester);
    expect(find.byType(Drawer), findsNothing);
    expect(find.text(copy.menu.logoutBody).hitTestable(), findsOneWidget);
  });

  testWidgets('a full-screen timer has the whole screen, the bar back after', (
    tester,
  ) async {
    await pump(tester);
    final height = tester.getRect(bar).height;
    openFullscreenTimer(
      tester.element(find.text('info')),
      (_, _) => (label: 'Timer', text: '0:30', color: const Color(0xFF000000)),
    );
    await settle(tester);
    expect(tester.getSize(find.byType(FullscreenTimer)), screen);
    expect(bar.hitTestable(), findsNothing);
    ErrorModalService.rootNavigatorKey.currentState!.pop();
    await settle(tester);
    await settle(tester);
    expect(find.byType(FullscreenTimer), findsNothing);
    expect(tester.getRect(bar).height, height);
    expect(tester.getRect(bar).bottom, screen.height);
  });

  testWidgets('a full-screen timer turns over with its own seconds, and is '
      'still while stopped, the bar under it too', (tester) async {
    await pump(tester);
    final timers = h.provider.timers;
    final w = timers.addTimer(
      h.provider.workout!.id,
      const Duration(seconds: 90),
    );
    addTearDown(() => timers.remove(w));
    openFullscreenTimer(
      tester.element(find.text('info')),
      (_, now) => (
        label: 'Timer',
        text: '${(w.at(now).inMilliseconds + 999) ~/ 1000}',
        color: const Color(0xFF000000),
      ),
    );
    await settle(tester);

    /// Time run on by [ms], the app drawn whenever it asks to be; how many
    /// times it did.
    Clock.hold(Clock.now());
    Future<int> run(int ms) async {
      var drawn = 0;
      for (var i = 0; i < ms; i += 10) {
        // Held between: a busy machine's own time isn't in it.
        Clock.advance(const Duration(milliseconds: 10));
        await tester.binding.delayed(const Duration(milliseconds: 10));
        if (!tester.binding.hasScheduledFrame) continue;
        drawn++;
        await tester.pump();
      }
      return drawn;
    }

    expect(find.text('90'), findsOneWidget);
    expect(await run(5000), 0, reason: 'stopped, nothing on it changes');
    timers.toggle(w);
    await tester.pump();
    // A little past the turn, so none falls between two runs.
    await run(30);
    for (var left = 89; left > 80; left--) {
      expect(await run(1000), 1, reason: 'once a second');
      expect(find.text('$left'), findsOneWidget);
    }
    timers.toggle(w);
    await tester.pump();
    expect(await run(5000), 0, reason: 'stopped again');
  });
}
