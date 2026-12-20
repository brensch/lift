import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/motivation.dart';
import 'package:schlift/screens/quotes_screen.dart';
import 'package:schlift/services/quote_book.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/dialogs/motivation_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> show(WidgetTester tester, Widget page) =>
      tester.pumpWidget(MaterialApp(theme: AppTheme.theme, home: page));

  testWidgets('each quote says what became of it', (tester) async {
    final c = copy.quotes;
    final at = Int64(DateTime(2026, 12, 19).millisecondsSinceEpoch);
    await show(
      tester,
      QuotesScreen(
        loaded: [
          for (final (i, status) in [
            QuoteStatus.QUOTE_STATUS_WAITING,
            QuoteStatus.QUOTE_STATUS_ACCEPTED,
            QuoteStatus.QUOTE_STATUS_DECLINED,
          ].indexed)
            Quote(id: Int64(i), text: 'q$i', status: status, createdAtMs: at),
        ],
      ),
    );
    expect(find.text(c.newQuote), findsOneWidget);
    expect(find.textContaining(c.waiting), findsOneWidget);
    expect(find.textContaining(c.accepted), findsOneWidget);
    expect(find.textContaining(c.declined), findsOneWidget);
  });

  testWidgets('the pop-up says whose it is and suggests another', (
    tester,
  ) async {
    var asked = false;
    await show(
      tester,
      MotivationDialog(
        quote: (text: 'lift it', by: 'ann'),
        onSuggest: () => asked = true,
      ),
    );
    expect(find.text('lift it'), findsOneWidget);
    expect(find.text('- ann'), findsOneWidget);
    await tester.tap(find.text(copy.motivation.suggest));
    expect(asked, isTrue);
  });

  test("a workout's quote keeps its name; an old one is the app's own", () {
    expect(
      motivationFor(Workout(id: 'w', motivation: 'lift', motivationBy: 'ann')),
      (text: 'lift', by: 'ann'),
    );
    final ours = copy.motivation.quotesBy;
    expect(motivationFor(Workout(id: 'w', motivation: 'lift')).by, ours);
    expect(motivationFor(Workout(id: 'w')).by, ours);
  });

  test("everyone's are kept on the phone, and read again when old", () async {
    SharedPreferences.setMockInitialValues({});
    expect(copy.motivation.quotes, contains(randomMotivation().text));
    var reads = 0;
    Future<ListQuotesResponse> read() async {
      reads++;
      return ListQuotesResponse(
        quotes: [Quote(text: 'mine', username: 'ann')],
      );
    }

    await QuoteBook.instance.refresh(read);
    await QuoteBook.instance.refresh(read);
    expect(reads, 1);
    expect(randomMotivation(), (text: 'mine', by: 'ann'));
  });
}
