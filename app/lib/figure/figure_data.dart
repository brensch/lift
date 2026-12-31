/// The figure's files: one body between two shapes, and a file a move.
///
/// A file is a JSON header (its length first), then the lists the header
/// names. A list is stored a component at a time, each number less the one
/// before it, which squeezes to about a third.
library;

import 'dart:convert';
import 'dart:typed_data';

class _File {
  final Map<String, dynamic> head;
  final ByteData _bytes;
  final int _start;

  _File._(this.head, this._bytes, this._start);

  factory _File(ByteData bytes) {
    final length = bytes.getUint32(0, Endian.little);
    final head = utf8.decode(
      bytes.buffer.asUint8List(bytes.offsetInBytes + 4, length),
    );
    return _File._(jsonDecode(head) as Map<String, dynamic>, bytes, 4 + length);
  }

  bool has(String name) => (head['a'] as Map).containsKey(name);

  /// The list called [name], its components side by side again.
  Int32List list(String name) {
    final [type, count, width, offset, delta] =
        (head['a'] as Map)[name] as List<dynamic>;
    final size = int.parse((type as String).substring(1));
    final bits = 8 * size;
    final signed = type.startsWith('i');
    final n = count as int;
    final w = width as int;
    final out = Int32List(n * w);
    var at = _start + (offset as int);
    for (var c = 0; c < w; c++) {
      var last = 0;
      for (var i = 0; i < n; i++, at += size) {
        final raw = switch (size) {
          1 => _bytes.getUint8(at),
          2 => _bytes.getUint16(at, Endian.little),
          _ => _bytes.getUint32(at, Endian.little),
        };
        last = delta == 1 ? last + raw : raw;
        last = signed ? last.toSigned(bits) : last.toUnsigned(bits);
        out[i * w + c] = last;
      }
    }
    return out;
  }

  double number(String name) => (head[name] as num).toDouble();

  static List<Float32List> ends(Object? both) => [
    for (final end in both! as List<dynamic>) flat(end),
  ];

  static Float32List flat(Object? rows) => Float32List.fromList([
    for (final row in rows! as List<dynamic>)
      if (row is List<dynamic>)
        for (final v in row) (v as num).toDouble()
      else
        (row as num).toDouble(),
  ]);
}

/// How many numbers a point is to the graphics chip: its place, what the
/// other shape adds, its normals and shade, its joints and their weights.
const pointNumbers = 13;

/// Points packed for the graphics chip, each a run of [pointNumbers].
class _Points {
  final Float32List out;
  int _at = 0;

  _Points(int count) : out = Float32List(count * pointNumbers);

  void add(double v) => out[_at++] = v;

  /// Two numbers from 0 to 255 in one: a float keeps them whole.
  void pair(int a, int b) => add((a + 256 * b).toDouble());
}

class FigureBody {
  final Float32List points;
  final Uint16List corners;

  /// Each point's place in [cells], the model's small muscles.
  final Uint8List parts;
  final List<int> cells;
  final List<int> parent;

  /// The joints points hang on, in the order the points name them.
  final List<int> slots;

  /// Where each joint is from its parent, three numbers, at each end.
  final List<Float32List> rest;

  /// Each joint's turn, and its place at each end, in the points' own pose.
  final Float32List bindTurn;
  final List<Float32List> bind;

  /// The height standing, at each end.
  final List<double> tall;

  FigureBody._(_File f, this.points, this.parts)
    : corners = Uint16List.fromList(f.list('i')),
      cells = List<int>.from(f.head['cells'] as List),
      parent = List<int>.from(f.head['parent'] as List),
      slots = List<int>.from(f.head['slots'] as List),
      rest = _File.ends(f.head['rest']),
      bindTurn = _File.flat(f.head['bindTurn']),
      bind = _File.ends(f.head['bind']),
      tall = [for (final end in _File.ends(f.head['tall'])) end[1]];

  factory FigureBody.read(ByteData bytes) {
    final f = _File(bytes);
    final p = f.list('p');
    final d = f.list('d');
    final n = f.list('n');
    final m = f.list('m');
    final j = f.list('j');
    final w = f.list('w');
    final shade = f.list('sh');
    final centre = _File.flat(f.head['c']);
    final step = f.number('s');
    final mixStep = f.number('ds');
    final count = f.head['n'] as int;
    final out = _Points(count);
    for (var i = 0; i < count; i++) {
      for (var c = 0; c < 3; c++) {
        out.add(p[3 * i + c] * step + centre[c]);
      }
      for (var c = 0; c < 3; c++) {
        out.add(d[3 * i + c] * mixStep);
      }
      out
        ..pair(n[2 * i] + 127, n[2 * i + 1] + 127)
        ..pair(m[2 * i] + 127, m[2 * i + 1] + 127)
        ..add(shade[i] / 204)
        ..pair(j[4 * i], j[4 * i + 1])
        ..pair(j[4 * i + 2], j[4 * i + 3])
        ..pair(w[4 * i], w[4 * i + 1])
        ..pair(w[4 * i + 2], w[4 * i + 3]);
    }
    return FigureBody._(f, out.out, Uint8List.fromList(f.list('part')));
  }
}

/// What a move stands at or hangs from. It hangs on a joint of its own, the
/// one after the body's, that never moves.
class FigureKit {
  final Float32List points;
  final Uint16List corners;

  /// Each point's colour, and the colours, three numbers each.
  final List<int> tints;
  final Float32List colours;

  FigureKit._(_File f, this.points)
    : corners = Uint16List.fromList(f.list('ki')),
      tints = f.list('kt'),
      colours = _File.flat(f.head['kcols']);

  factory FigureKit._read(_File f, int joint) {
    final p = f.list('kp');
    final d = f.list('kd');
    final n = f.list('kn');
    final centre = _File.flat(f.head['kc']);
    final step = f.number('ks');
    final mixStep = f.number('kds');
    final count = p.length ~/ 3;
    final out = _Points(count);
    for (var i = 0; i < count; i++) {
      for (var c = 0; c < 3; c++) {
        out.add(p[3 * i + c] * step + centre[c]);
      }
      for (var c = 0; c < 3; c++) {
        out.add(d[3 * i + c] * mixStep);
      }
      out
        ..pair(n[2 * i] + 127, n[2 * i + 1] + 127)
        ..pair(n[2 * i] + 127, n[2 * i + 1] + 127)
        ..add(1)
        ..pair(joint, 0)
        ..pair(0, 0)
        ..pair(255, 0)
        ..pair(0, 0);
    }
    return FigureKit._(f, out.out);
  }
}

class FigureMove {
  final int frames;
  final double seconds;

  /// The joints that turn, and those that hold one turn throughout.
  final List<int> live;
  final List<int> still;

  /// Four numbers a live joint a frame at one end, and what the other adds.
  final Int16List turns;
  final Int16List turnsMore;
  final List<Float32List> stillTurns;

  /// Where the whole body is, three numbers a frame, at each end.
  final List<Float32List> root;
  final FigureKit? kit;

  FigureMove._(_File f, FigureBody body)
    : frames = f.head['frames'] as int,
      seconds = f.number('seconds'),
      live = List<int>.from(f.head['live'] as List),
      still = List<int>.from(f.head['still'] as List),
      turns = Int16List.fromList(f.list('q')),
      turnsMore = Int16List.fromList(f.list('e')),
      stillTurns = _File.ends(f.head['qs']),
      root = _File.ends(f.head['root']),
      kit = f.has('kp') ? FigureKit._read(f, body.slots.length) : null;

  factory FigureMove.read(ByteData bytes, FigureBody body) =>
      FigureMove._(_File(bytes), body);
}
