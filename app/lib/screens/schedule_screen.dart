/// Schedule: why Home suggests the workout it does, a calendar of the
/// workouts done and those to come (as the program projects them, each as
/// if the one before were done when due), and the muscles' week (sets and
/// recovery) it's picked by. Opened from the arrow on Home's Next workout,
/// with the history read first; the rest is Home's, already loaded.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/busy.dart';
import '../logic/rotation_text.dart';
import '../providers/workout_provider.dart';
import '../services/workout_service.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import '../widgets/schedule_calendar.dart';
import 'completed_workout_screen.dart' show openPastWorkout;
import 'home/home_screen.dart' show VolumeCard;
import 'program/muscles_screen.dart' show editMuscles;
import '../logic/clock.dart';

/// Open Schedule over Home, the history read first: whole on its first
/// frame. If it can't be read the calendar has only what's coming.
Future<void> openSchedule(BuildContext context) async {
  final wp = context.read<WorkoutProvider>();
  final service = context.read<WorkoutServiceWrapper>();
  var history = const <WorkoutWithSummary>[];
  try {
    history = await Busy.during(service.listWorkoutSummaries());
  } catch (e) {
    debugPrint('Reading history for Schedule failed: $e');
  }
  if (!context.mounted) return;
  await Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/schedule'),
      builder: (_) => ChangeNotifierProvider.value(
        value: wp,
        child: ScheduleScreen(history: history),
      ),
    ),
  );
}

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
    final t = context.tokens;
    final n = copy.next;
    final home = context.watch<WorkoutProvider>().home;
    final names = <String, String>{
      for (final w in home?.templates ?? const <WorkoutTemplate>[])
        w.id: w.name,
    };
    final now = Clock.now();
    final suggested = names[home?.suggestedTemplateId] ?? '';
    final why = home != null && home.hasSuggestionReason()
        ? suggestionLine(home.suggestionReason)
        : '';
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
          if (suggested.isNotEmpty && why.isNotEmpty)
            FlatSection(
              label: n.whyHeading.replaceAll('{workout}', suggested),
              child: Text(
                why,
                style: TextStyle(fontSize: t.size.body, color: t.text),
              ),
            ),
          FlatSection(
            label: n.calendarHeading,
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
          if (home != null)
            FlatSection(
              label: n.musclesHeading,
              onEdit: () => editMuscles(context),
              child: VolumeCard(
                volume: home.volume,
                recovery: home.recovery,
                boxed: false,
              ),
            ),
        ],
      ),
    );
  }
}
