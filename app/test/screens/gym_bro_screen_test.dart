import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/group.pb.dart';
import 'package:fixnum/fixnum.dart';
import 'package:schlift/gen/workout/v1/settings.pb.dart' show Food;
import 'package:schlift/gen/workout/v1/workout.pb.dart' show User;
import 'package:schlift/logic/achievements.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/multiplayer_provider.dart';
import 'package:schlift/providers/settings_provider.dart';
import 'package:schlift/screens/achievements_screen.dart';
import 'package:schlift/screens/gym_bro_screen.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/multiplayer_service.dart';
import 'package:schlift/services/workout_service.dart';
import 'package:schlift/theme/app_icons.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/theme/theme_spec.dart';
import 'package:schlift/widgets/gym_bro/plate.dart';
import 'package:schlift/widgets/split_bar.dart';
import 'package:schlift/widgets/gym_bro/hero.dart';

final _bob = User(
  id: 'bob',
  name: 'bob',
  profileEmoji: '🦍',
  profileColorHex: '#3366CC',
);

/// One gym bro, Bob, and the bells it is asked to ring.
class _Service extends MultiplayerServiceWrapper {
  _Service() : this._(GrpcClient(host: '127.0.0.1', port: 1));

  _Service._(this.client) : super(client);

  final GrpcClient client;

  final List<bool> alerts = [];

  @override
  Future<GetGymBroStatsResponse> getGymBroStats(
    Iterable<String> userIds,
    int utcOffsetSeconds,
  ) async => _stats(training: false);

  @override
  Future<List<TrainingPartner>> getTrainingPartners() async => [
    TrainingPartner(user: _bob),
  ];

  @override
  Future<void> setFriendAlert(
    String userId,
    FriendAlert alert,
    bool on,
  ) async => alerts.add(on);
}

/// Signed in as Bob, whose page is then his own.
class _AsBob extends AuthProvider {
  _AsBob({required super.authService, required super.grpcClient});

  @override
  String? get userId => _bob.id;

  @override
  String? get username => _bob.name;
}

/// The settings as they are before any account: pounds.
class _NoAccount implements CoreSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

WorkoutAverages _averages(int rest, double reps, double sets) =>
    WorkoutAverages(
      restSeconds: rest,
      repsDonePercent: reps,
      sets: sets,
      recordsInTen: 1,
    );

final _full = GymStats(
  firstTrainedAtMs: Int64(DateTime(2025, 3, 4).millisecondsSinceEpoch),
  gymStreakWeeks: 4,
  recentWeeks: List.generate(10, (i) => i >= 6),
  muscleStreakWeeks: 2,
  recentMuscleWeeks: List.generate(10, (i) => i >= 8),
  gymDaysThisMonth: 9,
  hugerPercent: 12.4,
  totalWorkouts: 181,
  totalSets: 764,
  totalKcal: 30000,
  liftingMs: Int64(20 * 3600 * 1000),
  restingMs: Int64(60 * 3600 * 1000),
  yappingMs: Int64(20 * 3600 * 1000),
  totalMs: Int64(104 * 3600 * 1000),
  food: Food(key: 'burger', kcal: 500),
  lifts: [
    LiftGain(
      exercise: 'squat',
      name: 'Squat',
      percent: 15,
      fromMax: 200,
      max: 230,
      trend: [200, 210, 230],
    ),
    LiftGain(
      exercise: 'pull_up',
      name: 'Pull Up',
      percent: -10,
      fromMax: 10,
      max: 9,
      bodyweight: true,
      trend: [10, 9],
    ),
  ],
  achievements: [
    Achievement(
      key: 'workouts_100',
      earnedAtMs: Int64(DateTime(2025, 12, 21).millisecondsSinceEpoch),
      have: 100,
      need: 100,
    ),
    Achievement(key: 'streak_13', have: 4, need: 13),
    Achievement(key: 'from_a_later_version', have: 1, need: 2),
    Achievement(key: 'dawn'),
    Achievement(),
  ],
);

