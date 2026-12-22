import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/logic/history_filter.dart';

/// Which workouts a History filter lets through: every person, any
/// workout name, every lift.
void main() {
  bool shows(
    HistoryFilter filter, {
    String name = 'Push',
    Set<String> people = const {},
    Set<String> lifts = const {},
  }) => filter.matches(name: name, people: people, lifts: lifts);

  test('no filter shows everything', () {
    expect(HistoryFilter.none.isEmpty, isTrue);
    expect(shows(HistoryFilter.none), isTrue);
    expect(shows(HistoryFilter.none, name: '', people: {'a'}), isTrue);
  });

  test('people: a workout with every one of them', () {
    final filter = HistoryFilter(people: ['a', 'b']);
    expect(shows(filter, people: {'a', 'b', 'c'}), isTrue);
    expect(shows(filter, people: {'a'}), isFalse);
    expect(shows(filter), isFalse);
  });

  test('workouts: a workout named any one of them', () {
    final filter = HistoryFilter(workouts: ['Push', 'Legs']);
    expect(shows(filter, name: 'Push'), isTrue);
    expect(shows(filter, name: 'Legs'), isTrue);
    expect(shows(filter, name: 'Pull'), isFalse);
    expect(shows(filter, name: ''), isFalse);
  });

  test('lifts: a workout with every one of them', () {
    final filter = HistoryFilter(lifts: ['squat', 'bench_press']);
    expect(shows(filter, lifts: {'squat', 'bench_press', 'row'}), isTrue);
    expect(shows(filter, lifts: {'squat'}), isFalse);
  });

  test('the groups combine: a workout must pass each', () {
    final filter = HistoryFilter(
      people: ['a'],
      workouts: ['Push', 'Legs'],
      lifts: ['squat'],
    );
    expect(
      shows(filter, name: 'Legs', people: {'a'}, lifts: {'squat'}),
      isTrue,
    );
    expect(
      shows(filter, name: 'Pull', people: {'a'}, lifts: {'squat'}),
      isFalse,
    );
    expect(shows(filter, name: 'Legs', lifts: {'squat'}), isFalse);
    expect(shows(filter, name: 'Legs', people: {'a'}), isFalse);
  });

  test('toggling puts a value on, then takes it off again', () {
    final on = HistoryFilter.none.toggled(HistoryFilterKind.lift, 'squat');
    expect(on.lifts, {'squat'});
    expect(on.has(HistoryFilterKind.lift, 'squat'), isTrue);
    expect(on.people, isEmpty);
    expect(on.toggled(HistoryFilterKind.lift, 'squat'), HistoryFilter.none);
  });

  test('it cannot be changed in place', () {
    final people = ['a'];
    final filter = HistoryFilter(people: people);
    people.add('b');
    expect(filter.people, {'a'});
    expect(() => filter.people.add('c'), throwsUnsupportedError);
  });

  test('equal filters are equal, whatever the order', () {
    expect(
      HistoryFilter(people: ['a', 'b'], lifts: ['squat']),
      HistoryFilter(people: ['b', 'a'], lifts: ['squat']),
    );
    expect(
      HistoryFilter(people: ['a', 'b']).hashCode,
      HistoryFilter(people: ['b', 'a']).hashCode,
    );
    expect(HistoryFilter(people: ['a']), isNot(HistoryFilter(lifts: ['a'])));
    expect(HistoryFilter.trainedWith('a'), HistoryFilter(people: ['a']));
  });

  test('it goes through a route query and comes back the same', () {
    final filter = HistoryFilter(
      people: ['a', 'b'],
      workouts: ['Push day'],
      lifts: ['squat'],
    );
    final uri = Uri(path: '/history', queryParameters: filter.query);
    expect(
      HistoryFilter.fromQuery(Uri.parse('$uri').queryParametersAll),
      filter,
    );
    expect(HistoryFilter.none.query, isEmpty);
    expect(HistoryFilter.fromQuery(const {}), HistoryFilter.none);
  });
}
