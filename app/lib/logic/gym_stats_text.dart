/// A gym bro's numbers as their page and the leaderboard say them. Every
/// one is a count or a percentage of the person's own past: never a weight.
library;

import '../gen/copy.dart';
import 'clock.dart';
import 'utils.dart' show calendarDaysBetween;

/// "+12%", "-3%", "+0%": a change against their own past, whole percent.
String percentText(double percent) {
  final whole = percent.round();
  return whole < 0 ? '$whole%' : '+$whole%';
}

/// "3 wk": a streak's weeks.
String weeksText(int weeks) => copy.gymBro.weeks.replaceAll('{n}', '$weeks');

/// "today", "3 days ago", "2w ago": how long ago [atMs] was, roughly.
String relativeDay(int atMs) {
  final c = copy.multiplayer;
  if (atMs <= 0) return c.recently;
  final then = DateTime.fromMillisecondsSinceEpoch(atMs);
  final days = calendarDaysBetween(then, Clock.now());
  if (days <= 0) return c.today;
  if (days == 1) return c.yesterday;
  if (days < 7) return c.daysAgo.replaceAll('{n}', '$days');
  if (days < 30) return c.weeksAgo.replaceAll('{n}', '${days ~/ 7}');
  return c.monthsAgo.replaceAll('{n}', '${days ~/ 30}');
}
