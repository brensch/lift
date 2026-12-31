/// The body, front and back, each muscle filled in orange as far as its
/// week's sets have come toward the top of its band, and striped while it
/// is still recovering: the guides' character, drawn as a muscle chart
/// ([bodyLines], in the text's colour over the fills), its regions traced
/// from it ([bodyRegions]); or the women's chart ([femaleLines],
/// [femaleRegions]), with the same muscles. All of it is shapes, painted in
/// the same frame and sharp at any size. A muscle it doesn't draw isn't
/// shown.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../theme/theme_spec.dart';
import 'body_regions.dart';
import 'body_regions_female.dart';

/// One muscle chart: its width over its height, each muscle's outlines by
/// key (the silhouette's under `''`), and the ink drawn over them.
class BodyChart {
  final double aspect;
  final Map<String, List<List<double>>> regions;
  final List<List<double>> lines;

  /// Where the person's emoji goes: a square well taller than the
  /// front head, on its middle, as fractions of the chart's width and
  /// height; measured from the silhouette by tools/body_map/face.py.
  final Rect face;

  const BodyChart._(this.aspect, this.regions, this.lines, this.face);

  static const male = BodyChart._(
    bodyAspect,
    bodyRegions,
    bodyLines,
    Rect.fromLTRB(0.080, -0.045, 0.396, 0.197),
  );
  static const female = BodyChart._(
    femaleAspect,
    femaleRegions,
    femaleLines,
    Rect.fromLTRB(0.077, -0.045, 0.398, 0.177),
  );

  /// The chart for an account's figure ("m" or "f"; the men's for any
  /// other).
  static BodyChart of(String figure) => figure == 'f' ? female : male;

  /// The front is the chart's left half, the back its right.
  static const frontShare = 0.5;
}

class BodyFigure extends StatelessWidget {
  final List<MuscleVolume> volume;
  final List<MuscleRecoveryStatus> recovery;

  /// Whose body: "m" or "f" (the account's `BodyFigureConfig`).
  final String figure;

  /// A muscle picked out: drawn full, the others left blank.
  final String? focus;

  /// The front alone, without the back beside it.
  final bool frontOnly;

  /// Drawn over the front's head, well bigger than it: the person's
  /// own emoji. None when empty.
  final String face;

  const BodyFigure({
    super.key,
    required this.volume,
    required this.recovery,
    this.figure = 'm',
    this.focus,
    this.frontOnly = false,
    this.face = '',
  });

  /// How full a muscle's orange is, 0 to 1: its week's sets against the
  /// top of its band, a little showing for any at all.
  static double level(MuscleVolume v) {
    if (v.completedSets7d <= 0 || v.targetHigh <= 0) return 0;
    final share = v.completedSets7d / v.targetHigh;
    return (0.15 + 0.85 * share).clamp(0.0, 1.0);
  }

  /// The outlines a muscle group is drawn on: its own, or the ones of the
  /// muscle it is a piece of.
  static String drawnOn(String key) => switch (key) {
    'front_delts' || 'side_delts' => 'shoulders',
    'lower_back' => 'back',
    _ => key,
  };

  /// How full each outline is: of groups on the same one, the fullest.
  static Map<String, double> levels(List<MuscleVolume> volume) {
    final out = <String, double>{};
    for (final v in volume) {
      out.update(
        drawnOn(v.key),
        (most) => math.max(most, level(v)),
        ifAbsent: () => level(v),
      );
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final chart = BodyChart.of(figure);
    final share = frontOnly ? BodyChart.frontShare : 1.0;
    return AspectRatio(
      aspectRatio: chart.aspect * share,
      child: CustomPaint(
        painter: _BodyPainter(
          chart: chart,
          share: share,
          focus: focus == null ? null : drawnOn(focus!),
          face: face,
          levels: levels(volume),
          recovering: {
            for (final r in recovery)
              if (!r.recovered) drawnOn(r.key),
          },
          body: t.surfaceHigh,
          fill: t.primary,
          ink: t.text,
        ),
      ),
    );
  }
}

class _BodyPainter extends CustomPainter {
  final BodyChart chart;

  /// How much of the chart's width shows, from its left: 1 for all of it,
  /// [BodyChart.frontShare] for the front alone.
  final double share;
  final String? focus;
  final String face;
  final Map<String, double> levels;
  final Set<String> recovering;
  final Color body;
  final Color fill;
  final Color ink;

  _BodyPainter({
    required this.chart,
    required this.share,
    required this.focus,
    required this.face,
    required this.levels,
    required this.recovering,
    required this.body,
    required this.fill,
    required this.ink,
  });

  /// Each region's path at the last chart and size painted: the same
  /// figure is painted again at its size whenever its colours change.
  static (BodyChart, Size)? _pathsFor;
  static final _paths = <String, Path>{};

  static Path? _lines;

