/// Home's next workout, in two halves. On the left the phase it's in, when it's
/// due ("Due now: Day A", "Thu: Day B"), and under it last week, this week and
/// next, Monday to Sunday, the days trained marked and the days the next ones
/// fall on (to Schedule's calendar). On the right, as tall as the two, the body
/// from both sides, its muscles as worked as they are (to their page).
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../logic/next_due.dart';
import '../providers/settings_provider.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../gen/workout/v1/workout.pb.dart';
import 'body/body_face.dart';
import 'body/body_figure.dart';
import 'common/flat.dart';
import 'figure.dart';
import 'phase_strip.dart' show phaseLine;
import 'common/even_row.dart';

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
    this.onOpenWhy,
    this.onOpenBody,
    this.volume = const [],
    this.recovery = const [],
    this.muscles,
    this.striped = const {},
    this.phase,
  });

  /// Where the programme's phases are; null without phases.
  final PhaseStatus? phase;

  /// The arrow on the heading, and the weeks: the Schedule page.
  final VoidCallback? onOpen;

  /// The line: why the next workout, and its plan.
  final VoidCallback? onOpenWhy;

  /// The body: its muscles' page.
  final VoidCallback? onOpenBody;

  /// The muscles' week and recovery, for the body.
  final List<MuscleVolume> volume;
  final List<MuscleRecoveryStatus> recovery;

  /// How much of its orange each small muscle has; null for an account that
  /// doesn't count by them, whose body is drawn from the two above.
  final Map<String, double>? muscles;

  /// Those of them still recovering.
  final Set<String> striped;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final n = copy.next;
    final isDue = dueNow(dueAtMs, now);
    final today = _day(now);
    final monday = DateTime(
      today.year,
      today.month,
      today.day - today.weekday + 1,
    );
    DateTime day(int at) => dueNow(at, now) ? today : dueDay(at);
    final due = {day(dueAtMs), for (final at in laterDueAtMs) day(at)};
    final trained = {
      for (final at in startedAtMs)
        _day(DateTime.fromMillisecondsSinceEpoch(at)),
    };
    // A day of the calendar, [offset] days from this week's Monday: a
    // workout due is orange, one done the text's colour.
    Widget cell(int offset) {
      final d = DateTime(monday.year, monday.month, monday.day + offset);
      return _DayCell(
        day: d,
        today: d == today,
        mark: due.contains(d)
            ? t.primary
            : trained.contains(d)
            ? t.text
            : null,
      );
    }

    final heading = _Opens(
      onTap: onOpenWhy,
      caret: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          FlatSection.margin,
          14,
          FlatSection.margin + 20,
          12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (phase case final phase?)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  phaseLine(phase),
                  style: TextStyle(
                    fontSize: t.size.small,
                    fontWeight: t.weight.bold,
                    color: t.primary,
                  ),
                ),
              ),
            _Fitted(
              style: TextStyle(fontWeight: t.weight.heavy, color: t.text),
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
          ],
        ),
      ),
    );
    final calendar = _Opens(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                for (final d in n.daysShort)
                  Expanded(
                    child: Text(
                      d.characters.first,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: t.size.caption,
                        fontWeight: t.weight.bold,
                        color: t.muted,
                      ),
                    ),
                  ),
              ],
            ),
            // Last week, this week, next week.
            for (final w in const [-1, 0, 1])
              Row(
                children: [
                  for (var i = 0; i < 7; i++) Expanded(child: cell(w * 7 + i)),
                ],
              ),
          ],
        ),
      ),
    );
    final none = Padding(
      padding: const EdgeInsets.all(10),
      child: Center(
        child: Text(
          copy.musclePage.noFigure,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: t.size.small, color: t.muted),
        ),
      ),
    );
    final drawn = context.select<SettingsProvider, String>((s) => s.bodyFigure);
    final face = bodyFace(context);
    final body = _Opens(
      onTap: onOpenBody,
      child: switch (muscles) {
        final muscles? => FigureOr(
          figure: (failed) => Stack(
            children: [
              const SizedBox(height: 144, width: double.infinity),
              Positioned.fill(
                top: 6,
                bottom: 6,
                child: BothSides(
                  shares: muscles,
                  striped: striped,
                  label: copy.musclePage.figure,
                  onFailed: failed,
                ),
              ),
            ],
          ),
          instead: none,
        ),
        null => Padding(
          padding: const EdgeInsets.all(10),
          child: Center(
            child: BodyFigure(
              volume: volume,
              recovery: recovery,
              figure: drawn,
              face: face,
            ),
          ),
        ),
      },
    );
    return FlatSection(
      flush: true,
      child: EvenRow(
        children: [
          Expanded(
            flex: 11,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                heading,
                DecoratedBox(
                  decoration: BoxDecoration(
                    border: RowLines(t.hairline, under: false),
                  ),
                  child: calendar,
                ),
              ],
            ),
          ),
          SizedBox(width: 1, child: ColoredBox(color: t.hairline)),
          Expanded(flex: 9, child: body),
        ],
      ),
    );
  }
}

