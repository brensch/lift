/// Every exercise's move, in one file.
///
/// The file is a JSON head (after "MOV1" and its length) that says where each
/// exercise's own numbers are, then those. A move is a path through its poses
/// and how far along it is at each moment; what every joint and piece of kit
/// does is a smooth curve over that path. Exercises that move the same share
/// their numbers.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'figure_kit.dart';

/// What a turn's and a place's whole numbers are divided by.
const _turnBy = 16384.0;
const _placeBy = 8192.0;

/// In place of a kit's number: a rope, or nothing.
const _rope = 65534;
const _nothing = 65535;

/// The exercise that is only standing there.
const standing = '_stand';

/// Numbers over a move's path, for the first shape and what the second adds.
class FigureCurve {
  final int width;

  /// Whether it changes: otherwise there is one number each.
  final bool moves;
  final Float32List first;
  final Float32List more;

  FigureCurve._(this.width, this.moves, this.first, this.more);
}

/// Where on a move's curves a moment is: the four numbers that count, and how
/// much each does.
class FigureMoment {
  final at = List.filled(4, 0);
  final share = Float64List(4);
}

/// Something that moves with a figure: its kit, or a rope to it.
class FigureGroup {
  final List<KitPart> parts;
  final FigureRope? rope;
  final FigureCurve place;
  final FigureCurve turn;

  FigureGroup._(this.parts, this.rope, this.place, this.turn);
}

/// A rope's other end: another group's place, or a still one.
class FigureRope {
  final int? group;
  final List<double> place;
  final double thick;
  final int tint;

  FigureRope._(this.group, this.place, this.thick, this.tint);
}

/// Where a small movement's picture opens: [middle], and how far above and
/// below it is seen, in the first body's metres.
class FigureClose {
  final List<double> middle;
  final double half;

  const FigureClose(this.middle, this.half);
}

class FigureMove {
  final bool _loop;

  /// The right side does what the left does.
  final bool even;

  /// Which way it is seen from as it opens, in turns of the clock's 360.
  final int view;

  /// How far down on it the camera looks as it opens, in the same.
  final int tilt;
  final int _legs;
  final int _count;

  /// When it is where along its path, and how fast it passes there.
  final List<(double, double, double)> _when;
  final Map<int, FigureCurve> turns;
  final FigureCurve root;
  final List<KitPart> kit;
  final List<FigureGroup> groups;

  /// How far through it is hardest: what a still picture shows.
  final double hardest;

  /// The part a small movement opens close on; null opens on all of it.
  final FigureClose? close;

  /// The pieces of the body on the arm or leg that only rests, in an exercise
  /// done a side at a time.
  final Set<int> resting;

  FigureMove._(
    this._loop,
    this.even,
    this.view,
    this.tilt,
    this._legs,
    this._count,
    this._when,
    this.hardest,
    this.close,
    this.resting,
    this.turns,
    this.root,
    this.kit,
    this.groups,
  );

  double get seconds => _when.last.$1;

  /// Enough moments to tell how much room it takes: ten a second, so that the
  /// top of a jump isn't missed, and never few.
  List<double> get moments {
    final count = math.max(12, (seconds * 10).ceil());
    return [hardest, for (var i = 0; i < count; i++) i / count];
  }

  /// How far along the path it is [phase] (0 to 1) of the way through.
  double _along(double phase) {
    final time = phase * seconds;
    var i = 0;
    while (i < _when.length - 2 && _when[i + 1].$1 <= time) {
      i++;
    }
    final (t, from, fast) = _when[i];
    final (next, to, faster) = _when[i + 1];
    final long = next - t;
    final p = (time - t) / long;
    final p2 = p * p;
    final p3 = p2 * p;
    if (fast == 0 && faster == 0) {
      final gentle = p3 * (10 - 15 * p + 6 * p2);
      return from + (to - from) * (0.45 * gentle + 0.55 * (3 * p2 - 2 * p3));
    }
    return from +
        (to - from) * (3 * p2 - 2 * p3) +
        long * (fast * (p - 2 * p2 + p3) + faster * (p3 - p2));
  }

  /// Finds where [phase] (0 to 1) of the way through is on every curve.
  void find(double phase, FigureMoment out) {
    final gaps = _loop ? _count : _count - 1;
    final p = _along(phase) / _legs * gaps;
    final i = _loop ? p.floor() : p.floor().clamp(0, _count - 2);
    final f = p - i;
    final g = 1 - f;
    out.share
      ..[0] = g * g * g / 6
      ..[1] = (3 * f * f * f - 6 * f * f + 4) / 6
      ..[2] = (-3 * f * f * f + 3 * f * f + 3 * f + 1) / 6
      ..[3] = f * f * f / 6;
    for (var k = 0; k < 4; k++) {
      out.at[k] = _loop ? (i + k - 1) % _count : i + k;
    }
  }
}

class _Reader {
  final ByteData _bytes;
  int _at;

  _Reader(this._bytes, this._at);

  int get small => _bytes.getInt8(_at++);

  int get byte => _bytes.getUint8(_at++);

  int get word => _bytes.getUint16((_at += 2) - 2, Endian.little);

  int get signed => _bytes.getInt16((_at += 2) - 2, Endian.little);

  double get number => _bytes.getFloat32((_at += 4) - 4, Endian.little);

  List<double> many(int count, double by) => [
    for (var i = 0; i < count; i++) signed / by,
  ];

