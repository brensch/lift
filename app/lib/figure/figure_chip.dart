/// What draws the figure's shapes: the phone's graphics chip, behind what a
/// test can stand in for.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_gpu/gpu.dart' as gpu;

import 'figure_data.dart';
import 'figure_face.dart';

/// Points the chip holds, and how they join.
abstract interface class FigureShape {}

/// A picture to draw into.
abstract interface class FigureFrame {
  ui.Image get image;
}

/// An emoji, to go on the head.
abstract interface class FigureFace {}

/// What a picture is drawn through: the first pass's own, larger picture.
abstract interface class FigurePass {}

abstract interface class FigureChip {
  /// The body, with the number in [kinds] for each of its points: its colour
  /// and its piece.
  FigureShape body(Float32List kinds);

  /// What it lifts or stands at.
  FigureShape kit(Float32List points, Float32List kinds, Uint16List corners);

  FigurePass pass(int width, int height);

  FigureFrame frame(int width, int height);

  Future<FigureFace> face(String emoji);

  /// Draws [shapes] through [pass] into [frame], by what the two shaders call
  /// Scene and Cut, [face] on its head.
  void draw(
    FigurePass pass,
    FigureFrame frame,
    List<FigureShape> shapes,
    Float32List scene,
    Float32List cut,
    FigureFace? face,
  );
}

class _Shape implements FigureShape {
  final gpu.BufferView points;
  final gpu.BufferView kinds;
  final gpu.BufferView corners;
  final int count;

  const _Shape(this.points, this.kinds, this.corners, this.count);
}

class _Face implements FigureFace {
  final gpu.Texture picture;

  const _Face(this.picture);
}

class _Frame implements FigureFrame {
  @override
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

class _Pass implements FigurePass {
  /// Twice as wide and high as what is shown: a colour and a piece a pixel.
  final gpu.Texture pieces;
  final gpu.RenderTarget posing;
  final gpu.HostBuffer passing = gpu.gpuContext.createHostBuffer(
    blockLengthInBytes: 16384,
  );

  _Pass._(int width, int height, this.pieces)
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
      );

  factory _Pass(int width, int height) => _Pass._(
    width,
    height,
    gpu.gpuContext.createTexture(
      gpu.StorageMode.devicePrivate,
      2 * width,
      2 * height,
    ),
  );
}

gpu.BufferView _upload(TypedData data) {
  final bytes = ByteData.sublistView(data);
  return gpu.BufferView(
    gpu.gpuContext.createDeviceBufferWithCopy(bytes),
    offsetInBytes: 0,
    lengthInBytes: bytes.lengthInBytes,
  );
}

class PhoneChip implements FigureChip {
  final gpu.RenderPipeline _pipeline;
  final gpu.RenderPipeline _liner;
  final gpu.UniformSlot _sceneSlot;
  final gpu.UniformSlot _cutSlot;
  final gpu.UniformSlot _piecesSlot;
  final gpu.UniformSlot _faceSlot;
  final gpu.BufferView _points;
  final gpu.BufferView _corners;
  final int _count;
  final gpu.BufferView _whole = _upload(
    Float32List.fromList([-1, -1, 3, -1, -1, 3]),
  );

  /// For a head with no face: the shader looks at it all the same.
  final gpu.Texture _blank = gpu.gpuContext.createTexture(
    gpu.StorageMode.hostVisible,
    1,
    1,
  )..overwrite(ByteData(4));

  PhoneChip._(
    FigureBody body,
    this._pipeline,
    this._liner,
    gpu.Shader vertex,
    gpu.Shader cut,
  ) : _sceneSlot = vertex.getUniformSlot('Scene'),
      _cutSlot = cut.getUniformSlot('Cut'),
      _piecesSlot = cut.getUniformSlot('pieces'),
      _faceSlot = cut.getUniformSlot('face'),
      _points = _upload(body.points),
      _corners = _upload(body.corners),
      _count = body.corners.length;

  factory PhoneChip(gpu.ShaderLibrary shaders, FigureBody body) {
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
    return PhoneChip._(body, pipeline, cutter, vertex, cut);
  }

  @override
  FigureShape body(Float32List kinds) =>
      _Shape(_points, _upload(kinds), _corners, _count);

  @override
  FigureShape kit(Float32List points, Float32List kinds, Uint16List corners) =>
      _Shape(_upload(points), _upload(kinds), _upload(corners), corners.length);

  @override
  FigurePass pass(int width, int height) => _Pass(width, height);

  @override
  FigureFrame frame(int width, int height) => _Frame.of(width, height);

  @override
  Future<FigureFace> face(String emoji) async {
    final levels = await emojiPictures(emoji);
    final picture = gpu.gpuContext.createTexture(
      gpu.StorageMode.hostVisible,
      emojiSize,
      emojiSize,
      mipLevelCount: levels.length,
    );
    for (final (level, pixels) in levels.indexed) {
      picture.overwrite(pixels, mipLevel: level);
    }
    return _Face(picture);
  }

  @override
  void draw(
    FigurePass pass,
    FigureFrame frame,
    List<FigureShape> shapes,
    Float32List scene,
    Float32List cut,
    FigureFace? face,
  ) {
    // All that can fail is worked out before a pass is opened, and a pass
    // once open is submitted whatever happens: on Vulkan it is open from when
    // it is made until then, and two open at once crash the phone's driver.
    final _Pass(:pieces, posing: onto, :passing) = pass as _Pass;
    final target = (frame as _Frame).target;
    final drawn = [for (final shape in shapes) shape as _Shape];
    gpu.BufferView passed(Float32List numbers) =>
        passing.emplace(ByteData.sublistView(numbers));
    passing.reset();
    final seen = passed(scene);
    final lines = passed(cut);
    final worn = face == null ? _blank : (face as _Face).picture;
    _submitted(onto, (drawing) {
      drawing
        ..bindPipeline(_pipeline)
        ..setDepthWriteEnable(true)
        ..setDepthCompareOperation(gpu.CompareFunction.less)
        ..setCullMode(gpu.CullMode.none)
        ..bindUniform(_sceneSlot, seen);
      for (final shape in drawn) {
        drawing
          ..bindVertexBuffer(shape.points)
          ..bindVertexBuffer(shape.kinds, slot: 1)
          ..bindIndexBuffer(shape.corners, gpu.IndexType.int16)
          ..drawIndexed(shape.count);
      }
    });
    _submitted(
      target,
      (cutting) => cutting
        ..bindPipeline(_liner)
        ..bindVertexBuffer(_whole)
        ..bindUniform(_cutSlot, lines)
        ..bindTexture(_piecesSlot, pieces)
        ..bindTexture(
          _faceSlot,
          worn,
          sampler: gpu.SamplerOptions(
            minFilter: gpu.MinMagFilter.linear,
            magFilter: gpu.MinMagFilter.linear,
            mipFilter: gpu.MipFilter.linear,
          ),
        )
        ..draw(3),
    );
  }

  /// A pass onto [target], [record]ed and submitted on its own.
  static void _submitted(
    gpu.RenderTarget target,
    void Function(gpu.RenderPass pass) record,
  ) {
    final commands = gpu.gpuContext.createCommandBuffer();
    final pass = commands.createRenderPass(target);
    try {
      record(pass);
    } catch (_) {
      // Still closed; but what went wrong first is what is told.
      try {
        commands.submit();
      } catch (_) {}
      rethrow;
    }
    commands.submit();
  }
}
