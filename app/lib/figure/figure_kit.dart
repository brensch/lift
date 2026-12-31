/// What the figure lifts, stands at or hangs from: plain shapes, their points
/// worked out here from a few numbers each.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'figure_data.dart';

/// A shape's numbers: a box's middle, half sizes, turn and how far its edges
/// are cut; a rod's two ends and how thick each is; a ball's middle and size;
/// a ring's middle, axis, size and thickness.
enum KitShape {
  box(11),
  rod(8),
  ball(4),
  ring(8);

  final int numbers;

  const KitShape(this.numbers);
}

typedef KitPart = ({KitShape shape, int tint, List<double> numbers});

typedef _Vector = (double, double, double);

/// Points and corners for the graphics chip, each point hanging on one joint.
class KitMesh {
  final _places = <double>[];
  final _joints = <int>[];

  /// Each point's colour, one of the kit's.
  final tints = <int>[];
  final _corners = <int>[];

  /// How much larger to make it for the second shape, which is drawn smaller
  /// to stand as tall as the first.
  final double _more;

  /// Half of how thick the thinnest rod or rope is made: in a small picture a
  /// thinner one is drawn in bits.
  final double _least;

  /// The joints of what is held, or moves some other way, but not the ropes:
  /// what has to be seen whole.
  final whole = <int>{};

  KitMesh(double secondScale, {double least = 0})
    : _more = 1 / secondScale - 1,
      _least = least;

  bool get isEmpty => _corners.isEmpty;

  Uint16List get corners => Uint16List.fromList(_corners);

  /// Each point's place on its joint, three numbers each.
  List<double> get places => _places;
  List<int> get joints => _joints;

  Float32List get points {
    final list = PointList(_joints.length);
    for (var i = 0; i < _joints.length; i++) {
      for (var c = 0; c < 3; c++) {
        list.add(_places[3 * i + c]);
      }
      for (var c = 0; c < 3; c++) {
        list.add(_places[3 * i + c] * _more);
      }
      list
        ..pair(_joints[i], 0)
        ..pair(0, 0)
        ..pair(255, 0)
        ..pair(0, 0);
    }
    return list.out;
  }

  int _joint = 0;
  int _tint = 0;

  int _point(_Vector p) {
    _places
      ..add(p.$1)
      ..add(p.$2)
      ..add(p.$3);
    _joints.add(_joint);
    tints.add(_tint);
    return _joints.length - 1;
  }

  void _corner(int a, int b, int c) => _corners
    ..add(a)
    ..add(b)
    ..add(c);

  void _four(int a, int b, int c, int d) {
    _corner(a, b, c);
    _corner(a, c, d);
  }

  void add(KitPart part, int joint) {
    _joint = joint;
    _tint = part.tint;
    final n = part.numbers;
    switch (part.shape) {
      case KitShape.box:
        _box(n);
      case KitShape.rod:
        final (from, to) = ((n[0], n[1], n[2]), (n[3], n[4], n[5]));
        final (u, w) = _across(_less(to, from));
        final (start, end) = (math.max(n[6], _least), math.max(n[7], _least));
        final many = _sides(math.max(start, end));
        _tube(_circle(from, u, w, start, many), _circle(to, u, w, end, many));
      case KitShape.ball:
        _ball(n);
      case KitShape.ring:
        _ring(n);
    }
  }

  /// A rope from one joint to another, both turned to point along it.
  void rope(double size, int tint, int from, int to) {
    final thick = math.max(size, _least);
    _tint = tint;
    const u = (1.0, 0.0, 0.0);
    const w = (0.0, 0.0, 1.0);
    const middle = (0.0, 0.0, 0.0);
    final many = _sides(thick);
    _joint = from;
    final start = _circle(middle, u, w, thick, many);
    _joint = to;
    _tube(start, _circle(middle, u, w, thick, many));
  }

  void _tube(List<int> from, List<int> to) {
    for (var i = 1; i < from.length; i++) {
      final j = i == from.length - 1 ? 1 : i + 1;
      _four(from[i], from[j], to[j], to[i]);
      _corner(from[j], from[i], from[0]);
      _corner(to[i], to[j], to[0]);
    }
  }

  /// A middle point and those around it.
  List<int> _circle(_Vector at, _Vector u, _Vector w, double size, int many) =>
      [
        _point(at),
        for (var i = 0; i < many; i++)
          _point(
            _plus(
              at,
              u,
              size * math.cos(2 * math.pi * i / many),
              w,
              size * math.sin(2 * math.pi * i / many),
            ),
          ),
      ];

