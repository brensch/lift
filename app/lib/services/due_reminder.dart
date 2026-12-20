/// The reminder that the next workout is due: one notification, at the
/// due time (out of the night), set again whenever Home's data changes.
/// Switched off in the phone's settings, like every kind
/// (`notification_kinds.dart`).
library;

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/next_due.dart';
import 'app_logger.dart';
import 'notification_service.dart';
import '../logic/clock.dart';

class DueReminder {
  /// The reminder for [home]'s suggestion, or none: nothing
  /// suggested, or due already (Home says so; nothing to ring for).
  static Future<void> sync(GetHomeResponse? home) async {
    try {
      await _sync(home);
    } catch (e) {
      // Best effort, as every notification: never in the way of Home.
      AppLogger.instance.warn('DueReminder', 'sync failed', {
        'error': e.toString(),
      });
    }
  }

  /// What was last set (the workout and when it rings; '' for none):
  /// Home changes with every set logged, the reminder seldom.
  static String? _set;

  static Future<void> _sync(GetHomeResponse? home) async {
    if (home == null) return;
    final id = home.suggestedTemplateId;
    final template = home.templates.where((t) => t.id == id).firstOrNull;
    final dueAtMs = home.suggestionReason.dueAtMs.toInt();
    final none = template == null || dueNow(dueAtMs, Clock.now());
    final want = none
        ? ''
        : '${template.name}@${reminderAt(dueAtMs).millisecondsSinceEpoch}';
    if (want == _set) return;
    _set = want;
    if (none) {
      await NotificationService.cancelDue();
      return;
    }
    await NotificationService.scheduleDue(
      at: reminderAt(dueAtMs),
      title: copy.next.reminderTitle.replaceAll('{workout}', template.name),
      body: copy.next.reminderBody,
    );
  }
}
