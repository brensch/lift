/// The pages of 2026 Huged: one thing said on each, on a ground of its own.
/// A page there is too little to say on is left out.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/group.pb.dart' show YearSet;
import '../logic/achievements.dart';
import '../logic/utils.dart';
import '../logic/weight_units.dart';
import '../share/sticker_words.dart' show grouped;
import '../theme/theme_spec.dart';
import '../widgets/gym_bro/plate.dart';
import '../widgets/gym_bro/spinning_plate.dart';
import '../widgets/plate_visualization.dart';
import 'art.dart';
import 'pictures.dart';
import 'things.dart';
import 'year.dart';

/// The pages [year] has, in order, without the summary they end on.
enum HugedPage {
  cover,
  times,
  weight,
  favourite,
  growth,
  bests,
  usual,
  yapping,
  bros,
  plates,
  summary;

  static List<HugedPage> of(HugedYear year) => [
    for (final page in values)
      if (page._has(year)) page,
  ];

  bool _has(HugedYear y) => switch (this) {
    cover || times || summary => true,
    weight => Thing.of(y.sums.volume) != null,
    favourite => y.hasFavourite,
    growth => y.hasGrown,
    bests => y.hasBests,
    usual => y.hasUsual,
    yapping => y.hasYapped,
    bros => y.bros.isNotEmpty,
    plates => y.achievements.any(_known),
  };

  Color ground(HugedYear y, Posters p) => switch (this) {
    cover || summary => p.orange,
    times || bests => p.paper,
    weight => Thing.of(y.sums.volume)!.ground(p),
    favourite => p.yellow,
    growth => p.green,
    usual => p.sky,
    yapping => p.pink,
    bros => p.violet,
    plates => p.black,
  };
}

bool _known(String achievement) => achievementCopy(achievement) != null;

/// The achievements the plates' page shows of [year]: as many as fit.
List<String> shownPlates(HugedYear year) =>
    year.achievements.where(_known).take(6).toList();

/// The words on [ground].
Color inkOn(BuildContext context, Color ground) {
  final t = context.tokens;
  return t.posters.deep(ground) ? t.onPrimary : t.posters.black;
}

/// What is on [page], under the bar, in the ink of its ground.
class HugedPageBody extends StatelessWidget {
  final HugedPage page;
  final HugedYear year;

  /// The plates ready to spin, by achievement; the others are flat yet.
  final Map<String, LoadedPlate> plates;

  const HugedPageBody({
    super.key,
    required this.page,
    required this.year,
    this.plates = const {},
  });

  @override
  Widget build(BuildContext context) => switch (page) {
    HugedPage.cover => _Cover(year),
    HugedPage.times => _Times(year),
    HugedPage.weight => _Weight(year),
    HugedPage.favourite => _Favourite(year),
    HugedPage.growth => _Growth(year),
    HugedPage.bests => _Bests(year),
    HugedPage.usual => _Usual(year),
    HugedPage.yapping => _Yapping(year),
    HugedPage.bros => _Bros(year),
    HugedPage.plates => _Plates(year, plates),
    // The screen draws it: it is shared from there.
    HugedPage.summary => const SizedBox.shrink(),
  };
}

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "August 25".
String _date(DateTime d) => '${_months[d.month - 1]} ${d.day}';

/// [words] with {n} said: [one] for one.
String _n(int n, String words, String one) =>
    n == 1 ? one : words.replaceAll('{n}', grouped(n));

String _names(Iterable<String> names) {
  final all = names.toList();
  if (all.length < 2) return all.join();
  final but = all.take(all.length - 1).join(', ');
  return '$but ${copy.share.and} ${all.last}';
}

String _weight(double pounds, HugedYear y) =>
    '${formatWeight(pounds, y.unit)} ${weightUnitSuffix(y.unit)}';

/// All of it lifted, in the person's unit, without which.
String volumeFigure(HugedYear y) =>
    grouped(displayWeightFromPounds(y.sums.volume, y.unit).round());

/// "4h 40m", "12m".
String spanFigure(int ms) {
  final minutes = Duration(milliseconds: ms).inMinutes;
  final (h, m) = (minutes ~/ 60, minutes % 60);
  return h == 0 ? '${m}m' : '${h}h ${m}m';
}

