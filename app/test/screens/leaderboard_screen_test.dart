import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/group.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart' show User;
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/multiplayer_provider.dart';
import 'package:schlift/screens/leaderboard_screen.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/multiplayer_service.dart';
import 'package:schlift/theme/app_theme.dart';

GymBroStats _bro(String name, GymStats stats) => GymBroStats(
  user: User(id: name, name: name),
  stats: stats,
);

void main() {
  testWidgets('the leaderboard: the motto, a podium, the rest, and those '
      'warming up', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final grpc = GrpcClient(host: '127.0.0.1', port: 1);
    final mp = MultiplayerProvider(MultiplayerServiceWrapper(grpc));
    final auth = AuthProvider(
      authService: AuthService(grpcClient: grpc),
      grpcClient: grpc,
    );
    addTearDown(mp.dispose);
    addTearDown(auth.dispose);
    final stats = GetGymBroStatsResponse(
      mine: GymStats(gymStreakWeeks: 2, yapPercent: 5),
      bros: [
        _bro('amy', GymStats(gymStreakWeeks: 6, yapPercent: 30)),
        _bro('ben', GymStats(gymStreakWeeks: 4)),
        _bro('cat', GymStats(gymStreakWeeks: 1)),
        _bro('dan', GymStats(warmingUp: true)),
      ],
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<MultiplayerProvider>.value(value: mp),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          home: LeaderboardScreen(loaded: stats),
        ),
      ),
    );
    await tester.pump();
    final c = copy.leaderboard;
    expect(find.text(c.motto), findsOneWidget);
    expect(find.text(c.mottoAlso), findsOneWidget);
    // Opens on yap: least first, and those with none yet at the end.
    expect(find.text(c.yapAbout), findsOneWidget);
    expect(find.text('+5%'), findsOneWidget);
    expect(find.text('+30%'), findsOneWidget);

    await tester.tap(find.text(c.gymStreak));
    await tester.pump();
    // Amy, Ben and you on the podium; Cat fourth.
    expect(find.text('amy'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('cat'), findsOneWidget);
    expect(find.text(c.warmingUp.replaceAll('{name}', 'dan')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
