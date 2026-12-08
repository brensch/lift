/// When the next workout is due, as Home says it and the reminder rings:
/// never in the night (9pm to 7am), when it waits for the morning.
library;

import '../gen/copy.dart';
import 'utils.dart';

/// The hour the night ends and the one it starts.
const _morning = 7;
const _night = 21;

/// [due] moved out of the night: to 7am that morning, or the next one.
DateTime awake(DateTime due) {
  if (due.hour >= _night) {
    final next = due.add(const Duration(days: 1));
    return DateTime(next.year, next.month, next.day, _morning);
  }
  if (due.hour < _morning) {
    return DateTime(due.year, due.month, due.day, _morning);
  }
  return due;
}

/// "7am", "3:30pm".
String clock(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute == 0 ? '' : ':${t.minute.toString().padLeft(2, '0')}';
  return '$h$m${t.hour < 12 ? 'am' : 'pm'}';
}

/// "Due now", "Today, 3pm", "Tomorrow, 7am", "Thu, 7am" or "Dec 15, 7am"
/// for a workout due at [dueAtMs] (0: now), as of [now].
String dueLabel(int dueAtMs, DateTime now) {
  final n = copy.next;
  if (dueAtMs <= now.millisecondsSinceEpoch) return n.dueNow;
  final due = awake(DateTime.fromMillisecondsSinceEpoch(dueAtMs));
  final days = DateTime(
    due.year,
    due.month,
    due.day,
  ).difference(DateTime(now.year, now.month, now.day)).inDays;
  final time = clock(due);
  final String text;
  if (days <= 0) {
    text = n.today;
  } else if (days == 1) {
    text = n.tomorrow;
  } else if (days < 7) {
    text = n.day.replaceAll('{day}', n.daysShort[due.weekday - 1]);
  } else {
    text = n.date.replaceAll('{date}', shortDate(due));
  }
  return text.replaceAll('{time}', time);
}
