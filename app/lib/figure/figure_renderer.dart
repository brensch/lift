/// Draws the figure with the phone's graphics chip, straight into a Flutter
/// image: the chip mixes the two shapes and poses every point, each muscle in one
/// flat colour, then draws a clean line wherever two meet.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../services/app_logger.dart';
import 'figure_chip.dart';
import 'figure_data.dart';
import 'figure_library.dart';
import 'figure_pose.dart';

/// How many steps there are from a muscle that does nothing to one that does
/// the most; the kit's colours come after.
const _steps = 32;

/// What a striped muscle's tone is more by.
const _striped = 64;
const _kitTones = 4;

/// How orange a muscle is that does hardly anything: seen at once beside one
/// that does nothing.
const _least = 0.3;

/// The share of a muscle that does nothing but is one of those asked about: it
/// is tinted, far paler than one that does anything, so where it is shows.
const figureAsked = -1.0;
const _asked = 0.12;

/// How orange a muscle that does [share] of the most is, 0 to 1.
double figureTone(double share) => switch (share) {
  < 0 => _asked,
  0 => 0,
  _ => _least + (1 - _least) * math.min(share, 1),
};

/// Where each run of numbers starts in what the shader calls Scene.
const _colours = 16;
const _shape = _colours + 4 * (2 + _kitTones);
const _turns = _shape + 4;
const _mostJoints = 116;
const _places = _turns + 4 * _mostJoints;

/// The kit's first piece, after any of the body's: one a colour.
const _kitPiece = 256 - _kitTones;

/// Half the camera's angle of view.
const _halfView = 14 * math.pi / 180;

/// What a figure is drawn for: the one a page is about, which turns; a picture
/// drawn once; or a list's row, small and seen from one side all through its
/// move.
enum FigureUse { page, still, row }

/// How many rows' worth is kept for the next rows: about a screen of them.
const _spareRows = 12;

/// What the figure is drawn in.
class FigureInk {
  /// A muscle that does nothing, and one that does the most.
  final ui.Color paper;
  final ui.Color most;
  final ui.Color line;

  /// Its kit: steel, what is dark, pads, and marks.
  final List<ui.Color> kit;

  const FigureInk({
    required this.paper,
    required this.most,
    required this.line,
    required this.kit,
  }) : assert(kit.length == _kitTones);

  @override
  bool operator ==(Object other) =>
      other is FigureInk &&
      other.paper == paper &&
      other.most == most &&
      other.line == line &&
      listEquals(other.kit, kit);

  @override
  int get hashCode => Object.hash(paper, most, line, Object.hashAll(kit));
}

/// All that every figure shares: the body, the moves, and what draws them.
class FigureEngine {
  final FigureChip chip;
  final FigureBody body;
  final FigureLibrary library;

  /// What closed figures drew on, by what for, and when it is let go.
  final _spare = <FigureUse, (List<_Canvas>, Timer)>{};

  FigureEngine(this.chip, this.body, this.library);

  /// Each emoji made ready for a head, or on its way.
  final _faces = <String, FigureFace>{};
  final _making = <String, Future<void>>{};

  /// Makes [emoji] ready; none where it can't be.
  Future<void> dress(String emoji) async {
    if (emoji.isEmpty || _faces.containsKey(emoji)) return;
    await (_making[emoji] ??= () async {
      try {
        _faces[emoji] = await chip.face(emoji);
      } catch (e) {
        AppLogger.instance.warn('Figure', 'no face for the head', error: e);
      }
    }());
  }

  _Canvas _take(int width, int height, FigureUse use) {
    final waiting = _spare[use]?.$1;
    if (waiting != null && waiting.isNotEmpty) {
      final last = waiting.last;
      if (last.width == width && last.height == height) {
        return waiting.removeLast();
      }
      _drop(use);
    }
    return _Canvas(chip, width, height, use);
  }