/// Hours to the nearest half: "32½".
String hoursFigure(int ms) {
  final halves = (ms / const Duration(minutes: 30).inMilliseconds).round();
  if (halves < 2) return '½';
  return '${halves ~/ 2}${halves.isOdd ? '½' : ''}';
}

// ─── The parts of a page ─────────────────────────────────────────────

/// What a page says, large.
class _Said extends StatelessWidget {
  final String text;
  const _Said(this.text);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Rise(
      0,
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: TextStyle(
            fontSize: t.size.display,
            fontWeight: t.weight.heavy,
            height: 1.05,
            letterSpacing: -1.2,
          ),
        ),
      ),
    );
  }
}

/// The line under it, or at the foot of the page.
class _Line extends StatelessWidget {
  final String text;
  final int order;
  const _Line(this.text, {this.order = 2});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Rise(
      order,
      child: Text(
        text,
        style: TextStyle(
          fontSize: t.size.title,
          fontWeight: t.weight.medium,
          height: 1.32,
        ),
      ),
    );
  }
}

/// The page's number, as tall as [height] and as wide as there is room.
class _Figure extends StatelessWidget {
  final String text;
  final String unit;
  final double height;
  const _Figure(this.text, {this.unit = '', required this.height});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Rise(
      1,
      child: SizedBox(
        height: height,
        child: FittedBox(
          alignment: Alignment.centerLeft,
          child: Text.rich(
            TextSpan(
              text: text,
              children: [
                if (unit.isNotEmpty)
                  TextSpan(
                    text: ' $unit',
                    style: t.bodyFont.style(
                      fontSize: t.size.giant,
                      fontWeight: t.weight.bold,
                      letterSpacing: 0,
                    ),
                  ),
              ],
            ),
            style: t.mono(
              TextStyle(
                fontSize: t.size.poster,
                fontWeight: t.weight.medium,
                height: 1,
                letterSpacing: -3,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A page's parts down it, [art] taking what room there is.
class _Column extends StatelessWidget {
  final List<Widget> above;
  final Widget art;
  final List<Widget> below;
  const _Column({
    required this.above,
    required this.art,
    this.below = const [],
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final w in above) ...[w, const SizedBox(height: 14)],
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: art,
        ),
      ),
      for (final w in below) ...[const SizedBox(height: 14), w],
    ],
  );
}

/// [painter], [width] by [height], as large as fits.
Widget _drawn(CustomPainter painter, double width, double height) => FittedBox(
  child: CustomPaint(size: Size(width, height), painter: painter),
);

// ─── The pages ───────────────────────────────────────────────────────

class _Cover extends StatelessWidget {
  final HugedYear year;
  const _Cover(this.year);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.huged;
    // Heavier than the face comes: drawn so, as the website's is.
    final letters = t
        .wordmark(TextStyle(fontSize: t.size.poster))
        .copyWith(
          fontWeight: t.weight.heavy,
          height: 1.05,
          letterSpacing: -6,
          color: t.posters.black,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, word)
                  in c.title
                      .replaceAll('{year}', '${year.year}')
                      .split(' ')
                      .indexed)
                Rise(
                  i,
                  child: Jumbled(word, style: letters, seed: 5 + i),
                ),
              const SizedBox(height: 24),
              _Line(c.cover),
            ],
          ),
        ),
      ],
    );
  }
}

/// The way on from the cover: any tap is, but this says so.
class HugedGo extends StatelessWidget {
  const HugedGo({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Rise(
      3,
      child: Container(
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: t.posters.black, borderRadius: t.brLg),
        child: Text(
          copy.huged.coverGo,
          style: TextStyle(
            color: t.onPrimary,
            fontSize: t.size.subtitle,
            fontWeight: t.weight.bold,
          ),
        ),
      ),
    );
  }
}

