/// Draws the figure with the phone's graphics chip, straight into a Flutter
/// image: the chip mixes the two shapes and poses every point, each muscle in one
/// flat colour, then draws a clean line wherever two meet.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_gpu/gpu.dart' as gpu;

import 'figure_data.dart';
import 'figure_library.dart';
import 'figure_pose.dart';

/// How many steps there are from a muscle that does nothing to one that does
/// the most; the kit's colours come after.
const _steps = 32;
const _kitTones = 4;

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
      other.line == line;

  @override
  int get hashCode => Object.hash(paper, most, line);
}

/// All that every figure shares: the body, the moves, and how they are drawn.
class FigureEngine {
  final FigureBody body;
  final FigureLibrary library;
  final gpu.RenderPipeline _pipeline;
  final gpu.RenderPipeline _liner;
  final gpu.UniformSlot _sceneSlot;
  final gpu.UniformSlot _cutSlot;
  final gpu.UniformSlot _piecesSlot;
  final gpu.BufferView _points;
  final gpu.BufferView _corners;
  final gpu.BufferView _whole = _upload(
    Float32List.fromList([-1, -1, 3, -1, -1, 3]),
  );

  /// What closed figures drew on, one that moves and one for stills, and when
  /// it is let go.
  final _spare = <bool, (_Canvas, Timer)>{};

  FigureEngine._(
    this.body,
    this.library,
    this._pipeline,
    this._liner,
    gpu.Shader vertex,
    gpu.Shader cut,
  ) : _sceneSlot = vertex.getUniformSlot('Scene'),
      _cutSlot = cut.getUniformSlot('Cut'),
      _piecesSlot = cut.getUniformSlot('pieces'),
      _points = _upload(body.points),
      _corners = _upload(body.corners);

  factory FigureEngine(
    gpu.ShaderLibrary shaders,
    FigureBody body,
    FigureLibrary library,
  ) {
    final vertex = shaders['FigureVertex']!;
    final cut = shaders['CutFragment']!;
    final fragment = shaders['FigureFragment']!;
    final pipeline = gpu.gpuContext.createRenderPipeline(
      vertex,
      fragment,
      vertexLayout: const gpu.VertexLayout(
        buffers: [
          gpu.VertexBuffer(
            strideInBytes: 4 * pointNumbers,
            attributes: [
              gpu.VertexAttribute(
                name: 'place',
                format: gpu.VertexFormat.float32x3,
              ),
              gpu.VertexAttribute(
                name: 'more',
                format: gpu.VertexFormat.float32x3,
                offsetInBytes: 12,
              ),
              gpu.VertexAttribute(
                name: 'joints',
                format: gpu.VertexFormat.float32x4,
                offsetInBytes: 24,
              ),
            ],
          ),
          gpu.VertexBuffer(
            strideInBytes: 4,
            attributes: [
              gpu.VertexAttribute(
                name: 'kind',
                format: gpu.VertexFormat.float32,
              ),
            ],
          ),
        ],
      ),
    );
    final cutter = gpu.gpuContext.createRenderPipeline(
      shaders['CutVertex']!,
      cut,
      vertexLayout: const gpu.VertexLayout(
        buffers: [
          gpu.VertexBuffer(
            strideInBytes: 8,
            attributes: [
              gpu.VertexAttribute(
                name: 'corner',
                format: gpu.VertexFormat.float32x2,
              ),
            ],
          ),
        ],
      ),
    );
    return FigureEngine._(body, library, pipeline, cutter, vertex, cut);
  }

  _Canvas _take(int width, int height, {required bool once}) {
    if (_spare.remove(once) case (final canvas, final letGo)?) {
      letGo.cancel();
      if (canvas.width == width && canvas.height == height) return canvas;
      canvas.dispose();
    }
    return _Canvas(width, height, once: once);
  }

  void _leave(_Canvas canvas) {
    _drop(canvas.once);
    _spare[canvas.once] = (canvas, Timer(_spared, () => _drop(canvas.once)));
  }

  void _drop(bool once) {
    if (_spare.remove(once) case (final canvas, final letGo)?) {
      letGo.cancel();
      canvas.dispose();
    }
  }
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

