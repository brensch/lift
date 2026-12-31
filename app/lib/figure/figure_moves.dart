/// The figure's files, read once and kept: what every figure is drawn from.
library;

import 'dart:async';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_gpu/gpu.dart' as gpu;

import 'figure_data.dart';
import 'figure_library.dart';
import 'figure_renderer.dart';

const _files = 'assets/figure';

abstract final class FigureMoves {
  static FigureEngine? _engine;
  static Future<FigureEngine>? _loading;

  /// What figures are drawn from, once it has been read.
  static FigureEngine? get ready => _engine;

  static Future<FigureEngine> load() =>
      _loading ??= _load().onError((Object e, StackTrace s) {
        _loading = null;
        Error.throwWithStackTrace(e, s);
      });

  static Future<FigureEngine> _load() async {
    final shaders = gpu.ShaderLibrary.fromAsset('$_files/figure.shaderbundle');
    final body = rootBundle.load('$_files/body.bin');
    final moves = rootBundle.load('$_files/moves.bin');
    final bytes = await body;
    return _engine = FigureEngine(
      (await shaders)!,
      await Isolate.run(() => FigureBody.read(bytes)),
      FigureLibrary.read(await moves),
    );
  }

  /// Whether [exercise] has a move of its own; without, it is drawn only
  /// standing. False until the files have been read.
  static bool has(String exercise) => _engine?.library.has(exercise) ?? false;
}

/// Reads what a figure needs, so a page that shows one opens whole.
Future<void> precacheFigure(BuildContext context, String? move) async {
  try {
    await FigureMoves.load();
  } on Exception {
    // The figure's own widget says so.
  }
}
