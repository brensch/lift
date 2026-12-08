/// When the next workout is due, as Home says it and the reminder rings:
/// a day, never a time. A workout due any time today is due now; one due
/// in the night (9pm on) is the next day's.
library;

import '../gen/copy.dart';
import 'utils.dart';

/// The hour the night starts, and the one the reminder rings at.
const _night = 21;
const _morning = 7;

/// The day [dueAtMs] falls on, a due time in the night counting as the
/// next day.
DateTime dueDay(int dueAtMs) {
  var due = DateTime.fromMillisecondsSinceEpoch(dueAtMs);
  if (due.hour >= _night) due = due.add(const Duration(days: 1));
  return DateTime(due.year, due.month, due.day);
}

/// Whether a workout due at [dueAtMs] (0: now) is due by [now]'s day.
bool dueNow(int dueAtMs, DateTime now) =>
    dueAtMs <= now.millisecondsSinceEpoch ||
    !dueDay(dueAtMs).isAfter(DateTime(now.year, now.month, now.day));

/// When the reminder rings: 7am on the day it's due.
DateTime reminderAt(int dueAtMs) =>
    dueDay(dueAtMs).add(const Duration(hours: _morning));

/// "Due now", "Tomorrow", "Thu" or "Dec 15" for a workout due at
/// [dueAtMs] (0: now), as of [now].
String dueLabel(int dueAtMs, DateTime now) {
  final n = copy.next;
  if (dueNow(dueAtMs, now)) return n.dueNow;
  final due = dueDay(dueAtMs);
  final days = due.difference(DateTime(now.year, now.month, now.day)).inDays;
  if (days == 1) return n.tomorrow;
  if (days < 7) return n.daysShort[due.weekday - 1];
  return shortDate(due);
}
