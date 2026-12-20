/// A picture cut down to what is drawn on it.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The smallest box holding every pixel of [rgba] (a picture [width] ×
/// [height], four bytes a pixel) that isn't fully see-through. Null when
/// nothing is drawn.
ui.Rect? drawnBounds(Uint8List rgba, int width, int height) {
  bool drawn(int x, int y) => rgba[(y * width + x) * 4 + 3] != 0;
  bool row(int y) {
    for (var x = 0; x < width; x++) {
      if (drawn(x, y)) return true;
    }
    return false;
  }

  var top = 0;
  while (top < height && !row(top)) {
    top++;
  }
  if (top == height) return null;
  var bottom = height - 1;
  while (!row(bottom)) {
    bottom--;
  }
  bool column(int x) {
    for (var y = top; y <= bottom; y++) {
      if (drawn(x, y)) return true;
    }
    return false;
  }

  var left = 0;
  while (!column(left)) {
    left++;
  }
  var right = width - 1;
  while (!column(right)) {
    right--;
  }
  return ui.Rect.fromLTRB(
    left.toDouble(),
    top.toDouble(),
    right + 1,
    bottom + 1,
  );
}

/// [image] without the see-through space round what is drawn on it, at the
/// same scale: shadows and tilted corners are kept whole. Takes [image]
/// over: the caller disposes of only what comes back.
Future<ui.Image> trimImage(ui.Image image) async {
  final pixels = await image.toByteData();
  final box = drawnBounds(
    pixels!.buffer.asUint8List(),
    image.width,
    image.height,
  );
  if (box == null) return image;
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawImage(image, -box.topLeft, ui.Paint());
  final picture = recorder.endRecording();
  final trimmed = await picture.toImage(box.width.round(), box.height.round());
  picture.dispose();
  image.dispose();
  return trimmed;
}

/// A sticker on its canvas, to be made a picture of.
class StickerBoundary extends SingleChildRenderObjectWidget {
  const StickerBoundary({super.key, super.child});

  @override
  RenderStickerBoundary createRenderObject(BuildContext context) =>
      RenderStickerBoundary();
}

class RenderStickerBoundary extends RenderRepaintBoundary {
  /// How much bigger than it is laid out a sticker is drawn: on a story
  /// (1080 wide) it is three times, and people pinch them bigger.
  static const _sharp = 8.0;

  /// The longest side a picture has: what every phone's graphics can draw.
  static const _longest = 4096.0;

  /// The sticker alone, without the canvas round it, drawn large. Only its
  /// own part of the canvas is: the whole canvas at that size is more than
  /// a phone can draw at once.
  Future<ui.Image> picture() async {
    final whole = layer! as OffsetLayer;
    final canvas = Offset.zero & size;
    final small = await whole.toImage(canvas);
    final pixels = await small.toByteData();
    final drawn = drawnBounds(
      pixels!.buffer.asUint8List(),
      small.width,
      small.height,
    );
    small.dispose();
    // A little over: what is faint at its edge may not show when small.
    final part = (drawn ?? canvas).inflate(4).intersect(canvas);
    final ratio = math.min(_sharp, _longest / part.longestSide);
    return trimImage(await whole.toImage(part, pixelRatio: ratio));
  }
}
