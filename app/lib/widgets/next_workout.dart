/// Home's next workout: when it's due ("Due now: Day A", "Thu: Day B")
/// and this week, Monday to Sunday, the days trained marked and the days
/// the next ones fall on.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../logic/next_due.dart';
import '../theme/theme_spec.dart';
import 'common/flat.dart';

class NextWorkoutSection extends StatelessWidget {
  /// When it's due (unix ms; 0 or past: now).
  final int dueAtMs;

  /// The workout it is; null with nothing in the rotation to suggest.
  final String? workout;

  /// When the ones after it are due (unix ms), each as if the one before
  /// were done when due.
  final List<int> laterDueAtMs;

  /// When the recent workouts started (unix ms).
  final List<int> startedAtMs;
  final DateTime now;

  const NextWorkoutSection({
    super.key,
    required this.dueAtMs,
    this.workout,
    required this.startedAtMs,
    required this.now,
    this.laterDueAtMs = const [],
    this.onOpen,
  });

  /// The arrow on the heading: the Schedule page.
  final VoidCallback? onOpen;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final n = copy.next;
    final isDue = dueNow(dueAtMs, now);
    final today = _day(now);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    DateTime day(int at) => dueNow(at, now) ? today : dueDay(at);
    final due = {day(dueAtMs), for (final at in laterDueAtMs) day(at)};
    final trained = {
      for (final at in startedAtMs)
        _day(DateTime.fromMillisecondsSinceEpoch(at)),
    };
    Widget dot(Color color) => Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
    Widget key(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        dot(color),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(fontSize: t.size.small, color: t.muted),
        ),
      ],
    );
    return FlatSection(
      label: n.heading,
      onOpen: onOpen,
      flush: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FlatSection.margin,
              14,
              FlatSection.margin,
              12,
            ),
            child: Text.rich(
              TextSpan(
                style: TextStyle(
                  fontSize: t.size.headline,
                  fontWeight: t.weight.heavy,
                  color: t.text,
                ),
                children: [
                  if (workout case final name?) ...[
                    TextSpan(
                      text: '${dueLabel(dueAtMs, now)}: ',
                      style: TextStyle(color: isDue ? t.primary : t.text),
                    ),
                    TextSpan(text: name),
                  ] else
                    TextSpan(
                      text: copy.next.nothing,
                      style: TextStyle(color: t.muted),
                    ),
                ],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          // The week, a day a cell.
          Container(
            decoration: BoxDecoration(
              border: Border.symmetric(
                horizontal: BorderSide(color: t.hairline),
              ),
            ),
            child: Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: _DayCell(
                      day: monday.add(Duration(days: i)),
                      name: n.daysShort[i],
                      first: i == 0,
                      today: monday.add(Duration(days: i)) == today,
                      mark: due.contains(monday.add(Duration(days: i)))
                          ? t.primary
                          : trained.contains(monday.add(Duration(days: i)))
                          ? t.text
                          : null,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FlatSection.margin,
              8,
              FlatSection.margin,
              12,
            ),
            child: Wrap(
              spacing: 16,
              children: [key(t.text, n.trained), key(t.primary, n.due)],
            ),
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final DateTime day;
  final String name;
  final bool first;
  final bool today;

  /// The dot under the day: trained, or due; none when neither.
  final Color? mark;

  const _DayCell({
    required this.day,
    required this.name,
    required this.first,
    required this.today,
    required this.mark,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: today ? t.surfaceHigh : null,
        border: first ? null : Border(left: BorderSide(color: t.hairline)),
      ),
      child: Column(
        children: [
          Text(
            name,
            style: TextStyle(
              fontSize: t.size.caption,
              fontWeight: t.weight.bold,
              color: t.muted,
            ),
          ),
          Text(
            '${day.day}',
            style: t.mono(
              TextStyle(
                fontSize: t.size.small,
                fontWeight: t.weight.bold,
                color: t.text,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: mark ?? Colors.transparent,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ),
    );
  }
}
