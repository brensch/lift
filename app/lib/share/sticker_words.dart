/// The words and figures several stickers show: the workout's weights,
/// volume, time, title and date.
library;

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart';
import '../logic/exercises.dart';
import '../logic/session_state.dart';
import '../logic/weight_units.dart';
import 'share_workout.dart';

/// A weight, with no unit.
String weightFigure(double lb, WeightUnit unit) => formatWeight(lb, unit);
String unitSuffix(WeightUnit unit) => weightUnitSuffix(unit);
String volumeFigure(ShareWorkout w) =>
    grouped(displayWeightFromPounds(w.volumeLb, w.unit).round());
String timeFigure(ShareWorkout w) =>
    formatDurationSummary(w.durationMs ~/ 1000);

/// 7350 → "7,350".
String grouped(int n) {
  final s = n.abs().toString();
  final out = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
    out.write(s[i]);
  }
  return out.toString();
}

/// "Mon 7 Dec".
String shareDay(DateTime d) {
  final days = copy.share.weekdays.split(' ');
  final months = copy.share.months.split(' ');
  return '${days[(d.weekday - 1) % days.length]} ${d.day} '
      '${months[(d.month - 1) % months.length]}';
}

/// "Sam", "Sam and Alex", "Sam, Alex and Jo".
String _names(List<String> names) {
  if (names.length < 2) return names.join();
  return '${names.take(names.length - 1).join(', ')} '
      '${copy.share.and} ${names.last}';
}

/// The line under its title.
String shareSubtitle(ShareWorkout w) {
  final parts = [shareDay(w.startedAt), timeFigure(w)];
  if (w.friends.isNotEmpty) {
    parts.add(copy.share.withNames.replaceAll('{names}', _names(w.friends)));
  }
  return parts.join(' · ');
}

/// A lift's name where there's little room.
String exerciseLabel(ShareLift l) => ExerciseCatalog.of(l.exercise) == null
    ? l.name
    : exerciseShortName(l.exercise);

/// What the workout is called on a sticker.
String shareTitle(ShareWorkout w) =>
    w.name.isNotEmpty ? w.name : copy.summary.title;
