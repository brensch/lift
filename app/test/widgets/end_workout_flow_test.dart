/// Ending on the phone goes the watch's way: the save page records the end
/// (with how it went), then the app shell's onWorkoutEnded opens the
/// summary, which carries any template offer. Left without saving, its
/// note is kept as a draft.
/// Accepting an offer for an existing template changes only its lifts.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/screens/workout/save_workout_page.dart';
import 'package:schlift/widgets/template_offer_section.dart';

import '../support/provider_harness.dart';

void main() {
  late ProviderHarness h;
  final navigator = GlobalKey<NavigatorState>();

  const squat = 'squat';
  const raise = 'lateral_raise';

  Future<void> boot(WidgetTester tester) async {
    await tester.runAsync(() async {
      h = await ProviderHarness.boot();
      await h.seedHistory({squat: (185, 5), raise: (20, 10)});
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.settings),
          ChangeNotifierProvider<WorkoutProvider>.value(value: h.provider),
        ],
        child: MaterialApp(
          navigatorKey: navigator,
          theme: AppTheme.theme,
          home: const Scaffold(body: SizedBox()),
        ),
      ),
    );
  }

  /// Pumps until [done]: the core answers on another thread, and the
  /// dialogs spin while it does, so pumpAndSettle would never settle.
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(done(), isTrue, reason: 'timed out');
  }

  tearDown(() => h.dispose());

  testWidgets(
    'Save opens the summary, and the workout under it moves on once it is in',
    (tester) async {
      await boot(tester);
      await tester.runAsync(() => h.start([raise]));
      final workoutId = h.provider.workout!.id;
      final opened = <(String, bool)>[];
      final summaryIn = Completer<void>();
      h.provider.onWorkoutEnded = (id) {
        opened.add((id, h.provider.isWorkoutEnded));
        return summaryIn.future;
      };
      var told = 0;
      h.provider.addListener(() => told++);

      var ended = false;
      h.provider.addListener(() => ended = h.provider.isWorkoutEnded);
      final at = DateTime.now().millisecondsSinceEpoch;
      unawaited(
        navigator.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => SaveWorkoutPage(endedAtMs: at),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(copy.saveWorkout.rating4));
      await tester.tap(find.text(copy.saveWorkout.save));
      await until(tester, () => opened.isNotEmpty);

      // Pushed over the workout as it was: nothing under it changes while
      // it slides in.
      expect(opened, [(workoutId, false)]);
      // Sliding in: the pages under the summary have not been told yet, so
      // none of them rebuilds in its transition.
      told = 0;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      expect(told, 0);
      expect(ended, isFalse);
      summaryIn.complete();
      await until(tester, () => ended);
      expect(told, greaterThan(0));
      expect(h.provider.isWorkoutEnded, isTrue);
      // Good: the fourth face, 3 of 0 to 4.
      expect(h.provider.workout!.rating, 3);
      expect(h.provider.workout!.endedAtMs.toInt(), at);
    },
  );

  testWidgets('Back from the save page keeps its note as a draft', (
    tester,
  ) async {
    await boot(tester);
    await tester.runAsync(() => h.start([raise]));
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) =>
              SaveWorkoutPage(endedAtMs: DateTime.now().millisecondsSinceEpoch),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Felt strong');
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    await until(tester, () => h.provider.workout!.notes.isNotEmpty);
    final note = h.provider.workout!.notes.single;
    expect((note.text, note.draft, note.setId), ('Felt strong', true, ''));
    expect(h.provider.isWorkoutEnded, isFalse);
  });

  testWidgets('updating a template in rotation keeps it in rotation', (
    tester,
  ) async {
    await boot(tester);
    late WorkoutTemplate template;
    await tester.runAsync(() async {
      await h.provider.saveTemplate(
        WorkoutTemplate(name: 'Legs', exercises: [squat], inRotation: true),
      );
      template = h.provider.templates.singleWhere((t) => t.name == 'Legs');
    });
    expect(template.inRotation, isTrue);

    final offer = TemplateOffer(
      templateId: template.id,
      templateName: template.name,
      exercises: [squat, raise],
    );
    var done = false;
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            body: TemplateOfferSection(
              offer: offer,
              provider: h.provider,
              onDone: () => done = true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(copy.templateUpdate.updateConfirm));
    await until(tester, () => done);

    final saved = h.provider.templates.singleWhere((t) => t.id == template.id);
    expect(saved.exercises, [squat, raise]);
    expect(saved.name, 'Legs');
    expect(saved.inRotation, isTrue);
  });
}
