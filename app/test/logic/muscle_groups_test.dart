import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/program_doc.dart';
import 'package:schlift/widgets/body/body_figure.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the groups are read and added to under either name', () {
    for (final name in ['muscles', 'muscle_groups']) {
      final doc = ProgramDoc({
        name: <dynamic>[
          <String, dynamic>{'key': 'chest', 'name': 'Chest'},
        ],
      });
      doc.addMuscle('Grip', 'Grip', 'arms');
      expect([for (final m in doc.muscles) m['key']], ['chest', 'grip']);
      expect(doc.doc.keys, [name]);
    }
  });

  test('a group drawn on another outline fills it, the fullest of them', () {
    MuscleVolume sets(String key, double done) => MuscleVolume(
      key: key,
      completedSets7d: done,
      targetLow: 10,
      targetHigh: 20,
    );
    final front = sets('front_delts', 4), side = sets('side_delts', 12);
    final levels = BodyFigure.levels([front, side, sets('chest', 0)]);
    expect(levels, {'shoulders': BodyFigure.level(side), 'chest': 0.0});
  });
}