  void _leave(_Canvas canvas) {
    final use = canvas.use;
    final most = use == FigureUse.row ? _spareRows : 1;
    final had = _spare[use]?.$1;
    final fits =
        had != null &&
        had.length < most &&
        had.every((c) => c.width == canvas.width && c.height == canvas.height);
    // A row more than is kept isn't worth the others.
    if (had != null && !fits && use == FigureUse.row && had.length >= most) {
      return canvas.dispose();
    }
    if (!fits) _drop(use);
    final waiting = fits ? had : <_Canvas>[];
    waiting.add(canvas);
    _spare[use]?.$2.cancel();
    _spare[use] = (waiting, Timer(_spared, () => _drop(use)));
  }

  void _drop(FigureUse use) {
    if (_spare.remove(use) case (final waiting, final letGo)?) {
      letGo.cancel();
      for (final canvas in waiting) {
        canvas.dispose();
      }
    }
  }

  /// Lets go what waits for the next figure: the phone is short of memory.
  void letGo() => _spare.keys.toList().forEach(_drop);
}

/// How much room what is drawn takes, and from how far it is all seen.
class _Room {
  final Float64List middle;

  /// The furthest anything is from the middle, about upright.
  final double wide;

  /// How far off each point needs the camera to be, for its height and for
  /// its place across a square view.
  final double Function(double aspect) away;

  const _Room._(this.middle, this.wide, this.away);

  static final _reach = math.tan(_halfView);

  /// For a figure that is turned round: from every side, looked down on by
  /// [pitch] as it opens.
  factory _Room.around(Float64List points, double pitch) {
    final down = math.sin(pitch);
    final level = math.cos(pitch);
    final low = Float64List(3)..fillRange(0, 3, 1e9);
    final high = Float64List(3)..fillRange(0, 3, -1e9);
    for (var i = 0; i < points.length; i++) {
      final at = points[i];
      final c = i % 3;
      if (at < low[c]) low[c] = at;
      if (at > high[c]) high[c] = at;
    }
    final middle = Float64List(3);
    for (var c = 0; c < 3; c++) {
      middle[c] = (low[c] + high[c]) / 2;
    }
    var wide = 0.0;
    var tall = 0.0;
    for (var i = 0; i < points.length; i += 3) {
      final x = points[i] - middle[0];
      final y = points[i + 1] - middle[1];
      final z = points[i + 2] - middle[2];
      final out = math.sqrt(x * x + z * z);
      if (out > wide) wide = out;
      // It may come round to the near side, where it looks larger and lower.
      final fore = (y * level - out * down).abs() / _reach;
      final aft = (y * level + out * down).abs() / _reach;
      tall = math.max(tall, fore + out * level + y * down);
      tall = math.max(tall, aft - out * level + y * down);
    }
    return _Room._(middle, wide, (aspect) {
      final across = 1 / (_reach * aspect);
      return math.max(tall, wide * math.sqrt(across * across + 1));
    });
  }

  /// For a figure seen from one side.
  factory _Room.seen(Float64List points, double yaw, double pitch) {
    final axes = _axes(yaw, pitch);
    // Each point across the view, up it and towards the eye.
    final seen = Float64List(points.length);
    final low = Float64List(3)..fillRange(0, 3, 1e9);
    final high = Float64List(3)..fillRange(0, 3, -1e9);
    for (var c = 0; c < 3; c++) {
      final [x, y, z] = axes[c];
      for (var i = 0; i < points.length; i += 3) {
        final at = x * points[i] + y * points[i + 1] + z * points[i + 2];
        seen[i + c] = at;
        if (at < low[c]) low[c] = at;
        if (at > high[c]) high[c] = at;
      }
    }
    final at = [for (var c = 0; c < 3; c++) (low[c] + high[c]) / 2];
    var tall = 0.0;
    for (var i = 0; i < seen.length; i += 3) {
      tall = math.max(
        tall,
        (seen[i + 1] - at[1]).abs() / _reach + seen[i + 2] - at[2],
      );
    }
    return _Room._(
      Float64List.fromList([
        for (var c = 0; c < 3; c++)
          axes[0][c] * at[0] + axes[1][c] * at[1] + axes[2][c] * at[2],
      ]),
      (high[0] - low[0]) / 2,
      (aspect) {
        var far = tall;
        for (var i = 0; i < seen.length; i += 3) {
          final across = (seen[i] - at[0]).abs() / _reach / aspect;
          far = math.max(far, across + seen[i + 2] - at[2]);
        }
        return far;
      },
    );
  }
}