  Path _pathOf(String key, Size size) {
    _sized(size);
    return _paths.putIfAbsent(
      key,
      () => _path(chart.regions[key] ?? const [], size),
    );
  }

  Path _linesOf(Size size) {
    _sized(size);
    return _lines ??= _path(chart.lines, size);
  }

  void _sized(Size size) {
    if (_pathsFor == (chart, size)) return;
    _paths.clear();
    _lines = null;
    _pathsFor = (chart, size);
  }

  static Path _path(List<List<double>> outlines, Size size) {
    final path = Path()..fillType = PathFillType.evenOdd;
    for (final o in outlines) {
      for (var i = 0; i + 1 < o.length; i += 2) {
        final p = Offset(o[i] * size.width, o[i + 1] * size.height);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size shown) {
    // The whole chart at the scale shown, cut at the side to the part that
    // shows; the face may reach above the top.
    final size = Size(shown.width / share, shown.height);
    if (share < 1) {
      canvas.clipRect(
        Rect.fromLTRB(0, -shown.height, shown.width, shown.height),
      );
    }
    final unit = size.width / 300;
    canvas.drawPath(_pathOf('', size), Paint()..color = body);
    for (final key in chart.regions.keys) {
      if (key.isEmpty) continue;
      // With a muscle picked out, it alone shows, as full as can be.
      if (focus != null && key != focus) continue;
      final path = _pathOf(key, size);
      final level = key == focus ? 1.0 : levels[key] ?? 0;
      canvas.drawPath(path, Paint()..color = Color.lerp(body, fill, level)!);
      if (focus == null && recovering.contains(key)) {
        _stripe(canvas, path, size, unit);
      }
    }
    canvas.drawPath(_linesOf(size), Paint()..color = ink);
    if (face.isNotEmpty) _face(canvas, size);
  }

  /// [face] centred on the chart's face and scaled to fit inside it.
  void _face(Canvas canvas, Size size) {
    final box = Rect.fromLTRB(
      chart.face.left * size.width,
      chart.face.top * size.height,
      chart.face.right * size.width,
      chart.face.bottom * size.height,
    );
    final text = TextPainter(
      text: TextSpan(
        text: face,
        style: TextStyle(fontSize: box.height, height: 1),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final scale = [
      box.width / text.width,
      box.height / text.height,
    ].reduce((a, b) => a < b ? a : b);
    canvas
      ..save()
      ..translate(box.center.dx, box.center.dy)
      ..scale(scale);
    text.paint(canvas, Offset(-text.width / 2, -text.height / 2));
    canvas.restore();
    text.dispose();
  }

  /// Diagonal stripes over a region still recovering.
  void _stripe(Canvas canvas, Path path, Size size, double unit) {
    final stripe = Paint()
      ..color = fill
      ..strokeWidth = unit * 1.6;
    final gap = unit * 5;
    final bounds = path.getBounds();
    canvas
      ..save()
      ..clipPath(path);
    for (var x = bounds.left - bounds.height; x < bounds.right; x += gap) {
      canvas.drawLine(
        Offset(x, bounds.bottom),
        Offset(x + bounds.height, bounds.top),
        stripe,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BodyPainter old) =>
      old.chart != chart ||
      old.share != share ||
      old.focus != focus ||
      old.face != face ||
      old.body != body ||
      old.fill != fill ||
      old.ink != ink ||
      old.recovering.length != recovering.length ||
      !old.recovering.containsAll(recovering) ||
      old.levels.length != levels.length ||
      levels.entries.any((e) => old.levels[e.key] != e.value);
}

/// What the body's colours and stripes mean: a strip from no sets to the
/// top of a muscle's weekly band, and a striped swatch for recovering.
class BodyLegend extends StatelessWidget {
  const BodyLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l = copy.next.legend;
    final label = TextStyle(fontSize: t.size.caption, color: t.muted);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // The fill: none, a little, the top of the band.
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 8,
                decoration: BoxDecoration(
                  borderRadius: t.brXs,
                  gradient: LinearGradient(
                    colors: [
                      t.surfaceHigh,
                      Color.lerp(t.surfaceHigh, t.primary, 0.15)!,
                      t.primary,
                    ],
                    stops: const [0, 0.02, 1],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Text(l.none, style: label),
                  const Spacer(),
                  Text(l.target, style: label),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 20),
        // The stripes: still recovering.
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: t.brXs,
              child: SizedBox(
                width: 28,
                height: 8,
                child: CustomPaint(
                  painter: _Stripes(back: t.surfaceHigh, stripe: t.primary),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(l.recovering, style: label),
          ],
        ),
      ],
    );
  }
}

class _Stripes extends CustomPainter {
  final Color back;
  final Color stripe;

  _Stripes({required this.back, required this.stripe});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = back);
    final paint = Paint()
      ..color = stripe
      ..strokeWidth = 1.6;
    for (var x = -size.height; x < size.width; x += 5) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Stripes old) => old.back != back || old.stripe != stripe;
}
