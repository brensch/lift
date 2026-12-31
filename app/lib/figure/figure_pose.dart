/// Where every joint of the figure, and all its kit, is at a moment of its
/// move.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'figure_data.dart';
import 'figure_kit.dart';
import 'figure_library.dart';

/// How far past the body its kit is still kept in view.
const _around = 0.35;

/// All of the kit is, where the figure stays at least this share of its size.
const _fits = 0.85;

/// The same as [_around] for what is held: a barbell is seen to its ends, but the far end
/// of a bar fixed to the floor may run out.
const _aroundHeld = 0.85;

/// Where a cable or a bar is fixed is in view too, if that leaves the figure at
/// least this share of its size.
const _leaves = 0.75;

/// One in so many of the body's points tells how much room it takes, at each of
/// as many as [_moments]; at more, fewer of them, and so no more in all.
const _apart = 40;
const _moments = 13;

/// The most of the kit's corners looked at in all: every one of a bench or a
/// step at each moment, not of a rope.
const _corners = 20000;

/// How much further on the next moment starts among the points, so that
/// between them they take in the ends of hands and feet.
const _further = 17;

/// The squares [FigurePose.seenBest] looks through, in metres: about as far
/// apart as the body's points are.
const _square = 0.025;

class FigurePose {
  final FigureBody body;
  final FigureLibrary library;
  final FigureMove move;

  /// The kit's shapes, on the joints after the body's.
  final KitMesh kit;

  /// What the chip poses points with, four numbers each: the turn and the
  /// place of every joint that carries points, the body's and then the kit's.
  final Float32List turns;
  final Float32List places;

  /// What moves the kit: the group each kit joint is in, and whether it is at
  /// the far end of that group's rope.
  final List<({int group, bool far})> _held;

  /// Every joint's turn from its parent, then in the world, and its place.
  final Float64List _own;
  final Float64List _turn;
  final Float64List _at;
  final Float64List _kitTurn;
  final Float64List _kitAt;
  final _moment = FigureMoment();
  final _v = Float64List(3);
  final _q = Float64List(4);

  FigurePose._(this.body, this.library, this.move, this.kit, this._held)
    : turns = Float32List(4 * (body.slots.length + 1 + _held.length)),
      places = Float32List(4 * (body.slots.length + 1 + _held.length)),
      _own = Float64List(4 * body.parent.length),
      _turn = Float64List(4 * body.parent.length),
      _at = Float64List(3 * body.parent.length),
      _kitTurn = Float64List(4 * move.groups.length),
      _kitAt = Float64List(3 * move.groups.length) {
    turns[4 * body.slots.length + 3] = 1;
    for (var j = 0; j < body.parent.length; j++) {
      _own[4 * j + 3] = 1;
    }
  }

  /// [least] is half of how thick the thinnest of the kit is made.
  factory FigurePose(
    FigureBody body,
    FigureLibrary library,
    FigureMove move, {
    double least = 0,
  }) {
    final kit = KitMesh(body.tall[0] / body.tall[1], least: least);
    final held = <({int group, bool far})>[];
    final still = body.slots.length;
    int next() => still + 1 + held.length;
    for (final part in move.kit) {
      kit.add(part, still);
    }
    for (final (i, group) in move.groups.indexed) {
      if (group.rope case final rope?) {
        kit.rope(rope.thick, rope.tint, next(), next() + 1);
        held
          ..add((group: i, far: false))
          ..add((group: i, far: true));
      } else if (group.parts.isNotEmpty) {
        kit.whole.add(next());
        for (final part in group.parts) {
          kit.add(part, next());
        }
        held.add((group: i, far: false));
      }
    }
    return FigurePose._(body, library, move, kit, held);
  }

  /// Every shape stands as tall as the first: what to scale one by.
  double scale(double mix) {
    final a = body.tall[0];
    return a / (a + (body.tall[1] - a) * mix);
  }

  /// Some of the points of all that is drawn at [phases], three numbers each:
  /// enough to tell how much room it takes. The kit is there too, but not all
  /// of something so large that the body would look small.
  Float64List cloud(List<double> phases, double mix) {
    final k = scale(mix);
    final out = <double>[];
    final apart = _apart * math.max(_moments, phases.length) ~/ _moments;
    for (final (i, phase) in phases.indexed) {
      set(phase, mix);
      final first = i * _further % apart;
      for (
        var o = first * pointNumbers;
        o < body.points.length;
        o += apart * pointNumbers
      ) {
        _skin(o, mix);
        out
          ..add(_q[0] * k)
          ..add(_q[1] * k)
          ..add(_q[2] * k);
      }
    }
    final all = [...out];
    final low = [for (var c = 0; c < 3; c++) _end(out, c, math.min)];
    final high = [for (var c = 0; c < 3; c++) _end(out, c, math.max)];
    final each = math.max(1, kit.joints.length * phases.length ~/ _corners);
    for (final (moment, phase) in phases.indexed) {
      set(phase, mix);
      for (var i = moment % each; i < kit.joints.length; i += each) {
        final joint = 4 * kit.joints[i];
        final far = kit.whole.contains(kit.joints[i]) ? _aroundHeld : _around;
        for (var c = 0; c < 3; c++) {
          _v[c] = kit.places[3 * i + c];
        }
        _rotate(turns, joint);
        for (var c = 0; c < 3; c++) {
          final at = _v[c] + places[joint + c] * k;
          all.add(at);
          out.add(at.clamp(low[c] - far, high[c] + far));
        }
      }
    }
    if (_size(all) * _fits <= _size(out)) out.setAll(0, all);
    final was = _size(out);
    for (final anchor in _anchors) {
      final wider = [...out];
      for (final gap in const [-0.05, 0.05]) {
        wider.addAll([for (final c in anchor) c + gap]);
      }
      if (_size(wider) * _leaves <= was) out.addAll(wider.skip(out.length));
    }
    return Float64List.fromList(out);
  }