/// Which way is across the view, up it and towards the eye.
List<List<double>> _axes(double yaw, double pitch) {
  final cy = math.cos(yaw);
  final sy = math.sin(yaw);
  final cp = math.cos(pitch);
  final sp = math.sin(pitch);
  return [
    [cy, 0, -sy],
    [-sp * sy, cp, -sp * cy],
    [sy * cp, sp, cy * cp],
  ];
}

/// How many pictures are drawn into in turn: more than Flutter ever has on
/// their way to the screen at once.
const _ring = 4;

/// How much of the picture's width and height is left free at each side. A
/// still fades out there, so a long cable or post isn't cut off; one that moves
/// is as wide as the page, between two lines, and ends sharp.
const _soft = 0.03;

/// As good as no fade: the shader divides by it.
const _sharp = 1e-6;

/// How much of the figure is seen around a muscle come in on, how small a
/// share of the whole view that has to be to come in at all, and how near.
const _around = 2.6;
const _small = 0.45;
const _closest = 0.28;

/// How long what a closed figure drew on waits for the next one.
const _spared = Duration(seconds: 30);

/// All that is as large as the picture. Only Dart's collector gives the
/// chip's memory back, whenever it next runs, so a figure hands this on to the
/// next instead of leaving it behind: twenty megabytes a figure at least.
class _Canvas {
  final FigureChip _chip;
  final int width;
  final int height;

  final FigureUse use;

  /// Whether each picture is drawn once and kept, not shown in turn.
  bool get once => use == FigureUse.still;

  final FigurePass pass;

  /// The pictures drawn into, round and round: while one is on its way to
  /// the screen the next is drawn. Flutter's own surface makes a new one
  /// whenever Dart hasn't collected the last, which at 120 a second is
  /// gigabytes. One given away is made again when its turn comes.
  final List<FigureFrame?> _frames;
  int _at = 0;

  _Canvas(this._chip, this.width, this.height, this.use)
    : pass = _chip.pass(width, height),
      _frames = [
        if (use != FigureUse.still)
          for (var i = 0; i < _ring; i++) _chip.frame(width, height),
      ];

  FigureFrame next() {
    if (once) return _chip.frame(width, height);
    _at = (_at + 1) % _frames.length;
    return _frames[_at] ??= _chip.frame(width, height);
  }

  /// The picture drawn last, no longer this one's to draw over or let go.
  ui.Image? give() {
    final last = _frames[_at];
    _frames[_at] = null;
    return last?.image;
  }

  void dispose() {
    for (final frame in _frames) {
      frame?.image.dispose();
    }
  }
}

class FigureRenderer {
  final FigureEngine _engine;
  final FigurePose pose;
  late FigureShape _body;
  final FigureShape? _kit;

  final FigureUse _use;
  final _scene = Float32List(_places + 4 * _mostJoints);

  /// What it draws on, its last picture the one shown.
  _Canvas? _canvas;

  /// The picture shown while it [rest]s.
  ui.Image? _kept;
  final _cut = Float32List(20);

  /// How large the emoji is beside the head it is in place of.
  static const _faceShare = 1.4;

  final _head = Float64List(5);
  double _headPiece = 0;

  /// The emoji on its head, once the engine has it ready; none when empty.
  String face = '';
  _Room? _room;
  double _mix = 0;

  /// The turn and tilt of the view, and how near it is.
  double yaw;
  double pitch;
  double near = 1;

  /// How wide the lines are, and how far around a pixel is looked at to
  /// smooth them, in the picture's pixels.
  double line = 2;
  double smooth = 4;

  /// How far it is across from one stripe to the next, in the same.
  double stripe = 16;

