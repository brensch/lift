/// The figure's files, read once and kept: what every figure is drawn from.
library;

import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_gpu/gpu.dart' as gpu;

import '../services/app_logger.dart';
import 'figure_chip.dart';
import 'figure_data.dart';
import 'figure_ink.dart' show FigureSide;
import 'figure_library.dart';
import 'figure_renderer.dart';

const _files = 'assets/figure';

abstract final class FigureMoves {
  static FigureEngine? _engine;
  static Future<void>? _loading;
  static bool _tried = false;
  static Future<FigureEngine> Function() _reader = _read;
  static bool _told = false;

  /// What figures are drawn from, once it has been read.
  static FigureEngine? get ready => _engine;

  /// Whether it was read for and this phone can't draw it: no picture will
  /// come.
  static bool get cannot => _tried && _engine == null;

  /// Reads it, once: null where this phone can't draw it, which stays so
  /// until the app is next started, or every picture would read it all again.
  static Future<FigureEngine?> load() async {
    if (!_tried) await (_loading ??= _load());
    return _engine;
  }

  static Future<void> _load() async {
    try {
      _engine = await _reader();
    } catch (e) {
      AppLogger.instance.warn('Figure', 'not read', error: e);
    }
    _tried = true;
  }

  static Future<FigureEngine> _read() async {
    // First: without them the rest is read for nothing.
    const bundle = '$_files/figure.shaderbundle';
    final shaders = await gpu.ShaderLibrary.fromAsset(bundle);
    if (shaders == null) throw const FormatException('no shaders', bundle);
    final (bodyBytes, moves) = await (
      rootBundle.load('$_files/body.bin'),
      rootBundle.load('$_files/moves.bin'),
    ).wait;
    final body = await Isolate.run(() => FigureBody.read(bodyBytes));
    return FigureEngine(
      PhoneChip(shaders, body),
      body,
      FigureLibrary.read(moves),
    );
  }

  /// One couldn't be drawn. Said once: the next is likely to go the same way.
  static void notDrawn(Object e) {
    if (_told) return;
    _told = true;
    AppLogger.instance.warn('Figure', 'not drawn', error: e);
  }

  /// Whether [exercise] has a move of its own; without, it is drawn only
  /// standing. False until the files have been read.
  static bool has(String exercise) => _engine?.library.has(exercise) ?? false;

  /// How far round from where [move] opens to see it from [side]. A move opens
  /// where it is best seen, whatever it works; only standing is there a side
  /// to choose.
  static double turnTo(String? move, FigureSide side) =>
      side == FigureSide.back && !has(move ?? '') ? math.pi : 0;

  /// As if the app had just started, with [reader] to read it.
  @visibleForTesting
  static void startOver(Future<FigureEngine> Function() reader) {
    _engine = null;
    _loading = null;
    _tried = false;
    _told = false;
    _reader = reader;
  }
}

/// Reads what a figure needs, so a page that shows one opens whole.
Future<void> precacheFigure() => FigureMoves.load();
