import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/group.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart' show User;
import 'package:schlift/providers/multiplayer_provider.dart';
import 'package:schlift/services/account_sync.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/multiplayer_service.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/motivation_banner.dart';

/// A stream that brings down what [send] is given.
class _Feed extends AccountSync {
  _Feed() : super(GrpcClient(host: '127.0.0.1', port: 1));

  final _sent = StreamController<Motivation>.broadcast();

  void send(Motivation m) => _sent.add(m);

  @override
  Stream<Motivation> get motivations => _sent.stream;
}

Motivation _from(String id, String text) => Motivation(
  id: id,
  from: User(id: 'a', name: 'alice', profileEmoji: '🦍'),
  text: text,
);

void main() {
  testWidgets('a gym bro\'s words show over the app, emoji raining, '
      'until thanked', (tester) async {
    final feed = _Feed();
    final mp = MultiplayerProvider(
      MultiplayerServiceWrapper(GrpcClient(host: '127.0.0.1', port: 1)),
      feed: feed,
    );
    addTearDown(mp.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<MultiplayerProvider>.value(
        value: mp,
        child: MaterialApp(
          theme: AppTheme.theme,
          builder: (_, child) => MotivationOverlay(child: child!),
          home: const Scaffold(body: Text('the page')),
        ),
      ),
    );
    expect(find.byKey(const Key('emoji-rain')), findsNothing);

    feed.send(_from('m1', 'One more rep <b>you</b>'));
    feed.send(_from('m1', 'One more rep <b>you</b>'));
    feed.send(_from('m2', 'Now another'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.text(copy.motivate.from.replaceAll('{name}', 'alice')),
      findsOneWidget,
    );
    expect(find.text('One more rep <b>you</b>'), findsOneWidget);
    expect(find.byKey(const Key('emoji-rain')), findsOneWidget);
    expect(find.text('the page'), findsOneWidget);

    // Thanked: the next, once (the same one twice is shown once).
    await tester.tap(find.text(copy.motivate.thanks));
    await tester.pump();
    expect(find.text('Now another'), findsOneWidget);
    await tester.tap(find.text(copy.motivate.thanks));
    await tester.pump();
    expect(find.text(copy.motivate.thanks), findsNothing);
    expect(find.byKey(const Key('emoji-rain')), findsNothing);
    expect(find.text('the page'), findsOneWidget);
  });

  testWidgets('the app fills the screen under it, motivated or not', (
    tester,
  ) async {
    final feed = _Feed();
    final mp = MultiplayerProvider(
      MultiplayerServiceWrapper(GrpcClient(host: '127.0.0.1', port: 1)),
      feed: feed,
    );
    addTearDown(mp.dispose);
    // An app that takes the room it is given, as a stack of pages does.
    const app = Key('app');
    await tester.pumpWidget(
      ChangeNotifierProvider<MultiplayerProvider>.value(
        value: mp,
        child: MaterialApp(
          theme: AppTheme.theme,
          home: const MotivationOverlay(
            child: SizedBox(key: app, width: 0, height: 0),
          ),
        ),
      ),
    );
    final screen = tester.getSize(find.byType(MaterialApp));
    expect(tester.getSize(find.byKey(app)), screen);

    // However many lines they typed, the way to say thanks is on screen.
    feed.send(_from('m1', 'Go${'\n' * 100}!'));
    await tester.pump();
    expect(find.text(copy.motivate.thanks).hitTestable(), findsOneWidget);
    final banner = tester.getRect(find.byType(MotivationBanner));
    final page = tester.getRect(find.byKey(app));
    expect(page.top, banner.bottom);
    expect(page.bottomRight, screen.bottomRight(Offset.zero));
    expect(page.left, 0);
  });
}
