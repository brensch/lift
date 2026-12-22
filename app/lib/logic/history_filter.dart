/// Which of the finished workouts History shows: the people trained with,
/// the workouts they were and the lifts done, in any mix.
library;

import 'package:flutter/foundation.dart';

/// The three things History filters on.
enum HistoryFilterKind {
  /// A person trained with, by user id.
  person,

  /// The workout a workout was started from, by template id.
  workout,

  /// A lift done, by exercise key.
  lift,
}

/// A filter on History. Immutable: every change makes a new one.
///
/// A workout shows when it was trained with every one of [people], was
/// started from any one of [workouts], and has every one of [lifts]. An empty
/// group doesn't narrow, so [none] shows everything.
@immutable
class HistoryFilter {
  /// User ids: a workout must include all of them.
  final Set<String> people;

  /// Template ids: a workout must be started from one of them.
  final Set<String> workouts;

  /// Exercise keys: a workout must include all of them.
  final Set<String> lifts;

  HistoryFilter({
    Iterable<String> people = const [],
    Iterable<String> workouts = const [],
    Iterable<String> lifts = const [],
  }) : people = Set.unmodifiable(people),
       workouts = Set.unmodifiable(workouts),
       lifts = Set.unmodifiable(lifts);

  const HistoryFilter._none()
    : people = const {},
      workouts = const {},
      lifts = const {};

  /// No filter: every workout.
  static const none = HistoryFilter._none();

  /// The workouts trained with the person whose user id is [userId].
  factory HistoryFilter.trainedWith(String userId) =>
      HistoryFilter(people: [userId]);

  /// The filter a route's query holds, as [query] wrote it.
  factory HistoryFilter.fromQuery(Map<String, List<String>> query) =>
      HistoryFilter(
        people: query[_queryKeys[HistoryFilterKind.person]] ?? const [],
        workouts: query[_queryKeys[HistoryFilterKind.workout]] ?? const [],
        lifts: query[_queryKeys[HistoryFilterKind.lift]] ?? const [],
      );

  static const _queryKeys = {
    HistoryFilterKind.person: 'with',
    HistoryFilterKind.workout: 'workout',
    HistoryFilterKind.lift: 'lift',
  };

  /// The filter as a route's query parameters, each kind's values under
  /// its own key; empty for [none].
  Map<String, List<String>> get query => {
    for (final kind in HistoryFilterKind.values)
      if (of(kind).isNotEmpty) _queryKeys[kind]!: of(kind).toList(),
  };

  bool get isEmpty => people.isEmpty && workouts.isEmpty && lifts.isEmpty;

  /// The values of [kind] the filter is on.
  Set<String> of(HistoryFilterKind kind) => switch (kind) {
    HistoryFilterKind.person => people,
    HistoryFilterKind.workout => workouts,
    HistoryFilterKind.lift => lifts,
  };

  bool has(HistoryFilterKind kind, String value) => of(kind).contains(value);

  /// This filter with [value] of [kind] on if it was off, off if it was on.
  HistoryFilter toggled(HistoryFilterKind kind, String value) {
    final values = {...of(kind)};
    if (!values.remove(value)) values.add(value);
    return HistoryFilter(
      people: kind == HistoryFilterKind.person ? values : people,
      workouts: kind == HistoryFilterKind.workout ? values : workouts,
      lifts: kind == HistoryFilterKind.lift ? values : lifts,
    );
  }

  /// Whether a workout started from [template], trained with the user ids
  /// in [people], doing the exercise keys in [lifts], shows.
  bool matches({
    required String template,
    required Set<String> people,
    required Set<String> lifts,
  }) =>
      (workouts.isEmpty || workouts.contains(template)) &&
      people.containsAll(this.people) &&
      lifts.containsAll(this.lifts);

  @override
  bool operator ==(Object other) =>
      other is HistoryFilter &&
      setEquals(people, other.people) &&
      setEquals(workouts, other.workouts) &&
      setEquals(lifts, other.lifts);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(people),
    Object.hashAllUnordered(workouts),
    Object.hashAllUnordered(lifts),
  );

  @override
  String toString() =>
      'HistoryFilter(people: $people, workouts: $workouts, lifts: $lifts)';
}
