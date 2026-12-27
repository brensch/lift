/// The lifts' guides, read from the app: animated WebPs that hold each
/// frame once, though a rep drawn there and back shows most of them twice.
/// Their PLAY chunk has the order they are shown in, a byte for each
/// (`tools/guides/encode.py` writes it), and they are put in it here, as
/// the file is read. Every other reader of the file sees a plain WebP.
library;

import 'dart:async' show FutureOr;
import 'dart:convert' show ascii;
import 'dart:typed_data';

import 'package:flutter/services.dart';

/// The app's assets, for an `AssetImage` of a guide.
final AssetBundle guideBundle = _GuideBundle();

class _GuideBundle extends AssetBundle {
  @override
  Future<ByteData> load(String key) => rootBundle.load(key);

  @override
  Future<ImmutableBuffer> loadBuffer(String key) async =>
      ImmutableBuffer.fromUint8List(
        guideFrames(Uint8List.sublistView(await load(key))),
      );

  @override
  Future<T> loadStructuredData<T>(
    String key,
    Future<T> Function(String value) parser,
  ) => rootBundle.loadStructuredData(key, parser);

  @override
  Future<T> loadStructuredBinaryData<T>(
    String key,
    FutureOr<T> Function(ByteData data) parser,
  ) => rootBundle.loadStructuredBinaryData(key, parser);
}

/// [webp] with its frames in the order its PLAY chunk has them, each as
/// often as it is shown; as it is, if it has none.
Uint8List guideFrames(Uint8List webp) {
  const start = 12, name = 4, header = 8;
  final numbers = ByteData.sublistView(webp);
  final before = <Uint8List>[];
  final frames = <Uint8List>[];
  Uint8List? order;
  for (var at = start; at + header <= webp.length;) {
    final size = numbers.getUint32(at + name, Endian.little);
    final end = at + header + size + size % 2;
    final chunk = Uint8List.sublistView(webp, at, end);
    switch (ascii.decode(Uint8List.sublistView(webp, at, at + name))) {
      case 'ANMF':
        frames.add(chunk);
      case 'PLAY':
        order = Uint8List.sublistView(webp, at + header, at + header + size);
      default:
        before.add(chunk);
    }
    at = end;
  }
  if (order == null) return webp;
  final played = BytesBuilder(copy: false)
    ..add(Uint8List.fromList(Uint8List.sublistView(webp, 0, start)));
  before.forEach(played.add);
  for (final frame in order) {
    played.add(frames[frame]);
  }
  final whole = played.takeBytes();
  ByteData.sublistView(
    whole,
  ).setUint32(name, whole.length - header, Endian.little);
  return whole;
}
