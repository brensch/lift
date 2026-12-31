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

  static Float32List flat(Object? rows) => Float32List.fromList([
    for (final row in rows! as List<dynamic>)
      if (row is List<dynamic>)
        for (final v in row) (v as num).toDouble()
      else
        (row as num).toDouble(),
  ]);
}

int _two(int low, int high) => (low & 0xffff) | (high & 0xffff) << 16;
int _four(int a, int b, int c, int d) =>
    (a & 255) | (b & 255) << 8 | (c & 255) << 16 | (d & 255) << 24;

/// How many bytes a point takes for the graphics chip.
const pointStride = 28;

class FigureBody {
  final Uint32List points;
  final Uint32List corners;

  /// Each point's place in [cells], the model's small muscles.
  final Uint8List parts;
  final List<int> cells;
  final Float32List centre;
  final double step;
  final double mixStep;
  final Float32List grey;
  final List<int> parent;

  /// Seven numbers a joint (place, turn), at each end.
  final List<Float32List> rest;

  /// Twelve numbers a joint, at each end.
  final List<Float32List> inverse;

  /// The lowest point and the height standing, at each end.
  final List<Float32List> tall;

  FigureBody._(_File f, this.points, this.parts)
    : corners = Uint32List.fromList(f.list('i')),
      cells = List<int>.from(f.head['cells'] as List),
      centre = _File.flat(f.head['c']),
      step = f.number('s'),
      mixStep = f.number('ds'),
      grey = _File.flat(f.head['grey']),
      parent = List<int>.from(f.head['parent'] as List),
      rest = [_File.flat(f.head['restA']), _File.flat(f.head['restB'])],
      inverse = [_File.flat(f.head['invA']), _File.flat(f.head['invB'])],
      tall = [
        for (final end in f.head['tall'] as List<dynamic>) _File.flat(end),
      ];

  factory FigureBody.read(ByteData bytes) {
    final f = _File(bytes);
    final p = f.list('p');
    final d = f.list('d');
    final n = f.list('n');
    final m = f.list('m');
    final j = f.list('j');
    final w = f.list('w');
    final shade = f.list('sh');
    final count = f.head['n'] as int;
    final out = Uint32List(count * 7);
    for (var i = 0; i < count; i++) {
      final o = 7 * i;
      final a = 3 * i;
      final b = 2 * i;
      final c = 4 * i;
      out[o] = _two(p[a], p[a + 1]);
      out[o + 1] = _two(p[a + 2], d[a]);
      out[o + 2] = _two(d[a + 1], d[a + 2]);
      out[o + 3] = _four(n[b], n[b + 1], m[b], m[b + 1]);
      out[o + 4] = _four(j[c], j[c + 1], j[c + 2], j[c + 3]);
      out[o + 5] = _four(w[c], w[c + 1], w[c + 2], w[c + 3]);
      out[o + 6] = shade[i];
    }
    return FigureBody._(f, out, Uint8List.fromList(f.list('part')));
  }
}

/// What a move stands at or hangs from.
class FigureKit {
  final Uint32List points;
  final Uint16List corners;
  final Float32List centre;
  final double step;
  final double mixStep;

  FigureKit._(_File f, this.points)
    : corners = Uint16List.fromList(f.list('ki')),
      centre = _File.flat(f.head['kc']),
      step = f.number('ks'),
      mixStep = f.number('kds');

  factory FigureKit._read(_File f) {
    final p = f.list('kp');
    final d = f.list('kd');
    final c = f.list('kcol');
    final out = Uint32List(p.length ~/ 3 * 7);
    for (var a = 0, o = 0; a < p.length; a += 3, o += 7) {
      out[o] = _two(p[a], p[a + 1]);
      out[o + 1] = _two(p[a + 2], d[a]);
      out[o + 2] = _two(d[a + 1], d[a + 2]);
      out[o + 3] = _four(c[a], c[a + 1], c[a + 2], 0);
    }
    return FigureKit._(f, out);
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

  FigureMove._(_File f)
    : frames = f.head['frames'] as int,
      seconds = f.number('seconds'),
      live = List<int>.from(f.head['live'] as List),
      still = List<int>.from(f.head['still'] as List),
      turns = Int16List.fromList(f.list('q')),
      turnsMore = Int16List.fromList(f.list('e')),
      stillTurns = [
        for (final end in f.head['qs'] as List<dynamic>) _File.flat(end),
      ],
      root = [
        for (final end in f.head['root'] as List<dynamic>) _File.flat(end),
      ],
      kit = f.has('kp') ? FigureKit._read(f) : null;

  factory FigureMove.read(ByteData bytes) => FigureMove._(_File(bytes));
}