final _together = TogetherStats(
  workouts: 23,
  mine: TogetherSide(
    sets: 215,
    yappedMs: Int64(290 * 60000),
    plannedRestSeconds: 180,
    together: _averages(262, 94, 9.3),
    apart: _averages(200, 90, 9.8),
  ),
  theirs: TogetherSide(sets: 197),
);

GetGymBroStatsResponse _stats({
  required bool training,
  GymStats? stats,
  TogetherStats? together,
}) => GetGymBroStatsResponse(
  mine: GymStats(),
  bros: [
    GymBroStats(
      user: _bob,
      training: training,
      workoutName: training ? 'Leg day' : '',
      stats: stats ?? _full,
      together: together ?? _together,
    ),
  ],
);

Future<_Service> _open(
  WidgetTester tester, {
  required bool training,
  GymStats? stats,
  TogetherStats? together,
  GetGymBroStatsResponse? loaded,
  double width = 800,
  double textScale = 1,
  bool own = false,
}) async {
  final service = _Service();
  final auth = (own ? _AsBob.new : AuthProvider.new)(
    authService: AuthService(grpcClient: service.client),
    grpcClient: service.client,
  );
  addTearDown(auth.dispose);
  final mp = MultiplayerProvider(service);
  await mp.loadTrainingPartners();
  addTearDown(mp.dispose);
  // Tall enough for the whole page.
  tester.view.physicalSize = Size(width, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<GrpcClient>.value(value: service.client),
        ChangeNotifierProvider<MultiplayerProvider>.value(value: mp),
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider(
          create: (_) => SettingsProvider(WorkoutServiceWrapper(_NoAccount())),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.theme,
        home: MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          maxScaleFactor: textScale,
          child: GymBroScreen(
            key: UniqueKey(),
            userId: 'bob',
            loaded:
                loaded ??
                _stats(training: training, stats: stats, together: together),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return service;
}

void main() {
  testWidgets('a gym bro training now has the strip to motivate them', (
    tester,
  ) async {
    await _open(tester, training: true);
    expect(find.text(copy.gymBro.training), findsOneWidget);
    expect(find.text('Leg day'), findsOneWidget);
    expect(find.text(copy.gymBro.motivate), findsOneWidget);

    await tester.tap(find.text(copy.gymBro.motivate));
    await tester.pumpAndSettle();
    expect(find.text(copy.motivate.title), findsOneWidget);
  });

  testWidgets('the top: how much huger, what they put in, and their '
      'streaks', (tester) async {
    await _open(tester, training: false);
    final c = copy.gymBro;
    expect(find.text(c.motivate), findsNothing);
    expect(
      find.text(c.liftingSince.replaceAll('{month}', 'Mar 2025')),
      findsOneWidget,
    );
    expect(find.text('+12%'), findsOneWidget);
    expect(find.text('181'), findsOneWidget);
    // Where the time went, as in the menu, under the plates.
    final time = tester.getRect(find.byType(SplitBar));
    expect(find.textContaining('60%', findRichText: true), findsOneWidget);
    expect(find.text('104:00h'), findsOneWidget);
    expect(
      time.top,
      greaterThan(
        tester.getBottomLeft(find.byKey(const Key('gym-bro-achievements'))).dy,
      ),
    );
    expect(find.text('764'), findsOneWidget);
    expect(find.text('60'), findsOneWidget, reason: '30,000 in burgers');
    expect(find.text('9'), findsWidgets);
    expect(find.text('4 ${c.gymStreak}', findRichText: true), findsOneWidget);
    expect(
      find.text('2 ${c.muscleStreak}', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('their emoji is one with the bar\'s, scrolled or pulled, and '
      'goes under the clock', (tester) async {
    await _open(tester, training: false);
    tester.view.physicalSize = const Size(400, 700);
    tester.view.padding = const FakeViewPadding(top: 40);
    await tester.pumpAndSettle();
    final page = find.byType(SingleChildScrollView).first;
    final barEmoji = find.byType(GymBroBarEmoji);
    void one() {
      final emoji = find.descendant(
        of: find.byType(GymBroHero),
        matching: find.text('🦍'),
      );
      final inBar = find.descendant(of: barEmoji, matching: find.text('🦍'));
      expect(
        tester.getRect(emoji.first),
        rectMoreOrLessEquals(tester.getRect(inBar), epsilon: 0.01),
      );
    }

    one();
    final pull = await tester.startGesture(tester.getCenter(page));
    for (var i = 0; i < 6; i++) {
      await pull.moveBy(const Offset(0, 40));
      await tester.pump(const Duration(milliseconds: 16));
      one();
    }
    await pull.up();
    await tester.pumpAndSettle();
    await tester.drag(page, const Offset(0, -60));
    await tester.pumpAndSettle();
    one();
    final clip = find.descendant(of: barEmoji, matching: find.byType(ClipRect));
    expect(tester.getRect(clip).top, 40);
  });

  testWidgets('not huger, the streak leads; with neither, nothing does', (
    tester,
  ) async {
    await _open(
      tester,
      training: false,
      stats: GymStats(hugerPercent: -3, gymStreakWeeks: 5),
    );
    expect(find.text('-3%'), findsNothing);
    expect(find.text(copy.gymBro.streakBig), findsOneWidget);
    await _open(tester, training: false, stats: GymStats());
    expect(find.text(copy.gymBro.streakBig), findsNothing);
    expect(find.text(copy.gymBro.liftsNone), findsOneWidget);
  });

  testWidgets('each lift\'s max then and now, a bodyweight one in reps', (
    tester,
  ) async {
    await _open(tester, training: false);
    expect(find.text('200'), findsOneWidget);
    expect(find.text('230'), findsOneWidget);
    expect(find.text('+15%'), findsOneWidget);
    expect(
      find.text('Pull Up ${copy.gymBro.unitReps}', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('-10%'), findsOneWidget);
  });

  testWidgets('the two of you: the sets, the yap and who is better for it', (
    tester,
  ) async {
    await _open(tester, training: false);
    final c = copy.gymBro;
    expect(find.text('412'), findsOneWidget);
    expect(find.text(c.setsIn.replaceAll('{n}', '23')), findsOneWidget);
    expect(find.text('197'), findsOneWidget);
    expect(find.text('215'), findsOneWidget);
    expect(find.text('+31%'), findsOneWidget);
    expect(find.text('3:20'), findsOneWidget);
    expect(find.text('4:22'), findsOneWidget);
    expect(
      find.text('4h 50m${c.pureChat}', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.text(c.nameAlone.replaceAll('{name}', 'bob')),
      findsNothing,
      reason: 'too few of his to compare',
    );
    // Orange is whichever was better: together for reps, alone for sets.
    final t = AppTheme.theme.extension<ThemeSpec>()!;
    Color? colour(String text) =>
        tester.widget<Text>(find.text(text)).style?.color;
    expect(colour('94%'), t.primaryText);
    expect(colour('90%'), isNot(t.primaryText));
    expect(colour('9.8'), t.primaryText);
    expect(colour('9.3'), isNot(t.primaryText));
  });

  testWidgets('never trained together says so, and too few to compare', (
    tester,
  ) async {
    await _open(tester, training: false, together: TogetherStats());
    expect(find.text(copy.gymBro.togetherNone), findsOneWidget);
    await _open(
      tester,
      training: false,
      together: TogetherStats(workouts: 1, mine: TogetherSide(sets: 9)),
    );
    expect(find.text(copy.gymBro.setsInOne), findsOneWidget);
    expect(find.text(copy.gymBro.compareNone), findsOneWidget);
    expect(find.text(copy.gymBro.better), findsNothing);
  });

  testWidgets('the plates open every achievement', (tester) async {
    await _open(tester, training: false);
    await tester.tap(find.byKey(const Key('gym-bro-achievements')));
    await tester.pumpAndSettle();
    final c = copy.achievements;
    expect(find.byType(AchievementsScreen), findsOneWidget);
    expect(
      find.text(c.count.replaceAll('{n}', '1').replaceAll('{all}', '4')),
      findsOneWidget,
      reason: 'one this version does not know is left out',
    );
    expect(find.text(c.workouts100.name), findsOneWidget);
    expect(find.text('4 / 13'), findsOneWidget);
    expect(find.text(c.dawn.name), findsOneWidget);
    expect(find.text(c.secretName), findsOneWidget);
  });

  testWidgets('your own page is about you alone, with a pencil', (
    tester,
  ) async {
    await _open(
      tester,
      training: false,
      own: true,
      loaded: GetGymBroStatsResponse(mine: _full),
    );
    expect(find.text(_bob.name), findsOneWidget);
    expect(find.text('764'), findsOneWidget);
    expect(find.text(copy.gymBro.lift), findsOneWidget);
    expect(find.byKey(const Key('edit-profile')), findsOneWidget);
    expect(find.byKey(const Key('gym-bro-bell')), findsNothing);
    expect(find.byKey(const Key('gym-bro-together')), findsNothing);
    expect(find.text(copy.gymBro.togetherNone), findsNothing);
    expect(find.text(copy.multiplayer.removeFriend), findsNothing);
  });

  testWidgets('until any can be earned they are secrets, coming soon', (
    tester,
  ) async {
    final loaded = _stats(training: false);
    loaded.bros.single.stats.achievements
      ..clear()
      ..addAll([for (var i = 0; i < 26; i++) Achievement()]);
    await _open(tester, training: false, loaded: loaded);
    expect(find.byType(AchievementPlate), findsNWidgets(6));
    await tester.tap(find.byKey(const Key('gym-bro-achievements')));
    await tester.pumpAndSettle();
    expect(find.text(copy.achievements.comingSoon), findsOneWidget);
    expect(find.text(copy.achievements.notYet), findsNothing);
    expect(find.text(copy.achievements.secretName), findsWidgets);
  });

  test('every plate has a name', () {
    for (final key in AchievementPlate.keys) {
      expect(achievementCopy(key), isNotNull, reason: key);
    }
  });

  testWidgets('fits a small phone, a lopsided pair and big text', (
    tester,
  ) async {
    for (final scale in [1.0, 1.6, 2.0]) {
      await _open(
        tester,
        training: true,
        width: 320,
        textScale: scale,
        together: _together.deepCopy()
          ..mine.sets = 1292
          ..theirs.sets = 120,
      );
      expect(tester.takeException(), isNull, reason: '$scale');
      for (final figure in ['120', '1292', '4:22', '94%', '230']) {
        final box = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.text(figure),
            matching: find.byType(RichText),
          ),
        );
        expect(
          box.getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: figure.length),
          ),
          hasLength(1),
          reason: '$figure on one line at $scale',
        );
      }
    }
  });

  testWidgets('no answer about them says so, and asks again', (tester) async {
    await _open(tester, training: false, loaded: GetGymBroStatsResponse());
    expect(find.text(copy.gymBro.failed), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.tap(find.text(copy.startup.retry));
    await tester.pump();
    expect(find.text('764'), findsOneWidget);
  });

  testWidgets('the bell turns telling you of their start on and off', (
    tester,
  ) async {
    final service = await _open(tester, training: false);
    Icon bell() => tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const Key('gym-bro-bell')),
        matching: find.byType(Icon),
      ),
    );
    expect(bell().icon, AppIcons.bellOff);

    await tester.tap(find.byKey(const Key('gym-bro-bell')));
    await tester.pump();
    expect(bell().icon, AppIcons.bellOn);
    await tester.tap(find.byKey(const Key('gym-bro-bell')));
    await tester.pump();
    expect(bell().icon, AppIcons.bellOff);
    expect(service.alerts, [true, false]);
  });
}