  /// Where the view's middle is from the figure's, right and up.
  double right = 0;
  double up = 0;

  FigureRenderer._(this._engine, this.pose, this._kit, this._use)
    : yaw = pose.move.view * math.pi / 180,
      pitch = pose.move.tilt * math.pi / 180 {
    if (pose.kit.isEmpty) return;
    // Else it is more kit than the chip has room for.
    assert(pose.turns.length <= 4 * _mostJoints);
  }

  factory FigureRenderer(
    FigureEngine engine,
    FigureMove move, {
    required Map<String, double> shares,
    Set<String> striped = const {},
    required FigureInk ink,
    FigureUse use = FigureUse.page,
    double least = 0,
  }) {
    final pose = FigurePose(engine.body, engine.library, move, least: least);
    final kit = pose.kit;
    return FigureRenderer._(
        engine,
        pose,
        kit.isEmpty
            ? null
            : engine.chip.kit(
                kit.points,
                Float32List.fromList([
                  for (final tint in kit.tints)
                    256.0 * (_steps + tint) + _kitPiece + tint,
                ]),
                kit.corners,
              ),
        use,
      )
      ..colour(shares, striped)
      ..ink = ink;
  }

  /// How much of the work each muscle does, 0 to 1, by the muscle's id, and
  /// which of them are [striped].
  void colour(Map<String, double> shares, [Set<String> striped = const {}]) {
    final body = _engine.body;
    final level = <int, double>{};
    for (final MapEntry(key: muscle, value: share) in shares.entries) {
      for (final cell in _engine.library.cells[muscle] ?? const <int>[]) {
        if (pose.move.resting.contains(cell)) continue;
        level[cell] = math.max(level[cell] ?? share, share);
      }
    }
    final lined = {
      for (final muscle in striped) ...?_engine.library.cells[muscle],
    };
    // Drawn round as one only where they are the same colour.
    final rounds = <(int, int), int>{};
    final kindOf = [
      for (final (piece, cell) in body.cells.indexed)
        () {
          final tone =
              (figureTone(level[cell] ?? 0) * (_steps - 1)).round() +
              (lined.contains(cell) ? _striped : 0);
          final round = rounds.putIfAbsent((
            body.lines[piece],
            tone,
          ), () => rounds.length + 1);
          return 256.0 * tone + round;
        }(),
    ];
    _headPiece = kindOf[body.head] % 256;
    final kinds = Float32List(body.parts.length);
    for (var i = 0; i < kinds.length; i++) {
      kinds[i] = kindOf[body.parts[i]];
    }
    _body = _engine.chip.body(kinds);
  }

  /// Which body it is: 0 the first shape, 1 the second.
  double get mix => _mix;

  set mix(double mix) {
    if (mix == _mix) return;
    _mix = mix;
    _room = null;
  }

  /// How much of a backside it has: -1 to 1, 0 as it is drawn.
  double get cake => pose.cake;

  set cake(double cake) {
    if (cake == pose.cake) return;
    pose.cake = cake;
    _room = null;
  }

  set ink(FigureInk ink) {
    void put(Float32List list, int at, ui.Color c) => list
      ..[at] = c.r
      ..[at + 1] = c.g
      ..[at + 2] = c.b;
    put(_cut, 4, ink.line);
    put(_cut, 17, ink.paper);
    for (final (i, tone) in [ink.paper, ink.most, ...ink.kit].indexed) {
      put(_scene, _colours + 4 * i, tone);
    }
  }

  /// How far the camera is, for a view [aspect] times as wide as high.
  double _away(double aspect) => near * _opens(aspect) / (1 - 2 * _soft);

  /// How far the camera is as it opens.
  double _opens(double aspect) => switch (pose.move.close) {
    null => _reached.away(aspect),
    final close =>
      close.half * pose.scale(mix) / _Room._reach / math.min(1, aspect),
  };

  /// How much further off than it opens all of the figure is seen.
  double whole(double aspect) => pose.move.close == null
      ? 1
      : math.max(1, _reached.away(aspect) / _opens(aspect));

