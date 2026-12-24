/// A year of someone's training, as 2026 Huged tells it: what the core
/// summed up, who they trained with, and the days and hours of it on this
/// phone's clock.
library;

import '../gen/workout/v1/workout.pb.dart' show User;
import '../gen/workout/v1/group.pb.dart';
import '../gen/workout/v1/settings.pbenum.dart' show WeightUnit;
import '../logic/utils.dart' show calendarDaysBetween;

/// A gym bro, and the workouts of the year done with them.
typedef YearBro = ({String name, int workouts});

class HugedYear {
  final int year;

  /// Whose it is.
  final String name;
  final WeightUnit unit;
  final GetYearResponse sums;

  /// Those trained with, most first.
  final List<YearBro> bros;

  /// The achievements earned in it, latest first.
  final List<String> achievements;

  /// The day they made their account, when that was in this year: after
  /// their first workouts, for one who brought their history with them.
  final DateTime? joined;

  /// When each workout started, oldest first.
  final List<DateTime> starts;

  HugedYear({
    required this.year,
    required this.name,
    required this.unit,
    required this.sums,
    this.bros = const [],
    List<String>? achievements,
    int joinedAtMs = 0,
  }) : joined = _dayIn(year, joinedAtMs),
       achievements =
           achievements ?? [for (final a in sums.achievements) a.key],
       starts = [
         for (final ms in sums.startedAtMs)
           DateTime.fromMillisecondsSinceEpoch(ms.toInt()),
       ];

  /// The day [ms] was, if in [year]; null for 0, not known.
  static DateTime? _dayIn(int year, int ms) {
    final at = DateTime.fromMillisecondsSinceEpoch(ms);
    return ms > 0 && at.year == year
        ? DateTime(at.year, at.month, at.day)
        : null;
  }

  /// Who [rosters] say was there, by how many of the sessions.
  static List<YearBro> brosOf(Iterable<SessionRoster> rosters) {
    final names = <String, String>{};
    final times = <String, int>{};
    for (final roster in rosters) {
      for (final User(:id, :name) in roster.partners) {
        if (name.isEmpty) continue;
        names[id] = name;
        times[id] = (times[id] ?? 0) + 1;
      }
    }
    final ids = times.keys.toList()
      ..sort((a, b) {
        final more = times[b]!.compareTo(times[a]!);
        return more != 0 ? more : names[a]!.compareTo(names[b]!);
      });
    return [for (final id in ids) (name: names[id]!, workouts: times[id]!)];
  }

  int get workouts => starts.length;

  /// The days trained, by the day.
  late final Set<DateTime> days = {
    for (final at in starts) DateTime(at.year, at.month, at.day),
  };

  /// How many days the year has.
  int get length => calendarDaysBetween(DateTime(year), DateTime(year + 1));

  /// The longest they were away, between the last workout before it and the
  /// first after; null when never a month.
  late final ({DateTime from, DateTime to, int days})? away = _away();

  ({DateTime from, DateTime to, int days})? _away() {
    ({DateTime from, DateTime to, int days})? longest;
    for (var i = 1; i < starts.length; i++) {
      final (from, to) = (starts[i - 1], starts[i]);
      final days = calendarDaysBetween(from, to);
      if (days >= 30 && days > (longest?.days ?? 0)) {
        longest = (from: from, to: to, days: days);
      }
    }
    return longest;
  }

  /// Workouts on each weekday, Monday first.
  late final List<int> weekdays = [
    for (var d = DateTime.monday; d <= DateTime.sunday; d++)
      starts.where((at) => at.weekday == d).length,
  ];

  /// The weekday trained on most, Monday 0: the earlier of two level.
  int get usualDay => _most(weekdays);

  /// Workouts started in each hour of the day.
  late final List<int> hours = [
    for (var h = 0; h < 24; h++) starts.where((at) => at.hour == h).length,
  ];

  int get usualHour => _most(hours);

  static int _most(List<int> counts) {
    var most = 0;
    for (var i = 1; i < counts.length; i++) {
      if (counts[i] > counts[most]) most = i;
    }
    return most;
  }

  /// The most weeks in a row with a workout, Monday first, and how often
  /// there were that many.
  late final ({int weeks, int times}) streak = _streak();

  ({int weeks, int times}) _streak() {
    final weeks = {
      // Whole weeks from a Monday long ago.
      for (final day in days)
        calendarDaysBetween(DateTime(1970, 1, 5), day) ~/ 7,
    }.toList()..sort();
    var (longest, times, run) = (0, 0, 0);
    for (var i = 0; i < weeks.length; i++) {
      run = i > 0 && weeks[i] == weeks[i - 1] + 1 ? run + 1 : 1;
      if (run > longest) {
        (longest, times) = (run, 1);
      } else if (run == longest) {
        times++;
      }
    }
    return (weeks: longest, times: times);
  }

  /// Those trained with the most: more than one when level.
  List<YearBro> get mainBros => [
    for (final bro in bros)
      if (bro.workouts == bros.first.workouts) bro,
  ];

  // What there is too little of to have a page.
  bool get hasFavourite => workouts >= 3 && sums.hasMostDone();
  bool get hasGrown => sums.hasGrew();
  bool get hasBests => sums.bests.length >= 2;
  bool get hasUsual => workouts >= 5;
  bool get hasYapped =>
      sums.yappedMs.toInt() >= const Duration(minutes: 10).inMilliseconds;
}

/// Lifts said in the middle of a sentence: "squat", "RDL".
String liftInWords(String name) => name
    .split(' ')
    .map((w) => w.length > 1 && w == w.toUpperCase() ? w : w.toLowerCase())
    .join(' ');

/// More than one of it: "squats", "bench presses", "cable flies".
String liftsInWords(String name) {
  final one = liftInWords(name);
  if (RegExp(r'(ss|sh|ch|x)$').hasMatch(one)) return '${one}es';
  if (one.endsWith('s')) return one;
  if (RegExp(r'[^aeiou]y$').hasMatch(one)) {
    return '${one.substring(0, one.length - 1)}ies';
  }
  return '${one}s';
}

/// Whether [exercise], a lift's key, is one trousers notice.
bool isForLegs(String exercise) => RegExp(
  'squat|deadlift|lunge|leg|hip|glute|calf|calves|step|rdl|thrust|kickback',
).hasMatch(exercise);