  static Float64List _middle(
    Float64List points,
    List<double> Function(int) of,
  ) {
    final low = [1e9, 1e9, 1e9];
    final high = [-1e9, -1e9, -1e9];
    for (var i = 0; i < points.length; i += 3) {
      final at = of(i);
      for (var c = 0; c < 3; c++) {
        low[c] = math.min(low[c], at[c]);
        high[c] = math.max(high[c], at[c]);
      }
    }
    return Float64List.fromList([
      for (var c = 0; c < 3; c++) (low[c] + high[c]) / 2,
    ]);
  }

  /// For a figure that is turned round: from every side.
  factory _Room.around(Float64List points) {
    final middle = _middle(points, (i) => points.sublist(i, i + 3));
    var wide = 0.0;
    var tall = 0.0;
    for (var i = 0; i < points.length; i += 3) {
      final x = points[i] - middle[0];
      final y = points[i + 1] - middle[1];
      final z = points[i + 2] - middle[2];
      final out = math.sqrt(x * x + z * z);
      wide = math.max(wide, out);
      // It may come round to the near side, where it looks larger.
      tall = math.max(tall, y.abs() / _reach + out);
    }
    return _Room._(middle, wide, (aspect) {
      final across = 1 / (_reach * aspect);
      return math.max(tall, wide * math.sqrt(across * across + 1));
    });
  }

