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

  /// How much more of a backside it has than it is drawn with, -1 to 1.
  double cake = 0;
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

  /// How far [cake] pushes the furthest of it, in metres: flat is flat, but
  /// there is no end to how far it goes the other way.
  double get push => cake * (cake < 0 ? 0.035 : 0.075);

  /// How high the middle of it is.
  static double seat(double mix) => 0.8 - 0.055 * mix;

  /// Moves the point in [_v] as `pushed` in figure.vert does.
  void _pushOut(double mix) {
    final push = this.push;
    if (push == 0) return;
    final (x, y, z) = (_v[0], _v[1], _v[2]);
    final (dx, dy) = (x.abs() - 0.07, y - seat(mix));
    final back = (z / 0.07).clamp(0.0, 1.0);
    final much =
        math.exp(-dx * dx / 0.0056 - dy * dy / 0.0072) *
        (1 - back * back * (3 - 2 * back));
    final (wx, wy, wz) = (x.sign * math.max(dx, 0), 0.6 * dy, z - 0.06);
    final by =
        push * much / math.max(math.sqrt(wx * wx + wy * wy + wz * wz), 0.001);
    _v
      ..[0] = x + by * wx
      ..[1] = y + by * wy
      ..[2] = z + by * wz;
  }

  /// Puts the corners of the box the head is in on the picture in [out]:
  /// left, right, bottom and top, and how far off its nearest is, through the
  /// shader's [view].
  void headIn(Float32List view, double mix, Float64List out) {
    final k = scale(mix);
    out
      ..[0] = out[2] = double.infinity
      ..[1] = out[3] = double.negativeInfinity
      ..[4] = double.infinity;
    for (final o in body.headPoints) {
      _skin(o, mix);
      double row(int r) =>
          k * (view[r] * _q[0] + view[4 + r] * _q[1] + view[8 + r] * _q[2]) +
          view[12 + r];
      final far = row(3);
      final (x, y) = (row(0) / far, row(1) / far);
      out
        ..[0] = math.min(out[0], x)
        ..[1] = math.max(out[1], x)
        ..[2] = math.min(out[2], y)
        ..[3] = math.max(out[3], y)
        ..[4] = math.min(out[4], row(2) / far);
    }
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
    final apart = _apart * math.max(_moments, phases.length) ~/ _moments;
    final step = apart * pointNumbers;
    final each = math.max(1, kit.joints.length * phases.length ~/ _corners);
    final numbers = body.points.length;
    final anchors = _anchors;
    var most = 6 * anchors.length;
    for (var i = 0; i < phases.length; i++) {
      most +=
          3 * ((numbers - i * _further % apart * pointNumbers) / step).ceil();
      most += 3 * ((kit.joints.length - i % each) / each).ceil();
    }
    final out = Float64List(most);
    var n = 0;
    for (var i = 0; i < phases.length; i++) {
      set(phases[i], mix);
      for (
        var o = i * _further % apart * pointNumbers;
        o < numbers;
        o += step
      ) {
        _skin(o, mix);
        out[n++] = _q[0] * k;
        out[n++] = _q[1] * k;
        out[n++] = _q[2] * k;
      }
    }
    final whole = _Ends()..take(out, 0, n);
    final near = _Ends()..take(out, 0, n);
    final low = Float64List.fromList(near.low);
    final high = Float64List.fromList(near.high);
    // All of the kit, and as much of it as is near the body.
    final kitAt = n;
    final all = Float64List(kit.joints.isEmpty ? 0 : most - n);
    final held = [
      for (var j = 0; j < turns.length ~/ 4; j++) kit.whole.contains(j),
    ];
    for (var moment = 0; moment < phases.length; moment++) {
      if (kit.joints.isEmpty) break;
      set(phases[moment], mix);
      for (var i = moment % each; i < kit.joints.length; i += each) {
        final joint = 4 * kit.joints[i];
        final far = held[kit.joints[i]] ? _aroundHeld : _around;
        for (var c = 0; c < 3; c++) {
          _v[c] = kit.places[3 * i + c];
        }
        _rotateSent(joint);
        for (var c = 0; c < 3; c++) {
          final at = _v[c] + places[joint + c] * k;
          all[n - kitAt] = at;
          out[n++] = math.min(math.max(at, low[c] - far), high[c] + far);
        }
      }
    }
    whole.take(all, 0, n - kitAt);
    near.take(out, kitAt, n);
    var room = near;
    if (whole.size * _fits <= near.size) {
      out.setRange(kitAt, n, all);
      room = whole;
    }
    final was = room.size;
    for (final anchor in anchors) {
      final from = n;
      for (final gap in const [-0.05, 0.05]) {
        for (final c in anchor) {
          out[n++] = c + gap;
        }
      }
      final wider = _Ends.of(room)..take(out, from, n);
      if (wider.size * _leaves <= was) {
        room = wider;
      } else {
        n = from;
      }
    }
    return Float64List.sublistView(out, 0, n);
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
      _pushOut(mix);
      _rotateSent(joint);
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
    _rotateSent(s);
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
  void _rotate(Float64List q, int o) {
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

  /// The same by one of those sent to the chip. Its own, or every number read
  /// would first be asked what kind of list it is in: thousands of points are
  /// turned as a page opens.
  void _rotateSent(int o) {
    final q = turns;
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

/// The furthest some points are each way.
class _Ends {
  final low = Float64List(3)..fillRange(0, 3, double.infinity);
  final high = Float64List(3)..fillRange(0, 3, double.negativeInfinity);

  _Ends();

  _Ends.of(_Ends other) {
    low.setAll(0, other.low);
    high.setAll(0, other.high);
  }

  /// Those from number [from] of [points] up to [to].
  void take(Float64List points, int from, int to) {
    for (var c = 0; c < 3; c++) {
      var least = low[c];
      var most = high[c];
      for (var i = from + c; i < to; i += 3) {
        final at = points[i];
        if (at < least) least = at;
        if (at > most) most = at;
      }
      low[c] = least;
      high[c] = most;
    }
  }

  /// How large a picture they need, from any side.
  double get size {
    double long(int c) => high[c] - low[c];
    return math.max(
      long(1),
      math.sqrt(math.pow(long(0), 2) + math.pow(long(2), 2)),
    );
  }
}
