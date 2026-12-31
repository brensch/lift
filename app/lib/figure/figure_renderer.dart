/// Draws the figure with the phone's graphics chip, straight into a Flutter
/// image: the chip mixes the two shapes and poses every point.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_gpu/gpu.dart' as gpu;

import 'figure_data.dart';
import 'figure_pose.dart';

/// The colours a point can be: what a muscle does in a lift, least first,
/// then the kit's own.
const _tones = 4;

/// Where each run of numbers starts in what the shader calls Scene.
const _view = 16;
const _colours = 32;
const _shape = 64;
const _turns = 68;
const _mostJoints = 108;
const _places = _turns + 4 * _mostJoints;

/// Half the camera's angle of view.
const _halfView = 14 * math.pi / 180;

/// What the figure is drawn in.
class FigureInk {
  final ui.Color line;
  final ui.Color paper;

  /// A muscle by what it does in the lift.
  final ui.Color little;
  final ui.Color some;
  final ui.Color most;

  const FigureInk({
    required this.line,
    required this.paper,
    required this.little,
    required this.some,
    required this.most,
  });
}

class _Shape {
  final gpu.BufferView points;
  final gpu.BufferView tones;
  final gpu.BufferView corners;
  final gpu.IndexType type;
  final int count;

  const _Shape(this.points, this.tones, this.corners, this.type, this.count);
}

/// The body's points and corners on the chip, once for every lift's figure.
final _bodies = Expando<(gpu.BufferView, gpu.BufferView)>();

/// A picture to draw into, and what it is drawn through.
class _Frame {
  final ui.Image image;
  final gpu.RenderTarget target;

  const _Frame(this.image, this.target);
}

/// More than Flutter ever has on their way to the screen at once.
const _ring = 4;

gpu.BufferView _upload(TypedData data) {
  final bytes = ByteData.sublistView(data);
  return gpu.BufferView(
    gpu.gpuContext.createDeviceBufferWithCopy(bytes),
    offsetInBytes: 0,
    lengthInBytes: bytes.lengthInBytes,
  );
}

class FigureRenderer {
  final FigurePose pose;
  final gpu.RenderPipeline _pipeline;
  final gpu.UniformSlot _sceneSlot;
  final gpu.UniformSlot _penSlot;
  final gpu.HostBuffer _passing = gpu.gpuContext.createHostBuffer(
    blockLengthInBytes: 16384,
  );
  final _Shape _body;
  final _Shape? _kit;
  final _scene = Float32List(_places + 4 * _mostJoints);
  final _pen = Float32List(4);

  /// The pictures drawn into, round and round: while one is on its way to
  /// the screen the next is drawn. Flutter's own surface makes a new one
  /// whenever Dart hasn't collected the last, which at 120 a second is
  /// gigabytes.
  final _frames = <_Frame>[];
  int _frame = 0;
  (Float64List, double)? _reach;

  /// The turn and tilt of the view, and how near it is.
  double yaw = 0.49;
  double pitch = 0.08;
  double near;
  double mix = 0;

  /// Where the view's middle is from the figure's, right and up.
  double right = 0;
  double up = 0;

  FigureRenderer._(
    this.pose,
    this._pipeline,
    gpu.Shader vertex,
    gpu.Shader fragment,
    this._body,
    this._kit,
    this.near,
  ) : _sceneSlot = vertex.getUniformSlot('Scene'),
      _penSlot = fragment.getUniformSlot('Pen');

