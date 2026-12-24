/// The orange words written on the workout tutorial's first page: a line
/// round each part of a lift, and what it is called beside it.
library;

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../theme/theme_spec.dart';

/// What the words are about, by the ids of their targets.
class WorkoutLabelTargets {
  /// The lift the words are on, and the two of the superset.
  final String lift;
  final List<String> group;

  /// Its sets done, and the superset's first of each lift.
  final List<String> doneSets;
  final List<String> codeSets;

  const WorkoutLabelTargets({
    required this.lift,
    required this.group,
    required this.doneSets,
    required this.codeSets,
  });

  String get info => 'workout_info_$lift';
  String get pencil => 'workout_pencil_$lift';
  static const hint = 'workout_hint';

  /// The superset's: the page's second section.
  static const grip = 'workout_grip_1';
  static const gaps = ['workout_gap_0', 'workout_gap_1', 'workout_gap_end'];
  List<String> get done => [for (final s in doneSets) 'workout_set_$s'];
  List<String> get names => [for (final l in group) 'workout_name_$l'];
  List<String> get codes => [for (final s in codeSets) 'workout_caption_$s'];

  List<String> get all => [
    info,
    pencil,
    hint,
    grip,
    ...gaps,
    ...done,
    ...names,
    ...codes,
  ];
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

  /// Round a button of the header: close on its icon, which sits high in it,
  /// so the box meets neither its neighbour's nor the line's under it.
  static Rect _button(Rect at) =>
      Rect.fromLTRB(at.left + 1, at.top + 1, at.right - 1, at.bottom - 6);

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

          final [gapOver, gapBetween, gapUnder] = [
            for (final id in WorkoutLabelTargets.gaps) at[id],
          ];

          // Over the lift: the two buttons, side by side as they are.
          if (gapOver != null && gapOver.height > _row) {
            final top = gapOver.top + (gapOver.height - _row) / 2;
            void over(
              String text,
              Rect? target,
              (double, double, Alignment) Function(Rect round) room,
            ) {
              if (target == null) return;
              final round = _button(target);
              boxes.add(round);
              final (left, right, align) = room(round);
              write(text, left, right, top, align);
              final x = round.center.dx;
              lines.add((Offset(x, top + _row), Offset(x, round.top)));
            }

            over(
              c.info,
              at[targets.info],
              (r) => (_edge, r.center.dx + 8, Alignment.centerRight),
            );
            over(
              c.edit,
              at[targets.pencil],
              (r) => (r.left, width - _edge, Alignment.centerLeft),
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
          if ((gapBetween, _union(targets.names)) case (
            final gap?,
            final names?,
          ) when gap.height > _row) {
            final round = names.inflate(3);
            final top = gap.top + (gap.height - _row) / 2;
            boxes.add(round);
            // At the far end of the same row, over the superset's grip.
            // The two share it as their words need, so one is no smaller.
            final dragWidth = (width - 2 * _edge - 8) * 0.36;
            final dragLeft = width - _edge - dragWidth;
            if (at[WorkoutLabelTargets.grip] case final grip?) {
              final box = _button(grip);
              boxes.add(box);
              write(
                c.drag,
                dragLeft,
                width - _edge,
                top,
                Alignment.centerRight,
              );
              final x = box.center.dx;
              lines.add((Offset(x, top + _row), Offset(x, box.top)));
            }
            write(
              c.superset,
              round.left,
              dragLeft - 8,
              top,
              Alignment.centerLeft,
            );
            final x = round.left + 12;
            lines.add((Offset(x, top + _row), Offset(x, round.top)));
          }
          if ((gapUnder, _union(targets.codes)) case (
            final gap?,
            final codes?,
          ) when gap.height > _row) {
            final round = codes.inflate(3);
            final top = gap.top + (gap.height - _row) / 2;
            boxes.add(round);
            write(
              c.codes,
              round.left,
              width - _edge,
              top,
              Alignment.centerLeft,
            );
            final x = round.left + 12;
            lines.add((Offset(x, round.bottom), Offset(x, top)));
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