/// A heading as large as it can be with all of it there: a long name is
/// smaller, and on more lines, before any of it is left out.
class _Fitted extends StatelessWidget {
  final TextStyle style;
  final List<InlineSpan> children;

  const _Fitted({required this.style, required this.children});

  @override
  Widget build(BuildContext context) {
    final size = context.tokens.size;
    final sizes = [
      (size.headline, 2),
      (size.title, 3),
      (size.subtitle, 3),
      (size.body, 4),
    ];
    final base = DefaultTextStyle.of(context).style.merge(style);
    return LayoutBuilder(
      builder: (context, box) {
        TextSpan at(double size) => TextSpan(
          style: base.copyWith(fontSize: size),
          children: children,
        );
        bool fits((double, int) one) {
          final painter = TextPainter(
            text: at(one.$1),
            maxLines: one.$2,
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout(maxWidth: box.maxWidth);
          // A word wider than the line would be broken in two.
          final all =
              !painter.didExceedMaxLines &&
              painter.minIntrinsicWidth <= box.maxWidth;
          painter.dispose();
          return all;
        }

        final (size, lines) = sizes.firstWhere(fits, orElse: () => sizes.last);
        return Text.rich(
          at(size),
          maxLines: lines,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}

class _DayCell extends StatelessWidget {
  final DateTime day;
  final bool today;

  /// The dot under the day: trained, or due; none when neither.
  final Color? mark;

  const _DayCell({required this.day, required this.today, required this.mark});

  static const _unseen = Colors.transparent;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final date = t.mono(
      TextStyle(
        fontSize: t.size.small,
        fontWeight: t.weight.bold,
        color: t.text,
      ),
    );
    return Container(
      margin: const EdgeInsets.all(1),
      padding: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: today ? t.surfaceHigh : null,
        borderRadius: t.brXs,
      ),
      child: Column(
        children: [
          // Room for two figures whatever the day, so where large text makes
          // them wider than the day all of them shrink alike.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Stack(
              alignment: Alignment.center,
              children: [
                ExcludeSemantics(
                  child: Text('00', style: date.copyWith(color: _unseen)),
                ),
                Text('${day.day}', style: date),
              ],
            ),
          ),
          const SizedBox(height: 3),
          Container(
            width: 6,
            height: 6,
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

/// A part of Home that opens a page: tappable. The heading says so with a
/// caret on its right; the halves by their press alone, so nothing sits in
/// their corners.
class _Opens extends StatelessWidget {
  final VoidCallback? onTap;
  final Widget child;
  final bool caret;

  const _Opens({required this.onTap, required this.child, this.caret = false});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      onTap: onTap,
      child: caret
          ? Stack(
              children: [
                child,
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 14,
                  child: Center(
                    child: Icon(AppIcons.forward, size: 18, color: t.muted),
                  ),
                ),
              ],
            )
          : child,
    );
  }
}
