/// The emoji on the figure's head, as a picture the graphics chip can take.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// How wide and high the picture is. The shader makes it as large as the head.
const emojiSize = 256;

/// [emoji] without the empty margins its letter has, in its own proportions
/// in the middle of a square.
Future<ByteData> emojiPicture(String emoji) async {
  final builder = ui.ParagraphBuilder(ui.ParagraphStyle(fontSize: 150))
    ..addText(emoji);
  final letter = builder.build()
    ..layout(const ui.ParagraphConstraints(width: double.infinity));
  final wide = math.max(letter.longestLine, letter.height);
  try {
    final inked = _inked(
      await _drawn(letter, ui.Offset.zero & ui.Size.square(wide)),
    );
    final scale = wide / emojiSize;
    return await _drawn(
      letter,
      ui.Rect.fromCircle(
        center: inked.center * scale,
        radius: inked.longestSide * scale / 2,
      ),
    );
  } finally {
    letter.dispose();
  }
}

/// What of [letter] is in [square], as large as the picture.
Future<ByteData> _drawn(ui.Paragraph letter, ui.Rect square) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    ..scale(emojiSize / square.width)
    ..translate(-square.left, -square.top)
    ..drawParagraph(letter, ui.Offset.zero);
  final picture = recorder.endRecording();
  final image = await picture.toImage(emojiSize, emojiSize);
  picture.dispose();
  // Read twice: the first can come before the phone has drawn the picture, and
  // hold whatever was in that memory. Once it is done, so is the drawing.
  await image.toByteData();
  final pixels = await image.toByteData();
  image.dispose();
  return pixels!;
}

/// Where in a picture there is anything.
ui.Rect _inked(ByteData pixels) {
  var (left, top, right, bottom) = (emojiSize, emojiSize, 0, 0);
  for (var y = 0; y < emojiSize; y++) {
    for (var x = 0; x < emojiSize; x++) {
      if (pixels.getUint8(4 * (y * emojiSize + x) + 3) < 32) continue;
      left = math.min(left, x);
      right = math.max(right, x + 1);
      top = math.min(top, y);
      bottom = math.max(bottom, y + 1);
    }
  }
  if (right <= left) {
    return ui.Offset.zero & const ui.Size.square(emojiSize + 0.0);
  }
  return ui.Rect.fromLTRB(left + 0.0, top + 0.0, right + 0.0, bottom + 0.0);
}