  /// What the view turns about: the figure's middle, or the small part it
  /// opens close on until it is left behind.
  Float64List _middle(double aspect) {
    final close = pose.move.close;
    final all = _reached.middle;
    if (close == null) return all;
    final left = whole(aspect);
    final t = left > 1 ? ((near - 1) / (left - 1)).clamp(0.0, 1.0) : 0.0;
    final k = pose.scale(mix);
    return Float64List.fromList([
      for (var c = 0; c < 3; c++) close.middle[c] * k * (1 - t) + all[c] * t,
    ]);
  }

  _Room get _reached => _room ??= switch (_use) {
    FigureUse.still => _Room.seen(
      pose.cloud([pose.move.hardest], mix),
      yaw,
      pitch,
    ),
    FigureUse.row => _Room.seen(pose.cloud(pose.move.moments, mix), yaw, pitch),
    FigureUse.page => _Room.around(
      pose.cloud(pose.move.moments, mix),
      // As it opens, or it would grow and shrink as it is tipped.
      pose.move.tilt * math.pi / 180,
    ),
  };

  /// How much of the figure's world the view's height takes in.
  double spans(double aspect) => 2 * math.tan(_halfView) * _away(aspect);

  /// How far round to look from to see [muscles], near [from]: from there or
  /// from right behind where that will do, else from between the two.
  double facing(Iterable<String> muscles, double from) {
    const turn = math.pi / 4;
    return pose.seenBest(
      {for (final m in muscles) ...?_engine.library.cells[m]},
      pose.move.hardest,
      mix,
      [
        for (final k in const [0, 4, 1, -1, 3, -3, 2, -2]) from + k * turn,
      ],
    );
  }

  /// Comes in on [muscles] at [phase] where they are too small to make out
  /// with all of the figure in view; those on both sides, on one of them.
  void closeOn(Iterable<String> muscles, double phase, double aspect) {
    final at = pose.cloudOf(
      {for (final m in muscles) ...?_engine.library.cells[m]},
      phase,
      mix,
    );
    if (at.isEmpty) return;
    final axes = _axes(yaw, pitch);
    final middle = _middle(aspect);
    double seen(int axis, int i) => [
      for (var c = 0; c < 3; c++) axes[axis][c] * (at[i + c] - middle[c]),
    ].reduce((a, b) => a + b);
    (double, double) reach(int axis) {
      var low = double.infinity;
      var high = double.negativeInfinity;
      for (var i = 0; i < at.length; i += 3) {
        low = math.min(low, seen(axis, i));
        high = math.max(high, seen(axis, i));
      }
      return (low, high);
    }

    final (left, end) = reach(0);
    final (low, high) = reach(1);
    final needs = _around * math.max(high - low, (end - left) / aspect);
    final share = needs / spans(aspect);
    if (share > _small) return;
    near *= math.max(share, _closest);
    right = (left + end) / 2;
    up = (low + high) / 2;
  }

  /// Keeps the middle of the view on the figure.
  void keepNear() {
    final far = _reached.wide;
    right = right.clamp(-far, far);
    up = up.clamp(-far, far);
  }

  /// Draws the move at [phase] and answers the picture, [width] by [height].
  /// The picture is the renderer's own: it is drawn over in turn. When this
  /// throws, what was drawn before is as it was.
  ui.Image draw(double phase, int width, int height) {
    final had = _canvas;
    final fits = had != null && had.width == width && had.height == height;
    final canvas = fits ? had : _engine._take(width, height, _use);
    final FigureFrame frame;
    try {
      frame = canvas.next();
      _paint(canvas.pass, frame, phase, width, height);
    } catch (_) {
      if (!fits) canvas.dispose();
      rethrow;
    }
    _canvas = canvas;
    if (had != null && !fits) _afterThis(had.dispose);
    if (_kept case final kept?) _afterThis(kept.dispose);
    _kept = null;
    return frame.image;
  }

