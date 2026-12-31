/// Where every joint of the figure is at a moment of its move.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'figure_data.dart';

class FigurePose {
  final FigureBody body;
  final FigureMove move;

  /// Three rows of four a joint: what the graphics chip poses points with.
  final Float32List rows;
  final Float32List _turn;
  final Float32List _world;
  final _local = Float64List(12);

  FigurePose(this.body, this.move)
    : rows = Float32List(12 * body.parent.length),
      _turn = Float32List(4 * body.parent.length),
      _world = Float32List(12 * body.parent.length);

  /// Every shape stands as tall as the first: what to scale one by.
  double scale(double mix) {
    final a = body.tall[0][1];
    return a / (a + (body.tall[1][1] - a) * mix);
  }

  /// The middle of all the move passes through, and how far out it reaches.
  (Float64List, double) reach(double mix) {
    final low = [1e9, 1e9, 1e9];
    final high = [-1e9, -1e9, -1e9];
    final k = scale(mix);
    for (var f = 0; f < 6; f++) {
      set(f / 6, mix);
      for (var i = 0; i < _world.length; i += 4) {
        final axis = i ~/ 4 % 3;
        low[axis] = math.min(low[axis], _world[i + 3] * k);
        high[axis] = math.max(high[axis], _world[i + 3] * k);
      }
    }
    var far = 0.0;
    final middle = Float64List(3);
    for (var c = 0; c < 3; c++) {
      final size = high[c] - low[c] + 0.28;
      far += size * size;
      middle[c] = (high[c] + low[c]) / 2;
    }
    middle[1] += 0.03;
    return (middle, math.sqrt(far) / 2);
  }

  /// Puts the figure [phase] of the way (0 to 1) through its move.
  void set(double phase, double mix) {
    final n = move.frames;
    final at = phase * n;
    final a = at.floor() % n;
    final b = (a + 1) % n;
    final t = at - at.floorToDouble();
    _turnLive(a, b, t, mix);
    _turnStill(mix);
    double root(int c) {
      double one(int f) {
        final v = move.root[0][3 * f + c];
        return v + (move.root[1][3 * f + c] - v) * mix;
      }

      final from = one(a);
      return from + (one(b) - from) * t;
    }

    final [r0, r1] = body.rest;
    for (var j = 0; j < body.parent.length; j++) {
      final up = body.parent[j];
      final o = 7 * j;
      double place(int c) => r0[o + c] + (r1[o + c] - r0[o + c]) * mix;
      if (up < 0) {
        _setLocal(j, root(0), root(1), root(2));
      } else {
        _setLocal(j, place(0), place(1), place(2));
      }
      _join(j, up);
      _skin(j, mix);
    }
  }

  void _turnLive(int a, int b, double t, double mix) {
    final q = move.turns;
    final e = move.turnsMore;
    final width = 4 * move.live.length;
    for (var i = 0; i < move.live.length; i++) {
      final p = a * width + 4 * i;
      final s = b * width + 4 * i;
      var dot = 0;
      for (var c = 0; c < 4; c++) {
        dot += q[p + c] * q[s + c];
      }
      final sign = dot < 0 ? -1.0 : 1.0;
      final o = 4 * move.live[i];
      var size = 0.0;
      for (var c = 0; c < 4; c++) {
        final from = q[p + c] + e[p + c] * mix;
        final to = (q[s + c] + e[s + c] * mix) * sign;
        final v = from + (to - from) * t;
        _turn[o + c] = v;
        size += v * v;
      }
      _unit(o, size);
    }
  }

  void _turnStill(double mix) {
    final [from, to] = move.stillTurns;
    for (var i = 0; i < move.still.length; i++) {
      final o = 4 * move.still[i];
      var size = 0.0;
      for (var c = 0; c < 4; c++) {
        final v = from[4 * i + c] + (to[4 * i + c] - from[4 * i + c]) * mix;
        _turn[o + c] = v;
        size += v * v;
      }
      _unit(o, size);
    }
  }

  void _unit(int o, double size) {
    final k = 1 / math.sqrt(size);
    for (var c = 0; c < 4; c++) {
      _turn[o + c] *= k;
    }
  }

  void _setLocal(int j, double px, double py, double pz) {
    final x = _turn[4 * j];
    final y = _turn[4 * j + 1];
    final z = _turn[4 * j + 2];
    final w = _turn[4 * j + 3];
    _local
      ..[0] = 1 - 2 * (y * y + z * z)
      ..[1] = 2 * (x * y - z * w)
      ..[2] = 2 * (x * z + y * w)
      ..[3] = px
      ..[4] = 2 * (x * y + z * w)
      ..[5] = 1 - 2 * (x * x + z * z)
      ..[6] = 2 * (y * z - x * w)
      ..[7] = py
      ..[8] = 2 * (x * z - y * w)
      ..[9] = 2 * (y * z + x * w)
      ..[10] = 1 - 2 * (x * x + y * y)
      ..[11] = pz;
  }

  void _join(int j, int up) {
    final o = 12 * j;
    if (up < 0) {
      _world.setRange(o, o + 12, _local);
      return;
    }
    for (var r = 0; r < 3; r++) {
      final p = 12 * up + 4 * r;
      final x = _world[p];
      final y = _world[p + 1];
      final z = _world[p + 2];
      for (var c = 0; c < 4; c++) {
        _world[o + 4 * r + c] =
            x * _local[c] + y * _local[4 + c] + z * _local[8 + c];
      }
      _world[o + 4 * r + 3] += _world[p + 3];
    }
  }

  void _skin(int j, double mix) {
    final [from, to] = body.inverse;
    final o = 12 * j;
    double inverse(int i) => from[o + i] + (to[o + i] - from[o + i]) * mix;
    for (var r = 0; r < 3; r++) {
      final p = o + 4 * r;
      final x = _world[p];
      final y = _world[p + 1];
      final z = _world[p + 2];
      for (var c = 0; c < 4; c++) {
        rows[p + c] = x * inverse(c) + y * inverse(4 + c) + z * inverse(8 + c);
      }
      rows[p + 3] += _world[p + 3];
    }
  }
}
