/// A row whose children are all as tall as the tallest: the cells of a
/// table row, the two halves of a card, a line that runs down a row's
/// side. What `IntrinsicHeight(Row(crossAxisAlignment: stretch))` draws,
/// without its extra pass: that asks every text in the row for its height
/// before laying it out (each a layout of its own), every time the row is
/// laid out. Here each child is laid out at its own height, then again at
/// the tallest's, which for text is the same layout and costs nothing.
library;

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Left to right, as wide as it's let be: a child in [Expanded] or
/// [Flexible] shares what the others leave, as in a [Row]. A child must
/// have a height of its own when nothing limits it (no [Expanded] in a
/// [Column] in it): its height before it's stretched is that.
class EvenRow extends MultiChildRenderObjectWidget {
  const EvenRow({super.key, super.children});

  @override
  RenderEvenRow createRenderObject(BuildContext context) => RenderEvenRow();
}

class RenderEvenRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, FlexParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, FlexParentData> {
  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! FlexParentData) {
      child.parentData = FlexParentData();
    }
  }

  Iterable<RenderBox> get _children sync* {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      yield child;
    }
  }

  static int _flexOf(RenderBox child) =>
      (child.parentData! as FlexParentData).flex ?? 0;

  /// Each child's width, and its height before stretching, for [size]
  /// (what [constraints] allow), each child measured by [measure].
  (List<double>, double) _measure(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints constraints) measure,
  ) {
    final kids = _children.toList();
    final widths = List<double>.filled(kids.length, 0);
    var height = 0.0;
    var fixed = 0.0;
    var flexTotal = 0;
    for (final (i, child) in kids.indexed) {
      final flex = _flexOf(child);
      if (flex > 0) {
        flexTotal += flex;
        continue;
      }
      final s = measure(child, const BoxConstraints());
      widths[i] = s.width;
      fixed += s.width;
      height = math.max(height, s.height);
    }
    if (flexTotal > 0) {
      assert(
        constraints.hasBoundedWidth,
        'An EvenRow with Expanded children needs a bounded width.',
      );
      final share = math.max(0.0, constraints.maxWidth - fixed) / flexTotal;
      for (final (i, child) in kids.indexed) {
        final flex = _flexOf(child);
        if (flex == 0) continue;
        final room = share * flex;
        final tight =
            (child.parentData! as FlexParentData).fit != FlexFit.loose;
        final s = measure(
          child,
          BoxConstraints(minWidth: tight ? room : 0, maxWidth: room),
        );
        widths[i] = s.width;
        height = math.max(height, s.height);
      }
    }
    return (widths, constraints.constrainHeight(height));
  }

  Size _sizeFor(BoxConstraints constraints, List<double> widths, double h) =>
      constraints.constrain(
        Size(
          constraints.hasBoundedWidth
              ? constraints.maxWidth
              : widths.fold(0.0, (a, b) => a + b),
          h,
        ),
      );

  @override
  void performLayout() {
    final (widths, height) = _measure(
      constraints,
      (child, c) => (child..layout(c, parentUsesSize: true)).size,
    );
    var x = 0.0;
    for (final (i, child) in _children.indexed) {
      child.layout(BoxConstraints.tightFor(width: widths[i], height: height));
      (child.parentData! as FlexParentData).offset = Offset(x, 0);
      x += widths[i];
    }
    size = _sizeFor(constraints, widths, height);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final (widths, height) = _measure(
      constraints,
      (child, c) => child.getDryLayout(c),
    );
    return _sizeFor(constraints, widths, height);
  }

  // As tall as its tallest child; as wide as its children side by side.
  @override
  double computeMinIntrinsicHeight(double width) => _children.fold(
    0.0,
    (a, c) => math.max(a, c.getMinIntrinsicHeight(width)),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => _children.fold(
    0.0,
    (a, c) => math.max(a, c.getMaxIntrinsicHeight(width)),
  );

  @override
  double computeMinIntrinsicWidth(double height) =>
      _children.fold(0.0, (a, c) => a + c.getMinIntrinsicWidth(height));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _children.fold(0.0, (a, c) => a + c.getMaxIntrinsicWidth(height));

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
