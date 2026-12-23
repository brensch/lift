/// A picture written as a few SVG shapes (circles, ellipses, rectangles,
/// paths and words, in moved, turned and scaled groups), drawn a hundred
/// across.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class Drawing {
  final List<void Function(Canvas canvas, TextStyle words)> _steps;

  Drawing._(this._steps);

  static final _read = <String, Drawing>{};

  /// [svg], read once.
  factory Drawing(String svg) => _read[svg] ??= Drawing._(_parse(svg));

  /// The colour [svg] is drawn on: its first shape's.
  static Color ground(String svg) =>
      _colour(RegExp(r'fill="(#\w+)"').firstMatch(svg)![1]!);

  /// Draw it, its words in [words]' font.
  void paint(Canvas canvas, TextStyle words) {
    for (final step in _steps) {
      step(canvas, words);
    }
  }
}

final _tag = RegExp(r'<(/?)(\w+)([^>]*?)/?>([^<]*)');
final _attribute = RegExp(r'([\w-]+)="([^"]*)"');
final _number = RegExp(r'-?(?:\d+\.?\d*|\.\d+)');
final _command = RegExp(r'([MLHVQCAZmlhvqcaz])([^MLHVQCAZmlhvqcaz]*)');
final _move = RegExp(r'(\w+)\(([^)]*)\)');

List<double> _numbers(String s) => [
  for (final m in _number.allMatches(s)) double.parse(m[0]!),
];

Color _colour(String hex) {
  final full = hex.length == 4
      ? [for (final c in hex.substring(1).split('')) '$c$c'].join()
      : hex.substring(1);
  return Color(0xFF000000 | int.parse(full, radix: 16));
}

List<void Function(Canvas, TextStyle)> _parse(String svg) {
  final steps = <void Function(Canvas, TextStyle)>[];
  for (final m in _tag.allMatches(svg)) {
    final name = m[2]!;
    if (m[1]!.isNotEmpty) {
      if (name == 'g') steps.add((c, _) => c.restore());
      continue;
    }
    final a = {for (final x in _attribute.allMatches(m[3]!)) x[1]!: x[2]!};
    double n(String key) => double.parse(a[key] ?? '0');
    if (name == 'g') {
      steps.add(_group(a['transform']!));
      continue;
    }
    if (name == 'text') {
      steps.add(_words(m[4]!, a, Offset(n('x'), n('y')), n('font-size')));
      continue;
    }
    final path = switch (name) {
      'circle' =>
        Path()..addOval(
          Rect.fromCircle(center: Offset(n('cx'), n('cy')), radius: n('r')),
        ),
      'ellipse' =>
        Path()..addOval(
          Rect.fromCenter(
            center: Offset(n('cx'), n('cy')),
            width: 2 * n('rx'),
            height: 2 * n('ry'),
          ),
        ),
      'rect' =>
        Path()..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(n('x'), n('y'), n('width'), n('height')),
            Radius.circular(
              [n('rx'), n('width') / 2, n('height') / 2].reduce(math.min),
            ),
          ),
        ),
      'path' => _path(a['d']!),
      _ => throw FormatException('no such shape', name),
    };
    if (a['fill'] case final fill?) {
      final paint = Paint()..color = _colour(fill);
      steps.add((c, _) => c.drawPath(path, paint));
    }
    if (a['stroke'] case final stroke?) {
      final paint = Paint()
        ..color = _colour(stroke)
        ..style = PaintingStyle.stroke
        ..strokeWidth = n('stroke-width')
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final dashes = a['stroke-dasharray'];
      final line = dashes == null ? path : _dashed(path, _numbers(dashes));
      steps.add((c, _) => c.drawPath(line, paint));
    }
  }
  return steps;
}

void Function(Canvas, TextStyle) _group(String transform) {
  final moves = [
    for (final m in _move.allMatches(transform)) (m[1]!, _numbers(m[2]!)),
  ];
  return (c, _) {
    c.save();
    for (final (kind, by) in moves) {
      switch (kind) {
        case 'translate':
          c.translate(by[0], by[1]);
        case 'scale':
          c.scale(by[0], by.length > 1 ? by[1] : by[0]);
        case 'rotate':
          final at = by.length > 1 ? Offset(by[1], by[2]) : Offset.zero;
          c.translate(at.dx, at.dy);
          c.rotate(by[0] * math.pi / 180);
          c.translate(-at.dx, -at.dy);
      }
    }
  };
}

void Function(Canvas, TextStyle) _words(
  String text,
  Map<String, String> a,
  Offset at,
  double size,
) => (c, words) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: words.copyWith(
        fontSize: size,
        height: 1,
        letterSpacing: -0.5,
        color: _colour(a['fill']!),
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final baseline = painter.computeDistanceToActualBaseline(
    TextBaseline.alphabetic,
  );
  final left = a['text-anchor'] == 'middle' ? painter.width / 2 : 0;
  painter.paint(c, at - Offset(left.toDouble(), baseline));
  painter.dispose();
};

Path _path(String d) {
  final path = Path();
  var at = Offset.zero;
  var start = Offset.zero;
  for (final m in _command.allMatches(d)) {
    final letter = m[1]!;
    final near = letter == letter.toLowerCase();
    final kind = letter.toUpperCase();
    final by = _numbers(m[2]!);
    if (kind == 'Z') {
      path.close();
      at = start;
      continue;
    }
    final each = switch (kind) {
      'H' || 'V' => 1,
      'Q' => 4,
      'C' => 6,
      'A' => 7,
      _ => 2,
    };
    for (var i = 0; i < by.length; i += each) {
      final from = near ? at : Offset.zero;
      Offset point(int k) => from + Offset(by[i + k], by[i + k + 1]);
      switch (kind) {
        case 'M' when i == 0:
          at = start = point(0);
          path.moveTo(at.dx, at.dy);
        case 'M' || 'L':
          at = point(0);
          path.lineTo(at.dx, at.dy);
        case 'H':
          at = Offset(from.dx + by[i], at.dy);
          path.lineTo(at.dx, at.dy);
        case 'V':
          at = Offset(at.dx, from.dy + by[i]);
          path.lineTo(at.dx, at.dy);
        case 'Q':
          final bend = point(0);
          at = point(2);
          path.quadraticBezierTo(bend.dx, bend.dy, at.dx, at.dy);
        case 'C':
          final (one, two) = (point(0), point(2));
          at = point(4);
          path.cubicTo(one.dx, one.dy, two.dx, two.dy, at.dx, at.dy);
        case 'A':
          at = point(5);
          path.arcToPoint(
            at,
            radius: Radius.elliptical(by[i], by[i + 1]),
            rotation: by[i + 2],
            largeArc: by[i + 3] == 1,
            clockwise: by[i + 4] == 1,
          );
      }
    }
  }
  return path;
}

/// [path] in dashes: [lengths] drawn, then left out.
Path _dashed(Path path, List<double> lengths) {
  final dashes = Path();
  for (final line in path.computeMetrics()) {
    for (var at = 0.0; at < line.length; at += lengths[0] + lengths[1]) {
      dashes.addPath(line.extractPath(at, at + lengths[0]), Offset.zero);
    }
  }
  return dashes;
}