class _Times extends StatelessWidget {
  final HugedYear year;
  const _Times(this.year);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.huged;
    final y = year;
    final hours = hoursFigure(y.sums.gymMs.toInt());
    Widget count(String n, String of) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Figure(n, height: 76),
          const SizedBox(height: 4),
          Rise(
            1,
            child: Text(
              of,
              style: TextStyle(
                fontSize: t.size.subtitle,
                fontWeight: t.weight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    final off = y.away;
    final days = y.days.length;
    return _Column(
      above: [
        _Said(_n(y.workouts, c.times, c.timesOne)),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            count(hours, hours == '1' || hours == '½' ? c.hoursOne : c.hours),
            const SizedBox(width: 16),
            count(grouped(y.sums.sets), y.sums.sets == 1 ? c.setsOne : c.sets),
          ],
        ),
      ],
      art: Align(
        alignment: Alignment.bottomCenter,
        child: Rise(2, child: _Calendar(y)),
      ),
      below: [
        _Line(
          off != null
              ? c.gap.replaceAll('{n}', '${off.days}')
              : c.days
                    .replaceAll('{n}', '$days')
                    .replaceAll('{rest}', '${y.length - days}'),
          order: 3,
        ),
      ],
    );
  }
}

/// Every day from the week they started in to the end of the year, a
/// column a week: those trained on in orange, and the longest away pale.
class _Calendar extends StatelessWidget {
  final HugedYear year;
  const _Calendar(this.year);

  @override
  Widget build(BuildContext context) => _drawn(
    _CalendarPainter(year, context.tokens),
    _CalendarPainter.width,
    _CalendarPainter.height,
  );
}

class _CalendarPainter extends CustomPainter {
  static const width = 342.0, height = 236.0;
  static const _top = 24.0;

