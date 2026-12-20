/// The stickers on paper of their own, beside the receipt: the workout as
/// a boarding pass, and as the label on the back of a packet.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../logic/weight_units.dart';
import '../theme/theme_spec.dart';
import 'receipt_sticker.dart';
import 'share_workout.dart';
import 'split_stickers.dart';
import 'sticker_words.dart';
import 'sticker_wordmark.dart';

/// A boarding pass: from the first lift to the last, and what was carried.
class BoardingPassSticker extends StatelessWidget {
  final ShareWorkout w;
  final bool weights;
  const BoardingPassSticker(this.w, this.weights, {super.key});

  static const _stub = 112.0;

  static String _code(String name) {
    final letters = name.replaceAll(RegExp('[^A-Za-z]'), '').toUpperCase();
    return letters.length <= 3 ? letters : letters.substring(0, 3);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.share;
    final lifts = [...w.lifts]..sort((a, b) => a.fromMs.compareTo(b.fromMs));
    // One lift: from its warm-up.
    final from = lifts.length > 1 ? exerciseLabel(lifts.first) : c.passWarmup;
    final to = lifts.isEmpty ? shareTitle(w) : exerciseLabel(lifts.last);

    Widget field(String label, String value, {bool end = false}) => Column(
      crossAxisAlignment: end
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: t.size.caption, color: t.muted),
        ),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.mono(
            TextStyle(
              fontSize: t.size.body,
              fontWeight: t.weight.bold,
              color: t.text,
            ),
          ),
        ),
      ],
    );

    Widget place(String name, {bool end = false}) => Expanded(
      child: Column(
        crossAxisAlignment: end
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Text(
            _code(name),
            style: TextStyle(
              fontSize: t.size.displayLg,
              height: 1,
              letterSpacing: -1,
              fontWeight: t.weight.bold,
              color: t.text,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: t.size.small, color: t.muted),
          ),
        ],
      ),
    );

    return PhysicalShape(
      clipper: const _PassShape(_stub),
      color: t.panel,
      shadowColor: t.scrim,
      elevation: 8,
      child: SizedBox(
        width: 312,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: t.primary,
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
              child: Row(
                children: [
                  wobblyWordmark(
                    t.wordmark(
                      TextStyle(fontSize: t.size.body, color: t.onPrimary),
                    ),
                    card: 21,
                  ),
                  const Spacer(),
                  Text(
                    c.boarding,
                    style: TextStyle(
                      fontSize: t.size.small,
                      fontWeight: t.weight.bold,
                      color: t.onPrimary,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      place(from),
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: CustomPaint(
                          size: const Size(70, 18),
                          painter: _Flight(line: t.outline, bar: t.primary),
                        ),
                      ),
                      place(to, end: true),
                    ],
                  ),
                  const SizedBox(height: 18),
                  field(c.passFlight, shareTitle(w)),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(child: field(c.passDate, shareDay(w.startedAt))),
                      Flexible(
                        child: field(
                          c.passBoards,
                          MaterialLocalizations.of(context).formatTimeOfDay(
                            TimeOfDay.fromDateTime(w.startedAt),
                          ),
                        ),
                      ),
                      Flexible(child: field(c.time, timeFigure(w), end: true)),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(
              height: _stub,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Dashes(t.outline, gap: 0),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(child: field(c.sets, '${w.sets}')),
                        Flexible(child: field(c.reps, '${w.reps}')),
                        if (weights && w.volumeLb > 0)
                          Flexible(
                            flex: 2,
                            child: field(
                              c.passBaggage,
                              '${volumeFigure(w)} ${unitSuffix(w.unit)}',
                              end: true,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: SizedBox(
                      height: 36,
                      width: double.infinity,
                      child: CustomPaint(painter: Barcode(w.id, t.text)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The way there, dotted, a loaded bar flying it.
class _Flight extends CustomPainter {
  final Color line;
  final Color bar;
  _Flight({required this.line, required this.bar});

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final mid = size.width / 2;
    final dot = Paint()..color = line;
    for (var x = 4.0; x < size.width - 2; x += 6) {
      if ((x - mid).abs() > 19) canvas.drawCircle(Offset(x, y), 1.1, dot);
    }
    final p = Paint()..color = bar;
    void plate(double dx, double w, double h) => canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(mid + dx, y), width: w, height: h),
        const Radius.circular(1),
      ),
      p,
    );
    plate(0, 32, 2.4);
    for (final side in [-1, 1]) {
      plate(side * 8.0, 4, 18);
      plate(side * 12.5, 3, 12);
    }
  }

  @override
  bool shouldRepaint(_Flight old) => old.line != line || old.bar != bar;
}

/// Rounded, a bite out of each side where the stub tears off.
class _PassShape extends CustomClipper<Path> {
  final double stub;
  const _PassShape(this.stub);

  @override
  Path getClip(Size size) {
    final y = size.height - stub;
    Path bite(double x) =>
        Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: 9));
    return Path.combine(
      PathOperation.difference,
      Path()..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)),
      ),
      Path.combine(PathOperation.union, bite(0), bite(size.width)),
    );
  }

  @override
  bool shouldReclip(_PassShape old) => old.stub != stub;
}

