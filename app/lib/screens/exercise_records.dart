/// A lift's records over the span its page shows.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pbenum.dart';
import '../logic/plan_text.dart';
import '../logic/utils.dart';
import '../logic/weight_units.dart';
import '../theme/theme_spec.dart';
import '../logic/clock.dart';
import 'exercise_sessions.dart';

/// The span's records, each with when it happened: the peak estimated max,
/// the heaviest set (most reps, bodyweight), the biggest session, the
/// longest break between sessions, how often, the last session, and how
/// far the max moved.
class ExerciseRecords extends StatelessWidget {
  final List<LiftSession> sessions;

  /// The lift's last session of all, whatever the span.
  final LiftSession last;
  final DateTime from;
  final DateTime to;
  final bool bodyweight;
  final WeightUnit unit;
  const ExerciseRecords({
    super.key,
    required this.sessions,
    required this.last,
    required this.from,
    required this.to,
    required this.bodyweight,
    required this.unit,
  });

  /// The first session to reach the most of `of`.
  LiftSession _first(double Function(LiftSession) of) =>
      sessions.reduce((a, b) => of(b) > of(a) ? b : a);

  @override
  Widget build(BuildContext context) {
    final c = copy.exercise;
    final peak = _first((s) => s.estimatedMax);
    final heaviest = _first(
      (s) => bodyweight ? s.topReps.toDouble() : s.topWeight * 1000 + s.topReps,
    );
    final biggest = _first((s) => s.volume);

    // The longest stretch between two sessions in the span.
    ({int days, DateTime from, DateTime to})? gap;
    for (var i = 1; i < sessions.length; i++) {
      final days = calendarDaysBetween(sessions[i - 1].date, sessions[i].date);
      if (gap == null || days > gap.days) {
        gap = (days: days, from: sessions[i - 1].date, to: sessions[i].date);
      }
    }

    final spanStart = sessions.first.date.isAfter(from)
        ? sessions.first.date
        : from;
    final weeks = to.difference(spanStart).inHours / (24 * 7);
    final pace = sessions.length / (weeks < 1 ? 1 : weeks);

    final ago = calendarDaysBetween(last.date, Clock.now());
    final lastText = switch (ago) {
      0 => c.today,
      1 => c.yesterday,
      _ => c.daysAgo.replaceAll('{days}', '$ago'),
    };

    final gain = sessions.last.estimatedMax - sessions.first.estimatedMax;
    final gainText = bodyweight
        ? '${gain >= 0 ? '+' : '−'}${gain.abs().round()}'
        : '${gain >= 0 ? '+' : '−'}${formatWeight(gain.abs(), unit, includeUnit: true)}';

    final records = <(String, String, Color?, String?)>[
      (
        c.peakMax,
        maxText(peak.estimatedMax, unit, bodyweight: bodyweight),
        null,
        dayDate(peak.date),
      ),
      (
        bodyweight ? c.mostReps : c.heaviestSet,
        bodyweight
            ? c.reps.replaceAll('{n}', '${heaviest.topReps}')
            : '${formatWeight(heaviest.topWeight, unit, includeUnit: true)} × ${heaviest.topReps}',
        null,
        dayDate(heaviest.date),
      ),
      if (!bodyweight)
        (
          c.biggestSession,
          '${compactVolume(biggest.volume, unit)} ${weightUnitSuffix(unit)}',
          null,
          dayDate(biggest.date),
        ),
      if (gap != null && gap.days > 1)
        (
          c.longestBreak,
          c.breakDays.replaceAll('{days}', '${gap.days}'),
          null,
          '${dayDate(gap.from)} → ${dayDate(gap.to)}',
        ),
      (
        c.pace,
        c.perWeek.replaceAll('{n}', pace.toStringAsFixed(1)),
        null,
        null,
      ),
      (c.lastTrained, lastText, null, dayDate(last.date)),
      if (sessions.length >= 2)
        (
          c.gain,
          gainText,
          gain > 0 ? context.tokens.ready : null,
          c.gainSince.replaceAll('{date}', dayDate(sessions.first.date)),
        ),
    ];

    // One line each: what it is and when, then the figure on the right,
    // so they all show without scrolling.
    final t = context.tokens;
    return Column(
      children: [
        for (final (label, value, color, date) in records)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
            decoration: BoxDecoration(border: RowLines(t.hairline)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                // Large text takes the date to a line under the name.
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: label,
                      style: TextStyle(
                        fontSize: t.size.body,
                        fontWeight: t.weight.bold,
                        color: t.text,
                      ),
                      children: [
                        if (date != null)
                          TextSpan(
                            text: '  $date',
                            style: TextStyle(
                              fontSize: t.size.caption,
                              fontWeight: t.weight.regular,
                              color: t.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  value,
                  style: t.mono(
                    TextStyle(
                      fontSize: t.size.body,
                      fontWeight: t.weight.heavy,
                      color: color ?? t.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
