import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/group.pb.dart';
import 'package:schlift/gen/workout/v1/settings.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/workout_shape.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/follow_provider.dart';
import 'package:schlift/widgets/following_line.dart';
import 'package:schlift/providers/multiplayer_provider.dart';
import 'package:schlift/screens/home/home_screen.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/error_modal_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/multiplayer_service.dart';
import 'package:schlift/services/wearable_bridge_service.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/theme/theme_spec.dart';
import 'package:schlift/widgets/participant_ticker.dart';

import '../support/provider_harness.dart';

/// The session as the stream would bring it: [partners], set by the test.
class _Session extends MultiplayerProvider {
  _Session()
    : super(MultiplayerServiceWrapper(GrpcClient(host: '127.0.0.1', port: 1)));

  List<ParticipantStatus> partners = const [];

  @override
  List<ParticipantStatus> get participants => partners;

  void show(List<ParticipantStatus> next) {
    partners = next;
    notifyListeners();
  }
}

/// Alex, training [name]: three sets of each lift (or as [counts] says)
/// at [weight], in order, each lift in the group beside it ('' for none);
/// [removed] cancelled.
ParticipantStatus alex(
  List<(String, String)> lifts, {
  String name = 'Push day',
  double weight = 100,
  Set<String> removed = const {},
  Map<String, int> counts = const {},
}) {
  final sets = <ProposedSet>[];
  for (final (lift, group) in lifts) {
    for (var i = 0; i < (counts[lift] ?? 3); i++) {
      sets.add(
        ProposedSet(
          id: '$lift-$i',
          workoutId: 'theirs',
          workoutOrder: sets.length,
          exercise: lift,
          targetReps: 5,
          targetWeight: weight,
          group: group,
          cancelled: removed.contains(lift),
        ),
      );
    }
  }
  return ParticipantStatus(
    user: User(id: 'alex', name: 'alex', profileEmoji: '🦍'),
    activeWorkoutId: 'theirs',
    activeWorkout: Workout(id: 'theirs', name: name),
    proposedSets: sets,
  );
}

class _Rig {
  final ProviderHarness h;
  final _Session session;
  final FollowProvider follow;
  _Rig(this.h, this.session, this.follow);

  WorkoutShape get mine => WorkoutShape.of(
    h.provider.proposedSets,
    WorkoutShape.doneIds(h.provider.completedSets),
  );
}

/// A real core and workout, a session of [partners], following asked of
/// [ask] (the on-screen dialog when null).
Future<_Rig> _rig(
  WidgetTester tester,
  List<ParticipantStatus> partners, {
  Future<bool> Function(String)? ask,
}) async {
  final h = (await tester.runAsync(() async {
    final h = await ProviderHarness.boot();
    await h.service.completeOnboarding(
      unit: WeightUnit.WEIGHT_UNIT_LB,
      libraryIds: ['stronglifts_a', 'stronglifts_b'],
    );
    await h.provider.loadActiveWorkout('test');
    return h;
  }))!;
  final session = _Session()..partners = partners;
  final follow = FollowProvider(h.provider, session, ask: ask);
  addTearDown(() {
    follow.dispose();
    session.dispose();
    h.dispose();
  });
  return _Rig(h, session, follow);
}

/// Let the core answer until [done].
Future<void> until(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 60 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
  expect(done(), isTrue);
}

Future<void> _pumpHome(WidgetTester tester, _Rig r) async {
  tester.view.physicalSize = const Size(1080, 2280);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  final grpc = GrpcClient(host: '127.0.0.1', port: 1);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: r.h.provider),
        ChangeNotifierProvider.value(value: r.h.settings),
        ChangeNotifierProvider<FollowProvider>.value(value: r.follow),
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
      child: MaterialApp(
        theme: AppTheme.theme,
        home: const Scaffold(body: HomeScreen()),
      ),
    ),
  );
  await tester.pump();
}

