/// The screens of an account that counts by small muscles, on the real core:
/// each opens whole, fits a small phone and large text, and does what it
/// says.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/logic/muscles.dart';
import 'package:schlift/screens/credits_screen.dart';
import 'package:schlift/screens/muscles/exercise_editor.dart';
import 'package:schlift/screens/muscles/group_editor.dart';
import 'package:schlift/screens/muscles/muscles_page.dart';
import 'package:schlift/widgets/exercise_finder.dart';
import 'package:schlift/widgets/exercise_info.dart';
import 'package:schlift/widgets/muscle_ticks.dart';

import '../support/small_muscles.dart';

const _lifts = {
  'bench_press': (185.0, 8),
  'incline_bench_press': (135.0, 8),
  'cable_fly': (40.0, 12),
  'squat': (225.0, 5),
  'barbell_row': (155.0, 8),
};

void main() {
  for (final (name, size, text) in [
    ('phone', const Size(390, 844), 1.0),
    ('small', const Size(320, 568), 1.0),
    ('large_text', const Size(390, 844), 2.0),
    ('small_large_text', const Size(320, 568), 2.0),
  ]) {
    testWidgets('every page fits: $name', (tester) async {
      final h = await bootSmall(tester, lifts: _lifts);
      Future<void> page(String page, Widget home) async {
        await tester.pumpWidget(const SizedBox());
        await pumpSmall(tester, h, home, size: size, text: text);
        await shot(tester, '${page}_$name');
        expect(tester.takeException(), isNull, reason: page);
      }

      await page('picker', FindExercisesPage(already: const {}, onAdd: (_) {}));
      await page('info', const ExerciseInfoPage(exercise: 'bench_press'));
      await page('editor_new', const ExerciseEditor(name: 'Zercher Carry'));
      final bench = await tester.runAsync(
        () => h.service.getExercise('bench_press'),
      );
      await page('editor_app', ExerciseEditor(loaded: bench));
      await page(
        'ticks',
        Scaffold(
          body: MuscleTicks(
            amounts: Amounts({
              'pectoralis_major_sternocostal': 1,
              'triceps_long': 0.3,
              'triceps_lateral': 0.5,
            }),
            onChanged: () {},
            hint: copy.exerciseEditor.worksHint,
            groups: [
              for (final g in Muscles.groups)
                (id: g.id, name: g.name, muscles: g.muscles, main: g.main),
            ],
          ),
        ),
      );
      await page('groups', const MusclesPage(arranging: true));
      await page('group_new', const MuscleGroupEditor());
      await page('group_edit', MuscleGroupEditor(group: Muscles.groups.first));
      await page('muscles', const MusclesPage());
      await tapGroup(tester, 'chest');
      await shot(tester, 'group_$name');
      expect(tester.takeException(), isNull, reason: 'group');
      await page('credits', const CreditsScreen());
    });
  }
}