  /// Lets go a picture once the one in its place is on the screen: gone while
  /// it is still shown stops an iPhone's screen for good.
  static void _afterThis(ui.VoidCallback letGo) =>
      SchedulerBinding.instance.addPostFrameCallback((_) => letGo());

  void _paint(
    FigurePass pass,
    FigureFrame frame,
    double phase,
    int width,
    int height,
  ) {
    final aspect = width / height;
    final middle = _middle(aspect);
    pose.set(phase, mix);
    _look(middle, aspect);
    final worn = _engine._faces[this.face];
    if (worn != null) pose.headIn(_scene, mix, _head);
    final [left, right, bottom, top, near] = _head;
    _scene
      ..[_colours + 3] = worn == null ? -1 : _headPiece
      ..[_colours + 7] = worn == null ? -1 : near;
    // A square somewhat larger than the head. By how much of the picture that
    // is: it stays about the same as it turns, and so does the emoji.
    final face =
        _faceShare *
        math.sqrt((right - left) * width * (top - bottom) * height) /
        4;
    _cut
      ..[0] = smooth / width
      ..[1] = smooth / height
      ..[2] = smooth
      ..[10] = _use == FigureUse.page ? _sharp : _soft
      ..[3] = line / 2
      ..[7] = stripe
      ..[8] = 0.25 / width
      ..[9] = 0.25 / height
      ..[12] = 0.5 + (left + right) / 4
      ..[13] = 0.5 - (bottom + top) / 4
      ..[14] = math.max(face / width, 1e-6)
      ..[15] = math.max(face / height, 1e-6)
      ..[16] = worn == null ? 0 : 1;
    _engine.chip.draw(pass, frame, [_body, ?_kit], _scene, _cut, worn);
  }

  /// A picture for whoever asks to keep: drawn for nothing else.
  ui.Image keep(double phase, int width, int height) {
    // Any other's picture is drawn over.
    assert(_use == FigureUse.still);
    final image = draw(phase, width, height);
    dispose();
    return image;
  }

  /// Draws on what [before] drew on, whose last picture stays good until this
  /// one's first is in its place.
  void follow(FigureRenderer before) {
    // A still draws on something else.
    assert(before._use == _use);
    _canvas = before._canvas;
    _kept = before._kept;
    before
      .._canvas = null
      .._kept = null;
  }

  /// Keeps only the picture shown and leaves what it drew on to the next
  /// figure, until it draws again: another page is over it.
  void rest() {
    final canvas = _canvas;
    if (canvas == null) return;
    _kept = canvas.give();
    _canvas = null;
    _engine._leave(canvas);
  }

  /// Leaves what it drew on to the next figure.
  void dispose() {
    if (_canvas case final canvas?) _engine._leave(canvas);
    _canvas = null;
    _kept?.dispose();
    _kept = null;
  }

  void _look(Float64List middle, double aspect) {
    final focal = 1 / math.tan(_halfView);
    final away = _away(aspect);
    final axes = _axes(yaw, pitch);
    final [across, over, back] = axes;
    final eye = [
      for (var c = 0; c < 3; c++)
        middle[c] + across[c] * right + over[c] * up + back[c] * away,
    ];
    double dot(List<double> a, List<double> b) =>
        a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
    final close = away * 0.2;
    final far = away * 4;
    final sx = focal / aspect;
    final depth = far / (close - far);
    for (var c = 0; c < 4; c++) {
      double view(int r) => c < 3 ? axes[r][c] : -dot(axes[r], eye);
      _scene
        ..[4 * c] = sx * view(0)
        ..[4 * c + 1] = focal * view(1)
        ..[4 * c + 2] = depth * view(2) + (c == 3 ? depth * close : 0)
        ..[4 * c + 3] = -view(2);
    }
    _scene
      ..[_shape] = mix
      ..[_shape + 1] = pose.scale(mix)
      ..[_shape + 2] = pose.push
      ..[_shape + 3] = FigurePose.seat(mix)
      ..setAll(_turns, pose.turns)
      ..setAll(_places, pose.places);
  }
}