  /// [used] is each small muscle's share of the lift, by the body's cells.
  factory FigureRenderer({
    required gpu.ShaderLibrary shaders,
    required FigureBody body,
    required FigureMove move,
    required Map<int, double> used,
    required FigureInk ink,
    double near = 0.74,
  }) {
    final vertex = shaders['FigureVertex']!;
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
                name: 'look',
                format: gpu.VertexFormat.float32x3,
                offsetInBytes: 24,
              ),
              gpu.VertexAttribute(
                name: 'joints',
                format: gpu.VertexFormat.float32x4,
                offsetInBytes: 36,
              ),
            ],
          ),
          gpu.VertexBuffer(
            strideInBytes: 4,
            attributes: [
              gpu.VertexAttribute(
                name: 'tone',
                format: gpu.VertexFormat.float32,
              ),
            ],
          ),
        ],
      ),
    );
    final tones = Float32List(body.parts.length);
    final toneOf = [
      for (final cell in body.cells)
        switch (used[cell] ?? 0) {
          > 0.9 => 3.0,
          > 0.4 => 2.0,
          > 0.1 => 1.0,
          _ => 0.0,
        },
    ];
    for (var i = 0; i < tones.length; i++) {
      tones[i] = toneOf[body.parts[i]];
    }
    final (points, corners) = _bodies[body] ??= (
      _upload(body.points),
      _upload(body.corners),
    );
    final kit = move.kit;
    final r = FigureRenderer._(
      FigurePose(body, move),
      pipeline,
      vertex,
      fragment,
      _Shape(
        points,
        _upload(tones),
        corners,
        gpu.IndexType.int32,
        body.corners.length,
      ),
      kit == null
          ? null
          : _Shape(
              _upload(kit.points),
              _upload(
                Float32List.fromList([
                  for (final tint in kit.tints) _tones + tint.toDouble(),
                ]),
              ),
              _upload(kit.corners),
              gpu.IndexType.int16,
              kit.corners.length,
            ),
      near,
    );
    r._kitColours(kit);
    r.ink = ink;
    return r;
  }

  void _kitColours(FigureKit? kit) {
    if (kit == null) return;
    for (var i = 0; i < kit.colours.length; i++) {
      _scene[_colours + 4 * _tones + i ~/ 3 * 4 + i % 3] = kit.colours[i];
    }
  }

  set ink(FigureInk ink) {
    void put(Float32List list, int at, ui.Color c) => list
      ..[at] = c.r
      ..[at + 1] = c.g
      ..[at + 2] = c.b;
    put(_pen, 0, ink.line);
    final tones = [ink.paper, ink.little, ink.some, ink.most];
    for (var t = 0; t < _tones; t++) {
      put(_scene, _colours + 4 * t, tones[t]);
    }
  }

  /// How far the camera is, for a view [aspect] times as wide as high.
  double _away(double aspect) =>
      near * _reached.$2 / math.sin(_halfView) / math.min(1, aspect * 1.15);

  (Float64List, double) get _reached => _reach ??= pose.reach(mix);

  /// How much of the figure's world the view's height takes in.
  double spans(double aspect) => 2 * math.tan(_halfView) * _away(aspect);

  /// Keeps the middle of the view on the figure.
  void keepNear() {
    final far = _reached.$2;
    right = right.clamp(-far, far);
    up = up.clamp(-far, far);
  }

  /// Draws the move at [phase] and answers the picture, [width] by [height].
  /// The picture is the renderer's own: it is drawn over in turn.
  ui.Image draw(double phase, int width, int height) {
    _size(width, height);
    final frame = _frames[_frame = (_frame + 1) % _ring];
    final (middle, _) = _reached;
    pose.set(phase, mix);
    _look(middle, width / height);
    _passing.reset();
    final commands = gpu.gpuContext.createCommandBuffer();
    final pass = commands.createRenderPass(frame.target);
    pass
      ..bindPipeline(_pipeline)
      ..setDepthWriteEnable(true)
      ..setDepthCompareOperation(gpu.CompareFunction.less)
      ..setCullMode(gpu.CullMode.none)
      ..bindUniform(_sceneSlot, _pass(_scene))
      ..bindUniform(_penSlot, _pass(_pen));
    _drawShape(pass, _body);
    if (_kit case final kit?) _drawShape(pass, kit);
    commands.submit();
    return frame.image;
  }

  gpu.BufferView _pass(Float32List numbers) =>
      _passing.emplace(ByteData.sublistView(numbers));

  void _drawShape(gpu.RenderPass pass, _Shape shape) {
    pass
      ..bindVertexBuffer(shape.points)
      ..bindVertexBuffer(shape.tones, slot: 1)
      ..bindIndexBuffer(shape.corners, shape.type)
      ..drawIndexed(shape.count);
  }

  void _size(int width, int height) {
    if (_frames.firstOrNull?.image case final had?
        when had.width == width && had.height == height) {
      return;
    }
    dispose();
    final context = gpu.gpuContext;
    // Four samples a pixel, on the chip only: never in the phone's memory.
    gpu.Texture layer(gpu.PixelFormat format) => context.createTexture(
      gpu.StorageMode.deviceTransient,
      width,
      height,
      format: format,
      sampleCount: 4,
      enableShaderReadUsage: false,
    );
    final colour = layer(context.defaultColorFormat);
    final depth = layer(context.defaultDepthStencilFormat);
    for (var i = 0; i < _ring; i++) {
      final picture = context.createTexture(
        gpu.StorageMode.devicePrivate,
        width,
        height,
        format: context.defaultColorFormat,
      );
      _frames.add(
        _Frame(
          picture.asImage(),
          gpu.RenderTarget.singleColor(
            gpu.ColorAttachment(
              texture: colour,
              resolveTexture: picture,
              storeAction: gpu.StoreAction.multisampleResolve,
            ),
            depthStencilAttachment: gpu.DepthStencilAttachment(
              texture: depth,
              depthClearValue: 1,
            ),
          ),
        ),
      );
    }
  }

  /// Lets its pictures go.
  void dispose() {
    for (final frame in _frames) {
      frame.image.dispose();
    }
    _frames.clear();
  }

  void _look(Float64List middle, double aspect) {
    final focal = 1 / math.tan(_halfView);
    final away = _away(aspect);
    final cy = math.cos(yaw);
    final sy = math.sin(yaw);
    final cp = math.cos(pitch);
    final sp = math.sin(pitch);
    final back = [sy * cp, sp, cy * cp];
    final across = [cy, 0.0, -sy];
    final over = [-sp * sy, cp, -sp * cy];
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
    final axes = [across, over, back];
    for (var c = 0; c < 4; c++) {
      double view(int r) => c < 3 ? axes[r][c] : -dot(axes[r], eye);
      _scene
        ..[4 * c] = sx * view(0)
        ..[4 * c + 1] = focal * view(1)
        ..[4 * c + 2] = depth * view(2) + (c == 3 ? depth * close : 0)
        ..[4 * c + 3] = -view(2);
      for (var r = 0; r < 3; r++) {
        _scene[_view + 4 * c + r] = view(r);
      }
    }
    _scene
      ..[_view + 15] = 1
      ..[_shape] = mix
      ..[_shape + 1] = pose.scale(mix)
      ..setAll(_turns, pose.turns)
      ..setAll(_places, pose.places);
  }
}
