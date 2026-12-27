/// A guide's file holds each frame once; the app plays them in the order
/// the file gives, as the phone's own decoder reads it.
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/logic/guide_frames.dart';

/// Every frame of [webp] as it is shown: its pixels, and for how long.
Future<List<(Uint8List, Duration)>> play(Uint8List webp) async {
  final codec = await ui.instantiateImageCodec(webp);
  final frames = <(Uint8List, Duration)>[];
  for (var i = 0; i < codec.frameCount; i++) {
    final frame = await codec.getNextFrame();
    final pixels = await frame.image.toByteData();
    frames.add((pixels!.buffer.asUint8List(), frame.duration));
    frame.image.dispose();
  }
  codec.dispose();
  return frames;
}

/// What the PLAY chunk at the end of [webp] says, if it has one.
Uint8List? orderOf(Uint8List webp) {
  final at = String.fromCharCodes(webp).lastIndexOf('PLAY');
  if (at < 0) return null;
  final size = ByteData.sublistView(webp).getUint32(at + 4, Endian.little);
  return Uint8List.sublistView(webp, at + 8, at + 8 + size);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final guides = Directory('assets/guides')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.webp'));

  test('a rep there and back comes back through the same frames', () async {
    final file = File('assets/guides/squat/guide_f.webp').readAsBytesSync();
    final order = orderOf(file)!;
    final frames = await play(guideFrames(file));
    expect(frames, hasLength(order.length));
    final seen = <int, (Uint8List, Duration)>{};
    for (final (i, k) in order.indexed) {
      final first = seen.putIfAbsent(k, () => frames[i]);
      expect(frames[i].$2, first.$2);
      expect(listEquals(frames[i].$1, first.$1), isTrue, reason: 'frame $i');
    }
    expect(seen.length, lessThan(order.length));
  });

  test('every guide is whole once put in order', () {
    expect(guides, isNotEmpty);
    for (final guide in guides) {
      final file = guide.readAsBytesSync();
      final played = guideFrames(file);
      final order = orderOf(file);
      if (order == null) {
        expect(played, same(file), reason: guide.path);
        continue;
      }
      expect(orderOf(played), isNull, reason: guide.path);
      expect(
        ByteData.sublistView(played).getUint32(4, Endian.little),
        played.length - 8,
        reason: guide.path,
      );
    }
  });
}
