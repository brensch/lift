/// The emoji on the figure's head, as pictures the graphics chip can take.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// How wide and high the largest picture is.
const emojiSize = 256;

/// How many there are, each half as large as the last: down to one no smaller
/// than the head of the smallest figure.
const _levels = 6;

/// [emoji] without the empty margins its letter has, stretched to a square,
/// at each size.
Future<List<ByteData>> emojiPictures(String emoji) async {
  const room = 2 * emojiSize;
  final builder = ui.ParagraphBuilder(ui.ParagraphStyle(fontSize: 300))
    ..addText(emoji);
  final letter = builder.build()
    ..layout(const ui.ParagraphConstraints(width: double.infinity));
  final whole = await _drawn(room, (canvas) {
    canvas
      ..translate(room / 2, room / 2)
      ..scale(math.min(1, room / math.max(letter.longestLine, letter.height)))
      ..drawParagraph(
        letter,
        ui.Offset(-letter.longestLine / 2, -letter.height / 2),
      );
  });
  letter.dispose();
  try {
    final inked = _inked(await _pixels(whole), room);
    final out = <ByteData>[];
    for (var level = 0; level < _levels; level++) {
      final size = emojiSize >> level;
      final picture = await _drawn(
        size,
        (canvas) => canvas.drawImageRect(
          whole,
          inked,
          ui.Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
          ui.Paint()..filterQuality = ui.FilterQuality.medium,
        ),
      );
      out.add(await _pixels(picture));
      picture.dispose();
    }
    return out;
  } finally {
    whole.dispose();
  }
}

Future<ui.Image> _drawn(int size, void Function(ui.Canvas) draw) async {
  final recorder = ui.PictureRecorder();
  draw(ui.Canvas(recorder));
  final picture = recorder.endRecording();
  final image = await picture.toImage(size, size);
  picture.dispose();
  return image;
}

Future<ByteData> _pixels(ui.Image image) async => (await image.toByteData())!;

/// Where in a picture [size] wide and high there is anything.
ui.Rect _inked(ByteData pixels, int size) {
  var (left, top, right, bottom) = (size, size, 0, 0);
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      if (pixels.getUint8(4 * (y * size + x) + 3) < 32) continue;
      left = math.min(left, x);
      right = math.max(right, x + 1);
      top = math.min(top, y);
      bottom = math.max(bottom, y + 1);
    }
  }
  if (right <= left) return ui.Rect.fromLTWH(0, 0, size + 0.0, size + 0.0);
  return ui.Rect.fromLTRB(left + 0.0, top + 0.0, right + 0.0, bottom + 0.0);
}