  /// How far round to look from to see most of [cells] at [phase]: the first
  /// of [yaws] that shows nearly as much of them as the best does.
  double seenBest(Set<int> cells, double phase, double mix, List<double> yaws) {
    set(phase, mix);
    final count = body.points.length ~/ pointNumbers;
    final at = Float64List(3 * count);
    final wanted = Uint8List(count);
    for (var i = 0; i < count; i++) {
      _skin(i * pointNumbers, mix);
      at.setRange(3 * i, 3 * i + 3, _q);
      if (cells.contains(body.cells[body.parts[i]])) wanted[i] = 1;
    }
    // In how many small squares of the view they are what is nearest.
    final seen = [
      for (final yaw in yaws)
        () {
          final (c, s) = (math.cos(yaw), math.sin(yaw));
          final nearest = <int, (double, int)>{};
          for (var i = 0; i < count; i++) {
            final (x, y, z) = (at[3 * i], at[3 * i + 1], at[3 * i + 2]);
            final square =
                (y / _square).floor() * 4096 +
                ((x * c - z * s) / _square).floor();
            final near = x * s + z * c;
            final had = nearest[square];
            if (had == null || near > had.$1) nearest[square] = (near, i);
          }
          return nearest.values.where((n) => wanted[n.$2] == 1).length;
        }(),
    ];
    final enough = 0.7 * seen.reduce(math.max);
    return yaws[seen.indexWhere((n) => n >= enough)];
  }

  /// Where the body's points of [cells] are at [phase], three numbers each.
  /// Of a muscle on both sides, only the left one's.
  Float64List cloudOf(Set<int> cells, double phase, double mix) {
    final k = scale(mix);
    set(phase, mix);
    final both = <double>[];
    final left = <double>[];
    var middle = false;
    for (var i = 0, o = 0; o < body.points.length; i++, o += pointNumbers) {
      if (!cells.contains(body.cells[body.parts[i]])) continue;
      _skin(o, mix);
      final at = [for (var c = 0; c < 3; c++) _q[c] * k];
      both.addAll(at);
      // Its side is where it hangs on the body, wherever the limb is now.
      final across = body.points[o];
      if (across.abs() < 0.01) middle = true;
      if (across > 0) left.addAll(at);
    }
    return Float64List.fromList(middle || left.isEmpty ? both : left);
  }

  /// The places something that moves is fixed at.
  List<List<double>> get _anchors => [
    for (final group in move.groups)
      if (group.rope case FigureRope(group: null, :final place))
        [for (final c in place) c]
      else if (group.rope == null &&
          group.parts.isNotEmpty &&
          !group.place.moves)
        [for (var c = 0; c < 3; c++) _value(group.place, c, 0)],
  ];

  /// How large a picture some points need, from any side.
  static double _size(List<double> points) {
    double long(int c) => _end(points, c, math.max) - _end(points, c, math.min);
    return math.max(
      long(1),
      math.sqrt(math.pow(long(0), 2) + math.pow(long(2), 2)),
    );
  }

  static double _end(
    List<double> points,
    int c,
    double Function(double, double) further,
  ) {
    var end = points[c];
    for (var i = c; i < points.length; i += 3) {
      end = further(end, points[i]);
    }
    return end;
  }

  /// Puts the body's point whose numbers start at [o] in [_q], as the chip
  /// does.
  void _skin(int o, double mix) {
    final p = body.points;
    _q.fillRange(0, 4, 0);
    for (var k = 0; k < 4; k++) {
      final joints = p[o + 6 + k ~/ 2].toInt();
      final weights = p[o + 8 + k ~/ 2].toInt();
      final joint = 4 * (k.isEven ? joints & 255 : joints >> 8);
      final weight = (k.isEven ? weights & 255 : weights >> 8) / 255;
      if (weight == 0) continue;
      for (var c = 0; c < 3; c++) {
        _v[c] = p[o + c] + p[o + 3 + c] * mix;
      }
      _rotate(turns, joint);
      for (var c = 0; c < 3; c++) {
        _q[c] += weight * (_v[c] + places[joint + c]);
      }
    }
  }

