import 'dart:async';

import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/screens/tickets_screen.dart';
import 'package:schlift/theme/app_theme.dart';

void main() {
  final c = copy.reportBug;
  final sent = Int64(DateTime(2026, 12, 19).millisecondsSinceEpoch);

  Ticket ticket({int closed = 0, List<String> replies = const []}) => Ticket(
    id: Int64(12),
    title: 'Add a timer',
    body: 'For planks',
    createdAtMs: sent,
    closedAtMs: Int64(closed),
    replies: [for (final r in replies) TicketReply(body: r, atMs: sent)],
  );

  Future<void> show(WidgetTester tester, Widget page) =>
      tester.pumpWidget(MaterialApp(theme: AppTheme.theme, home: page));

  testWidgets('New comes first, then each ticket with where it is at', (
    tester,
  ) async {
    await show(tester, TicketsScreen(loaded: [ticket(closed: 5)]));
    final fresh = tester.getTopLeft(find.text(c.newTicket)).dy;
    expect(fresh, lessThan(tester.getTopLeft(find.text('Add a timer')).dy));
    expect(ticketAbout(ticket()), contains('#12'));
    expect(ticketAbout(ticket()), contains(c.open));
    expect(ticketAbout(ticket(replies: ['On it'])), contains(c.answered));
    expect(
      ticketAbout(ticket(closed: 5, replies: ['Done'])),
      contains(c.closed),
    );
  });

  testWidgets('back in view, it reads again', (tester) async {
    var reads = 0;
    await show(
      tester,
      TicketsScreen(
        loaded: [ticket()],
        read: (_) async {
          reads++;
          return [ticket(closed: 5)];
        },
      ),
    );
    expect(reads, 0);
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      nav.push(MaterialPageRoute<void>(builder: (_) => const SizedBox())),
    );
    await tester.pumpAndSettle();
    expect(reads, 0);
    nav.pop();
    await tester.pumpAndSettle();
    expect(reads, 1);
    expect(find.textContaining(c.closed), findsOneWidget);
  });

  testWidgets('none sent says so', (tester) async {
    await show(tester, const TicketsScreen(loaded: []));
    expect(find.text(c.newTicket), findsOneWidget);
    expect(find.text(c.none), findsOneWidget);
  });

  testWidgets('a ticket shows what was said both ways', (tester) async {
    final photo = img.encodePng(img.Image(width: 30, height: 60));
    await show(
      tester,
      TicketScreen(
        loaded: (
          ticket: ticket(replies: ['On it'])..hasPhoto = true,
          photo: photo,
        ),
      ),
    );
    expect(find.text('For planks'), findsOneWidget);
    expect(find.text('On it'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text(c.noReply), findsNothing);
    await show(
      tester,
      TicketScreen(loaded: (ticket: ticket(), photo: null), key: UniqueKey()),
    );
    expect(find.text(c.noReply), findsOneWidget);
  });

  testWidgets('the thanks says its number', (tester) async {
    await show(tester, const TicketThanksScreen(ticket: 12));
    expect(find.text(c.thanks), findsOneWidget);
    expect(find.text(c.ticket.replaceAll('{id}', '12')), findsOneWidget);
  });
}