  final HugedYear year;
  final ThemeSpec t;
  const _CalendarPainter(this.year, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final first = year.starts.first;
    final monday = DateTime(
      first.year,
      first.month,
      first.day - (first.weekday - 1),
    );
    final end = DateTime(year.year + 1);
    // Twelve at least: a few weeks aren't drawn as slabs.
    final weeks = math.max(12, (calendarDaysBetween(monday, end) / 7).ceil());
    final across = width / weeks;
    const down = (height - _top - 12) / 7;
    final gap = math.min(2.0, across * 0.2);
    final paint = Paint();
    var month = 0;
    var labelled = -100.0;
    for (var w = 0; w < weeks; w++) {
      for (var d = 0; d < 7; d++) {
        final day = DateTime(monday.year, monday.month, monday.day + w * 7 + d);
        if (day.year != year.year) continue;
        if (day.month != month) {
          month = day.month;
          // Where there's room for it.
          if (w * across - labelled > 34) {
            labelled = w * across;
            _label(canvas, shortDate(day).split(' ').first, labelled);
          }
        }
        final off = year.away;
        paint.color = year.days.contains(day)
            ? t.posters.orange
            : off != null && day.isAfter(off.from) && day.isBefore(off.to)
            ? t.panel
            : t.surfaceHigh;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              w * across,
              _top + d * down,
              across - gap,
              down - gap - 0.5,
            ),
            const Radius.circular(2),
          ),
          paint,
        );
      }
    }
    if (year.away case final off?) {
      double x(DateTime at) => calendarDaysBetween(monday, at) / 7 * across;
      const y = height - 9;
      canvas.drawPath(
        Path()
          ..moveTo(x(off.from) + across, y)
          ..relativeLineTo(0, 8)
          ..lineTo(math.max(x(off.to) - 1, x(off.from) + across), y + 8)
          ..relativeLineTo(0, -8),
        Paint()
          ..color = t.posters.black
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  void _label(Canvas canvas, String text, double x) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: t.bodyFont.style(
          fontSize: t.size.small,
          fontWeight: t.weight.medium,
          color: t.muted,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // The last month's whole word, inside.
    painter.paint(canvas, Offset(math.min(x, width - painter.width), 0));
    painter.dispose();
  }

  @override
  bool shouldRepaint(_CalendarPainter old) => old.year != year;
}

class _Weight extends StatelessWidget {
  final HugedYear year;
  const _Weight(this.year);

  @override
  Widget build(BuildContext context) {
    final pounds = year.sums.volume;
    final thing = Thing.of(pounds)!;
    return _Column(
      above: [
        _Said(copy.huged.weight),
        _Figure(
          volumeFigure(year),
          unit: weightUnitSuffix(year.unit),
          height: 64,
        ),
        _Line(thing.said(pounds)),
      ],
      art: Align(
        alignment: Alignment.bottomCenter,
        child: Rise(3, child: Lifter(thing)),
      ),
    );
  }
}

class _Favourite extends StatelessWidget {
  final HugedYear year;
  const _Favourite(this.year);

  @override
  Widget build(BuildContext context) {
    final c = copy.huged;
    final most = year.sums.mostDone;
    final (n, all) = (most.workouts, year.workouts);
    final missed = all - n;
    return _Column(
      above: [
        _Said(c.favourite.replaceAll('{lifts}', liftsInWords(most.name))),
        _Line(
          n >= all * 0.8
              ? c.favouriteMost
              : c.favouriteSome
                    .replaceAll('{n}', '$n')
                    .replaceAll('{all}', '$all'),
          order: 1,
        ),
      ],
      art: Center(
        child: Rise(
          2,
          child: _drawn(_TallyPainter(n, all, context.tokens), 342, 240),
        ),
      ),
      below: [
        _Figure('$n/$all', height: 92),
        _Line(
          missed == 0
              ? c.favouriteAll
              : missed == 1
              ? c.favouriteOne
              : (n >= all * 0.8 ? c.favouriteFew : c.favouriteRest).replaceAll(
                  '{n}',
                  _small(missed),
                ),
          order: 3,
        ),
      ],
    );
  }

  static const _words = [
    'two',
    'three',
    'four',
    'five',
    'six',
    'seven',
    'eight',
    'nine',
  ];
  static String _small(int n) => n <= 9 ? _words[n - 2] : '$n';
}

/// A little barbell for each of [all] workouts, a dotted line for each past
/// the first [n].
class _TallyPainter extends CustomPainter {
  final int n;
  final int all;
  final ThemeSpec t;
  const _TallyPainter(this.n, this.all, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    var across = 5;
    while ((all / across).ceil() * size.width / across * 0.57 > size.height) {
      across++;
    }
    final scale = size.width / across / 70;
    final rows = (all / across).ceil();
    canvas.translate(0, (size.height - rows * 40 * scale) / 2);
    canvas.scale(scale);
    Paint line(Color color, double width) => Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    final bar = line(t.collarSteel, 4);
    final big = line(t.posters.black, 7);
    final small = line(t.error, 6);
    final dots = line(t.posters.black, 3);
    for (var i = 0; i < all; i++) {
      final at = Offset(i % across * 70 + 7, i ~/ across * 40 + 20);
      void stroke(double x, double up, Paint paint) =>
          canvas.drawLine(at + Offset(x, -up), at + Offset(x, up), paint);
      if (i < n) {
        canvas.drawLine(at, at + const Offset(56, 0), bar);
        stroke(15, 12, big);
        stroke(41, 12, big);
        stroke(6, 7, small);
        stroke(50, 7, small);
      } else {
        for (var x = 0.0; x <= 56; x += 9) {
          canvas.drawCircle(at + Offset(x, 0), 1.5, dots);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_TallyPainter old) => old.n != n || old.all != all;
}

class _Growth extends StatelessWidget {
  final HugedYear year;
  const _Growth(this.year);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.huged;
    final grew = year.sums.grew;
    final lift = liftInWords(grew.from.name);
    String day(YearSet s) =>
        _date(DateTime.fromMillisecondsSinceEpoch(s.atMs.toInt()));
    String reps(YearSet s) =>
        (s.reps == 1 ? c.repsOne : c.reps).replaceAll('{n}', '${s.reps}');
    final (from, to) = (
      _weight(grew.from.weight, year),
      _weight(grew.to.weight, year),
    );
    TextStyle figure(Color color) => t.mono(
      TextStyle(
        fontSize: t.size.title,
        fontWeight: t.weight.medium,
        color: color,
      ),
    );
    return _Column(
      above: [
        _Said(
          (grew.percent >= 20 ? c.grew : c.grewLittle).replaceAll(
            '{lift}',
            lift,
          ),
        ),
        _Figure('+${grew.percent.round()}%', height: 100),
        _Line(
          c.grewFromTo
              .replaceAll('{from_reps}', reps(grew.from))
              .replaceAll('{to_reps}', reps(grew.to))
              .replaceAll('{from_day}', day(grew.from))
              .replaceAll('{to_day}', day(grew.to))
              .replaceAll('{from}', from)
              .replaceAll('{to}', to),
        ),
      ],
      art: Align(
        alignment: Alignment.bottomCenter,
        child: Rise(
          3,
          child: _drawn(
            _ClimbPainter(
              grew.weights,
              t,
              from: TextSpan(text: from, style: figure(t.onPrimary)),
              to: TextSpan(text: to, style: figure(t.posters.yellow)),
            ),
            342,
            300,
          ),
        ),
      ),
      below: [
        _Line(
          _n(grew.newBests, c.bests, c.bestsOne).replaceAll(
            '{joke}',
            isForLegs(grew.from.exercise) ? c.bestsLegs : c.bestsRest,
          ),
          order: 4,
        ),
      ],
    );
  }
}

/// A bar for each session's top set, climbing to the last in yellow.
class _ClimbPainter extends CustomPainter {
  final List<double> weights;
  final ThemeSpec t;
  final TextSpan from;
  final TextSpan to;
  const _ClimbPainter(
    this.weights,
    this.t, {
    required this.from,
    required this.to,
  });

  static const _room = 34.0;

  @override
  void paint(Canvas canvas, Size size) {
    final least = weights.reduce(math.min);
    final most = weights.reduce(math.max);
    // The first about a third of the last: the climb is what is told.
    double top(double w) {
      final up = most == least
          ? 1.0
          : 0.36 + 0.64 * (w - least) / (most - least);
      return size.height - (size.height - _room) * up;
    }

    final across = size.width / weights.length;
    final paint = Paint();
    for (final (i, w) in weights.indexed) {
      paint.color = i == weights.length - 1 ? t.posters.yellow : t.onPrimary;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            i * across,
            top(w),
            (i + 1) * across - across * 0.23,
            size.height,
          ),
          const Radius.circular(3),
        ),
        paint,
      );
    }
    final first = TextPainter(text: from, textDirection: TextDirection.ltr)
      ..layout();
    // Over every bar it reaches across.
    final under = weights.take((first.width / across).ceil() + 1);
    first.paint(
      canvas,
      Offset(0, under.map(top).reduce(math.min) - first.height - 4),
    );
    first.dispose();
    final last = TextPainter(text: to, textDirection: TextDirection.ltr)
      ..layout();
    last.paint(
      canvas,
      Offset(size.width - across * 0.23 - last.width, _room - last.height - 4),
    );
    last.dispose();
  }

  @override
  bool shouldRepaint(_ClimbPainter old) => old.weights != weights;
}

