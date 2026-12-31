import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/change_rows.dart';

/// Home's one line for a change: one made is named, and no more.
void main() {
  Change of(ChangeStep step) => Change(steps: [step]);
  String made(String name) => copy.changes.made.replaceAll('{name}', name);

  test('a new exercise is named, one changed is said in its line', () {
    final after = ExerciseInfo(key: 'sled', name: 'Sled Drag');
    final step = ChangeStep(
      kind: 'exercise',
      lines: ['Sled Drag: New. Main: outer quad'],
      exerciseEffect: ExerciseEffect(after: after),
    );
    expect(titleOfChange(of(step)), made('Sled Drag'));
    step.exerciseEffect.before = ExerciseInfo(key: 'sled', name: 'Sled');
    expect(titleOfChange(of(step)), step.lines.first);
  });

  test('a new group is named, one changed is said in its line', () {
    final push = MuscleGroup(id: 'push', name: 'Push');
    final step = ChangeStep(
      kind: 'muscle_groups',
      lines: ['Push: New, upper chest'],
      groupsAfter: [push],
    );
    expect(titleOfChange(of(step)), made('Push'));
    step.groupsBefore.add(MuscleGroup(id: 'push', name: 'Pressing'));
    expect(titleOfChange(of(step)), step.lines.first);
  });
}
