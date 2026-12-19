/// Drives real screens at phone size and captures PNGs under
/// test/screenshots/goldens/. Run with --update-goldens to (re)write the
/// images; they exist to be LOOKED at (layout, callout anchors, overflow),
/// not diffed in CI. Any render overflow or exception fails the test even
/// without goldens, so this doubles as a layout smoke suite.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/assistant.pb.dart';
import 'package:schlift/gen/workout/v1/settings.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/settings_provider.dart';
import 'package:schlift/screens/maths_screen.dart';
import 'package:schlift/screens/onboarding/steps/bot_step.dart';
import 'package:schlift/screens/onboarding/steps/marker_step.dart';
import 'package:schlift/screens/onboarding/steps/strength_step.dart';
import 'package:schlift/screens/onboarding/steps/templates_step.dart';
import 'package:schlift/screens/onboarding/steps/weight_step.dart';
import 'package:schlift/screens/lost_passkey_screen.dart';
import 'package:schlift/screens/home/template_card.dart' show StartButton;
import 'package:schlift/screens/tutorial_screen.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/local_core.dart';
import 'package:schlift/services/workout_service.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/dialogs/weight_adjust_sheet.dart';

import '../support/provider_harness.dart';
import 'package:schlift/services/wearable_bridge_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The repo bundles Space Grotesk / Space Mono under
  // assets/google_fonts/, so
  // google_fonts resolves offline and text renders legibly in goldens.
  GoogleFonts.config.allowRuntimeFetching = false;
  setUpAll(loadCore);

  Future<void> pumpAtPhoneSize(
    WidgetTester tester,
    Widget home, {
    bool settle = true, // false for screens with a repeating animation
  }) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    // Screens assume the app's provider shell sits above MaterialApp.
    final grpc = GrpcClient(host: '127.0.0.1', port: 1);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) =>
                SettingsProvider(WorkoutServiceWrapper(_NoAccount())),
          ),
          Provider<WearableBridgeService>.value(
            value: NoopWearableBridgeService(),
          ),
          ChangeNotifierProvider(
            create: (_) => AuthProvider(
              authService: AuthService(grpcClient: grpc),
              grpcClient: grpc,
            ),
          ),
        ],
        child: MaterialApp(theme: AppTheme.theme, home: home),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  // Goldens are written (and only then compared) under --update-goldens.
  // Plain `flutter test` still exercises every pump/tap/overflow check but
  // skips pixel comparison — font rasterization varies across machines.
  Future<void> shoot(WidgetTester tester, String name) async {
    if (!autoUpdateGoldenFiles) return;
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('tutorial: every step from copy.yaml', (tester) async {
    await pumpAtPhoneSize(tester, const TutorialScreen(), settle: false);
    // The sample account is the real core, answering on real time: give
    // it that, a little at a time, until the step's title is up.
    Future<void> settle([int? step]) async {
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 200));
        if (i >= 5 &&
            (step == null ||
                find
                    .text(copy.tutorial.steps[step - 1].title)
                    .evaluate()
                    .isNotEmpty)) {
          // The outline glides onto its target a frame at a time.
          for (var frame = 0; frame < 40; frame++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          return;
        }
      }
    }

    final steps = copy.tutorial.steps.length;
    // The outline throbs forever, so never pumpAndSettle on this screen.
    for (var step = 1; step <= steps; step++) {
      await settle(step);
      await shoot(tester, 'tutorial_s$step');
      // The step's title is on screen (a button may say the same word).
      expect(find.text(copy.tutorial.steps[step - 1].title), findsWidgets);
      if (step < steps) {
        await tester.tap(find.text(copy.tutorial.next));
      }
    }
    // Back works too. (The tutorial's button: a muscle is called Back too,
    // on the page under it, maybe built just off screen.)
    await tester.tap(find.text(copy.tutorial.previous).hitTestable());
    await settle();
    expect(find.text(copy.tutorial.steps[steps - 2].title), findsOneWidget);
    await tester.tap(find.text(copy.tutorial.next));
    await settle();
    // The header's shaking multiplayer button sleeps in a loop; tear the
    // tree down and let its last sleep elapse so no timer is left pending.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('tutorial: on the last step, Start finishes it too', (
    tester,
  ) async {
    await pumpAtPhoneSize(tester, const Scaffold(body: Text('home')));
    final steps = copy.tutorial.steps.length;
    unawaited(
      Navigator.of(
        tester.element(find.text('home')),
      ).push(MaterialPageRoute<void>(builder: (_) => const TutorialScreen())),
    );
    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 200));
      }
      for (var frame = 0; frame < 40; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    await settle();
    for (var step = 1; step < steps; step++) {
      await tester.tap(find.text(copy.tutorial.next));
      await settle();
    }
    expect(find.text(copy.tutorial.finish), findsOneWidget);
    // The lit-up Start, not the card's button.
    await tester.tapAt(tester.getCenter(find.byType(StartButton)));
    await settle();
    expect(find.byType(TutorialScreen), findsNothing);
    expect(find.text('home'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('onboarding templates step: tick, untick, finish gating', (
    tester,
  ) async {
    final library = [
      LibraryTemplate(
        id: 'stronglifts_a',
        name: 'StrongLifts 5×5 A',
        blurb: 'Squat, bench, row.',
        groupLabel: 'Programs',
        exercises: ['squat', 'bench_press'],
      ),
      LibraryTemplate(
        id: 'butt_stuff',
        name: 'Butt Stuff',
        blurb: 'Hip thrusts and friends.',
        groupLabel: 'Body parts',
        exercises: ['hip_thrust'],
        isDefault: true,
      ),
    ];
    final selected = <String>{'butt_stuff'};
    var finished = 0;
    late StateSetter rebuild;
    await pumpAtPhoneSize(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return Scaffold(
            body: TemplatesStep(
              library: library,
              error: null,
              selected: selected,
              onToggle: (id) => setState(() {
                if (!selected.remove(id)) selected.add(id);
              }),
              isSaving: false,
              onBack: () {},
              onFinish: () => finished++,
            ),
          );
        },
      ),
    );
    await shoot(tester, 'onboarding_templates');
    expect(find.text('Programs'), findsOneWidget);
    expect(find.text('Body parts'), findsOneWidget);
    final finish = find.text(copy.onboarding.templates.finish);

    // Untick the only pick: finish disables and the nudge appears.
    await tester.tap(find.text('Butt Stuff'));
    await tester.pumpAndSettle();
    expect(selected, isEmpty);
    expect(find.text(copy.onboarding.templates.noneSelected), findsOneWidget);
    await tester.tap(finish);
    await tester.pumpAndSettle();
    expect(finished, 0);

    // Tick one back: finish works.
    await tester.tap(find.text('StrongLifts 5×5 A'));
    await tester.pumpAndSettle();
    expect(selected, {'stronglifts_a'});
    await tester.tap(finish);
    await tester.pumpAndSettle();
    expect(finished, 1);
    rebuild(() {});
  });

  testWidgets('lost passkey page renders', (tester) async {
    await pumpAtPhoneSize(tester, const LostPasskeyScreen());
    await shoot(tester, 'lost_passkey');
    expect(find.text(copy.lostPasskey.body), findsOneWidget);
  });

  testWidgets('onboarding marker step renders the chosen marker', (
    tester,
  ) async {
    await pumpAtPhoneSize(
      tester,
      Scaffold(
        body: MarkerStep(
          selectedEmoji: '🦍',
          selectedColorHex: '#FF6B6B',
          emojiChoices: const ['🦍', '🐣', '🐔', '🐇', '🐕', '🐒'],
          onSelectEmoji: (_) {},
          onSelectColor: (_) {},
          onRefreshEmojis: () {},
          onNext: () {},
        ),
      ),
    );
    await shoot(tester, 'onboarding_marker');
    expect(find.text(copy.onboarding.marker.title), findsOneWidget);
  });

  testWidgets('onboarding strength slider: weights follow the slider', (
    tester,
  ) async {
    var strength = 0.5;
    // The weights come from the core, as on the phone.
    final steps = (await tester.runAsync(() async {
      final core = await LocalCore.memory('slider');
      final steps = await WorkoutServiceWrapper(
        FixedCore(core),
      ).getStartingWeights(WeightUnit.WEIGHT_UNIT_LB);
      core.close();
      return steps;
    }))!;
    await pumpAtPhoneSize(
      tester,
      StatefulBuilder(
        builder: (context, setState) => Scaffold(
          body: StrengthStep(
            unit: WeightUnit.WEIGHT_UNIT_LB,
            strength: strength,
            steps: steps,
            onChanged: (v) => setState(() => strength = v),
            onBack: () {},
            onNext: () {},
          ),
        ),
      ),
    );
    await shoot(tester, 'onboarding_strength');
    // core/src/onboarding.rs's numbers at the midpoint.
    expect(find.text('180 lb'), findsOneWidget);
    expect(find.text('130 lb'), findsOneWidget);
    // Drag up to the gorilla end: the bar maxes out at 315 / 225.
    await tester.drag(find.byType(Slider), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(strength, 1.0);
    expect(find.text('315 lb'), findsOneWidget);
    expect(find.text('225 lb'), findsOneWidget);
    expect(find.text(StrengthStep.creatureFor(1)), findsOneWidget);
  });

  testWidgets('onboarding bot step: connect, then the bot\'s workouts', (
    tester,
  ) async {
    var skipped = 0;
    var finished = 0;
    var workouts = <WorkoutTemplate>[];
    var bots = <AssistantGrant>[];
    late StateSetter rebuild;
    await pumpAtPhoneSize(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return Scaffold(
            body: BotStep(
              workouts: workouts,
              changes: const [],
              onRefresh: () async {},
              listBots: () async => bots,
              isSaving: false,
              onBack: () {},
              onSkip: () => skipped++,
              onFinish: () => finished++,
            ),
          );
        },
      ),
    );
    await shoot(tester, 'onboarding_bot');
    final t = copy.onboarding.bot;
    expect(find.text(t.title), findsOneWidget);
    expect(find.text(t.addToClaude), findsOneWidget);
    expect(find.text(t.claudeFree), findsOneWidget);
    // None connected yet.
    final connected = t.connected.replaceAll('{name}', 'Claude Desktop');
    expect(find.text(connected), findsNothing);
    await tester.tap(find.text(t.skip));
    expect(skipped, 1);

    // One connected while the page is up: it shows at the top.
    bots = [AssistantGrant(grantId: 'g', clientName: 'Claude Desktop')];
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text(connected), findsOneWidget);

    // The bot set a program: it lists the workouts and finishing keeps them.
    rebuild(
      () => workouts = [
        WorkoutTemplate(name: 'Upper A'),
        WorkoutTemplate(name: 'Lower A'),
      ],
    );
    await tester.pumpAndSettle();
    await shoot(tester, 'onboarding_bot_done');
    expect(find.text(t.done), findsOneWidget);
    expect(find.text('Upper A'), findsOneWidget);
    expect(find.text(t.addToClaude), findsNothing);
    await tester.tap(find.text(t.finish));
    expect(finished, 1);
  });

  testWidgets('onboarding weight step renders', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await pumpAtPhoneSize(
      tester,
      Scaffold(
        body: WeightStep(
          unit: WeightUnit.WEIGHT_UNIT_KG,
          controller: controller,
          onBack: () {},
          onNext: () {},
          onFromHealth: () async => controller.text = '81.1',
          healthName: copy.health.storeAndroid,
        ),
      ),
    );
    await shoot(tester, 'onboarding_weight');
    await tester.tap(find.text('Get weight from Health Connect'));
    await tester.pump();
    expect(find.text('81.1'), findsOneWidget);
    expect(find.text(copy.onboarding.weight.body), findsOneWidget);
    expect(find.text('kg'), findsOneWidget);
  });

  testWidgets('maths screen renders', (tester) async {
    await pumpAtPhoneSize(tester, const MathsScreen());
    await shoot(tester, 'maths');
  });

  testWidgets('weight adjust sheet: step up and down', (tester) async {
    // The core answers on real time, outside the test's fake clock.
    final h = (await tester.runAsync(() async {
      final h = await ProviderHarness.boot();
      await h.seedHistory({'squat': (185, 5)});
      await h.start(['squat']);
      return h;
    }))!;

    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.provider),
          ChangeNotifierProvider.value(value: h.settings),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => showWeightAdjustSheet(
                    context,
                    block: h.provider.exerciseBlocks.single,
                    provider: h.provider,
                    onDelete: () {},
                  ),
                  child: const Text('OPEN'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('OPEN'));
    // The provider's 1s workout ticker keeps frames coming, so
    // pumpAndSettle would never settle — use bounded pumps instead.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await shoot(tester, 'weight_sheet');

    // Weight + twice (185 → 195), then SAVE applies it to the pending
    // sets, reps as planned.
    await tester.tap(find.text('+5'));
    await tester.tap(find.text('+5'));
    await tester.pump();
    expect(find.text('Save'), findsOneWidget);
    // The lift's guide makes the sheet taller than this screen: it
    // scrolls to Save.
    await tester.ensureVisible(find.text('Save'));
    await tester.pump();
    await tester.tap(find.text('Save'));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      if (h.provider.logFor('squat')!.changes.isNotEmpty) {
        break;
      }
    }
    final reps = h.provider.logFor('squat')!.decision.reps;
    expect(
      h
          .working('squat')
          .every((s) => s.targetWeight == 195 && s.targetReps == reps),
      isTrue,
      reason: 'the pending working sets moved to 195 × $reps',
    );
    final change = h.provider.logFor('squat')!.changes.last;
    expect(
      (change.cause, change.before, change.after),
      (WeightChangeCause.WEIGHT_CHANGE_CAUSE_USER_ADJUST, 185.0, 195.0),
      reason: 'the weight log says who changed it',
    );

    // Tear down inside the test body: the provider's periodic ticker must
    // be cancelled before the binding's pending-timer check runs.
    await tester.pumpWidget(const SizedBox());
    h.dispose();
  });
}

/// Screens here never read the account.
class _NoAccount implements CoreSource {
  @override
  Future<LocalCore> get ready => Completer<LocalCore>().future;

  @override
  int get generation => 0;
}