class _Bests extends StatelessWidget {
  final HugedYear year;
  const _Bests(this.year);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.huged;
    final bests = year.sums.bests;
    final heaviest = bests.reduce((a, b) => b.weight > a.weight ? b : a);
    final lightest = bests.reduce((a, b) => b.weight < a.weight ? b : a);
    final line = BorderSide(color: t.posters.black, width: 2);
    return _Column(
      above: [
        _Said(c.heaviest),
        _Line(
          c.heaviestSub.replaceAll('{unit}', weightUnitSuffix(year.unit)),
          order: 1,
        ),
      ],
      art: Center(
        child: Rise(
          1,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                HalfBarbell(weightLb: heaviest.weight, height: 104),
                Container(width: 60, height: 8, color: t.barSteel),
                HalfBarbell(
                  weightLb: heaviest.weight,
                  height: 104,
                  mirrored: true,
                ),
              ],
            ),
          ),
        ),
      ),
      below: [
        Column(
          children: [
            for (final (i, best) in bests.indexed)
              Rise(
                i + 1,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    border: Border(
                      top: line,
                      bottom: i == bests.length - 1 ? line : BorderSide.none,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          best.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: t.size.title,
                            fontWeight: t.weight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${best.reps} × ${formatWeight(best.weight, year.unit)}',
                        style: t.mono(
                          TextStyle(
                            fontSize: t.size.titleLg,
                            fontWeight: t.weight.medium,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        _Line(
          c.heaviestLeast.replaceAll('{lift}', liftInWords(lightest.name)),
          order: bests.length + 1,
        ),
      ],
    );
  }
}

class _Usual extends StatelessWidget {
  final HugedYear year;
  const _Usual(this.year);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.huged;
    final y = year;
    final hour = y.usualHour;
    final by24 = MediaQuery.alwaysUse24HourFormatOf(context);
    String said(int hour) =>
        '${by24 ? hour % 24 : (hour % 12 == 0 ? 12 : hour % 12)}';
    return _Column(
      above: [
        _Said(
          c.when
              .replaceAll('{day}', _weekdays[y.usualDay])
              .replaceAll(
                '{hour}',
                (by24 ? c.whenHour24 : c.whenHour)
                    .replaceAll('{hour}', said(hour))
                    .replaceAll('{half}', hour < 12 ? 'am' : 'pm')
                    // The space that keeps it on one line.
                    .replaceAll(' ', '\u00a0'),
              ),
        ),
        _Line(
          c.whenOf
              .replaceAll('{n}', '${y.hours[hour]}')
              .replaceAll('{all}', '${y.workouts}')
              .replaceAll('{from}', said(hour))
              .replaceAll('{to}', said(hour + 1)),
          order: 1,
        ),
      ],
      art: Center(
        child: Rise(2, child: _drawn(_ClockPainter(hour, t), 210, 210)),
      ),
      below: [
        Rise(
          3,
          child: SizedBox(
            height: 150,
            child: _drawnWide(_WeekPainter(y.weekdays, y.usualDay, t)),
          ),
        ),
        if (_foot(y) case final foot when foot.isNotEmpty)
          _Line(foot, order: 4),
      ],
    );
  }

  static Widget _drawnWide(CustomPainter painter) =>
      CustomPaint(size: Size.infinite, painter: painter);

  /// Their streak, and the day they never come.
  static String _foot(HugedYear y) {
    final c = copy.huged;
    final (:weeks, :times) = y.streak;
    final rarest = y.weekdays.reduce(math.min);
    final day = _weekdays[y.weekdays.lastIndexOf(rarest)];
    return [
      if (weeks > 1) ...[
        c.streak.replaceAll('{n}', '$weeks'),
        if (times == 2)
          c.streakTwice
        else if (times > 2)
          c.streakTimes.replaceAll('{n}', '$times'),
      ],
      // One of a few workouts says nothing of a day.
      if (y.workouts >= 15 && rarest < 2)
        (rarest == 1 ? c.dayOnce : c.dayNever).replaceAll('{day}', day),
    ].join(' ');
  }
}

/// A clock at [hour], the hour after it filled in.
class _ClockPainter extends CustomPainter {
  final int hour;
  final ThemeSpec t;
  const _ClockPainter(this.hour, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.center(Offset.zero);
    final r = size.width / 2 - 7;
    const each = 2 * math.pi / 12;
    final from = hour % 12 * each - math.pi / 2;
    final ink = Paint()
      ..color = t.posters.black
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(middle, r, Paint()..color = t.lightBackdrop);
    canvas.drawArc(
      Rect.fromCircle(center: middle, radius: r),
      from,
      each,
      true,
      Paint()..color = t.posters.orange,
    );
    void line(double angle, double near, double far, double width) {
      final way = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        middle + way * (r * near),
        middle + way * (r * far),
        ink..strokeWidth = width,
      );
    }

    for (var h = 0; h < 12; h++) {
      line(h * each, h % 3 == 0 ? 0.72 : 0.8, 0.86, 5);
    }
    line(-math.pi / 2, 0, 0.66, 8);
    line(from, 0, 0.48, 8);
    canvas.drawCircle(middle, 8, ink);
    canvas.drawCircle(
      middle,
      r,
      Paint()
        ..color = t.posters.black
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );
  }

  @override
  bool shouldRepaint(_ClockPainter old) => old.hour != hour;
}

/// A bar for each weekday, the [usual] one in orange.
class _WeekPainter extends CustomPainter {
  final List<int> days;
  final int usual;
  final ThemeSpec t;
  const _WeekPainter(this.days, this.usual, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final across = (size.width + 8) / 7;
    final most = math.max(1, days.reduce(math.max));
    void word(String text, TextStyle style, double x, double y) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: style.copyWith(color: t.posters.black),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, Offset(x - painter.width / 2, y));
      painter.dispose();
    }

    final name = t.bodyFont.style(
      fontSize: t.size.body,
      fontWeight: t.weight.bold,
    );
    final count = t.mono(
      TextStyle(fontSize: t.size.body, fontWeight: t.weight.medium),
    );
    for (final (i, n) in days.indexed) {
      final x = i * across;
      final tall = (size.height - 54) * n / most;
      final top = size.height - 28 - tall;
      if (n > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, top, across - 8, tall),
            const Radius.circular(4),
          ),
          Paint()..color = i == usual ? t.posters.orange : t.posters.black,
        );
      }
      final middle = x + (across - 8) / 2;
      word('$n', count, middle, top - 25);
      word(_weekdays[i][0], name, middle, size.height - 22);
    }
  }

  @override
  bool shouldRepaint(_WeekPainter old) => old.days != days;
}