  /// For one picture from one side.
  factory _Room.seen(Float64List points, double yaw, double pitch) {
    final axes = _axes(yaw, pitch);
    List<double> seen(int i) => [
      for (final axis in axes)
        axis[0] * points[i] + axis[1] * points[i + 1] + axis[2] * points[i + 2],
    ];
    final at = _middle(points, seen);
    final middle = Float64List.fromList([
      for (var c = 0; c < 3; c++)
        axes[0][c] * at[0] + axes[1][c] * at[1] + axes[2][c] * at[2],
    ]);
    var wide = 0.0;
    final tall = <double>[];
    final across = <(double, double)>[];
    for (var i = 0; i < points.length; i += 3) {
      final [x, y, z] = seen(i);
      wide = math.max(wide, (x - at[0]).abs());
      tall.add((y - at[1]).abs() / _reach + z - at[2]);
      across.add(((x - at[0]).abs() / _reach, z - at[2]));
    }
    final high = tall.reduce(math.max);
    return _Room._(
      middle,
      wide,
      (aspect) =>
          across.fold(high, (far, p) => math.max(far, p.$1 / aspect + p.$2)),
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

class _Shape {
  final gpu.BufferView points;
  final gpu.BufferView kinds;
  final gpu.BufferView corners;
  final int count;

  const _Shape(this.points, this.kinds, this.corners, this.count);
}

/// A picture to draw into, and what it is drawn through.
class _Frame {
  final ui.Image image;
  final gpu.RenderTarget target;

  const _Frame(this.image, this.target);

  factory _Frame.of(int width, int height) {
    final picture = gpu.gpuContext.createTexture(
      gpu.StorageMode.devicePrivate,
      width,
      height,
      format: gpu.gpuContext.defaultColorFormat,
    );
    return _Frame(
      picture.asImage(),
      gpu.RenderTarget.singleColor(gpu.ColorAttachment(texture: picture)),
    );
  }
}

/// How many pictures are drawn into in turn: more than Flutter ever has on
/// their way to the screen at once.
const _ring = 4;

/// How much of the picture's width and height fades out at each side, so a
/// long cable or post isn't cut off there.
const _soft = 0.03;

/// How long what a closed figure drew on waits for the next one.
const _spared = Duration(seconds: 30);

/// All that is as large as the picture. Only Dart's collector gives the
/// chip's memory back, whenever it next runs, so a figure hands this on to the
/// next instead of leaving it behind: twenty megabytes a figure at least.
class _Canvas {
  final int width;
  final int height;

  /// Whether each picture is drawn once and kept, not shown in turn.
  final bool once;

  /// The first pass's picture, twice as wide and high as what is shown: a
  /// colour and a piece a pixel.
  final gpu.Texture pieces;
  final gpu.RenderTarget posing;
  final gpu.HostBuffer passing = gpu.gpuContext.createHostBuffer(
    blockLengthInBytes: 16384,
  );

  /// The pictures drawn into, round and round: while one is on its way to
  /// the screen the next is drawn. Flutter's own surface makes a new one
  /// whenever Dart hasn't collected the last, which at 120 a second is
  /// gigabytes.
  final List<_Frame> _frames;
  int _at = 0;

  _Canvas._(this.width, this.height, this.once, this.pieces)
    : posing = gpu.RenderTarget.singleColor(
        gpu.ColorAttachment(texture: pieces),
        depthStencilAttachment: gpu.DepthStencilAttachment(
          // On the chip only: never in the phone's memory.
          texture: gpu.gpuContext.createTexture(
            gpu.StorageMode.deviceTransient,
            2 * width,
            2 * height,
            format: gpu.gpuContext.defaultDepthStencilFormat,
            enableShaderReadUsage: false,
          ),
          depthClearValue: 1,
        ),
      ),
      _frames = [
        if (!once)
          for (var i = 0; i < _ring; i++) _Frame.of(width, height),
      ];

  factory _Canvas(int width, int height, {required bool once}) => _Canvas._(
    width,
    height,
    once,
    gpu.gpuContext.createTexture(
      gpu.StorageMode.devicePrivate,
      2 * width,
      2 * height,
    ),
  );

  _Frame next() => once
      ? _Frame.of(width, height)
      : _frames[_at = (_at + 1) % _frames.length];

  void dispose() {
    for (final frame in _frames) {
      frame.image.dispose();
    }
  }
}

gpu.BufferView _upload(TypedData data) {
  final bytes = ByteData.sublistView(data);
  return gpu.BufferView(
    gpu.gpuContext.createDeviceBufferWithCopy(bytes),
    offsetInBytes: 0,
    lengthInBytes: bytes.lengthInBytes,
  );
}

class FigureRenderer {
  final FigureEngine _engine;
  final FigurePose pose;
  late _Shape _body;
  final _Shape? _kit;

  /// Whether it is drawn only once.
  final bool _once;
  final _scene = Float32List(_places + 4 * _mostJoints);

  _Canvas? _canvas;
  final _cut = Float32List(12);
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

  /// Where the view's middle is from the figure's, right and up.
  double right = 0;
  double up = 0;

  FigureRenderer._(this._engine, this.pose, this._kit, this._once)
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
    required FigureInk ink,
    bool once = false,
    double least = 0,
  }) {
    final pose = FigurePose(engine.body, engine.library, move, least: least);
    final kit = pose.kit;
    final corners = kit.corners;
    return FigureRenderer._(
        engine,
        pose,
        kit.isEmpty
            ? null
            : _Shape(
                _upload(kit.points),
                _upload(
                  Float32List.fromList([
                    for (final tint in kit.tints)
                      256.0 * (_steps + tint) + _kitPiece + tint,
                  ]),
                ),
                _upload(corners),
                corners.length,
              ),
        once,
      )
      ..shares = shares
      ..ink = ink;
  }

  /// How much of the work each muscle does, 0 to 1, by the muscle's id.
  set shares(Map<String, double> shares) {
    final body = _engine.body;
    final level = <int, double>{};
    for (final MapEntry(key: muscle, value: share) in shares.entries) {
      for (final cell in _engine.library.cells[muscle] ?? const <int>[]) {
        if (pose.move.resting.contains(cell)) continue;
        level[cell] = math.max(level[cell] ?? 0, share);
      }
    }
    // Drawn round as one only where they are the same colour.
    final rounds = <(int, int), int>{};
    final kindOf = [
      for (final (piece, cell) in body.cells.indexed)
        () {
          final tone = ((level[cell] ?? 0).clamp(0, 1) * (_steps - 1)).round();
          final round = rounds.putIfAbsent((
            body.lines[piece],
            tone,
          ), () => rounds.length + 1);
          return 256.0 * tone + round;
        }(),
    ];
    final kinds = Float32List(body.parts.length);
    for (var i = 0; i < kinds.length; i++) {
      kinds[i] = kindOf[body.parts[i]];
    }
    _body = _Shape(
      _engine._points,
      _upload(kinds),
      _engine._corners,
      body.corners.length,
    );
  }

  /// Which body it is: 0 the first shape, 1 the second.
  double get mix => _mix;

  set mix(double mix) {
    if (mix == _mix) return;
    _mix = mix;
    _room = null;
  }

  set ink(FigureInk ink) {
    void put(Float32List list, int at, ui.Color c) => list
      ..[at] = c.r
      ..[at + 1] = c.g
      ..[at + 2] = c.b;
    put(_cut, 4, ink.line);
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

  _Room get _reached => _room ??= _once
      ? _Room.seen(pose.cloud([pose.move.hardest], mix), yaw, pitch)
      : _Room.around(
          pose.cloud([
            pose.move.hardest,
            for (var i = 0; i < 12; i++) i / 12,
          ], mix),
        );

  /// How much of the figure's world the view's height takes in.
  double spans(double aspect) => 2 * math.tan(_halfView) * _away(aspect);

  /// Keeps the middle of the view on the figure.
  void keepNear() {
    final far = _reached.wide;
    right = right.clamp(-far, far);
    up = up.clamp(-far, far);
  }

  /// Draws the move at [phase] and answers the picture, [width] by [height].
  /// The picture is the renderer's own: it is drawn over in turn.
  ui.Image draw(double phase, int width, int height) {
    final canvas = _size(width, height);
    final frame = canvas.next();
    gpu.BufferView passed(Float32List numbers) =>
        canvas.passing.emplace(ByteData.sublistView(numbers));
    final middle = _middle(width / height);
    pose.set(phase, mix);
    _look(middle, width / height);
    canvas.passing.reset();
    // A submission a pass: on Vulkan a pass is open from when it is made until
    // it is submitted, and two open at once crash the phone's driver.
    final posing = gpu.gpuContext.createCommandBuffer();
    final pass = posing.createRenderPass(canvas.posing);
    pass
      ..bindPipeline(_engine._pipeline)
      ..setDepthWriteEnable(true)
      ..setDepthCompareOperation(gpu.CompareFunction.less)
      ..setCullMode(gpu.CullMode.none)
      ..bindUniform(_engine._sceneSlot, passed(_scene));
    _drawShape(pass, _body);
    if (_kit case final kit?) _drawShape(pass, kit);
    posing.submit();
    _cut
      ..[0] = smooth / width
      ..[1] = smooth / height
      ..[2] = smooth
      ..[10] = _soft
      ..[3] = line / 2
      ..[8] = 0.25 / width
      ..[9] = 0.25 / height;
    final cutting = gpu.gpuContext.createCommandBuffer();
    cutting.createRenderPass(frame.target)
      ..bindPipeline(_engine._liner)
      ..bindVertexBuffer(_engine._whole)
      ..bindUniform(_engine._cutSlot, passed(_cut))
      ..bindTexture(_engine._piecesSlot, canvas.pieces)
      ..draw(3);
    cutting.submit();
    return frame.image;
  }

  /// A picture for whoever asks to keep: drawn for nothing else.
  ui.Image keep(double phase, int width, int height) {
    // Any other's picture is drawn over.
    assert(_once);
    final image = draw(phase, width, height);
    dispose();
    return image;
  }

  void _drawShape(gpu.RenderPass pass, _Shape shape) {
    pass
      ..bindVertexBuffer(shape.points)
      ..bindVertexBuffer(shape.kinds, slot: 1)
      ..bindIndexBuffer(shape.corners, gpu.IndexType.int16)
      ..drawIndexed(shape.count);
  }

  _Canvas _size(int width, int height) {
    if (_canvas case final had?
        when had.width == width && had.height == height) {
      return had;
    }
    _canvas?.dispose();
    return _canvas = _engine._take(width, height, once: _once);
  }

  /// Draws on what [before] drew on, whose last picture stays good until this
  /// one's first: a picture let go while it is still on the screen stops an
  /// iPhone's screen for good.
  void follow(FigureRenderer before) {
    // A still draws on something else.
    assert(before._once == _once);
    _canvas = before._canvas;
    before._canvas = null;
  }

  /// Leaves what it drew on to the next figure.
  void dispose() {
    if (_canvas case final canvas?) _engine._leave(canvas);
    _canvas = null;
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
      ..setAll(_turns, pose.turns)
      ..setAll(_places, pose.places);
  }
}
