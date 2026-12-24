/// The orange words written on the workout tutorial's first page: a line
/// round each part of a lift, and what it is called beside it.
library;

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../theme/theme_spec.dart';

/// What the words are about, by the ids of their targets.
class WorkoutLabelTargets {
  /// The second lift, whose header's buttons are named.
  final String lift;

  /// The first one's sets done.
  final List<String> doneSets;

  const WorkoutLabelTargets({required this.lift, required this.doneSets});

  String get info => 'workout_info_$lift';
  String get pencil => 'workout_pencil_$lift';
  static const hint = 'workout_hint';
  static const grip = 'workout_grip_1';

  /// The room over the second lift.
  static const gap = 'workout_label_gap';
  List<String> get done => [for (final s in doneSets) 'workout_set_$s'];

  List<String> get all => [info, pencil, hint, grip, gap, ...done];
}

class WorkoutLabels extends StatelessWidget {
  final WorkoutLabelTargets targets;

  /// Where each of [targets] is on screen; one out of sight isn't here, and
  /// has no words.
  final Map<String, Rect> at;

  const WorkoutLabels({super.key, required this.targets, required this.at});

  static const _row = 20.0;
  static const _edge = 10.0;

  Rect? _union(List<String> ids) {
    Rect? all;
    for (final id in ids) {
      final rect = at[id];
      if (rect == null) return null;
      all = all?.expandToInclude(rect) ?? rect;
    }
    return all;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.workoutTutorial.labels;
    final base = Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
    final style = base.copyWith(
      fontSize: t.size.body,
      fontWeight: t.weight.heavy,
      color: t.primary,
      height: 1.2,
    );
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, box) {
          final width = box.maxWidth;
          final boxes = <Rect>[];
          final lines = <(Offset, Offset)>[];
          final words = <Widget>[];

          /// [text] in the room from [left] to [right], against [align].
          void write(
            String text,
            double left,
            double right,
            double top,
            Alignment align,
          ) => words.add(
            Positioned(
              left: left,
              top: top,
              width: max(0, right - left),
              height: _row,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: align,
                child: Text(text, maxLines: 1, style: style),
              ),
            ),
          );

          /// Beside [target], to its right.
          void beside(String text, Rect? target) {
            if (target == null) return;
            final round = target.inflate(3);
            boxes.add(round);
            final y = round.center.dy;
            lines.add((Offset(round.right, y), Offset(round.right + 8, y)));
            write(
              text,
              round.right + 12,
              width - _edge,
              y - _row / 2,
              Alignment.centerLeft,
            );
          }

          // Over the second lift: its buttons, side by side as they are.
          final gap = at[WorkoutLabelTargets.gap];
          if (gap != null && gap.height > _row) {
            final top = gap.top + (gap.height - _row) / 2;
            void over(
              String text,
              Rect? target,
              (double, double, Alignment) Function(double x) room,
            ) {
              if (target == null) return;
              // Their boxes don't meet.
              final round = target.deflate(1);
              boxes.add(round);
              final x = round.center.dx;
              final (left, right, align) = room(x);
              write(text, left, right, top, align);
              lines.add((Offset(x, top + _row), Offset(x, round.top)));
            }

            over(
              c.info,
              at[targets.info],
              (x) => (_edge, x + 10, Alignment.centerRight),
            );
            over(
              c.edit,
              at[targets.pencil],
              (x) => (x - 10, width - _edge, Alignment.centerLeft),
            );
            over(
              c.drag,
              at[WorkoutLabelTargets.grip],
              (x) => (x - 100, width - _edge, Alignment.centerRight),
            );
          }
          beside(c.advice, at[WorkoutLabelTargets.hint]);
          // How to read a circle, a line each, in the room beside the done.
          if (_union(targets.done) case final done?) {
            const height = 3 * _row;
            words.add(
              Positioned(
                left: done.right + 12,
                right: _edge,
                top: done.center.dy - height / 2,
                height: height,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(c.circles, maxLines: 3, style: style),
                ),
              ),
            );
          }
          return Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _Lines(
                    color: t.primary,
                    radius: t.brSm,
                    boxes: boxes,
                    lines: lines,
                  ),
                ),
              ),
              ...words,
            ],
          );
        },
      ),
    );
  }
}

class _Lines extends CustomPainter {
  final Color color;
  final BorderRadius radius;
  final List<Rect> boxes;
  final List<(Offset, Offset)> lines;

  const _Lines({
    required this.color,
    required this.radius,
    required this.boxes,
    required this.lines,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final box in boxes) {
      canvas.drawRRect(radius.toRRect(box), pen);
    }
    for (final (from, to) in lines) {
      canvas.drawLine(from, to, pen);
    }
  }

  @override
  bool shouldRepaint(_Lines old) => true;
}
