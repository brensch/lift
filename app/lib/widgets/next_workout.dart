/// Home's next workout: the phase it's in, when it's due ("Due now: Day
/// A", "Thu: Day B"), and under it two halves: last week, this week and next, Monday to
/// Sunday, the days trained marked and the days the next ones fall on (to Schedule's
/// calendar); and the body, its muscles as worked as they are (to their
/// page).
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../figure/figure_view.dart';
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

/// TRIAL: which of the layouts Home has, until one is picked.
final homeLook = ValueNotifier(0);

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
            Text.rich(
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
          ],
        ),
      ),
    );
    Widget calendar(List<int> weeks) => _Opens(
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
            for (final w in weeks)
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
    final mix = context.select<SettingsProvider, double>((s) => s.bodyMix);
    final cake = context.select<SettingsProvider, double>((s) => s.cake);
    final face = bodyFace(context);
    Widget body(Widget Function(VoidCallback failed) figure) => GestureDetector(
      onLongPress: () => homeLook.value = (homeLook.value + 1) % 4,
      child: _Opens(
        onTap: onOpenBody,
        child: switch (muscles) {
          _? => FigureOr(figure: figure, instead: none),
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
      ),
    );
    Widget both(VoidCallback failed) => BothSides(
      shares: muscles!,
      striped: striped,
      label: copy.musclePage.figure,
      onFailed: failed,
    );
    final line = SizedBox(width: 1, child: ColoredBox(color: t.hairline));
    final under = BoxDecoration(border: RowLines(t.hairline, under: false));
    Widget filling(Widget child) => Stack(
      children: [
        const SizedBox(height: 144, width: double.infinity),
        Positioned.fill(top: 6, bottom: 6, child: Center(child: child)),
      ],
    );
    return ValueListenableBuilder(
      valueListenable: homeLook,
      builder: (context, look, _) => FlatSection(
        flush: true,
        child: switch (look) {
          // The title over the calendar, the bodies as tall as the two.
          0 || 2 => EvenRow(
            children: [
              Expanded(
                flex: 11,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    heading,
                    DecoratedBox(
                      decoration: under,
                      child: calendar(const [-1, 0, 1]),
                    ),
                  ],
                ),
              ),
              line,
              Expanded(
                flex: look == 0 ? 9 : 8,
                child: body(
                  (failed) => filling(
                    look == 0
                        ? both(failed)
                        : IgnorePointer(
                            child: FigureView(
                              shares: muscles!,
                              striped: striped,
                              mix: 1 - mix,
                              cake: cake,
                              face: face,
                              onFailed: failed,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
          // This week in a line, and the bodies under it as large as can be.
          1 => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heading,
              DecoratedBox(decoration: under, child: calendar(const [0])),
              DecoratedBox(
                decoration: under,
                child: SizedBox(
                  height: 290,
                  child: body(
                    (failed) => Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 40,
                        vertical: 8,
                      ),
                      child: both(failed),
                    ),
                  ),
                ),
              ),
            ],
          ),
          // As it was.
          _ => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heading,
              DecoratedBox(
                decoration: under,
                child: EvenRow(
                  children: [
                    Expanded(flex: 3, child: calendar(const [-1, 0, 1])),
                    line,
                    Expanded(
                      flex: 2,
                      child: body(
                        (failed) => filling(
                          AspectRatio(aspectRatio: 0.95, child: both(failed)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        },
      ),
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
