/// Books the notification that a year is done and counted: the
/// morning of January 1, for someone who trained in it. It opens the app,
/// where the year has been first on Home since December 20.
library;

import '../gen/copy.dart';
import '../logic/clock.dart';
import '../services/app_logger.dart';
import '../services/notification_service.dart';
import '../services/workout_service.dart';

class HugedReminder {
  static Future<void> sync(WorkoutServiceWrapper service) async {
    final year = Clock.now().year;
    final at = DateTime(year + 1, 1, 1, 10);
    if (NotificationService.yearBooked == at) return;
    try {
      if ((await service.getYear(year)).startedAtMs.isEmpty) return;
      await NotificationService.scheduleYear(
        at: at,
        title: copy.huged.reminderTitle.replaceAll('{year}', '$year'),
        body: copy.huged.reminderBody,
      );
    } catch (e) {
      // Never in the way of Home.
      AppLogger.instance.warn('Huged', 'reminder failed', {'error': '$e'});
    }
  }
}
