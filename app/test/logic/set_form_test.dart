import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/set_form.dart';
import 'package:schlift/providers/workout_provider.dart' show KeptChange;

ProposedSet _set(
  String id,
  int count, {
  Measure measure = Measure.MEASURE_UNSPECIFIED,
  SetRole role = SetRole.SET_ROLE_UNSPECIFIED,
  double weight = 200,
  double share = 0,
}) => ProposedSet(
  id: id,
  exercise: 'squat',
  targetReps: count,
  targetWeight: weight,
  fraction: share,
  restSeconds: 120,
  measure: measure,
  role: role,
);

void main() {
  test('a lift is its next main set, whatever its last one counts', () {
    final from = SetForm.lift([
      _set('1', 5),
      _set('2', 5),
      _set('3', 30, measure: Measure.MEASURE_SECONDS),
    ], (s) => s.id == '1');
    expect(from.count, 5);
    expect(from.measure, Measure.MEASURE_UNSPECIFIED);

    // The weight alone asks nothing of the reps.
    final heavier = from.copy()..weight = 210;
    final ask = heavier.editLift('squat', from)!.adjust.all;
    expect(ask.hasReps(), isFalse);
    expect(ask.hasMeasure(), isFalse);

    // A number given to them all says what it counts.
    final more = from.copy()..stepCount(1);
    final all = more.editLift('squat', from)!.adjust.all;
    expect(all.reps, 6);
    expect(all.hasMeasure(), isTrue);
    expect(all.measure, Measure.MEASURE_UNSPECIFIED);
  });

  test('a drop after them says nothing of the lift', () {
    final from = SetForm.lift([
      _set('1', 8),
      _set('2', 8, role: SetRole.SET_ROLE_AMRAP),
      _set('3', 12, role: SetRole.SET_ROLE_DROP),
    ], (_) => false);
    expect(from.count, 8);
    expect(from.amrap, AmrapSets.last);
  });

  test('its weight is the whole of it, not a back-off or a drop', () {
    double at(List<ProposedSet> sets, {Set<String> done = const {}}) =>
        SetForm.lift(sets, (s) => done.contains(s.id), planned: 100).weight;
    final top = _set('1', 5, weight: 100);
    final backOff = _set('2', 8, weight: 80, share: 0.8);
    expect(at([top, backOff]), 100);
    expect(at([top, backOff], done: {'1'}), 100);
    final drop = _set(
      '3',
      12,
      weight: 60,
      share: 0.6,
      role: SetRole.SET_ROLE_DROP,
    );
    expect(at([top, drop]), 100);
    // None at all of it: what the workout has it planned at.
    expect(at([backOff]), 100);
    // One set changed by itself: the next to do speaks.
    expect(at([top, _set('4', 5, weight: 90)], done: {'1'}), 90);
  });

  test('what changed is said', () {
    final from = SetForm.lift([_set('1', 5), _set('2', 5)], (_) => false);
    final form = from.copy()
      ..stepCount(1)
      ..stepRest(1);
    expect(form.changedFrom(from), 'reps and rest');
    form.stepSets(1, least: 0);
    expect(form.changedFrom(from), 'sets, reps and rest');
    expect((from.copy()..repMs = 4000).changedFrom(from), 'a set pace');
    // What was only for today isn't said, and off is said as off.
    expect(form.changedFrom(from, today: {'reps', 'sets'}), 'rest');
    final asMany = from.copy()..amrap = AmrapSets.last;
    expect(from.changedFrom(asMany), 'a fixed number of reps');
  });

  test('numbers stop where the core does', () {
    SetForm of(int count, Measure measure) =>
        SetForm(weight: 0, count: count, rest: 1800, measure: measure);
    final hold = of(598, Measure.MEASURE_SECONDS)
      ..stepCount(1)
      ..stepCount(1);
    expect(hold.count, 600);
    // One planned longer comes down a step at a time.
    final row = of(2000, Measure.MEASURE_METRES)..stepCount(1);
    expect(row.count, 2000);
    expect((row..stepCount(-1)).count, 1995);
    expect((row..stepRest(1)).rest, 1800);
    // What was done is any number.
    final done = of(47, Measure.MEASURE_SECONDS)
      ..stepCount(-1, least: 0, oneByOne: true);
    expect(done.count, 46);
  });

  test('metres turned to reps come back as metres', () {
    final from = SetForm(
      weight: 0,
      count: 40,
      rest: 60,
      measure: Measure.MEASURE_METRES,
    );
    final form = from.copy()..turnMeasure(from);
    expect(form.measure, Measure.MEASURE_UNSPECIFIED);
    form.turnMeasure(from);
    expect((form.measure, form.count), (Measure.MEASURE_METRES, 40));
  });

  test('reps that take longer than their interval are known', () {
    final form = SetForm(weight: 0, count: 10, rest: 0, every: 40, repMs: 4000);
    expect(form.tooLong, isTrue);
    expect((form..count = 9).tooLong, isFalse);
  });

  test('two changes to the same thing are taken back as one', () {
    KeptEdit edit(String path, String before, String after) =>
        KeptEdit(path: path, beforeJson: before, afterJson: after);
    final first = KeptChange(
      words: 'Squat changed.',
      kept: [edit('sets', '3', '4'), edit('rest', '', '90')],
    );
    final second = KeptChange(
      words: 'Squat changed.',
      kept: [edit('sets', '4', '5')],
    );
    expect(second.touches(first), isTrue);
    final both = second.after(first);
    expect(both.words, 'Squat changed.');
    expect(
      [for (final k in both.kept) (k.path, k.beforeJson, k.afterJson)],
      [('sets', '3', '5'), ('rest', '', '90')],
    );
  });

  test('a pace goes by whole seconds, from a half to the next', () {
    final form = SetForm.of(ProposedSet());
    int step(int by) {
      form.stepPace(by);
      return form.repMs;
    }

    expect([step(1), step(1), step(-1), step(-1)], [4000, 5000, 4000, 3000]);
    form.repMs = 3500;
    expect(step(1), 4000);
    form.repMs = 3500;
    expect([step(-1), step(-1), step(-1), step(-1)], [3000, 2000, 1000, 0]);
  });
}
