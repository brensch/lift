import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/logic/program_doc.dart';
import 'package:schlift/screens/program/settings_screen.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/theme/app_icons.dart';
import 'package:schlift/widgets/common/number_line.dart';

import '../support/provider_harness.dart';

/// A number set on a level that sets nothing yet: its line shows the level
/// under's, and a change gives the level its own, with the way back.
void main() {
  testWidgets('a number set on a level that sets nothing becomes its own', (
    tester,
  ) async {
    final h = (await tester.runAsync(() async {
      final h = await ProviderHarness.boot();
      await h.settings.load();
      return h;
    }))!;
    addTearDown(h.dispose);
    final loaded = (await tester.runAsync(h.provider.programDocument))!;
    final doc = ProgramDoc(loaded);
    final level = [
      for (final e in doc.exercises) SettingsLevel.lift(e['key'] as String),
    ].firstWhere((l) => doc.settingsAt(l) == null);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.provider),
          ChangeNotifierProvider.value(value: h.settings),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          home: SettingsScreen(level: level, loaded: loaded),
        ),
      ),
    );
    await tester.pump();

    final sets = find.byWidgetPredicate(
      (w) => w is NumberLine && w.label == copy.rules.sets,
    );
    expect(sets, findsOneWidget);
    expect(
      find.descendant(of: sets, matching: find.byIcon(AppIcons.refresh)),
      findsNothing,
    );
    await tester.enterText(
      find.descendant(of: sets, matching: find.byType(TextField)),
      '7',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.widget<NumberLine>(sets).value, 7);
    expect(
      find.descendant(of: sets, matching: find.byIcon(AppIcons.refresh)),
      findsOneWidget,
    );
  });
}
