/// The share cards: a finished workout drawn as a 9:16 picture for a story,
/// each in the app's own type and colours. Every card is laid out on one
/// [ShareCard.size] canvas and saved at three times it (1080 × 1920).
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart';
import '../logic/plate_calculator.dart';
import '../logic/session_state.dart';
import '../logic/weight_units.dart';
import '../theme/theme_spec.dart';
import '../widgets/plate_visualization.dart';
import 'share_workout.dart';

/// The kinds of card, in the order the page offers them.
enum ShareTemplate { poster, receipt, sticker, numbers, muscles, together }

extension ShareTemplateName on ShareTemplate {
  String get label => switch (this) {
    ShareTemplate.poster => copy.share.poster,
    ShareTemplate.receipt => copy.share.receipt,
    ShareTemplate.sticker => copy.share.sticker,
    ShareTemplate.numbers => copy.share.numbers,
    ShareTemplate.muscles => copy.share.muscles,
    ShareTemplate.together => copy.share.together,
  };
}

/// The templates [w] has something for, best first: a session with
/// friends leads with Together, one with a new best with the poster.
List<ShareTemplate> templatesFor(ShareWorkout w) => [
  if (w.friends.isNotEmpty) ShareTemplate.together,
  ShareTemplate.poster,
  ShareTemplate.sticker,
  ShareTemplate.receipt,
  ShareTemplate.numbers,
  if (w.muscles.isNotEmpty) ShareTemplate.muscles,
];

/// What the person chose about the picture beside the template.
class ShareLook {
  /// Weights and volume on the card; off, it counts sets and reps.
  final bool weights;

  /// The sticker's backdrop; none is see-through.
  final File? photo;

  /// Plate colours, as the app draws them.
  final Color Function(double plate) plateColor;

  const ShareLook({
    required this.weights,
    required this.plateColor,
    this.photo,
  });
}

class ShareCard extends StatelessWidget {
  /// The canvas every card is laid out on.
  static const size = Size(360, 640);

  final ShareTemplate template;
  final ShareWorkout workout;
  final ShareLook look;

  const ShareCard({
    super.key,
    required this.template,
    required this.workout,
    required this.look,
  });

  @override
  Widget build(BuildContext context) {
    final card = switch (template) {
      ShareTemplate.poster => _Poster(workout, look),
      ShareTemplate.receipt => _Receipt(workout, look),
      ShareTemplate.sticker => _Sticker(workout, look),
      ShareTemplate.numbers => _Numbers(workout, look),
      ShareTemplate.muscles => _Muscles(workout, look),
      ShareTemplate.together => _Together(workout, look),
    };
    return SizedBox.fromSize(
      size: size,
      // The phone's text size setting is for reading the app, not for a
      // picture: the cards are laid out at their own size.
      // Its own Material: the theme's text style under every card, whatever
      // it is drawn inside.
      child: MediaQuery.withNoTextScaling(
        child: Material(type: MaterialType.transparency, child: card),
      ),
    );
  }
}

// ─── Words and figures every card uses ────────────────────────────────

String _weight(double lb, WeightUnit unit) => formatWeight(lb, unit);
String _unit(WeightUnit unit) => weightUnitSuffix(unit);
String _volume(ShareWorkout w) =>
    '${_grouped(displayWeightFromPounds(w.volumeLb, w.unit).round())} ${_unit(w.unit)}';
String _time(ShareWorkout w) => formatDurationSummary(w.durationMs ~/ 1000);

/// 7350 → "7,350".
String _grouped(int n) {
  final s = n.abs().toString();
  final out = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
    out.write(s[i]);
  }
  return out.toString();
}

/// "Mon 7 Dec".
String _date(DateTime d) {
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

String _subtitle(ShareWorkout w) {
  final parts = [_date(w.startedAt), _time(w)];
  if (w.friends.isNotEmpty) {
    parts.add(copy.share.withNames.replaceAll('{names}', _names(w.friends)));
  }
  return parts.join(' · ');
}

String _title(ShareWorkout w) =>
    w.name.isNotEmpty ? w.name : copy.summary.title;

/// The wordmark, small, in [color].
Widget _mark(BuildContext context, Color color) {
  final t = context.tokens;
  return Text(
    'SCHLIFT',
    style: t.wordmark(TextStyle(fontSize: t.size.small, color: color)),
  );
}

/// A figure as big as its box lets it be.
Widget _big(BuildContext context, String text, Color color, {double? box}) {
  final t = context.tokens;
  return SizedBox(
    height: box,
    child: FittedBox(
      fit: BoxFit.contain,
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        style: t.mono(
          TextStyle(
            fontSize: t.size.giant,
            fontWeight: t.weight.medium,
            color: color,
            height: 1,
          ),
        ),
      ),
    ),
  );
}

