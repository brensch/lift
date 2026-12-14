/// The programme's phases as a strip: each a segment as wide as its weeks,
/// the one running marked, and where it is in words under it.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart' show PhaseStatus;
import '../theme/theme_spec.dart';

/// [n] weeks, in words: "1 week", "3 weeks".
String weeksText(num n) =>
    (n == 1 ? copy.phases.week : copy.phases.weeks).replaceAll('{n}', '$n');

/// Where the phases are, in words: "Strength · week 2 of 3", or for a
/// deload now, "Deload · week 1 of 1, then Volume".
String phaseLine(PhaseStatus status) {
  final p = copy.phases;
  final line = p.line
      .replaceAll('{phase}', status.name)
      .replaceAll('{week}', '${status.week}')
      .replaceAll('{weeks}', '${status.weeks}');
  return status.detour && status.nextName.isNotEmpty
      ? p.lineThen
            .replaceAll('{line}', line)
            .replaceAll('{next}', status.nextName)
      : line;
}

class PhaseStrip extends StatelessWidget {
  /// Each phase: its id, name and weeks, in order.
  final List<(String, String, int)> phases;

  /// Where they are; null when they haven't started.
  final PhaseStatus? status;

  const PhaseStrip({super.key, required this.phases, this.status});

  /// How far through the cycle it is, in weeks from its start: the middle
  /// of the running phase's week; null when none of [phases] is running
  /// (not started, or a deload now).
  double? _now() {
    final s = status;
    if (s == null || s.detour) return null;
    var before = 0;
    for (final (id, _, weeks) in phases) {
      if (id == s.phaseId) {
        return before + (s.week - 0.5).clamp(0.0, weeks.toDouble());
      }
      before += weeks;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final running = status != null && !status!.detour ? status!.phaseId : null;
    final total = phases.fold(0, (sum, p) => sum + p.$3);
    final now = _now();
    // A block of its own, ending in a hairline as the rows under it do.
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Each phase's name over its stretch of the line.
            Row(
              children: [
                for (final (id, name, weeks) in phases)
                  Expanded(
                    flex: weeks,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 2, right: 4),
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: t.size.small,
                          fontWeight: t.weight.bold,
                          color: id == running ? t.primary : t.muted,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 22,
              child: CustomPaint(
                painter: _Timeline(
                  weeks: [for (final p in phases) p.$3],
                  running: phases.indexWhere((p) => p.$1 == running),
                  total: total,
                  now: now,
                  track: t.surfaceHigh,
                  fill: t.primary,
                  tick: t.background,
                  marker: t.text,
                  radius: t.radiusXs,
                ),
              ),
            ),
            if (status != null) ...[
              const SizedBox(height: 8),
              Text(
                phaseLine(status!),
                style: TextStyle(fontSize: t.size.small, color: t.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The cycle as a line: each phase a stretch as long as its weeks, a gap
/// between weeks, the weeks done filled, the running phase outlined, and
/// a marker standing where it is now.
class _Timeline extends CustomPainter {
  final List<int> weeks;
  final int running;
  final int total;
  final double? now;
  final Color track, fill, tick, marker;
  final double radius;

  _Timeline({
    required this.weeks,
    required this.running,
    required this.total,
    required this.now,
    required this.track,
    required this.fill,
    required this.tick,
    required this.marker,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (total == 0) return;
    const barHeight = 10.0;
    const phaseGap = 3.0;
    final top = (size.height - barHeight) / 2;
    final perWeek = size.width / total;
    double x(double week) => week * perWeek;
    var start = 0;
    for (var i = 0; i < weeks.length; i++) {
      final end = start + weeks[i];
      final rect = Rect.fromLTRB(
        x(start.toDouble()) + (i == 0 ? 0 : phaseGap / 2),
        top,
        x(end.toDouble()) - (i == weeks.length - 1 ? 0 : phaseGap / 2),
        top + barHeight,
      );
      final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius));
      canvas.drawRRect(shape, Paint()..color = track);
      // The weeks done, up to now.
      if (now case final now? when now > start) {
        canvas.save();
        canvas.clipRRect(shape);
        canvas.drawRect(
          Rect.fromLTRB(rect.left, top, x(now), top + barHeight),
          Paint()..color = fill.withValues(alpha: i == running ? 1 : 0.45),
        );
        canvas.restore();
      }
      if (i == running) {
        canvas.drawRRect(
          shape,
          Paint()
            ..color = fill
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
      // A notch between its weeks.
      for (var w = start + 1; w < end; w++) {
        canvas.drawLine(
          Offset(x(w.toDouble()), top),
          Offset(x(w.toDouble()), top + barHeight),
          Paint()
            ..color = tick
            ..strokeWidth = 1,
        );
      }
      start = end;
    }
    // Where it is now: a line through the bar with a dot on top.
    if (now case final now?) {
      final at = x(now);
      final paint = Paint()
        ..color = marker
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(at, 1), Offset(at, size.height - 1), paint);
      canvas.drawCircle(Offset(at, 3), 3, paint);
    }
  }

  @override
  bool shouldRepaint(_Timeline old) =>
      old.weeks.join() != weeks.join() ||
      old.running != running ||
      old.now != now ||
      old.track != track ||
      old.fill != fill;
}
