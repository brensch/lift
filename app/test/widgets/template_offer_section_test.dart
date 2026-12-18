/// The box at the bottom of a blank workout's summary: named and saved, it
/// is a template of the lifts done.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/template_offer_section.dart';

import '../support/provider_harness.dart';

void main() {
  testWidgets('saves what was done under the name typed', (tester) async {
    final h = (await tester.runAsync(ProviderHarness.boot))!;
    addTearDown(h.dispose);
    var done = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: Scaffold(
          body: TemplateOfferSection(
            offer: TemplateOffer(exercises: ['squat', 'lateral_raise']),
            provider: h.provider,
            onDone: () => done = true,
          ),
        ),
      ),
    );

    final save = find.widgetWithText(
      FilledButton,
      copy.templateUpdate.newConfirm,
    );
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    await tester.enterText(find.byType(TextField), ' Tuesday ');
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(save);
      for (var i = 0; i < 100 && !done; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });

    expect(done, isTrue);
    final saved = h.provider.home!.templates.firstWhere(
      (t) => t.name == 'Tuesday',
    );
    expect(saved.exercises, ['squat', 'lateral_raise']);
  });
}