/// A label over its figure.
class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color ink;
  final Color quiet;
  final List<Shadow>? shadows;

  const _Stat(
    this.label,
    this.value, {
    required this.ink,
    required this.quiet,
    this.shadows,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: t.size.small,
            color: quiet,
            shadows: shadows,
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: t.mono(
              TextStyle(
                fontSize: t.size.titleLg,
                fontWeight: t.weight.medium,
                color: ink,
                shadows: shadows,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The heart rate as one line across its box.
class _HeartLine extends CustomPainter {
  final List<int> bpm;
  final Color color;
  final double width;

  _HeartLine(this.bpm, this.color, {this.width = 3});

  @override
  void paint(Canvas canvas, Size size) {
    if (bpm.length < 2) return;
    // Down to a point every few pixels, so the line reads as a shape.
    final n = math.min(bpm.length, (size.width / 4).floor().clamp(2, 400));
    final points = [
      for (var i = 0; i < n; i++) bpm[(i * (bpm.length - 1) / (n - 1)).round()],
    ];
    final lo = points.reduce(math.min).toDouble();
    final hi = points.reduce(math.max).toDouble();
    final span = math.max(hi - lo, 10);
    final path = Path();
    for (var i = 0; i < n; i++) {
      final x = size.width * i / (n - 1);
      final y = size.height - (points[i] - lo) / span * size.height;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_HeartLine old) => old.bpm != bpm || old.color != color;
}

// ─── Best set: one number, huge, over the bar it took ─────────────────

class _Poster extends StatelessWidget {
  final ShareWorkout w;
  final ShareLook look;
  const _Poster(this.w, this.look);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final h = w.highlight;
    final String kicker, figure, unit;
    if (h == null) {
      kicker = copy.share.volume;
      figure = look.weights
          ? _grouped(displayWeightFromPounds(w.volumeLb, w.unit).round())
          : '${w.sets}';
      unit = look.weights ? _unit(w.unit) : copy.share.setsUnit;
    } else if (!look.weights) {
      // No weights: the lift's reps, all of them.
      kicker = h.lift.name;
      figure = '${h.lift.reps}';
      unit = copy.share.reps;
    } else {
      kicker =
          '${h.record ? copy.share.record : copy.share.topSet} · ${h.lift.name}';
      figure = _weight(h.lift.topWeightLb, w.unit);
      unit = '${_unit(w.unit)} × ${h.lift.topReps}';
    }
    final display = h == null
        ? 0.0
        : displayWeightFromPounds(h.lift.topWeightLb, w.unit);
    final plates = h != null && h.lift.barbell && look.weights
        ? calcPlatesPerSide(display, w.unit)
        : const <double>[];
    return ColoredBox(
      color: t.background,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 32, 28, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _mark(context, t.text),
            const SizedBox(height: 56),
            Text(
              kicker,
              maxLines: 2,
              style: TextStyle(
                fontSize: t.size.title,
                fontWeight: t.weight.bold,
                color: h?.record ?? false ? t.primary : t.text,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 10),
            _big(context, figure, t.text, box: 170),
            Text.rich(
              t.figuresIn(
                unit,
                TextStyle(fontSize: t.size.headline, color: t.text),
              ),
            ),
            const Spacer(),
            if (plates.isNotEmpty)
              SizedBox(
                height: 120,
                width: double.infinity,
                child: FittedBox(
                  child: BigBarbell(
                    plates: plates,
                    colorOf: look.plateColor,
                    heaviest: standardPlates(w.unit).first,
                  ),
                ),
              ),
            const Spacer(),
            Divider(color: t.text, thickness: 1.5, height: 24),
            Text(
              _title(w),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: t.size.subtitle,
                fontWeight: t.weight.bold,
                color: t.text,
              ),
            ),
            Text.rich(
              t.figuresIn(
                _subtitle(w),
                TextStyle(fontSize: t.size.body, color: t.muted),
              ),
              maxLines: 2,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Receipt: the workout rung up, line by line ───────────────────────

class _Receipt extends StatelessWidget {
  final ShareWorkout w;
  final ShareLook look;
  const _Receipt(this.w, this.look);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final ink = t.text;
    final style = TextStyle(fontSize: t.size.body, color: ink, height: 1.35);
    final quiet = style.copyWith(color: t.muted, fontSize: t.size.small);
    const shown = 6;
    Widget line(String left, String right, {bool strong = false}) {
      final s = strong
          ? style.copyWith(fontWeight: t.weight.bold, fontSize: t.size.subtitle)
          : style;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              left,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: s,
            ),
          ),
          const SizedBox(width: 12),
          Text(right, style: t.mono(s)),
        ],
      );
    }

    final avg = w.avgBpm;
    final h = w.highlight;
    return ColoredBox(
      color: t.primary,
      child: Center(
        child: Transform.rotate(
          angle: -0.035,
          child: Container(
            width: 300,
            decoration: BoxDecoration(
              boxShadow: [BoxShadow(color: t.scrim, blurRadius: 24)],
            ),
            child: ClipPath(
              clipper: _TornEdge(),
              child: ColoredBox(
                color: t.panel,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 30),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'SCHLIFT',
                        style: t.wordmark(
                          TextStyle(fontSize: t.size.titleLg, color: ink),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _title(w),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style.copyWith(fontWeight: t.weight.bold),
                      ),
                      Text.rich(
                        t.figuresIn(_subtitle(w), quiet),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                      ),
                      _Dashes(ink),
                      for (final l in w.lifts.take(shown)) ...[
                        line(
                          l.name,
                          look.weights
                              ? _grouped(
                                  displayWeightFromPounds(
                                    l.volumeLb,
                                    w.unit,
                                  ).round(),
                                )
                              : '${l.reps}',
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text.rich(
                            t.figuresIn(
                              look.weights && l.topWeightLb > 0
                                  ? '${l.sets} × ${l.topReps} @ ${_weight(l.topWeightLb, w.unit)}'
                                  : '${l.sets} × ${l.topReps}',
                              quiet,
                            ),
                          ),
                        ),
                      ],
                      if (w.lifts.length > shown)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text.rich(
                            t.figuresIn('+ ${w.lifts.length - shown}', quiet),
                          ),
                        ),
                      _Dashes(ink),
                      if (look.weights)
                        line(
                          '${copy.share.total} ${_unit(w.unit)}',
                          _grouped(
                            displayWeightFromPounds(w.volumeLb, w.unit).round(),
                          ),
                          strong: true,
                        )
                      else
                        line(copy.share.reps, '${w.reps}', strong: true),
                      line(copy.share.sets, '${w.sets}'),
                      line(copy.share.time, _time(w)),
                      if (avg != null) line(copy.share.avgHr, '$avg'),
                      if (h != null && h.record)
                        line(
                          '${copy.share.record} · ${h.lift.name}',
                          look.weights
                              ? '${_weight(h.lift.topWeightLb, w.unit)}×${h.lift.topReps}'
                              : '${h.lift.topReps} ${copy.share.repsUnit}',
                        ),
                      _Dashes(ink),
                      Text(copy.share.thanks, style: quiet),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 40,
                        width: double.infinity,
                        child: CustomPaint(painter: _Barcode(w.id, ink)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Dashes extends StatelessWidget {
  final Color color;
  const _Dashes(this.color);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: SizedBox(
      height: 1.5,
      width: double.infinity,
      child: CustomPaint(painter: _DashPainter(color)),
    ),
  );
}

class _DashPainter extends CustomPainter {
  final Color color;
  _DashPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height;
    for (var x = 0.0; x < size.width; x += 7) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset(math.min(x + 4, size.width), size.height / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// Bars from the workout's id: each workout its own, the same every time.
class _Barcode extends CustomPainter {
  final String seed;
  final Color color;
  _Barcode(this.seed, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    var s = seed.codeUnits.fold(7, (a, c) => (a * 31 + c) & 0x7fffffff) | 1;
    int next() => s = (s * 16807) % 2147483647;
    final paint = Paint()..color = color;
    var x = 0.0;
    while (x < size.width) {
      final w = 1.0 + next() % 3;
      if (next() % 3 != 0) {
        canvas.drawRect(Rect.fromLTWH(x, 0, w, size.height), paint);
      }
      x += w + 1 + next() % 2;
    }
  }

  @override
  bool shouldRepaint(_Barcode old) => old.seed != seed || old.color != color;
}

/// Paper torn off the till: a zigzag along the bottom.
class _TornEdge extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    const tooth = 8.0;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - tooth);
    var x = size.width;
    var down = true;
    while (x > 0) {
      x = math.max(0, x - tooth);
      path.lineTo(x, down ? size.height : size.height - tooth);
      down = !down;
    }
    return path..close();
  }

  @override
  bool shouldReclip(_TornEdge old) => false;
}

// ─── Sticker: the figures alone, over the person's own photo ──────────

class _Sticker extends StatelessWidget {
  final ShareWorkout w;
  final ShareLook look;
  const _Sticker(this.w, this.look);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final ink = t.onPrimary;
    final shade = [Shadow(color: t.scrim, blurRadius: 12)];
    final h = w.highlight;
    final avg = w.avgBpm;
    final photo = look.photo;
    final stats = [
      if (look.weights)
        (copy.share.volume, _volume(w))
      else
        (copy.share.sets, '${w.sets}'),
      (copy.share.time, _time(w)),
      if (avg != null)
        (copy.share.avgBpm, '$avg')
      else
        (copy.share.reps, '${w.reps}'),
    ];
    return Stack(
      fit: StackFit.expand,
      children: [
        if (photo != null) ...[
          Image.file(photo, fit: BoxFit.cover),
          // Dark enough behind the figures to read on any photo.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [t.scrim.withValues(alpha: 0), t.scrim],
                stops: const [0.35, 1],
              ),
            ),
          ),
        ],
        Positioned(
          left: 28,
          right: 28,
          bottom: 56,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SCHLIFT',
                style: t.wordmark(
                  TextStyle(fontSize: t.size.small, color: ink, shadows: shade),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _title(w),
                maxLines: 2,
                style: TextStyle(
                  fontSize: t.size.headlineLg,
                  fontWeight: t.weight.heavy,
                  color: ink,
                  height: 1.05,
                  shadows: shade,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (label, value) in stats)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: _Stat(
                          label,
                          value,
                          ink: ink,
                          quiet: ink,
                          shadows: shade,
                        ),
                      ),
                    ),
                ],
              ),
              if (h != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: t.primary,
                    borderRadius: t.brSm,
                  ),
                  child: Text.rich(
                    t.figuresIn(
                      look.weights
                          ? '${h.record ? copy.share.record : copy.share.topSet} · ${h.lift.name} ${_weight(h.lift.topWeightLb, w.unit)} × ${h.lift.topReps}'
                          : '${h.record ? copy.share.record : copy.share.topSet} · ${h.lift.name}',
                      TextStyle(
                        fontSize: t.size.body,
                        fontWeight: t.weight.bold,
                        color: t.onPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ─── Numbers: the session's totals, stacked big ───────────────────────

class _Numbers extends StatelessWidget {
  final ShareWorkout w;
  final ShareLook look;
  const _Numbers(this.w, this.look);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final ink = t.background;
    final quiet = t.hint;
    final avg = w.avgBpm;
    final max = w.maxBpm;
    Widget row(String label, String figure, String unit) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: t.size.body, color: quiet),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(child: _big(context, figure, ink, box: 50)),
              const SizedBox(width: 8),
              Text(
                unit,
                style: t.mono(TextStyle(fontSize: t.size.title, color: quiet)),
              ),
            ],
          ),
        ],
      ),
    );
    final minutes = w.durationMs ~/ 60000;
    return ColoredBox(
      color: t.text,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 32, 28, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _mark(context, quiet),
            const SizedBox(height: 18),
            Text(
              _title(w),
              maxLines: 2,
              style: TextStyle(
                fontSize: t.size.headline,
                fontWeight: t.weight.heavy,
                color: ink,
                height: 1.05,
              ),
            ),
            Text.rich(
              t.figuresIn(
                _subtitle(w),
                TextStyle(fontSize: t.size.body, color: quiet),
              ),
              maxLines: 2,
            ),
            const Spacer(),
            row(copy.share.time, '$minutes', 'min'),
            if (look.weights)
              row(
                copy.share.volume,
                _grouped(displayWeightFromPounds(w.volumeLb, w.unit).round()),
                _unit(w.unit),
              )
            else
              row(copy.share.reps, '${w.reps}', ''),
            row(copy.share.sets, '${w.sets}', ''),
            if (w.kcal > 0) row(copy.share.kcal, '${w.kcal.round()}', ''),
            const Spacer(),
            if (w.bpm.length > 1) ...[
              Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      t.figuresIn(
                        '${copy.share.avgHr} $avg · ${copy.share.maxHr} $max',
                        TextStyle(fontSize: t.size.body, color: quiet),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 56,
                width: double.infinity,
                child: CustomPaint(painter: _HeartLine(w.bpm, t.heart)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─── Muscles: what got trained, in the home screen's bars ─────────────

class _Muscles extends StatelessWidget {
  final ShareWorkout w;
  final ShareLook look;
  const _Muscles(this.w, this.look);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final shown = w.muscles.take(9).toList();
    final most = shown.isEmpty ? 1.0 : shown.first.$2;
    String sets(double s) => s % 1 == 0 ? '${s.toInt()}' : s.toStringAsFixed(1);
    return ColoredBox(
      color: t.panel,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 32, 28, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _mark(context, t.text),
            const SizedBox(height: 18),
            Text(
              copy.share.musclesWorked,
              style: TextStyle(
                fontSize: t.size.headlineLg,
                fontWeight: t.weight.heavy,
                color: t.text,
                height: 1.05,
              ),
            ),
            Text(
              _title(w),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: t.size.bodyLg, color: t.muted),
            ),
            const Spacer(),
            for (final (name, s) in shown)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: t.size.subtitle,
                              fontWeight: t.weight.bold,
                              color: t.text,
                            ),
                          ),
                        ),
                        Text.rich(
                          t.figuresIn(
                            '${sets(s)} ${copy.share.setsUnit}',
                            TextStyle(fontSize: t.size.body, color: t.muted),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: t.brXs,
                      child: SizedBox(
                        height: 8,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ColoredBox(color: t.surfaceHigh),
                            FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: (s / most).clamp(0.04, 1.0),
                              child: ColoredBox(color: t.primary),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const Spacer(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _Stat(
                    copy.share.sets,
                    '${w.sets}',
                    ink: t.text,
                    quiet: t.muted,
                  ),
                ),
                Expanded(
                  child: _Stat(
                    copy.share.time,
                    _time(w),
                    ink: t.text,
                    quiet: t.muted,
                  ),
                ),
                Expanded(
                  child: look.weights
                      ? _Stat(
                          copy.share.volume,
                          _volume(w),
                          ink: t.text,
                          quiet: t.muted,
                        )
                      : _Stat(
                          copy.share.reps,
                          '${w.reps}',
                          ink: t.text,
                          quiet: t.muted,
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Together: who you trained with, loud ─────────────────────────────

class _Together extends StatelessWidget {
  final ShareWorkout w;
  final ShareLook look;
  const _Together(this.w, this.look);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final names = w.friends.take(4).toList();
    return Column(
      children: [
        Expanded(
          flex: 11,
          child: ColoredBox(
            color: t.primary,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 32, 28, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _mark(context, t.onPrimary),
                  const Spacer(),
                  Text(
                    copy.share.together,
                    style: TextStyle(
                      fontSize: t.size.title,
                      fontWeight: t.weight.bold,
                      color: t.onPrimary,
                    ),
                  ),
                  for (final name in names)
                    SizedBox(
                      height: names.length > 2 ? 56 : 84,
                      width: double.infinity,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          name,
                          style: TextStyle(
                            fontSize: t.size.giant * 1.4,
                            fontWeight: t.weight.heavy,
                            color: t.onPrimary,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          flex: 9,
          child: ColoredBox(
            color: t.panel,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 28, 28, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _title(w),
                    maxLines: 2,
                    style: TextStyle(
                      fontSize: t.size.headline,
                      fontWeight: t.weight.heavy,
                      color: t.text,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text.rich(
                    t.figuresIn(
                      '${_date(w.startedAt)} · ${_time(w)}',
                      TextStyle(fontSize: t.size.body, color: t.muted),
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: look.weights
                            ? _Stat(
                                copy.share.volume,
                                _volume(w),
                                ink: t.text,
                                quiet: t.muted,
                              )
                            : _Stat(
                                copy.share.reps,
                                '${w.reps}',
                                ink: t.text,
                                quiet: t.muted,
                              ),
                      ),
                      Expanded(
                        child: _Stat(
                          copy.share.sets,
                          '${w.sets}',
                          ink: t.text,
                          quiet: t.muted,
                        ),
                      ),
                    ],
                  ),
                  if (w.bpm.length > 1) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 48,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _HeartLine(w.bpm, t.heart, width: 2.5),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
