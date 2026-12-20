/// A photo made small enough to send: a JPEG scaled to fit a square and
/// drawn afresh, so nothing the camera wrote beside it (where it was taken,
/// on what) goes along.
library;

import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

/// The longest side, in pixels: a phone's screenshot still reads.
const photoSide = 1600;

/// The most bytes a photo is sent at; the server takes 1 MB.
const photoMaxBytes = 700 * 1024;

/// [bytes] (any format the phone reads) as a JPEG of at most [maxBytes];
/// null when it can't be read or made that small.
Future<Uint8List?> compressPhoto(
  Uint8List bytes, {
  int maxBytes = photoMaxBytes,
}) async {
  final int width;
  final int height;
  final ByteData? pixels;
  try {
    final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromUint8List(bytes),
      getTargetSize: (w, h) => w <= photoSide && h <= photoSide
          ? const ui.TargetImageSize()
          : w >= h
          ? const ui.TargetImageSize(width: photoSide)
          : const ui.TargetImageSize(height: photoSide),
    );
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    width = image.width;
    height = image.height;
    pixels = await image.toByteData();
    image.dispose();
  } catch (_) {
    return null;
  }
  if (pixels == null) return null;
  final rgba = TransferableTypedData.fromList([pixels]);
  return Isolate.run(() => _jpeg(rgba, width, height, maxBytes));
}

Uint8List? _jpeg(TransferableTypedData rgba, int w, int h, int maxBytes) {
  final image = img.Image.fromBytes(
    width: w,
    height: h,
    bytes: rgba.materialize(),
    numChannels: 4,
  );
  for (final quality in [75, 55, 35, 15]) {
    final jpeg = img.encodeJpg(image, quality: quality);
    if (jpeg.length <= maxBytes) return jpeg;
  }
  return null;
}