  void _box(List<double> n) {
    final [_, _, _, hx, hy, hz, x, y, z, w, soft] = n;
    final half = [hx, hy, hz];
    // Three points a corner, one on each of the faces that meet there.
    final first = _joints.length;
    for (var corner = 0; corner < 8; corner++) {
      for (var face = 0; face < 3; face++) {
        final p = [
          for (var c = 0; c < 3; c++)
            (corner >> (2 - c) & 1 == 1 ? 1 : -1) *
                (half[c] - (c == face ? 0 : soft)),
        ];
        final tx = 2 * (y * p[2] - z * p[1]);
        final ty = 2 * (z * p[0] - x * p[2]);
        final tz = 2 * (x * p[1] - y * p[0]);
        _point((
          n[0] + p[0] + w * tx + y * tz - z * ty,
          n[1] + p[1] + w * ty + z * tx - x * tz,
          n[2] + p[2] + w * tz + x * ty - y * tx,
        ));
      }
    }
    for (var a = 0; a < 3; a++) {
      final b = (a + 1) % 3;
      final c = (a + 2) % 3;
      final (ba, bb, bc) = (4 >> a, 4 >> b, 4 >> c);
      int at(int corner, int face) => first + 3 * corner + face;
      for (final side in [0, ba]) {
        _four(
          at(side, a),
          at(side | bb, a),
          at(side | bb | bc, a),
          at(side | bc, a),
        );
      }
      for (final edge in [0, bb, bc, bb | bc]) {
        _four(at(edge, b), at(edge, c), at(edge | ba, c), at(edge | ba, b));
      }
    }
    for (var corner = 0; corner < 8; corner++) {
      final at = first + 3 * corner;
      _corner(at, at + 1, at + 2);
    }
  }

  void _ball(List<double> n) {
    const around = 24;
    const down = 14;
    final [x, y, z, size] = n;
    List<int> level(int k) {
      final a = math.pi * k / down;
      return _circle(
        (x, y + size * math.cos(a), z),
        (1, 0, 0),
        (0, 0, 1),
        size * math.sin(a),
        around,
      );
    }

    var above = level(0);
    for (var k = 1; k <= down; k++) {
      final here = level(k);
      for (var i = 1; i <= around; i++) {
        final j = i == around ? 1 : i + 1;
        _four(above[i], above[j], here[j], here[i]);
      }
      above = here;
    }
  }

  void _ring(List<double> n) {
    const around = 28;
    const over = 8;
    final [x, y, z, ax, ay, az, size, thin] = n;
    final thick = math.max(thin, _least);
    final d = _unit((ax, ay, az));
    final (u, w) = _across(d);
    final first = _joints.length;
    for (var i = 0; i < around; i++) {
      final a = 2 * math.pi * i / around;
      final out = _plus((0, 0, 0), u, math.cos(a), w, math.sin(a));
      for (var k = 0; k < over; k++) {
        final b = 2 * math.pi * k / over;
        _point(
          _plus(
            (x, y, z),
            out,
            size + thick * math.cos(b),
            d,
            thick * math.sin(b),
          ),
        );
      }
    }
    for (var i = 0; i < around; i++) {
      final a = first + over * i;
      final b = first + over * ((i + 1) % around);
      for (var k = 0; k < over; k++) {
        final l = (k + 1) % over;
        _four(a + k, b + k, b + l, a + l);
      }
    }
  }

  static int _sides(double size) => switch (size) {
    < 0.013 => 8,
    < 0.03 => 12,
    < 0.1 => 20,
    _ => 28,
  };

  static _Vector _less(_Vector a, _Vector b) =>
      (a.$1 - b.$1, a.$2 - b.$2, a.$3 - b.$3);

  static _Vector _plus(_Vector p, _Vector u, double a, _Vector w, double b) => (
    p.$1 + u.$1 * a + w.$1 * b,
    p.$2 + u.$2 * a + w.$2 * b,
    p.$3 + u.$3 * a + w.$3 * b,
  );

  static _Vector _cross(_Vector a, _Vector b) => (
    a.$2 * b.$3 - a.$3 * b.$2,
    a.$3 * b.$1 - a.$1 * b.$3,
    a.$1 * b.$2 - a.$2 * b.$1,
  );

  static _Vector _unit(_Vector v) {
    final k = 1 / math.sqrt(v.$1 * v.$1 + v.$2 * v.$2 + v.$3 * v.$3);
    return (v.$1 * k, v.$2 * k, v.$3 * k);
  }

  /// Two directions across [along], and across each other.
  static (_Vector, _Vector) _across(_Vector along) {
    final d = _unit(along);
    final u = _unit(_cross(d, d.$1.abs() < 0.9 ? (1, 0, 0) : (0, 1, 0)));
    return (u, _cross(d, u));
  }
}
