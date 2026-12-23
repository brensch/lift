/// A square, silent H.264 video written a picture at a time, by the phone's
/// own encoder: Android's `video/VideoWriter.kt`, iOS's
/// `VideoWriterPlugin.swift`. One at a time.
library;

import 'dart:io';

import 'package:flutter/services.dart';

class VideoWriter {
  static const _channel = MethodChannel('schlift/video');

  VideoWriter._();

  /// A video [side] pixels square, over whatever is at [file].
  static Future<VideoWriter> open(
    File file, {
    required int side,
    required int fps,
  }) async {
    await _channel.invokeMethod<void>('open', {
      'path': file.path,
      'side': side,
      'fps': fps,
    });
    return VideoWriter._();
  }

  /// The next picture, in NV12 (`shaders/nv12.frag`): how bright each pixel
  /// is, a byte each, then the blue and red of each two by two. Done when
  /// the encoder has taken it.
  Future<void> add(ByteData pixels) => _channel.invokeMethod<void>(
    'add',
    pixels.buffer.asUint8List(pixels.offsetInBytes, pixels.lengthInBytes),
  );

  /// Done when the file is whole.
  Future<void> finish() => _channel.invokeMethod<void>('finish');

  /// Stop, and leave no file.
  Future<void> cancel() => _channel.invokeMethod<void>('cancel');
}
