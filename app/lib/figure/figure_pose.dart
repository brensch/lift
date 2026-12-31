/// Where every joint of the figure is at a moment of its move.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'figure_data.dart';

class FigurePose {
  final FigureBody body;
  final FigureMove move;

  /// What the chip poses points with, four numbers each: the turn and the
  /// place of every joint that carries points, then of the one that is still.
  final Float32List turns;
  final Float32List places;

  /// Every joint's turn from its parent, then in the world, and its place.
  final Float64List _own;
  final Float64List _turn;
  final Float64List _at;
  final _v = Float64List(3);

  FigurePose(this.body, this.move)
    : turns = Float32List(4 * body.slots.length + 4),
      places = Float32List(4 * body.slots.length + 4),
      _own = Float64List(4 * body.parent.length),
      _turn = Float64List(4 * body.parent.length),
      _at = Float64List(3 * body.parent.length) {
    turns[4 * body.slots.length + 3] = 1;
  }

  /// Every shape stands as tall as the first: what to scale one by.
  double scale(double mix) {
    final a = body.tall[0];
    return a / (a + (body.tall[1] - a) * mix);
  }

  /// The middle of all the move passes through, and how far out it reaches.
  (Float64List, double) reach(double mix) {
    final low = [1e9, 1e9, 1e9];
    final high = [-1e9, -1e9, -1e9];
    final k = scale(mix);
    for (var f = 0; f < 6; f++) {
      set(f / 6, mix);
      for (var i = 0; i < _at.length; i++) {
        low[i % 3] = math.min(low[i % 3], _at[i] * k);
        high[i % 3] = math.max(high[i % 3], _at[i] * k);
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
    for (var j = 0; j < body.parent.length; j++) {
      final up = body.parent[j];
      for (var c = 0; c < 3; c++) {
        _v[c] = up < 0
            ? _root(a, b, t, c, mix)
            : _between(body.rest, 3 * j + c, mix);
      }
      _join(j, up);
    }
    for (var s = 0; s < body.slots.length; s++) {
      _send(s, body.slots[s], mix);
    }
  }

  double _between(List<Float32List> ends, int i, double mix) {
    final from = ends[0][i];
    return from + (ends[1][i] - from) * mix;
  }

  double _root(int a, int b, double t, int c, double mix) {
    final from = _between(move.root, 3 * a + c, mix);
    return from + (_between(move.root, 3 * b + c, mix) - from) * t;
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
        _own[o + c] = v;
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
        _own[o + c] = v;
        size += v * v;
      }
      _unit(o, size);
    }
  }

  void _unit(int o, double size) {
    final k = 1 / math.sqrt(size);
    for (var c = 0; c < 4; c++) {
      _own[o + c] *= k;
    }
  }

  /// Puts joint [j], [_v] from its parent [up], in the world.
  void _join(int j, int up) {
    final q = 4 * j;
    if (up < 0) {
      _turn.setRange(q, q + 4, _own, q);
      _at.setRange(3 * j, 3 * j + 3, _v);
      return;
    }
    final u = 4 * up;
    _rotate(_turn[u], _turn[u + 1], _turn[u + 2], _turn[u + 3]);
    for (var c = 0; c < 3; c++) {
      _at[3 * j + c] = _at[3 * up + c] + _v[c];
    }
    _multiply(_turn, u, _own, q, 1, _turn, q);
  }

  /// What takes a point from the pose it was made in to this one.
  void _send(int slot, int j, double mix) {
    final s = 4 * slot;
    _multiply(_turn, 4 * j, body.bindTurn, 4 * j, -1, turns, s);
    for (var c = 0; c < 3; c++) {
      _v[c] = _between(body.bind, 3 * j + c, mix);
    }
    _rotate(turns[s], turns[s + 1], turns[s + 2], turns[s + 3]);
    for (var c = 0; c < 3; c++) {
      places[s + c] = _at[3 * j + c] - _v[c];
    }
  }

  /// The turn at [a] after the one at [b], backwards when [way] is -1.
  static void _multiply(
    List<double> a,
    int i,
    List<double> b,
    int j,
    double way,
    List<double> out,
    int o,
  ) {
    final ax = a[i];
    final ay = a[i + 1];
    final az = a[i + 2];
    final aw = a[i + 3];
    final bx = b[j] * way;
    final by = b[j + 1] * way;
    final bz = b[j + 2] * way;
    final bw = b[j + 3];
    out[o] = aw * bx + ax * bw + ay * bz - az * by;
    out[o + 1] = aw * by - ax * bz + ay * bw + az * bx;
    out[o + 2] = aw * bz + ax * by - ay * bx + az * bw;
    out[o + 3] = aw * bw - ax * bx - ay * by - az * bz;
  }

  /// Turns [_v].
  void _rotate(double x, double y, double z, double w) {
    final vx = _v[0];
    final vy = _v[1];
    final vz = _v[2];
    final tx = 2 * (y * vz - z * vy);
    final ty = 2 * (z * vx - x * vz);
    final tz = 2 * (x * vy - y * vx);
    _v[0] = vx + w * tx + y * tz - z * ty;
    _v[1] = vy + w * ty + z * tx - x * tz;
    _v[2] = vz + w * tz + x * ty - y * tx;
  }
}
