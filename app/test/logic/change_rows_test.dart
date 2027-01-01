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

  test('several things are counted, named and said to be made', () {
    final c = copy.changes;
    ChangeStep sled({bool was = false}) => ChangeStep(
      kind: 'exercise',
      lines: ['Sled Drag: ...'],
      exerciseEffect: ExerciseEffect(
        before: was ? ExerciseInfo(key: 'sled', name: 'Sled') : null,
        after: ExerciseInfo(key: 'sled', name: 'Sled Drag'),
      ),
    );
    ChangeStep groups(List<String> made) => ChangeStep(
      kind: 'muscle_groups',
      groupsBefore: [MuscleGroup(id: 'chest', name: 'Chest')],
      groupsAfter: [
        MuscleGroup(id: 'chest', name: 'Chest'),
        for (final name in made) MuscleGroup(id: name, name: name),
      ],
    );

    final one = Change(steps: [sled()]);
    expect(changeHeading(one), c.headingExercise);
    expect(acceptNote(one), '');

    final both = Change(
      steps: [
        sled(),
        groups(['Push']),
      ],
    );
    expect(titleOfChange(both), 'Sled Drag');
    expect(changeHeading(both), c.headingMany.replaceAll('{n}', '2'));
    expect(answeredText(both, false), c.denied);
    expect(acceptNote(both), c.addsBoth);

    // Two groups made are one step, and two things.
    final mixed = Change(
      steps: [
        sled(was: true),
        groups(['Push', 'Pull']),
      ],
    );
    expect(changeHeading(mixed), c.headingMany.replaceAll('{n}', '3'));
    expect(acceptNote(mixed), c.makesAll.replaceAll('{n}', '3'));
    // It can't be accepted: nothing over buttons that aren't there.
    expect(acceptNote(mixed.deepCopy()..problem = 'gone'), '');
  });
}
