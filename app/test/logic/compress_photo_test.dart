import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:schlift/logic/compress_photo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a big photo is scaled to fit, with nothing the camera said', () async {
    final photo = img.Image(width: 3200, height: 1200)
      ..exif.imageIfd['Make'] = 'a camera';
    img.fill(photo, color: img.ColorRgb8(200, 30, 10));
    final sent = (await compressPhoto(img.encodeJpg(photo)))!;
    final read = img.decodeJpg(sent)!;
    expect((read.width, read.height), (1600, 600));
    expect(read.exif.imageIfd['Make'], isNull);
    final pixel = read.getPixel(800, 300);
    expect(pixel.r, closeTo(200, 6));
    expect(pixel.g, closeTo(30, 6));
  });

  test('a small one keeps its size', () async {
    final sent = await compressPhoto(
      img.encodePng(img.Image(width: 40, height: 90)),
    );
    final read = img.decodeJpg(sent!)!;
    expect((read.width, read.height), (40, 90));
  });

  test('a busy one is pressed harder until it fits', () async {
    final noise = img.Image(width: 400, height: 400);
    final random = Random(1);
    for (final p in noise) {
      p.setRgb(random.nextInt(256), random.nextInt(256), random.nextInt(256));
    }
    final png = img.encodePng(noise);
    final usual = await compressPhoto(png);
    final small = await compressPhoto(png, maxBytes: usual!.length ~/ 2);
    expect(small!.length, lessThanOrEqualTo(usual.length ~/ 2));
    expect(await compressPhoto(png, maxBytes: 10), isNull);
  });

  test('what is not a photo is refused', () async {
    expect(await compressPhoto(Uint8List.fromList([1, 2, 3])), isNull);
  });
}
