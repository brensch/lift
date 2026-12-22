import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/group.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart' show User;
import 'package:schlift/logic/clock.dart';
import 'package:schlift/providers/multiplayer_provider.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/multiplayer_service.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/dialogs/motivate_dialog.dart';

class _Service extends MultiplayerServiceWrapper {
  _Service() : super(GrpcClient(host: '127.0.0.1', port: 1));

  final List<String> sent = [];

  @override
  Future<void> motivate(String userId, String text) async => sent.add(text);

  @override
  Future<GetGymBroStatsResponse> getGymBroStats(
    Iterable<String> userIds,
    int utcOffsetSeconds,
  ) async => GetGymBroStatsResponse(
    bros: [GymBroStats(user: User(id: 'dave'), motivateInSeconds: 60)],
  );
}

void main() {
  testWidgets('every example shows in turn, whole, on a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const MotivateDialog(userId: 'bob'),
      ),
    );
    final hints = copy.motivate.hints;
    final box = tester.getSize(find.byType(TextField));
    for (final hint in [...hints, hints.first]) {
      final shown = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text(hint), matching: find.byType(RichText)),
      );
      expect(shown.didExceedMaxLines, isFalse, reason: hint);
      expect(tester.getSize(find.byType(TextField)), box, reason: hint);
      await tester.pump(const Duration(seconds: 3));
    }
  });

  testWidgets('with big text and the keyboard up it can still be sent', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: const MotivateDialog(userId: 'bob'),
      ),
    );
    expect(tester.takeException(), isNull);
    final send = tester.getRect(find.text(copy.motivate.send));
    expect(send.bottom, lessThan(667 - 300));
    expect(tester.getSize(find.byType(TextField)).height, greaterThan(100));
  });

  testWidgets('it stays shut for five minutes after one is sent', (
    tester,
  ) async {
    final service = _Service();
    final mp = MultiplayerProvider(service);
    addTearDown(mp.dispose);
    addTearDown(Clock.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<MultiplayerProvider>.value(
        value: mp,
        child: MaterialApp(
          theme: AppTheme.theme,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showMotivateDialog(context, 'bob'),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    Future<void> open() async {
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    await open();
    await tester.enterText(find.byType(TextField), 'Go');
    await tester.pump();
    await tester.tap(find.text(copy.motivate.send));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(service.sent, ['Go']);
    expect(find.byType(MotivateDialog), findsNothing);

    await open();
    expect(find.byType(MotivateDialog), findsNothing);
    expect(mp.canMotivate('carol'), isTrue, reason: 'only Bob was');

    // Sent before the app was last opened: the server says so.
    await mp.gymBroStats(only: 'dave');
    expect(mp.canMotivate('dave'), isFalse);

    Clock.advance(const Duration(minutes: 5));
    expect(mp.canMotivate('dave'), isTrue);
    await open();
    expect(find.byType(MotivateDialog), findsOneWidget);
  });
}
