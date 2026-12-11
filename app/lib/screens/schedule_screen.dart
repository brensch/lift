/// Schedule: a calendar of the workouts done and those to come (as the
/// program projects them, each as if the one before were done when due).
/// Opened from the fortnight on Home, with the history read first; the
/// rest is Home's, already loaded. Why the next workout is its own page
/// (`next_workout_screen.dart`), the muscles theirs (`muscle_map_screen`).
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../providers/workout_provider.dart';
import '../services/workout_service.dart';
import '../widgets/common/flat.dart';
import '../widgets/schedule_calendar.dart';
import 'completed_workout_screen.dart' show openPastWorkout;
import 'open_loaded.dart';
import '../logic/clock.dart';

/// Open Schedule loaded ([openLoaded]): the history read first.
Future<void> openSchedule(BuildContext context) => openLoaded(
  context,
  '/schedule',
  context.read<WorkoutServiceWrapper>().listWorkoutSummaries,
);

class ScheduleScreen extends StatelessWidget {
  /// The finished workouts, newest first.
  final List<WorkoutWithSummary> history;

  const ScheduleScreen({super.key, this.history = const []});

  /// Each day's workouts: those done, then those coming. One coming that
  /// is overdue is on today.
  static Map<DateTime, List<CalendarEntry>> _days(
    List<WorkoutWithSummary> history,
    List<UpcomingWorkout> upcoming,
    Map<String, String> names,
    DateTime now,
  ) {
    final days = <DateTime, List<CalendarEntry>>{};
    for (final w in history.reversed) {
      final at = w.workout.startedAtMs.toInt();
      if (at <= 0) continue;
      final day = calendarDay(DateTime.fromMillisecondsSinceEpoch(at));
      (days[day] ??= []).add(
        CalendarEntry(name: w.workout.name, workoutId: w.workout.id),
      );
    }
    final today = calendarDay(now);
    for (final u in upcoming) {
      final due = calendarDay(
        DateTime.fromMillisecondsSinceEpoch(u.dueAtMs.toInt()),
      );
      final day = due.isBefore(today) ? today : due;
      (days[day] ??= []).add(CalendarEntry(name: names[u.templateId] ?? ''));
    }
    return days;
  }

  @override
  Widget build(BuildContext context) {
    final n = copy.next;
    final home = context.watch<WorkoutProvider>().home;
    final names = <String, String>{
      for (final w in home?.templates ?? const <WorkoutTemplate>[])
        w.id: w.name,
    };
    final now = Clock.now();
    final upcoming = home?.upcoming ?? const <UpcomingWorkout>[];
    final days = _days(history, upcoming, names, now);
    // From the month of the first workout done to the last one coming's,
    // and at least the month after this one.
    final firstAt = history.isEmpty
        ? now
        : DateTime.fromMillisecondsSinceEpoch(
            history.last.workout.startedAtMs.toInt(),
          );
    final lastDue = upcoming.isEmpty
        ? now
        : DateTime.fromMillisecondsSinceEpoch(upcoming.last.dueAtMs.toInt());
    final nextMonth = DateTime(now.year, now.month + 1);
    final first = firstAt.isAfter(now) ? now : firstAt;
    final last = lastDue.isAfter(nextMonth) ? lastDue : nextMonth;
    return Scaffold(
      appBar: AppBar(title: PageTitle(n.scheduleTitle)),
      body: ListView(
        padding: const EdgeInsets.only(top: 1, bottom: 24),
        children: [
          // No heading: the page is the calendar.
          FlatSection(
            // Edge to edge: the weeks' lines run the full width.
            flush: true,
            child: ScheduleCalendar(
              days: days,
              first: first,
              last: last,
              now: now,
              onOpen: (id) => openPastWorkout(context, id),
            ),
          ),
        ],
      ),
    );
  }
}
