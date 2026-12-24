import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/settings.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/set_labels.dart';

/// The words the phone and the watch both show for a set.
void main() {
  const lb = WeightUnit.WEIGHT_UNIT_LB;
  final w = copy.workout;

  ProposedSet set(
    String id,
    int order, {
    SetRole role = SetRole.SET_ROLE_UNSPECIFIED,
    bool warmup = false,
    int reps = 5,
    double weight = 100,
    Measure measure = Measure.MEASURE_UNSPECIFIED,
    bool perSide = false,
    int repMs = 0,
  }) => ProposedSet(
    id: id,
    exercise: 'bench_press',
    workoutOrder: order,
    role: role,
    warmup: warmup,
    targetReps: reps,
    targetWeight: weight,
    measure: measure,
    perSide: perSide,
    repMs: repMs,
  );

  test('a finished lift says what was done, not what was asked', () {
    String did(List<(double, int)> sets, {SetRole? role}) => doneText([
      for (final (i, (weight, reps)) in sets.indexed)
        (
          set('$i', i, role: role ?? SetRole.SET_ROLE_UNSPECIFIED),
          CompletedSet(actualWeight: weight, actualReps: reps),
        ),
    ], lb);
    expect(did([(180, 5), (180, 5), (180, 5)]), '3 × 180 lb × 5');
    expect(did([(95, 5), (130, 5), (125, 5)]), '3 × 95–130 lb × 5');
    expect(did([(140, 5), (180, 5), (180, 3)]), '140–180 lb × 5, 5, 3');
    expect(did([(0, 10), (0, 8)]), '10, 8');
    expect(
      did([(50, 14), (40, 6)], role: SetRole.SET_ROLE_AMRAP),
      '40–50 lb × 14, 6',
    );
    expect(did([]), '');
  });

  test('a circle shows reps, a plus while it is open, seconds or metres', () {
    expect(repsLabel(set('a', 0), 8), '8');
    expect(repsLabel(set('a', 0, role: SetRole.SET_ROLE_AMRAP), 8), '8+');
    expect(
      repsLabel(set('a', 0, role: SetRole.SET_ROLE_AMRAP), 11, done: true),
      '11',
    );
    expect(repsLabel(set('a', 0, measure: Measure.MEASURE_SECONDS), 30), '30s');
    expect(repsLabel(set('a', 0, measure: Measure.MEASURE_METRES), 20), '20m');
    expect(needsLabel(set('a', 0)), isFalse);
    expect(needsLabel(set('a', 0, role: SetRole.SET_ROLE_AMRAP)), isTrue);
  });

  test('each kind of set names itself; the banner shortens only plain ones', () {
    final plan = [
      set('w', 0, warmup: true),
      set('t', 1, role: SetRole.SET_ROLE_TOP),
      set('b1', 2, role: SetRole.SET_ROLE_BACKOFF, perSide: true),
      set('b2', 3, role: SetRole.SET_ROLE_BACKOFF),
      set('d1', 4, role: SetRole.SET_ROLE_DROP),
      set('m1', 5, role: SetRole.SET_ROLE_MINI, repMs: 3500),
      set('p', 6, role: SetRole.SET_ROLE_AMRAP),
    ];
    String line(String id) =>
        setLineFor(plan.firstWhere((s) => s.id == id), plan);
    ({String place, String asks}) short(String id) =>
        shortSetLine(plan.firstWhere((s) => s.id == id), plan);
    expect(line('t'), w.topLine);
    expect(
      line('b1'),
      '${w.backoffLine.replaceAll('{n}', '1').replaceAll('{m}', '2')} · ${w.eachSide}',
    );
    expect(
      line('d1'),
      w.dropLine.replaceAll('{n}', '1').replaceAll('{m}', '1'),
    );
    expect(
      line('m1'),
      '${w.miniLine.replaceAll('{n}', '1').replaceAll('{m}', '1')} · '
      '${w.paceLine.replaceAll('{seconds}', '3.5')}',
    );
    expect(line('p'), w.amrapLine);
    // Under the lift's name: "Warm 1 of 1"; a drop keeps its name; what else
    // is asked is apart.
    expect(short('p'), (place: '1 of 1 · ${w.maxReps}', asks: ''));
    expect(short('w').place, w.warmShort.replaceAll('{count}', '1 of 1'));
    expect(short('d1'), (place: line('d1'), asks: ''));
    expect(short('m1').asks, w.paceLine.replaceAll('{seconds}', '3.5'));
  });

  test('a set of as many as you can is counted with the plain ones', () {
    final plan = [
      set('a', 0),
      set('b', 1),
      set('c', 2, role: SetRole.SET_ROLE_AMRAP),
    ];
    expect(shortSetLine(plan[1], plan).place, '2 of 3');
    expect(shortSetLine(plan[2], plan).place, '3 of 3 · ${w.maxReps}');
    expect(
      setLineFor(plan[2], plan),
      w.amrapLineMany.replaceAll('{n}', '3').replaceAll('{m}', '3'),
    );
  });

  test('a set with no weight says only its number', () {
    expect(setTextFor(set('a', 0), lb), '100 lb × 5');
    expect(
      setTextFor(
        set('a', 0, weight: 0, reps: 30, measure: Measure.MEASURE_SECONDS),
        lb,
      ),
      '30s',
    );
  });
}
