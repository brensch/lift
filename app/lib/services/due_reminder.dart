/// The reminder that the next workout is due: one notification, at the
/// due time (out of the night), set again whenever Home's data changes and
/// taken back when the reminders are switched off. Whether they're on is
/// this phone's (on unless switched off).
library;

import 'package:shared_preferences/shared_preferences.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/next_due.dart';
import 'app_logger.dart';
import 'notification_service.dart';
import '../logic/clock.dart';

class DueReminder {
  static const _key = 'due_reminders';

  /// Whether they're on, as last read or set: the Notifications page shows it from its
  /// first frame (Home's first load reads it).
  static bool on = true;

  /// Whether the reminders are on.
  static Future<bool> enabled() async =>
      on = (await SharedPreferences.getInstance()).getBool(_key) ?? true;

  /// On or off, and with it [home]'s reminder set or taken back.
  static Future<void> setEnabled(bool enable, GetHomeResponse? home) async {
    on = enable;
    _set = null;
    await (await SharedPreferences.getInstance()).setBool(_key, enable);
    if (enable) {
      await sync(home);
    } else {
      await NotificationService.cancelDue();
    }
  }

  /// The reminder for [home]'s suggestion, or none: switched off, nothing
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
    if (home == null || !on) return;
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
