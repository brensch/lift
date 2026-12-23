/// A video of an achievement's plate turning once round, which ends where it
/// starts: to post, or to cut out as a moving sticker in a story app. It is
/// on one plain colour, since a video can't be see-through there.
library;

import 'dart:collection';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../services/video_writer.dart';
import '../widgets/gym_bro/spinning_plate.dart';

const _side = 1080;
const _fps = 30;

/// Once round in four seconds: Instagram cuts out clips of up to 15.
const spinTime = Duration(seconds: 4);
final _frames = spinTime.inSeconds * _fps;

/// How many pictures are drawn at once, so neither the graphics card nor
/// the encoder waits for the other.
const _ahead = 3;

/// How far back it leans.
const _lean = -0.14;

/// How a plate is turned [round] of the way round, from facing us.
ui.Offset spinAt(double round) => ui.Offset(-2 * math.pi * round, _lean);

/// The one being written: the phone writes one at a time.
Future<void> _writing = Future.value();

/// [plate] turning, written to [file]. How much of it is done, 0 to 1, goes
/// to [onProgress], which says whether to go on. False when it said not to:
/// there is then no file.
Future<bool> writeSpinVideo(
  LoadedPlate plate,
  File file, {
  required bool Function(double done) onProgress,
}) {
  final made = _writing.then((_) => _write(plate, file, onProgress));
  _writing = made.then((_) {}, onError: (_) {});
  return made;
}

Future<bool> _write(
  LoadedPlate plate,
  File file,
  bool Function(double done) onProgress,
) async {
  if (!onProgress(0)) return false;
  final program = await ui.FragmentProgram.fromAsset('shaders/nv12.frag');
  final encoded = program.fragmentShader();
  final video = await VideoWriter.open(file, side: _side, fps: _fps);
  final drawn = Queue<Future<ByteData>>();
  var written = Future<void>.value();
  try {
    for (var i = 0, next = 0; i < _frames; i++) {
      while (next < _frames && drawn.length < _ahead) {
        drawn.add(_frame(plate, encoded, next++ / _frames));
      }
      final picture = await drawn.removeFirst();
      await written;
      if (!onProgress(i / _frames)) {
        await video.cancel();
        return false;
      }
      written = video.add(picture);
    }
    await written;
    await video.finish();
    return true;
  } catch (_) {
    written.ignore();
    await video.cancel();
    rethrow;
  } finally {
    for (final picture in drawn) {
      picture.ignore();
    }
    encoded.dispose();
  }
}

/// [plate], [round] of the way round, as the encoder takes it: turned into
/// that by [encoded] on the graphics card, which leaves a third as much to
/// read back and nothing to work out for each pixel after.
Future<ByteData> _frame(
  LoadedPlate plate,
  ui.FragmentShader encoded,
  double round,
) async {
  const side = _side * 1.0;
  final seen = _picture((canvas) {
    canvas.drawColor(plate.ink, ui.BlendMode.src);
    PlatePainter(
      plate,
      turned: spinAt(round),
      pixel: 1 / side,
    ).paint(canvas, const ui.Size.square(side));
  });
  final image = seen.toImageSync(_side, _side);
  seen.dispose();
  const width = _side ~/ 4, height = _side * 3 ~/ 2;
  encoded
    ..setFloat(0, side)
    ..setImageSampler(0, image, filterQuality: ui.FilterQuality.low);
  final bytes = _picture(
    (canvas) => canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, width * 1.0, height * 1.0),
      ui.Paint()
        ..shader = encoded
        ..blendMode = ui.BlendMode.src,
    ),
  );
  try {
    final out = await bytes.toImage(width, height);
    try {
      return (await out.toByteData())!;
    } finally {
      out.dispose();
    }
  } finally {
    bytes.dispose();
    image.dispose();
  }
}

ui.Picture _picture(void Function(ui.Canvas canvas) draw) {
  final recorder = ui.PictureRecorder();
  draw(ui.Canvas(recorder));
  return recorder.endRecording();
}
