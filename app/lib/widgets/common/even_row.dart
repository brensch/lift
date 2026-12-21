/// A row whose children are all as tall as the tallest: the cells of a
/// table row, the two halves of a card, a line that runs down a row's
/// side. What `IntrinsicHeight(Row(crossAxisAlignment: stretch))` draws,
/// without its extra pass: that asks every text in the row for its height
/// before laying it out (each a layout of its own), every time the row is
/// laid out. Here each child is laid out at its own height, then again at
/// the tallest's, which for text is the same layout and costs nothing.
///
/// One difference: a child is as tall as it lays out, where
/// `IntrinsicHeight` goes by what it says it would be. A
/// `FittedBox(fit: BoxFit.scaleDown)` that shrinks its child says the
/// child's own height but lays out at the shrunk one, so the row is as
/// tall as the shrunk figure, with no empty band under it.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// In reading order, as wide as it's let be: a child in [Expanded] or
/// [Flexible] shares what the others leave, as in a [Row]. Each child is
/// first measured with no height limit, as [IntrinsicHeight] asks, so it
/// must have a height of its own (no [Expanded] in a [Column] in it).
///
/// A child is then laid out at least as tall as the row, not exactly as
/// tall, so that when it grows the row hears of it. So a [Center] or
/// [Align] in a child keeps its own child's height, and a rule down the
/// row is a [ColoredBox] in a [SizedBox], not a [VerticalDivider], whose
/// line is centred and has no height of its own. Given less height than
/// its tallest child, the row lets that child run past its bottom, and
/// says so in a debug build.
class EvenRow extends MultiChildRenderObjectWidget {
  const EvenRow({super.key, this.textDirection, super.children});

  /// Which way the children run; the ambient [Directionality] if null.
  final TextDirection? textDirection;

  TextDirection _direction(BuildContext context) =>
      textDirection ?? Directionality.of(context);

  @override
  RenderEvenRow createRenderObject(BuildContext context) =>
      RenderEvenRow(textDirection: _direction(context));

  @override
  void updateRenderObject(BuildContext context, RenderEvenRow renderObject) =>
      renderObject.textDirection = _direction(context);
}

class RenderEvenRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, FlexParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, FlexParentData>,
        DebugOverflowIndicatorMixin {
  RenderEvenRow({required TextDirection textDirection})
    : _textDirection = textDirection;

  TextDirection get textDirection => _textDirection;
  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  /// Where the children are, together: past the row's sides when the ones
  /// that don't flex are wider than it, below it when a height it was
  /// given is less than its tallest child's.
  Rect _drawn = Rect.zero;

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

  static FlexParentData _data(RenderBox child) =>
      child.parentData! as FlexParentData;

  static int _flexOf(RenderBox child) => _data(child).flex ?? 0;

  /// Each child's width, and the row's height (the tallest child's, before
  /// stretching), each child measured by [measure] as a [Row] would lay it
  /// out in [constraints]: one that doesn't flex at the width it wants,
  /// then those that flex sharing what's left by their flex. With no width
  /// to share, those get an unbounded one, which only intrinsics ask for.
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
      final share = constraints.hasBoundedWidth
          ? math.max(0.0, constraints.maxWidth - fixed) / flexTotal
          : double.infinity;
      for (final (i, child) in kids.indexed) {
        final flex = _flexOf(child);
        if (flex == 0) continue;
        final room = share * flex;
        final tight = _data(child).fit != FlexFit.loose && room.isFinite;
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

  bool _debugCheckWidth(BoxConstraints constraints) {
    if (constraints.hasBoundedWidth || !_children.any((c) => _flexOf(c) > 0)) {
      return true;
    }
    throw FlutterError.fromParts([
      ErrorSummary(
        'An EvenRow with an Expanded or Flexible child was given '
        'an unbounded width.',
      ),
      ErrorDescription(
        'Its flexible children share the width the others leave, so there '
        'must be a width to share. This happens when an EvenRow is put in '
        'something that lets it be as wide as it likes, such as a '
        'horizontal scroll view or a Row without Expanded around it.',
      ),
      ErrorHint(
        'Give the EvenRow a width (wrap it in Expanded or a SizedBox), or '
        'take the Expanded and Flexible off its children.',
      ),
      describeForError('The offending EvenRow was'),
    ]);
  }

  Size _sizeFor(BoxConstraints constraints, List<double> widths, double h) =>
      constraints.constrain(
        Size(
          constraints.hasBoundedWidth ? constraints.maxWidth : _sum(widths),
          h,
        ),
      );

  static double _sum(Iterable<double> xs) => xs.fold(0.0, (a, b) => a + b);

  /// Where each child starts, left to right or right to left.
  Iterable<double> _starts(List<double> widths, double rowWidth) sync* {
    final rtl = textDirection == TextDirection.rtl;
    var x = rtl ? rowWidth : 0.0;
    for (final w in widths) {
      yield rtl ? x - w : x;
      x += rtl ? -w : w;
    }
  }

  // At least the tallest's height, not exactly it: constraints that fix a
  // child's size make it a relayout boundary, and a child that then grew
  // would never tell the row. The tallest is at that height already, so
  // every child comes out at it.
  BoxConstraints _stretched(List<double> widths, int i, double height) =>
      BoxConstraints(
        minWidth: widths[i],
        maxWidth: widths[i],
        minHeight: height,
      );

  @override
  void performLayout() {
    assert(_debugCheckWidth(constraints));
    final (widths, height) = _measure(
      constraints,
      (child, c) => (child..layout(c, parentUsesSize: true)).size,
    );
    size = _sizeFor(constraints, widths, height);
    final starts = _starts(widths, size.width).iterator;
    var tallest = 0.0;
    for (final (i, child) in _children.indexed) {
      child.layout(_stretched(widths, i, height), parentUsesSize: true);
      starts.moveNext();
      _data(child).offset = Offset(starts.current, 0);
      tallest = math.max(tallest, child.size.height);
    }
    final full = _sum(widths);
    final rtl = textDirection == TextDirection.rtl;
    _drawn = Rect.fromLTWH(rtl ? size.width - full : 0, 0, full, tallest);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    assert(_debugCheckWidth(constraints));
    final (widths, height) = _measure(
      constraints,
      (child, c) => child.getDryLayout(c),
    );
    return _sizeFor(constraints, widths, height);
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToHighestActualBaseline(baseline);

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    assert(_debugCheckWidth(constraints));
    final (widths, height) = _measure(
      constraints,
      (child, c) => child.getDryLayout(c),
    );
    var highest = BaselineOffset.noBaseline;
    for (final (i, child) in _children.indexed) {
      highest = highest.minOf(
        BaselineOffset(
          child.getDryBaseline(_stretched(widths, i, height), baseline),
        ),
      );
    }
    return highest.offset;
  }

  // Heights as the row lays out, each child's intrinsic height at the
  // width it would get; widths as a Row's, the flexible children's by the
  // widest per flex.
  double _height(double width, double Function(RenderBox, double) heightAt) =>
      _measure(BoxConstraints(maxWidth: width), (child, c) {
        final w = c.hasBoundedWidth
            ? c.maxWidth
            : child.getMaxIntrinsicWidth(double.infinity);
        return Size(w, heightAt(child, w));
      }).$2;

  double _width(double height, double Function(RenderBox, double) widthAt) {
    var fixed = 0.0;
    var perFlex = 0.0;
    var flexTotal = 0;
    for (final child in _children) {
      final flex = _flexOf(child);
      final w = widthAt(child, height);
      if (flex > 0) {
        flexTotal += flex;
        perFlex = math.max(perFlex, w / flex);
      } else {
        fixed += w;
      }
    }
    return perFlex * flexTotal + fixed;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _height(width, (c, w) => c.getMinIntrinsicHeight(w));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _height(width, (c, w) => c.getMaxIntrinsicHeight(w));

  @override
  double computeMinIntrinsicWidth(double height) =>
      _width(height, (c, h) => c.getMinIntrinsicWidth(h));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _width(height, (c, h) => c.getMaxIntrinsicWidth(h));

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
    assert(() {
      final row = Offset.zero & size;
      if (row.inflate(precisionErrorTolerance).expandToInclude(_drawn) !=
          row.inflate(precisionErrorTolerance)) {
        paintOverflowIndicator(context, offset, row, _drawn);
      }
      return true;
    }());
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(EnumProperty<TextDirection>('textDirection', textDirection));
  }
}
