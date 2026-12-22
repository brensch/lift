import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/group.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart' show User;
import 'package:schlift/providers/multiplayer_provider.dart';
import 'package:schlift/screens/gym_bro_screen.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/multiplayer_service.dart';
import 'package:schlift/theme/app_icons.dart';
import 'package:schlift/theme/app_theme.dart';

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

GetGymBroStatsResponse _stats({required bool training}) =>
    GetGymBroStatsResponse(
      mine: GymStats(),
      bros: [
        GymBroStats(
          user: _bob,
          training: training,
          workoutName: training ? 'Leg day' : '',
          stats: GymStats(
            gymStreakWeeks: 4,
            recentWeeks: List.generate(10, (i) => i >= 6),
            muscleStreakWeeks: 2,
            gymDaysThisMonth: 9,
            hugerPercent: 12.4,
            lifts: [LiftGain(exercise: 'squat', name: 'Squat', percent: 15)],
          ),
          together: TogetherStats(workouts: 7, streakWeeks: 3),
        ),
      ],
    );

Future<_Service> _open(WidgetTester tester, {required bool training}) async {
  final service = _Service();
  final mp = MultiplayerProvider(service);
  await mp.loadTrainingPartners();
  addTearDown(mp.dispose);
  // Tall enough for the whole page.
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<GrpcClient>.value(value: service.client),
        ChangeNotifierProvider<MultiplayerProvider>.value(value: mp),
      ],
      child: MaterialApp(
        theme: AppTheme.theme,
        home: GymBroScreen(
          userId: 'bob',
          loaded: _stats(training: training),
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
    expect(
      find.text(copy.gymBro.training.replaceAll('{name}', 'bob')),
      findsOneWidget,
    );
    expect(find.text('Leg day'), findsOneWidget);
    expect(find.text(copy.gymBro.motivate), findsOneWidget);

    await tester.tap(find.text(copy.gymBro.motivate));
    await tester.pumpAndSettle();
    expect(find.text(copy.motivate.title), findsOneWidget);
  });

  testWidgets('one who isn\'t training has no strip, and their numbers '
      'are percentages and counts', (tester) async {
    await _open(tester, training: false);
    expect(find.text(copy.gymBro.motivate), findsNothing);
    expect(
      find.text(copy.gymBro.gymStreak.replaceAll('{n}', '4')),
      findsOneWidget,
    );
    expect(find.text('+12%'), findsOneWidget);
    expect(find.text('+15%'), findsOneWidget);
    expect(find.text('7'), findsOneWidget, reason: 'werkouts together');
    expect(find.text(copy.gymBro.yap), findsNothing, reason: 'too few');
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
