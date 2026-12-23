/// A change to the workout under way waits in the bottom bar's drawer: it
/// comes out for a new one, tucks away under a drag with a bell in its
/// place, and goes once answered.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/group.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/clock.dart';
import 'package:schlift/logic/workout_timers.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/multiplayer_provider.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/multiplayer_service.dart';
import 'package:schlift/services/toast.dart';
import 'package:schlift/theme/app_icons.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/change_card.dart';
import 'package:schlift/widgets/workout_bar/workout_bottom_bar.dart';

import '../support/packed.dart';
import '../support/provider_harness.dart';

/// Training with [participants].
class _Partners extends MultiplayerProvider {
  _Partners(this.participants)
    : super(MultiplayerServiceWrapper(GrpcClient(host: '127.0.0.1', port: 1)));

  @override
  final List<ParticipantStatus> participants;
}

void main() {
  late ProviderHarness h;
  late MultiplayerProvider partners;

  /// The buzzes felt since the bar went up.
  final buzzes = <Object?>[];

  /// A change to the workout under way.
  Change change(
    String id, {
    List<String> lines = const ['Squat: Removed'],
    List<ChangeStep> also = const [],
  }) => Change(
    id: id,
    from: 'person:u2',
    fromName: 'Sam',
    via: 'Claude',
    steps: [
      ChangeStep(
        kind: 'workout',
        lines: lines,
        workoutId: h.provider.workout!.id,
      ),
      ...also,
    ],
  );

  final card = find.byType(ChangeCard);
  final accept = find.text(copy.changes.accept).hitTestable();
  final bell = find.byIcon(AppIcons.notifications);
  // The line the drawer is dragged by.
  final handle = find.byWidgetPredicate(
    (w) => w is Container && w.constraints == BoxConstraints.tight(_handleSize),
  );

  /// A workout of squats under way, the bar under an empty page on a phone
  /// of [size] with its text [textScale] as large.
  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
    List<ParticipantStatus> training = const [],
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    addTearDown(Clock.reset);
    buzzes.clear();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') buzzes.add(call.arguments);
        return null;
      },
    );
    await tester.runAsync(() async {
      h = await ProviderHarness.boot();
      await h.seedHistory({'squat': (200, 5)});
      await h.start(['squat']);
    });
    partners = _Partners(training);
    final grpc = GrpcClient(host: '127.0.0.1', port: 1);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.settings),
          ChangeNotifierProvider<WorkoutProvider>.value(value: h.provider),
          ChangeNotifierProvider<MultiplayerProvider>.value(value: partners),
          ChangeNotifierProvider(
            create: (_) => AuthProvider(
              authService: AuthService(grpcClient: grpc),
              grpcClient: grpc,
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          scaffoldMessengerKey: appMessengerKey,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const Scaffold(
            body: SizedBox.expand(),
            bottomNavigationBar: WorkoutBottomBar(),
          ),
        ),
      ),
    );
  }

  /// Everything that slides or fades done: clocks keep running, so it
  /// never settles.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Runs [act], which asks the core, to its end, and draws what came.
  Future<void> run(WidgetTester tester, Future<void> Function() act) async {
    await tester.runAsync(act);
    await settle(tester);
  }

  /// Until [done]: the core answers a tap on a thread of its own.
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(done(), isTrue, reason: 'timed out');
  }

  Future<void> offer(WidgetTester tester, List<Change> changes) async {
    h.provider.debugChanges = changes;
    await settle(tester);
  }

  /// A change Sam sent through the server: squats 20 lb heavier. Returns
  /// that weight.
  Future<double> send(WidgetTester tester) async {
    final workoutId = h.provider.workout!.id;
    final heavier = h.working('squat').first.targetWeight + 20;
    await run(tester, () async {
      await h.core.receive(
        packed([
          event(1, 'sent', Clock.nowMs(), {
            'changeProposed': {
              'ops': [
                {
                  'workout': {
                    'workoutId': workoutId,
                    'mutations': [
                      {
                        'adjustExerciseWeight': {
                          'workoutId': workoutId,
                          'exercise': 'squat',
                          'workingWeight': heavier,
                        },
                      },
                    ],
                  },
                },
              ],
              'title': 'Heavier',
              'from': 'person:u2',
              'fromName': 'Sam',
              'via': 'Claude',
            },
          }),
        ]),
      );
      await h.provider.refreshChanges();
    });
    return heavier;
  }

  /// The first squat set done, and the moment to tap its reps off gone by.
  Future<void> finishSet(WidgetTester tester, {void Function()? asked}) async {
    final set = h.working('squat').first;
    unawaited(h.provider.completeSet(set.id, set.targetReps, set.targetWeight));
    // It looks for changes again: this one is now for the sets left.
    await until(
      tester,
      () =>
          h.provider.workoutChange?.steps.single.lines.single.endsWith(
            'from set 2',
          ) ??
          false,
    );
    await settle(tester);
    expect(h.provider.askingSetId, set.id);
    asked?.call();
    Clock.advance(const Duration(seconds: 30));
    await tester.pump(const Duration(seconds: 30));
    await settle(tester);
    expect(h.provider.askingSetId, isEmpty);
  }

  Future<void> tuck(WidgetTester tester) async {
    // From its line, above the margin under it.
    await tester.dragFrom(
      tester.getTopLeft(handle) + const Offset(18, 2),
      const Offset(0, 600),
    );
    await settle(tester);
  }

  void expectOpen() {
    expect(accept, findsOne);
    expect(bell.hitTestable(), findsNothing);
  }

  void expectTucked() {
    expect(card, findsOne);
    expect(accept, findsNothing);
    expect(bell.hitTestable(), findsOne);
  }

  /// The bar gone and its clocks with it, before the test ends.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    partners.dispose();
    h.dispose();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('one to the programme alone is, from their own assistant', (
    tester,
  ) async {
    await pump(tester);
    Change programme(String from) => Change(
      id: from,
      from: from,
      via: 'Claude',
      steps: [ChangeStep(kind: 'set_program')],
    );
    await offer(tester, [programme('person:u2')]);
    expect(card, findsNothing);
    await run(tester, () => h.provider.loadActiveWorkout('me'));
    await offer(tester, [programme('person:me')]);
    expect(card, findsOneWidget);
  });

  testWidgets('one for today and from now on is offered too', (tester) async {
    await pump(tester);
    await offer(tester, [
      change(
        'c1',
        also: [
          ChangeStep(
            kind: 'set_program',
            inWorkouts: [
              WorkoutLines(name: 'Legs', lines: ['Squat: Removed']),
            ],
          ),
        ],
      ),
    ]);
    expect(card, findsOneWidget);
    expect(accept, findsOneWidget);
  });

  testWidgets('no change, nothing to drag', (tester) async {
    await pump(tester);
    expect(handle, findsNothing);
    expect(card, findsNothing);
    await close(tester);
  });

  testWidgets('with only a change there is a handle; dragged down it stays '
      'tucked as the bar rebuilds, and the bell brings it back', (
    tester,
  ) async {
    await pump(tester);
    await send(tester);
    expect(handle, findsOne);
    expectOpen();
    await tuck(tester);
    expectTucked();

    // Seconds go by.
    Clock.advance(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    expectTucked();

    // A set done: hidden under its question, then back as it was left.
    await finishSet(tester);
    expectTucked();

    await tester.tap(bell);
    await settle(tester);
    expectOpen();
    await close(tester);
  });

  testWidgets('a second new change opens it again', (tester) async {
    await pump(tester);
    await offer(tester, [change('a')]);
    await tuck(tester);
    await offer(tester, [
      change('a'),
      change('b', lines: ['Bench Press: Added']),
    ]);
    expectOpen();
    expect(find.text('Bench Press'), findsOne, reason: 'the newest');
    expect(card, findsOne);
    await close(tester);
  });

  testWidgets('it waits behind the how-did-it-go question, and buzzes only '
      'as it first turns up', (tester) async {
    await pump(tester);
    await send(tester);
    expect(buzzes, hasLength(1));
    await finishSet(
      tester,
      asked: () {
        expect(card, findsNothing);
        expect(handle, findsNothing);
        buzzes.clear();
      },
    );
    expectOpen();
    expect(buzzes, isEmpty);
    await close(tester);
  });

  testWidgets('accepted, the workout changes and it is gone', (tester) async {
    await pump(tester);
    final heavier = await send(tester);
    expectOpen();
    await tester.tap(accept);
    await until(tester, () => h.working('squat').first.targetWeight == heavier);
    await settle(tester);
    expect(card, findsNothing);
    expect(handle, findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    await close(tester);
  });

  testWidgets('one that lapsed before the tap goes, and says why', (
    tester,
  ) async {
    await pump(tester);
    // The core has no such change any more.
    await offer(tester, [change('gone')]);
    await tester.tap(accept);
    await until(tester, () => card.evaluate().isEmpty);
    await settle(tester);
    expect(find.byType(SnackBar), findsOne);
    await close(tester);
  });

  for (final (what, textScale, training) in [
    ('on its own', 2.0, <ParticipantStatus>[]),
    (
      'with partners and a timer',
      2.0,
      [
        for (final name in ['Alexandra', 'Bo'])
          ParticipantStatus(
            user: User(id: name, name: name),
          ),
      ],
    ),
  ]) {
    testWidgets('nothing overflows on a small phone with large text, open or '
        'tucked: $what', (tester) async {
      await pump(
        tester,
        size: const Size(320, 568),
        textScale: textScale,
        training: training,
      );
      if (training.isNotEmpty) {
        WorkoutTimers.instance.addStopwatch(h.provider.workout!.id);
      }
      await offer(tester, [
        change(
          'a',
          lines: [
            'Bulgarian Split Squat: 102.5 → 107.5 lb, 3 × 12 from set 3',
            'Bulgarian Split Squat: No warm-ups',
            for (var i = 0; i < 8; i++) 'Lift $i: Added',
          ],
        ),
      ]);
      expectOpen();
      for (final answer in [copy.changes.accept, copy.changes.deny]) {
        expect(find.text(answer).hitTestable(), findsOne);
        // Whole, inside its button.
        expect(tester.getRect(find.text(answer)).height, lessThanOrEqualTo(48));
      }
      // By the card: so much is out that the handle is off the top.
      await tester.drag(accept, const Offset(0, 600));
      await settle(tester);
      expectTucked();
      await close(tester);
    });
  }
}

const _handleSize = Size(36, 4);
