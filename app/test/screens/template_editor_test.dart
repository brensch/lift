import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/workout/v1/settings.pb.dart' show WeightUnit;
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/exercises.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/screens/home/template_editor.dart';
import 'package:schlift/theme/app_icons.dart';
import 'package:schlift/theme/app_theme.dart';

import '../support/provider_harness.dart';

/// The editor on [template] behind an OPEN button.
Widget _opener(ProviderHarness h, WorkoutTemplate template) => MultiProvider(
  providers: [
    ChangeNotifierProvider<WorkoutProvider>.value(value: h.provider),
    ChangeNotifierProvider.value(value: h.settings),
  ],
  child: MaterialApp(
    theme: AppTheme.theme,
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: FilledButton(
            onPressed: () => showTemplateEditor(
              context,
              template: template,
              provider: h.provider,
            ),
            child: const Text('OPEN'),
          ),
        ),
      ),
    ),
  ),
);

/// Let the core answer, then draw.
Future<void> _settle(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 40 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
}

/// Open the editor: its supersets are read first.
Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('OPEN'));
  await _settle(tester, () => find.byIcon(AppIcons.drag).evaluate().isNotEmpty);
  await tester.pumpAndSettle();
}

/// Dragging an exercise in the editor moves it, and SAVE keeps the order.
void main() {
  testWidgets('the lifts are listed, and nothing is recorded until Save', (
    tester,
  ) async {
    final h = (await tester.runAsync(() async {
      final h = await ProviderHarness.boot();
      await h.service.completeOnboarding(
        unit: WeightUnit.WEIGHT_UNIT_LB,
        libraryIds: ['stronglifts_a'],
      );
      await h.seedHistory({
        'squat': (185, 5),
        'bench_press': (135, 5),
        'barbell_row': (115, 5),
      });
      await h.provider.loadActiveWorkout('test');
      return h;
    }))!;
    addTearDown(h.dispose);
    final template = h.provider.templates.single;
    await tester.pumpWidget(_opener(h, template));
    await _open(tester);

    // Each lift by name, in the workout's order; no plans.
    final tops = [
      for (final lift in template.exercises)
        tester.getTopLeft(find.text(exerciseName(lift))).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.textContaining('@'), findsNothing);

    // Backing out records nothing; Save, unchanged, keeps it as it was.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(h.provider.templates.single, template);
    await _open(tester);
    await tester.tap(find.text('Save'));
    await _settle(tester, () => find.text('Save').evaluate().isEmpty);
    expect(h.provider.templates.single.id, template.id);
  });

  testWidgets('the override sheet needs a weight, and reads a comma', (
    tester,
  ) async {
    final h = (await tester.runAsync(() async {
      final h = await ProviderHarness.boot();
      await h.seedHistory({'squat': (185, 5)});
      await h.provider.loadActiveWorkout('test');
      return h;
    }))!;
    addTearDown(h.dispose);
    final plan = h.provider.planFor('squat')!;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.provider),
          ChangeNotifierProvider.value(value: h.settings),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => showOverrideSheet(
                    context,
                    plan: plan,
                    unit: WeightUnit.WEIGHT_UNIT_LB,
                    provider: h.provider,
                  ),
                  child: const Text('OPEN'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('OPEN'));
    await tester.pumpAndSettle();

    FilledButton save() => tester.widget<FilledButton>(
      find.ancestor(of: find.text('Save'), matching: find.byType(FilledButton)),
    );
    final weight = find.byType(TextField);

    // Blank: nothing to plan from, so no save (it would record 0 lb).
    await tester.enterText(weight, '');
    await tester.pump();
    expect(save().onPressed, isNull);
    await tester.enterText(weight, '0');
    await tester.pump();
    expect(save().onPressed, isNull);

    // A decimal-comma keypad's "95,0" is 95 (a weight the plates make
    // exactly), not nothing.
    await tester.enterText(weight, '95,0');
    await tester.pump();
    expect(save().onPressed, isNotNull);
    await tester.tap(find.text('Save'));
    await _settle(tester, () => h.provider.planFor('squat')!.overridden);
    final after = h.provider.planFor('squat')!;
    expect(after.overridden, isTrue);
    expect(after.decision.weight, closeTo(95, 0.01));
  });

  testWidgets('a drag down one place sticks', (tester) async {
    final h = (await tester.runAsync(() => ProviderHarness.boot()))!;
    addTearDown(h.dispose);
    final template = WorkoutTemplate(
      name: 'Mine',
      exercises: ['squat', 'bench_press', 'barbell_row'],
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.provider),
          ChangeNotifierProvider.value(value: h.settings),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => showTemplateEditor(
                    context,
                    template: template,
                    provider: h.provider,
                  ),
                  child: const Text('OPEN'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await _open(tester);

    // Squat's grip, dragged down past bench.
    final grip = find.byIcon(AppIcons.drag).first;
    final rowHeight =
        tester.getCenter(find.byIcon(AppIcons.drag).at(1)).dy -
        tester.getCenter(grip).dy;
    final gesture = await tester.startGesture(tester.getCenter(grip));
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 6; i++) {
      await gesture.moveBy(Offset(0, rowHeight * 1.2 / 6));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Bench Press')).dy,
      lessThan(tester.getTopLeft(find.text('Squat')).dy),
      reason: 'bench is above squat on screen',
    );

    await tester.tap(find.text('Save'));
    for (var i = 0; i < 20 && h.provider.templates.isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    expect(h.provider.templates.single.exercises, [
      'bench_press',
      'squat',
      'barbell_row',
    ]);
  });
}