  /// [count] numbers of each of [width], a kind at a time, put side by side.
  Float32List _rows(int width, int count, double by) {
    final out = Float32List(width * count);
    for (var c = 0; c < width; c++) {
      for (var i = 0; i < count; i++) {
        out[i * width + c] = signed / by;
      }
    }
    return out;
  }

  FigureCurve curve(int width, bool moves, int count, double by) {
    final n = moves ? count : 1;
    return FigureCurve._(
      width,
      moves,
      _rows(width, n, by),
      _rows(width, n, by),
    );
  }
}

class FigureLibrary {
  final ByteData _bytes;
  final int _start;
  final Map<String, dynamic> _moves;
  final List<dynamic> _kits;

  /// The joints that turn a share of the way another does.
  final List<(int, int, double)> eases;

  /// The joint whose turn each of these keeps.
  final Map<int, int> keeps;

  /// The left joints and the right ones they are mirrored in.
  final List<(int, int)> mirrored;

  /// The pieces of the body each muscle is, by the muscle's id.
  final Map<String, List<int>> cells;

  /// The pieces of each limb: the left arm, the right, the left leg, the right.
  final List<List<int>> limbs;

  FigureLibrary._(this._bytes, this._start, Map<String, dynamic> head)
    : _moves = head['moves'] as Map<String, dynamic>,
      _kits = head['kits'] as List,
      eases = [
        for (final [joint, of, share] in (head['ease'] as List).cast<List>())
          (joint as int, of as int, (share as num).toDouble()),
      ],
      keeps = {
        for (final [joint, of] in (head['keep'] as List).cast<List>())
          joint as int: of as int,
      },
      mirrored = [
        for (final [left, right] in (head['mirror'] as List).cast<List>())
          (left as int, right as int),
      ],
      cells = {
        for (final MapEntry(:key, :value)
            in (head['cells'] as Map<String, dynamic>).entries)
          key: List<int>.from(value as List),
      },
      limbs = [
        for (final limb in head['limbs'] as List) List<int>.from(limb as List),
      ];

  factory FigureLibrary.read(ByteData bytes) {
    final long = bytes.getUint32(4, Endian.little);
    final head = utf8.decode(
      bytes.buffer.asUint8List(bytes.offsetInBytes + 8, long),
    );
    return FigureLibrary._(
      bytes,
      8 + long,
      jsonDecode(head) as Map<String, dynamic>,
    );
  }

  Iterable<String> get keys => _moves.keys;

  bool has(String? exercise) => _moves.containsKey(exercise);

  /// What [exercise] looks like, or only standing if it has no move.
  FigureMove read(String? exercise) {
    final [at, _] = (_moves[exercise] ?? _moves[standing]!) as List;
    final r = _Reader(_bytes, _start + (at as int));
    final flags = r.byte;
    final loop = flags & 1 == 1;
    final view = r.signed;
    final tilt = r.small;
    final legs = r.byte;
    final knots = r.byte;
    final count = loop ? knots : knots + 2;
    final when = [
      for (var i = r.byte; i > 0; i--) (r.number, r.number, r.number),
    ];
    final hardest = r.number;
    final close = flags & 4 == 0
        ? null
        : FigureClose([
            for (var c = 0; c < 3; c++) r.signed / _placeBy,
          ], r.signed / _placeBy);
    final joints = [for (var i = r.byte; i > 0; i--) (r.byte, r.byte)];
    final turns = {
      for (final (joint, how) in joints)
        joint: r.curve(how & 127, how & 128 != 0, count, _turnBy),
    };
    final root = r.curve(3, r.byte == 1, count, _placeBy);
    final still = _kit(r.word);
    return FigureMove._(
      loop,
      flags & 2 != 0,
      view,
      tilt,
      legs,
      knots,
      when,
      hardest,
      close,
      {
        for (final (i, limb) in limbs.indexed)
          if (flags & 8 << i != 0) ...limb,
      },
      turns,
      root,
      still,
      [for (var i = r.byte; i > 0; i--) _group(r, count)],
    );
  }

  FigureGroup _group(_Reader r, int count) {
    final kit = r.word;
    final FigureRope? rope;
    if (kit == _rope) {
      final tint = r.byte;
      final far = r.byte;
      final [x, y, z, thick] = r.many(4, _placeBy);
      rope = FigureRope._(far == 0 ? null : far - 1, [x, y, z], thick, tint);
    } else {
      rope = null;
    }
    return FigureGroup._(
      rope == null ? _kit(kit) : const [],
      rope,
      r.curve(3, r.byte == 1, count, _placeBy),
      r.curve(4, r.byte == 1, count, _turnBy),
    );
  }

  List<KitPart> _kit(int number) {
    if (number == _nothing) return const [];
    final r = _Reader(_bytes, _start + ((_kits[number] as List)[0] as int));
    return [
      for (var i = r.byte; i > 0; i--)
        () {
          final shape = KitShape.values[r.byte];
          return (
            shape: shape,
            tint: r.byte,
            numbers: [
              for (var n = 0; n < shape.numbers; n++)
                r.signed / (_isTurn(shape, n) ? _turnBy : _placeBy),
            ],
          );
        }(),
    ];
  }

  static bool _isTurn(KitShape shape, int number) => switch (shape) {
    KitShape.box => number >= 6 && number < 10,
    KitShape.ring => number >= 3 && number < 6,
    _ => false,
  };
}