/// My working sets of [lift], and how many of them are done.
(int, int) _count(_Rig r, String lift) =>
    (r.mine.sets[lift] ?? 0, r.mine.doneSets[lift] ?? 0);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('their set count is mine: dropped, added, never under what '
      'I have done', (tester) async {
    final r = await _rig(tester, [
      alex([('bench_press', ''), ('squat', '')]),
    ]);
    // Done before, so no ramp: working sets from the start.
    await tester.runAsync(
      () => r.h.seedHistory({'bench_press': (100, 5), 'squat': (150, 5)}),
    );
    await tester.runAsync(() => r.follow.start(r.session.partners.single));
    // Their three, from the start.
    // Each lift is its own change, one after the other.
    await until(
      tester,
      () => ['bench_press', 'squat'].every((l) => _count(r, l).$1 == 3),
    );
    final weights = {
      for (final s in r.h.provider.proposedSets) s.id: s.targetWeight,
    };

    // One dropped.
    r.session.show([
      alex([('bench_press', ''), ('squat', '')], counts: {'bench_press': 2}),
    ]);
    await until(tester, () => _count(r, 'bench_press').$1 == 2);
    expect(_count(r, 'squat').$1, 3);
    // My weights stay mine.
    for (final s in r.h.provider.proposedSets) {
      if (weights.containsKey(s.id) && !s.cancelled) {
        expect(s.targetWeight, weights[s.id]);
      }
    }

    // Two added.
    r.session.show([
      alex([('bench_press', ''), ('squat', '')], counts: {'bench_press': 4}),
    ]);
    await until(tester, () => _count(r, 'bench_press').$1 == 4);

    // I do three; they go down to one: my three done stay.
    final mine = r.h.provider.proposedSets
        .where((s) => s.exercise == 'bench_press' && !s.cancelled)
        .where((s) => !s.warmup && !s.calibration)
        .take(3)
        .toList();
    await tester.runAsync(() async {
      for (final s in mine) {
        await r.h.provider.completeSet(
          s.id,
          s.targetReps,
          s.targetWeight.toDouble(),
        );
      }
    });
    await until(tester, () => _count(r, 'bench_press').$2 == 3);
    r.session.show([
      alex([('bench_press', ''), ('squat', '')], counts: {'bench_press': 1}),
    ]);
    await until(tester, () => _count(r, 'bench_press').$1 == 3);
    expect(_count(r, 'bench_press'), (3, 3));
    expect(r.follow.isFollowing, isTrue);
  });

  testWidgets('their set count leaves the weight I went on to', (tester) async {
    final r = await _rig(tester, [
      alex([('squat', '')]),
    ]);
    await tester.runAsync(() => r.h.seedHistory({'squat': (150, 5)}));
    await tester.runAsync(() => r.follow.start(r.session.partners.single));
    await until(tester, () => _count(r, 'squat').$1 == 3);
    final first = r.h.provider.proposedSets.firstWhere(
      (s) => s.exercise == 'squat' && !s.warmup && !s.cancelled,
    );
    await tester.runAsync(
      () => r.h.provider.completeSet(
        first.id,
        first.targetReps,
        first.targetWeight,
      ),
    );
    await tester.runAsync(
      () => r.h.provider.adjustExerciseWeight('squat', 100),
    );
    for (final sets in [5, 2]) {
      r.session.show([
        alex([('squat', '')], counts: {'squat': sets}),
      ]);
      await until(tester, () => _count(r, 'squat').$1 == sets);
      final left = r.h.provider.proposedSets.where(
        (s) =>
            s.exercise == 'squat' &&
            !s.warmup &&
            !s.cancelled &&
            s.id != first.id,
      );
      expect({for (final s in left) s.targetWeight}, {100.0});
    }
  });

  testWidgets('reopened, a partner not heard from yet is still followed', (
    tester,
  ) async {
    final partner = alex([('squat', '')]);
    final r = await _rig(tester, [partner]);
    await tester.runAsync(() => r.follow.start(partner));
    await until(
      tester,
      () => _count(r, 'squat').$1 > 0 || r.mine.lifts.isNotEmpty,
    );
    // The app opened again: the session first, then what they are doing.
    final session = _Session()
      ..partners = [ParticipantStatus(user: partner.user)];
    final again = FollowProvider(r.h.provider, session);
    addTearDown(() {
      again.dispose();
      session.dispose();
    });
    await until(tester, () => again.isFollowing);
    session.show([ParticipantStatus(user: partner.user)]);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    expect(again.isFollowing, isTrue);
    session.show([partner]);
    await tester.pump();
    expect(again.isFollowing, isTrue);
    // Heard from, then their workout gone: over.
    session.show([ParticipantStatus(user: partner.user)]);
    await until(tester, () => !again.isFollowing);
  });

  testWidgets('changing my own set count asks first', (tester) async {
    final r = await _rig(tester, [
      alex([('bench_press', '')]),
    ]);
    await tester.runAsync(() => r.h.seedHistory({'bench_press': (100, 5)}));
    await tester.runAsync(() => r.follow.start(r.session.partners.single));
    await until(tester, () => _count(r, 'bench_press').$1 == 3);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        navigatorKey: ErrorModalService.rootNavigatorKey,
        home: const Scaffold(body: SizedBox.shrink()),
      ),
    );
    final weight = r.h.provider.proposedSets
        .lastWhere((s) => s.exercise == 'bench_press')
        .targetWeight
        .toDouble();
    var done = false;
    r.h.provider
        .adjustExerciseWeight('bench_press', weight, sets: 5)
        .then((_) => done = true);
    await tester.pumpAndSettle();
    expect(
      find.text(copy.follow.breakUpBody.replaceAll('{username}', 'alex')),
      findsOneWidget,
    );
    await tester.tap(find.text(copy.follow.keepFollowing));
    await tester.pumpAndSettle();
    await until(tester, () => done);
    expect(_count(r, 'bench_press').$1, 3);
    expect(r.follow.isFollowing, isTrue);
  });

  testWidgets('a partner training shows first on Home, on their colour, and '
      'Start does their workout with my numbers', (tester) async {
    final partner = alex([
      ('bench_press', 'g1'),
      ('barbell_row', 'g1'),
      ('their_own_lift', ''),
      ('squat', ''),
    ], weight: 999);
    final r = await _rig(tester, [partner]);
    await _pumpHome(tester, r);

    final label = copy.follow.chip
        .replaceAll('{username}', 'alex')
        .replaceAll('{workout}', 'Push day');
    final chip = find.widgetWithText(PartnerChip, label);
    expect(chip, findsOneWidget);
    expect(
      find.descendant(of: chip, matching: find.text('🦍')),
      findsOneWidget,
    );
    // Before the rotation's.
    expect(
      tester.getTopLeft(chip).dx,
      lessThan(tester.getTopLeft(find.text('StrongLifts A').first).dx),
    );
    final fill = participantProfileColor(partner);
    final box = tester.widget<Container>(
      find.descendant(of: chip, matching: find.byType(Container)).first,
    );
    expect((box.decoration! as BoxDecoration).color, fill);
    final ink = tester.widget<Text>(find.text(label)).style!.color;
    final tokens = tester.element(chip).tokens;
    expect(ink, tokens.inkOn(fill));

    // Picked: its lifts, planned as mine, the one I haven't said.
    await tester.tap(chip);
    await until(
      tester,
      () => find.textContaining('Not in your programme').evaluate().isNotEmpty,
    );
    expect(find.text('Push day'), findsOneWidget);

    await tester.tap(find.text(copy.home.start));
    await until(
      tester,
      () => r.h.provider.hasActiveWorkout && r.follow.isFollowing,
    );
    await until(tester, () => r.mine.groups.isNotEmpty);
    expect(r.h.provider.workout!.name, 'Push day');
    expect(r.h.provider.workout!.templateId, '');
    expect(r.mine.lifts, ['bench_press', 'barbell_row', 'squat']);
    expect(r.mine.groups, [
      ['bench_press', 'barbell_row'],
    ]);
    // My numbers, not theirs.
    expect(
      r.h.provider.proposedSets.where((s) => s.targetWeight == 999),
      isEmpty,
    );
    // Nothing saved to my programme.
    expect(r.h.provider.templates.where((t) => t.name == 'Push day'), isEmpty);
    expect(r.follow.followingName, 'alex');

    // The workout says whom it follows, on their colour, their emoji first.
    await tester.pumpWidget(
      ChangeNotifierProvider<FollowProvider>.value(
        value: r.follow,
        child: MaterialApp(
          theme: AppTheme.theme,
          home: const Scaffold(body: FollowingLine()),
        ),
      ),
    );
    final line = find.byType(FollowingLine);
    final band = tester.widget<Container>(
      find.descendant(of: line, matching: find.byType(Container)).first,
    );
    expect(band.color, fill);
    final words = copy.follow.following.replaceAll('{username}', 'alex');
    expect(tester.widget<Text>(find.text(words)).style!.color, ink);
    expect(
      tester.getTopLeft(find.text('🦍')).dx,
      lessThan(tester.getTopLeft(find.text(words)).dx),
    );
  });

  testWidgets('a partner who starts while Home is open shows at once', (
    tester,
  ) async {
    final r = await _rig(tester, const []);
    await _pumpHome(tester, r);
    expect(find.byType(PartnerChip), findsNothing);

    r.session.show([
      alex([('bench_press', '')], weight: 100),
    ]);
    await tester.pump();
    expect(find.byType(PartnerChip), findsOneWidget);

    r.session.show(const []);
    await tester.pump();
    expect(find.byType(PartnerChip), findsNothing);
  });

  testWidgets('their add is mine too; their weight change is not', (
    tester,
  ) async {
    final r = await _rig(tester, [
      alex([('bench_press', ''), ('squat', '')]),
    ]);
    await tester.runAsync(() => r.follow.start(r.session.partners.single));
    await until(tester, () => r.mine.lifts.length == 2);
    final before = [
      for (final s in r.h.provider.proposedSets) s.writeToBuffer(),
    ];

    // Heavier for them: mine stays exactly as it was.
    r.session.show([
      alex([('bench_press', ''), ('squat', '')], weight: 500),
    ]);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    expect([
      for (final s in r.h.provider.proposedSets) s.writeToBuffer(),
    ], before);

    // Deadlift added, first; squat taken out.
    r.session.show([
      alex(
        [('deadlift', ''), ('bench_press', ''), ('squat', '')],
        removed: {'squat'},
      ),
    ]);
    await until(
      tester,
      () =>
          r.mine.lifts.length == 2 &&
          r.mine.lifts.first == 'deadlift' &&
          r.mine.lifts.last == 'bench_press',
    );
    expect(r.follow.isFollowing, isTrue);

    // They finish: following stops, my workout carries on.
    r.session.show([
      alex([('deadlift', ''), ('bench_press', '')])
        ..activeWorkout.endedAtMs = Int64(1),
    ]);
    await until(tester, () => !r.follow.isFollowing);
    expect(r.h.provider.hasActiveWorkout, isTrue);
  });

  testWidgets('an edit of my own asks first: keep following leaves it, '
      'break up makes it', (tester) async {
    final r = await _rig(tester, [
      alex([('bench_press', ''), ('squat', '')]),
    ]);
    await tester.runAsync(() => r.follow.start(r.session.partners.single));
    await until(tester, () => r.mine.lifts.length == 2);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        navigatorKey: ErrorModalService.rootNavigatorKey,
        home: const Scaffold(body: SizedBox.shrink()),
      ),
    );
    final body = copy.follow.breakUpBody.replaceAll('{username}', 'alex');
    expect(body, contains('You are following alex. Do you want to break up?'));

    var removed = false;
    void remove() =>
        r.h.provider.removeExercise('squat').then((_) => removed = true);
    remove();
    await tester.pumpAndSettle();
    expect(find.text(body), findsOneWidget);
    await tester.tap(find.text(copy.follow.keepFollowing));
    await tester.pumpAndSettle();
    await until(tester, () => removed);
    expect(find.text(body), findsNothing);
    expect(r.mine.lifts, ['bench_press', 'squat']);
    expect(r.follow.isFollowing, isTrue);

    removed = false;
    remove();
    await tester.pumpAndSettle();
    await tester.tap(find.text(copy.follow.breakUp));
    await tester.pumpAndSettle();
    await until(tester, () => removed && r.mine.lifts.length == 1);
    expect(r.follow.isFollowing, isFalse);

    // Broken up: their changes are theirs alone.
    r.session.show([
      alex([('deadlift', ''), ('bench_press', ''), ('squat', '')]),
    ]);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    expect(r.mine.lifts, ['bench_press']);
  });
}
