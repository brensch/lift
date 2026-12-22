import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/events.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/change_rows.dart';
import 'package:schlift/providers/multiplayer_provider.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/multiplayer_service.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/change_card.dart';
import 'package:schlift/widgets/waiting_changes.dart';

import '../support/packed.dart';
import '../support/provider_harness.dart';

Change _change(
  String id, {
  String from = 'person:u2',
  String title = '',
  List<ChangeStep> steps = const [],
}) => Change(
  id: id,
  from: from,
  fromName: from == 'person:u2' ? 'Sam' : 'Alex',
  via: 'Claude',
  title: title,
  steps: steps,
);

ChangeStep _byHand(String line) =>
    ChangeStep(kind: 'set_weight', lines: [line]);

/// A change of a lift's next numbers, as the server places it in the account.
Event _sent(int seq, String id, String exercise) =>
    event(seq, id, DateTime.now().millisecondsSinceEpoch, {
      'changeProposed': {
        'ops': [
          {
            'setWeight': {'exercise': exercise, 'weight': 225.0, 'reps': 5},
          },
        ],
        'from': 'person:u2',
        'fromName': 'Sam',
        'via': 'Claude',
      },
    });

void main() {
  late ProviderHarness h;

  Future<void> pump(WidgetTester tester, Widget child) async {
    h = (await tester.runAsync(ProviderHarness.boot))!;
    addTearDown(h.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.settings),
          ChangeNotifierProvider.value(value: h.provider),
          ChangeNotifierProvider(
            create: (_) => MultiplayerProvider(
              MultiplayerServiceWrapper(GrpcClient(host: '127.0.0.1', port: 1)),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          home: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      ),
    );
  }

  /// Until [done]: the core answers on a thread of its own.
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(done(), isTrue, reason: 'timed out');
    await tester.pumpAndSettle();
  }

  test('changes are grouped by who sent them, in order', () {
    final groups = changesBySender([
      _change('a'),
      _change('b', from: 'person:u3'),
      _change('c'),
    ]);
    expect(
      [
        for (final g in groups) [for (final c in g) c.id],
      ],
      [
        ['a', 'c'],
        ['b'],
      ],
    );
  });

  testWidgets('a row says who, the first and how many more; tapped, their '
      'page', (tester) async {
    final changes = [
      _change('a', title: 'New programme'),
      _change('b', steps: [_byHand('Squat: 225 lb × 5 by hand')]),
    ];
    await pump(tester, WaitingChangeLine(changes: changes));
    // Someone else's waits too: not on this page.
    h.provider.debugChanges = [
      ...changes,
      _change('c', from: 'person:u3', steps: [_byHand('Bench: 185 lb')]),
    ];
    expect(
      find.textContaining(
        "From Sam's Claude: New programme + 1 more",
        findRichText: true,
      ),
      findsOne,
    );
    expect(find.text('Squat'), findsNothing);
    await tester.tap(find.byType(WaitingChangeLine));
    await tester.pumpAndSettle();
    expect(find.byType(ChangesScreen), findsOne);
    expect(find.byType(ChangeCard), findsNWidgets(2));
    expect(find.text('Squat'), findsOne);
    expect(find.text('Bench'), findsNothing);
  });

  test('a programme change with no title is called that', () {
    final change = _change(
      'a',
      steps: [
        ChangeStep(kind: 'set_program', lines: ['Programme: Mine']),
      ],
    );
    expect(titleOfChange(change), copy.changes.programChanged);
  });

  testWidgets('the page has a card for each, in order, each answered on its '
      'own; it closes after the last', (tester) async {
    await pump(tester, const SizedBox());
    await tester.runAsync(() async {
      await h.core.receive(
        packed([_sent(1, 'a', 'squat'), _sent(2, 'b', 'bench_press')]),
      );
      await h.provider.refreshChanges();
    });
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute<void>(
            builder: (_) => const ChangesScreen(from: 'person:u2'),
          ),
        );
    await tester.pumpAndSettle();
    List<String> shown() => [
      for (final card in tester.widgetList<ChangeCard>(find.byType(ChangeCard)))
        card.change.id,
    ];
    // Answered and looked at again: how it went.
    bool went(String id, ChangeState state) =>
        h.provider.changes.any((c) => c.id == id && c.state == state);
    expect(shown(), ['a', 'b']);

    await tester.tap(find.text(copy.changes.accept).first);
    await until(tester, () => went('a', ChangeState.CHANGE_STATE_ACCEPTED));
    expect(shown(), ['b']);

    await tester.tap(find.text(copy.changes.deny));
    await until(tester, () => went('b', ChangeState.CHANGE_STATE_DECLINED));
    expect(find.byType(ChangesScreen), findsNothing);
  });
}