/// The label on the back of the packet: what's in a workout.
class FactsSticker extends StatelessWidget {
  final ShareWorkout w;
  final bool weights;
  const FactsSticker(this.w, this.weights, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.share;
    final ink = t.text;
    final body = TextStyle(fontSize: t.size.small, height: 1.3, color: ink);
    final bold = body.copyWith(fontWeight: t.weight.bold);
    final byWeight = weights && w.volumeLb > 0;
    const shown = 6;

    Widget rule(double h) => Container(height: h, color: ink);
    Widget row(
      String name,
      String amount,
      String share, {
      bool strong = true,
    }) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: name, style: strong ? bold : body),
                  TextSpan(text: '  $amount'),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: body,
            ),
          ),
          const SizedBox(width: 8),
          Text(share, style: bold),
        ],
      ),
    );
    List<Widget> ruled(List<Widget> rows) => [
      for (final (n, r) in rows.indexed) ...[if (n > 0) rule(0.75), r],
    ];
    int percent(num part, num all) => all <= 0 ? 0 : (part * 100 / all).round();

    return Container(
      width: 288,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: t.lightBackdrop,
        border: Border.all(color: ink, width: 2),
        boxShadow: [BoxShadow(color: t.scrim, blurRadius: 18)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // As wide as the label, whatever it says.
          FittedBox(
            child: Text(
              c.facts,
              style: TextStyle(
                fontSize: t.size.displayLg,
                height: 1.1,
                letterSpacing: -1,
                fontWeight: t.weight.bold,
                color: ink,
              ),
            ),
          ),
          rule(0.75),
          const SizedBox(height: 4),
          Text('${w.sets} ${c.factsServings}', style: body),
          Row(
            children: [
              Text('${c.factsServing}  ', style: bold),
              Expanded(
                child: Text(
                  '1 ${shareTitle(w)}',
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          rule(10),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(c.factsAmount, style: bold),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  byWeight ? c.volume : c.reps,
                  style: bold.copyWith(fontSize: t.size.headline, height: 1.1),
                ),
              ),
              Text(
                byWeight
                    ? '${volumeFigure(w)} ${unitSuffix(w.unit)}'
                    : '${w.reps}',
                style: bold.copyWith(fontSize: t.size.headline, height: 1.1),
              ),
            ],
          ),
          const SizedBox(height: 3),
          rule(5),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text(
              c.factsShare,
              textAlign: TextAlign.right,
              style: bold.copyWith(fontSize: t.size.caption),
            ),
          ),
          rule(0.75),
          ...ruled([
            for (final l in w.lifts.take(shown))
              row(
                l.name,
                byWeight
                    ? '${grouped(displayWeightFromPounds(l.volumeLb, w.unit).round())} ${unitSuffix(w.unit)}'
                    : '${l.reps}',
                byWeight
                    ? '${percent(l.volumeLb, w.volumeLb)}%'
                    : '${percent(l.reps, w.reps)}%',
              ),
          ]),
          rule(10),
          ...ruled([
            if (w.hasSplit)
              for (final (label, ms, _) in splitParts(t, w))
                row(
                  label,
                  spanText(ms),
                  '${sharePercent(ms, w)}%',
                  strong: false,
                ),
            row(c.factsExcuses, '0g', '0%', strong: false),
          ]),
          rule(5),
          const SizedBox(height: 6),
          Text(
            c.factsNote,
            style: body.copyWith(fontSize: t.size.caption, height: 1.25),
          ),
          const SizedBox(height: 8),
          Center(
            child: wobblyWordmark(
              t.wordmark(TextStyle(fontSize: t.size.subtitle, color: ink)),
              card: 22,
            ),
          ),
        ],
      ),
    );
  }
}
