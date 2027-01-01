/// The figure without a graphics chip: every picture blank, all that is asked
/// of the chip counted. The renderer and the widgets are the app's own.
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:schlift/figure/figure_chip.dart';
import 'package:schlift/figure/figure_data.dart';
import 'package:schlift/figure/figure_library.dart';
import 'package:schlift/figure/figure_renderer.dart';

ByteData _file(String name) =>
    ByteData.sublistView(File('assets/figure/$name.bin').readAsBytesSync());

final _body = FigureBody.read(_file('body'));
final _library = FigureLibrary.read(_file('moves'));

class _Shape implements FigureShape {}

class _Pass implements FigurePass {}

class _Face implements FigureFace {}

class _Frame implements FigureFrame {
  @override
  final ui.Image image;

  _Frame(this.image);
}

class FakeChip implements FigureChip {
  /// Every picture made, and every one drawn into, in turn.
  final made = <ui.Image>[];
  final drawn = <ui.Image>[];
  int passes = 0;

  /// From where each picture was seen: the shader's view, sixteen numbers.
  final views = <List<double>>[];

  /// Where each wore a face: its middle, and half its size; null for none.
  final faces = <List<double>?>[];

  /// Thrown the next times it is asked for [at], this many times.
  Object? wrong;
  String at = 'draw';
  int times = 0;

  void _may(String asked) {
    if (wrong case final wrong? when asked == at && times > 0) {
      times--;
      throw wrong;
    }
  }

  /// Run as a picture is about to be drawn.
  void Function()? onDraw;

  /// The pictures not let go.
  List<ui.Image> get held => [
    for (final image in made)
      if (!image.debugDisposed) image,
  ];

  FigureEngine get engine => FigureEngine(this, _body, _library);

  @override
  FigureShape body(Float32List kinds) {
    _may('body');
    return _Shape();
  }

  @override
  FigureShape kit(Float32List points, Float32List kinds, Uint16List corners) {
    _may('kit');
    return _Shape();
  }

  @override
  FigurePass pass(int width, int height) {
    _may('pass');
    passes++;
    return _Pass();
  }

  @override
  FigureFrame frame(int width, int height) {
    _may('frame');
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width, height);
    picture.dispose();
    made.add(image);
    return _Frame(image);
  }

  @override
  Future<FigureFace> face(String emoji) async => _Face();

  @override
  void draw(
    FigurePass pass,
    FigureFrame frame,
    List<FigureShape> shapes,
    Float32List scene,
    Float32List cut,
    FigureFace? face,
  ) {
    onDraw?.call();
    _may('draw');
    drawn.add(frame.image);
    views.add(scene.sublist(0, 16));
    faces.add(cut[16] == 1 ? cut.sublist(12, 16) : null);
  }
}
