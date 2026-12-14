import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/screens/program_screen.dart';
import 'package:schlift/theme/app_theme.dart';

import '../support/provider_harness.dart';

/// The programme page keeps its history behind one row: the page under it
/// lists the ones set before the one in use.
void main() {
  testWidgets('history opens a page of every programme', (tester) async {
    final h = (await tester.runAsync(() async {
      final h = await ProviderHarness.boot();
      await h.settings.load();
      for (final name in ['Mine', 'Later']) {
        final doc = await h.provider.programDocument();
        doc['name'] = name;
        expect(await h.provider.setProgramDocument(doc), isEmpty);
      }
      return h;
    }))!;
    addTearDown(h.dispose);
    final program = (await tester.runAsync(h.provider.getProgram))!;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.provider),
          ChangeNotifierProvider.value(value: h.settings),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          home: ProgramScreen(loaded: program),
        ),
      ),
    );
    await tester.pump();
    expect(find.text(copy.program.historyHeading), findsNothing);

    await tester.scrollUntilVisible(
      find.text(copy.program.historyRow),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text(copy.program.historyRow));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.text(copy.program.historyHeading), findsOneWidget);
    expect(find.text('Mine'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