class _Yapping extends StatelessWidget {
  final HugedYear year;
  const _Yapping(this.year);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.huged;
    final sums = year.sums;
    final lifting = sums.liftingMs.toInt();
    final not = math.max(0, sums.gymMs.toInt() - lifting);
    final most = math.max(1, math.max(lifting, not));
    final longest = Duration(
      milliseconds: sums.longestRestMs.toInt(),
    ).inMinutes;
    Widget split(String of, int ms, Color color) => Rise(
      3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  of,
                  style: TextStyle(
                    fontSize: t.size.bodyLg,
                    fontWeight: t.weight.bold,
                  ),
                ),
              ),
              Text(
                spanFigure(ms),
                style: t.mono(
                  TextStyle(
                    fontSize: t.size.bodyLg,
                    fontWeight: t.weight.medium,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FractionallySizedBox(
            widthFactor: math.max(0.02, ms / most),
            child: Container(
              height: 26,
              decoration: BoxDecoration(color: color, borderRadius: t.brSm),
            ),
          ),
        ],
      ),
    );
    return _Column(
      above: [
        _Said(c.yapped),
        _Figure(spanFigure(sums.yappedMs.toInt()), height: 80),
        _Line(c.yappedSub),
      ],
      art: const Center(
        child: Rise(
          2,
          child: HugedArt(hugedYapper, Rect.fromLTRB(0, 6, 332, 270)),
        ),
      ),
      below: [
        split(c.lifting, lifting, t.posters.black),
        split(c.notLifting, not, t.onPrimary),
        _Line(
          (longest >= 15 ? c.yapLunch : c.yapLongest)
              .replaceAll('{n}', '$longest')
              .replaceAll(
                '{day}',
                _date(
                  DateTime.fromMillisecondsSinceEpoch(
                    sums.longestRestAtMs.toInt(),
                  ),
                ),
              ),
          order: 4,
        ),
      ],
    );
  }
}

