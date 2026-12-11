/// The body, front and back, each muscle filled in orange as far as its
/// week's sets have come toward the top of its band, and striped while it
/// is still recovering: the guides' character, drawn as a muscle chart
/// (`assets/body/lines.png`, in the text's colour over the fills), its
/// regions traced from it ([bodyRegions]). A muscle it doesn't draw isn't
/// shown.
library;

import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../theme/theme_spec.dart';
import 'body_regions.dart';

class BodyFigure extends StatelessWidget {
  final List<MuscleVolume> volume;
  final List<MuscleRecoveryStatus> recovery;

  const BodyFigure({super.key, required this.volume, required this.recovery});

  /// How full a muscle's orange is, 0 to 1: its week's sets against the
  /// top of its band, a little showing for any at all.
  static double level(MuscleVolume v) {
    if (v.completedSets7d <= 0 || v.targetHigh <= 0) return 0;
    final share = v.completedSets7d / v.targetHigh;
    return (0.15 + 0.85 * share).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AspectRatio(
      aspectRatio: bodyAspect,
      child: CustomPaint(
        painter: _BodyPainter(
          levels: {for (final v in volume) v.key: level(v)},
          recovering: {
            for (final r in recovery)
              if (!r.recovered) r.key,
          },
          body: t.surfaceHigh,
          fill: t.primary,
        ),
        // The chart's lines over the fills, decoded at the size shown
        // rather than the drawing's own.
        child: LayoutBuilder(
          builder: (context, c) => Image.asset(
            'assets/body/lines.png',
            fit: BoxFit.fill,
            color: t.text,
            colorBlendMode: BlendMode.srcIn,
            filterQuality: FilterQuality.medium,
            cacheWidth: (c.maxWidth * MediaQuery.devicePixelRatioOf(context))
                .ceil(),
          ),
        ),
      ),
    );
  }
}

class _BodyPainter extends CustomPainter {
  final Map<String, double> levels;
  final Set<String> recovering;
  final Color body;
  final Color fill;

  _BodyPainter({
    required this.levels,
    required this.recovering,
    required this.body,
    required this.fill,
  });

  /// Each region's path at the last size painted: the same figure is
  /// painted again at its size whenever its colours change.
  static Size? _pathsSize;
  static final _paths = <String, Path>{};

  static Path _pathOf(String key, Size size) {
    if (size != _pathsSize) {
      _paths.clear();
      _pathsSize = size;
    }
    return _paths.putIfAbsent(
      key,
      () => _path(bodyRegions[key] ?? const [], size),
    );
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
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 300;
    canvas.drawPath(_pathOf('', size), Paint()..color = body);
    for (final key in bodyRegions.keys) {
      if (key.isEmpty) continue;
      final path = _pathOf(key, size);
      final level = levels[key] ?? 0;
      canvas.drawPath(path, Paint()..color = Color.lerp(body, fill, level)!);
      if (recovering.contains(key)) _stripe(canvas, path, size, unit);
    }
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
      old.body != body ||
      old.fill != fill ||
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
