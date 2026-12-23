/// A picture or video the app made, into the phone's photos, or a picture
/// onto its clipboard
/// (a share card, to lay over a photo in a story). Native on both
/// platforms: Android's `images/Images.kt`, iOS's `ImagesPlugin.swift`.
library;

import 'dart:io';

import 'package:flutter/services.dart';

class ImageSaver {
  static const _channel = MethodChannel('schlift/images');

  /// [file] (a .png, or an .mp4) saved among the phone's photos. False when the phone won't
  /// (refused, or an Android too old to without asking for storage): the
  /// caller offers the share sheet, whose "Save image" does it.
  static Future<bool> saveToPhotos(File file) async =>
      await _channel.invokeMethod<bool>('saveToPhotos', {'path': file.path}) ??
      false;

  /// [png] on the clipboard, to paste into a story. False when it can't
  /// be.
  static Future<bool> copy(File png) async =>
      await _channel.invokeMethod<bool>('copyImage', {'path': png.path}) ??
      false;
}