class _Bros extends StatelessWidget {
  final HugedYear year;
  const _Bros(this.year);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.huged;
    final main = year.mainBros;
    final n = main.first.workouts;
    final next = year.bros.skip(1).firstOrNull;
    final once = n == 1;
    final sub = main.length > 2
        ? (once ? c.broTieAllOne : c.broTieAll)
        : main.length == 2
        ? (once ? c.broTieBothOne : c.broTieBoth)
        : once
        ? c.broSubOne
        : next != null && n - next.workouts <= 2
        ? c.broSubClose
        : c.broSub;
    return _Column(
      above: [
        _Said(
          main.length > 1
              ? c.broTie
              : c.bro.replaceAll('{name}', main.single.name),
        ),
        _Line(
          sub
              .replaceAll('{names}', _names([for (final b in main) b.name]))
              .replaceAll('{name}', next?.name ?? '')
              .replaceAll('{n}', '$n'),
          order: 1,
        ),
      ],
      art: Align(
        alignment: Alignment.bottomCenter,
        child: Rise(
          2,
          child: HugedArt(
            main.length > 1 ? hugedTwoBros : hugedOneBro,
            const Rect.fromLTRB(0, 48, 342, 310),
          ),
        ),
      ),
      below: [
        Rise(
          3,
          child: Row(
            children: [
              for (final bro in main.take(2))
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        bro.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: t.size.titleLg,
                          fontWeight: t.weight.heavy,
                        ),
                      ),
                      Text.rich(
                        t.figuresIn(
                          _n(bro.workouts, c.workouts, c.workoutsOne),
                          TextStyle(fontSize: t.size.subtitle),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        _Line(c.broText, order: 4),
      ],
    );
  }
}

class _Plates extends StatelessWidget {
  final HugedYear year;
  final Map<String, LoadedPlate> plates;
  const _Plates(this.year, this.plates);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.huged;
    final shown = shownPlates(year);
    final more = year.achievements.where(_known).length - shown.length;
    final size = shown.length == 1 ? 260.0 : 138.0;
    return _Column(
      above: [
        _Said(shown.length == 1 ? c.platesOne : c.plates),
        _Line(
          more > 0 ? c.platesMore.replaceAll('{n}', '$more') : c.platesSub,
          order: 1,
        ),
      ],
      art: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: 342,
            child: Wrap(
              alignment: WrapAlignment.center,
              runSpacing: 16,
              children: [
                for (final (i, key) in shown.indexed)
                  Rise(
                    i + 1,
                    child: SizedBox(
                      width: shown.length == 1 ? 342 : 171,
                      child: Column(
                        children: [
                          if (plates[key] case final plate?)
                            SpinningPlate(plate, size: size)
                          else
                            AchievementPlate(key, earned: true, size: size),
                          const SizedBox(height: 6),
                          Text(
                            achievementCopy(key)!.$1,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            style: TextStyle(
                              fontSize: t.size.body,
                              fontWeight: t.weight.bold,
                              height: 1.15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// What the year comes to, on a card: what is shared of it. Its weights
/// only when asked for.
class HugedCard extends StatelessWidget {
  final HugedYear year;
  final bool weights;
  const HugedCard(this.year, {super.key, required this.weights});

  /// In from its sides, all but the lines, which run right across.
  static const double _side = 20;
  static Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: _side),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.huged;
    final y = year;
    final sums = y.sums;
    final heaviest = sums.bests.isEmpty
        ? null
        : sums.bests.reduce((a, b) => b.weight > a.weight ? b : a);
    final bros = [for (final b in y.mainBros.take(3)) b.name];
    final rows = [
      (c.rowWorkouts, grouped(y.workouts)),
      (c.rowHours, hoursFigure(sums.gymMs.toInt())),
      if (y.hasFavourite) (c.rowFavourite, sums.mostDone.name),
      if (y.hasGrown)
        (
          c.rowGrew.replaceAll('{lift}', sums.grew.from.name),
          '${sums.grew.percent.round()}%',
        ),
      if (y.streak.weeks > 1)
        (c.rowStreak, c.weeks.replaceAll('{n}', '${y.streak.weeks}')),
      if (y.hasYapped) (c.rowYapped, spanFigure(sums.yappedMs.toInt())),
      if (bros.isNotEmpty)
        (bros.length == 1 ? c.rowBro : c.rowBros, bros.join(', ')),
      if (weights && heaviest != null)
        (
          c.rowBest.replaceAll('{lift}', liftInWords(heaviest.name)),
          '${heaviest.reps} × ${_weight(heaviest.weight, y)}',
        ),
      if (weights && sums.volume > 0)
        (c.rowWeight, '${volumeFigure(y)} ${weightUnitSuffix(y.unit)}'),
    ];
    final plate = shownPlates(y).firstOrNull;
    final title = c.title.replaceAll('{year}', '${y.year}');
    return Container(
      padding: const EdgeInsets.only(top: 18, bottom: 16),
      decoration: BoxDecoration(color: t.panel, borderRadius: t.brLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _inset(
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      y.name.isEmpty
                          ? title
                          : '${c.whose.replaceAll('{name}', y.name)}\n$title',
                      style: TextStyle(
                        fontSize: t.size.headlineLg,
                        fontWeight: t.weight.heavy,
                        height: 1.05,
                        letterSpacing: -0.9,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                if (plate != null)
                  AchievementPlate(plate, earned: true, size: 60),
              ],
            ),
          ),
          const SizedBox(height: 12),
          for (final (of, figure) in rows)
            Container(
              padding: const EdgeInsets.symmetric(
                vertical: 8,
                horizontal: _side,
              ),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: t.hairline)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(of, style: TextStyle(fontSize: t.size.bodyLg)),
                  ),
                  const SizedBox(width: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 176),
                    child: Text.rich(
                      t.figuresIn(
                        figure,
                        TextStyle(
                          fontSize: t.size.bodyLg,
                          fontWeight: t.weight.bold,
                        ),
                      ),
                      textAlign: TextAlign.end,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          Container(height: 1, color: t.hairline),
          const SizedBox(height: 12),
          _inset(
            Jumbled(
              copy.launch.name,
              style: t.wordmark(TextStyle(fontSize: t.size.body)),
            ),
          ),
        ],
      ),
    );
  }
}
