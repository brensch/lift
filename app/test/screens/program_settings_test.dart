import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/logic/program_doc.dart';
import 'package:schlift/screens/program/settings_screen.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/screens/program/rule_fields.dart';

import '../support/provider_harness.dart';

/// A setting opened on a level that sets nothing yet: the sheet gives the
/// level its own copy, and its controls read that copy, not what the page
/// read before it existed.
void main() {
  testWidgets('a setting opens on a level that sets nothing', (tester) async {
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

    for (final name in [copy.rules.lineSets, copy.rules.lineRest]) {
      await tester.tap(find.text(name).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(NumberRow), findsWidgets);
      Navigator.pop(tester.element(find.byType(NumberRow).first));
      await tester.pumpAndSettle();
    }
  });
}
