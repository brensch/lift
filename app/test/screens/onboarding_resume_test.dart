import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/settings.pbenum.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/body_provider.dart';
import 'package:schlift/providers/multiplayer_provider.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/screens/onboarding/onboarding_screen.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/multiplayer_service.dart';
import 'package:schlift/screens/onboarding/steps/figure_step.dart';
import 'package:schlift/widgets/body/body_figure_picker.dart';
import 'package:schlift/services/onboarding_draft.dart';
import 'package:schlift/services/workout_service.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/change_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/packed.dart';
import '../support/provider_harness.dart';

const _user = 'user-1';

/// Setup left on the bot step, with answers unlike the defaults.
const _draft = OnboardingDraft(
  step: '4b-bot',
  emoji: '🐙',
  colorHex: '#FF0000',
  unit: WeightUnit.WEIGHT_UNIT_KG,
  body: 1,
  bodyWeight: '',
  libraryIds: null,
);

/// Setup closed part way: the app opened again carries on where it was.
void main() {
  late ProviderHarness h;

  /// The app opened on setup, as after a start: the draft read from the
  /// phone, the page built anew.
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    final grpc = GrpcClient(host: '127.0.0.1', port: 1);
    final auth = AuthProvider(
      authService: AuthService(grpcClient: grpc),
      grpcClient: grpc,
    );
    await tester.runAsync(() async {
      await auth.loadSession();
      await OnboardingDraft.load(_user);
      await h.provider.loadActiveWorkout(_user);
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<GrpcClient>.value(value: grpc),
          Provider<WorkoutServiceWrapper>.value(value: h.service),
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: h.settings),
          ChangeNotifierProvider.value(value: h.provider),
          ChangeNotifierProvider(create: (_) => BodyProvider(h.service, auth)),
          ChangeNotifierProvider(
            create: (_) => MultiplayerProvider(MultiplayerServiceWrapper(grpc)),
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.theme,
          routerConfig: GoRouter(
            initialLocation: '/onboarding',
            routes: [
              GoRoute(path: '/', builder: (_, _) => const Text('home')),
              GoRoute(
                path: '/onboarding',
                builder: (_, _) => const OnboardingScreen(),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// The page gone, and its calls (to no server) given up on.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 20));
    }
  }

  Future<void> next(WidgetTester tester) async {
    await tester.tap(find.text(copy.onboarding.next));
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// Its slider all the way to F (0) or M (1).
  Future<void> pickBody(WidgetTester tester, double mix) async {
    final slider = tester.getRect(
      find.descendant(
        of: find.byType(BodySlider),
        matching: find.byType(Slider),
      ),
    );
    await tester.tapAt(
      Offset(mix == 0 ? slider.left + 2 : slider.right - 2, slider.center.dy),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    h = (await tester.runAsync(ProviderHarness.boot))!;
    addTearDown(h.dispose);
    SharedPreferences.setMockInitialValues({
      'liftUserId': _user,
      'liftUsername': 'lifter',
    });
  }

  testWidgets('a setup closed on the bot step opens there, as it was', (
    tester,
  ) async {
    await boot(tester);
    await open(tester);
    expect(find.text(copy.onboarding.marker.title), findsOneWidget);
    await next(tester);
    await tester.tap(find.text(copy.onboarding.unit.kilograms));
    await next(tester);
    expect(find.text(copy.onboarding.figure.title), findsOneWidget);
    await pickBody(tester, 0);
    await next(tester);
    await tester.enterText(find.byType(TextField), '82.5');
    await next(tester);
    expect(find.text(copy.onboarding.bot.title), findsOneWidget);

    await open(tester);
    expect(find.text(copy.onboarding.bot.title), findsOneWidget);
    await tester.tap(find.text(copy.onboarding.back));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('82.5'), findsOneWidget);
    expect(find.text('kg'), findsOneWidget);
    await tester.tap(find.text(copy.onboarding.back));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.widget<FigureStep>(find.byType(FigureStep)).mix, 0);
    await close(tester);
  });

  testWidgets('what is typed is kept as the app leaves the screen', (
    tester,
  ) async {
    await boot(tester);
    await open(tester);
    await next(tester);
    await next(tester);
    await pickBody(tester, 1);
    await next(tester);
    await tester.enterText(find.byType(TextField), '180');
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }

    await open(tester);
    expect(find.text(copy.onboarding.weight.body), findsOneWidget);
    expect(find.text('180'), findsOneWidget);
    await close(tester);
  });

  testWidgets('the weight the account has is in the box, in the unit picked', (
    tester,
  ) async {
    await boot(tester);
    await open(tester);
    final body = tester
        .element(find.byType(OnboardingScreen))
        .read<BodyProvider>();
    // Health's weight arrives once setup is open.
    await tester.runAsync(
      () => body.enter(
        80,
        atMs: DateTime.now().millisecondsSinceEpoch,
        toProfile: false,
      ),
    );
    await next(tester);
    await next(tester);
    await pickBody(tester, 1);
    await next(tester);
    expect(find.text('176.4'), findsOneWidget);

    await tester.tap(find.text(copy.onboarding.back));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(copy.onboarding.back));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(copy.onboarding.unit.kilograms));
    await next(tester);
    await next(tester);
    expect(find.text('80.0'), findsOneWidget);

    // Typed over: theirs stays.
    await tester.enterText(find.byType(TextField), '82');
    await tester.runAsync(body.load);
    await tester.pump();
    expect(find.text('82'), findsOneWidget);
    await close(tester);
  });

  testWidgets("the phone's back goes back a page", (tester) async {
    await boot(tester);
    await open(tester);
    await next(tester);
    expect(find.text(copy.onboarding.unit.title), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(copy.onboarding.marker.title), findsOneWidget);
    await close(tester);
  });

  testWidgets('a bot that finished while the app was closed does not skip '
      'the rest of setup; finishing ends the draft', (tester) async {
    await boot(tester);
    await tester.runAsync(() async {
      await OnboardingDraft.save(_user, _draft);
      final library = await h.service.listTemplateLibrary();
      await h.service.addLibraryTemplates([library.first.id]);
    });
    await open(tester);
    WorkoutProvider wp() => h.provider;
    expect(wp().home!.onboarded, isTrue);
    expect(OnboardingDraft.needsSetup(_user, wp().home), isTrue);
    // Another account on this phone has no draft.
    expect(OnboardingDraft.needsSetup('user-2', wp().home), isFalse);

    expect(find.text(copy.onboarding.bot.done), findsOneWidget);
    await tester.tap(find.text(copy.onboarding.bot.finish));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('home'), findsOneWidget);
    expect(h.settings.weightUnit, WeightUnit.WEIGHT_UNIT_KG);
    expect(OnboardingDraft.needsSetup(_user, wp().home), isFalse);
    await tester.runAsync(() => OnboardingDraft.load(_user));
    expect(OnboardingDraft.of(_user), isNull);
    await close(tester);
  });

  testWidgets("the bot's first programme waits on its step; accepted, setup "
      'goes on with it', (tester) async {
    await boot(tester);
    await tester.runAsync(() async {
      await OnboardingDraft.save(_user, _draft);
      final program = await h.service.getProgram();
      await h.core.receive(
        packed([
          event(1, 'first', DateTime.now().millisecondsSinceEpoch, {
            'changeProposed': {
              'ops': [
                {
                  'setProgram': {
                    'programJson': program.programJson,
                    'editsJson': [
                      jsonEncode({
                        'set': 'workouts[push]',
                        'value': {
                          'name': 'Push',
                          'exercises': ['bench_press', 'overhead_press'],
                        },
                      }),
                    ],
                  },
                },
              ],
              'from': 'person:$_user',
              'fromName': 'lifter',
              'via': 'Claude',
            },
          }),
        ]),
      );
    });
    await open(tester);
    await tester.runAsync(h.provider.refreshChanges);
    await tester.pump();
    expect(find.text('From: your Claude'), findsOneWidget);
    expect(find.text(copy.onboarding.bot.done), findsNothing);
    await tester.ensureVisible(find.text(copy.changes.accept));
    await tester.tap(find.text(copy.changes.accept));
    // However long the core takes over it.
    final done = find.text(copy.onboarding.bot.done);
    for (var i = 0; i < 200 && done.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(ChangeCard), findsNothing);
    expect(done, findsOneWidget);
    expect(find.text('Push'), findsOneWidget);
    await close(tester);
  });

  /// Setup finished, as another phone's arrives: nothing here cleared the
  /// draft.
  Future<void> finishElsewhere() => h.service.completeOnboarding(
    unit: WeightUnit.WEIGHT_UNIT_LB,
    libraryIds: const ['stronglifts_a'],
  );

  final over = <String, Future<void> Function()>{
    'setup finished on another phone, nothing trained yet': finishElsewhere,
    'setup finished on another phone, two weeks off since': () async {
      await finishElsewhere();
      await h.seedHistory({'squat': (200, 5)}, daysAgo: 20);
    },
    'an old history imported': () =>
        h.seedHistory({'squat': (200, 5)}, daysAgo: 400),
  };
  for (final MapEntry(key: what, value: happen) in over.entries) {
    testWidgets('a draft left behind does not reopen setup: $what', (
      tester,
    ) async {
      await boot(tester);
      await tester.runAsync(() async {
        await OnboardingDraft.save(_user, _draft);
        await happen();
        // The app started again.
        await OnboardingDraft.load(_user);
        await h.provider.loadActiveWorkout(_user);
        expect(OnboardingDraft.of(_user), isNotNull);
        expect(OnboardingDraft.needsSetup(_user, h.provider.home), isFalse);

        await OnboardingDraft.settle(_user, h.provider.home);
        await OnboardingDraft.load(_user);
        expect(OnboardingDraft.of(_user), isNull);
      });
    });
  }

  testWidgets('setup closes when the account arrives finished elsewhere', (
    tester,
  ) async {
    await boot(tester);
    await tester.runAsync(() => OnboardingDraft.save(_user, _draft));
    await open(tester);
    expect(find.text(copy.onboarding.bot.title), findsOneWidget);
    await tester.runAsync(() async {
      await finishElsewhere();
      await h.provider.loadActiveWorkout(_user);
    });
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('home'), findsOneWidget);
    expect(OnboardingDraft.of(_user), isNull);
    await close(tester);
  });

  testWidgets('two accounts on one phone keep their own place', (tester) async {
    await boot(tester);
    await tester.runAsync(() async {
      await OnboardingDraft.save(_user, _draft);
      await OnboardingDraft.load('user-2');
      expect(OnboardingDraft.of('user-2'), isNull);
      expect(OnboardingDraft.of(_user), isNotNull);
    });
  });
}