  /// Puts the figure [phase] of the way (0 to 1) through its move.
  void set(double phase, double mix) {
    move.find(phase, _moment);
    for (final MapEntry(key: joint, value: turn) in move.turns.entries) {
      _turnTo(turn, mix, _own, 4 * joint);
    }
    if (move.even) {
      for (final (left, right) in library.mirrored) {
        final from = 4 * left;
        _own
          ..[4 * right] = _own[from]
          ..[4 * right + 1] = -_own[from + 1]
          ..[4 * right + 2] = -_own[from + 2]
          ..[4 * right + 3] = _own[from + 3];
      }
    }
    for (final (joint, of, share) in library.eases) {
      _ease(4 * joint, 4 * of, share);
    }
    for (var j = 0; j < body.parent.length; j++) {
      _join(j, mix);
    }
    for (var s = 0; s < body.slots.length; s++) {
      _send(s, body.slots[s], mix);
    }
    _placeKit(mix);
  }

  double _between(List<Float32List> ends, int i, double mix) {
    final from = ends[0][i];
    return from + (ends[1][i] - from) * mix;
  }

  /// Number [c] of [curve] at this moment.
  double _value(FigureCurve curve, int c, double mix) {
    final FigureCurve(:first, :more, :width) = curve;
    if (!curve.moves) return first[c] + more[c] * mix;
    final FigureMoment(:at, :share) = _moment;
    var sum = 0.0;
    for (var k = 0; k < 4; k++) {
      final i = at[k] * width + c;
      sum += share[k] * (first[i] + more[i] * mix);
    }
    return sum;
  }

  /// A turn is kept as four numbers, or fewer where the rest follow: three
  /// where it is never near half way round, one where it is only about x.
  void _turnTo(FigureCurve curve, double mix, Float64List out, int o) {
    var size = 0.0;
    for (var c = 0; c < curve.width; c++) {
      final v = _value(curve, c, mix);
      out[o + c] = v;
      size += v * v;
    }
    if (curve.width < 4) {
      out[o + 3] = math.sqrt(math.max(0, 1 - size));
      return;
    }
    final k = 1 / math.sqrt(size);
    for (var c = 0; c < 4; c++) {
      out[o + c] *= k;
    }
  }

  /// Turns the joint at [o] a [share] of the way the one at [from] is.
  void _ease(int o, int from, double share) {
    final way = _own[from + 3] < 0 ? -1.0 : 1.0;
    final half = math.acos(math.min(1, _own[from + 3] * way));
    final all = math.sin(half);
    final k = way * (all < 1e-6 ? share : math.sin(share * half) / all);
    for (var c = 0; c < 3; c++) {
      _own[o + c] = _own[from + c] * k;
    }
    _own[o + 3] = math.cos(share * half);
  }

  /// Puts joint [j] in the world.
  void _join(int j, double mix) {
    final q = 4 * j;
    final up = body.parent[j];
    if (up < 0) {
      _turn.setRange(q, q + 4, _own, q);
      final k = scale(mix);
      for (var c = 0; c < 3; c++) {
        _at[3 * j + c] = _value(move.root, c, mix) / k;
      }
      return;
    }
    for (var c = 0; c < 3; c++) {
      _v[c] = _between(body.rest, 3 * j + c, mix);
    }
    _rotate(_turn, 4 * up);
    for (var c = 0; c < 3; c++) {
      _at[3 * j + c] = _at[3 * up + c] + _v[c];
    }
    if (library.keeps[j] case final kept?) {
      _turn.setRange(q, q + 4, _turn, 4 * kept);
    } else {
      _multiply(_turn, 4 * up, _own, q, 1, _turn, q);
    }
  }

  /// What takes a point from the pose it was made in to this one.
  void _send(int slot, int j, double mix) {
    final s = 4 * slot;
    _multiply(_turn, 4 * j, body.bindTurn, 4 * j, -1, turns, s);
    for (var c = 0; c < 3; c++) {
      _v[c] = _between(body.bind, 3 * j + c, mix);
    }
    _rotate(turns, s);
    for (var c = 0; c < 3; c++) {
      places[s + c] = _at[3 * j + c] - _v[c];
    }
  }

  void _placeKit(double mix) {
    final k = scale(mix);
    for (final (i, group) in move.groups.indexed) {
      _turnTo(group.turn, mix, _q, 0);
      _kitTurn.setRange(4 * i, 4 * i + 4, _q);
      for (var c = 0; c < 3; c++) {
        _kitAt[3 * i + c] = _value(group.place, c, mix) / k;
      }
    }
    var s = 4 * (body.slots.length + 1);
    for (final (:group, :far) in _held) {
      for (var c = 0; c < 4; c++) {
        turns[s + c] = _kitTurn[4 * group + c];
      }
      final rope = move.groups[group].rope;
      for (var c = 0; c < 3; c++) {
        places[s + c] = !far
            ? _kitAt[3 * group + c]
            : switch (rope!.group) {
                final other? => _kitAt[3 * other + c],
                null => rope.place[c] / k,
              };
      }
      s += 4;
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

  /// Turns [_v] by the turn at [o].
  void _rotate(List<double> q, int o) {
    final x = q[o];
    final y = q[o + 1];
    final z = q[o + 2];
    final w = q[o + 3];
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
